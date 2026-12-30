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

| Material | From layer | Hardness | Sells for | Chance |
|---|---|---|---|---|
| Dirt | 1 | 2 | 1 | fills the layer |
| Clay | 5 | 4 | 3 | fills the layer |
| Stone | 11 | 8 | 6 | fills the layer |
| Copper Ore | 3 | 6 | 12 | 8% |
| Iron Ore | 9 | 12 | 30 | 6% |
| Glow Crystal | 19 | 24 | 120 | 2% |

**Ceilings.** An open span wider than 4 cells needs a support pillar. An unsupported ceiling shows
cracks and drops rubble during disasters, which blocks cells until they are cleared.

**Ore and pickups.** Dug material drops where the cell was and is collected by walking near it. Only the owner
and players they allow can collect it. A full backpack leaves it lying there, and a plot keeps the newest 24.

## Tools

| Tool | Price | Power | Swing time |
|---|---|---|---|
| Rusty Shovel | free | 1 | 0.4 s |
| Steel Shovel | 150 | 2 | 0.4 s |
| Pickaxe | 900 | 4 | 0.4 s |
| Power Drill | 6,000 | 5 | 0.2 s |

Swings to break a cell are its hardness divided by tool power, rounded up. With the Rusty Shovel a
dirt cell takes 0.8 seconds, so the 100 cash still needed for the Steel Shovel is about 80 seconds of
digging, plus trips to sell.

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
- Some structures unlock when the bunker has been dug to a certain layer.
- Walls, floors, ceilings, pillars, ladders and stairs can be upgraded:

| Material | Cost of the upgrade | Durability |
|---|---|---|
| Timber | none, the starting material | × 1 |
| Concrete | 2 × price and 2 Clay | × 2.5 |
| Steel | 5 × price and 1 Iron Ore | × 5 |

Paint is free. The limit is 600 structures per bunker. A layout is saved as text, at five characters per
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
| Open a door | E | X | Tap the prompt |

## Structures and survival systems

Every structure adds to or draws from the bunker's power, air, water and food. The balance is a simple
sum, shown as one meter per system. There is no wiring or pipe routing in the first version.

Only their prices, placement and looks work so far. The systems themselves come in Phase 5.

| Structure | Price | Effect |
|---|---|---|
| Ceiling, Floor | 3 | Covers one side of a cell. A floor also carries furniture |
| Wall, Ladder, Doorway | 4 to 6 | Rooms and ways between them |
| Stairs | 12 | Climbs one layer |
| Stool, Wall Lamp, Table, Shelf, Bunk Bed | 6 to 30 | Furniture |
| Support Pillar | 15 | Holds up the ceiling |
| Storage Crate | 40 | 40 storage slots |
| Blast Door | 60 | Seals the entrance |
| Vent Fan | 70 | +4 air, −2 power |
| Hand-Crank Generator | 80 | +4 power |
| Water Purifier | 350 + 2 Copper Ore, from layer 5 | +4 water, −3 power |
| Mushroom Farm | 500 + 8 Dirt + 4 Clay, from layer 7 | +4 food, −1 power, −2 water |

If power falls below zero, machines switch off starting with the most recently placed until it
balances. Food and water give a small comfort bonus in normal play. They never kill a player who is
away or offline.

## Disasters

| Disaster | What a bunker needs | Reward |
|---|---|---|
| Toxic Storm | Blast door, 1 air per person inside | 100 |
| Heatwave | 1 water per person inside | 140 |
| Deep Freeze | Blast door, 1 spare power per person inside | 140 |

Each one has a 45-second warning with a siren, a sky change and a short on-screen list of what your
bunker is missing. The first bunker that survives a Toxic Storm costs 210: a door, a fan and a
generator.

Being on the surface or in a failing bunker damages the player. Dying means a respawn and no survival
reward. Anyone sheltering in a friend's bunker also gets the reward, which makes hosting useful.

Later disasters should each test a different habit. Candidates are meteor showers (ceiling support),
floods (deep pumping) and blackouts (stored power).

## Playing together

- Up to 12 players per server, each with a plot around a shared surface hub. `WorldConfig.plots` sets how
  many plots there are and where. A player without a plot can still visit.
- The hub has a siren tower and four reserved places: Tool Shop, Resource Exchange, Survival School and
  Bunker Showcase.
- Players spawn and respawn at their own gate. A marker points home when they are far away.
- Anyone can visit any bunker. Only the owner can build, plus players in the server they allow at their sign.
  Permission ends when either player leaves. Allowing all friends at once comes with Phase 8.
- When an owner leaves, visitors in the bunker are moved to the hub.
- Trading resources needs both players to confirm the final offer, and it is settled on the server in
  one step. Items bought with Robux cannot be traded.

## Progression

- **Depth** opens better ore and is the clearest long-term goal.
- **Technology** unlocks structures with cash and materials rather than waiting.
- **Quests** are three daily and three weekly, drawn from things players already do. Missing a day
  does not cost anything.
- **Index** records every material, structure and disaster a player has met.
- **Leaderboards** rank deepest layer, disasters survived and bunker value.

## Look and sound

Stylized low-poly shapes, flat colors and rounded edges. The surface is bright and green. Underground
is warm light against cool rock, with orange and teal industrial details. Machines always move when
they are working, so a player can see a fault without opening a menu. Avoid photoreal textures and
screens full of buttons.

During play the screen shows only cash, backpack space, the four system meters and the disaster timer.

## Open questions

- Is an 8-stud cell too coarse for decorating? A cell holds one piece of furniture for now. Furniture could
  snap to a finer grid inside a cell.
- Does 6 to 9 minutes between disasters leave enough calm time to build?
- Should bunkers of offline players appear on servers?
