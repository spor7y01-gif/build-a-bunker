# Release checklist

Tick a box only when somebody has seen it work. Numbers refer to `TEST_PROCEDURES.md`.

**State on 2026-12-30: not ready for release.** Everything on the list of features is implemented and passes its tests in Studio. Nothing was tried on Roblox itself, on
a phone, or with more than 3 people.

## Done

- [x] All phases implemented, 1 to 8
- [x] Lune tests, formatting, lint, type check and build pass
- [x] All Studio tests pass on the final code
- [x] Code reviewed for exploits, data loss and slow spots, and the critical finds fixed
- [x] No paid random items, no pay to survive
- [x] Nothing for sale without a real id, so nothing can be bought by accident

## Must, before anybody but testers comes in

- [ ] Published in private
- [ ] Saving and loading with Roblox's real data store (12)
- [ ] Server shutdown keeps everybody's save (21)
- [ ] Losing the connection keeps the save (20)
- [ ] The 8 templates for deleting player data are registered (`PUBLISHING_GUIDE.md`, 3)
- [ ] A real phone, on its side and upright (17)
- [ ] 30 frames per second on a slow phone, or a decision to live with less (19)
- [ ] A server with 8 to 12 people for 30 minutes, through 3 disasters
- [ ] Friends, invitations and leaderboards over all servers with real accounts (13)
- [ ] Trading between two real accounts (14)
- [ ] Every sound listened to, and the siren is not too loud
- [ ] Content questionnaire answered by the owner
- [ ] Icon, thumbnails and description uploaded
- [ ] At least three new players finished the tutorial without help (1)

## Must, before consoles are allowed

- [ ] Every page and action with a real gamepad (18)
- [ ] Readable from three meters, and nothing cut off at the edges
- [ ] Chat window hidden on consoles, as Roblox asks

## Must, before anything is on sale

- [ ] Every id entered, and names and texts match the dashboard
- [ ] Each item looked at in Studio with its real price
- [ ] One pass and one product bought for real, by the owner's decision
- [ ] Bought, left at once, and it was there exactly once (16)

## Should

- [ ] Rewards and disaster damage tuned after the first playtests
- [ ] The funnel and the custom events show up under Analytics
- [ ] A second, private game for trying updates
- [ ] Somebody answers players in the first week

## On the day

- [ ] The tag of the released commit is on GitHub
- [ ] Server size 12, devices as decided
- [ ] Known issues read again, and nothing under "must" is left
- [ ] Joined once from a phone with a new account
- [ ] **The owner has said yes to publishing**
