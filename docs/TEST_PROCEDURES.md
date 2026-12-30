# Test procedures

How to test each part of the game, and what has been tested so far.

## What the words mean

- **Implemented:** the code is there and is part of the game.
- **Tested in Studio:** an automatic test with 2 or 3 real clients passed on 2026-12-30. Saves, shop and world leaderboards were stand-ins.
- **Rules tested:** the rules passed in Lune, outside Roblox.
- **By hand:** a person still has to do it. Nobody has yet.

## Overview

Everything in this table is implemented.

| # | Area | Tested in Studio | By hand, still to do |
|---|---|---|---|
| 1 | New player onboarding | `Phase3`, `Phase8`: steps, rewards, skip, resume | Is it clear to somebody new? Marker in the world |
| 2 | Plot assignment | `Phase1`, `Release` | 12 players, and a 13th |
| 3 | Multiplayer spawning | `Phase1` | 12 players, slow connection |
| 4 | Excavation | `Phase2` | Feel on a phone and a gamepad |
| 5 | Building placement and removal | `Phase2`, `Release` | Feel on a phone and a gamepad |
| 6 | Resource collection | `Phase2`, `Phase3`, `Phase7` | Reach and speed by feel |
| 7 | Currency transactions | `Phase3`, `Release` | Balance |
| 8 | Inventory management | `Phase2`, `Phase3` | Throwing away on a phone |
| 9 | Tool upgrades | `Phase3` | Balance |
| 10 | Disaster cycles | `Phase4`, `Release`, shortened | Full length, sounds, difficulty |
| 11 | Bunker infrastructure | `Phase5` | Are the hints understood? |
| 12 | Saving and loading | `Phase3`, `Phase7`, `Phase8` with a stand-in store | **Roblox's real data store** |
| 13 | Multiplayer permissions | `Phase1`, `Phase2`, `Phase8` | **Real friends and invitations** |
| 14 | Trading | `Phase8`, `Release` | Two real accounts |
| 15 | Purchase receipt fulfillment | `Phase7` with a pretend shop | **Real ids** |
| 16 | Duplicate receipt protection | `Phase7`, and rules tested | Buying and leaving at once |
| 17 | Mobile controls | Sizes only, on simulated phones | **A real phone** |
| 18 | Console controls | Sizes only, on a simulated Xbox | **A real gamepad and a console** |
| 19 | Low-performance devices | No. See `PERFORMANCE_REPORT.md` | **All of it** |
| 20 | Player disconnections | `Release`, `Phase3`, `Phase8` | Pulling the plug on a real connection |
| 21 | Server shutdowns | No | **All of it** |
| 22 | Invalid and malicious requests | `Release` and every phase test | Moving through walls is not checked, see `KNOWN_ISSUES.md` |

## The automatic tests

1. `rokit install` once, then `lune run tests/run`. All must pass.
2. `rojo build test.project.json -o build/Test.rbxlx`, and open that file in Studio.
3. In the command bar, with each name from the table:

   ```
   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Phase1"))
   ```

   `Phase6` and `Phase7` need 2 instead of 3. Each prints PASSED, or what failed. Wait ten seconds between them.

Last full run, 2026-12-30, on the code with the faster loading: `Phase1` to `Phase8`, `Release` and `Performance` passed, and 153 Lune tests.

## By hand

Do 1 to 11 in Studio with Play, or in the private game. Do 12 to 21 in the private published game, see `PUBLISHING_GUIDE.md`. Write down what happened, the
device and the date.

### 1. New player onboarding

1. Let somebody who has never seen the game join, and say nothing.
2. They should dig within a minute, and sell, build and shut a Blast Door within fifteen.
3. Press Skip all, then take the tutorial up again under Menu > Quests.

Good if they never ask what to do next. Note where they stop.

### 2 and 3. Plots and spawning

1. Join with several players, up to 12. Each gets another plot, with their name on the sign, and stands at their own gate.
2. Reset the character. It comes back at the same gate.
3. One leaves. Within a minute the plot is empty and somebody new can get it.
4. With 13 allowed on the server, the 13th can visit but has no plot.

### 4. Excavation

1. Dig at the yellow frame. Dust, damage and a piece should show.
2. Try to dig the stairs, the floor of the room, and the rock behind a lamp. Each is refused with a reason.
3. In somebody else's bunker, without permission, nothing can be dug.

### 5. Building placement and removal

