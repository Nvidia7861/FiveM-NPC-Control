local QBCore = exports['qb-core']:GetCoreObject()
local isCreating = false
local creationPoints = {}
local creationName = nil
local tempZone = nil
local previewZone = nil
local noclipActive = false
local noclipSpeed = 1.0

local LINE_COLOR = {r = 255, g = 255, b = 255, a = 200}
local POINT_COLOR = {r = 0, g = 255, b = 0, a = 200}

local function GetGroundZ(coords)
    local retval, groundZ = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z, false)
    if retval then
        return groundZ
    end
    return coords.z
end

local function DestroyTempZone()
    if tempZone then
        tempZone:destroy()
        tempZone = nil
    end
    if previewZone then
        previewZone:destroy()
        previewZone = nil
    end
end

local lastPreviewUpdate = 0
local pendingPreview = false

local function UpdatePreviewZone()
    local currentTime = GetGameTimer()
    
    if currentTime - lastPreviewUpdate < 100 then
        if not pendingPreview then
            pendingPreview = true
            CreateThread(function()
                Wait(100)
                pendingPreview = false
                UpdatePreviewZone()
            end)
        end
        return
    end
    
    lastPreviewUpdate = currentTime
    pendingPreview = false
    
    if previewZone then
        previewZone:destroy()
        previewZone = nil
    end
    
    if #creationPoints < 3 then
        return
    end
    
    local minZ, maxZ = creationPoints[1].z - 10.0, creationPoints[1].z + 20.0
    
    local points2D = {}
    for _, point in ipairs(creationPoints) do
        table.insert(points2D, vector2(point.x, point.y))
    end
    
    previewZone = PolyZone:Create(points2D, {
        name = "preview_" .. creationName,
        minZ = minZ,
        maxZ = maxZ,
        debugPoly = true,
        debugColors = {
            walls = {0, 255, 255},
            outline = {255, 255, 0},
        }
    })
end

local function SetNoClip(enabled)
    noclipActive = enabled
    local playerPed = PlayerPedId()
    
    if enabled then
        SetEntityInvincible(playerPed, true)
        SetEntityCollision(playerPed, false, false)
        SetEntityVisible(playerPed, true, false)
        SetEveryoneIgnorePlayer(PlayerId(), true)
        SetPoliceIgnorePlayer(PlayerId(), true)
        FreezeEntityPosition(playerPed, false)
    else
        local coords = GetEntityCoords(playerPed)
        local retval, groundZ = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z, false)
        
        if retval then
            SetEntityCoordsNoOffset(playerPed, coords.x, coords.y, groundZ + 1.0, true, true, true)
        end
        
        SetEntityInvincible(playerPed, false)
        SetEntityCollision(playerPed, true, true)
        SetEntityVisible(playerPed, true, false)
        SetEveryoneIgnorePlayer(PlayerId(), false)
        SetPoliceIgnorePlayer(PlayerId(), false)
        FreezeEntityPosition(playerPed, false)
        SetEntityVelocity(playerPed, 0.0, 0.0, 0.0)
    end
end

local function ProcessNoClip()
    if not noclipActive then return end
    
    local playerPed = PlayerPedId()
    local camRot = GetGameplayCamRot(2)
    local camHeading = camRot.z
    local x, y, z = 0.0, 0.0, 0.0
    
    if IsControlPressed(0, 32) then -- W
        y = y + noclipSpeed
    end
    if IsControlPressed(0, 33) then -- S
        y = y - noclipSpeed
    end
    if IsControlPressed(0, 34) then -- A
        x = x - noclipSpeed
    end
    if IsControlPressed(0, 35) then -- D
        x = x + noclipSpeed
    end
    if IsControlPressed(0, 22) then -- Space
        z = z + noclipSpeed
    end
    if IsControlPressed(0, 36) then -- LCtrl
        z = z - noclipSpeed
    end
    
    if IsControlJustPressed(0, 15) then -- Mouse Wheel Up
        noclipSpeed = noclipSpeed + 0.5
        if noclipSpeed > 10.0 then noclipSpeed = 10.0 end
    end
    if IsControlJustPressed(0, 14) then -- Mouse Wheel Down
        noclipSpeed = noclipSpeed - 0.1
        if noclipSpeed < 0.1 then noclipSpeed = 0.1 end
    end
    
    local heading = math.rad(camHeading)
    local newX = x * math.cos(heading) - y * math.sin(heading)
    local newY = x * math.sin(heading) + y * math.cos(heading)
    
    local pos = GetEntityCoords(playerPed)
    local newPos = vector3(pos.x + newX, pos.y + newY, pos.z + z)
    
    SetEntityCoordsNoOffset(playerPed, newPos.x, newPos.y, newPos.z, true, true, true)
    SetEntityHeading(playerPed, camHeading)
