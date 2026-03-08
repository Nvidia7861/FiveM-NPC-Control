Config = {}

-- Debug mode (shows all zone outlines)
Config.Debug = false

-- Command to open the zone management menu
Config.Command = 'npczone'

-- Keybind to open menu (optional, set to nil to disable)
Config.Keybind = nil -- Example: 'F5'

-- Optimization Settings for 200+ players
Config.Optimization = {
    -- Only process zones when a player is within this distance (meters)
    ActivationDistance = 200.0,
    
    -- How often to check if players are near zones (milliseconds)
    PlayerCheckInterval = 2000,
    
    -- How often to clear NPCs when zone is active (milliseconds)
    ClearInterval = 500,
    
    -- Maximum NPCs to process per tick (prevents lag spikes)
    MaxPedsPerTick = 10,
    MaxVehiclesPerTick = 5,
    
    -- Stagger zone processing across multiple frames
    StaggerProcessing = true,
}

-- Define your zones here
-- Supports: "poly", "box", "circle"
Config.Zones = {
    -- Example zones (uncomment and modify to use)
    --[[
    {
        name = "legion-square",
        type = "poly",
        points = {
            vector2(215.0, -805.0),
            vector2(215.0, -890.0),
            vector2(290.0, -890.0),
            vector2(290.0, -805.0),
        },
        minZ = 20.0,
        maxZ = 50.0,
    },
    --]]
}
