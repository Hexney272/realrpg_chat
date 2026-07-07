# RealRPG-stílusú ESX Legacy chat / RP buborék rendszer

Ez a verzió már a küldött referencia képhez van igazítva:

- bal oldali lila/rózsaszín RealRPG chat/action buborékok
- avatar kör a buborék **jobb oldalán**, mint a képen
- az új üzenetek felülre kerülnek, a régiek lejjebb csúsznak
- `/me` lila buborék
- `/do` piros/rózsaszín buborék
- `/me` és `/do` a karakter felett is NUI buborékként jelenik meg, nem GTA 3D textként
- karakter felett a buborék ugyan olyan lekerekített, árnyékos panel, mint a chatben
- karakter feletti buborékon alapból nincs avatar, mint a referencia képen
- admin értesítés fekete buborékkal és sárga kör ikonnal
- T betűre nyíló chat input
- pénzátadás pontosított fekete/szürkés áttetsző panellel, bal oldali zöld ember ikonnal, adóval és RealRPG Club kedvezménnyel
- Quasar Smartphone V3 / PRO SMS bridge előkészítve
- seatbelt és telefon elővétel/elrakás automata `/me` támogatás
- ox_inventory tárgyhasználat RP buborékokkal: étel/ital/cigi/med itemeknél automatikus üzenet

## Telepítés

Másold a mappát ide:

```cfg
resources/[local]/realrpg_chat
```

`server.cfg`:

```cfg
ensure es_extended
ensure realrpg_chat
```

Ha a default FiveM `chat` resource zavarja a T gombot:

```cfg
stop chat
ensure realrpg_chat
```

Ha korábban már át volt kötve a billentyű, FiveM-ben nézd meg:

```txt
Settings → Key Bindings → FiveM → RealRPG chat megnyitása
```

## Teszt

Játékban:

```txt
/chatdemo
```

Ez kirakja a referencia képen látható stílusú lila/piros buborékokat, admin értesítést, karakter feletti RP buborékot és pénzátadás panelt.

## Parancsok

```txt
/me szöveg
/do szöveg
/try szöveg
/sms [id] [szöveg]
/pay [id] [összeg]
/chatdemo
/clearseerchat
```

## Fontosabb config állítások

`config.lua`:

```lua
Config.UI = {
    actionLeft = '142px',
    actionTop = '18px',
    actionWidth = '455px',
    paymentLeft = '74px',
    paymentTop = '49vh',
    paymentWidth = '365px'
}
```

Karakter feletti buborék:

```lua
Config.Overhead = {
    renderer = 'nui',
    zOffset = 0.58,
    screenOffsetY = -10,
    bubbleWidth = 335,
    avatar = false
}
```

Ha túl fent/lent van:

- `zOffset` nagyobb = feljebb
- `zOffset` kisebb = lejjebb
- `screenOffsetY = -20` = még feljebb a képernyőn

Ha a karakter felett is akarsz avatart:

```lua
avatar = true
```

## Automata RP üzenetek

Seatbelt:

```txt
** Karakternév Becsatolta az övét. **
** Karakternév Kicsatolta az övét. **
```

Telefon:

```txt
** Karakternév Elővett egy RealPhone 17 Pro Max-ot. **
** Karakternév Elrakott egy RealPhone 17 Pro Max-ot. **
```

SMS:

```txt
** SMS-t kapott. (Küldő neve) **
```



## Tárgyhasználat üzenetek

Az ox_inventory item használatnál automatikusan ilyen buborékot ír ki a közelben állóknak:

```txt
** Mauro Luigi ivott valamit (Sprunk (dobozos)) **
** Mauro Luigi evett valamit (Burger) **
```

A referencia kép alapján ezeknél az avatar bal oldalon van. A rendszer alapból csak a `Config.ItemUse` alatt megadott/kategorizált itemekre ír üzenetet.

Ha saját itemet akarsz hozzáadni:

```lua
Config.ItemUse.customTexts = {
    sprunk = 'ivott valamit (%s)',
    burger = 'evett valamit (%s)',
    my_custom_drink = 'ivott valamit (%s)'
}
```

