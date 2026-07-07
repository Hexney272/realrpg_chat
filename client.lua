local ESX = exports['es_extended']:getSharedObject()
local uiReady = false
local chatOpen = false

local overheadMessages = {}
local overheadUiShown = false
local lastSeatbeltState = nil
local lastPhoneState = nil
local lastSeatbeltSent = 0
local lastPhoneSent = 0
local lastSmsSent = 0
local lastPhoneRingSent = 0
local lastVehicleLockSent = 0
local lastVehicleLockStates = {}
local lastSystemNotificationSent = {}
local lastWaypointActive = false
local lastWaypointCoords = nil
local ignoredInitialWaypoint = false
local runtimeCommandSuggestions = {}

local function sendUI(action, data)
    SendNUIMessage({ action = action, data = data or {} })
end

-- Avatar cache: a ped headshot elkapása natívval (RegisterPedheadshot) nem 100%-ban megbízható
-- (streaming/textúra timing miatt simán elbukhat), ezért gyorsítótárazzuk játékosonként.
-- Így egy sikertelen elkapás sem hagyja avatar nélkül a következő üzeneteket, és nem kell
-- minden egyes chat/action üzenetnél újra elkapni a képet (ami maga is instabilitást okozhat).
local avatarCache = {} -- [serverId] = { url = string, capturedAt = ms }
local AVATAR_CACHE_TTL = 45000       -- ennyi ideig tekintjük "frissnek" a gyorsítótárazott avatart
local AVATAR_CAPTURE_TIMEOUT = 2500  -- ennyit várunk a headshot elkészülésére (natív limit miatt fontos elég nagynak lennie)
local AVATAR_PED_WAIT_TIMEOUT = 600  -- ha a ped még nincs streamelve, ennyit várunk rá mielőtt feladjuk

local function capturePedHeadshot(ped)
    local handle
    if RegisterPedheadshotTransparent then
        handle = RegisterPedheadshotTransparent(ped)
    else
        handle = RegisterPedheadshot(ped)
    end

    if not handle or handle == 0 then return nil end

    local timeout = GetGameTimer() + AVATAR_CAPTURE_TIMEOUT
    while not IsPedheadshotReady(handle) and GetGameTimer() < timeout do
        Wait(0)
    end

    if IsPedheadshotReady(handle) and IsPedheadshotValid(handle) then
        local txd = GetPedheadshotTxdString(handle)
        SetTimeout(15000, function()
            UnregisterPedheadshot(handle)
        end)
        return ('https://nui-img/%s/%s'):format(txd, txd)
    end

    UnregisterPedheadshot(handle)
    return nil
end

local function getPedHeadshot(serverId)
    serverId = tonumber(serverId)
    if not serverId then return nil end

    local cached = avatarCache[serverId]
    local now = GetGameTimer()

    -- Ha van elég friss gyorsítótárazott kép, azt adjuk vissza: gyorsabb és megbízhatóbb,
    -- mint minden üzenetnél újra elkapni a headshotot.
    if cached and cached.url and (now - cached.capturedAt) < AVATAR_CACHE_TTL then
        return cached.url
    end

    local player = GetPlayerFromServerId(serverId)
    local ped = (player ~= -1) and GetPlayerPed(player) or nil

    -- Ha a játékos pedje még nincs streamelve nálunk (pl. most tűnt fel / most jött vissza
    -- hatótávolságba), adjunk neki egy rövid türelmi időt, mielőtt feladnánk.
    if not ped or ped == 0 or not DoesEntityExist(ped) then
        local waitTimeout = now + AVATAR_PED_WAIT_TIMEOUT
        while (not ped or ped == 0 or not DoesEntityExist(ped)) and GetGameTimer() < waitTimeout do
            Wait(0)
            player = GetPlayerFromServerId(serverId)
            ped = (player ~= -1) and GetPlayerPed(player) or nil
        end
    end

    if not ped or ped == 0 or not DoesEntityExist(ped) then
        -- Nem sikerült elérni a pedet. Inkább a korábbi (akár már lejárt) gyorsítótárazott
        -- avatart adjuk vissza, mint semmit.
        return cached and cached.url or nil
    end

    local url = capturePedHeadshot(ped)
    if url then
        avatarCache[serverId] = { url = url, capturedAt = GetGameTimer() }
        return url
    end

    -- Sikertelen elkapás ellenére, ha van korábbi jó képünk, azt adjuk vissza a generikus
    -- helyettesítő ikon helyett.
    return cached and cached.url or nil
end

-- Időnkénti takarítás: azoknak a szerver ID-knak a gyorsítótárát töröljük, akik már nincsenek a szerveren.
CreateThread(function()
    while true do
        Wait(60000)
        local online = {}
        for _, playerId in ipairs(GetPlayers()) do
            online[tonumber(playerId)] = true
        end
        for serverId in pairs(avatarCache) do
            if not online[serverId] then
                avatarCache[serverId] = nil
            end
        end
    end
end)

local function addActionMessage(data)
    data = data or {}
    if not data.avatar and data.source then
        data.avatar = getPedHeadshot(data.source)
    end
    data.duration = data.duration or Config.ActionMessages.duration
    sendUI('addActionMessage', data)
end



local function buildCommandSuggestions()
    local suggestions = {}
    local seen = {}

    local function addSuggestion(name, help, params)
        if type(name) ~= 'string' or name == '' then return end
        name = name:gsub('^/', '')
        local key = string.lower(name)
        if seen[key] then return end
        seen[key] = true
        suggestions[#suggestions + 1] = {
            name = name,
            help = help or '',
            params = params or {}
        }
    end

    for _, item in ipairs(Config.CommandSuggestions or {}) do
        addSuggestion(item.name, item.help, item.params)
    end

    for _, item in pairs(runtimeCommandSuggestions or {}) do
        addSuggestion(item.name, item.help, item.params)
    end

    local ok, commands = pcall(GetRegisteredCommands)
    if ok and type(commands) == 'table' then
        for _, command in ipairs(commands) do
            if type(command) == 'table' and type(command.name) == 'string' then
                addSuggestion(command.name, '', {})
            end
        end
    end

    table.sort(suggestions, function(a, b)
        return tostring(a.name) < tostring(b.name)
    end)

    return suggestions
