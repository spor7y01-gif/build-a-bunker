# Development log

Newest entry first.

## 2026-12-30: Pre-release review, part 2

**Added**

- `PERFORMANCE_REPORT.md`, `TEST_PROCEDURES.md`, `RELEASE_CHECKLIST.md`, `PUBLISHING_GUIDE.md` and `RELEASE_MATERIALS.md`.
- Three icon and three thumbnail concepts in `assets/marketing`, drawn by `scripts/marketing/draw.py`.
- The `Performance` test. It fills 9 plots with the heaviest bunker and measures the server and the clients.

**Fixed**

- Loading a very large bunker stopped the server for about 0.3 s, because its 12,000 parts entered the world at once. Now 20 to 73 ms.
- The water effect searched the whole world twice a second for each empty plot.

**Tested in Studio** on a PC, with both fixes in: `Performance` twice, then `Phase1` to `Phase8` and `Release` once each. All passed. `Phase6` and `Phase7` with 2
clients, the others with 3. Lune: 153 pass. Format, lint, type check and builds pass.

**Not tested:** Roblox's real services, phones, consoles, slow devices, 12 real players and a server shutdown. The steps for a person are in
`TEST_PROCEDURES.md`, and what must be done before the release in `RELEASE_CHECKLIST.md`.

## 2026-12-30: Pre-release review, part 1 (not finished)

**Fixed.** All were found by reading the code. The old code was not made to fail first.

- An error while a player leaves, or while a bunker is written back, could skip their last save and leave it locked.
- One error could end disasters for the rest of a server's life, block contests, stop pickups, or cost other players their reward.
- Undo gave the full price back for something that had been damaged since, could go over a tier's limit of structures, and could raise the
  building quests for free.
- Trading did not ask Roblox whether each player may trade items that can be bought.
- Scores for the leaderboards could be missed when a player left. A purchase that arrived late could stay without a thank-you.
- A saved structure that no longer fits now gives back its upgrades too. The shop names the extra quests before the purchase.

**Tested in Studio** on a PC with 2 or 3 clients: `Phase1` to `Phase8` and the new `Release` test pass. Lune: 153 pass. Format, lint, the type
check and the builds pass. Nothing was tried with Roblox's real services. The extra quest names in the shop were not looked at.

**Left for part 2:** performance, test procedures, release documents and drafts. Open problems are in `KNOWN_ISSUES.md`.

## 2026-12-30: Phase 8, playing together and reasons to return

**Added**

- Visiting rules for everyone, friends or invited players, helper rights, sending someone away, and `VisitService`, which decides both.
- Trading of materials, with both sides confirming the same version of the deal, and offers of blueprints.
- Rewards for sheltering together, going down instead of out while help is near, and helping others up.
- Star ratings, the showcase page, and small models of the three best loved bunkers in the hub.
- Daily and weekly quests, six achievement collections, disaster discovery, a trophy for each disaster, and the Additional Daily Quests product.
- Leaderboards of this server, all servers and friends, from ordered data stores.
- Dig Race, Ore Rush, hard mode and the practice drill.
- A tutorial of nine steps with a marker in the world, which can be hidden, skipped and taken up again.
- `Telemetry`, with a setting to switch it off. Three new menu pages, the trade window, and cards for requests, contests and being down.
- Save format version 8, with a migration. 13 Lune tests, and the `Phase8` multi-client test.

**Decisions, all easy to change**

- Trades are for materials only, from level 3, near each other, with working saves, and never during a disaster. Both players are saved right after.
- Stars are praise only: 1 to 3, from level 2, after 20 seconds in the bunker. There is no way to rate somebody down.
- Nothing in the game shows text a player wrote. Requests are fixed sentences and can be switched off.
- Helpers may dig, but move and sell only what they placed. The owner can change both.
- Someone can go down twice in a disaster, and a rescuer is paid three times at most. Being down when the disaster ends counts as surviving.
- Quests are the same for everyone, pay by themselves, and have no streaks. Bought quests stay until done.
- Hard mode counts for one player and their bunker only.

**Fixed on the way**

