# Game design

Numbers in this document are starting values. The catalogs in `src/shared/Config/` are the source of
truth, and all of them need tuning in playtests.

## The game in one paragraph

You get a plot of land, a rusty shovel and a little cash. You dig down, sell what you find, and turn
the hole into a bunker with power, air, water and food. Every few minutes a disaster hits the whole
server. Your bunker holds or it doesn't, everyone sees which, and you dig deeper to do better next
time.

## Design goals

1. **Digging feels good within ten seconds.** It is the action players repeat most.
2. **Your bunker looks like yours.** Players shape the hole, so no two are alike. This is the main
   difference from a tycoon with fixed buttons.
3. **Disasters are shared stories.** They happen to everyone at once, look dramatic, and give players
   a reason to visit, help and record clips.
4. **Losing stings but never erases work.** Disasters switch machines off and cost repairs. They do
   not delete rooms or saved progress.
5. **It plays the same on a phone.** Anything that needs a hover, a right click or small targets
   needs another way to do it.

## Core loop

1. Dig cells and fill the backpack.
2. Sell the haul for cash.
3. Buy a better tool, or structures that keep people alive.
4. Survive the next disaster and collect a reward.
5. Reach deeper layers with better ore and harder rock.

A disaster arrives every 6 to 9 minutes. New players are exempt for their first 10 minutes.

## The plot

A plot is a grid of 16 × 16 cells across and 32 layers deep. Each cell is an 8-stud cube, so removing
one makes a space a character can stand in. That keeps every dig useful, keeps building simple on a
touch screen, and lets the save hold a whole plot's excavation in about 2 KB.

**On the surface** each plot is a fenced 128-stud lawn with a gate, a sign naming its owner, a spawn pad and
a small concrete bunker entrance. The lawn itself is never dug. Rock walls enclose the whole dig volume, so
nobody can dig into a neighbor.

**The starter bunker** is already dug: stairs down to a 3 × 3 cell room in the second layer, and a four-cell
dig site behind it. The cells holding up the stairs and room cannot be dug.

**Excavation.** The server owns the set of dug cells. Solid cells are not created as parts until they
touch open space, so a plot costs only its visible faces. Smooth Terrain was considered and rejected,
because structures must snap to exact cells and Terrain rounds edges off.

**What is in each cell** is calculated from a secret per-bunker seed and the cell's position. Ore does
not need to be saved, and clients learn what a cell holds only when it is exposed.

| Material | Group | From layer | Hardness | Sells for | Costs | Chance |
|---|---|---|---|---|---|---|
| Dirt | haul | 1 | 2 | 1 | | fills the layer |
| Clay | haul | 5 | 4 | 3 | | fills the layer |
| Stone | resource | 11 | 8 | 6 | 14 | fills the layer |
| Copper Ore | haul | 3 | 6 | 12 | | 8% |
| Iron Ore | haul | 9 | 12 | 30 | | 6% |
| Glow Crystal | haul | 19 | 24 | 120 | | 2% |
| Wood | resource | 3 | 2 | 4 | 10 | 6% |
| Scrap | resource | 3 | 4 | 4 | 10 | 5% |
| Supplies | resource | 4 | 4 | 25 | 60 | 1.5% |
| Metal | resource | made or bought | | 32 | 75 | |

**Ceilings.** An open span wider than 4 cells needs a support pillar. An unsupported ceiling shows
drops rubble in an earthquake, which blocks cells until they are cleared.

**Ore and pickups.** Dug material drops where the cell was and is collected by walking near it. Only the owner
and players they allow can collect it. A full backpack leaves it lying there, and a plot keeps the newest 24.

## Economy

- **Haul** is dug to be sold and always takes backpack space. **Resources** are for building: the bunker stores a
  number of each, set by its tier and storage crates, and only what does not fit takes backpack space.
- The **Sell Box** in every bunker pays 80%. The **Resource Exchange** in the hub pays full price, sells resources
  and smelts: 1 Iron Ore, 3 Copper Ore or 6 Scrap make 1 Metal.
- Buying always costs more than selling pays, so trading in circles loses money.
- Players start with $50.

## Tools

