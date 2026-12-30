# Performance report

Measured on 2026-12-30 with the `Performance` test in `tests/studio`.

## In short

- On one desktop PC, a server with 3 players and 9 very large bunkers kept 60 frames per second, also during disasters.
- Loading a very large bunker stopped the server for about 0.3 s. That is fixed: the longest frame is now 20 to 73 ms.
- **No phone, console or slow PC was measured, and no server with 12 real players.** Nothing here shows that the game runs well on those.

## How it was measured

One PC ran Studio, the server and 3 clients at once. The other 9 plots were taken by stand-ins without a character. All 9 got the
heavy bunker: 2,940 cells dug and 600 structures, the most a bunker can have. Real players will rarely come near that.

Frames are held at 60 per second, or 16.7 ms each, so the typical figure cannot show how much time is left over. Memory includes Studio itself. In
this test all parts reached every client, so it does not show what streaming saves on a phone.

To repeat it, build `test.project.json`, open the place, and run in the command bar:

```
print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Performance"))
```

## Results after the fix, two runs

| Measure | Run 1 | Run 2 |
|---|---|---|
| Server with 9 heavy bunkers: typical / 99% under / longest frame | 16.9 / 18.9 / 20.9 ms | 16.9 / 19.1 / 25.8 ms |
| Client beside them, 110,282 parts | 17.0 / 18.6 / 19.1 ms | 16.9 / 19.1 / 33.0 ms |
| Client inside a heavy bunker | 16.9 / 19.0 / 23.8 ms | 16.9 / 19.0 / 20.9 ms |
| Client at the gate of a new bunker, 1,538 parts | 16.9 / 19.0 / 19.7 ms | 16.9 / 18.6 / 19.0 ms |
| Server in Earthquake, Flash Flood, Thunderstorm: longest frame | 18.9, 19.1, 19.8 ms | 19.1, 19.4, 19.0 ms |
| Client outside in the same three: longest frame | 20.3, 19.0, 18.5 ms | 19.5, 19.0, 19.1 ms |
| Working out what a bunker can do: average / most | 0.9 / 8.1 ms | 0.9 / 8.0 ms |
| Writing a bunker back for a save: average / most | 2.0 / 2.4 ms | 2.5 / 3.7 ms |
| Longest server frame while the first 3 players join | 156 ms | 148 ms |
| Memory of the server / of a client, with Studio | 2,416 / 2,432 MB | 2,431 / 2,450 MB |

Blizzard and Meteor Shower were not measured. The test also prints a time for the showcase. It means nothing here, because stand-ins are never shown there.

## The long frame while a bunker loads

A finished bunker of about 12,000 parts was put into the world in one go. Now it is in the world from the start, and fills up over many frames.

| Loading 9 heavy bunkers, 18 loads in two runs | Before | After |
|---|---|---|
| Longest frame | 248 to 363 ms | 20 to 73 ms |
| Loads with a frame over the 50 ms target | 18 of 18 | 7 of 18, all after five or more heavy bunkers stood |
| Time for one bunker | 1.1 to 1.2 s | 2.0 to 2.4 s |

Loading takes a second longer, but only the player who joins waits. Two other long frames were gone after the fix as well: 124 to 127 ms soon after loading,
and 63 to 65 ms at a Flash Flood. A connection is likely but was not proven.

## Also improved, by reading the code

The water effect searched the whole world twice a second for every empty plot. It now looks in one folder. The gain was not measured on its own.

## Still open

| What | Why it matters | Next step |
|---|---|---|
| Low-end phone, target 30 frames per second | The most likely problem at release | Play 20 minutes on one, see `TEST_PROCEDURES.md`, 19 |
| 12 real players | Movement and network traffic of 12 people were not tried | Invite testers to the private game |
| About 150 ms as the first players join | Happens once, when a server is new | Look at it if testers notice it |
| Interface, digging and build previews on a slow device | They run every frame while open | Record with Roblox's MicroProfiler on that device |

If phones struggle, try these first, in this order: fewer particles at once, fewer ore pieces on rock faces, and a lower limit of structures.
