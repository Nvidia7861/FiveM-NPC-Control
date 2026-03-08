# NPC Clear Zone

A highly optimized FiveM script for QBCore servers that creates zones using PolyZone to automatically delete NPCs (peds) and NPC-driven vehicles within designated areas. Perfect for preventing unwanted NPC spawns in specific areas of your server.

## Features

- 🎯 **Zone-Based NPC Clearing** - Delete walking NPCs and NPC vehicles within defined zones
- 📐 **Multiple Zone Types** - Support for Polygon, Box, and Circle zones
- 🎮 **In-Game Zone Creation** - Create zones easily through an ox_lib menu with real-time visual preview
- ✈️ **NoClip Mode for PolyZones** - Built-in noclip system for easy point placement when creating polygon zones
- 👁️ **Visual Debug Mode** - See zone boundaries in-game with 3D visualization
- ⚡ **Optimized for High Player Count** - Built to handle 200+ players with minimal performance impact
- 💾 **Persistent Zones** - Zones saved to JSON file, persist across server restarts
- 🔧 **Easy Configuration** - Add zones manually in config or create them in-game

## Performance Optimizations

| Feature | Description |
|---------|-------------|
| Distance-Based Activation | Zones only process when players are within 200m |
| Cached Player Positions | Updated every 2 seconds instead of every tick |
| Batch Processing | Max 10 peds + 5 vehicles per tick to prevent lag spikes |
| Staggered Processing | Only 1 active zone processed per frame |
| Bounding Box Pre-Check | Quick X/Y check before expensive polygon math |
| Cached Native Functions | All GTA natives cached locally for faster execution |

## Dependencies

- [qb-core](https://github.com/qbcore-framework/qb-core)
- [ox_lib](https://github.com/overextended/ox_lib)
- [PolyZone](https://github.com/mkafrin/PolyZone)

## Installation

1. Download the latest release from the [Releases]
2. Extract the folder into your `resources` directory
3. Rename the folder to `npc-clear-zone` (if needed)
4. Add to your `server.cfg`:
```
ensure qb-core
ensure ox_lib
ensure PolyZone
ensure npc-clear-zone
```
5. Restart your server

## Usage

### Opening the Menu

Use the command `/npczone` to open the zone management menu (requires QBCore admin/god permission).

### Menu Options

- **Create Zone**
  - **Polygon Zone** - Create custom shape by placing points with E key
  - **Box Zone** - Create rectangular zone at your position
  - **Circle Zone** - Create circular zone at your position
- **Delete Zone** - Remove an existing zone
- **List Zones** - View all active zones
- **Toggle Debug** - Show/hide zone boundaries
- **Reload Zones** - Load zones from server

### Creating a Polygon Zone (With NoClip)

1. Select "Polygon Zone" from the menu
2. Enter a name for the zone
3. **NoClip is automatically enabled** - you can now fly around!
4. Fly to each corner and press **E** to place a point
5. Press **BACKSPACE** to remove the last point
6. Press **ENTER** to finish (minimum 3 points required)
7. NoClip automatically disables when done

**NoClip Controls:**
- **W/A/S/D** - Move around
- **Space** - Go up
- **LCtrl** - Go down
- **Mouse Scroll** - Adjust speed (0.5x to 10x)
- **E** - Place point at current position
- **BACKSPACE** - Remove last point
- **ENTER** - Finish creation

### Manual Configuration

You can also add zones manually in `config.lua`:

```lua
Config.Zones = {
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
    {
        name = "hospital",
        type = "box",
        center = vector3(298.0, -584.0, 43.0),
        length = 50.0,
        width = 50.0,
        heading = 0,
        minZ = 30.0,
        maxZ = 60.0,
    },
    {
        name = "police-station",
        type = "circle",
        center = vector3(441.0, -982.0, 30.0),
        radius = 40.0,
    },
}
```

## Configuration

### Config.lua Options

```lua
Config = {}

-- Debug mode (shows all zone outlines)
Config.Debug = false

-- Command to open the zone management menu
Config.Command = 'npczone'

-- Keybind to open menu (optional, set to nil to disable)
Config.Keybind = nil -- Example: 'F5'

-- Optimization Settings
Config.Optimization = {
    ActivationDistance = 200.0,     -- Only process zones when players are within this distance (meters)
    PlayerCheckInterval = 2000,     -- How often to check if players are near zones (milliseconds)
    ClearInterval = 500,            -- How often to clear NPCs when zone is active (milliseconds)
    MaxPedsPerTick = 10,            -- Maximum NPCs to process per tick
    MaxVehiclesPerTick = 5,         -- Maximum vehicles to process per tick
    StaggerProcessing = true,       -- Stagger zone processing across multiple frames
}
```

## Commands

| Command | Description | Permission |
|---------|-------------|------------|
| `/npczone` | Open zone management menu | Admin/God |

## Admin Permissions

The script checks for QBCore permissions. Players with `admin` or `god` permission can use the menu.

To set permissions in your server:
```
add_ace group.admin qbcore.admin allow
```

Or use your server's admin management system.

## How It Works

1. **Zone Activation**: Zones only become "active" when a player is within the `ActivationDistance` (default: 200m)
2. **NPC Detection**: The script scans for NPC peds and vehicles within active zones
3. **Batch Processing**: NPCs are deleted in small batches to prevent lag spikes
4. **Player Protection**: Player peds and vehicles with players inside are never deleted

## Zone Storage

- **Config Zones**: Defined in `config.lua`, loaded on server start
- **Created Zones**: Saved to `saved_zones.json` in the script folder, persist across restarts

## Troubleshooting

### Zones not showing in menu
- Ensure you have admin/god permissions in QBCore
- Check server console for errors
- Try using "Reload Zones" option in menu

### NPCs not being deleted
- Check if zone is active (toggle debug to see zone boundaries)
- Verify `ActivationDistance` covers the area
- Ensure `Config.Debug = true` and check console for messages

### Performance issues
- Lower `MaxPedsPerTick` and `MaxVehiclesPerTick`
- Reduce `ActivationDistance`
- Increase `ClearInterval`

## Exports

```lua
-- Manually trigger NPC clearing for a zone (or all zones if nil)
exports['npc-clear-zone']:ClearNPCs(zoneName)

-- Get all zones table
exports['npc-clear-zone']:GetZones()
```

## Planned Features

- [ ] Support for more zone shapes (EntityZone, ComboZone)
- [ ] Zone-specific NPC/vehicle blacklists
- [ ] Integration with other frameworks (ESX, QBox)
- [ ] Zone scheduling (active only during specific times)

## Credits

- [PolyZone](https://github.com/mkafrin/PolyZone) by mkafrin - Zone creation library
- [ox_lib](https://github.com/overextended/ox_lib) by Overextended - Menu system
- [qb-core](https://github.com/qbcore-framework/qb-core) - Framework

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

If you encounter any issues or have suggestions, please open an issue on GitHub.

---

**Made with ❤️ for the FiveM Community**