| Tool | Price | Level | Power | Swing time | First upgrade |
|---|---|---|---|---|---|
| Rusty Shovel | free | 1 | 1 | 0.4 s | 40 |
| Steel Shovel | 150 | 2 | 2 | 0.4 s | 120 |
| Pickaxe | 900 + 4 Wood + 2 Metal | 5 | 4 | 0.4 s | 500 |
| Power Drill | 6,000 + 12 Metal + 3 Supplies | 12 | 5 | 0.2 s | 2,500 |
| Repair Wrench | 120 + 4 Scrap | 2 | 25 durability | 0.5 s | 100 |

Each tool has five upgrade levels. A level adds a quarter of the tool's own power, costs 1.8 times the one before, and
takes 2 more Scrap. Swings to break a cell are its hardness divided by tool power, rounded up. The Tool Shop in the
hub sells and upgrades tools.

## Building

Each structure takes one **slot** of a cell: Floor, Ceiling, Body, a Wall on each side, or a Mount on each side.
So a cell can hold a floor, four walls, a lamp and a bed, but not two beds.

- Furniture and machines need rock or a floor panel under them. Lamps need rock or a wall behind them.
- What holds something up cannot be sold, moved or dug away first.
- The entrance stairs must stay clear, and nothing can be placed on top of a player.
- Whoever builds pays, in cash and sometimes materials from their backpack.
- Selling returns 75%, rounded down, **to the plot's owner**, so a helper cannot profit from someone's bunker.
- Undo takes back a player's own last 20 actions from the last 3 minutes and returns the full cost. It refuses
  if the structure has changed since, or if they may no longer build there.
- Some structures unlock when the bunker reaches a tier and a layer. Helpers build with the owner's unlocks.
- Walls, floors, ceilings, pillars, ladders and stairs can be upgraded:

| Material | Cost of the upgrade | Durability |
|---|---|---|
| Timber | none, the starting material | × 1 |
| Concrete | 2 × price and 2 Stone | × 2.5 |
| Steel | 5 × price and 1 Metal | × 5 |

Paint is free. The limit is 80 to 600 structures, depending on the bunker's tier. A layout is saved as text, at five characters per
structure plus the names of the kinds used.

| Action | Keyboard and mouse | Gamepad | Touch |
|---|---|---|---|
| Dig | Hold click | Hold R2 | Tap rock, or hold Dig |
| Build mode | B | D-pad up | Build |
| Place or select | Click | R2 | Place, Select |
| Turn | R | R1 | Turn |
| Stop | Q | B | Stop |
| Undo | Z | X | Undo |
| Catalog | Tab or mouse | Y | Items |
| Open a door, shop or Sell Box | E | X | Tap the prompt |
| Menu | M | D-pad down | Menu |
| Next and last menu page | Click the list | R1 and L1 | Tap the list |
| Close the menu | M, or the cross | B | The cross |

## Structures and survival systems

Each system answers one question a player can ask, and each has something they can build, repair or switch to fix it.

| System | How it works | When it goes wrong |
|---|---|---|
| Power | Generators, batteries and Junction Boxes reach 5 cells sideways and 3 layers up or down. What is in reach of each other forms a network. No wires | Machines get power in the order they were built. The newest stop first |
| Batteries | Store spare power and fill the gap when machines need more | Run dry, and count again at 15% |
| Fuel | One Scrap is 3 fuel. A Scrap Burner uses 1 a minute, and less when little power is needed | The burner stops |
| Air | Each dug cell and person needs some. The open stairs bring in 4, and less behind a shut door | Below 35% everyone walks slower. Nobody chokes |
| Water, food | Made by machines, or added with Supplies. Stocked, they give 5% more XP each, and people heal during a disaster | The bonus stops. Nobody goes hungry |
| Temperature | Machines warm the bunker, rock cools it, and a blizzard chills it | From 28 °C generators give less, and from 32 °C hot machines stop. At 0 °C pipes and crops freeze |
| Integrity | Falls with ceilings that are too wide and with broken pieces | Disasters do up to 1.5 times the damage |
| Wear | Running costs a machine 0.4% of its durability a minute, never below half | Below 70% it gives less. Only disasters break one |