end

local function showSystemNotification(key, text, icon, duration)
    local cfg = Config.SystemNotifications
    if not cfg or not cfg.enabled then return end

    key = tostring(key or text or 'system')
    local now = GetGameTimer()
    local cooldown = tonumber(cfg.cooldown or 900) or 900
    if lastSystemNotificationSent[key] and (now - lastSystemNotificationSent[key]) < cooldown then
        return
    end
    lastSystemNotificationSent[key] = now

    addActionMessage({
        type = cfg.type or 'system',
        text = tostring(text or ''),
        icon = icon or 'assets/phone.svg',
        duration = duration or cfg.duration
    })
end

local function showMapMarkedNotification()
    local cfg = Config.SystemNotifications and Config.SystemNotifications.Map
    if not cfg or not cfg.enabled then return end
    showSystemNotification('mapMarked', cfg.message, cfg.icon, cfg.duration)
end

local function showAirBorderNotification()
    local cfg = Config.SystemNotifications and Config.SystemNotifications.AirBorder
    if not cfg or not cfg.enabled then return end
    showSystemNotification('airBorder', cfg.message, cfg.icon, cfg.duration)
end

-- Findly (Quasar Smartphone V3 piactér app) hirdetés feladás értesítés.
-- Sárga hátterű, fekete szövegű buborék: [Findly] - Új hirdetés
--
-- Mindig a szerverre küldjük (nem írjuk ki kliens oldalon direktben), mert a
-- Config.SystemNotifications.Findly.requirePhone telefon-ellenőrzést a szerver végzi el
-- (broadcast és poster-only módban is), a kliens sosem tudja megbízhatóan ellenőrizni,
-- kinek van/nincs telefonja.
local function showFindlyAdNotification()
    local cfg = Config.SystemNotifications and Config.SystemNotifications.Findly
    if not cfg or not cfg.enabled then return end

    TriggerServerEvent('realrpg_chat:server:findlyAdBroadcast')
end

RegisterNUICallback('ready', function(_, cb)
    uiReady = true

    local chatConfig = {}
    for key, value in pairs(Config.ChatInput or {}) do
        chatConfig[key] = value
    end
    chatConfig.suggestions = buildCommandSuggestions()

    sendUI('config', {
        ui = Config.UI,
        action = Config.ActionMessages,
        payment = Config.Payment,
        chat = chatConfig,
        overhead = Config.Overhead
    })
    cb('ok')
end)

local function refreshCommandSuggestions()
    if not uiReady then return end
    sendUI('setSuggestions', { suggestions = buildCommandSuggestions() })
end

-- Default FiveM chat kompatibilitás: ha más script chat:addSuggestion-t hív,
-- ebben a saját chat inputban is megjelenik.
RegisterNetEvent('chat:addSuggestion', function(commandName, help, params)
    if type(commandName) ~= 'string' then return end
    local name = commandName:gsub('^/', '')
    runtimeCommandSuggestions[string.lower(name)] = {
        name = name,
        help = help or '',
        params = params or {}
    }
    refreshCommandSuggestions()
end)

RegisterNetEvent('chat:addSuggestions', function(list)
    if type(list) ~= 'table' then return end
    for _, item in ipairs(list) do
        local name = item.name or item.command
        if type(name) == 'string' then
            name = name:gsub('^/', '')
            runtimeCommandSuggestions[string.lower(name)] = {
                name = name,
                help = item.help or item.description or '',
                params = item.params or {}
            }
        end
    end
    refreshCommandSuggestions()
end)

RegisterNetEvent('chat:removeSuggestion', function(commandName)
    if type(commandName) ~= 'string' then return end
    runtimeCommandSuggestions[string.lower(commandName:gsub('^/', ''))] = nil
    refreshCommandSuggestions()
end)


local function closeChat()
    chatOpen = false
    SetNuiFocus(false, false)
    if SetNuiFocusKeepInput then SetNuiFocusKeepInput(false) end
    sendUI('closeInput')
end

local function openChat()
    if chatOpen then return end
    if IsPauseMenuActive() then return end
    chatOpen = true
    SetNuiFocus(true, true)
    if SetNuiFocusKeepInput then SetNuiFocusKeepInput(false) end
    sendUI('openInput')
end

RegisterNUICallback('chatClose', function(_, cb)
    closeChat()
    cb('ok')
end)

RegisterNUICallback('chatSubmit', function(data, cb)
    data = data or {}
    local message = tostring(data.message or '')
    message = message:gsub('^%s+', ''):gsub('%s+$', '')

    closeChat()

    if message ~= '' then
        local maxLength = tonumber(Config.ChatInput.maxLength or 180) or 180
        if #message > maxLength then
            message = message:sub(1, maxLength)
        end

        if message:sub(1, 1) == '/' then
            ExecuteCommand(message:sub(2))
        else
            TriggerServerEvent('realrpg_chat:server:normalMessage', message)
        end
    end

    cb('ok')
end)

RegisterCommand('realrpg_chat_open', function()
    openChat()
end, false)

RegisterKeyMapping('realrpg_chat_open', 'RealRPG chat megnyitása', 'keyboard', Config.ChatInput.defaultKey or 'T')

CreateThread(function()
    while true do
        Wait(0)
        if not chatOpen and not IsPauseMenuActive() and IsControlJustPressed(0, 245) then
            openChat()
        end
        if chatOpen then
            DisableControlAction(0, 1, true)
            DisableControlAction(0, 2, true)
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 200, true)
        end
    end
end)

