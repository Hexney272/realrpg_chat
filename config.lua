Config = {}

-- Alap pozíciók / méretek a képen látható layout alapján.
Config.UI = {
    -- Bal oldali chat/értesítés stack
    -- Pont úgy, mint a referencia képen: nem teljesen a bal szélre, hanem a minimap/compass zóna fölé-balra.
    actionLeft = '142px',
    actionTop = '18px',
    actionWidth = '455px',
    paymentLeft = '18px',      -- pénz ikon pozíciója; a kártya így kb. 66px-nél kezdődik, mint a képen
    paymentTop = '72px',       -- a pénzátadás panel a pénz-átadós buborék alatt jelenik meg
    paymentWidth = '366px',
    fontFamily = 'Montserrat, Poppins, Arial, sans-serif'
}

-- T betűre feljövő chat input.
Config.ChatInput = {
    defaultKey = 'T',
    maxLength = 180,
    placeholder = 'Írj üzenetet vagy parancsot...',
    hint = 'ENTER küldés  •  ESC bezárás  •  TAB kiegészítés  •  /parancs',
    maxSuggestions = 6,

    -- A chat input bal oldalon, a minimap feletti compass/street panel fölött van.
    -- Ha nálad pár pixellel arrébb kell: left/top/width értékeket állítsd.
    left = '24px',
    top = '255px',
    bottom = 'auto',
    width = '470px'
}

-- A screenshoton felül látható lila/rózsaszín/piros buborékok.
Config.ActionMessages = {
    maxVisible = 8,
    duration = 7500,
    proximityDistance = 22.0,
    defaultType = 'purple',
    defaultAvatarSide = 'left',
    meType = 'purple',
    doType = 'red',
    oocType = 'ooc'
}

-- OOC /b chat a képen látható világos buborékkal.
Config.OOC = {
    enabled = true,
    command = 'b',
    alias = 'ooc',
    distance = 22.0,
    duration = 8500,
    type = 'ooc',
    showOverhead = true,
    overheadText = 'OOC  %s: %s',
    chatText = 'OOC  %s: %s'
}