- The models in the showcase were too small to make out, and their name plates stood inside the pedestals.
- A request could lie over an open trade, and on phones over the goal card.

**Checked in Studio, with stand-ins for saves, leaderboards and the shop**

- `Phase8` passes with three clients, twice in a row, the second time on a build of the final files: skipping and resuming the tutorial, visiting
  rules, helpers, ratings, the showcase, trades, quests and bought quests, blueprints, the drill, hard mode, going down and being helped up,
  a contest, the boards, statistics that are switched off, and coming back after a save.
- `Phase1` to `Phase7` pass. Only the `Phase3` test needed a change, for the larger reward of the first upgrade, which now pays for the first Blast Door.
- By eye on a PC window: the Quests, Achievements, Leaderboards, Players, Showcase and Challenges pages, the goal, drill, request and down cards, the trade
  window, the results, all five trophies and a model in the showcase. On a simulated iPhone 7 on its side: the Players and Challenges pages, the trade
  window, and the request and down cards. The trade, request, down and results screens were filled with made-up data for this.

**Checked outside Studio**

- 148 Lune tests, formatting, lint, type check and both builds.

**Not checked**

- **Friends, invitations, leaderboards over all servers and statistics with Roblox's real services.** Studio's test players are nobody's friends, and
  Roblox records no statistics from Studio.
- The contest card, the markers over players who need help and over the tutorial's next place, by eye. Pictures from Studio leave such markers out.
- Trading and rescuing on a real phone or gamepad, and a full server of 12 players.

**To do in Studio or on Roblox**

1. Press Play and follow the tutorial from the first dig to the drill. Is the marker easy to see?
2. In a private published place, with Studio's access to data stores on: visit a friend, invite one, trade, and look at All servers on the leaderboards.
3. On the Creator Hub, look under Analytics for the onboarding funnel and the custom events. They can take a day to appear.
4. Before players can come in, add the key `User_{id}` for automatic deletion requests, because the boards also store player ids.

## 2026-12-30: Phase 7, optional purchases

**Added**

- `MonetizationConfig` with 8 game passes and 9 developer products. Every id is 0, so nothing can be bought.
- `EntitlementService` for passes, `PurchaseService` and `Receipts` for products, and `Marketplace`, the only code that talks to Roblox's shop.
- Six cosmetic collections with 42 pieces, 14 new models, name tags, a gold hard hat, golden tools and a robot helper.
- Boosts, repair kits, blueprints, more undo steps and paints, and a second bunker.
- The premium shop with previews, live prices, ownership and confirmation. New rows on the Bunker and Inventory pages.
- Save format version 7, with a migration.
- 17 Lune tests, and the `Phase7` multi-client test.

**Decisions, all easy to change**

- Cash bundles and resource boosts are for sale although the first `MONETIZATION.md` ruled them out, because the Phase 7 request asks for them. They are
  small, and the resource boost has no luck in it.
- Which collection comes with which pass, and all amounts. Prices are not chosen: they are set on the dashboard.
- The second bunker shares cash, level, tools and materials. Only one is open at a time, and nobody can switch during a disaster.
- Boost time only runs while the player is in the game. Server-wide boosts of several players run one after another.
- `ProcessReceipt`, as requested, instead of Roblox's newer `BindReceiptHandler`.

**Waits for another phase**

- Phase 8: Additional Daily Quests stays off sale until `PurchaseService.setReward("Quests", ...)` exists.

**Fixed on the way**

- A player who left in their second bunker came back to the first, because the pass check had not started yet when it was asked.
- Changing the tool skin took the tool out of the player's hand.
- The `Phase6` and `Phase7` tests now ignore errors from Roblox's own chat and player list, which sometimes fail when a test client starts.

**Checked in Studio, with the stand-in store and the pretend shop**

- `Phase7` passes with two clients, twice in a row on the final code: duplicate receipts, five at the same moment, failed saves, leaving before the save
  and coming back, unpaid requests of every kind, all rewards but the quests, passes that end, blueprints, and switching bunkers.
