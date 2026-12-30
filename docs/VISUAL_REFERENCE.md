# Visual reference library

What each kind of thing in the game should look like, in 26 categories. Use it before making or
approving an asset. `ASSET_INDEX.md` lists the assets themselves.

## How to use the photos

The photos are for proportion, construction and mood. Do not trace them, and do not put them in the
game. They are links, not copies, so nothing in this repository depends on their license.

- **Library of Congress** links were checked on 2026-12-30. Each item says "No known restrictions" on
  publication, or on images made by the U.S. Government. Items called a survey hold many photos.
- **NASA** links are to NASA's own image library. NASA says its images are generally not under
  copyright in the United States. Do not use its logo or suggest that it endorses the game.
- Never use screenshots or models of other games as reference for a specific asset. That includes other
  Roblox games.

To add a photo, open its rights statement first, then add the link here with the source named.

## Rules for every category

- **Shape first.** A player should recognize an object from its outline on a phone. Give each one a
  single feature that is bigger than life, such as the generator's crank wheel.
- **Few colors.** Teal is a machine body. Orange marks what a player touches, or a band that ties parts
  together. Dark slate is the frame. Exact values are in `AssetStyles.luau`.
- **Flat color.** Use `SmoothPlastic` for paint and `Metal` for bare metal. No photo textures.
- **Glow means something.** `Neon` is only for lamps, heat, status lights, alarms and crystals.
- **Movement means it works.** A machine that is on has a moving piece. A stopped piece means a fault.
- **Never rely on color alone.** A fault also stops the movement, and shows an icon or makes a sound.

## World

### 1. Surface environments

Bright, open and friendly, so that going underground feels like a choice and a disaster feels like a
loss. Rounded green hills, chunky trees with two or three leaf blobs, warm dirt paths, and low orange
and teal buildings. Sky is clear blue with a few large clouds.

