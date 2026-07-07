local ESX = exports['es_extended']:getSharedObject()

local phoneStates = {}
local seatbeltStates = {}
local itemUseCooldowns = {}
local vehicleActionCooldowns = {}
local vehicleLabels = {}
local oxItemUseHookId = nil

local function currentTimeMs()
    if GetGameTimer then return GetGameTimer() end
    return math.floor(os.clock() * 1000)
end

local function trim(value)
    if type(value) ~= 'string' then return '' end
    return value:gsub('^%s+', ''):gsub('%s+$', '')
end

local function notify(target, data)
    TriggerClientEvent('realrpg_chat:client:addAction', target, data)
end


local function showSystemNotification(target, text, icon, duration)
    local cfg = Config.SystemNotifications
    if not cfg or not cfg.enabled then return end
    TriggerClientEvent('realrpg_chat:client:systemNotification', target, text, icon, duration or cfg.duration)
end

local function showMapMarked(target)
    local cfg = Config.SystemNotifications and Config.SystemNotifications.Map
    if not cfg or not cfg.enabled then return end
    showSystemNotification(target, cfg.message, cfg.icon, cfg.duration)
end

local function showAirBorderCrossed(target)
    local cfg = Config.SystemNotifications and Config.SystemNotifications.AirBorder
    if not cfg or not cfg.enabled then return end
    showSystemNotification(target, cfg.message, cfg.icon, cfg.duration)
end

-- Findly (Quasar Smartphone V3 piactér app) hirdetés feladás értesítés.
-- Sárga hátterű, fekete szövegű buborék: [Findly] - Új hirdetés

-- Megnézi, van-e a játékosnál telefon (item) az inventoryban.
-- Config.SystemNotifications.Findly.requirePhone = false esetén mindig true-t ad vissza.
local function playerHasPhone(target)
    local cfg = Config.SystemNotifications and Config.SystemNotifications.Findly
    if not cfg or not cfg.requirePhone then return true end

    target = tonumber(target)
    if not target then return false end

    local phoneItems = cfg.phoneItems or { 'phone' }

    if cfg.inventorySystem == 'export' and cfg.phoneCheckExport and cfg.phoneCheckExport.resource and cfg.phoneCheckExport.export then
        local ok, hasPhone = pcall(function()
            return exports[cfg.phoneCheckExport.resource][cfg.phoneCheckExport.export](target, phoneItems)
        end)
        if ok then return hasPhone == true end
        print(('[realrpg_chat] Findly telefon-ellenőrzés export hívás sikertelen: %s'):format(tostring(hasPhone)))
        return false
    end

    -- Alapértelmezett: ox_inventory.
    if GetResourceState('ox_inventory') == 'started' then
        for _, itemName in ipairs(phoneItems) do
            local ok, count = pcall(function()
                return exports.ox_inventory:Search(target, 'count', itemName)
            end)
            if ok and type(count) == 'number' and count > 0 then
                return true
            end
        end
        return false
    end

    -- Ha nincs ox_inventory és nincs beállított custom export, nem tudjuk ellenőrizni:
    -- inkább engedjük át az értesítést, mint hogy hibásan mindenkitől letiltsuk.
    print('[realrpg_chat] Findly requirePhone = true, de nem található ox_inventory és nincs beállítva phoneCheckExport. Az ellenőrzés kihagyva, az értesítés mindenkinek megjelenik.')
    return true
end

local function showFindlyAd(target)
    local cfg = Config.SystemNotifications and Config.SystemNotifications.Findly
    if not cfg or not cfg.enabled then return end
    if not playerHasPhone(target) then return end

    notify(target or -1, {
        type = 'findly',
        text = tostring(cfg.message or '[Findly] - Új hirdetés'),
        icon = cfg.icon or 'assets/phone.svg',
        duration = cfg.duration or Config.SystemNotifications.duration
    })
end

local function showFindlyAdBroadcast(posterSource)
    local cfg = Config.SystemNotifications and Config.SystemNotifications.Findly
    if not cfg or not cfg.enabled then return end

    if cfg.broadcast then
        for _, playerId in ipairs(GetPlayers()) do
            showFindlyAd(tonumber(playerId))
        end
    else
        showFindlyAd(tonumber(posterSource))
    end
end

local function showPayment(target, data)
    TriggerClientEvent('realrpg_chat:client:showPayment', target, data)
end

