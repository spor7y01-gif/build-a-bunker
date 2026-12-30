# Publishing on Roblox

How to put the game on Roblox, first in private, then for players. Only the owner can do these steps. **Nothing has been published yet.**

Roblox's pages were read on 2026-12-30. Its rules and menus change, so check the linked page if something looks different.

## 1. Prepare your account

- [ ] The account is in good standing and at least 2 days old.
- [ ] Your age is checked, by a face scan or an ID. Roblox needs this from everyone who publishes.
- [ ] For players under 16 as well: verify the account (face scan under 18, ID from 18), and turn on 2-Step Verification.

Decide whether the game belongs to you or to a Roblox group. A group makes it easier to work with others. Decide before step 2, because the saves and
purchases belong to the published game.

## 2. Publish in private

1. In the project folder, run `lune run tests/run`, then `rojo build -o BuildABunker.rbxlx`. Use this file, not the test place.
2. Open it in Studio and choose **File > Publish**. New games can only be opened by you, people with edit access and testers you invite.
3. Fill in the name, description and genre from `RELEASE_MATERIALS.md`.
4. On the [Creator Dashboard](https://create.roblox.com/dashboard/creations), open the game and set the server size of the start place to **12**, because there are 12 plots.
5. Allow phone, tablet, computer and console. Leave VR off, because it was never tried.

Do not press anything that says Release or Public yet.

## 3. Set up saved data

1. For tests in Studio, turn on **File > Experience Settings > Security > Enable Studio Access to API Services**. Studio uses its own store, `PlayerDataStudio`, so it does not
   touch real players.
2. When a player asks Roblox to delete their data, we must delete it too. In the dashboard, open **Configurations > Data stores manager > RTBF Deletion** and press
   **Create Template** once for each row. Type `{UserId}` exactly like this:

| Type | Data store | Key pattern |
|---|---|---|
| Standard Key | `PlayerData` | `User_{UserId}` |
| Ordered Key | `Board_Depth` | `User_{UserId}` |
| Ordered Key | `Board_Survived` | `User_{UserId}` |
| Ordered Key | `Board_Structures` | `User_{UserId}` |
| Ordered Key | `Board_Earned` | `User_{UserId}` |
| Ordered Key | `Board_Experience` | `User_{UserId}` |
| Ordered Key | `Board_Stars` | `User_{UserId}` |
| Ordered Key | `Board_Rescues` | `User_{UserId}` |

   The scope is `global`. Roblox still sends a message for every request. Read them, and check that the data is gone within 30 days.
   [More about this](https://create.roblox.com/docs/cloud-services/data-stores/right-to-be-forgotten).

## 4. Add sounds, icons and purchases

1. Upload the sounds and pictures in `assets/audio` and `assets/images`, and enter their ids as `ASSET_PIPELINE.md` says.
2. If you want to sell anything on the first day, follow `MONETIZATION_SETUP.md`. You can also release without, and add it later.
3. Build and publish again.

## 5. Test in private

Go through the "By hand" part of `TEST_PROCEDURES.md`. In Studio, **File > Invite early testers** lets you invite up to 10 friends of a similar age. For 12 players, add
people under **Publish settings > Manage Audience > Manage access > Playtest**.

Then fill in `RELEASE_CHECKLIST.md`.

## 6. Answer the content questionnaire

Under **Publish settings > Content ratings**. Answer it yourself and truthfully. This is what the game contains, as a help:

| Question about | In the game |
|---|---|
| Violence | No fighting and no weapons. Disasters can knock a player out |
| Blood, gore | None |
| Fear | Sirens, storms and countdowns. No monsters and no jump scares |
| Gambling, paid random items | None. Everything for sale says what is in it |
| Language, alcohol, drugs, crude humor, romance | None |
| Digital purchases | Yes, once you put items on sale |
| Trading | Materials between players. Materials can also be bought, in the Emergency Supply Delivery |
| Players talking to each other | Yes, Roblox's own chat. The game itself has fixed sentences only |

Answer again whenever an update changes one of these.

## 7. Release

**Only when every box under "Must" in the checklist is ticked.**

Who can play depends on what you do:

| Players | What Roblox asks for |
|---|---|
| 16 and older | Steps 1 and 6. The first question of the questionnaire is enough |
| All ages | The whole questionnaire with a rating of Minimal, Mild or Moderate, a verified account with 2-Step Verification, and either Roblox Plus or Premium for 2 months in a row, or a refundable fee of 1,000 Robux |

Even then a new game starts with players of 16 and older. Roblox opens it to younger players after 100 different highly engaged players within 60 days and a safety review. For
a game that suits children, that means **the first weeks will be without most of its audience**. There is a faster review for 50,000 Robux. Do not count on it.

1. Choose a quiet day on which you have several hours to watch.
2. In Studio, choose **File > Publish > Continue**, answer, and press **Publish**.
3. Look at **Manage Audience**. To begin small, turn on **Friends** in the Public tab, and turn it off a few days later.
4. Join from a phone with an account that has never played.

## 8. The first hours

- Watch the error report and the server count on the dashboard, and join a server every now and then.
- Look for lines with `[SessionService]` in the log. They mean that saving has a problem.
- If saves are lost or purchases do not arrive, close the game first and look for the cause second: turn on **Friends** or withdraw it from the public.

## 9. Updates

1. Merge, run all tests, build, and try it in a **second, private game** made for tests. The ids of passes and products are different there.
2. Publish to the real game.
3. On the dashboard, open **Configurations > Server management**, choose **Restart only servers with outdated versions**, and give players a delay of 10 minutes or more.
   Always do this when the save format has changed.
4. To go back, use **Version History**. **Never go back to a version with an older save format**: it refuses to load newer saves. Repair forward instead.
5. Post the announcement from `RELEASE_MATERIALS.md`.

## Sources

[Publishing](https://create.roblox.com/docs/production/publishing/publish-games-and-places) ·
[Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select) ·
[Content ratings](https://create.roblox.com/docs/production/promotion/content-ratings) ·
[Updates](https://create.roblox.com/docs/projects/update-games) ·
[Consoles](https://create.roblox.com/docs/production/publishing/console-guidelines)