-- Fekete, bal oldali rendszer értesítések a screenshot alapján.
-- Ilyen: "A koordináta megjelölésre került a térképeden!"
Config.SystemNotifications = {
    enabled = true,
    duration = 6500,
    cooldown = 900,
    type = 'system',

    Map = {
        enabled = true,
        message = 'A koordináta megjelölésre került a térképeden!',
        icon = 'assets/phone.svg',

        -- true = akkor is érzékeli, ha a telefon/map app csak simán GTA waypointot rak le.
        -- Ha nem akarod, hogy a sima térképen kézzel lerakott waypoint is értesítést adjon, állítsd false-ra,
        -- és hívd meg a realrpg_chat:client:mapMarked eventet a telefon scriptedből.
        detectWaypointSet = true,
        ignoreFirstWaypoint = true,
        pollInterval = 700,
        waypointDistanceThreshold = 10.0,

        -- Quasar/telefon map app eventek. Ha a te qs-smartphone v3 verziód más eventet használ,
        -- csak írd hozzá ide.
        events = {
            'realrpg_chat:client:mapMarked',
            'qs-smartphone:client:setWaypoint',
            'qs-smartphone-pro:client:setWaypoint',
            'qs-smartphone:client:setGps',
            'qs-smartphone-pro:client:setGps',
            'qs-smartphone:client:sendLocation',
            'qs-smartphone-pro:client:sendLocation',
            'qs-smartphone:client:markLocation',
            'qs-smartphone-pro:client:markLocation'
        }
    },

    AirBorder = {
        enabled = true,
        message = 'Átléptél a határon egy légijárművel.',
        icon = 'assets/airborder.svg',
        events = {
            'realrpg_chat:client:airBorderCrossed',
            'realrpg:client:airBorderCrossed',
            'border:client:aircraftCrossed',
            'airspace:client:borderCrossed'
        }
    },

    -- Quasar Smartphone V3 "Findly" (piactér/hirdetés) app: ha a játékos felad egy hirdetést,
    -- ez a sárga hátterű, fekete szövegű üzenet jelenik meg a chatben: [Findly] - Új hirdetés
    Findly = {
        enabled = true,
        message = '[Findly] - Új hirdetés',
        icon = 'assets/phone.svg',

        -- true = mindenkinek megjelenik a szerveren (mint egy piactér-szintű értesítés).
        -- false = csak annak a játékosnak jelenik meg, aki a hirdetést felrakta.
        broadcast = true,

        -- true = az értesítés csak azoknak a játékosoknak jelenik meg, akiknél tényleg van
        -- telefon (item) az inventoryban. Akinél nincs telefon, az nem kap semmit.
        -- false = mindenki megkapja, telefontól függetlenül (a régi működés).
        requirePhone = true,

        -- Melyik itemet/itemeket tekintjük "telefonnak" az inventoryban. Ha nálad több
        -- telefon item is létezik (pl. sima + prémium), simán írd be mindet a listába.
        phoneItems = { 'phone' },

        -- Melyik inventory rendszerből ellenőrizzük az item meglétét.
        -- 'ox_inventory' = exports.ox_inventory:Search / Count natívan.
        -- 'export' = saját export hívása (állítsd be a phoneCheckExport mezőt).
        inventorySystem = 'ox_inventory',

        -- Csak akkor kell kitölteni, ha inventorySystem = 'export'.
        -- Az exportnak (targetSource, phoneItems) paraméterrel kell hívhatónak lennie,
        -- és true/false-t kell visszaadnia.
        -- phoneCheckExport = { resource = 'qs-smartphone-pro', export = 'HasPhone' },

        -- Quasar Smartphone V3 Findly/piactér app kliens eventjei. Ha a te verziód más eventet
        -- dob a hirdetés feladásakor, csak írd hozzá ide (nem kell mást módosítani).
        events = {
            'realrpg_chat:client:findlyAdPosted',
            'qs-smartphone:client:findlyAdPosted',
            'qs-smartphone-pro:client:findlyAdPosted',
            'qs-smartphone:client:findlyCreateAd',
            'qs-smartphone-pro:client:findlyCreateAd',
            'qs-smartphone:client:findly:adCreated',
            'qs-smartphone-pro:client:findly:adCreated',
            'qs-smartphone:client:marketplace:adCreated',
            'qs-smartphone-pro:client:marketplace:adCreated',
            'findly:client:adPosted',
            'findly:client:adCreated',
            'findly:client:newAd'
        },

        -- Ha nálad a hirdetés feladása szerver oldalon dől el (pl. adatbázis mentés után),
        -- ezeket a szerver eventeket is figyeli. Server oldalról ilyenkor a forrás játékos
        -- (source) lesz a hirdetés feladója.
        serverEvents = {
            'realrpg_chat:server:findlyAdPosted',
            'qs-smartphone:server:findlyAdPosted',
            'qs-smartphone-pro:server:findlyAdPosted',
            'findly:server:adPosted',
            'findly:server:adCreated'
        }
    }
}

-- /me és /do karakter feletti buborék.
Config.Overhead = {
    enabled = true,

    -- 'nui' = ugyan olyan lila/piros buborék a karakter felett, mint a bal oldali chatben.
    -- 'native' = régi GTA 3D text fallback.
    renderer = 'nui',

    distance = 22.0,
    duration = 6500,

    -- NUI buborék pozíció/méret.
    -- A buborék a karakter felett jelenik meg, a névlabel fölött.
    zOffset = 0.58,
    lineHeight = 0.20,
    screenOffsetY = -10,
    maxPerPlayer = 2,
    bubbleWidth = 335,
    minScale = 0.82,
    maxScale = 1.0,

    -- A referencia képen a karakter feletti buborékokon nincs külön avatar,
    -- csak a bal oldali chat stackben. Ha mégis kell, állítsd true-ra.
    avatar = false,

    -- Csak native fallbackhoz használt értékek.
    scale = 0.31,
    font = 4,
    background = true,
    backgroundAlpha = 128,
    colors = {
        me = { 210, 190, 255, 235 },
        doo = { 255, 82, 82, 240 },
        try = { 210, 190, 255, 235 },
        default = { 255, 255, 255, 235 }
    }
}

