# Setting up purchases

How to create each game pass and developer product and connect it to the game. Only the owner of the game can do this. Nothing is on sale
until you do, and you can do it one item at a time.

Roblox moves its menus now and then. If a name differs, look for the closest one, or see Roblox's pages on
[passes](https://create.roblox.com/docs/production/monetization/passes) and
[developer products](https://create.roblox.com/docs/production/monetization/developer-products).

## Before you start

1. The game has to exist on Roblox. In Studio, open the built place and choose **File > Publish**. Keep it **private**. `PUBLISHING_GUIDE.md` has the details.
2. Read Roblox's current rules on [paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items) and
   answer the questionnaire about the game's content.
3. Have a square picture for each item, at most 512 by 512 pixels, as jpg, png or bmp. Roblox shows it in a circle, so keep the corners
   empty. A screenshot of the item in the shop is enough to begin with.

## Create a game pass

1. Open the [Creator Dashboard](https://create.roblox.com/dashboard/creations) and select the game.
2. Go to **Monetization > Passes** and press **Create a Pass**.
3. Upload the picture, and copy the name and description from the table below.
4. Create it, open it, go to **Sales**, turn on **Item for Sale**, and set a price.
5. Back in the list, open the **⋯** menu on the pass and choose **Copy Asset ID**.

| Key in the project | Name | Description |
|---|---|---|
| `Vip` | VIP | VIP tag, gold hard hat and the Retro Atomic collection of 7 pieces. Looks only. |
| `AdvancedBuilder` | Advanced Builder | Undo 80 steps for 15 minutes, 6 extra paint colors and the Military collection of 7 pieces. |
| `GoldenTools` | Golden Tool Collection | A golden look for every tool you own. Looks only. |
| `LuxuryLiving` | Luxury Living | The Luxury Billionaire and Cozy Shelter collections, 7 pieces each. Looks only. |
| `BunkerSlot` | Additional Bunker Save Slot | A second saved bunker. Cash, level, tools and materials are shared. |
| `BunkerArchitect` | Bunker Architect | Save 3 rooms of 5 by 5 blocks and build them again at normal cost. Includes the Futuristic collection of 7 pieces. |
| `RobotAssistant` | Robot Assistant | A robot that follows you and fetches what you dig from twice as far away. |
| `FounderPack` | Founder Pack | Founder tag and the Steampunk collection of 7 pieces. Looks only. |

## Create a developer product

1. In the same game, go to **Monetization > Developer Products** and press **Create a Developer Product**.
2. Upload the picture, copy the name and description, and set a price.
3. Create it, then use **⋯ > Copy Asset ID** in the list.

| Key in the project | Name | Description |
|---|---|---|
| `CashSmall` | Pocket Money | $250 in-game cash. |
| `CashMedium` | Cash Box | $750 in-game cash. |
| `CashLarge` | Cash Safe | $2,000 in-game cash. |
| `EmergencySupplies` | Emergency Supply Delivery | 8 Wood, 8 Stone, 8 Scrap, 4 Metal and 4 Supplies. |
| `DigBoost` | Digging Boost | Dig 25% faster for 30 minutes of play. |
| `ResourceBoost` | Resource Boost | Every 4th piece you pick up counts twice, for 30 minutes of play. |
| `ServerBoost` | Server-Wide Resource Boost | Every 4th piece anyone in your server picks up counts twice, for 15 minutes. |
| `RepairKit` | Repair Kit | Repairs everything in your bunker once. Cannot be used during a disaster. |
| `ExtraQuests` | Additional Daily Quests | Three more daily quests, which stay until you finish them. |

You choose the prices. The game reads them from Roblox, so changing one later needs no change here.

## Connect the ids

1. Open `src/shared/Config/MonetizationConfig.luau`.
2. Find the entry with the same `key` and replace its `robloxId = 0` with the number you copied, without quotes:

   ```lua
   key = "Vip",
   kind = "GamePass",
   robloxId = 1234567, -- Your number, not this one.
   ```

3. Do not change any `key`. Leave 0 for everything you have not created: the shop then says "Not on sale".
4. Run `lune run tests/run`. It fails if two offers share an id.
5. Build, open the place and publish it again, still private.

If you change what an item gives, change its texts in the same file and on the dashboard too.

## Test it

**Without Robux, at any time.** In Studio, select ServerStorage, add an attribute `MockPurchases` of type boolean, and turn it on. Press Play and
open Menu > Premium shop. Everything says Test and is delivered by the real code. Remove the attribute afterwards.

**With the real ids, in Studio.** Roblox does not charge for purchases made while testing in Studio. Check that the window shows the right
name and price for each item. Saving needs **File > Experience Settings > Security > Enable Studio Access to API Services**.

**On Roblox, before release.** With the private game and a second account that has some Robux:

1. Buy one pass. It should say Owned within a few seconds, and still after rejoining.
2. Buy one product. It should arrive once, and be there after rejoining.
3. Buy one product and leave at once. After rejoining it should be there, once.

This last test costs real Robux, so nobody has done it, and only you can decide to.

## If something is wrong

| What you see | Likely reason |
|---|---|
| Not on sale | The id is still 0, the build is old, or the item is not for sale on the dashboard |
| No price | Roblox did not answer, or the id is of the other kind: a pass id in a product, or the reverse |
| On its way, for a long time | Saving fails. The server log has the reason. The purchase is not lost |
| `product … is not in MonetizationConfig` in the log | A product was bought whose id is missing here. Add it, and Roblox sends the receipt again |
| A pass bought on the website is missing | It can take a few minutes |