RegisterNetEvent('realrpg_chat:client:addAction', function(data)
    addActionMessage(data)
end)

RegisterNetEvent('realrpg_chat:client:showPayment', function(data)
    data = data or {}
    data.duration = data.duration or Config.Payment.duration
    sendUI('showPayment', data)
end)

RegisterNetEvent('realrpg_chat:client:clear', function()
    sendUI('clear')
end)


RegisterNetEvent('realrpg_chat:client:systemNotification', function(text, icon, duration)
    showSystemNotification(tostring(text or 'system'), text, icon, duration)
end)

RegisterNetEvent('realrpg_chat:client:mapMarked', function()
    showMapMarkedNotification()
end)

RegisterNetEvent('realrpg_chat:client:airBorderCrossed', function()
    showAirBorderNotification()
end)

RegisterNetEvent('realrpg_chat:client:findlyAdPosted', function()
    showFindlyAdNotification()
end)

-- Sok régi script chat:addMessage-t használ. Ezt is átfordítjuk a saját UI-ra.
RegisterNetEvent('chat:addMessage', function(message)
    if type(message) ~= 'table' then return end

    local args = message.args or {}
    local text = message.template or message.text

    if not text and #args > 0 then
        if #args == 1 then
            text = tostring(args[1])
        else
            local author = tostring(args[1])
            table.remove(args, 1)
            text = ('** %s %s **'):format(author, table.concat(args, ' '))
        end
    end

    if text and text ~= '' then
        addActionMessage({
            text = text,
            type = message.type or Config.ActionMessages.defaultType,
            color = message.color,
            multiline = message.multiline
        })
    end
end)

local function addOverheadMessage(data)
    if not Config.Overhead or not Config.Overhead.enabled then return end
    data = data or {}
    local serverId = tonumber(data.source)
    if not serverId then return end

    local duration = tonumber(data.duration or Config.Overhead.duration or 6500) or 6500
    local list = overheadMessages[serverId] or {}
    list[#list + 1] = {
        id = ('%s:%s:%s'):format(serverId, GetGameTimer(), math.random(1000, 9999)),
        text = tostring(data.text or ''),
        kind = data.kind or 'default',
        type = data.type or 'default',
        avatar = data.avatar or (Config.Overhead.avatar ~= false and getPedHeadshot(serverId) or nil),
        expires = GetGameTimer() + duration
    }

    local maxPerPlayer = tonumber(Config.Overhead.maxPerPlayer or 3) or 3
    while #list > maxPerPlayer do
        table.remove(list, 1)
    end

    overheadMessages[serverId] = list
end

RegisterNetEvent('realrpg_chat:client:addOverhead', function(data)
    addOverheadMessage(data)
end)

local function getOverheadColor(item)
    local colors = Config.Overhead.colors or {}
    local color = colors.default or { 255, 255, 255, 235 }

    if item.kind == 'me' then
        color = colors.me or color
    elseif item.kind == 'do' or item.type == 'red' then
        color = colors.doo or color
    elseif item.kind == 'try' then
        color = colors.try or color
    end

    return color[1] or 255, color[2] or 255, color[3] or 255, color[4] or 235
end

local function drawText3D(coords, text, item)
    local onScreen, x, y = World3dToScreen2d(coords.x, coords.y, coords.z)
    if not onScreen then return end

    local camCoords = GetGameplayCamCoords()
    local dist = #(camCoords - coords)
    local scale = (Config.Overhead.scale or 0.31) * (1.0 / math.max(dist, 1.0)) * 2.0
    scale = math.min(scale, 0.38)

    local r, g, b, a = getOverheadColor(item)

    if Config.Overhead.background then
        local textLength = string.len(text)
        local width = math.min(0.32, 0.010 + (textLength * 0.0047 * scale))
        local height = 0.022
        DrawRect(x, y + 0.011, width, height, 0, 0, 0, Config.Overhead.backgroundAlpha or 128)
    end

    SetTextScale(scale, scale)
    SetTextFont(Config.Overhead.font or 4)
    SetTextProportional(1)
    SetTextCentre(true)
    SetTextColour(r, g, b, a)
    SetTextDropshadow(0, 0, 0, 0, 190)
    SetTextEdge(1, 0, 0, 0, 140)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

local function clamp(value, minValue, maxValue)
    if value < minValue then return minValue end
    if value > maxValue then return maxValue end
    return value
end

local function makeNuiOverheadItem(serverId, item, coords, distance)
    local onScreen, x, y = World3dToScreen2d(coords.x, coords.y, coords.z)
    if not onScreen then return nil end

    local _, resY = GetActiveScreenResolution()
    local offsetY = tonumber(Config.Overhead.screenOffsetY or -8) or -8
    if resY and resY > 0 then
        y = y + (offsetY / resY)
    end

    local maxDistance = tonumber(Config.Overhead.distance or 22.0) or 22.0
    local minScale = tonumber(Config.Overhead.minScale or 0.78) or 0.78
    local maxScale = tonumber(Config.Overhead.maxScale or 1.0) or 1.0
    local distanceScale = maxScale - ((distance / maxDistance) * 0.28)

    return {
        id = item.id or ('%s:%s'):format(serverId, item.expires or 0),
        text = item.text,
        type = item.type,
        kind = item.kind,
        avatar = item.avatar,
        x = x,
        y = y,
        distance = distance,
        width = Config.Overhead.bubbleWidth or 335,
        scale = clamp(distanceScale, minScale, maxScale)
    }
end

