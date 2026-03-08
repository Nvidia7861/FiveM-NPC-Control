local savedZones = {}
local saveFile = 'saved_zones.json'
local QBCore = nil
local debugEnabled = false

local function GetQBCore()
    if QBCore then return QBCore end
    QBCore = exports['qb-core']:GetCoreObject()
    return QBCore
end

local function DebugPrint(...)
    if debugEnabled then
        print(...)
    end
end

local function LoadZonesFromFile()
    local file = LoadResourceFile(GetCurrentResourceName(), saveFile)
    if file then
        savedZones = json.decode(file) or {}
        DebugPrint("[NPC-Clear] Loaded " .. #savedZones .. " zones from " .. saveFile)
    else
        savedZones = {}
        DebugPrint("[NPC-Clear] No saved zones file found, creating new")
    end
    return savedZones
end

local function SaveZonesToFile()
    local file = json.encode(savedZones)
    SaveResourceFile(GetCurrentResourceName(), saveFile, file, -1)
    DebugPrint("[NPC-Clear] Saved " .. #savedZones .. " zones to " .. saveFile)
end

local function IsAdmin(source)
    if source == 0 then
        return true
    end
    
    local Core = GetQBCore()
    if not Core then return false end
    
    local Player = Core.Functions.GetPlayer(source)
    if not Player then
        return false
    end
    
    return Core.Functions.HasPermission(source, 'admin') or Core.Functions.HasPermission(source, 'god')
end

local function Initialize()
    local Core = GetQBCore()
    if not Core then
        print("[NPC-Clear] ERROR: Could not get QBCore object!")
        return
    end
    
    Core.Functions.CreateCallback('npczone:checkAdmin', function(source, cb)
        cb(IsAdmin(source))
    end)
    
    RegisterNetEvent('npczone:requestZones')
    AddEventHandler('npczone:requestZones', function()
        local src = source
        if not IsAdmin(src) then
            TriggerClientEvent('QBCore:Notify', src, 'You don\'t have permission to use this command', 'error')
            return
        end
        TriggerClientEvent('npczone:receiveZones', src, savedZones)
    end)
    
    RegisterNetEvent('npczone:saveZone')
    AddEventHandler('npczone:saveZone', function(zoneConfig)
        local src = source
        if not IsAdmin(src) then
            DebugPrint("[NPC-Clear] Player " .. src .. " tried to save zone without permission")
            return
        end
        
        local found = false
        for i, zone in ipairs(savedZones) do
            if zone.name == zoneConfig.name then
                savedZones[i] = zoneConfig
                found = true
                break
            end
        end
        
        if not found then
            table.insert(savedZones, zoneConfig)
        end
        
        SaveZonesToFile()
        DebugPrint("[NPC-Clear] Player " .. src .. " saved zone: " .. zoneConfig.name)
    end)
    
    RegisterNetEvent('npczone:deleteZone')
    AddEventHandler('npczone:deleteZone', function(zoneName)
        local src = source
        if not IsAdmin(src) then
            DebugPrint("[NPC-Clear] Player " .. src .. " tried to delete zone without permission")
            return
        end
        
        for i, zone in ipairs(savedZones) do
            if zone.name == zoneName then
                table.remove(savedZones, i)
                SaveZonesToFile()
                DebugPrint("[NPC-Clear] Player " .. src .. " deleted zone: " .. zoneName)
                return
            end
        end
    end)
    
    DebugPrint("[NPC-Clear] Server initialized successfully")
end

AddEventHandler('onResourceStart', function(resourceName)
    if GetCurrentResourceName() == resourceName then
        LoadZonesFromFile()
        
        CreateThread(function()
            local attempts = 0
            while attempts < 30 do
                local success, result = pcall(function()
                    return exports['qb-core']:GetCoreObject()
                end)
                
                if success and result then
                    QBCore = result
                    Initialize()
                    break
                end
                
                attempts = attempts + 1
                Wait(1000)
            end
            
            if attempts >= 30 then
                print("[NPC-Clear] ERROR: Failed to get QBCore after 30 attempts!")
            end
        end)
    end
end)

AddEventHandler('onResourceStart', function(resourceName)
    if GetCurrentResourceName() == resourceName then
        CreateThread(function()
            Wait(10000)
            local players = GetPlayers()
            for _, playerId in ipairs(players) do
                TriggerClientEvent('npczone:receiveZones', tonumber(playerId), savedZones)
            end
        end)
    end
end)

RegisterNetEvent('npczone:setDebug')
AddEventHandler('npczone:setDebug', function(enabled)
    debugEnabled = enabled
end)