Good air, comfortable temperature, water and food together give another 5% XP. Nothing runs, wears or empties while the
owner is offline.

**Finding a fault.** A machine that stops blinks, stands still and has a sign over it that says why: No power, Not connected,
Overloaded, Power cut, No fuel, No water, Broken, Under water, Frozen or Too hot. Small meters show the main systems. The
Systems page in the menu lists what stopped first, each with what to do, and has a switch for every machine that can be switched.

**Marks.** Machines are upgraded to Mk II and Mk III, which make or store 1.5 and 2.25 times as much for the same power.

| Structure | Price | Effect |
|---|---|---|
| Ceiling, Floor | 3 | Covers one side of a cell. A floor also carries furniture |
| Wall, Ladder, Doorway | 4 to 6 | Rooms and ways between them |
| Stairs | 12 | Climbs one layer |
| Stool, Wall Lamp, Table, Shelf, Bunk Bed | 6 to 30, some with 1 or 2 Wood | Furniture |
| Support Pillar | 15 | Holds up the ceiling |
| Storage Crate | 40 + 3 Wood | Stores 10 more of each resource |
| Blast Door | 60 | Seals the entrance |
| Vent Fan | 70 + 2 Scrap, from tier 2 | +4 air, −2 power |
| Hand-Crank Generator | 80 + 3 Scrap, from tier 2 | +4 power |
| Fuse Box | 45 + 2 Scrap, from tier 2 | Saves 4 machines from surges |
| Sump Pump | 75 + 3 Scrap, from tier 2 | Pumps out flood water, −1 power |
| Space Heater | 90 + 2 Scrap, from tier 2 | Warms 3 cells around it, −2 power |
| Junction Box | 25 + 1 Scrap, from tier 2 | Passes power on |
| Food Locker | 160 + 4 Wood + 1 Metal, from tier 3 | Stores 60 food |
| Water Tank | 180 + 2 Metal, from tier 3 | Stores 60 water |
| Battery Bank | 260 + 2 Metal + 3 Scrap, from tier 3 | Stores 24 power |
| Air Chiller | 300 + 2 Metal + 2 Scrap, from tier 3 | Takes away 5 heat, −2 power |
| Scrap Burner | 420 + 3 Metal + 4 Scrap, from tier 3 | +10 power, −3 air, burns fuel, gives off 4 heat |
| Water Purifier | 350 + 2 Metal + 4 Scrap, from tier 3 and layer 5 | +4 water, −3 power |
| Mushroom Farm | 500 + 6 Wood + 1 Supplies, from tier 3 and layer 7 | +4 food, −1 power, −2 water |
| Geothermal Plant | 4,500 + 10 Metal + 2 Supplies, from tier 4 and layer 12 | +18 power without fuel, gives off 6 heat |

## Disasters

Every 6 to 9 minutes one disaster strikes the whole server. It is drawn by weight from those the players' levels
allow, and never the same one twice in a row.

| Disaster | Rarity, severity | Warning, active, recovery | What it tests | What helps | Reward |
|---|---|---|---|---|---|
| Thunderstorm | Common, 1 | 40, 60, 25 s | Being underground. Lightning strikes near players outside, and surges hurt machines | Fuse Boxes | 90 + 2 Scrap |
| Flash Flood | Uncommon, 2 | 50, 70, 25 s | Moving up. Water fills the bunker from the bottom and soaks what stands in it | Closed Blast Door, powered Sump Pump | 130 + 3 Wood |
| Earthquake | Uncommon, 3 | 35, 48, 30 s | Room shape. Rock falls from bare and wide ceilings, and shocks hurt structures | Pillars, ceilings, repairs | 150 + 3 Stone |
| Blizzard | Uncommon, 3 | 50, 75, 25 s | Staying together. Warmth drains, and machines away from a heater freeze | Closed Blast Door, powered Space Heater, depth, company | 150 + 1 Supplies |
| Meteor Shower | Rare, 4, from level 3 | 45, 60, 45 s | Depth. Impacts shake the top 3 layers. Afterwards glowing pieces lie outside | Deep rooms, strong ceilings | 220 + 1 Metal |