-- Automata RP integrációk: öv, telefon, SMS.
Config.Integrations = {
    Seatbelt = {
        enabled = true,
        pollStateBag = true,
        pollInterval = 350,
        cooldown = 900,
        stateBagKeys = { 'seatbelt', 'seatbeltOn', 'isSeatbeltOn', 'seatBelt', 'belt' },
        onText = 'Becsatolta az övét.',
        offText = 'Kicsatolta az övét.',

        -- Ezekre az eventekre is figyel. Ha a saját öv scripted más eventet használ, ide írd be.
        events = {
            on = {
                'seatbelt:client:On',
                'seatbelt:client:seatbeltOn',
                'esx_seatbelt:client:On'
            },
            off = {
                'seatbelt:client:Off',
                'seatbelt:client:seatbeltOff',
                'esx_seatbelt:client:Off'
            },
            toggle = {
                'seatbelt:client:ToggleSeatbelt',
                'seatbelt:toggle',
                'esx_seatbelt:client:Toggle'
            }
        }
    },

    Phone = {
        enabled = true,
        modelName = 'RealPhone 17 Pro Max',
        openText = 'Elővett egy %s-ot.',
        closeText = 'Elrakott egy %s-ot.',
        ringText = 'Csörög a telefonja. (%s)',
        smsReceivedText = 'SMS-t kapott. (%s)',
        pollExports = true,
        pollInterval = 650,
        cooldown = 1000,

        -- Quasar Smartphone V3 / PRO resource név. Hagytam mindkét gyakori nevet.
        resourceNames = { 'qs-smartphone', 'qs-smartphone-pro' },
        exportStateNames = { 'InPhone', 'IsInPhone', 'isPhoneOpen', 'IsPhoneOpen' },

        -- Ha a telefon scripted ilyen eventeket dob, automatikusan /me-t küld.
        openEvents = {
            'qs-smartphone:client:openPhone',
            'qs-smartphone-pro:client:openPhone',
            'qs-smartphone:openPhone',
            'qs-smartphone-pro:openPhone',
            'phone:client:open'
        },
        closeEvents = {
            'qs-smartphone:client:closePhone',
            'qs-smartphone-pro:client:closePhone',
            'qs-smartphone:closePhone',
            'qs-smartphone-pro:closePhone',
            'qs-smartphone-pro:handleClosePhone',
            'phone:client:close'
        },

        -- Ha a Quasar verziód kliens eventet küld új SMS-nél, itt fogja el.
        ringEvents = {
            'qs-smartphone:client:incomingCall',
            'qs-smartphone-pro:client:incomingCall',
            'qs-smartphone:client:call:incoming',
            'qs-smartphone-pro:client:call:incoming',
            'phone:client:incomingCall'
        },

        smsReceivedEvents = {
            'qs-smartphone:client:newMessage',
            'qs-smartphone-pro:client:newMessage',
            'qs-smartphone:client:receiveMessage',
            'qs-smartphone-pro:client:receiveMessage',
            'phone:client:newMessage'
        }
    }
}

-- Admin / jail / kick szerverüzenetek a referencia képeken látható fekete panellel.
-- Ezeket alapból server oldalról exporttal vagy eventtel érdemes hívni, hogy a játékos ne tudja hamisítani.
Config.AdminMessages = {
    enabled = true,
    duration = 8500,
    broadcast = true,
    adminIcon = 'assets/admin.svg',
    kickIcon = 'assets/kick.svg',

    -- Pl.: Admin 1 Takama AdminJailbe tette Jeffry Gomes játékost 120 percre.\nIndok: OOC stílus
    jailActionText = 'AdminJailbe tette',
    jailUnit = 'percre',

    -- Pl.: Sergio Dolen ki lett rúgva a szerverről Admin 1 Takama által.\nIndok: AFK
    kickText = 'ki lett rúgva a szerverről',
    byText = 'által.',
    reasonLabel = 'Indok:'
}