- `Phase1`, `Phase2`, `Phase3` and `Phase6` pass on the final code. `Phase4` and `Phase5` passed before the last small client changes. Some runs
  started right after another test returned nothing. All of them passed when started a few seconds later.
- By eye on a PC window: all new models, the shop with details, buying, Owned and Not on sale, the build catalog's Collections tab, the Bunker and
  Inventory pages, and the name tag, hat and robot on a player. On a simulated iPhone 7 on its side: the shop, its details and the build catalog.

**Checked outside Studio**

- 135 Lune tests, formatting, lint, type check and both builds.

**Not checked**

- **Roblox's real shop**: purchase windows, live prices, real receipts and real pass ownership. That needs real ids and a published place.
- A server that shuts down or crashes in the middle of a purchase, in Studio. The rules for it are covered by Lune tests only.
- Golden tools and the robot as other players see them, by eye. How the shop feels on a real phone or gamepad.

**To do in Studio**

1. Add the attribute `MockPurchases` (boolean, on) to ServerStorage, press Play, and buy a few things in Menu > Premium shop.
2. Say which amounts and which collections in which pass you want changed.
3. When you want to sell something, follow `MONETIZATION_SETUP.md`.

## 2026-12-30: Phase 6, the interface

**Added**

- A design system: `UiTheme` for colors, sizes and spacing, `Widgets` for components, `Icons` drawn from shapes, `Tooltip`, `Toasts`,
  and `Screen`, which scales everything to the device and keeps it in the safe area.
- A main menu with the bunker selection, and a menu window with 13 pages in four sections.
- Item and disaster encyclopedias that fill themselves from the catalogs, with search, sorting, filters, pictures and details.
- Quests (next step, daily reward, closest achievements), achievements, leaderboards of this server, and a profile for each player.
- Settings that are saved. Save format version 6, with a migration.
- The HUD, build catalog, disaster warning, results, meters and goal card in the new style. The results have a Repair button.
- 11 Lune tests, and the `Phase6` multi-client test.

**Decisions, all easy to change**

- The menu is one window, so two menus can never overlap. The HUD hides behind it, and a disaster's countdown moves into it.
- Hiding the goal card is now a setting, and the goal stays on the Quests page.
- Daily rewards moved from the Bunker page to Quests.
- The disaster encyclopedia hides nothing, because knowing what helps is part of the game.

**Waits for another phase**

- Phase 7: prices and purchases in the premium shop (`Shop.connect`), and the second bunker (`TitleController.refresh`). Until then
  every product says Not on sale.
- Phase 8: daily and weekly quests, leaderboards over all servers, and trading between players. The first two say so on their pages. Trading has no screen yet.
- Icons of our own, once they are uploaded, replace the shapes in `Ui/Icons`.

**Fixed on the way**

- `Phase3` sometimes failed, because the autosave of another player used up a simulated failure or wrote the bunker's water in the
  middle of a comparison. The test now fails only the save it means, and compares only what a cheater could want.

**Checked in Studio, with the stand-in store**

- `Phase1` to `Phase6` pass. `Phase3` passed three times in a row after its fix, the others once.
- By eye on a PC window: the main menu, all 13 pages, the HUD, build catalog, an earthquake with warning, results and repair button,
  buying a tool upgrade, claiming the daily reward, larger text and solid panels.
- A script opened every page on two phones, each on its side and upright, a tablet and a simulated Xbox, partly with the largest
  text, and looked for text that does not fit and things outside the screen. By eye there: some pages, building, a flood and its results.
- By eye on a tablet and a simulated Xbox: one page each. Opening the menu with a simulated gamepad selects a button.

**Checked outside Studio**

- 118 Lune tests, formatting, lint, type check and both builds.

**Not checked**

- **A real phone and a real gamepad.** Studio shows sizes, not how it feels to tap, or whether the D-pad moves well between buttons.
- Whether sound effects follow the volume setting by ear.
- Frame rate on a slow phone with the encyclopedia open.
- Leaderboards and profiles of other players by eye.

**To do in Studio**