1. Place a wall, turn a table, move it, sell it. Selling pays 75%.
2. Undo a placement, which returns all of it. Undo a sale, which takes the money back.
3. Try to build inside a player and in rock. Both are refused.

### 6 and 8. Resources and inventory

1. Dig until the backpack is full. Pieces stay on the ground.
2. Sell, then walk back. They are picked up.
3. Throw something away under Menu > Inventory. The count drops by that much.

### 7. Currency

1. Note your cash. Sell in the bunker and at the Resource Exchange. The exchange pays more.
2. Buy and sell the same thing ten times. You must end with less than you began with.
3. Press a buy button many times quickly. You pay once for each thing you get, and never go below zero.

### 9. Tool upgrades

1. Buy the Steel Shovel at level 2 for $150. Dirt opens in one swing.
2. Upgrade it. The price and the Scrap are taken once, and the next price is higher.

### 10. Disaster cycles

1. In Studio, press Play and switch to the server's view. Select Workspace and set the attribute `StartDisaster` to `Thunderstorm`, `FlashFlood`, `Earthquake`,
   `Blizzard` or `MeteorShower`.
2. For each: siren, countdown and advice, then the disaster, then a results card with a reward.
3. Try it outside, behind a Blast Door, and knocked out. Pay should differ, and nothing you built may be gone.
4. Once, wait for one to come by itself. That takes 6 to 9 minutes, and you are protected for your first 10.

### 11. Bunker infrastructure

1. As a Shelter, build a Vent Fan alone. Its sign says it has no power.
2. Build a Hand-Crank Generator near it. The fan turns.
3. Build more machines than the generator can feed. The newest stops, and Menu > Systems says why.

### 12. Saving and loading

1. In the private game, dig a room, build in it, change a setting and leave.
2. Join again. Everything is as it was.
3. Leave and join another server at once. You wait up to 40 seconds, then everything is there.
4. On the Creator Dashboard, open the data stores manager. `PlayerData` has the key `User_` with your id.

Stop the release if anything is missing.

### 13. Multiplayer permissions

1. Set visits to nobody but helpers. A stranger is set down at the gate.
2. Set them to friends. A real friend gets in.
3. Let somebody build, then take it back while they are building. Their next piece is refused.
4. Send a player away. They cannot come back during this visit.

### 14. Trading

1. Two players at level 3, side by side. Offer different materials.
2. One confirms, the other changes their offer. Both confirmations are gone.
3. Complete it. Both leave and come back, and the sums are still right.
4. Start another, and one leaves in the middle. Nothing has moved.

### 15 and 16. Purchases

Follow "Test it" in `MONETIZATION_SETUP.md`. The last part there costs real Robux, so it is the owner's decision.

For duplicates: buy one product and leave at once. After joining again it is there exactly once.

### 17. Mobile controls

On a real phone, on its side and upright:

1. Walk, look, dig by tapping and by holding Dig, build, turn, undo, open doors.
2. Open every menu page. Nothing is cut off, covered by the notch, or too small to hit.
3. Repair with the Repair Wrench by tapping the structure.
4. Trade, and help somebody up.

### 18. Console controls

With a real gamepad on a PC first, then on a console:

1. Do the same as on the phone without touching mouse or keyboard. The buttons are listed in `GAME_DESIGN.md`.
2. In every menu page, reach every button with the D-pad, and close it with B.
3. From three meters away, read the goal card and a results card.
4. Look at the edges of a television. Nothing important may be cut off.
5. See whether the chat window is hidden. Roblox asks for that on consoles.

### 19. Low-performance devices

1. On the slowest phone you can borrow, play for 20 minutes, through at least one disaster.
2. Turn on Roblox's performance stats in the settings menu and note the frame rate at the hub, in a large bunker and in a storm. The target is 30.
3. Note whether the phone gets hot or the game closes by itself.

### 20. Disconnections

1. While digging, building, trading, in a disaster and right after a purchase, turn off Wi-Fi.
2. Join again a few minutes later. You have what you had, or at most two minutes less.

### 21. Server shutdowns

1. With at least two players in the private game, each changes something they can recognize.
2. On the Creator Dashboard, go to Configurations > Server management and restart the servers.
3. Both join again. What they changed is there.
4. Look for errors in the server log.

### 22. Invalid and malicious requests

`Release` sends nonsense, wrong types, floods, and requests for other people's things, and checks that nothing changes. When you add a client message, add it to
that test. There is no manual step.