-- Inventory / jármű storage RP üzenetek.
-- Használható exporttal vagy eventtel bármelyik inventory/vehicle scriptből.
Config.VehicleActions = {
    enabled = true,
    duration = 7500,
    distance = 22.0,
    type = 'purple',
    avatarSide = 'left',
    showOverhead = true,

    -- Jármű storage magyar ragok a képen látott szövegekhez.
    storages = {
        glovebox = {
            label = 'kesztyűtartó',
            into = 'kesztyűtartójába',
            from = 'kesztyűtartójából',
            opened = 'belenézett egy jármű kesztyűtartójába'
        },
        trunk = {
            label = 'csomagtartó',
            into = 'csomagtartójába',
            from = 'csomagtartójából',
            opened = 'belenézett egy jármű csomagtartójába'
        }
    },

    defaultLevel = 'Low',
    includeLevel = true,
    itemPutTemplate = '[%s] %s berakott egy tárgyat egy %s %s (%s)',
    itemTakeTemplate = '[%s] %s kivett egy tárgyat egy %s %s (%s)',
    lockTemplate = '%s bezárta egy %s zárját',
    unlockTemplate = '%s kinyitotta egy %s zárját',
    tarpTemplate = '%s ráhúzta a ponyvát egy járműre'
}



-- Automatikus integrációk a meglévő resource-okhoz.
-- Ettől nem kell minden egyes scriptbe kézzel exportot írni: a chat figyeli az ox_inventory
-- jármű-inventory / world item eseményeit, illetve opcionálisan a járműzár állapotváltozását.
Config.AutoIntegrations = {
    oxInventory = {
        enabled = true,

        -- A custom inventory új, sikeres eseményeit figyeli. Ez a legtisztább, mert csak akkor ír chatet,
        -- ha a tárgy tényleg bekerült/kikerült/lerakódott/felvevődött.
        successEvents = true,

        -- Fallback: közvetlenül az ox_inventory net eventeket is figyeli. Akkor kapcsold be,
        -- ha nem a most mellékelt inventory patch-et használod. Hátránya: hibás műveletnél is írhat üzenetet.
        fallbackNetEvents = false,

        -- Ha a jármű inventory megnyílik, a kliens megpróbálja elküldeni a valódi járműnevet
        -- a servernek, hogy ne csak rendszám jelenjen meg.
        cacheVehicleLabelFromClient = true
    },

    worldItems = {
        enabled = true,
        duration = 7500,
        distance = 22.0,
        type = 'purple',
        avatarSide = 'left',
        showOverhead = true,
        dropTemplate = '%s lerakott egy tárgyat a földre (%s)',
        pickupTemplate = '%s felvett egy tárgyat a földről (%s)'
    },

    vehicleLock = {
        enabled = true,

        -- qs-vehiclekeys kompatibilis bridge.
        -- A legstabilabb működéshez a qs-vehiclekeys sikeres lock/unlock részébe hívd meg:
        -- exports['realrpg_chat']:ReportVehicleLockState(vehicle, true)  -- zárás
        -- exports['realrpg_chat']:ReportVehicleLockState(vehicle, false) -- nyitás
        provider = 'qs-vehiclekeys',
        qsVehicleKeys = true,

        -- Automatikus kliens oldali fallback detektálás.
        -- qs-vehiclekeys mellett alapból kikapcsolva, hogy ne legyen duplikált vagy rossz névvel küldött üzenet.
        -- Ha nem tudsz bridge sort rakni a qs scriptbe, állítsd true-ra és add meg a kulcs control ID-ját.
        detectByKey = false,
        keys = { 303, 182 }, -- U, L; szükség esetén bővíthető.
        scanDistance = 9.0,
        cooldown = 1200,

        -- Gyakori lock script eventek aliasai. A qs prefixeket is felvettem, ha a verziód dob ilyen eventet.
        lockEvents = {
            'realrpg_chat:client:vehicleLocked',
            'realrpg_keys:client:vehicleLocked',
            'vehiclekeys:client:vehicleLocked',
            'qs-vehiclekeys:client:vehicleLocked',
            'qs-vehiclekeys:client:VehicleLocked',
            'qs-vehiclekeys:client:lockVehicle',
            'qs-vehiclekeys:client:LockVehicle',
            'qs-vehiclekeys:client:locked'
        },
        unlockEvents = {
            'realrpg_chat:client:vehicleUnlocked',
            'realrpg_keys:client:vehicleUnlocked',
            'vehiclekeys:client:vehicleUnlocked',
            'qs-vehiclekeys:client:vehicleUnlocked',
            'qs-vehiclekeys:client:VehicleUnlocked',
            'qs-vehiclekeys:client:unlockVehicle',
            'qs-vehiclekeys:client:UnlockVehicle',
            'qs-vehiclekeys:client:unlocked'
        },
        toggleEvents = {
            'realrpg_chat:client:vehicleLockToggle',
            'realrpg_keys:client:toggleLock',
            'vehiclekeys:client:toggleLock',
            'qs-vehiclekeys:client:vehicleLockToggle',
            'qs-vehiclekeys:client:toggleLock',
            'qs-vehiclekeys:client:ToggleLock',
            'qs-vehiclekeys:client:toggleVehicleLock'
        }
    }
}