1. Press Play and look at the main menu, then every page of the menu.
2. In Test, use the device emulator to try a phone, and plug in a gamepad if you have one. Say which button is hard to reach.
3. Open Settings, change the size of the text and the sound, and see if both do what you expect.

## 2026-12-30: Phase 5, bunker systems

**Added**

- Power networks, batteries, fuel, air, water, food, temperature, structural integrity and slow wear. The rules are in
  `BunkerSystems` and `LifeSupport`, without Roblox APIs, and all numbers are in `LifeSupportConfig`.
- `LifeSupportService`, which runs them for each owned plot, warns the owner, and handles switches and supplies.
- Junction Box, Battery Bank, Scrap Burner, Geothermal Plant, Water Tank, Food Locker and Air Chiller, five of them with new
  models. Three marks for every machine.
- 15 machine statuses with advice, shown by lights, signs, the build panel and the new Systems tab. Meters on screen.
- Machines that spin, glow and hum only while they run.
- Disasters: surges cut the power, blizzards freeze pipes, floods stop machines on the floor, meteors bring dust into the air,
  and a weak bunker takes more damage.
- Save format version 5, with a migration. 4 achievements, and the `Phase5` multi-client test.

**Decisions, all easy to change**

- No wires or pipes. Reach decides what is connected.
- Life support never hurts anyone, and stands still while the owner is offline.
- Water and food are shared by the whole bunker, and are a bonus instead of a need.
- Helpers may switch machines. Whoever adds fuel or supplies pays with their own.

**Fixed on the way**

- Machines beside a Junction Box that reached no generator were told that nothing makes power. They now say Not connected, and
  no longer count as power the bunker lacks.
- The heat of a normal machine room was too much, so rock takes away more of it.

**Checked in Studio, with the stand-in store**

- `Phase5` passes with three clients on the final code, and passed once more before the last small changes. It builds, switches,
  overloads, upgrades, fuels, fills with stuffy air, breaks and repairs machines, runs a thunderstorm and a blizzard, and
  puts the bunker away and back.
- `Phase1` to `Phase4` still pass, once each. In `Phase4`, wear under 3% no longer counts as damage from a disaster.
- By eye on a PC: the machines, a power cut, the meters, the Systems tab, placing a machine and its details. By eye at the
  size of a small phone, upright and on its side: the meters, the Systems tab, and the build panel on its side.

**Checked outside Studio**

- 107 Lune tests, formatting, lint, type check and both builds.

**Not checked**

- **All machine sounds.** They play in code, but nobody has listened to them.
- The signs over stopped machines, which Studio's screenshots leave out, and the hint about distance to power while placing.
- The Geothermal Plant and Junction Box up close, and how Mk II and Mk III look.
- Freezing, flooding and overheating by eye. The rules are tested.
- The dust from meteors and the flooding of machines in Studio. Only the Lune tests cover them.
- A real phone, a real gamepad, 12 players, and saving in Roblox's real data store.
- Balance. All numbers are first guesses.
- The exit check, which needs people who have not seen the game.

**To do in Studio**

1. Press Play and reach the Shelter tier, then build a Vent Fan. Its light blinks and a sign says No power. Build a
   Hand-Crank Generator within 5 blocks, and watch it start.
2. Open Menu, Systems. Switch a machine off and on, and see if the advice makes sense to you.
3. Listen to the generator, fan and pump, and say which should be louder, quieter or replaced.
4. Ask someone who has not played to look at a bunker with a fault and say what is wrong.

## 2026-12-30: Phase 4, the disaster engine

**Added**

- `DisasterService`: picks a disaster by weight, runs its warning, active and recovery periods, scales it for each
  player, and pays rewards. All decisions are made on the server.
- `DisasterCatalog` with rarity, severity, durations, sky, damage kind, checks, rewards and an achievement for each of
  the five disasters. What each does is in its own module in `src/server/Disasters`.
- `BunkerSystems`, which reports what a bunker can stand up to. It is where Phase 5 connects.
- Space Heater, Sump Pump and Fuse Box, two of them with new models. The Repair Wrench is on sale.
- Damage that is saved (save format version 4, with a migration), Repair All in the menu, `RubbleService` for fallen rock,
  and `LootService` for what meteors leave behind.