local function getName(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    return Config.GetDisplayName(source, xPlayer), xPlayer
end

local function getNearbyPlayersFromSource(source, distance)
    local srcPed = GetPlayerPed(source)
    if not srcPed or srcPed == 0 then return { source } end

    local srcCoords = GetEntityCoords(srcPed)
    local players = {}

    for _, playerId in ipairs(GetPlayers()) do
        local id = tonumber(playerId)
        local ped = GetPlayerPed(id)
        if ped and ped ~= 0 then
            local coords = GetEntityCoords(ped)
            if #(srcCoords - coords) <= distance then
                players[#players + 1] = id
            end
        end
    end

    return players
end

local function sendOverhead(targets, originSource, text, kind, msgType)
    if not Config.Overhead or not Config.Overhead.enabled then return end
    local payload = {
        source = originSource,
        text = text,
        kind = kind,
        type = msgType,
        duration = Config.Overhead.duration
    }

    for _, target in ipairs(targets) do
        TriggerClientEvent('realrpg_chat:client:addOverhead', target, payload)
    end
end

local function sendProximity(source, text, msgType, originSource, targets, extra)
    local name = getName(originSource or source)
    local payload = {
        text = text,
        type = msgType or Config.ActionMessages.defaultType,
        source = originSource or source,
        sender = name,
        avatarSide = Config.ActionMessages.defaultAvatarSide or 'left'
    }

    if type(extra) == 'table' then
        for key, value in pairs(extra) do
            payload[key] = value
        end
    end

    targets = targets or getNearbyPlayersFromSource(originSource or source, Config.ActionMessages.proximityDistance)
    for _, target in ipairs(targets) do
        notify(target, payload)
    end
end

local function sendOocMessage(originSource, message)
    originSource = tonumber(originSource)
    if not originSource or not GetPlayerName(originSource) then return end
    if not Config.OOC or not Config.OOC.enabled then return end

    message = trim(message)
    if message == '' then return end

    local name = getName(originSource)
    local msgType = Config.OOC.type or Config.ActionMessages.oocType or 'ooc'
    local distance = tonumber(Config.OOC.distance or Config.ActionMessages.proximityDistance) or 22.0
    if Config.Overhead and Config.Overhead.distance and Config.Overhead.distance > distance then
        distance = Config.Overhead.distance
    end

    local targets = getNearbyPlayersFromSource(originSource, distance)
    local bubbleText = (Config.OOC.chatText or 'OOC  %s: %s'):format(name, message)
    sendProximity(originSource, bubbleText, msgType, originSource, targets, {
        avatarSide = 'right',
        duration = Config.OOC.duration or Config.ActionMessages.duration
    })

    if Config.OOC.showOverhead ~= false then
        local overheadText = (Config.OOC.overheadText or 'OOC  %s: %s'):format(name, message)
        sendOverhead(targets, originSource, overheadText, 'ooc', msgType)
    end
end

local function sendRpAction(originSource, kind, message)
    originSource = tonumber(originSource)
    if not originSource or not GetPlayerName(originSource) then return end

    message = trim(message)
    if message == '' then return end

    local name = getName(originSource)
    local msgType = Config.ActionMessages.defaultType
    local bubbleText = ''
    local overheadText = ''

    if kind == 'do' then
        msgType = Config.ActionMessages.doType or 'red'
        bubbleText = ('** %s **'):format(message)
        overheadText = ('** %s **'):format(message)
    elseif kind == 'try' then
        msgType = Config.ActionMessages.meType or 'purple'
        bubbleText = ('** %s megpróbálja: %s **'):format(name, message)
        overheadText = ('** megpróbálja: %s **'):format(message)
    else
        msgType = Config.ActionMessages.meType or 'purple'
        bubbleText = ('** %s %s **'):format(name, message)
        overheadText = ('** %s **'):format(message)
        kind = 'me'
    end

    local distance = Config.ActionMessages.proximityDistance
    if Config.Overhead and Config.Overhead.distance and Config.Overhead.distance > distance then
        distance = Config.Overhead.distance
    end

    local targets = getNearbyPlayersFromSource(originSource, distance)
    sendProximity(originSource, bubbleText, msgType, originSource, targets)
    sendOverhead(targets, originSource, overheadText, kind, msgType)
end


local function lower(value)
    return string.lower(tostring(value or ''))
end

local function buildItemFilter()
    local itemUse = Config.ItemUse
    if not itemUse or not itemUse.enabled then return nil end
    if not itemUse.useItemFilter then return nil end
    if itemUse.showUnknownItems then return nil end

    local filter = {}

    for itemName in pairs(itemUse.customTexts or {}) do
        filter[lower(itemName)] = true
    end

    for categoryName, category in pairs(itemUse.Categories or {}) do
        for _, itemName in ipairs(category.items or {}) do
            filter[lower(itemName)] = true
        end
    end

    local hasAny = false
    for _ in pairs(filter) do
        hasAny = true
        break
    end

    return hasAny and filter or nil
end

local function getItemLabel(item)
    if type(item) ~= 'table' then return 'Ismeretlen tárgy' end
    if type(item.metadata) == 'table' then
        if item.metadata.label and item.metadata.label ~= '' then return tostring(item.metadata.label) end
        if item.metadata.name and item.metadata.name ~= '' then return tostring(item.metadata.name) end
    end
    if item.label and item.label ~= '' then return tostring(item.label) end
    if item.name and item.name ~= '' then return tostring(item.name) end
    return 'Ismeretlen tárgy'
end

local function findItemUseTemplate(itemName, itemLabel)
    local itemUse = Config.ItemUse or {}
    itemName = lower(itemName)
    itemLabel = lower(itemLabel)

    if itemUse.ignoredItems and itemUse.ignoredItems[itemName] then return nil end

    local custom = itemUse.customTexts and itemUse.customTexts[itemName]
    if custom then return custom end

    for _, category in pairs(itemUse.Categories or {}) do
        for _, configuredName in ipairs(category.items or {}) do
            if lower(configuredName) == itemName then
                return category.template
            end
        end

        for _, keyword in ipairs(category.keywords or {}) do
            local needle = lower(keyword)
            if needle ~= '' and itemLabel:find(needle, 1, true) then
                return category.template
            end
        end
    end

    if itemUse.showUnknownItems then
        return itemUse.unknownTemplate or 'használt valamit (%s)'
    end

    return nil
end

local function sendItemUseAction(originSource, item)
    originSource = tonumber(originSource)
    if not originSource or not GetPlayerName(originSource) then return end
    if not Config.ItemUse or not Config.ItemUse.enabled then return end

    item = item or {}
    local itemName = lower(item.name)
    if itemName == '' then return end

    local now = currentTimeMs()
    local cooldownKey = tostring(originSource) .. ':' .. itemName
    local cooldown = tonumber(Config.ItemUse.cooldown or 1100) or 1100
    if itemUseCooldowns[cooldownKey] and (now - itemUseCooldowns[cooldownKey]) < cooldown then return end
    itemUseCooldowns[cooldownKey] = now

    local itemLabel = getItemLabel(item)
    local template = findItemUseTemplate(itemName, itemLabel)
    if not template then return end

    local name = getName(originSource)
    local actionText = template:format(itemLabel)
    local msgType = Config.ItemUse.type or Config.ActionMessages.meType or 'purple'
    local distance = Config.ActionMessages.proximityDistance
    if Config.Overhead and Config.Overhead.distance and Config.Overhead.distance > distance then
        distance = Config.Overhead.distance
    end

    local targets = getNearbyPlayersFromSource(originSource, distance)
    sendProximity(originSource, ('** %s %s **'):format(name, actionText), msgType, originSource, targets, {
        avatarSide = Config.ItemUse.avatarSide or 'left',
        duration = Config.ItemUse.duration or Config.ActionMessages.duration
    })

    if Config.ItemUse.showOverhead ~= false then
        sendOverhead(targets, originSource, ('** %s **'):format(actionText), 'me', msgType)
    end
end

local function registerOxItemUseHook()
    local itemUse = Config.ItemUse
    if oxItemUseHookId then return end
    if not itemUse or not itemUse.enabled or not itemUse.hookOxInventory then return end
    if GetResourceState('ox_inventory') ~= 'started' then return end

    local options = {}
    local filter = buildItemFilter()
    if filter then options.itemFilter = filter end

    local ok, hookId = pcall(function()
        return exports.ox_inventory:registerHook('usingItem', function(payload)
            if not itemUse.usePostHook then
                payload = payload or {}
                sendItemUseAction(payload.source, payload.item)
            end
        end, options)
    end)

    if not ok or not hookId then
        print(('[realrpg_chat] ox_inventory item use hook sikertelen: %s'):format(tostring(hookId)))
        return
    end

    oxItemUseHookId = hookId

    if itemUse.usePostHook then
        AddEventHandler(hookId, function(success, payload)
            if success == false then return end
            payload = payload or {}
            sendItemUseAction(payload.source, payload.item)
        end)
    end

    print(('[realrpg_chat] ox_inventory item use hook aktív: %s'):format(tostring(hookId)))
end

local function sendSmsReceived(target, senderName)
    target = tonumber(target)
    if not target or not GetPlayerName(target) then return end

    senderName = trim(senderName)
    if senderName == '' then senderName = 'Ismeretlen' end

    local text = (Config.Integrations.Phone.smsReceivedText or 'SMS-t kapott. (%s)'):format(senderName)
    sendRpAction(target, 'do', text)
end


local function sendPhoneRinging(target, callerName)
    target = tonumber(target)
    if not target or not GetPlayerName(target) then return end

    callerName = trim(callerName)
    if callerName == '' then callerName = 'Ismeretlen' end

    local text = (Config.Integrations.Phone.ringText or 'Csörög a telefonja. (%s)'):format(callerName)
    sendRpAction(target, 'do', text)
end

local function rich(text, className)
    return { text = tostring(text or ''), className = className }
end

local function sendPanel(target, data)
    data = data or {}
    data.duration = data.duration or (Config.AdminMessages and Config.AdminMessages.duration) or Config.ActionMessages.duration
    notify(target or -1, data)
end

local function sendAdminJail(adminLabel, targetLabel, minutes, reason, target)
    local cfg = Config.AdminMessages or {}
    if cfg.enabled == false then return end

    adminLabel = trim(adminLabel)
    targetLabel = trim(targetLabel)
    reason = trim(reason)
    minutes = tonumber(minutes or 0) or 0

    if adminLabel == '' then adminLabel = 'Admin' end
    if targetLabel == '' then targetLabel = 'Ismeretlen játékos' end
    if reason == '' then reason = 'Nincs megadva' end

    local segments = {
        rich(adminLabel, 'admin'),
        rich(' ' .. (cfg.jailActionText or 'AdminJailbe tette') .. ' '),
        rich(targetLabel, 'target'),
        rich(' játékost '),
        rich(tostring(minutes), 'time'),
        rich(' ' .. (cfg.jailUnit or 'percre') .. '.\n'),
        rich((cfg.reasonLabel or 'Indok:') .. ' ', 'white'),
        rich(reason, 'reason')
    }

    sendPanel(target or -1, {
        type = 'jail',
        icon = cfg.adminIcon or 'assets/admin.svg',
        text = ('%s %s %s játékost %s %s.\n%s %s'):format(adminLabel, cfg.jailActionText or 'AdminJailbe tette', targetLabel, tostring(minutes), cfg.jailUnit or 'percre', cfg.reasonLabel or 'Indok:', reason),
        segments = segments,
        duration = cfg.duration
    })
end

local function sendAdminKick(targetLabel, adminLabel, reason, target)
    local cfg = Config.AdminMessages or {}
    if cfg.enabled == false then return end

    targetLabel = trim(targetLabel)
    adminLabel = trim(adminLabel)
    reason = trim(reason)

    if targetLabel == '' then targetLabel = 'Ismeretlen játékos' end
    if adminLabel == '' then adminLabel = 'Admin' end
    if reason == '' then reason = 'Nincs megadva' end

    local segments = {
        rich(targetLabel, 'target'),
        rich(' ' .. (cfg.kickText or 'ki lett rúgva a szerverről') .. ' '),
        rich(adminLabel, 'admin'),
        rich(' ' .. (cfg.byText or 'által.') .. '\n'),
        rich((cfg.reasonLabel or 'Indok:') .. ' ', 'white'),
        rich(reason, 'reason')
    }

    sendPanel(target or -1, {
        type = 'kick',
        icon = cfg.kickIcon or 'assets/kick.svg',
        text = ('%s %s %s %s\n%s %s'):format(targetLabel, cfg.kickText or 'ki lett rúgva a szerverről', adminLabel, cfg.byText or 'által.', cfg.reasonLabel or 'Indok:', reason),
        segments = segments,
        duration = cfg.duration
    })
end

local function showInventoryNotification(target, codeOrText, msgType)
    local cfg = Config.InventoryNotifications or {}
    if cfg.enabled == false then return end

    local key = tostring(codeOrText or 'default')
    local text = (cfg.errors and cfg.errors[key]) or key
    if text == '' then text = cfg.errors and cfg.errors.default or 'A művelet nem sikerült.' end

    local notifyType = msgType or (key == 'busy' and 'wait' or 'inventory')
    local icon = notifyType == 'wait' and (cfg.waitIcon or 'assets/wait.svg') or (cfg.icon or 'assets/inventory.svg')

    notify(tonumber(target) or source or -1, {
        type = notifyType,
        icon = icon,
        text = text,
        duration = cfg.duration
    })
end

local function normalizeStorage(storage)
    storage = lower(storage)
    if storage == 'glove' or storage == 'glovebox' or storage == 'kesztyutarto' or storage == 'kesztyűtartó' then
        return 'glovebox'
    end
    if storage == 'trunk' or storage == 'boot' or storage == 'csomagtarto' or storage == 'csomagtartó' then
        return 'trunk'
    end
    return storage ~= '' and storage or 'glovebox'
end

local function getStorageCfg(storage)
    local vehicleCfg = Config.VehicleActions or {}
    storage = normalizeStorage(storage)
    local storages = vehicleCfg.storages or {}
    return storage, storages[storage] or storages.glovebox or { into = 'tárolójába', from = 'tárolójából', opened = 'belenézett egy jármű tárolójába' }
end

local function sanitizeVehicleLabel(label)
    label = trim(tostring(label or ''))
    if label == '' then return 'jármű' end
    return label
end

local function sendVehicleAction(originSource, message, overheadMessage)
    originSource = tonumber(originSource)
    if not originSource or not GetPlayerName(originSource) then return end
    if not Config.VehicleActions or not Config.VehicleActions.enabled then return end

    local vehicleCfg = Config.VehicleActions
    local distance = tonumber(vehicleCfg.distance or Config.ActionMessages.proximityDistance) or 22.0
    if Config.Overhead and Config.Overhead.distance and Config.Overhead.distance > distance then
        distance = Config.Overhead.distance
    end

    local targets = getNearbyPlayersFromSource(originSource, distance)
    sendProximity(originSource, ('** %s **'):format(message), vehicleCfg.type or 'purple', originSource, targets, {
        avatarSide = vehicleCfg.avatarSide or 'left',
        duration = vehicleCfg.duration or Config.ActionMessages.duration
    })

    if vehicleCfg.showOverhead ~= false then
        sendOverhead(targets, originSource, ('** %s **'):format(overheadMessage or message), 'me', vehicleCfg.type or 'purple')
    end
end

local function vehicleCooldown(source, action, cooldown)
    source = tonumber(source)
    if not source then return false end
    cooldown = tonumber(cooldown or 800) or 800
    local key = tostring(source) .. ':' .. tostring(action or 'action')
    local now = currentTimeMs()
    if vehicleActionCooldowns[key] and (now - vehicleActionCooldowns[key]) < cooldown then return false end
    vehicleActionCooldowns[key] = now
    return true
end

local function sendVehicleStorageOpen(originSource, storage)
    if not vehicleCooldown(originSource, 'open:' .. tostring(storage), 900) then return end
    local _, storageCfg = getStorageCfg(storage)
    sendVehicleAction(originSource, storageCfg.opened or 'belenézett egy jármű tárolójába')
end

local function sendVehicleStorageItem(originSource, action, storage, vehicleLabel, itemLabel, level)
    if not vehicleCooldown(originSource, 'item:' .. tostring(action) .. ':' .. tostring(storage), 450) then return end
    local vehicleCfg = Config.VehicleActions or {}
    local _, storageCfg = getStorageCfg(storage)
    local name = getName(originSource)
    local label = sanitizeVehicleLabel(vehicleLabel)
    itemLabel = trim(itemLabel)
    if itemLabel == '' then itemLabel = 'Ismeretlen tárgy' end
    level = trim(level)
    if level == '' then level = vehicleCfg.defaultLevel or 'Low' end

    local template
    local storageText
    if action == 'take' or action == 'remove' or action == 'out' then
        template = vehicleCfg.itemTakeTemplate or '[%s] %s kivett egy tárgyat egy %s %s (%s)'
        storageText = storageCfg.from or 'tárolójából'
    else
        template = vehicleCfg.itemPutTemplate or '[%s] %s berakott egy tárgyat egy %s %s (%s)'
        storageText = storageCfg.into or 'tárolójába'
    end

    local text
    if vehicleCfg.includeLevel == false then
        text = template:gsub('%[%s*%%s%s*%]%s*', ''):format(name, label, storageText, itemLabel)
    else
        text = template:format(level, name, label, storageText, itemLabel)
    end

    sendVehicleAction(originSource, text)
end

local function sendVehicleLockAction(originSource, vehicleLabel, locked)
    if not vehicleCooldown(originSource, 'lock:' .. tostring(vehicleLabel), 900) then return end
    local vehicleCfg = Config.VehicleActions or {}
    local name = getName(originSource)
    local label = sanitizeVehicleLabel(vehicleLabel)
    local template = locked == false and vehicleCfg.unlockTemplate or vehicleCfg.lockTemplate
    template = template or '%s bezárta egy %s zárját'
    sendVehicleAction(originSource, template:format(name, label))
end

local function sendVehicleTarpAction(originSource, vehicleLabel)
    if not vehicleCooldown(originSource, 'tarp:' .. tostring(vehicleLabel), 900) then return end
    local vehicleCfg = Config.VehicleActions or {}
    local name = getName(originSource)
    local template = vehicleCfg.tarpTemplate or '%s ráhúzta a ponyvát egy járműre'
    sendVehicleAction(originSource, template:format(name, sanitizeVehicleLabel(vehicleLabel)))
end


local function normalizePlate(plate)
    return trim(tostring(plate or '')):upper()
end

local function cacheVehicleLabel(plate, label)
    local key = normalizePlate(plate)
    label = sanitizeVehicleLabel(label)
    if key ~= '' and label ~= 'jármű' then
        vehicleLabels[key] = label
    end
end

local function getCachedVehicleLabel(plate, fallback)
    local key = normalizePlate(plate)
    if key ~= '' and vehicleLabels[key] then
        return vehicleLabels[key]
    end
    return sanitizeVehicleLabel(fallback or plate or 'jármű')
end

local function getOxItemLabel(itemName, fallback)
    itemName = tostring(itemName or '')
    if itemName == '' then return sanitizeVehicleLabel(fallback or 'Ismeretlen tárgy') end

    if GetResourceState('ox_inventory') == 'started' then
        local ok, items = pcall(function()
            return exports.ox_inventory:Items()
        end)
        if ok and type(items) == 'table' then
            local def = items[itemName] or items[lower(itemName)]
            if type(def) == 'table' and def.label and def.label ~= '' then
                return tostring(def.label)
            end
        end
    end

    return tostring(fallback or itemName)
end

local function getWorldItemLabel(item)
    if type(item) == 'table' then
        local label = item.label or item.itemLabel
        local count = tonumber(item.count or item.amount or 1) or 1
        if not label or label == '' then
            label = getOxItemLabel(item.name or item.item, item.name or item.item)
        end
        if count > 1 and Config.AutoIntegrations and Config.AutoIntegrations.worldItems and Config.AutoIntegrations.worldItems.showCount then
            return ('%sx %s'):format(count, label)
        end
        return tostring(label)
    end
    return getOxItemLabel(item, item)
end

local function sendWorldItemAction(originSource, action, item)
    originSource = tonumber(originSource)
    if not originSource or not GetPlayerName(originSource) then return end

    local cfg = Config.AutoIntegrations and Config.AutoIntegrations.worldItems or {}
    if cfg.enabled == false then return end

    local name = getName(originSource)
    local itemLabel = getWorldItemLabel(item)
    local template = action == 'pickup' and (cfg.pickupTemplate or '%s felvett egy tárgyat a földről (%s)') or (cfg.dropTemplate or '%s lerakott egy tárgyat a földre (%s)')
    local text = template:format(name, itemLabel)
    local msgType = cfg.type or Config.ActionMessages.meType or 'purple'
    local distance = tonumber(cfg.distance or Config.ActionMessages.proximityDistance) or 22.0
    if Config.Overhead and Config.Overhead.distance and Config.Overhead.distance > distance then
        distance = Config.Overhead.distance
    end

    local targets = getNearbyPlayersFromSource(originSource, distance)
    sendProximity(originSource, ('** %s **'):format(text), msgType, originSource, targets, {
        avatarSide = cfg.avatarSide or 'left',
        duration = cfg.duration or Config.ActionMessages.duration
    })

    if cfg.showOverhead ~= false then
        local overheadText = action == 'pickup'
            and (('felvett egy tárgyat a földről (%s)'):format(itemLabel))
            or (('lerakott egy tárgyat a földre (%s)'):format(itemLabel))
        sendOverhead(targets, originSource, ('** %s **'):format(overheadText), 'me', msgType)
    end
end

local function shouldUseOxFallback()
    local cfg = Config.AutoIntegrations and Config.AutoIntegrations.oxInventory
    return cfg and cfg.enabled and cfg.fallbackNetEvents == true
end

local function handleVehicleStorageMoved(src, payload)
    payload = payload or {}
    src = tonumber(src or payload.source)
    if not src or not GetPlayerName(src) then return end

    local action = payload.action or payload.direction or 'put'
    local storage = payload.storage or payload.inventoryType or payload.type or 'glovebox'
    local plate = payload.plate or payload.vehiclePlate
    local vehicleLabel = payload.vehicleLabel or payload.vehicleName or getCachedVehicleLabel(plate, plate)
    local itemLabel = payload.itemLabel or payload.label or getOxItemLabel(payload.item or payload.itemName or payload.name, payload.item or payload.itemName or payload.name)
    local level = payload.level or payload.quality or (Config.VehicleActions and Config.VehicleActions.defaultLevel) or 'Low'

    sendVehicleStorageItem(src, action, storage, vehicleLabel, itemLabel, level)
end

local function handleVehicleStorageOpened(src, payload)
    payload = payload or {}
    src = tonumber(src or payload.source)
    if not src or not GetPlayerName(src) then return end
    if payload.plate and payload.vehicleLabel then
        cacheVehicleLabel(payload.plate, payload.vehicleLabel)
    end
    sendVehicleStorageOpen(src, payload.storage or payload.inventoryType or payload.type or 'glovebox')
end

-- Sikeres inventory/world-item események. Ezek akkor futnak, ha az inventory resource emiteli őket.
AddEventHandler('ox_inventory:server:vehicleStorageOpened', function(src, payload)
    local cfg = Config.AutoIntegrations and Config.AutoIntegrations.oxInventory
    if cfg and cfg.enabled == false then return end
    handleVehicleStorageOpened(src, payload)
end)

AddEventHandler('ox_inventory:server:vehicleStorageItemMoved', function(src, payload)
    local cfg = Config.AutoIntegrations and Config.AutoIntegrations.oxInventory
    if cfg and cfg.enabled == false then return end
    handleVehicleStorageMoved(src, payload)
end)

AddEventHandler('ox_inventory:server:worldItemDropped', function(src, item)
    sendWorldItemAction(src, 'drop', item)
end)

AddEventHandler('ox_inventory:server:worldItemPickedUp', function(src, item)
    sendWorldItemAction(src, 'pickup', item)
end)

-- Fallback net-event figyelés régebbi / nem patchelt inventoryhoz.
RegisterNetEvent('ox_inventory:server:openVehicleInventory', function(plate, inventoryType)
    if not shouldUseOxFallback() then return end
    handleVehicleStorageOpened(source, { plate = plate, storage = inventoryType })
end)

RegisterNetEvent('ox_inventory:server:moveToVehicle', function(plate, inventoryType, itemName, count)
    if not shouldUseOxFallback() then return end
    handleVehicleStorageMoved(source, {
        action = 'put', plate = plate, storage = inventoryType, item = itemName, count = count
    })
end)

RegisterNetEvent('ox_inventory:server:moveFromVehicle', function(plate, inventoryType, itemName, count)
    if not shouldUseOxFallback() then return end
    handleVehicleStorageMoved(source, {
        action = 'take', plate = plate, storage = inventoryType, item = itemName, count = count
    })
end)

RegisterNetEvent('ox_inventory:server:dropItem', function(itemName, count)
    if not shouldUseOxFallback() then return end
    sendWorldItemAction(source, 'drop', { name = itemName, count = count })
end)

RegisterNetEvent('realrpg_chat:server:normalMessage', function(message)
    local source = source
    if type(message) ~= 'string' then return end
    message = trim(message)
    if message == '' or message:sub(1, 1) == '/' then return end

    local maxLength = tonumber(Config.ChatInput.maxLength or 180) or 180
    if #message > maxLength then
        message = message:sub(1, maxLength)
    end

    local rpName = getName(source)
    sendProximity(source, ('** %s mondja: %s **'):format(rpName, message), 'purple')
end)

AddEventHandler('chatMessage', function(source, name, message)
    CancelEvent()
    if not message or message == '' or message:sub(1, 1) == '/' then return end

    local rpName = getName(source)
    sendProximity(source, ('** %s mondja: %s **'):format(rpName, message), 'purple')
end)

RegisterCommand(Config.Commands.me, function(source, args)
    if source == 0 then return end
    sendRpAction(source, 'me', table.concat(args, ' '))
end, false)

RegisterCommand(Config.Commands.doo, function(source, args)
    if source == 0 then return end
    sendRpAction(source, 'do', table.concat(args, ' '))
end, false)

RegisterCommand(Config.Commands.try, function(source, args)
    if source == 0 then return end
    local msg = trim(table.concat(args, ' '))
    local success = math.random(1, 2) == 1 and 'sikerült' or 'nem sikerült'
    if msg == '' then
        msg = success
    else
        msg = msg .. ' - ' .. success
    end
    sendRpAction(source, 'try', msg)
end, false)

RegisterCommand(Config.Commands.sms, function(source, args)
    if source == 0 then return end
    local target = tonumber(args[1])
    table.remove(args, 1)
    local msg = table.concat(args, ' ')
    if not target or msg == '' or not GetPlayerName(target) then return end

    local senderName = getName(source)
    sendSmsReceived(target, senderName)
end, false)

RegisterCommand(Config.Commands.ooc or 'b', function(source, args)
    if source == 0 then return end
    sendOocMessage(source, table.concat(args, ' '))
end, false)

RegisterCommand(Config.Commands.oocAlias or 'ooc', function(source, args)
    if source == 0 then return end
    sendOocMessage(source, table.concat(args, ' '))
end, false)


RegisterCommand(Config.Commands.mapdemo or 'mapdemo', function(source)
    if source == 0 then return end
    showMapMarked(source)
    SetTimeout(280, function()
        showAirBorderCrossed(source)
    end)
end, false)

RegisterCommand(Config.Commands.findlydemo or 'findlydemo', function(source)
    if source == 0 then return end
    showFindlyAdBroadcast(source)
end, false)


RegisterCommand(Config.Commands.chatrefdemo or 'chatrefdemo', function(source)
    if source == 0 then return end
    sendAdminJail('Admin 1 Takama', 'Jeffry Gomes', 120, 'OOC stílus')
    SetTimeout(220, function()
        sendAdminJail('Admin 1 Takama', 'Marcus Keneway', 120, 'MG')
    end)
    SetTimeout(440, function()
        sendAdminKick('Sergio Dolen', 'Admin 1 Takama', 'AFK')
    end)
    SetTimeout(660, function()
        sendRpAction(source, 'me', 'ivott valamit (Rainé ásványvíz)')
    end)
    SetTimeout(880, function()
        showInventoryNotification(source, 'busy', 'wait')
    end)
    SetTimeout(1100, function()
        showInventoryNotification(source, 'slot', 'inventory')
    end)
    SetTimeout(1320, function()
        sendVehicleStorageOpen(source, 'glovebox')
    end)
    SetTimeout(1540, function()
        sendVehicleStorageItem(source, 'put', 'glovebox', 'RUNE Cheburek 1200', 'Meth (2g)', 'Low')
    end)
    SetTimeout(1760, function()
        sendVehicleLockAction(source, 'RUNE Cheburek 1200', true)
    end)
    SetTimeout(1980, function()
        sendVehicleTarpAction(source, 'RUNE Cheburek 1200')
    end)
end, false)

RegisterNetEvent('realrpg_chat:server:rpAction', function(kind, message)
    local src = source
    if kind ~= 'me' and kind ~= 'do' and kind ~= 'try' then kind = 'me' end
    sendRpAction(src, kind, message)
end)

RegisterNetEvent('realrpg_chat:server:smsReceived', function(senderName)
    sendSmsReceived(source, senderName)
end)


RegisterNetEvent('realrpg_chat:server:systemNotification', function(text, icon, duration)
    showSystemNotification(source, tostring(text or ''), icon, duration)
end)

RegisterNetEvent('realrpg_chat:server:mapMarked', function()
    showMapMarked(source)
end)

RegisterNetEvent('realrpg_chat:server:airBorderCrossed', function()
    showAirBorderCrossed(source)
end)

RegisterNetEvent('realrpg_chat:server:findlyAdBroadcast', function()
    showFindlyAdBroadcast(source)
end)

RegisterNetEvent('realrpg_chat:server:findlyAdPosted', function()
    showFindlyAdBroadcast(source)
end)

-- Ha a Findly hirdetés feladása szerver oldalon dől el (pl. adatbázis mentés után),
-- ezek a Config.SystemNotifications.Findly.serverEvents alapján regisztrált eventek.
CreateThread(function()
    local cfg = Config.SystemNotifications and Config.SystemNotifications.Findly
    if not cfg or not cfg.enabled then return end

    for _, eventName in ipairs(cfg.serverEvents or {}) do
        if eventName ~= 'realrpg_chat:server:findlyAdPosted' then
            RegisterNetEvent(eventName, function()
                showFindlyAdBroadcast(source)
            end)
        end
    end
end)

RegisterNetEvent('realrpg_chat:server:phoneState', function(isOpen)
    local src = source
    if not Config.Integrations.Phone.enabled then return end

    isOpen = isOpen == true
    if phoneStates[src] == isOpen then return end
    phoneStates[src] = isOpen

    local modelName = Config.Integrations.Phone.modelName or 'RealPhone 17 Pro Max'
    local template = isOpen and Config.Integrations.Phone.openText or Config.Integrations.Phone.closeText
    local text = (template or '%s'):format(modelName)
    sendRpAction(src, 'me', text)
end)

RegisterNetEvent('realrpg_chat:server:seatbeltState', function(isOn)
    local src = source
    if not Config.Integrations.Seatbelt.enabled then return end

    isOn = isOn == true
    if seatbeltStates[src] == isOn then return end
    seatbeltStates[src] = isOn

    local text = isOn and Config.Integrations.Seatbelt.onText or Config.Integrations.Seatbelt.offText
    sendRpAction(src, 'me', text)
end)


RegisterNetEvent('realrpg_chat:server:phoneRinging', function(callerName)
    sendPhoneRinging(source, callerName)
end)

RegisterNetEvent('realrpg_chat:server:inventoryNotify', function(codeOrText, msgType)
    showInventoryNotification(source, codeOrText, msgType)
end)

RegisterNetEvent('realrpg_chat:server:setVehicleLabel', function(plate, vehicleLabel)
    cacheVehicleLabel(plate, vehicleLabel)
end)

RegisterNetEvent('realrpg_chat:server:vehicleStorageOpen', function(storage, vehicleLabel, plate)
    if plate and vehicleLabel then cacheVehicleLabel(plate, vehicleLabel) end
    sendVehicleStorageOpen(source, storage)
end)

RegisterNetEvent('realrpg_chat:server:vehicleStorageItem', function(data)
    data = data or {}
    if data.plate and (data.vehicleLabel or data.vehicleName or data.vehicle) then
        cacheVehicleLabel(data.plate, data.vehicleLabel or data.vehicleName or data.vehicle)
    end
    local vehicleLabel = data.vehicle or data.vehicleLabel or data.vehicleName or getCachedVehicleLabel(data.plate, data.plate)
    local itemLabel = data.itemLabel or data.label or data.item
    sendVehicleStorageItem(source, data.action or 'put', data.storage or data.storageType or 'glovebox', vehicleLabel, itemLabel, data.level)
end)

RegisterNetEvent('realrpg_chat:server:vehicleLock', function(vehicleLabel, locked)
    sendVehicleLockAction(source, vehicleLabel, locked ~= false)
end)

RegisterNetEvent('realrpg_chat:server:vehicleLockByPlate', function(data)
    data = data or {}
    if data.plate and (data.vehicleLabel or data.vehicleName or data.vehicle) then
        cacheVehicleLabel(data.plate, data.vehicleLabel or data.vehicleName or data.vehicle)
    end

    local vehicleLabel = data.vehicleLabel or data.vehicleName or data.vehicle or getCachedVehicleLabel(data.plate, data.plate)
    sendVehicleLockAction(source, vehicleLabel, data.locked ~= false)
end)

RegisterNetEvent('realrpg_chat:server:qsVehicleLockState', function(data)
    data = data or {}
    if data.plate and (data.vehicleLabel or data.vehicleName or data.vehicle) then
        cacheVehicleLabel(data.plate, data.vehicleLabel or data.vehicleName or data.vehicle)
    end

    local vehicleLabel = data.vehicleLabel or data.vehicleName or data.vehicle or getCachedVehicleLabel(data.plate, data.plate)
    sendVehicleLockAction(source, vehicleLabel, data.locked ~= false)
end)

RegisterNetEvent('realrpg_chat:server:vehicleTarp', function(vehicleLabel)
    sendVehicleTarpAction(source, vehicleLabel)
end)

-- Ezek server-resource felől is hívható események. Ne kliensről használd admin üzenetre.
RegisterNetEvent('realrpg_chat:server:adminJailMessage', function(adminLabel, targetLabel, minutes, reason)
    if source and source ~= 0 then return end
    sendAdminJail(adminLabel, targetLabel, minutes, reason)
end)

RegisterNetEvent('realrpg_chat:server:kickMessage', function(targetLabel, adminLabel, reason)
    if source and source ~= 0 then return end
    sendAdminKick(targetLabel, adminLabel, reason)
end)

AddEventHandler('playerDropped', function()
    local src = source
    phoneStates[src] = nil
    seatbeltStates[src] = nil
    for key in pairs(itemUseCooldowns) do
        if key:sub(1, #tostring(src) + 1) == tostring(src) .. ':' then
            itemUseCooldowns[key] = nil
        end
    end
    for key in pairs(vehicleActionCooldowns) do
        if key:sub(1, #tostring(src) + 1) == tostring(src) .. ':' then
            vehicleActionCooldowns[key] = nil
        end
    end
end)


RegisterNetEvent('realrpg_chat:server:itemUsed', function(itemName, itemLabel)
    local src = source
    if type(itemName) ~= 'string' or itemName == '' then return end
    sendItemUseAction(src, {
        name = itemName,
        label = itemLabel or itemName,
        metadata = {}
    })
end)

CreateThread(function()
    Wait(1500)
    registerOxItemUseHook()
end)

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName == 'ox_inventory' then
        Wait(1500)
        registerOxItemUseHook()
    end
end)

local function roundMoney(value)
    value = tonumber(value or 0) or 0
    local mode = Config.Payment.roundMode or 'floor'

    if mode == 'ceil' then
        return math.ceil(value)
    elseif mode == 'round' then
        return math.floor(value + 0.5)
    end

    return math.floor(value)
end

local function depositTax(finalTax)
    finalTax = tonumber(finalTax or 0) or 0
    if finalTax <= 0 then return true end
    if not Config.Payment.depositTaxToAccount then return true end

    local accountName = Config.Payment.taxAccount
    if not accountName or accountName == '' then return false end

    local deposited = false

    -- ESX Legacy / esx_addonaccount támogatás society accountokhoz.
    TriggerEvent('esx_addonaccount:getSharedAccount', accountName, function(account)
        if account and account.addMoney then
            account.addMoney(finalTax)
            deposited = true
        end
    end)

    if not deposited then
        print(('[realrpg_chat] Figyelem: az adó nem lett society accountba betéve. Account: %s, összeg: %s'):format(tostring(accountName), tostring(finalTax)))
    end

    return deposited
end

local function calculatePayment(amount, source, xPlayer)
    local taxPercent = tonumber(Config.Payment.taxPercent or 0) or 0
    local tax = 0

    if Config.Payment.taxEnabled ~= false and taxPercent > 0 then
        tax = roundMoney(amount * (taxPercent / 100))
    end

    local hasClub = Config.PlayerHasClubDiscount(source, xPlayer)
    local discountPercent = tonumber(Config.Payment.clubDiscountPercent or 0) or 0
    local discount = 0

    if hasClub and discountPercent > 0 and tax > 0 then
        discount = roundMoney(tax * (discountPercent / 100))
    end

    local finalTax = math.max(0, tax - discount)
    local received = amount - finalTax

    return tax, discount, finalTax, received, hasClub
end

RegisterCommand(Config.Commands.pay, function(source, args)
    if source == 0 then return end

    local target = tonumber(args[1])
    local amount = tonumber(args[2])
    if not target or not amount or amount <= 0 or not GetPlayerName(target) then return end

    amount = math.floor(amount)

    local senderName, xSender = getName(source)
    local _, xTarget = getName(target)
    if not xSender or not xTarget then return end

    local money = xSender.getMoney and xSender.getMoney() or 0
    if money < amount then
        notify(source, { text = '** Nincs nálad ennyi készpénz. **', type = 'red', source = source })
        return
    end

    local tax, discount, finalTax, received, hasClub = calculatePayment(amount, source, xSender)
    if not Config.Payment.allowNegative then
        received = math.max(0, received)
    end

    xSender.removeMoney(amount)
    xTarget.addMoney(received)
    depositTax(finalTax)

    local payload = {
        sender = senderName,
        amount = amount,
        tax = tax,
        discountPercent = Config.Payment.clubDiscountPercent,
        discount = discount,
        finalTax = finalTax,
        received = received,
        currency = Config.Payment.currency,
        clubLabel = Config.Payment.clubLabel or 'RealRPG Club',
        showClubLine = Config.Payment.showClubLine and hasClub
    }

    showPayment(target, payload)

    sendProximity(source, ('** %s átadott egy kis pénz neki: %s **'):format(senderName, Config.GetDisplayName(target, xTarget)), 'purple')
end, false)

RegisterNetEvent('realrpg_chat:server:action', function(text, msgType)
    local source = source
    if type(text) ~= 'string' or text == '' then return end
    sendProximity(source, text, msgType or 'purple')
end)

RegisterNetEvent('realrpg_chat:server:paymentNotify', function(target, data)
    if not target or not data then return end
    showPayment(tonumber(target), data)
end)

exports('SendActionMessage', function(target, data)
    notify(target or -1, data or {})
end)

exports('SendPaymentNotification', function(target, data)
    showPayment(target, data or {})
end)

exports('SendMeMessage', function(source, message)
    sendRpAction(tonumber(source), 'me', message)
end)

exports('SendDoMessage', function(source, message)
    sendRpAction(tonumber(source), 'do', message)
end)

exports('SendOocMessage', function(source, message)
    sendOocMessage(tonumber(source), message)
end)

exports('SendSmsReceived', function(target, senderName)
    sendSmsReceived(tonumber(target), senderName)
end)

exports('ShowSystemNotification', function(target, text, icon, duration)
    showSystemNotification(tonumber(target), tostring(text or ''), icon, duration)
end)

exports('ShowMapMarked', function(target)
    showMapMarked(tonumber(target))
end)

exports('ShowAirBorderCrossed', function(target)
    showAirBorderCrossed(tonumber(target))
end)

-- Findly hirdetés feladás. Ha nem adsz meg posterSource-t, mindenkinek kiírja (broadcast módban),
-- ha a Config.SystemNotifications.Findly.broadcast = false, csak a megadott játékosnak jelenik meg.
exports('ShowFindlyAdPosted', function(posterSource)
    showFindlyAdBroadcast(tonumber(posterSource))
end)


exports('SendPhoneRinging', function(target, callerName)
    sendPhoneRinging(tonumber(target), callerName)
end)

exports('ShowInventoryNotification', function(target, codeOrText, msgType)
    showInventoryNotification(tonumber(target), codeOrText, msgType)
end)

exports('SetVehicleLabel', function(plate, vehicleLabel)
    cacheVehicleLabel(plate, vehicleLabel)
end)

exports('SendAdminJailMessage', function(adminLabel, targetLabel, minutes, reason, target)
    sendAdminJail(adminLabel, targetLabel, minutes, reason, target and tonumber(target) or nil)
end)

exports('SendKickMessage', function(targetLabel, adminLabel, reason, target)
    sendAdminKick(targetLabel, adminLabel, reason, target and tonumber(target) or nil)
end)

exports('SendVehicleStorageOpen', function(source, storage)
    sendVehicleStorageOpen(tonumber(source), storage)
end)

exports('SendVehicleStorageItem', function(source, action, storage, vehicleLabel, itemLabel, level)
    sendVehicleStorageItem(tonumber(source), action, storage, vehicleLabel, itemLabel, level)
end)

exports('SendVehicleLockMessage', function(source, vehicleLabel, locked)
    sendVehicleLockAction(tonumber(source), vehicleLabel, locked ~= false)
end)

exports('SendVehicleLockByPlate', function(source, plate, locked, vehicleLabel)
    source = tonumber(source)
    if not source then return false end
    if plate and vehicleLabel then cacheVehicleLabel(plate, vehicleLabel) end
    local label = vehicleLabel or getCachedVehicleLabel(plate, plate)
    sendVehicleLockAction(source, label, locked ~= false)
    return true
end)

exports('ReportVehicleLockState', function(source, data)
    source = tonumber(source)
    if not source then return false end
    data = data or {}
    if data.plate and (data.vehicleLabel or data.vehicleName or data.vehicle) then
        cacheVehicleLabel(data.plate, data.vehicleLabel or data.vehicleName or data.vehicle)
    end
    local label = data.vehicleLabel or data.vehicleName or data.vehicle or getCachedVehicleLabel(data.plate, data.plate)
    sendVehicleLockAction(source, label, data.locked ~= false)
    return true
end)

exports('SendVehicleTarpMessage', function(source, vehicleLabel)
    sendVehicleTarpAction(tonumber(source), vehicleLabel)
end)

exports('SendItemUseMessage', function(source, itemName, itemLabel)
    sendItemUseAction(tonumber(source), {
        name = itemName,
        label = itemLabel or itemName,
        metadata = {}
    })
end)