-- Rövid fekete rendszer/inventory értesítések.
Config.InventoryNotifications = {
    enabled = true,
    duration = 4500,
    icon = 'assets/inventory.svg',
    waitIcon = 'assets/wait.svg',
    errors = {
        slot = 'A tárgy nem helyezhető el. (slot)',
        overweight = 'Nincs elég hely az inventorydban.',
        busy = 'Kérlek várj!',
        default = 'A művelet nem sikerült.'
    }
}


-- Automata tárgyhasználat RP üzenetek.
-- ox_inventory hook alapján működik: amikor a játékos használ egy beállított itemet,
-- lila RealRPG buborék jelenik meg a chat stackben és opcionálisan a karakter felett is.
Config.ItemUse = {
    enabled = true,
    hookOxInventory = true,

    -- false = minden item használatot figyel, de csak a Config.ItemUse szabályai alapján ír ki buborékot.
    -- true = ox_inventory itemFilterrel csak a pontosan felsorolt itemneveket figyeli.
    -- Ha nálad az item neve pl. sprunk_can, de a label "Sprunk (dobozos)", hagyd false-on.
    useItemFilter = false,

    -- true = ox_inventory post-hookot használ, tehát csak sikeres használat után írja ki.
    -- Ha régebbi ox_inventory verziód nem támogatja a post-hook eventet, állítsd false-ra.
    usePostHook = true,

    showOverhead = true,
    duration = 7500,
    cooldown = 1100,
    type = 'purple',

    -- A tárgyhasználós referencia képen az avatar a buborék BAL oldalán van.
    -- Egyéb /me és /do üzeneteknél maradhat jobb oldalon.
    avatarSide = 'left',

    -- false = csak a lent megadott/kategorizált itemek írnak üzenetet.
    -- true = minden ismeretlen itemre is: "használt valamit (Item label)".
    showUnknownItems = false,
    unknownTemplate = 'használt valamit (%s)',

    -- Ezek sosem írnak tárgyhasználat üzenetet, mert külön integráció kezeli vagy túl spam lenne.
    ignoredItems = {
        phone = true,
        smartphone = true,
        radio = true,
        weapon_pistol = true,
        weapon_smg = true,
        weapon_carbinerifle = true
    },

    -- Egyedi felülírás itemnév alapján. A %s helyére az item label kerül.
    -- Példa: ['sprunk'] = 'ivott valamit (%s)'
    customTexts = {
        sprunk = 'ivott valamit (%s)',
        ecola = 'ivott valamit (%s)',
        water = 'ivott valamit (%s)',
        bread = 'evett valamit (%s)',
        burger = 'evett valamit (%s)'
    },

    Categories = {
        drink = {
            template = 'ivott valamit (%s)',
            items = {
                'water', 'sprunk', 'ecola', 'cola', 'cocacola', 'fanta', 'coffee',
                'beer', 'vodka', 'whiskey', 'wine', 'energy', 'energydrink', 'juice'
            },
            keywords = {
                'víz', 'water', 'sprunk', 'ecola', 'cola', 'kóla', 'dobozos', 'ital',
                'üdítő', 'kávé', 'coffee', 'sör', 'beer', 'vodka', 'whiskey', 'bor', 'energia'
            }
        },
        food = {
            template = 'evett valamit (%s)',
            items = {
                'bread', 'burger', 'hamburger', 'sandwich', 'pizza', 'hotdog',
                'taco', 'donut', 'chocolate', 'chips', 'fries', 'apple'
            },
            keywords = {
                'kenyér', 'burger', 'hamburger', 'szendvics', 'sandwich', 'pizza',
                'hotdog', 'taco', 'donut', 'fánk', 'csoki', 'chips', 'étel'
            }
        },
        smoke = {
            template = 'elszívott valamit (%s)',
            items = { 'cigarette', 'cigar', 'vape' },
            keywords = { 'cigi', 'cigaretta', 'cigar', 'szivar', 'vape' }
        },
        medical = {
            template = 'használt egy egészségügyi eszközt (%s)',
            items = { 'bandage', 'medikit', 'firstaid', 'firstaidkit' },
            keywords = { 'kötszer', 'bandage', 'medikit', 'first aid', 'elsősegély' }
        }
    }
}

