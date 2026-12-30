# Asset index

Every model, image, sound and animation in the game gets a row here before it ships. **No assets have
been made or uploaded yet.**

## Adding an asset

1. Put the source file in `assets/models`, `assets/images` or `assets/audio`.
2. Upload it to the account or group that owns the game. Sounds and animations owned by someone else
   may not play.
3. Add a row with its Roblox asset id, who made it and its license.
4. Refer to the id from a catalog in `src/shared/Config/`, not from game code.

Check free Creator Store models for scripts before using them, and delete any that are found.

Status is one of: needed, in progress, uploaded, in game.

## Style

- Low-poly, flat colors, slightly rounded edges, no photo textures.
- Machines fit whole 8-stud cells, with the origin at the center of the base.
- Aim for under 1,500 triangles for a machine and under 500 for a small prop.
- Moving parts are separate meshes, named for what they do, such as `FanBlade`.

## Needed for Phase 1

Phase 1 can be built with plain parts. Replace them as assets arrive.

| Asset | Type | Used by | Status | Asset id | Creator and license |
|---|---|---|---|---|---|
| Rusty Shovel | Model | ToolCatalog | needed | | |
| Steel Shovel | Model | ToolCatalog | needed | | |
| Support Pillar | Model | StructureCatalog | needed | | |
| Blast Door | Model | StructureCatalog | needed | | |
| Hand-Crank Generator | Model | StructureCatalog | needed | | |
| Vent Fan | Model | StructureCatalog | needed | | |
| Sell Station | Model | Surface hub | needed | | |
| Dig swing | Animation | Tools | needed | | |
| Dig hit, cell break | Audio | Digging | needed | | |
| Coin payout | Audio | Selling | needed | | |
| Siren | Audio | Disaster warning | needed | | |
| Toxic Storm wind | Audio | Toxic Storm | needed | | |
| Power, air, cash and backpack icons | Image | HUD | needed | | |

## Needed later

Pickaxe, Power Drill, Storage Crate, Water Purifier, Mushroom Farm, effects for Heatwave and Deep
Freeze, surface hub scenery, cosmetics, game icon and thumbnails.