- On the client: warning panel, countdown, results card, sky, rain, snow, water, lightning, meteors, camera shake, siren
  and marks on damaged structures.
- 9 achievements, and the `Phase4` multi-client test.

**Decisions**

- The five disasters replace the three in the first design (Toxic Storm, Heatwave, Deep Freeze). No save refers to those.
- Players in their first 10 minutes are protected, and so are their bunkers.
- A knocked-out player respawns, cannot be hurt again in that disaster, and gets a quarter of the reward.
- Sounds are ones that come with Roblox. Uploading ours publishes them to Jaden's account, which needs Jaden's go-ahead.

**Fixed on the way**

- After any respawn, the digging progress bar was gone and `DigController` failed on every frame while digging. This came
  from Phase 2.
- On a phone, the warning covered the tutorial card, and the results card covered reward messages.

**Checked in Studio, with the stand-in store**

- `Phase4` passed three times in a row with three clients. It runs all five disasters from warning to reward with
  one player outside, one in a bunker and one new and protected. It covers damage, drowning, warmth, rubble, loot, repair, the
  wrench in the shop, and that no structure is lost.
- `Phase1`, `Phase2` and `Phase3` still pass.
- By eye on a PC: each disaster, the results card and the menu. By eye at the size of one small phone on its side: the
  warning, results and countdown of a Blizzard.

**Checked outside Studio**

- Lune tests, formatting, lint, type check and builds.

**Not checked**

- **All sounds, including the siren.** They play in code, but nobody has listened to them.
- A real phone, a real gamepad, and a phone held upright.
- The labels on damaged structures and the prompt on rubble. Studio's screenshots leave out such labels. The labels
  exist and are attached to the right structures, and the server side of clearing rubble is tested.
- Frame rate on a slow device, and a disaster with 12 players.
- Balance. All numbers are first guesses.
- Saving damage in Roblox's real data store, which needs a published place.

**Known issue**

- Loading a very heavily built bunker sometimes has one frame of about 0.3 seconds. The log for Phase 3 gives 29 ms, but
  the same code shows the hitch in 4 of 5 runs, so it is older than this phase.

**To do in Studio**

1. Press Play. To start a disaster at once, switch to the server view, select Workspace and add a string attribute
   `StartDisaster` with `Thunderstorm`, `FlashFlood`, `Earthquake`, `Blizzard` or `MeteorShower`. This works in Studio only.
2. Listen to the siren, wind, thunder and impacts, and say which should be louder, quieter or replaced.
3. Damage something, look for its label, and hold a Repair Wrench to mend it. After an earthquake, clear rubble with the
   prompt.
4. You are protected for the first 10 minutes. To feel the damage sooner, set `newPlayerDisasterGraceSeconds` in `GameConfig`
   to 0 while testing.

## 2026-12-30: Phase 3, economy, tools, progression and saving

**Added**

- Selling at a Sell Box in every bunker and at the Resource Exchange, buying resources, and smelting:
  `EconomyService` and `EconomyConfig`. Wood, Scrap, Supplies and Metal joined Stone as resources.
- `ToolService`: buying, equipping and upgrading tools at the Tool Shop, and the Repair Wrench.
- `ProgressService`: experience, levels, five bunker tiers, unlocks, tutorial, daily rewards and achievements, from
  `ProgressionConfig` and `BunkerTierCatalog`.
- Saving: `ProfileStore` (lock per visit, retries, never overwriting a save that did not load), `SaveBackend`, and
  autosave in `SessionService`. Save format version 3, with a migration.
- `MemoryStore`, which stands in for Roblox's data store while the place is unpublished, and in tests.
- The menu (`MenuController`, `MenuPanel`), the tutorial card, a warning when saving fails, and `RepairController`.
- The `Phase3` multi-client test.

**Decisions**

- If a save cannot be loaded, the player plays with a new bunker that is never saved, and is told so. Their real save
  stays as it was.