CreateThread(function()
    while true do
        local sleep = 450
        local now = GetGameTimer()
        local playerPed = PlayerPedId()
        local myCoords = GetEntityCoords(playerPed)
        local hasAny = false
        local nuiItems = {}
        local useNui = (Config.Overhead.renderer or 'nui') == 'nui'

        for serverId, list in pairs(overheadMessages) do
            for i = #list, 1, -1 do
                if now >= list[i].expires or list[i].text == '' then
                    table.remove(list, i)
                end
            end

            if #list == 0 then
                overheadMessages[serverId] = nil
            else
                hasAny = true
                local player = GetPlayerFromServerId(serverId)
                if player ~= -1 then
                    local ped = GetPlayerPed(player)
                    if ped and ped ~= 0 and DoesEntityExist(ped) then
                        local pedCoords = GetEntityCoords(ped)
                        local distance = #(myCoords - pedCoords)
                        if distance <= (Config.Overhead.distance or 22.0) then
                            sleep = 0
                            local base = GetPedBoneCoords(ped, 0x796E, 0.0, 0.0, 0.0)
                            for index, item in ipairs(list) do
                                local z = (Config.Overhead.zOffset or 1.18) + ((#list - index) * (Config.Overhead.lineHeight or 0.18))
                                local coords = vector3(base.x, base.y, base.z + z)

                                if useNui then
                                    local nuiItem = makeNuiOverheadItem(serverId, item, coords, distance)
                                    if nuiItem then
                                        nuiItems[#nuiItems + 1] = nuiItem
                                    end
                                else
                                    drawText3D(coords, item.text, item)
                                end
                            end
                        end
                    end
                end
            end
        end

        if useNui then
            if #nuiItems > 0 then
                sendUI('setOverheadMessages', { items = nuiItems })
                overheadUiShown = true
            elseif overheadUiShown then
                sendUI('setOverheadMessages', { items = {} })
                overheadUiShown = false
            end
        end

        if not hasAny then sleep = 500 end
        Wait(sleep)
    end
end)

RegisterCommand(Config.Commands.clear, function()
    sendUI('clear')
    sendUI('setOverheadMessages', { items = {} })
    overheadUiShown = false
    overheadMessages = {}
end, false)

RegisterCommand(Config.Commands.demo, function()
    local src = GetPlayerServerId(PlayerId())

    -- A referencia képen látható elrendezés tesztje. Mivel az új üzenet felülre kerül,
    -- alulról felfelé töltjük be a demo sorokat.
    local demoRows = {
        { type = 'purple', text = '** Joe Anderson elrakott egy Seemsung S10-et **', source = src },
        { type = 'purple', text = '** Giorgio Fenucci elrakott egy Seemsung S10-et **', source = src },
        { type = 'red',    text = '** SMS-t kapott. (Giorgio Fenucci) **', source = src },
        { type = 'admin',  text = 'Admin 2 Renji adminszolgálatba lépett.' },
        { type = 'system', text = 'A koordináta megjelölésre került a térképeden!', icon = 'assets/phone.svg' },
        { type = 'system', text = 'Átléptél a határon egy légijárművel.', icon = 'assets/airborder.svg' },
        { type = 'purple', text = '** Giorgio Fenucci elrakott egy Seemsung S10-et **', source = src },
        { type = 'purple', text = '** Giorgio Fenucci elővett egy Seemsung S10-et **', source = src },
        { type = 'purple', text = '** Giorgio Fenucci elrakott egy Seemsung S10-et **', source = src },
        { type = 'red',    text = '** SMS-t kapott. (Joe Anderson) **', source = src },
    }

    for _, row in ipairs(demoRows) do
        TriggerEvent('realrpg_chat:client:addAction', row)
        Wait(90)
    end

    TriggerEvent('realrpg_chat:client:addOverhead', {
        type = 'red',
        kind = 'do',
        text = '** SMS-t kapott. (Giorgio Fenucci) **',
        source = src
    })

    Wait(260)

    TriggerEvent('realrpg_chat:client:addOverhead', {
        type = 'purple',
        kind = 'me',
        text = '** Elrakott egy Seemsung S10-et **',
        source = src
    })

    Wait(260)

    -- Tárgyhasználat referencia demo: avatar bal oldalon, lila buborék.
    TriggerEvent('realrpg_chat:client:addAction', {
        type = 'purple',
        avatarSide = 'left',
        text = '** Mauro Luigi ivott valamit (Sprunk (dobozos)) **',
        source = src
    })

    Wait(120)

    TriggerEvent('realrpg_chat:client:addAction', {
        type = 'purple',
        avatarSide = 'left',
        text = '** Mauro Luigi elővett egy Seemsung S10-et **',
        source = src
    })

    TriggerEvent('realrpg_chat:client:showPayment', {
        sender = 'Joe Anderson',
        amount = 50000,
        tax = 1000,
        discountPercent = 12,
        discount = 120,
        clubLabel = 'RealRPG Club',
        finalTax = 880,
        received = 49120,
        currency = 'Ft'
    })
end, false)


RegisterCommand(Config.Commands.mapdemo or 'mapdemo', function()
    showMapMarkedNotification()
    Wait(280)
    showAirBorderNotification()
end, false)

RegisterCommand(Config.Commands.findlydemo or 'findlydemo', function()
    showFindlyAdNotification()
end, false)

local function triggerSeatbeltState(state)
    if not Config.Integrations.Seatbelt.enabled then return end
    state = state == true
    local now = GetGameTimer()
    if lastSeatbeltState == state and (now - lastSeatbeltSent) < 2500 then return end
    if (now - lastSeatbeltSent) < (Config.Integrations.Seatbelt.cooldown or 900) then return end

    lastSeatbeltState = state
    lastSeatbeltSent = now
    TriggerServerEvent('realrpg_chat:server:seatbeltState', state)
end

local function triggerPhoneState(state)
    if not Config.Integrations.Phone.enabled then return end
    state = state == true
    local now = GetGameTimer()
    if lastPhoneState == state and (now - lastPhoneSent) < 2500 then return end
    if (now - lastPhoneSent) < (Config.Integrations.Phone.cooldown or 1000) then return end

    lastPhoneState = state
    lastPhoneSent = now
    TriggerServerEvent('realrpg_chat:server:phoneState', state)
end

local function extractSenderName(payload)
    if type(payload) == 'string' then return payload end
    if type(payload) ~= 'table' then return 'Ismeretlen' end

    return payload.senderName
        or payload.sender
        or payload.fromName
        or payload.from
        or payload.name
        or payload.number
        or payload.phone
        or 'Ismeretlen'
end

local function triggerSmsReceived(senderName)
    if not Config.Integrations.Phone.enabled then return end
    local now = GetGameTimer()
    if (now - lastSmsSent) < 650 then return end
    lastSmsSent = now
    TriggerServerEvent('realrpg_chat:server:smsReceived', tostring(senderName or 'Ismeretlen'))
end


local function extractCallerName(payload)
    if type(payload) == 'string' then return payload end
    if type(payload) ~= 'table' then return 'Ismeretlen' end

    return payload.callerName
        or payload.caller
        or payload.fromName
        or payload.from
        or payload.name
        or payload.number
        or payload.phone
        or 'Ismeretlen'
end

local function triggerPhoneRinging(callerName)
    if not Config.Integrations.Phone.enabled then return end
    local now = GetGameTimer()
    if (now - lastPhoneRingSent) < 900 then return end
    lastPhoneRingSent = now
    TriggerServerEvent('realrpg_chat:server:phoneRinging', tostring(callerName or 'Ismeretlen'))
end

-- Direkt integrációs eventek. Ezeket bármelyik scripted hívhatja kliens oldalon.
RegisterNetEvent('realrpg_chat:client:seatbeltState', function(state)
    triggerSeatbeltState(state)
end)

RegisterNetEvent('realrpg_chat:client:phoneState', function(state)
    triggerPhoneState(state)
end)

RegisterNetEvent('realrpg_chat:client:smsReceived', function(senderName)
    triggerSmsReceived(senderName)
end)

RegisterNetEvent('realrpg_chat:client:phoneRinging', function(callerName)
    triggerPhoneRinging(callerName)
end)

RegisterNetEvent('realrpg_chat:client:inventoryNotify', function(codeOrText, msgType)
    TriggerServerEvent('realrpg_chat:server:inventoryNotify', codeOrText, msgType)
end)

RegisterNetEvent('realrpg_chat:client:vehicleStorageOpen', function(storage)
    TriggerServerEvent('realrpg_chat:server:vehicleStorageOpen', storage)
end)

RegisterNetEvent('realrpg_chat:client:vehicleStorageItem', function(data)
    TriggerServerEvent('realrpg_chat:server:vehicleStorageItem', data or {})
end)

local findVehicleByPlate
local reportVehicleLockState

RegisterNetEvent('realrpg_chat:client:vehicleLock', function(vehicleOrPayload, locked, vehicleLabel, plate)
    -- Régi kompatibilitás: ha csak string label érkezik, ugyanúgy működik.
    -- Új kompatibilitás: entity / rendszám / qs payload esetén pontos járműnevet cache-el.
    if type(vehicleOrPayload) == 'string' and not findVehicleByPlate(vehicleOrPayload) and not vehicleLabel and not plate then
        TriggerServerEvent('realrpg_chat:server:vehicleLock', vehicleOrPayload, locked)
        return
    end

    reportVehicleLockState(vehicleOrPayload, locked, vehicleLabel, plate)
end)

RegisterNetEvent('realrpg_chat:client:vehicleTarp', function(vehicleLabel)
    TriggerServerEvent('realrpg_chat:server:vehicleTarp', vehicleLabel)
end)

local function trimString(value)
    return tostring(value or ''):gsub('^%s+', ''):gsub('%s+$', '')
end

local function getVehicleDisplayLabel(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return 'jármű' end

    local model = GetEntityModel(vehicle)
    local display = GetDisplayNameFromVehicleModel(model)
    local label = display and GetLabelText(display) or nil
    if not label or label == '' or label == 'NULL' then
        label = display
    end

    label = trimString(label)
    if label == '' or label == 'NULL' then
        return 'jármű'
    end

    return label
end

local function getVehiclePlate(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return nil end
    local plate = trimString(GetVehicleNumberPlateText(vehicle))
    return plate ~= '' and plate or nil
end

function findVehicleByPlate(plate)
    plate = trimString(plate)
    if plate == '' then return nil end

    local vehicles = GetGamePool and GetGamePool('CVehicle') or {}
    for _, vehicle in ipairs(vehicles) do
        if DoesEntityExist(vehicle) and trimString(GetVehicleNumberPlateText(vehicle)) == plate then
            return vehicle
        end
    end

    local ped = PlayerPedId()
    local inVeh = GetVehiclePedIsIn(ped, false)
    if inVeh ~= 0 and trimString(GetVehicleNumberPlateText(inVeh)) == plate then
        return inVeh
    end

    local coords = GetEntityCoords(ped)
    local closest = GetClosestVehicle(coords.x, coords.y, coords.z, 12.0, 0, 71)
    if closest ~= 0 and DoesEntityExist(closest) and trimString(GetVehicleNumberPlateText(closest)) == plate then
        return closest
    end

    return nil
end

local function getNearestVehicle(distance)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    distance = tonumber(distance or 8.0) or 8.0

    local inVeh = GetVehiclePedIsIn(ped, false)
    if inVeh ~= 0 and DoesEntityExist(inVeh) then return inVeh end

    local bestVeh, bestDist = nil, distance + 0.01
    local vehicles = GetGamePool and GetGamePool('CVehicle') or {}
    for _, vehicle in ipairs(vehicles) do
        if DoesEntityExist(vehicle) then
            local dist = #(coords - GetEntityCoords(vehicle))
            if dist < bestDist then
                bestVeh, bestDist = vehicle, dist
            end
        end
    end

    if bestVeh then return bestVeh end

    local closest = GetClosestVehicle(coords.x, coords.y, coords.z, distance, 0, 71)
    if closest ~= 0 and DoesEntityExist(closest) then return closest end
    return nil
end

local function cacheVehicleLabelForServer(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return nil, nil end
    local plate = getVehiclePlate(vehicle)
    local label = getVehicleDisplayLabel(vehicle)
    if plate and Config.AutoIntegrations and Config.AutoIntegrations.oxInventory and Config.AutoIntegrations.oxInventory.cacheVehicleLabelFromClient ~= false then
        TriggerServerEvent('realrpg_chat:server:setVehicleLabel', plate, label)
    end
    return label, plate
end

local function sendVehicleLockState(vehicle, locked)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end
    local now = GetGameTimer()
    local cfg = Config.AutoIntegrations and Config.AutoIntegrations.vehicleLock or {}
    local cooldown = tonumber(cfg.cooldown or 1200) or 1200
    if (now - lastVehicleLockSent) < cooldown then return end
    lastVehicleLockSent = now

    local label, plate = cacheVehicleLabelForServer(vehicle)
    TriggerServerEvent('realrpg_chat:server:vehicleLockByPlate', {
        vehicleLabel = label or getVehicleDisplayLabel(vehicle),
        plate = plate,
        locked = locked == true
    })
end

local function boolFromLockValue(value, fallback)
    if type(value) == 'boolean' then return value end
    if type(value) == 'number' then return value == 2 or value == 3 or value == 4 end
    if type(value) == 'string' then
        local v = value:lower()
        if v == 'lock' or v == 'locked' or v == 'close' or v == 'closed' then return true end
        if v == 'unlock' or v == 'unlocked' or v == 'open' or v == 'opened' then return false end
    end
    return fallback == true
end

local function resolveVehicleFromAny(value)
    if type(value) == 'number' and value ~= 0 then
        if DoesEntityExist(value) then return value end
        if NetworkDoesNetworkIdExist and NetworkDoesNetworkIdExist(value) then
            local entity = NetworkGetEntityFromNetworkId(value)
            if entity and entity ~= 0 and DoesEntityExist(entity) then return entity end
        end
    elseif type(value) == 'string' and value ~= '' then
        return findVehicleByPlate(value)
    end
    return nil
end

function reportVehicleLockState(vehicleOrPayload, lockedFallback, labelFallback, plateFallback)
    local vehicle, label, plate, locked
    locked = boolFromLockValue(lockedFallback, lockedFallback == true)

    if type(vehicleOrPayload) == 'table' then
        local payload = vehicleOrPayload
        vehicle = resolveVehicleFromAny(payload.vehicle or payload.entity or payload.veh or payload.vehicleEntity or payload.netId or payload.netid or payload.networkId)
        plate = trimString(payload.plate or payload.vehiclePlate or payload.vehPlate or plateFallback)
        if (not vehicle or vehicle == 0) and plate and plate ~= '' then
            vehicle = findVehicleByPlate(plate)
        end
        label = payload.vehicleLabel or payload.vehicleName or payload.label or payload.name or payload.modelName or labelFallback
        locked = boolFromLockValue(payload.locked or payload.lock or payload.state or payload.status or payload.action, locked)
    else
        vehicle = resolveVehicleFromAny(vehicleOrPayload)
        if type(vehicleOrPayload) == 'string' then
            plate = trimString(vehicleOrPayload)
            label = labelFallback
        else
            plate = trimString(plateFallback)
            label = labelFallback
        end
    end

    if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
        sendVehicleLockState(vehicle, locked)
        return true
    end

    if label and label ~= '' or plate and plate ~= '' then
        TriggerServerEvent('realrpg_chat:server:vehicleLockByPlate', {
            vehicleLabel = label,
            plate = plate,
            locked = locked == true
        })
        return true
    end

    local nearest = getNearestVehicle((Config.AutoIntegrations and Config.AutoIntegrations.vehicleLock and Config.AutoIntegrations.vehicleLock.scanDistance) or 9.0)
    if nearest and nearest ~= 0 and DoesEntityExist(nearest) then
        sendVehicleLockState(nearest, locked)
        return true
    end

    return false
end

RegisterNetEvent('realrpg_chat:client:qsVehicleLockState', function(vehicleOrPayload, locked, vehicleLabel, plate)
    reportVehicleLockState(vehicleOrPayload, locked, vehicleLabel, plate)
end)

RegisterNetEvent('realrpg_chat:client:vehicleLockState', function(vehicleOrPayload, locked, vehicleLabel, plate)
    reportVehicleLockState(vehicleOrPayload, locked, vehicleLabel, plate)
end)

exports('ReportVehicleLockState', function(vehicleOrPayload, locked, vehicleLabel, plate)
    return reportVehicleLockState(vehicleOrPayload, locked, vehicleLabel, plate)
end)

exports('SendVehicleLockState', function(vehicleOrPayload, locked, vehicleLabel, plate)
    return reportVehicleLockState(vehicleOrPayload, locked, vehicleLabel, plate)
end)

-- Ha a custom inventory megnyitja a csomagtartót/kesztyűtartót, ez tényleges megnyitás után fut.
-- Itt küldjük a chatnek az RP üzenetet és a jármű valódi nevét is cache-eljük.
RegisterNetEvent('ox_inventory:client:openVehicleInventory', function(data)
    local cfg = Config.AutoIntegrations and Config.AutoIntegrations.oxInventory
    if cfg and cfg.enabled == false then return end
    data = data or {}

    local vehicle = findVehicleByPlate(data.plate)
    local label, plate = cacheVehicleLabelForServer(vehicle)
    TriggerServerEvent('realrpg_chat:server:vehicleStorageOpen', data.type or data.inventoryType or 'glovebox', label, plate or data.plate)
end)

-- Direkt lock/unlock event aliasok más key scripthez és qs-vehiclekeyshez.
CreateThread(function()
    local cfg = Config.AutoIntegrations and Config.AutoIntegrations.vehicleLock
    if not cfg or not cfg.enabled then return end

    local registered = {}

    local function safeRegister(eventName, defaultLocked)
        if type(eventName) ~= 'string' or eventName == '' then return end
        if registered[eventName] then return end
        registered[eventName] = true

        if eventName ~= 'realrpg_chat:client:vehicleLock' then
            RegisterNetEvent(eventName, function(vehicleOrPayload, locked, vehicleLabel, plate)
                if type(locked) ~= 'boolean' then locked = defaultLocked end
                reportVehicleLockState(vehicleOrPayload, locked, vehicleLabel, plate)
            end)
        end
    end

    for _, eventName in ipairs(cfg.lockEvents or {}) do
        safeRegister(eventName, true)
    end

    for _, eventName in ipairs(cfg.unlockEvents or {}) do
        safeRegister(eventName, false)
    end

    for _, eventName in ipairs(cfg.toggleEvents or {}) do
        if type(eventName) == 'string' and eventName ~= '' and not registered[eventName] then
            registered[eventName] = true
            RegisterNetEvent(eventName, function(vehicleOrPayload, locked, vehicleLabel, plate)
                if type(locked) == 'boolean' then
                    reportVehicleLockState(vehicleOrPayload, locked, vehicleLabel, plate)
                    return
                end

                local vehicle = nil
                if type(vehicleOrPayload) == 'table' then
                    vehicle = resolveVehicleFromAny(vehicleOrPayload.vehicle or vehicleOrPayload.entity or vehicleOrPayload.veh or vehicleOrPayload.netId or vehicleOrPayload.netid)
                else
                    vehicle = resolveVehicleFromAny(vehicleOrPayload)
                end

                if not vehicle or vehicle == 0 then
                    vehicle = getNearestVehicle(cfg.scanDistance or 9.0)
                end

                if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                    local status = GetVehicleDoorLockStatus(vehicle)
                    reportVehicleLockState(vehicle, status == 2 or status == 3 or status == 4)
                else
                    reportVehicleLockState(vehicleOrPayload, true, vehicleLabel, plate)
                end
            end)
        end
    end
end)

-- Automata zár/nyitás detektálás billentyű alapján, hogy akkor is legyen üzenet,
-- ha a kulcs scripted nem hív külön chat exportot.
CreateThread(function()
    local cfg = Config.AutoIntegrations and Config.AutoIntegrations.vehicleLock
    if not cfg or not cfg.enabled or not cfg.detectByKey then return end

    while true do
        Wait(0)
        for _, control in ipairs(cfg.keys or {}) do
            if IsControlJustReleased(0, control) then
                local vehicle = getNearestVehicle(cfg.scanDistance)
                if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                    local plate = getVehiclePlate(vehicle) or tostring(vehicle)
                    local before = GetVehicleDoorLockStatus(vehicle)
                    Wait(420)
                    if DoesEntityExist(vehicle) then
                        local after = GetVehicleDoorLockStatus(vehicle)
                        if before ~= after then
                            local locked = after == 2 or after == 3 or after == 4
                            local stateKey = plate .. ':' .. tostring(locked)
                            if lastVehicleLockStates[plate] ~= stateKey then
                                lastVehicleLockStates[plate] = stateKey
                                sendVehicleLockState(vehicle, locked)
                            end
                        end
                    end
                end
            end
        end
    end
end)

RegisterNetEvent('realrpg_chat:client:itemUsed', function(itemName, itemLabel)
    TriggerServerEvent('realrpg_chat:server:itemUsed', itemName, itemLabel)
end)

-- Konfigurált seatbelt eventek.
CreateThread(function()
    local seatbelt = Config.Integrations.Seatbelt
    if not seatbelt or not seatbelt.enabled then return end

    for _, eventName in ipairs(seatbelt.events.on or {}) do
        RegisterNetEvent(eventName, function()
            triggerSeatbeltState(true)
        end)
    end

    for _, eventName in ipairs(seatbelt.events.off or {}) do
        RegisterNetEvent(eventName, function()
            triggerSeatbeltState(false)
        end)
    end

    for _, eventName in ipairs(seatbelt.events.toggle or {}) do
        RegisterNetEvent(eventName, function(state)
            if type(state) == 'boolean' then
                triggerSeatbeltState(state)
            else
                triggerSeatbeltState(not lastSeatbeltState)
            end
        end)
    end
end)

-- LocalPlayer.state alapján automatikus öv figyelés, ha a seatbelt scripted statebaget használ.
CreateThread(function()
    local seatbelt = Config.Integrations.Seatbelt
    if not seatbelt or not seatbelt.enabled or not seatbelt.pollStateBag then return end

    while true do
        Wait(seatbelt.pollInterval or 350)
        for _, key in ipairs(seatbelt.stateBagKeys or {}) do
            local value = LocalPlayer.state[key]
            if type(value) == 'boolean' then
                if lastSeatbeltState == nil then
                    lastSeatbeltState = value
                elseif lastSeatbeltState ~= value then
                    triggerSeatbeltState(value)
                end
                break
            end
        end
    end
end)

-- Konfigurált telefon open/close/SMS eventek.
CreateThread(function()
    local phone = Config.Integrations.Phone
    if not phone or not phone.enabled then return end

    for _, eventName in ipairs(phone.openEvents or {}) do
        RegisterNetEvent(eventName, function()
            triggerPhoneState(true)
        end)
    end

    for _, eventName in ipairs(phone.closeEvents or {}) do
        RegisterNetEvent(eventName, function()
            triggerPhoneState(false)
        end)
    end

    for _, eventName in ipairs(phone.ringEvents or {}) do
        RegisterNetEvent(eventName, function(payload)
            triggerPhoneRinging(extractCallerName(payload))
        end)
    end

    for _, eventName in ipairs(phone.smsReceivedEvents or {}) do
        RegisterNetEvent(eventName, function(payload)
            triggerSmsReceived(extractSenderName(payload))
        end)
    end
end)

local function readPhoneExportState()
    local phone = Config.Integrations.Phone
    if not phone or not phone.enabled or not phone.pollExports then return nil end

    for _, resourceName in ipairs(phone.resourceNames or {}) do
        if GetResourceState(resourceName) == 'started' then
            for _, exportName in ipairs(phone.exportStateNames or {}) do
                local ok, result = pcall(function()
                    return exports[resourceName][exportName]()
                end)
                if ok and type(result) == 'boolean' then
                    return result
                end
            end
        end
    end

    return nil
end

-- Quasar Smartphone V3 / PRO export polling. Első mérést nem írja ki, csak a változást.
CreateThread(function()
    local phone = Config.Integrations.Phone
    if not phone or not phone.enabled or not phone.pollExports then return end

    while true do
        Wait(phone.pollInterval or 650)
        local state = readPhoneExportState()
        if type(state) == 'boolean' then
            if lastPhoneState == nil then
                lastPhoneState = state
            elseif lastPhoneState ~= state then
                triggerPhoneState(state)
            end
        end
    end
end)


-- Telefon térkép / GPS kijelölés események.
CreateThread(function()
    local cfg = Config.SystemNotifications
    if not cfg or not cfg.enabled then return end

    local map = cfg.Map
    if map and map.enabled then
        for _, eventName in ipairs(map.events or {}) do
            if eventName ~= 'realrpg_chat:client:mapMarked' then
                RegisterNetEvent(eventName, function()
                    showMapMarkedNotification()
                end)
            end
        end
    end

    local air = cfg.AirBorder
    if air and air.enabled then
        for _, eventName in ipairs(air.events or {}) do
            if eventName ~= 'realrpg_chat:client:airBorderCrossed' then
                RegisterNetEvent(eventName, function()
                    showAirBorderNotification()
                end)
            end
        end
    end

    local findly = cfg.Findly
    if findly and findly.enabled then
        for _, eventName in ipairs(findly.events or {}) do
            if eventName ~= 'realrpg_chat:client:findlyAdPosted' then
                RegisterNetEvent(eventName, function()
                    showFindlyAdNotification()
                end)
            end
        end
    end
end)

local function getWaypointCoords()
    local blip = GetFirstBlipInfoId(8) -- 8 = GTA waypoint blip
    if blip and blip ~= 0 and DoesBlipExist(blip) then
        local coords = GetBlipInfoIdCoord(blip)
        return vector3(coords.x, coords.y, coords.z or 0.0)
    end
    return nil
end

-- Ha a telefon app csak GTA waypointot rak le, ezt is érzékeli.
CreateThread(function()
    local map = Config.SystemNotifications and Config.SystemNotifications.Map
    if not map or not map.enabled or not map.detectWaypointSet then return end

    while true do
        Wait(map.pollInterval or 700)
        local active = IsWaypointActive()
        local coords = active and getWaypointCoords() or nil

        if active and coords then
            if not lastWaypointActive then
                if map.ignoreFirstWaypoint and not ignoredInitialWaypoint then
                    ignoredInitialWaypoint = true
                else
                    showMapMarkedNotification()
                end
                lastWaypointCoords = coords
            elseif lastWaypointCoords then
                local threshold = tonumber(map.waypointDistanceThreshold or 10.0) or 10.0
                if #(coords - lastWaypointCoords) > threshold then
                    showMapMarkedNotification()
                    lastWaypointCoords = coords
                end
            else
                lastWaypointCoords = coords
            end
        else
            ignoredInitialWaypoint = true
            lastWaypointCoords = nil
        end

        lastWaypointActive = active
    end
end)

CreateThread(function()
    while true do
        -- A GTA / FiveM alap text chat elrejtése, hogy ne legyen dupla overlay.
        SetTextChatEnabled(false)
        Wait(1000)
    end
end)

exports('AddActionMessage', addActionMessage)
exports('ShowPayment', function(data)
    sendUI('showPayment', data or {})
end)
exports('AddOverheadMessage', addOverheadMessage)
exports('SendMeMessage', function(message)
    TriggerServerEvent('realrpg_chat:server:rpAction', 'me', message)
end)
exports('SendDoMessage', function(message)
    TriggerServerEvent('realrpg_chat:server:rpAction', 'do', message)
end)
exports('SetSeatbeltState', triggerSeatbeltState)
exports('SetPhoneState', triggerPhoneState)
exports('SmsReceived', triggerSmsReceived)
exports('PhoneRinging', triggerPhoneRinging)
exports('ShowSystemNotification', function(text, icon, duration)
    showSystemNotification(tostring(text or 'system'), text, icon, duration)
end)
exports('ShowMapMarked', showMapMarkedNotification)
exports('ShowAirBorderCrossed', showAirBorderNotification)
exports('ShowFindlyAdPosted', showFindlyAdNotification)
exports('ShowInventoryNotification', function(codeOrText, msgType)
    TriggerServerEvent('realrpg_chat:server:inventoryNotify', codeOrText, msgType)
end)
exports('SendVehicleStorageOpen', function(storage)
    TriggerServerEvent('realrpg_chat:server:vehicleStorageOpen', storage)
end)
exports('SendVehicleStorageItem', function(data)
    TriggerServerEvent('realrpg_chat:server:vehicleStorageItem', data or {})
end)
exports('SendVehicleLockMessage', function(vehicleLabel, locked)
    TriggerServerEvent('realrpg_chat:server:vehicleLock', vehicleLabel, locked)
end)
exports('SendVehicleTarpMessage', function(vehicleLabel)
    TriggerServerEvent('realrpg_chat:server:vehicleTarp', vehicleLabel)
end)

exports('SendItemUseMessage', function(itemName, itemLabel)
    TriggerServerEvent('realrpg_chat:server:itemUsed', itemName, itemLabel)
end)
