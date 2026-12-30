# Build a Bunker

Roblox game written in strict Luau and synced to Studio with Rojo. Read
`docs/DEVELOPMENT_ROADMAP.md` for the current phase before starting work, and
`docs/GAME_DESIGN.md` before changing a mechanic.

## Layout

| Path | In Roblox | Holds |
|---|---|---|
| `src/server/Main.server.luau` | ServerScriptService.Server | Lists and starts every service |
| `src/server/Services/` | same | One service per system |
| `src/server/Data/` | same | Saved data shape and migrations |
| `src/client/Main.client.luau` | StarterPlayerScripts.Client | Lists and starts every controller |
| `src/client/Controllers/` | same | Input, UI, camera and effects |
| `src/shared/Config/` | ReplicatedStorage.Shared | Catalogs and tuning values |
| `src/shared/Net/` | same | The list of client messages |
| `src/shared/Util/` | same | Pure helpers |
| `assets/models/` | ReplicatedStorage.Assets | Models generated from `assets/source/` |
| `assets/` (the rest) | not synced | Recipes, sounds and icons, listed in `docs/ASSET_INDEX.md` |
| `tests/specs/` | not synced | Tests that run outside Roblox |

## Commands

```
rokit install                 # install the pinned tools
stylua src tests              # format
selene src                    # lint
lune run tests/run            # test
lune run scripts/assets/build # rebuild models and the asset index
rojo build -o BuildABunker.rbxlx
rojo serve                    # sync to Studio
```

CI runs all of these plus a `luau-lsp` type check. See `.github/workflows/ci.yml`.

## Rules

- **The server decides.** A client sends what the player wants to do, never a result, price, amount
  or position to trust. Handlers check ownership, distance, cost and cooldown.
- **All client messages go through `NetworkService.bind`** and need an entry in
  `RemoteDefinitions` with a rate limit and an argument check. Do not create remotes elsewhere.
- **Numbers live in `src/shared/Config/`.** Code reads the catalogs and does not test for a
  particular item or disaster id.
- **Everything in `src/shared/` is visible to players**, who can copy it. Keep ore seeds and other
  secrets in `src/server/`.
- **Catalog ids are permanent once released**, because saves refer to them. Change `displayName`
  instead.
- **Changing `PlayerData` needs a migration** appended in `PlayerSchema.luau`, with a test. Never edit
  a migration that has shipped. If `migrate` fails, do not save that player.
- **Purchases** follow `docs/MONETIZATION.md`. No paid random rewards.
- A service has a `Name`, an optional `Init` that binds things and does not yield, and an optional
  `Start`. Add it to the list in `Main`.
- **Art is generated.** Follow `docs/ASSET_PIPELINE.md`. Never edit a `.rbxm` or `ASSET_INDEX.md` by hand,
  and use a variant in `AssetStyles` instead of a second copy of a model.
- Keep rules and maths free of Roblox APIs so Lune can test them. Those modules use string requires
  (`require("./Grid")`); modules that use Roblox APIs use instance requires.

## Finishing a phase

1. Run format, lint, tests and build.
2. Update `docs/DEVELOPMENT_ROADMAP.md` and add an entry to `docs/DEVELOPMENT_LOG.md`, including the
   Studio steps a person must do.
3. State what was tested and how. Passing Lune tests does not show that something works in Studio.
