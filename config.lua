Config = {}

Config.Debug = false

Config.Framework = 'auto'

Config.Interaction = 'textui' -- textui vagy target rendszer megoldás (OX)

Config.InteractKey = 38
Config.InteractKeyLabel = 'E'
Config.InteractDistance = 2.2
Config.TargetDistance = 2.5

Config.TargetAllowDriveInStore = true

Config.Inventory = 'auto'

Config.FuelSystem = 'auto'

Config.PayAccount = 'bank'
Config.PayFallbackCash = true

Config.TransferPrice = 500

Config.SharedGarages = false

Config.ImpoundPrice = 1500

Config.OnRestart = 'impound'

Config.SyncFrameworkVehicles = true
Config.UpdateFrameworkTable = true

Config.SpawnInVehicle = true

Config.DefaultGarage = {
    car  = 'legion',
    boat = 'lapuerta_marina',
    air  = 'lsia_hangar'
}

Config.AdminCommand = {
    enabled = true,
    name = 'bsgiveveh',
    restricted = 'group.admin'
}

Config.PlatePrefix = 'BS'

Config.Blips = {
    car     = { sprite = 357, color = 27, scale = 0.72 },
    boat    = { sprite = 356, color = 27, scale = 0.72 },
    air     = { sprite = 359, color = 27, scale = 0.72 },
    impound = { sprite = 68,  color = 27, scale = 0.72 }
}

Config.StoreMarker = {
    type = 36,
    size = vec3(1.4, 1.4, 1.4),
    color = { r = 110, g = 40, b = 255, a = 180 },
    bob = true,
    rotate = true
}

Config.GiveKeys = function(vehicle, plate)
    if GetResourceState('qb-vehiclekeys') == 'started' then
        TriggerEvent('vehiclekeys:client:SetOwner', plate)
    elseif GetResourceState('qbx_vehiclekeys') == 'started' then
        TriggerServerEvent('qb-vehiclekeys:server:AcquireVehicleKeys', plate)
    elseif GetResourceState('wasabi_carlock') == 'started' then
        exports.wasabi_carlock:GiveKey(plate)
    elseif GetResourceState('MrNewbVehicleKeys') == 'started' then
        exports.MrNewbVehicleKeys:GiveKeys(vehicle)
    end
end

Config.Garages = {
    ['legion'] = {
        label = 'Legion Square Parking',
        type = 'car',
        coords = vec4(215.83, -809.21, 30.73, 248.0),
        ped = 's_m_y_valet_01',
        storePoint = vec3(223.86, -799.64, 30.66),
        storeRadius = 8.0,
        spawnPoints = {
            vec4(229.70, -800.11, 30.57, 157.0),
            vec4(232.15, -793.82, 30.60, 160.0),
            vec4(234.62, -787.41, 30.61, 160.0),
            vec4(236.97, -781.05, 30.64, 160.0)
        },
        blip = true
    },
    ['pinkcage'] = {
        label = 'Pink Cage Motel Parking',
        type = 'car',
        coords = vec4(273.43, -343.99, 44.91, 160.0),
        ped = 's_m_y_valet_01',
        storePoint = vec3(282.78, -335.32, 44.92),
        storeRadius = 7.0,
        spawnPoints = {
            vec4(270.94, -342.96, 44.92, 161.5),
            vec4(277.62, -340.01, 44.92, 160.0),
            vec4(284.10, -342.50, 44.92, 160.0)
        },
        blip = true
    },
    ['paleto'] = {
        label = 'Paleto Bay Parking',
        type = 'car',
        coords = vec4(105.36, 6613.59, 32.40, 225.0),
        ped = 's_m_m_autoshop_01',
        storePoint = vec3(126.28, 6609.69, 31.86),
        storeRadius = 8.0,
        spawnPoints = {
            vec4(128.78, 6622.99, 31.78, 315.0),
            vec4(124.92, 6618.81, 31.81, 315.0)
        },
        blip = true
    },
    ['lapuerta_marina'] = {
        label = 'La Puerta Marina',
        type = 'boat',
        coords = vec4(-735.87, -1325.08, 1.60, 230.0),
        ped = 's_m_m_dockwork_01',
        storePoint = vec3(-722.51, -1335.10, 0.12),
        storeRadius = 14.0,
        spawnPoints = {
            vec4(-718.87, -1320.18, 0.12, 45.0)
        },
        blip = true
    },
    ['lsia_hangar'] = {
        label = 'LSIA Hangar',
        type = 'air',
        coords = vec4(-1617.14, -3145.52, 13.99, 330.0),
        ped = 's_m_y_airworker',
        storePoint = vec3(-1650.53, -3141.10, 13.99),
        storeRadius = 18.0,
        spawnPoints = {
            vec4(-1657.99, -3134.38, 13.99, 330.0)
        },
        blip = true
    }
}

Config.Impounds = {
    ['davis_impound'] = {
        label = 'City Impound Lot',
        type = 'car',
        coords = vec4(409.25, -1622.88, 29.29, 230.0),
        ped = 's_m_m_security_01',
        price = 1500,
        spawnPoints = {
            vec4(405.64, -1643.40, 29.29, 229.0),
            vec4(408.52, -1646.10, 29.29, 229.0),
            vec4(411.40, -1648.70, 29.29, 229.0)
        },
        blip = true
    },
    ['boat_impound'] = {
        label = 'Harbor Impound',
        type = 'boat',
        coords = vec4(-772.98, -1430.76, 1.60, 50.0),
        ped = 's_m_m_dockwork_01',
        price = 2500,
        spawnPoints = {
            vec4(-788.13, -1452.62, 0.12, 140.0)
        },
        blip = true
    },
    ['air_impound'] = {
        label = 'Airfield Impound',
        type = 'air',
        coords = vec4(-1243.06, -3391.85, 13.94, 60.0),
        ped = 's_m_y_airworker',
        price = 5000,
        spawnPoints = {
            vec4(-1275.12, -3388.00, 13.94, 330.0)
        },
        blip = true
    }
}