Avoid: gray wasteland, dead trees, dense grass that costs parts.
Reference: [wildflowers on a hillside, Pennsylvania](https://www.loc.gov/item/2019689983/).

### 2. Underground environments

Cool rock with warm light from whatever the player has built. Each layer has its own color, so depth
reads at a glance: brown dirt, terracotta clay, blue-gray stone, then teal crystal light. Cell faces are
flat with a few big chips, not noisy.

Avoid: pitch black. A player without a lamp must still see where they are.
Reference: [King's Chamber, Carlsbad Caverns](https://www.loc.gov/item/95507547/),
[Eska Coal Mine survey](https://www.loc.gov/item/ak0227/).

### 3. Weather

Each kind changes the sky color, the light and one large moving thing. Thunderstorm: violet-gray sky,
slanted rain, white flashes. Blizzard: pale blue, sideways snow, short view distance. Toxic storm:
yellow-green haze and slow wind.

Avoid: flashes faster than three per second, which can trigger seizures.
Reference: [desert thunderstorm, Arizona](https://www.loc.gov/item/2018663330/),
[lightning at Pad 39B](https://images.nasa.gov/details/KSC-20190809-PH-NAS01_0002),
[blizzard on a main street, Aspen](https://www.loc.gov/item/2017808924/).

### 4. Natural disasters

Readable from far away, with a clear cause and direction. Flood water rises as one flat plane with a
light edge. Earthquakes show as dust, tilted props and zigzag cracks in three sizes. Meteors are dark
rock with an orange face and a thick trail, and a ring on the ground shows where one will land.

Avoid: injured people, ruined real landmarks, real events by name.
Reference: [flooded street, Memphis](https://www.loc.gov/item/2017764894/),
[earthquake damage, 1927](https://www.loc.gov/item/2019700826/),
[Perseid meteor](https://images.nasa.gov/details/NHQ202108110001).

### 5. Environmental effects

Small, short and in the color of what caused them. Dig dust matches the broken material. Steam is white
and rises. Sparks are orange and fall. A phone should show at most a few emitters at once, with under
20 particles each.

Avoid: smoke that hides controls, and effects that run where nobody is looking.

## Bunker

### 6. Bunker architecture

Heavy frames around lighter panels. Every wall has a rail at the foot and the head, so tiles join without
visible gaps. Openings are thick and wide enough for two players. Beams show how the ceiling is held up.

Avoid: walls thinner than half a stud, and detail that breaks when tiles repeat.
Reference: [Pearl Harbor fallout shelter survey](https://www.loc.gov/item/hi0522/),
[Titan missile complex survey](https://www.loc.gov/item/co0919/).

### 7. Structural materials

Upgrades must be obvious across a room. Timber is honey brown with dark brown trim. Concrete is light
gray with darker gray trim. Steel is blue-gray metal with orange trim. All three use the same model.

Rock pieces take their color from `MaterialCatalog`. Ore sits proud of the rock in blocky nuggets, and
crystal is the only one that glows.

Reference: [timber yard of a copper mine, Butte](https://www.loc.gov/item/2017837089/),
[timber used in the copper mines, Butte](https://www.loc.gov/item/2017837083/).

### 8. Doors and hatches

The most important door in the game should look as if it could stop anything: a deep frame, a slab with
two cross bars and an orange wheel lock. Open and closed must be clear from the other side of the room.

Avoid: a flat door that blends into the wall.
Reference: [Minuteman launch facility trainer survey](https://www.loc.gov/item/mo1801/).

## Tools and machines

### 9. Excavation equipment

Heads are a little too big and grips are thick, so tools read at arm's length on a phone. Better tools
look cleaner and brighter: rust, then bare steel, then painted power tools.

Avoid: anything that could be mistaken for a weapon. No tool has a trigger guard or a sharp blade.
Reference: [miner with a Leyner drill, Calumet](https://www.loc.gov/item/2006684528/),
[electric drills, Thetford Mines](https://www.loc.gov/item/2010651728/).

### 10. Industrial machinery

A box or drum on a dark base plate, one big moving piece, and a status light facing the front. Rivets,
bolts and dials are implied by a band or a disk. Bases are at least 0.4 studs thick, because a floor
panel covers the bottom quarter stud.

Avoid: wires and small pipes that vanish at a distance.

### 11. Power generation

Drums, coils and wheels. Early power is hand-made and visibly turned by effort. Later power gets larger
and smoother. Stored power is a row of orange cells with a light bar.

Reference: [generator hall, Hawthorn power plant](https://www.loc.gov/item/2018749837/).

### 12. Ventilation

Square ducts with a big slow fan that a player can see turning. Four paddle blades, not many thin ones,
so the turning is visible on a phone.

Reference: [Aerovane mine fan survey](https://www.loc.gov/item/md1332/),
[mine fan-blower survey](https://www.loc.gov/item/ak0229/).

### 13. Water purification

Tell the story from one end to the other: closed dirty tank, filter, then clear blue tank. Pipes are thick
and orange. Water level is always visible.

Reference: [Morse water filtration plant survey](https://www.loc.gov/item/md1796/).

### 14. Hydroponics

Raised beds in rows, warm lamps close above, and oversized plants with bold colors. Growth shows as a
change in height, so a ready crop is the tallest one.

Reference: [plants under lamps at Kennedy Space Center](https://images.nasa.gov/details/KSC-20180307-PH_CSH01_0015).

## Interiors

Sets share the shapes in category 15. A set changes colors and adds two or three pieces that no other set
has. All of them wait until the prototype is playable.

### 15. Furniture

Sturdy, simple and a little short, with thick legs and rounded seats. Fits within one 8-stud cell and
leaves room to walk past.

### 16. Luxury interiors

Dark walnut, cream and one deep jewel color. Tall panels, one large light, few objects with space around
them. Gold is trim only.

Reference: [library at Biltmore, 1905](https://www.loc.gov/item/2016650300/).

### 17. Retro interiors

Pastel mint, coral and butter yellow, with tapered legs, starbursts and rounded corners. Cheerful
home-of-the-future optimism.

Avoid: nuclear symbols and mascots, because well-known games own that look.
Reference: [a New York kitchen, 1950](https://www.loc.gov/item/2018749468/).

### 18. Military interiors

Olive, canvas and gray, with stenciled numbers. Everything folds, stacks or bolts down.

Avoid: real insignia, flags and weapons.
Reference: [Fort McCoy barracks survey](https://www.loc.gov/item/wi0566/).

### 19. Futuristic interiors

White shells, dark glass and one light strip in a single color. Large smooth curves and hidden storage.

Avoid: neon on every edge.
Reference: [Apollo 13 mission control](https://images.nasa.gov/details/s70-35368), for consoles in rows.

### 20. Steampunk interiors

Brass, oxblood and dark wood. Big gears that turn, round gauges and visible steam.

Avoid: gears that connect to nothing.
Reference: [horizontal steam engine survey, St. Croix](https://www.loc.gov/item/vi0183/).

## Surfaces, screens and sound

### 21. Textures and materials

Plain Roblox materials first. A custom texture needs a reason, tiles without a visible seam, is at most
512 pixels square, and uses colors from `AssetStyles`.

### 22. UI and HUD design

Dark slate panels, off-white text and one orange action per screen. Corners match the rounded world. A
meter is an icon, a bar and a number. Touch targets are at least 44 pixels.

Avoid: more than one panel open at once, and text over a moving scene without a panel behind it.

### 23. Icons

One solid white shape with one or two holes, tinted in code. It must be clear at 24 pixels. Every system
keeps the same icon in the HUD, shop, index and warnings.

Reference: [WPA safety poster](https://www.loc.gov/item/98518422/), for bold flat shapes.

### 24. Roblox thumbnails

One player, one bunker and one threat, seen at a glance. Bright bunker light against a dark disaster.
Show only what the game really does, and keep any text to three words.

Avoid: fake prizes, arrows, shocked faces, and items that are not in the game.

### 25. Animations

Quick start, clear hit, soft finish. A dig swing lands halfway through its cooldown, when the hit sound
plays. Machines ease into and out of motion over about half a second. Offer a reduced-motion setting for
camera shake.

### 26. Sound design

Short, warm and physical. Digging sounds are soft for dirt, clicky for stone and ring for ore, so a player
can hear what they found. The siren climbs and falls slowly and stays quieter than speech. Machine loops
are low and quiet, and stop when the machine stops.

Avoid: real emergency broadcast tones, whose misuse is restricted in some countries.