- Another server waits up to 40 seconds for the lock, and may take over after 7 minutes of silence.
- Any tab can be read anywhere, but trading needs the player to stand at the right place. The server works out where
  they are and at what price.
- Rebuilding the same thing earns no experience, and selling bought resources does not count as earning.
- Players start with $50 everywhere, and Studio's $2,000 is gone.
- The Repair Wrench is not in the shop yet, because nothing damages structures before Phase 4. Set `forSale` then.
  Damage is not saved either.

**Fixed on the way**

- Loading a huge bunker froze the server for about 0.4 seconds. It is now spread out, and the longest frame was 29 ms.
- The chat covered the menu and took its clicks, so it folds away while the menu is open.

**Checked in Studio, with the stand-in store**

- `Phase3` passes with three clients: the first minutes, too little money, wrong place, malformed and cheating requests,
  tools, tiers, daily reward, achievements, damage and repair, store failures, a lost lock, leaving and coming back
  with everything restored, and joining while the store is down. `Phase1` and `Phase2` still pass.
- A scripted player that walks and digs at real speed gets the first bunker upgrade after 17 seconds.
- By hand with mouse and keyboard: the shop prompt, upgrading a tool, all four tabs, and the menu giving way to build mode.
  The menu was also opened at the size of one phone, upright and on its side.

**Checked outside Studio**

- 73 Lune tests, formatting, lint, type check and build.

**Not checked**

- **Roblox's real data store.** It needs a published place, so real saving, rejoining from another server and a server
  shutdown are untested.
- How long real new players take to reach the first upgrade.
- A real gamepad and a real phone. The menu's gamepad keys have not been pressed.
- Swinging the wrench by hand, and the save warning on screen. The server side of both is tested.
- The balance after the first few minutes.

**To do in Studio**

1. Publish the game to a **private** place (File, Publish to Roblox). Nobody else can join it.
2. In File, Experience Settings, Security, turn on "Enable Studio Access to API Services".
3. Press Play, dig, build and sell, stop, then press Play again. Everything should be as you left it. Studio uses its own
   store, `PlayerDataStudio`.
4. Before release, set up automated deletion requests on the Creator Dashboard for the store `PlayerData` with the key
   `User_{UserId}`.

## 2026-12-30: Phase 2, digging and building

**Added**

- Digging with the held tool: `DigController`, `DigService`, `OreField` (ore from the secret seed), pickups that
  are collected by walking near them, and a backpack that can be emptied.
- Building: `StructureCatalog` with 18 structures, `TierCatalog`, `PaintCatalog`, `BuildConfig`, `BuildService`
  and `BuildController`. Players can place, turn, move, sell, upgrade, paint and undo.
- `BunkerLayout` (the rules for what fits), `LayoutCodec` (the saved text) and `BuildCost`, all free of Roblox
  APIs and tested.
- `WalletService` for cash and materials, `HudController` for showing them, and `MachineController`, which spins
  machines and opens doors.
- Save format version 2: a bunker's `structures` list became `layout` text, with a migration.
- The `Phase2` multi-client test. The helpers it shares with `Phase1` are in `tests/studio/Harness.luau`.

**Decisions**

- Structures snap to cells and take one slot of a cell, which keeps placing simple on a phone and saves small.
- A sale pays the plot's owner, not the player who sells.
- The starter bed and crate are ordinary structures now, so players can move or sell them.
- In Studio only, players start with $2,000, because nothing earns cash before Phase 3.
- Dug faces are not merged. A plot with 2,940 cells dug had 5,383 face parts, and players see few of them at once.

**Fixed on the way**

- The bed, shelf and fan were pushed into the rock behind them. A test now catches that.
- Doors had their prompt in the wrong place and could not be opened by hand.
- On slow devices the shovel fell out of the world two seconds after spawning, because the server equipped it
  before the device ran the character. The player's own device now equips it.
- On phones the catalog covered the point players aim with. It can now be put away.

**Checked in Studio**

- The `Phase2` test passes with three clients, three times in a row. It covers digging and its limits, placement, rotation, moving,
  selling, costs, permission given and taken back, upgrades, paint, undo, doors, malformed messages, and a bunker
  that is saved, released and loaded again with every structure in place. The `Phase1` test still passes.