-- A screenshoton látható pénzátadás/adó kártya + valódi adólogika.
Config.Payment = {
    duration = 12000,
    currency = 'Ft',

    -- Alap adó: 50 000 Ft esetén 2% = 1 000 Ft.
    taxEnabled = true,
    taxPercent = 2,

    -- Adó befizetése szerver oldali kasszába.
    -- Ha nincs ilyen society/addon accountod, állítsd false-ra, és az adó csak pénznyelőként levonásra kerül.
    depositTaxToAccount = true,
    taxAccount = 'society_government',

    -- Kerekítés: floor = lefelé, round = matematikai, ceil = felfelé.
    roundMode = 'floor',

    -- RealRPG Club adókedvezmény.
    clubLabel = 'RealRPG Club',
    clubDiscountPercent = 12,      -- 1 000 Ft 12%-a -> -120 Ft
    showClubLine = true,

    -- Fejlesztői/demo fallback. Éles szerveren inkább false legyen,
    -- és a Config.RealRPGClub alatt állítsd be, ki kap kedvezményt.
    defaultHasClub = false,

    allowNegative = false
}

-- RealRPG Club jogosultság/adókedvezmény beállítások.
-- Több módszert is támogat, így nem kell egyetlen VIP rendszerhez kötni.
Config.RealRPGClub = {
    enabled = true,

    -- ACE permission példa server.cfg-ben:
    -- add_ace identifier.license:xxxxxxxx realrpg.club allow
    useAce = true,
    acePermission = 'realrpg.club',

    -- ESX group alapú kedvezmény. Csak azt add meg, amelyik nálad tényleg club/VIP.
    useGroups = true,
    groups = {
        realrpg = true,
        vip = true,
        club = true
    },

    -- ESX metadata alapú kedvezmény. Ha a VIP scripted metadata-t állít, ide vedd fel a kulcsát.
    useMetadata = true,
    metadataKeys = { 'realrpgClub', 'realrpg_club', 'vip', 'club' },

    -- ox_inventory item alapú kedvezmény. Ha a játékosnál van realrpg_clubtagsag item, megkapja a kedvezményt.
    useInventoryItem = true,
    inventoryItems = { 'realrpg_clubtagsag' },

    -- Manuális identifier whitelist. Példa:
    -- identifiers = { ['license:xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'] = true }
    useIdentifiers = true,
    identifiers = {}
}

