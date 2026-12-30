# Development log

Newest entry first.

## 2026-12-30: Tool swings

**Added**

- Swing motions for the shovel, pickaxe and wrench, and a two-handed drill hold with a spinning bit.
  Clicking plays them, holding repeats them, and other players see them.
- `ToolMotionCatalog`, `PoseTrack`, `ToolAnimationController` and `ToolUseService`.

**Decisions**

- Poses are played by code instead of uploaded animations, so nothing has to be made in Studio's Animation
  Editor. New R15 characters use `AnimationConstraint` joints, so the code accepts those and `Motor6D`.
- The digging phase should use the controller's `Impact` event for sounds and dust.

**Checked**

- Lune tests cover the pose maths, that every tool has a motion, that it repeats without a jump, and that
  it fits the tool's cooldown. The type check passes.
- The poses were looked at on a block character outside Roblox.

**Not checked**

- Not yet seen in Studio, on a real avatar, or with two players.

## 2026-12-30: Tool grip fix

- The shovel was held sideways across the chest in Studio, because its handle is a cylinder and Roblox
  cylinders lie along X. Every tool now sets `Grip` so that it is held upright by its recipe's origin.
- A new test failed on the old files and passes on the rebuilt ones. The fix itself has
  not been seen in Studio yet.

## 2026-12-30: Asset library

**Added**

- 31 original models, generated from recipes in `assets/source/` and synced into
  `ReplicatedStorage.Assets`. They cover every tool, structure and material now in the catalogs, plus
  walls, doorways, floors, ceilings, stairs, ladders, furniture, battery, tank, heater and siren.
- `AssetStyles` for colors and upgrades, `AssetCatalog` to connect gameplay ids to art, and
  `AssetLibrary` to copy and restyle models.
- 12 sounds and 12 icons as files, made by scripts.
- `VISUAL_REFERENCE.md`, `ASSET_PIPELINE.md`, and a generated `ASSET_INDEX.md`.

**Decisions**

- Models are built from Roblox parts, not custom meshes, so they need no upload and can be restyled.
- Timber, concrete and steel share one model, as do both shovels.
- `assets/models` is now synced into the game.

**Checked**

- 23 Lune tests pass. New ones check that saved models match their recipes, fit their cells, pivot at the
  base, stay within the part limit, hold no scripts and have no flickering faces.
- `AssetLibrary` was run once outside Roblox against the built place file, for all 20 catalog entries.
- Every model was looked at in a rendered preview made from the finished files (`assets/previews`).
- Sound lengths, peaks and loop joins were measured.

**Not checked**

- No model has been opened in Roblox Studio. Tool grip, ladder climbing, stair walking, lamp brightness
  and Roblox's own lighting are unproven.
- Nobody has listened to the sounds.
- Nothing plays the moving pieces yet. `ASSET_PIPELINE.md` says how they are described.

**To do in Studio**

1. Sync with Rojo and confirm that `ReplicatedStorage.Assets` holds 31 models.
2. Drag each one into the Workspace. Walk on the stairs, climb the ladder and hold each tool.
3. Import the files in `assets/audio` and `assets/images`, then put their ids in `AssetCatalog.luau`.

## 2026-12-30: Phase 0, project foundation

**Added**

- Rojo project with server, client, shared, asset, document and test folders.
- `Lifecycle`, `RateLimiter`, `Grid` and `CellSet` helpers.
- `NetworkService`, `SessionService`, `NetworkController` and `DeviceController`.
- Catalogs for materials, tools, structures, disasters and products.
- `PlayerSchema` version 1 with migration logic. Nothing saves yet.
- CI workflow and the planning documents.

**Decisions**

- The world is a grid of 8-stud cells instead of Terrain. `GAME_DESIGN.md` gives the reasons.
- Ore comes from a server-only seed, so it is neither saved nor sent to clients early.
- Cash is not sold for Robux. `MONETIZATION.md` gives the reasons.

**Checked**

- 15 Lune tests pass. They cover helpers, migrations and catalog consistency.
- Formatting and the `luau-lsp` type check pass, and `rojo build` produces a place file.
- Selene passes with its general Luau rules. Its Roblox rules could not be downloaded where this was
  written, so they run for the first time in CI.

**Not checked**

- Nothing has run in Roblox Studio, so startup and the client message are unproven there.
- The CI workflow has not run yet.

**To do in Studio**

1. Run `rokit install`, then `rojo plugin install`, and restart Studio.
2. Run `rojo serve` and connect from the Rojo plugin in an empty Baseplate.
3. Press Play and look for the two messages in the Phase 0 exit check.
4. Turn on Game Settings > Security > Enable Studio Access to API Services before Phase 1 saving work.
   It needs a published place.
