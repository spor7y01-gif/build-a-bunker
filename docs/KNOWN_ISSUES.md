# Known issues

From the pre-release review of 2026-12-30. How to test each part is in `TEST_PROCEDURES.md`. Remove an entry when it is fixed and tested.

## Must be done before release

| Issue | What to do |
|---|---|
| Saving, purchases, leaderboards over all servers, friends, invitations and statistics were only tried with stand-ins | Try each in a private published place |
| No real phone, gamepad, slow device or full server of 12 was tried | Play on each. By phone, also repair with the Repair Wrench, which works by tapping the structure |
| Nobody has heard the sounds, and our own sounds and icons have no Roblox ids | Listen, upload, and add the ids |
| Deleting a player's data on request needs Roblox to know where it is | Register the 8 templates listed in `PUBLISHING_GUIDE.md`, one for the saves and one for each leaderboard |
| Roblox asks for a hidden chat window on consoles, and the game does not hide it itself | Check on a console, and hide it if Roblox does not |
| A server shutdown with players in it was not tested | Shut down a private server and check that everybody's save arrives |

## Accepted for now

| Issue | Effect |
|---|---|
| After a server crash a save stays locked for up to 7 minutes | Who rejoins sooner waits 40 seconds, then plays with a new bunker that is not saved, and is told so |
| A trade is saved in two saves, one for each player | If the server crashes and only one succeeds, materials could be doubled or lost |
| The server does not check how players move | A cheater can teleport or walk through walls. Distance to what they touch is checked |
| A player who is down can still dig, build and collect | Small advantage |
| Selling pays 75% whatever the damage | For heavy damage, selling and building again is cheaper than Repair All |
| Loading a very heavily built bunker can still take a frame of up to 73 ms when five or more such bunkers stand | A barely visible hitch. It was about 0.3 s before the fix, see `PERFORMANCE_REPORT.md` |
| The server had one frame of about 150 ms as the first players joined | Once for each new server |
| Disaster damage, rewards, quests and prices are first guesses | Needs playtests |

## Roblox's policy rules

Read on 2026-12-30 in Roblox's documentation. This is our reading, not legal advice.

- **Trading.** Materials can be bought, so both players need `IsPaidItemTradingAllowed`. `EligibilityService` asks, and no answer counts as no.
- **Paid random items.** Nothing for sale is random. Extra quests are picked by the game, so the shop names them before the purchase.
- **Content sharing.** Players share no text, pictures or sound. Bunkers and blueprints are made of our pieces.
