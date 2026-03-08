zones = {}
local activeZones = {}
local playerPositions = {}
local isProcessing = false
local playerDrivenVehicles = {}

local function DebugPrint(...)
    if Config.Debug then
        print(...)
    end
end

local DoesEntityExist = DoesEntityExist
local IsEntityDead = IsEntityDead
local IsPedAPlayer = IsPedAPlayer
local GetEntityCoords = GetEntityCoords
local GetVehiclePedIsIn = GetVehiclePedIsIn
local DeleteEntity = DeleteEntity
local NetworkHasControlOfEntity = NetworkHasControlOfEntity
local SetEntityAsMissionEntity = SetEntityAsMissionEntity
local GetGamePool = GetGamePool
local IsPedInAnyVehicle = IsPedInAnyVehicle
local GetPedInVehicleSeat = GetPedInVehicleSeat
local Wait = Wait
local PlayerPedId = PlayerPedId
local GetActivePlayers = GetActivePlayers
local GetPlayerPed = GetPlayerPed
local GetEntityModel = GetEntityModel
local GetVehicleModelNumberOfSeats = GetVehicleModelNumberOfSeats
local vector3 = vector3
local ipairs = ipairs
local pairs = pairs
local table_insert = table.insert
local table_remove = table.remove
local math_abs = math.abs

local function IsNPC(entity)
    if not DoesEntityExist(entity) then return false end
    if IsEntityDead(entity) then return false end
    return not IsPedAPlayer(entity)
end

local function ShouldDeleteVehicle(vehicle)
    if not DoesEntityExist(vehicle) then return false end
    if IsEntityDead(vehicle) then return false end
    
    if playerDrivenVehicles[vehicle] then
        return false
    end
    
    local driverPed = GetPedInVehicleSeat(vehicle, -1)
    
    if driverPed ~= 0 and driverPed ~= nil then
        if IsPedAPlayer(driverPed) then
            playerDrivenVehicles[vehicle] = true
            return false
        end
        return true
    end
    
    return true
end

local function DeleteEntitySafe(entity)
    if DoesEntityExist(entity) then
        if NetworkHasControlOfEntity(entity) then
            SetEntityAsMissionEntity(entity, true, true)
            DeleteEntity(entity)
            return true
        else
            SetNetworkIdCanMigrate(NetworkGetNetworkIdFromEntity(entity), true)
            NetworkRequestControlOfEntity(entity)
            if NetworkHasControlOfEntity(entity) then
                SetEntityAsMissionEntity(entity, true, true)
                DeleteEntity(entity)
                return true
            end
        end
    end
    return false
end

local function UpdatePlayerPositions()
    playerPositions = {}
    local players = GetActivePlayers()
    for _, playerId in ipairs(players) do
        local ped = GetPlayerPed(playerId)
        if DoesEntityExist(ped) then
            table_insert(playerPositions, GetEntityCoords(ped))
        end
    end
end

local function IsPlayerNearZone(zone)
    local zoneCenter = zone.center
    local activationDist = Config.Optimization.ActivationDistance
    local activationDistSqr = activationDist * activationDist
    
    for _, playerPos in ipairs(playerPositions) do
        local dx = playerPos.x - zoneCenter.x
        local dy = playerPos.y - zoneCenter.y
        local distSqr = dx * dx + dy * dy
        if distSqr < activationDistSqr then
            return true
        end
    end
    return false
end

local function ClearNPCsInZone(zone)
    local pedIndex = zone._pedIndex or 1
    local vehIndex = zone._vehIndex or 1
    local peds = GetGamePool("CPed")
    local vehicles = GetGamePool("CVehicle")
    
    local maxPeds = Config.Optimization.MaxPedsPerTick
    local pedsProcessed = 0
    local totalPeds = #peds
    
    while pedsProcessed < maxPeds and pedIndex <= totalPeds do
        local ped = peds[pedIndex]
        pedIndex = pedIndex + 1
        
        if IsNPC(ped) then
            local pedCoords = GetEntityCoords(ped)
            if zone.min and zone.max then
                if pedCoords.x < zone.min.x or pedCoords.x > zone.max.x or
                   pedCoords.y < zone.min.y or pedCoords.y > zone.max.y then
                    goto continue_ped
                end
            end
            
            if zone:isPointInside(pedCoords) then
                if IsPedInAnyVehicle(ped, false) then
                    local vehicle = GetVehiclePedIsIn(ped, false)
                    if vehicle and vehicle ~= 0 then
                        DeleteEntitySafe(ped)
                        DeleteEntitySafe(vehicle)
                    end
                else
                    DeleteEntitySafe(ped)
                end
            end
        end
        ::continue_ped::
        pedsProcessed = pedsProcessed + 1
    end
    
    local maxVehs = Config.Optimization.MaxVehiclesPerTick
    local vehsProcessed = 0
    local totalVehs = #vehicles
    
    while vehsProcessed < maxVehs and vehIndex <= totalVehs do
        local vehicle = vehicles[vehIndex]
        vehIndex = vehIndex + 1
        
        if ShouldDeleteVehicle(vehicle) then
            local vehCoords = GetEntityCoords(vehicle)
            if zone.min and zone.max then
                if vehCoords.x < zone.min.x or vehCoords.x > zone.max.x or
                   vehCoords.y < zone.min.y or vehCoords.y > zone.max.y then
                    goto continue_veh
                end
            end
            
            if zone:isPointInside(vehCoords) then
                DeleteEntitySafe(vehicle)
            end
        end
        ::continue_veh::
        vehsProcessed = vehsProcessed + 1
    end
    
    zone._pedIndex = pedIndex > totalPeds and 1 or pedIndex
    zone._vehIndex = vehIndex > totalVehs and 1 or vehIndex