**One cycle.** The warning shows a siren, the changing sky, a countdown, what to do, and which of the things that help
the player's bunker already has. During recovery everyone sees a results card, repairs and collects what is left.

**Difficulty** multiplies damage, water, cold and the reward. It comes from the bunker's tier and its owner's level,
from 0.5 for a new Dugout up to 2.2, so beginners and experts share one disaster. Players in their first 10 minutes
are protected, and so are their bunkers. They can still join in from someone else's bunker.

**Reward.** Surviving pays the full amount, plus a quarter for sheltering underground and a quarter if nothing in the
bunker broke. Being knocked out pays a quarter and does not count as surviving. Nobody is hurt again after
that. Visitors in a friend's bunker are paid too.

**Damage.** Structures lose durability and stay where they are. Below 35% they are broken and stop working until
repaired: free with a Repair Wrench, or all at once from the menu for 40% of what the damaged part cost. Fallen rock
blocks a cell until someone clears it, which gives a Stone. Damage is saved. Nothing is ever deleted.

**Adding a disaster** takes an entry in `DisasterCatalog` and a module in `src/server/Disasters`. Candidates are a toxic
storm (air) and a blackout (stored power). The systems they need are there.

## Playing together

- Up to 12 players per server, each with a plot around a shared surface hub. `WorldConfig.plots` sets how
  many plots there are and where. A player without a plot can still visit.
- The hub has a siren tower and four places: Tool Shop, Resource Exchange, Survival School, which opens the
  Challenges page, and Bunker Showcase.
- Players spawn and respawn at their own gate. A marker points home when they are far away.
- **Who comes in** is the owner's choice: everyone, friends, or only players they let build. Visitors who may not be there are
  set down at the gate. Nobody who was welcome is sent out during a disaster. An owner can also send one player away for the visit.
- **Who builds** is the owner, players they pick (until either leaves), and all friends if they switch that on. By default helpers
  may dig, but move and sell only what they placed themselves. Doors that a visitor opens during a disaster shut again.
- When an owner leaves, visitors in the bunker are moved to the hub.
- **Trading** is for materials only, never cash or anything bought with Robux. Both players must be level 3, stand near each other and
  have a working save. Any change takes back both confirmations and starts a 3 second wait, and the swap is one step on the server.
- **Sheltering together** pays 10% more for each of up to 3 companions who spent half the disaster in the same bunker, 10% more with a
  friend among them, and 10% more if everyone on the server made it.
- **Rescue.** Someone who would be knocked out while a player is near goes down for 25 seconds instead. Another player holds the button to
  help them up. That works twice for each player in a disaster, and pays the rescuer up to 3 times.
- **Stars** are praise only: 1 to 3, after 20 seconds in a bunker and from level 2. A new rating replaces the old one.
- **The showcase** in the hub has small models of the three best loved bunkers on the server that everyone may visit. Owners can stay out of it.
- **Blueprints** can be offered to a player who also has the pass. They get a copy of the plan and pay for the pieces themselves.
- **No free text.** Every question between players is a fixed sentence, can be switched off in the settings, and cannot be repeated
  to the same player for 30 seconds.

## Challenges

Nobody is entered without pressing a button, and nothing is lost by losing.

- **Practice drill.** 30 seconds to get behind a shut Blast Door, then 12 seconds there.
- **Contests.** Dig Race (most blocks in 2 minutes) and Ore Rush (most ore in 4). Anyone on the server can join within 20 seconds. Everyone who does
  enough is paid, and the winner gets more. Alone, players run against their own best.
- **Hard mode** makes disasters 1.5 times as hard and as rewarding, for the player who chose it and their bunker only.

## Progression

- **Depth** opens better ore and is the clearest long-term goal.
- **Levels** come from digging and from having more structures than ever before. They open better tools and tiers.
- **Bunker tiers** give a bigger backpack, more storage, a higher structure limit and new structures:

| Tier | Cost | Needs | Backpack | Storage of each | Structures |
|---|---|---|---|---|---|
| Dugout | | | 20 | 10 | 80 |
| Shelter | 100 + 3 Wood | | 30 | 20 | 160 |
| Bunker | 800 + 15 Wood + 10 Stone + 3 Metal | level 5, layer 5 | 45 | 40 | 300 |
| Stronghold | 5,000 + 30 Stone + 15 Metal + 5 Supplies | level 12, layer 11 | 60 | 70 | 450 |
| Underground City | 25,000 + 60 Stone + 40 Metal + 15 Supplies | level 22, layer 19 | 80 | 120 | 600 |

- **The tutorial** is nine small goals with rewards, played in the player's own bunker: dig, sell, build, upgrade to a Shelter, shut a Blast
  Door behind them, pass a practice drill, get a second tool, reach layer 4, survive a real disaster. A marker shows where. The card can be hidden,
  and the whole tutorial skipped and taken up again. Nothing in the game waits for it.
- **Daily rewards** go through a list of seven. A missed day loses nothing and resets nothing.
- **Achievements** pay once and belong to six collections: Miner, Builder, Engineer, Survivor, Storm Watcher and Good Company. A finished collection
  pays once more.
- **Quests** are three daily and three weekly, the same for everyone, drawn from things players already do. They pay by themselves. One daily quest can be
  swapped each day. There are no streaks, and missing a day or a week costs nothing. At most one weekly quest needs other players.
- **Disaster discovery.** The encyclopedia marks each disaster as not seen, seen or survived.
- **Trophies.** Surviving a disaster with nothing broken unlocks its trophy as a piece of furniture.
- **Leaderboards** rank seven things, on this server, on all servers and among friends.

## Statistics about how the game is played

`Telemetry` counts tutorial steps and skips, first upgrades, how disasters end, how long visits last in steps, and which features are used. It
sends no names, texts, positions or other players. A setting switches it off. Roblox records nothing from Studio.

## Optional purchases

Passes and products are listed in `MONETIZATION.md`. In the game they mean:

- **Collections** are themed copies of ordinary pieces, seven in each of six themes. They work and cost cash like plain ones. Everyone who may
  build in the owner's bunker can use the owner's collections.
- **Looks** are a name tag, a hat, a tool skin and a robot. The Inventory page switches them on and off. Only the robot does something:
  it fetches loose pieces from twice as far away.
- **The second bunker** shares cash, level, tools, materials and backpack size with the first. It has its own rock, tier, structures
  and stores. One is open at a time, chosen on the title screen or the Bunker page, and not during a disaster.
- **Blueprints** copy 5 by 5 blocks on one layer. Building one follows every rule of building and costs the same.
- **Boosts** make digging 25% faster, or count every 4th piece twice. They never change what is found.

## Look and sound

Stylized low-poly shapes, flat colors and rounded edges. The surface is bright and green. Underground
is warm light against cool rock, with orange and teal industrial details. Machines always move when
they are working, so a player can see a fault without opening a menu. Avoid photoreal textures and
screens full of buttons.

**Main menu.** A player joins to a slow look at the hub with Play, their bunkers, the encyclopedia and the settings. The game
has already loaded their bunker behind it.

**Menu.** One window with a list of pages. On a narrow screen the list becomes a strip above the page.

| Section | Pages |
|---|---|
| Bunker | Bunker, Systems, Inventory, Tool shop, Exchange |
| Progress | Quests, Achievements, Leaderboards, Profile |
| Together | Players, Showcase, Challenges |
| Encyclopedia | Items, Disasters |
| More | Premium shop, Settings |

Only the player opens a page, except that a station in the hub and the Sell Box open theirs. Nothing ever opens the premium shop
by itself. A dot marks a reward that waits. The encyclopedia fills itself from the catalogs, so a new item needs no work there.

**Settings.** Size of text, solid panels, sound effects, camera shake, less motion, the goal card, the meters, requests from
players and sharing statistics. They are saved.

During play the screen shows only cash, backpack space, the current tutorial goal, the four system meters and the disaster timer.

## Open questions

- Is an 8-stud cell too coarse for decorating? A cell holds one piece of furniture for now. Furniture could
  snap to a finer grid inside a cell.
- Does 6 to 9 minutes between disasters leave enough calm time to build?
- Should bunkers of offline players appear on servers?
