# Build a Bunker

Roblox game written in strict Luau and synced to Studio with Rojo. Read
`docs/DEVELOPMENT_ROADMAP.md` for the current phase before starting work, and
`docs/GAME_DESIGN.md` before changing a mechanic.

## Layout

| Path | In Roblox | Holds |
|---|---|---|
| `src/server/Main.server.luau` | ServerScriptService.Server | Lists and starts every service |
| `src/server/Services/` | same | One service per system |
| `src/server/World/` | same | Builds the hub, plots and dug cells from modular pieces |
| `src/server/Disasters/` | same | What each disaster does while it is active |
| `src/server/Monetization/` | same | The only code that talks to Roblox's shop, and its stand-in for Studio |
| `src/server/Data/` | same | Saved data shape, migrations, and loading and saving it |
| `src/client/Main.client.luau` | StarterPlayerScripts.Client | Lists and starts every controller |
| `src/client/Controllers/` | same | Input, UI, camera and effects |
| `src/client/Ui/` | same | Interface pieces and panels, with no game rules |
| `src/client/Pages/` | same | One module per page of the menu |
| `src/shared/Config/` | ReplicatedStorage.Shared | Catalogs and tuning values |
| `src/shared/Net/` | same | The list of client messages |
| `src/shared/Util/` | same | Pure helpers |
| `assets/models/` | ReplicatedStorage.Assets | Models generated from `assets/source/` |
| `assets/` (the rest) | not synced | Recipes, sounds and icons, listed in `docs/ASSET_INDEX.md`, and drafts for the store page in `assets/marketing/` |
| `tests/specs/` | not synced | Tests that run outside Roblox |
| `tests/studio/` | test place only | Multi-client tests, one per phase, see below |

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

For the multi-client tests, build `rojo build test.project.json -o build/Test.rbxlx`, open it in Studio and
run this in the command bar. Most take one to two minutes. Each prints PASSED or what failed.
Use "Phase1" to "Phase8", "Release" for cheating, failures and leaving at a bad moment, or "Performance" for a full server of large bunkers, whose numbers
go into `docs/PERFORMANCE_REPORT.md`. "Phase6" and "Phase7" need 2 clients instead of 3. "Phase4", "Phase5" and "Phase8" take about five minutes each:

```
print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Phase3"))
```

`test.project.json` is `default.project.json` plus the scripts in `tests/studio`. Change both together.

CI runs all of the first block plus a `luau-lsp` type check. See `.github/workflows/ci.yml`.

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
- **Anything that changes a bunker goes through `PlotService`**, which checks ownership and permission.
  Do not edit a plot's parts or cells from another service. Cost, tools and distance are checked before it, in
  `DigService` and `BuildService`.
- **Cash and materials change only through `WalletService`.** Clients read them as attributes on the player.
  Swap one thing for another with `trade`, which does all of it or none.
- **Experience, stats, rewards and unlocks go through `ProgressService`**, and owned tools through `ToolService`.
  To reward something new, count a stat and add a goal to `ProgressionConfig`.
- **Disasters** are an entry in `DisasterCatalog` plus a module in `src/server/Disasters`. A module never changes health,
  structures or rewards itself. It asks its `Context`, which scales everything fairly. In Studio, set the attribute
  `StartDisaster` on Workspace (server side) to an id to start one.
- **What a bunker can do and withstand comes from `BunkerSystems.report`**, which says what is true now. `LifeSupport.step` moves
  the stores, air and temperature on. Both are pure. `LifeSupportService` runs them once a second for each owned plot.
- **Life support never hurts a player**, and nothing runs while the owner is away. Air, food and water only slow or reward.
- **Every way a machine can stop is an entry in `MachineStatusCatalog`** with advice. The advice must name the real cause.
- **Upgrades** are read with `Tiers.get`, because machines use marks and other structures use materials. Both are saved as `tier`.
- **Damage never removes a structure.** Below `DisasterConfig.brokenBelow` it stops working until repaired.
- **Loops over players, and calls to listeners, go through `Guard.call`**, so that one mistake does not stop the rest.
- **Only `SessionService` loads and saves.** Keep everything that must last in `PlayerData`. A visit whose save did
  not load, or whose lock was lost, must never write. `ProfileStore` holds those rules and is tested without
  Roblox. In an unpublished place `SaveBackend` keeps saves in memory instead.
- **Where things fit is decided in `BunkerLayout`**, which the server and the preview share.
- **The world is built in code** when the server starts, from `WorldConfig`. Nothing is placed by hand in
  Studio, so there is no place file to keep.
- **Purchases** follow `docs/MONETIZATION.md`. No paid random rewards. Offers and ids live in `MonetizationConfig`, and an id is never invented.
  `Marketplace` sets the only `ProcessReceipt`. A giver in `PurchaseService` writes to the player's data and must not yield. What passes
  give comes from `EntitlementService.get`, and is never saved.
- **A player can have two bunkers.** Use `PlayerSchema.activeBunker(data)`, never `data.bunkers[1]`. Anything kept about a plot must notice when
  its owner opens the other one, for which `PlotService.getContents` changes.
- **Pieces picked up go through `BoostService.collect`**, so that boosts count them.
- **Who may visit and build** comes from `VisitRules` through `VisitService`, which hands the result to `PlotService`. Ask `VisitService.areFriends`
  instead of Roblox, because it remembers.
- **Players ask each other through `RequestService.ask`**, with our own words. Nothing in the game shows text a player wrote.
- **Trades** move materials only, with `WalletService.exchange`. The deal and its versions are in `TradeDeal`, and `EligibilityService` says who may trade.
- **Quests** are entries in `QuestCatalog` that count a stat, contests entries in `ContestCatalog`. No streaks, and nothing that is lost by staying away.
- **Statistics for us** go through `Telemetry` only: no names, texts, positions or other players, and nothing for who switched them off.
- **Interface.** Colors, text sizes and spacing come from `UiTheme`, and components from `Ui/Widgets`. Every ScreenGui comes from
  `Widgets.screen`, which returns the gui and its scaled root. Lay out in the root, in units, and divide any `AbsoluteSize` by
  `Screen.factor()`. Large screens tell `Ui/Layers` when they open, and small ones read it to make room.
- **A menu page** is a function in `src/client/Pages` that fills a tab once and returns what brings it up to date. Add it in
  `MenuController`. Icons in `Ui/Icons` are drawn from shapes until ours are uploaded.
- **A setting** is an entry in `SettingsCatalog`. Read it on the client with `Preferences`. It never changes the rules of the game.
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