end

local function UpdateActiveZones()
    UpdatePlayerPositions()
    activeZones = {}
    
    for _, zone in ipairs(zones) do
        if IsPlayerNearZone(zone) then
            table_insert(activeZones, zone)
            if not zone._wasActive then
                zone._pedIndex = 1
                zone._vehIndex = 1
            end
            zone._wasActive = true
        else
            zone._wasActive = false
        end
    end
end

CreateThread(function()
    while GetResourceState("PolyZone") ~= "started" do
        Wait(1000)
    end
    
    TriggerServerEvent('npczone:setDebug', Config.Debug)
    
    InitializeZones()
    
    if #zones == 0 then
        DebugPrint("[NPC-Clear] No zones configured. Use /" .. Config.Command .. " to create zones.")
    end
    
    local lastPlayerCheck = 0
    local lastClearTime = 0
    local zoneIndex = 1
    
    while true do
        local currentTime = GetGameTimer()
        
        if currentTime - lastPlayerCheck >= Config.Optimization.PlayerCheckInterval then
            UpdateActiveZones()
            lastPlayerCheck = currentTime
        end
        
        if #activeZones > 0 then
            if currentTime - lastClearTime >= Config.Optimization.ClearInterval then
                if Config.Optimization.StaggerProcessing then
                    local zone = activeZones[zoneIndex]
                    if zone then
                        ClearNPCsInZone(zone)
                    end
                    
                    zoneIndex = zoneIndex + 1
                    if zoneIndex > #activeZones then
                        zoneIndex = 1
                        lastClearTime = currentTime
                    end
                else
                    for _, zone in ipairs(activeZones) do
                        ClearNPCsInZone(zone)
                    end
                    lastClearTime = currentTime
                end
            end
        end
        
        Wait(0)
    end
end)

function InitializeZones()
    for _, zoneConfig in ipairs(Config.Zones) do
        CreateZoneFromConfig(zoneConfig)
    end
    DebugPrint("[NPC-Clear] Initialized " .. #zones .. " zones from config")
end

function CreateZoneFromConfig(zoneConfig)
    local zone = nil
    
    if zoneConfig.type == "poly" then
        zone = PolyZone:Create(zoneConfig.points, {
            name = zoneConfig.name,
            minZ = zoneConfig.minZ,
            maxZ = zoneConfig.maxZ,
            debugPoly = Config.Debug,
        })
    elseif zoneConfig.type == "box" then
        zone = BoxZone:Create(zoneConfig.center, zoneConfig.length, zoneConfig.width, {
            name = zoneConfig.name,
            heading = zoneConfig.heading or 0,
            minZ = zoneConfig.minZ,
            maxZ = zoneConfig.maxZ,
            debugPoly = Config.Debug,
        })
    elseif zoneConfig.type == "circle" then
        zone = CircleZone:Create(zoneConfig.center, zoneConfig.radius, {
            name = zoneConfig.name,
            useZ = zoneConfig.useZ or false,
            debugPoly = Config.Debug,
        })
    end
    
    if zone then
        zone._type = zoneConfig.type
        zone._config = zoneConfig
        table_insert(zones, zone)
        return zone
    end
    return nil
end

function AddZone(zoneConfig)
    local zone = CreateZoneFromConfig(zoneConfig)
    if zone then
        DebugPrint("[NPC-Clear] Added zone: " .. zoneConfig.name)
        return true
    end
    return false
end

function RemoveZone(name)
    for i = #zones, 1, -1 do
        if zones[i].name == name then
            zones[i]:destroy()
            table_remove(zones, i)
            DebugPrint("[NPC-Clear] Removed zone: " .. name)
            return true
        end
    end
    return false
end

function GetZones()
    return zones
end

function ToggleDebugMode()
    Config.Debug = not Config.Debug
    for _, zone in ipairs(zones) do
        zone.debugPoly = Config.Debug
    end
    TriggerServerEvent('npczone:setDebug', Config.Debug)
    return Config.Debug
end

exports('ClearNPCs', function(zoneName)
    for _, zone in ipairs(zones) do
        if zone.name == zoneName or zoneName == nil then
            ClearNPCsInZone(zone)
        end
    end
end)

exports('GetZones', function()
    return zones
end)

CreateThread(function()
    local lastVehicle = nil
    
    while true do
        local playerPed = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(playerPed, false)
        
        if vehicle ~= 0 and vehicle ~= lastVehicle then
            playerDrivenVehicles[vehicle] = true
            lastVehicle = vehicle
        elseif vehicle == 0 then
            lastVehicle = nil
        end
        
        Wait(500)
    end
end)

CreateThread(function()
    while true do
        Wait(30000)
        
        for veh, _ in pairs(playerDrivenVehicles) do
            if not DoesEntityExist(veh) then
                playerDrivenVehicles[veh] = nil
            end
        end
    end
end)