Ha minden item használatára szeretnél üzenetet:

```lua
Config.ItemUse.showUnknownItems = true
```

Más scriptből kézzel is hívható:

Client:

```lua
exports['realrpg_chat']:SendItemUseMessage('sprunk', 'Sprunk (dobozos)')
```

Server:

```lua
exports['realrpg_chat']:SendItemUseMessage(source, 'sprunk', 'Sprunk (dobozos)')
```


## Pénzátadás, adózás és RealRPG Club adókedvezmény

A `/pay [id] [összeg]` már nem csak UI-t mutat, hanem szerver oldalon ténylegesen számolja és levonja az adót.

Alap példa 50 000 Ft átadásnál:

```txt
Adó: 1 000 Ft
RealRPG Club adókedvezmény (12%): -120 Ft
Levont adó: 880 Ft
Kaptál 49 120 Ft összeget.
```

A küldő játékostól a teljes megadott összeg kerül levonásra, a fogadó a nettó összeget kapja meg, a levont adó pedig opcionálisan bekerül egy society/addon accountba.

Config:

```lua
Config.Payment = {
    taxEnabled = true,
    taxPercent = 2,
    depositTaxToAccount = true,
    taxAccount = 'society_government',
    clubLabel = 'RealRPG Club',
    clubDiscountPercent = 12,
    defaultHasClub = false
}
```

Ha nincs `society_government` accountod, vagy nem akarod kasszába tenni az adót:

```lua
depositTaxToAccount = false
```

RealRPG Club kedvezmény többféleképpen adható:

```lua
Config.RealRPGClub = {
    useAce = true,
    acePermission = 'realrpg.club',
    useGroups = true,
    groups = { realrpg = true, vip = true, club = true },
    useMetadata = true,
    metadataKeys = { 'realrpgClub', 'realrpg_club', 'vip', 'club' },
    useInventoryItem = true,
    inventoryItems = { 'realrpg_clubtagsag' },
    useIdentifiers = true,
    identifiers = {}
}
```

ACE példa `server.cfg`-be:

```cfg
add_ace identifier.license:xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx realrpg.club allow
```

Identifier whitelist példa:

```lua
identifiers = {
    ['license:xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'] = true
}
```

## Quasar Smartphone V3 / PRO

Ha a Quasar nem ad publikus SMS eventet, az SMS fogadás részhez ezt tedd be:

```lua
TriggerEvent('realrpg_chat:client:smsReceived', senderName)
```

Szerver oldalról:

```lua
exports['realrpg_chat']:SendSmsReceived(targetSource, senderName)
```

## Más scriptből használat

Client:

```lua
exports['realrpg_chat']:SendMeMessage('Becsatolta az övét.')
exports['realrpg_chat']:SendDoMessage('SMS-t kapott. (Giorgio Fenucci)')
```

Server:

```lua
exports['realrpg_chat']:SendMeMessage(source, 'Becsatolta az övét.')
exports['realrpg_chat']:SendDoMessage(source, 'SMS-t kapott. (Giorgio Fenucci)')
```

## Telefon térkép / koordináta kijelölés értesítés

A küldött kép alapján bekerült a fekete, bal oldali rendszer értesítés:

```txt
A koordináta megjelölésre került a térképeden!
Átléptél a határon egy légijárművel.
```

Teszt:

```txt
/mapdemo
```

A waypoint/telefon térkép kijelölés automatikus érzékelése alapból aktív:

```lua
Config.SystemNotifications.Map.detectWaypointSet = true
```

Ha csak a Quasar telefon map appból akarod kiíratni, és ne jelenjen meg sima GTA térképes waypointnál, állítsd false-ra, majd a telefon scriptedben hívd ezt:

```lua
TriggerEvent('realrpg_chat:client:mapMarked')
```

Server oldalról:

```lua
exports['realrpg_chat']:ShowMapMarked(source)
```

Légijármű határ átlépéshez kliens oldalról:

```lua
TriggerEvent('realrpg_chat:client:airBorderCrossed')
```

Server oldalról:

```lua
exports['realrpg_chat']:ShowAirBorderCrossed(source)
```