- By hand with mouse and keyboard: digging, green and red previews, placing, turning, moving, painting, selling,
  undo and opening a door.
- At the size of two phones in the device simulator, with a mouse: the menus, placing view and selecting.
- All four tools sit upright in the hand and swing, on one real avatar.

**Checked outside Studio**

- 51 Lune tests, formatting, lint, type check and build.

**Not checked**

- A real gamepad. Its menu was opened by firing the actions in code, not by pressing buttons.
- A real phone, and touches made by fingers.
- Discarding materials and upgrading through the menus. The server side of both is tested.
- The Water Purifier and Mushroom Farm models in a bunker, which need deep digging first.
- Frame rate on a slow device.

**Known issues**

- Nothing saves between visits, and nothing earns cash. Both are Phase 3.
- Loading a huge bunker takes 0.3 to 0.4 seconds in one go. Phase 3 should spread it out.
- Furniture in the starter room sinks 0.4 studs into its floor.
- Machines always spin, and power, air, water and food do nothing yet. That is Phase 5.
- Digging has no sound or dust. The sounds are not uploaded, and `ToolAnimationController.Impact` is ready for them.

**To do in Studio**

1. To play it, run `rojo build -o BuildABunker.rbxlx`, open that file and press Play. Walk down the stairs, hold
   click on the rock to dig, and press B to build.
2. Try build mode with a gamepad and on a phone.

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

## 2026-12-30: Phase 1, world, spawning and plots

**Added**

- `WorldConfig`: 12 plots, four hub stations, roads, starter bunker layout and colors.
- `WorldService` and `src/server/World/`: ground, roads, hub, scenery, plots and dug cells, all built from
  modular pieces when the server starts.
- `PlotService`: gives each player a plot, loads and writes back the bunker, checks permission, and clears
  the plot when they leave. `dig` applies ownership and cell rules but has no client message yet.
- `SpawnService`: spawns players at their own plot once their device has loaded, and respawns them.
- `SetBuilder` message and `PlotController`: a panel at each plot's sign for choosing who may build, and a
  marker that points home.
- `PlotLayout` and `PlotRules`, free of Roblox APIs, with tests.
- `tests/studio` and `test.project.json`: a multi-client test that runs inside Studio.

**Decisions**

- 12 players instead of 8, as Jaden asked. Capacity is the length of `WorldConfig.plots`.
- Players spawn at their own plot rather than in the hub, so digging is seconds away.
- Build permission lasts only while both players are in the server.
- `LightingStyle` is set in the project file. Without it, Studio replaced the brightness and exposure.

**Checked in Studio**

- Phase 0's exit check: the game starts with both messages and no errors.
- The multi-client test passes with three clients, one of whom leaves and is replaced. It covers spawning on
  separate plots, respawning after death and after falling out of the world, walking down into another
  player's bunker, refused and allowed digging, malformed messages, moving visitors out, cleanup and reuse.
  Nine stand-ins fill the other plots, and a 13th player gets none.
- The permissions panel with a mouse and keyboard, at desktop size with two other players, and at iPhone size
  with an empty list.
- From the asset library: the ladder can be climbed, and the stairs can be walked up from their front.

**Checked outside Studio**

- 31 Lune tests, formatting, lint, type check and build.

**Not checked**

- A real phone, a gamepad, touch input on the sign, and frame rate on a slow device.
- Twelve real clients at once. Studio allows eight, and the test uses three plus stand-ins.
- A published server. Nothing has been published.

**Known issues**

- Nothing saves yet, so leaving resets a bunker. That is Phase 3.
- The library's Shovel was held sideways across the chest. The tool grip fix above corrects it.
- The hub stations are scenery marked "Opening soon".

**To do in Studio**

1. To play it, run `rojo build -o BuildABunker.rbxlx`, open that file and press Play.
2. When the game is first published, set the server size to 12 in the place's settings.
3. Turn on Studio access to API services before Phase 3. It needs a published place.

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