end

local function CancelCreation()
    isCreating = false
    SetNoClip(false)
    DestroyTempZone()
    creationPoints = {}
    creationName = nil
    noclipSpeed = 1.0
    lib.notify({title = 'NPC Zone', description = 'Zone creation cancelled', type = 'error'})
end

local function FinishPolygonCreation()
    if #creationPoints < 3 then
        lib.notify({title = 'NPC Zone', description = 'Need at least 3 points!', type = 'error'})
        return
    end
    
    SetNoClip(false)
    DestroyTempZone()
    
    local minZ, maxZ = creationPoints[1].z - 10.0, creationPoints[1].z + 20.0
    
    local points2D = {}
    for _, point in ipairs(creationPoints) do
        table.insert(points2D, vector2(point.x, point.y))
    end
    
    local zoneConfig = {
        name = creationName,
        type = "poly",
        points = points2D,
        minZ = minZ,
        maxZ = maxZ,
    }
    
    if AddZone(zoneConfig) then
        lib.notify({title = 'NPC Zone', description = 'Created: ' .. creationName, type = 'success'})
        TriggerServerEvent('npczone:saveZone', zoneConfig)
    end
    
    isCreating = false
    creationPoints = {}
    creationName = nil
    noclipSpeed = 1.0
end

local function AddPolygonPoint()
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    coords = vector3(coords.x, coords.y, coords.z)
    
    table.insert(creationPoints, coords)
    PlaySoundFrontend(-1, "OK", "HUD_FRONTEND_DEFAULT_SOUNDSET", false)
    
    UpdatePreviewZone()
end