Config.Commands = {
    me = 'me',
    doo = 'do',
    try = 'try',
    sms = 'sms',
    pay = 'pay',
    ooc = 'b',
    oocAlias = 'ooc',
    wait = 'wait',
    sit = 'sit',
    holster = 'holster',
    demo = 'chatdemo',
    mapdemo = 'mapdemo',
    findlydemo = 'findlydemo',
    chatrefdemo = 'chatrefdemo',
    clear = 'clearseerchat'
}

-- Ezek jelennek meg automatikusan, amikor a játékos / jelet kezd gépelni.
-- A kliens mellé beolvassa a FiveM által regisztrált többi parancsot is.
Config.CommandSuggestions = {
    { name = 'b', help = 'OOC üzenet a közeledben lévő játékosoknak.', params = { { name = 'Üzenet' } } },
    { name = 'me', help = 'RP cselekvés leírása.', params = { { name = 'Üzenet' } } },
    { name = 'do', help = 'RP környezeti/tény leírás.', params = { { name = 'Üzenet' } } },
    { name = 'try', help = 'Megpróbálás / siker-nem siker eredménnyel.', params = { { name = 'Üzenet' } } },
    { name = 'sms', help = 'Teszt SMS értesítés küldése.', params = { { name = 'ID' }, { name = 'Üzenet' } } },
    { name = 'pay', help = 'Készpénz átadása adózással.', params = { { name = 'ID' }, { name = 'Összeg' } } },
    { name = 'wait', help = 'Animáció: várakozás.', params = { { name = 'Animáció' } } },
    { name = 'sit', help = 'Animáció: ülés.', params = { { name = 'Animáció' } } },
    { name = 'holster', help = 'Fegyver elrakás/elővétel animáció.' },
    { name = 'findlydemo', help = 'Findly hirdetés értesítés tesztje.' },
    { name = 'chatrefdemo', help = 'A most küldött admin/inventory referencia üzenetek tesztje.' },
    { name = 'clearseerchat', help = 'Saját chat UI törlése.' }
}

-- ESX RP név: Legacy-n általában xPlayer.getName() adja vissza.
function Config.GetDisplayName(source, xPlayer)
    if xPlayer and xPlayer.getName then
        local name = xPlayer.getName()
        if name and name ~= '' then return name end
    end
    return GetPlayerName(source) or ('ID ' .. tostring(source))
end

-- RealRPG Club kedvezmény ellenőrzés.
-- Itt van a kedvezmény script része: ACE, ESX group, ESX metadata, ox_inventory item és identifier whitelist alapján is működik.
function Config.PlayerHasClubDiscount(source, xPlayer)
    if Config.Payment.defaultHasClub then return true end
    if not Config.RealRPGClub or not Config.RealRPGClub.enabled then return false end

    local club = Config.RealRPGClub

    if club.useAce and club.acePermission and IsPlayerAceAllowed(tostring(source), club.acePermission) then
        return true
    end

    if club.useIdentifiers and club.identifiers then
        local identifier = nil
        if xPlayer then
            if xPlayer.getIdentifier then identifier = xPlayer.getIdentifier() end
            identifier = identifier or xPlayer.identifier
        end
        if identifier and club.identifiers[identifier] then return true end
    end

    if club.useGroups and club.groups and xPlayer and xPlayer.getGroup then
        local group = xPlayer.getGroup()
        if group and club.groups[group] then return true end
    end

    if club.useMetadata and xPlayer then
        for _, key in ipairs(club.metadataKeys or {}) do
            local value = nil
            if xPlayer.getMeta then
                local ok, result = pcall(function() return xPlayer.getMeta(key) end)
                if ok then value = result end
            end
            if value == nil and xPlayer.get then
                local ok, result = pcall(function() return xPlayer.get(key) end)
                if ok then value = result end
            end
            if value == true or value == 1 or value == '1' or value == 'true' or value == 'yes' then
                return true
            end
        end
    end

    if club.useInventoryItem and GetResourceState('ox_inventory') == 'started' then
        for _, itemName in ipairs(club.inventoryItems or {}) do
            local ok, count = pcall(function()
                return exports.ox_inventory:Search(source, 'count', itemName)
            end)
            if ok and tonumber(count or 0) > 0 then return true end
        end
    end

    return false
end
