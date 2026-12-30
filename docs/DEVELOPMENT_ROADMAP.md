# Development roadmap

A phase is finished when its exit check passes in Roblox Studio, not when its code is written.

## Phase 0: Foundation (current)

- [x] Rojo project, folder structure and pinned tool versions
- [x] Service and controller startup
- [x] One route for client messages, with rate limits and argument checks
- [x] Catalogs for materials, tools, structures, disasters and products
- [x] Saved data shape and migration logic
- [x] Tests outside Roblox, and a CI workflow
- [x] Planning documents
- [ ] Confirm that the project syncs and starts in Roblox Studio

**Exit check:** pressing Play prints `[Server] Build a Bunker started` and
`[SessionService] <name> is ready`, with no errors.

## Asset library (runs beside the phases)

- [x] Reference library for 26 categories, asset index and generation scripts
- [x] First models for digging, tools, construction, furniture and early machines
- [x] First 12 sounds and 12 icons, as files
- [ ] Check every model in Roblox Studio
- [ ] Upload the sounds and icons, and fill in their ids
- [x] Swing motions for the shovels, pickaxe and wrench, and a drill hold
- [ ] Dig dust, disaster effects
- [ ] Cosmetic sets, after the prototype is playable

**Exit check:** every prototype row in `ASSET_INDEX.md` says checked or uploaded.

## Phase 1: Minimum playable prototype

One player can go through the whole loop, and it saves. Build in this order, because each step needs
the one before it.

1. **Saving.** Load, save and lock player data using `PlayerSchema`. Plan: use the ProfileStore library
   for session locking rather than writing our own.
2. **Plots.** Assign a plot on join and free it on leave.
3. **Digging.** Seeded cell contents, exposed-face rendering, and server checks on range and cooldown.
4. **Selling and tools.** Backpack, sell point, tool shop.
5. **Building.** Placement preview, server checks, removal with refund. Support pillar, blast door,
   generator and vent fan only.
6. **One disaster.** Toxic Storm: warning, bunker check, damage and reward.
7. **HUD.** Cash, backpack, power, air and disaster timer, on PC, touch and gamepad.

**Exit check:** a new player can dig, buy a Steel Shovel, build a bunker, survive a Toxic Storm, leave,
rejoin and find everything as it was. Tested with two players in Studio and on a phone.

## Phase 2: Survival depth

- Water, food and storage structures
- Heatwave and Deep Freeze
- Ceiling support, rubble and repairs
- Technology unlocks
- First pass on sound, effects and machine animation

**Exit check:** testers who have not seen the game can say why their bunker failed.

## Phase 3: Playing together

- Visits and build permissions
- Resource trading
- Leaderboards
- Shared shelter rewards

**Exit check:** eight players on one server, including a disaster, stay within the performance budget.

## Phase 4: Reasons to return

- Daily and weekly quests, achievements and the index
- Cosmetics and furniture
- Shop and purchases, following `MONETIZATION.md`
- More disasters

**Exit check:** test purchases are granted once each, including when the player leaves mid-purchase.

## Phase 5: Release

- Onboarding tuned from playtests, analytics, icon and thumbnails
- Moderation of any player-written text through Roblox text filtering
- Performance pass on low-end phones
- Private test, then public release

## Performance budget

Targets to test against from Phase 1. None has been measured yet.

| Measure | Target |
|---|---|
| Frame rate on a low-end phone | 30 |
| Visible parts from one player's position | under 5,000 |
| Server heartbeat with 8 players | 60 per second |
| Saved data per player | under 100 KB |

## Main risks

| Risk | Plan |
|---|---|
| Large excavations create too many parts | Create exposed cells only; measure a fully dug plot in Phase 1 |
| Lost or duplicated saves | Session locking, and refusing to save data that failed to migrate |
| Scope grows before the loop is fun | Do not start Phase 2 until Phase 1's exit check passes |