local function RemoveLastPoint()
    if #creationPoints > 0 then
        table.remove(creationPoints)
        lib.notify({title = 'NPC Zone', description = 'Point removed. Total: ' .. #creationPoints, type = 'warning'})
        
        UpdatePreviewZone()
    end
end

local function StartPolygonCreation()
    if isCreating then
        lib.notify({title = 'NPC Zone', description = 'Already creating a zone!', type = 'error'})
        return
    end
    
    local input = lib.inputDialog('Create Polygon Zone', {
        {type = 'input', label = 'Zone Name', required = true},
    })
    
    if not input then return end
    
    creationName = input[1]
    isCreating = true
    creationPoints = {}
    noclipSpeed = 1.0
    
    SetNoClip(true)
    
    lib.notify({title = 'NPC Zone', description = 'NOCLIP ENABLED - Fly around and place points', type = 'info'})
    lib.notify({title = 'Controls', description = '[E] Add | [BACKSPACE] Remove | [ENTER] Finish | [X] Cancel | [SCROLL] Speed', type = 'info', duration = 15000})
    
    CreateThread(function()
        while isCreating do
            ProcessNoClip()
            
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            
            for i, point in ipairs(creationPoints) do
                DrawMarker(28, point.x, point.y, point.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.3, 0.3, POINT_COLOR.r, POINT_COLOR.g, POINT_COLOR.b, POINT_COLOR.a, false, false, 2, nil, nil, nil, false)
                
                DrawText3D(point.x, point.y, point.z + 0.5, tostring(i), 255, 255, 255)
            end
            
            DrawMarker(28, playerCoords.x, playerCoords.y, playerCoords.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.2, 0.2, 0.2, 255, 0, 0, 200, false, false, 2, nil, nil, nil, false)
            
            if #creationPoints > 0 then
                DrawLine(creationPoints[#creationPoints].x, creationPoints[#creationPoints].y, creationPoints[#creationPoints].z, playerCoords.x, playerCoords.y, playerCoords.z, 255, 255, 0, 255)
            end
            
            lib.showTextUI('Points: ' .. #creationPoints .. ' | Speed: ' .. string.format("%.1f", noclipSpeed) .. 'x | [E] Add | [BACKSPACE] Remove | [ENTER] Finish | [X] Cancel | [SCROLL] Speed', {position = 'top-center'})
            
            if IsControlJustPressed(0, 38) then
                AddPolygonPoint()
            elseif IsControlJustPressed(0, 177) then
                RemoveLastPoint()
            elseif IsControlJustPressed(0, 191) then
                lib.hideTextUI()
                FinishPolygonCreation()
                return
            elseif IsControlJustPressed(0, 105) then -- X key
                lib.hideTextUI()
                CancelCreation()
                return
            end
            
            Wait(0)
        end
        lib.hideTextUI()
    end)
end

function DrawText3D(x, y, z, text, r, g, b)
    local onScreen, _x, _y = World3dToScreen2d(x, y, z)
    if onScreen then
        SetTextScale(0.35, 0.35)
        SetTextFont(4)
        SetTextProportional(1)
        SetTextColour(r or 255, g or 255, b or 255, 215)
        SetTextOutline()
        SetTextEntry("STRING")
        SetTextCentre(1)
        AddTextComponentString(text)
        DrawText(_x, _y)
    end
end

local function CreateBoxZone()
    local input = lib.inputDialog('Create Box Zone', {
        {type = 'input', label = 'Zone Name', required = true},
        {type = 'number', label = 'Length', default = 50, required = true},
        {type = 'number', label = 'Width', default = 50, required = true},
    })
    
    if not input then return end
    
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    local heading = GetEntityHeading(playerPed)
    
    local zoneConfig = {
        name = input[1],
        type = "box",
        center = coords,
        length = input[2],
        width = input[3],
        heading = heading,
        minZ = coords.z - 10.0,
        maxZ = coords.z + 20.0,
    }
    
    if AddZone(zoneConfig) then
        lib.notify({title = 'NPC Zone', description = 'Created box: ' .. input[1], type = 'success'})
        TriggerServerEvent('npczone:saveZone', zoneConfig)
    end
end

local function CreateCircleZone()
    local input = lib.inputDialog('Create Circle Zone', {
        {type = 'input', label = 'Zone Name', required = true},
        {type = 'number', label = 'Radius', default = 40, required = true},
    })
    
    if not input then return end
    
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    
    local zoneConfig = {
        name = input[1],
        type = "circle",
        center = coords,
        radius = input[2],
    }
    
    if AddZone(zoneConfig) then
        lib.notify({title = 'NPC Zone', description = 'Created circle: ' .. input[1], type = 'success'})
        TriggerServerEvent('npczone:saveZone', zoneConfig)
    end
end

local function OpenDeleteMenu()
    local zoneList = GetZones()
    
    if #zoneList == 0 then
        lib.notify({title = 'NPC Zone', description = 'No zones to delete', type = 'error'})
        return
    end
    
    local options = {}
    for _, zone in ipairs(zoneList) do
        table.insert(options, {
            title = zone.name,
            description = 'Type: ' .. (zone._type or 'unknown'),
            icon = 'trash',
            onSelect = function()
                local alert = lib.alertDialog({
                    header = 'Delete Zone',
                    content = 'Are you sure you want to delete "' .. zone.name .. '"?',
                    centered = true,
                    cancel = true
                })
                
                if alert == 'confirm' then
                    if RemoveZone(zone.name) then
                        TriggerServerEvent('npczone:deleteZone', zone.name)
                        lib.notify({title = 'NPC Zone', description = 'Deleted: ' .. zone.name, type = 'success'})
                    end
                    OpenDeleteMenu()
                end
            end
        })
    end
    
    lib.registerContext({
        id = 'npczone_delete',
        title = 'Delete Zone',
        options = options
    })
    
    lib.showContext('npczone_delete')
end

local function OpenListMenu()
    local zoneList = GetZones()
    
    if #zoneList == 0 then
        lib.notify({title = 'NPC Zone', description = 'No zones active', type = 'error'})
        return
    end
    
    local options = {}
    for _, zone in ipairs(zoneList) do
        table.insert(options, {
            title = zone.name,
            description = 'Type: ' .. (zone._type or 'unknown'),
            icon = 'map-pin',
            disabled = true
        })
    end
    
    lib.registerContext({
        id = 'npczone_list',
        title = 'Active Zones (' .. #zoneList .. ')',
        options = options
    })
    
    lib.showContext('npczone_list')
end

local function OpenMainMenu()
    QBCore.Functions.TriggerCallback('npczone:checkAdmin', function(isAdmin)
        if not isAdmin then
            lib.notify({title = 'NPC Zone', description = 'You don\'t have permission', type = 'error'})
            return
        end
        
        local zoneList = GetZones()
        local debugStatus = Config.Debug and 'ON' or 'OFF'
        
        lib.registerContext({
            id = 'npczone_main',
            title = 'NPC Zone Manager',
            options = {
                {
                    title = 'Create Zone',
                    description = 'Add a new NPC clear zone',
                    icon = 'plus',
                    menu = 'npczone_create'
                },
                {
                    title = 'Delete Zone',
                    description = 'Remove an existing zone',
                    icon = 'trash',
                    onSelect = OpenDeleteMenu
                },
                {
                    title = 'List Zones',
                    description = 'View all active zones (' .. #zoneList .. ')',
                    icon = 'list',
                    onSelect = OpenListMenu
                },
                {
                    title = 'Toggle Debug',
                    description = 'Currently: ' .. debugStatus,
                    icon = Config.Debug and 'eye' or 'eye-slash',
                    onSelect = function()
                        local enabled = ToggleDebugMode()
                        lib.notify({title = 'NPC Zone', description = 'Debug: ' .. (enabled and 'ON' or 'OFF'), type = enabled and 'success' or 'error'})
                        OpenMainMenu()
                    end
                },
                {
                    title = 'Reload Zones',
                    description = 'Load zones from server',
                    icon = 'rotate',
                    onSelect = function()
                        TriggerServerEvent('npczone:requestZones')
                        lib.notify({title = 'NPC Zone', description = 'Reloading zones...', type = 'info'})
                    end
                },
            }
        })
        
        lib.registerContext({
            id = 'npczone_create',
            title = 'Create Zone',
            menu = 'npczone_main',
            options = {
                {
                    title = 'Polygon Zone',
                    description = 'Create custom shape by placing points (NOCLIP ENABLED)',
                    icon = 'draw-polygon',
                    onSelect = StartPolygonCreation
                },
                {
                    title = 'Box Zone',
                    description = 'Create rectangular zone at your position',
                    icon = 'square',
                    onSelect = CreateBoxZone
                },
                {
                    title = 'Circle Zone',
                    description = 'Create circular zone at your position',
                    icon = 'circle',
                    onSelect = CreateCircleZone
                },
            }
        })
        
        lib.showContext('npczone_main')
    end)
end

RegisterCommand(Config.Command, OpenMainMenu)

if Config.Keybind then
    RegisterKeyMapping(Config.Command, 'Open NPC Zone Manager', 'keyboard', Config.Keybind)
end

RegisterNetEvent('npczone:receiveZones')
AddEventHandler('npczone:receiveZones', function(serverZones)
    if zones then
        for i = #zones, 1, -1 do
            if zones[i] and zones[i].destroy then
                zones[i]:destroy()
            end
            table.remove(zones, i)
        end
    else
        zones = {}
    end
    
    for _, zoneConfig in ipairs(serverZones) do
        CreateZoneFromConfig(zoneConfig)
    end
    
    lib.notify({title = 'NPC Zone', description = 'Loaded ' .. #serverZones .. ' zones', type = 'success'})
end)
