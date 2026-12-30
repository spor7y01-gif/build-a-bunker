# Development roadmap

A phase is finished when its exit check passes in Roblox Studio, not when its code is written.

## Phase 0: Foundation (done)

- [x] Rojo project, folder structure and pinned tool versions
- [x] Service and controller startup
- [x] One route for client messages, with rate limits and argument checks
- [x] Catalogs for materials, tools, structures, disasters and products
- [x] Saved data shape and migration logic
- [x] Tests outside Roblox, and a CI workflow
- [x] Planning documents
- [x] Confirm that the project starts in Roblox Studio

**Exit check:** pressing Play prints `[Server] Build a Bunker started` and
`[SessionService] <name> is ready`, with no errors.

## Asset library (runs beside the phases)

- [x] Reference library for 26 categories, asset index and generation scripts
- [x] First models for digging, tools, construction, furniture and early machines
- [x] First 12 sounds and 12 icons, as files
- [ ] Check every model in Roblox Studio (25 done)
- [ ] Upload the sounds and icons, and fill in their ids
- [x] Swing motions for the shovels, pickaxe and wrench, and a drill hold
- [x] Disaster effects
- [ ] Dig dust
- [ ] Cosmetic sets, after the prototype is playable

**Exit check:** every prototype row in `ASSET_INDEX.md` says checked or uploaded.

The phases below follow Jaden's plan of 2026-12-30, which replaced the earlier five-phase order.

## Phase 1: World, spawning and plots (done, except checks on real devices)

- [x] Surface world, hub with four reserved stations, configurable plot positions
- [x] `PlotService`: assignment, ownership, loading, release, permissions, cleanup
- [x] Plot boundary, owner sign, entrance, starter room and dig site
- [x] Spawning and respawning at the player's own plot
- [x] Visiting, and letting chosen players build
- [ ] Play on a real phone, and with real players on a published test server

**Exit check:** the multi-client test in `tests/studio` passes. It does.

## Phase 2: Digging and building (done, except checks on real devices)

- [x] Digging with range and cooldown checks, ore from the secret seed, pickups
- [x] Catalog of 18 structures, three building materials and 10 paints
- [x] Placement preview, rotation, moving, selling, recolor, upgrades, undo
- [x] Compact bunker layouts, with controls for keyboard, gamepad and touch
- [x] Measure a heavily dug plot. Cell faces are not merged, because it stays near the target
- [ ] Try it with a real gamepad and on a real phone

**Exit check:** a layout survives being turned into save data and back, and visitors cannot change it. The
`Phase2` test in `tests/studio` covers both and passes.

## Phase 3: Economy, inventory, tools and saving (built, not yet tried with Roblox's data store)

- [x] Cash, resources, selling, buying and smelting at the Sell Box and Resource Exchange
- [x] Tool shop, five upgrade levels per tool, repair wrench
- [x] Levels, five bunker tiers, unlocks, tutorial, daily rewards and 11 achievements
- [x] Menu with inventory, bunker, tools and trade
- [x] Saving with versions, retries, a lock per visit, autosave and a warning when it fails
- [ ] Publish a private place and check saving, rejoining and a server shutdown with the real data store
- [ ] Have new players try the first minutes, and time them

**Exit check:** a new player reaches the first real upgrade in about 60 seconds, leaves, rejoins and finds
everything as it was. The `Phase3` test passes this with the stand-in store. A scripted player that never
hesitates needs 17 seconds.

## Phase 4: Disasters (built and tested in Studio, except sound and real devices)

- [x] `DisasterService`: weighted choice, warning, active and recovery periods, difficulty, rewards
- [x] Thunderstorm, flash flood, earthquake, blizzard and meteor shower, each in its own module
- [x] Warning, countdown, results, reward messages and achievements
- [x] Saved damage, repairs with the wrench or from the menu, and rubble
- [x] Space Heater, Sump Pump and Fuse Box
- [ ] Listen to the siren, storm, thunder and impacts. They are Roblox's built-in sounds until ours are uploaded
- [ ] Measure the effects on a low-end phone, and with 12 real players
- [ ] Balance damage and rewards with real players

**Exit check:** a full warning, disaster, recovery and reward cycle with several players. The `Phase4` test does this
for all five disasters and passes.

## Phase 5: Bunker systems (built and tested in Studio, exit check not yet done)