Egyedi fekete értesítés:

```lua
TriggerEvent('realrpg_chat:client:systemNotification', 'Szöveg ide', 'assets/phone.svg')
```

## Findly (Quasar Smartphone V3) hirdetés értesítés

Ha a Quasar Smartphone V3 Findly (piactér) appjában valaki felad egy hirdetést, a chatben megjelenik ez a sárga hátterű, fekete szövegű üzenet:

```txt
[Findly] - Új hirdetés
```

Teszt (mindenkinek kiírja, ha `broadcast = true`):

```txt
/findlydemo
```

A rendszer alapból figyeli a legelterjedtebb Quasar Findly/piactér kliens eventneveket (`config.lua` → `Config.SystemNotifications.Findly.events`). Ha a te Findly app verziód más eventet dob a hirdetés feladásakor, csak írd hozzá ezt a listát:

```lua
Config.SystemNotifications.Findly.events = {
    'realrpg_chat:client:findlyAdPosted',
    'qs-smartphone:client:findlyAdPosted',
    -- ide írd a saját Findly appod tényleges eventjét
}
```

Ha a hirdetés feladása szerver oldalon dől el (pl. adatbázisba mentés után), állítsd be a `serverEvents` listát ugyanígy:

```lua
Config.SystemNotifications.Findly.serverEvents = {
    'realrpg_chat:server:findlyAdPosted',
    -- ide írd a saját Findly appod szerver eventjét
}
```

Alapból mindenkinek megjelenik a szerveren (`broadcast = true`). Ha csak a hirdetést feladó játékosnak akarod kiírni, állítsd `false`-ra:

```lua
Config.SystemNotifications.Findly.broadcast = false
```

### Csak telefonnal rendelkezőknek jelenjen meg

Alapból (`requirePhone = true`) az értesítés **csak azoknak a játékosoknak jelenik meg, akiknél tényleg van telefon** az inventoryban. Akinél nincs telefon, az nem kap semmit (sem broadcast, sem poster-only módban).

```lua
Config.SystemNotifications.Findly.requirePhone = true

-- Ha nálad más az item neve, vagy több telefon item is van (pl. sima + prémium):
Config.SystemNotifications.Findly.phoneItems = { 'phone' }
```

Alapból `ox_inventory`-t használ az ellenőrzéshez (`exports.ox_inventory:Search(source, 'count', itemName)`). Ha más inventory rendszert használsz, állítsd `export`-ra és add meg a saját ellenőrző exportodat:

```lua
Config.SystemNotifications.Findly.inventorySystem = 'export'
Config.SystemNotifications.Findly.phoneCheckExport = {
    resource = 'qs-smartphone-pro',
    export = 'HasPhone' -- (targetSource, phoneItems) -> true/false
}
```

Ha nem akarod a telefon-ellenőrzést (mindenki megkapja telefontól függetlenül, mint korábban):

```lua
Config.SystemNotifications.Findly.requirePhone = false
```

Kliens oldali direkt hívás (bárhonnan):

```lua
TriggerEvent('realrpg_chat:client:findlyAdPosted')
```

Server oldali export:

```lua
exports['realrpg_chat']:ShowFindlyAdPosted()
```

### RealRPG Club item ox_inventory-hez

Az adókedvezmény most alapból ehhez az itemhez van kötve:

```lua
realrpg_clubtagsag
```

Tedd be az `ox_inventory/data/items.lua` fájlba például így:

```lua
['realrpg_clubtagsag'] = {
    label = 'RealRPG Club tagság',
    weight = 0,
    stack = false,
    close = true,
    description = 'RealRPG Club tagság, amely pénzátadásnál adókedvezményt ad.'
},
```

A kedvezményhez elég, ha a játékos inventoryjában van ez az item. Nem kell használnia, a `/pay` automatikusan ellenőrzi.

## OOC /b és parancs ajánló

Új funkciók ebben a verzióban:

- `/b [Üzenet]` és `/ooc [Üzenet]` OOC közeli chat.
- A buborék világos/szürke RealRPG stílusú, jobb oldali avatarral.
- OOC üzenet karakter felett is megjelenik NUI buborékkal.
- Ha a chat inputban `/` jelet írsz, megjelenik a parancslista.
- TAB-bal kiegészíthető a kijelölt parancs.
- Fel/le nyíllal lehet navigálni a parancsok között.
- Kompatibilis a default `chat:addSuggestion`, `chat:addSuggestions`, `chat:removeSuggestion` eventekkel is.

A kézzel szerkeszthető parancslista itt van:

```lua
Config.CommandSuggestions = {
    { name = 'b', help = 'OOC üzenet a közeledben lévő játékosoknak.', params = { { name = 'Üzenet' } } },
    { name = 'me', help = 'RP cselekvés leírása.', params = { { name = 'Üzenet' } } },
}
```

Az OOC beállításai:

```lua
Config.OOC = {
    enabled = true,
    command = 'b',
    alias = 'ooc',
    distance = 22.0,
    showOverhead = true
}
```

---

## 1.3.0 - Admin / inventory / vehicle referencia kiegészítés

Ebben a verzióban bekerültek a most küldött képeken látható új chat típusok és funkciók:

- fekete admin jail panel sárga admin ikonnal
- fekete kick/punishment panel piros ikonként
- név, adminnév, idő és indok arany kiemeléssel
- inventory/system hibapanel: `A tárgy nem helyezhető el. (slot)`
- wait panel: `Kérlek várj!`
- telefon csörgés RP üzenet: `** Csörög a telefonja. (Név) **`
- jármű kesztyűtartó/csomagtartó RP üzenetek
- jármű zárás/nyitás és ponyva RP üzenetek
- OOC buborék világos, referencia-stílusú kinézettel
- az RP/action buborékok alapból bal oldali avatarral jelennek meg, ahogy a képeken látszik

Teszt parancs:

```txt
/chatrefdemo
```

Ez egymás után kirakja a képeken látott admin jail, kick, tárgyhasználat, inventory hiba, kesztyűtartó, zárás és ponyva üzeneteket.

## Server oldali exportok

Admin jail üzenet:

```lua
exports['realrpg_chat']:SendAdminJailMessage(
    'Admin 1 Takama',
    'Jeffry Gomes',
    120,
    'OOC stílus'
)
```

Kick üzenet:

```lua
exports['realrpg_chat']:SendKickMessage(
    'Sergio Dolen',
    'Admin 1 Takama',
    'AFK'
)
```

Inventory hiba / rendszer üzenet:

```lua
exports['realrpg_chat']:ShowInventoryNotification(source, 'slot')
exports['realrpg_chat']:ShowInventoryNotification(source, 'busy', 'wait')
```

Jármű storage üzenetek:

```lua
-- belenézett a kesztyűtartóba
exports['realrpg_chat']:SendVehicleStorageOpen(source, 'glovebox')

-- berakott itemet
exports['realrpg_chat']:SendVehicleStorageItem(
    source,
    'put',
    'glovebox',
    'RUNE Cheburek 1200',
    'Meth (2g)',
    'Low'
)

-- kivett itemet
exports['realrpg_chat']:SendVehicleStorageItem(
    source,
    'take',
    'glovebox',
    'RUNE Cheburek 1200',
    'Meth (2g)',
    'Low'
)

-- jármű zárása / nyitása
exports['realrpg_chat']:SendVehicleLockMessage(source, 'RUNE Cheburek 1200', true)
exports['realrpg_chat']:SendVehicleLockMessage(source, 'RUNE Cheburek 1200', false)

-- ponyva
exports['realrpg_chat']:SendVehicleTarpMessage(source, 'RUNE Cheburek 1200')
```

Telefon csörgés:

```lua
exports['realrpg_chat']:SendPhoneRinging(source, 'Mauro Luigi')
```

## Client oldali exportok / eventek

Client oldalról is tudod triggerelni a saját scriptedben:

```lua
exports['realrpg_chat']:PhoneRinging('Mauro Luigi')
exports['realrpg_chat']:ShowInventoryNotification('slot')
exports['realrpg_chat']:SendVehicleStorageOpen('glovebox')
exports['realrpg_chat']:SendVehicleStorageItem({
    action = 'put',
    storage = 'glovebox',
    vehicle = 'RUNE Cheburek 1200',
    item = 'Meth (2g)',
    level = 'Low'
})
exports['realrpg_chat']:SendVehicleLockMessage('RUNE Cheburek 1200', true)
exports['realrpg_chat']:SendVehicleTarpMessage('RUNE Cheburek 1200')
```

Eventként:

```lua
TriggerEvent('realrpg_chat:client:inventoryNotify', 'slot')
TriggerEvent('realrpg_chat:client:vehicleStorageOpen', 'glovebox')
TriggerEvent('realrpg_chat:client:vehicleStorageItem', {
    action = 'put',
    storage = 'glovebox',
    vehicle = 'RUNE Cheburek 1200',
    item = 'Meth (2g)',
    level = 'Low'
})
```

Admin jail/kick üzenethez inkább server exportot használj, ne kliens eventet, mert azt játékos oldalon könnyebb hamisítani.

## 1.3.1 - Automata inventory / jármű bridge javítás

Ebben a verzióban a referencia üzenetek már nem csak manuális exporttal működnek, hanem automatikusan is fel tudnak csatlakozni a custom ox_inventory eseményeire.

### Amit automatikusan kezel

- csomagtartó / kesztyűtartó megnyitás
- tárgy berakása csomagtartóba / kesztyűtartóba
- tárgy kivétele csomagtartóból / kesztyűtartóból
- földre ledobott item RP üzenet
- földről felvett item RP üzenet
- jármű zárás / nyitás kliens oldali detektálással vagy külön eventtel

### Fontos

A teljesen pontos, hibamentes működéshez használd a mellékelt inventory chatbridge patch-et is. Abban az inventory csak sikeres művelet után emiteli az alábbi eseményeket:

```lua
TriggerEvent('ox_inventory:server:vehicleStorageOpened', source, data)
TriggerEvent('ox_inventory:server:vehicleStorageItemMoved', source, data)
TriggerEvent('ox_inventory:server:worldItemDropped', source, item)
TriggerEvent('ox_inventory:server:worldItemPickedUp', source, item)
```

Ha nem a patchelt inventoryt használod, akkor a `config.lua` alatt bekapcsolható a fallback:

```lua
Config.AutoIntegrations.oxInventory.fallbackNetEvents = true
```

Ez viszont közvetlen net event alapján figyel, ezért hibás inventory műveletnél is megjelenhet RP üzenet. A patchelt inventory eventes megoldás a javasolt.

### Jármű zárás/nyitás

A chat alapból figyeli az U és L gombot, és ha a közelben lévő jármű lock state-je tényleg megváltozik, kiírja a zárás/nyitás üzenetet. Ha a key scripted mást használ, a control ID-t itt állítsd:

```lua
Config.AutoIntegrations.vehicleLock.keys = { 303, 182 }
```

Más scriptből direkt hívás:

```lua
TriggerClientEvent('realrpg_chat:client:vehicleLocked', source)
TriggerClientEvent('realrpg_chat:client:vehicleUnlocked', source)
```

vagy server export:

```lua
exports['realrpg_chat']:SendVehicleLockMessage(source, 'RUNE Cheburek 1200', true)
exports['realrpg_chat']:SendVehicleLockMessage(source, 'RUNE Cheburek 1200', false)
```

## qs-vehiclekeys zárás/nyitás bridge

Ez a verzió tartalmaz qs-vehiclekeys kompatibilis lock/unlock bridge-et.

Ajánlott bekötés a `qs-vehiclekeys` sikeres lock/unlock részébe:

```lua
-- zárás után
exports['realrpg_chat']:ReportVehicleLockState(vehicle, true)

-- nyitás után
exports['realrpg_chat']:ReportVehicleLockState(vehicle, false)
```

Server oldali alternatíva:

```lua
exports['realrpg_chat']:SendVehicleLockByPlate(source, plate, true, vehicleLabel)
exports['realrpg_chat']:SendVehicleLockByPlate(source, plate, false, vehicleLabel)
```

Részletesen: `QS_VEHICLEKEYS_BRIDGE.md`.
