# Release materials

Drafts of everything players see before and around the game. **Nothing here has been posted.** Change anything you like.

## Icon

Three original drawings, 512 by 512. No picture, logo or model of anybody else was used.

| Concept | Idea | For and against |
|---|---|---|
| ![Hatch](../assets/marketing/icon-hatch.png) `icon-hatch` | The vault door, with a storm over it | One big shape. Clear even at 50 pixels. **Our recommendation** |
| ![Cutaway](../assets/marketing/icon-cutaway.png) `icon-cutaway` | A warm room under a storm, and somebody waving | Shows the game best, but the details get lost when small |
| ![Digger](../assets/marketing/icon-digger.png) `icon-digger` | A digger who found crystal | Friendly, but says nothing about disasters |

## Thumbnails

1920 by 1080. Nothing important is at the bottom, where Roblox puts the number of players.

| Concept | Idea |
|---|---|
| ![Storm above, safe below](../assets/marketing/thumb-storm.png) `thumb-storm` | The whole game in one picture. **Use this one first** |
| ![How deep can you go?](../assets/marketing/thumb-depth.png) `thumb-depth` | Depth and discovery |
| ![Hold the door!](../assets/marketing/thumb-flood.png) `thumb-flood` | A flood against a Blast Door, with a friend |

These are drawings, not pictures from the game. Roblox wants thumbnails to show what players will find, so **replace at least two of them with real pictures**. Take
them in Studio with the free camera (Left Shift + P during a playtest):

1. A large bunker at eye height, with machines, lamps and three players.
2. The hub under the violet sky of a thunderstorm, at the moment of a flash.
3. Meteors over the plots, seen from a gate.

Give Roblox two to five pictures on the **Home Page** tab. It then finds out by itself which one works best for whom.

`python scripts/marketing/draw.py` draws the SVG files again. The PNG files are screenshots of those in a browser.

## Name, genre and descriptions

- **Name:** Build a Bunker
- **Genre:** Survival
- **Promotional text:** Dig it. Build it. Survive it.

**Short, for posts and invitations**

> Dig out your own underground bunker, keep the lights on, and see if it holds when the storm hits.

**Full description, for the game's page**

<!-- description -->
```
⛏️ Build a Bunker is a survival building game: dig your own underground base, power it up, and shelter from disasters with friends. Will it hold?

Start with a rusty shovel and a tiny room. Dig wherever you like, sell what you find, and turn a hole in the ground into an underground city.

⛏️ Dig 32 layers down, from dirt to glowing crystal
🏗️ Build walls, doors, stairs and furniture in any shape
⚡ Run generators, air, water and mushroom farms
🌩️ Survive thunderstorms, floods, earthquakes, blizzards and meteor showers
🤝 Visit friends, build together, trade materials and help each other up
🏆 Daily quests, achievements, trophies and leaderboards

Disasters can break your machines, but never delete what you built.

📱 Made for computer, phone, tablet and controller. Up to 12 players on a server.

Everything you need to survive can be earned by playing. Optional purchases never contain random items.
```

Take out "controller" and "phone" until they have been tried on real devices, see `RELEASE_CHECKLIST.md`.

## Onboarding text

**Already in the game.** The nine steps of the tutorial, in `ProgressionConfig.luau`, and the sign in the hub: "Welcome to Build a Bunker! Dig in. Build up. Survive."

**Suggestions, not in the game yet.** One line each, shown once, at the moment it helps:

| When | Text |
|---|---|
| First time at your own gate | This land is yours. Your bunker is down the stairs. |
| First full backpack | Backpack full. Sell at the box in your bunker, or for more in the hub. |
| First siren | A disaster is coming! Get underground and shut the door. |
| Protected in the first 10 minutes | You are new, so this one cannot hurt you. Watch what it does. |
| First broken machine | Broken, not gone. Repair it with a Repair Wrench or in the menu. |
| First machine that stops | Look at the sign above it. It says what is missing. |

## Announcements

**On the day of the release**

> **Build a Bunker is open!**
> Grab a shovel, dig out your own bunker, and find out if it holds. Five disasters, 32 layers and room for 12 players on a server.
> This is the first version. Tell us what broke, what was unfair and what you built. Pictures welcome!

**An update, as a pattern**

> **Update 1: [one thing players will notice]**
> **New:** [up to three things, each in one line]
> **Better:** [what players asked for]
> **Fixed:** [what was annoying]
> Your bunker is just as you left it. Servers restart at [time], so finish what you are building.

**When something is broken**

> We found a problem with [what]. [Your bunker is safe. / Some of you may be missing the last few minutes.]
> We are working on it and will write again by [time].

Only say that bunkers are safe after somebody has checked.

## Videos

For a video on the game's page, Roblox allows real gameplay only: no voice-over, no singing, no advertising in text, and nothing from outside the game. Three uploads a month. The
other two ideas are for social media. Ask before showing other players, and use music you have a license for.

**1. "Will it hold?" 25 seconds, for the game's page**

| Seconds | Picture | Text on screen |
|---|---|---|
| 0 to 3 | A shovel breaks the first block, close up | |
| 3 to 9 | The same room, seen from one spot, grows from a hole into a bunker | Dig and build |
| 9 to 12 | The siren turns, the sky goes violet, players run | |
| 12 to 19 | A Blast Door shuts. Outside flashes, inside the lamps flicker and stay on | Survive disasters |
| 19 to 25 | The door opens, sun comes in, and the camera moves down past every layer | |

**2. "One wall too few", 15 seconds, upright**

Somebody proudly shows a huge room without a single pillar. The earthquake warning starts. Cut to them standing in rubble. Last picture: the same room, full of pillars.

**3. "30 minutes in 30 seconds", upright**

A new player from the first dig to the first disaster, sped up, with the depth counting up in the corner. Ends as the results card appears.