- [x] Power networks without wiring, batteries, and generators that burn fuel or need depth
- [x] Air, water, food, temperature and structural integrity, each with something it changes
- [x] Slow wear, repairs, and three marks for every machine
- [x] Statuses with advice, status lights, signs, meters and the Systems tab
- [x] Power cuts, frozen pipes, flooded machines and dust from disasters
- [ ] Listen to the generator, fan and pump. They are Roblox's built-in sounds until ours are uploaded
- [ ] Balance prices, rates and wear with real players
- [ ] Ask people who have not seen the game why a bunker failed

**Exit check:** testers who have not seen the game can say why their bunker failed. This needs people. The `Phase5` test
covers the rules and passes.

## Phase 6: Interface (built and tested in Studio, exit check not yet done)

- [x] One design system: colors, text sizes, icons, buttons, panels, tooltips, messages, and scaling to the screen
- [x] Main menu with the bunker selection, and one menu window with 13 pages
- [x] Item and disaster encyclopedias from the catalogs, with search, filters, previews and details
- [x] HUD, build catalog, disaster warning and results in the same style
- [x] Settings that are saved
- [x] Every page looked at or measured on a PC window, two phones, a tablet and a simulated Xbox
- [ ] Use every menu on a real phone and with a real gamepad
- [x] Phase 7 connects the premium shop and the second bunker
- [x] Phase 8 connects daily and weekly quests, and leaderboards over all servers

**Exit check:** every menu works on a phone, a gamepad and a PC.

## Phase 7: Optional purchases (built and tested with a pretend shop, nothing is on sale)

- [x] One catalog of 8 game passes and 9 developer products, with ids left at 0
- [x] Pass checks on the server, and one receipt handler that gives each purchase once
- [x] Six cosmetic collections, looks, golden tools, a robot, blueprints, boosts, repair kits and a second bunker
- [x] Storefront with previews, live prices, ownership and thanks after delivery
- [ ] Create the passes and products on the Creator Dashboard, following `MONETIZATION_SETUP.md`. Only Jaden can do this
- [ ] Test with real ids in a private published place
- [x] Phase 8 connects Additional Daily Quests

**Exit check:** test purchases are granted once each, including when the player leaves mid-purchase. The `Phase7` test covers this with the
pretend shop and passes. Roblox's own shop is not tested yet.

## Phase 8: Social play and reasons to return

- [x] Visiting choices for everyone, friends or invited players, and separate rights for helpers
- [x] Rewards for sheltering together, and helping up players who went down
- [x] Trading of materials, star ratings, the showcase in the hub, and sharing blueprints
- [x] Daily and weekly quests, six achievement collections, disaster discovery and trophies
- [x] Leaderboards of this server, all servers and friends
- [x] Contests, hard mode and a practice drill
- [x] A tutorial of nine steps from the first dig to the first disaster, which can be skipped and taken up again
- [x] Statistics about how the game is played, with a setting to switch them off
- [ ] Try friends, invitations, leaderboards over all servers and statistics in a private published place
- [ ] Measure a full server of 12 real players in a disaster
- [ ] Balance quests, contests and shared rewards with real players
- [ ] Have new players try the tutorial

**Exit check:** a full server, including a disaster, stays within the performance budget.

## Pre-release review

- Done: engineering review and fixes, performance report, test procedures, release checklist, publishing guide, and drafts of the icon,
  thumbnails and texts
- Left: everything that needs Roblox itself, real devices or real players. See `RELEASE_CHECKLIST.md`

## Performance budget

Targets. Measured in Studio on a desktop PC. Details are in `PERFORMANCE_REPORT.md`.

| Measure | Target | Measured |
|---|---|---|
| Frame rate on a low-end phone | 30 | not yet |
| Visible parts from one player's position | under 5,000 | 2,486 in the whole world with 12 plots owned. One heavily built plot has 10,110, most of it hidden or out of range |
| Server heartbeat with 12 players | 60 per second | 60 with 3 clients and 9 stand-ins, all 9 with the heaviest bunker |
| Saved data per player | under 100 KB | 3 KB for the layout of 600 structures, plus 2 KB for digging |
| Longest frame while a bunker loads | under 50 ms | 20 to 73 ms for the heaviest bunker, over 50 only when five or more of them stand. It takes 2.0 to 2.4 s in all |

## Main risks

| Risk | Plan |
|---|---|
| Large excavations create too many parts | Create exposed cells only, and spread the loading of a large bunker over many frames |
| Lost or duplicated saves | Session locking, and refusing to save data that failed to migrate |
| Scope grows before the loop is fun | Finish each phase's exit check before starting the next |
