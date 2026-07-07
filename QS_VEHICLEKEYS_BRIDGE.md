# qs-vehiclekeys bridge – RealRPG chat

A chat már tartalmaz qs-vehiclekeys kompatibilis event aliasokat, de a legstabilabb megoldás az, ha a qs-vehiclekeys sikeres zárás/nyitás pontjára beraksz egy bridge hívást.

## Kliens oldali ajánlott bekötés

A `qs-vehiclekeys` kliens fájljában keresd meg azt a részt, ahol a script már ténylegesen lezárta vagy kinyitotta az autót.

Zárás után:

```lua
if GetResourceState('seerp_chat_clone') == 'started' then
    exports['seerp_chat_clone']:ReportVehicleLockState(vehicle, true)
end
```

Nyitás után:

```lua
if GetResourceState('seerp_chat_clone') == 'started' then
    exports['seerp_chat_clone']:ReportVehicleLockState(vehicle, false)
end
```

## Szerver oldali alternatíva

Ha nálad a lock/unlock logika server oldalon van, ezt használd:

```lua
if GetResourceState('seerp_chat_clone') == 'started' then
    exports['seerp_chat_clone']:SendVehicleLockByPlate(source, plate, true, vehicleLabel)
end
```

Nyitásnál:

```lua
if GetResourceState('seerp_chat_clone') == 'started' then
    exports['seerp_chat_clone']:SendVehicleLockByPlate(source, plate, false, vehicleLabel)
end
```

A `vehicleLabel` opcionális. Ha nincs nálad ilyen változó, hagyd ki:

```lua
exports['seerp_chat_clone']:SendVehicleLockByPlate(source, plate, true)
```

## Teszt eventek

Kliens oldali teszthez:

```lua
TriggerEvent('seerp_chat:client:qsVehicleLockState', vehicle, true)
TriggerEvent('seerp_chat:client:qsVehicleLockState', vehicle, false)
```

Szerver oldali teszthez:

```lua
TriggerEvent('seerp_chat:server:qsVehicleLockState', {
    plate = 'ABC123',
    vehicleLabel = 'RUNE Cheburek 1200',
    locked = true
})
```

## Config

`config.lua`:

```lua
Config.AutoIntegrations.vehicleLock.provider = 'qs-vehiclekeys'
Config.AutoIntegrations.vehicleLock.qsVehicleKeys = true
Config.AutoIntegrations.vehicleLock.detectByKey = false
```

A `detectByKey = false` szándékos, mert qs-vehiclekeys mellett így nincs duplikált chat üzenet. Csak akkor állítsd true-ra, ha nem tudod berakni a fenti export hívást a qs scriptbe.
