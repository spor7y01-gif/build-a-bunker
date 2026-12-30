# Development log

Newest entry first.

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
