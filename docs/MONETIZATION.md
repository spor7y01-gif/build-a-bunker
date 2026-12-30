# Monetization

The purchase code is finished and tested with a pretend shop. **Nothing is on sale**, because no pass or product exists on the
Creator Dashboard yet and every id in `src/shared/Config/MonetizationConfig.luau` is 0. `MONETIZATION_SETUP.md` says how to
create them and connect their ids.

## Principles

1. Every tool, layer, machine and disaster is reachable without paying. What only money buys is looks, convenience and room.
2. Players see exactly what they get before they buy.
3. No paid random rewards.
4. No pressure: no fake discounts, no countdowns to an offer's end, no purchase during a disaster, and no purchase window that the
   player did not open themselves.

## Catalog

Game passes are bought once. Their collections have seven pieces each, which work and cost cash like plain ones.

| Pass | What it gives |
|---|---|
| VIP | VIP tag, gold hard hat, Retro Atomic collection |
| Advanced Builder | 80 undo steps instead of 20, for 15 minutes instead of 3, six more paints, Military collection |
| Golden Tool Collection | A golden look for every tool |
| Luxury Living | Luxury Billionaire and Cozy Shelter collections |
| Additional Bunker Save Slot | A second bunker. Cash, level, tools and materials are shared |
| Bunker Architect | Three blueprints of 5 by 5 blocks, Futuristic collection. Building one costs what its pieces cost |
| Robot Assistant | A robot that fetches loose pieces from twice as far away |
| Founder Pack | Founder tag, Steampunk collection |

Developer products can be bought again.

| Product | What it gives |
|---|---|
| Pocket Money, Cash Box, Cash Safe | $250, $750 or $2,000 |
| Emergency Supply Delivery | 8 Wood, 8 Stone, 8 Scrap, 4 Metal, 4 Supplies |
| Digging Boost | 25% faster digging for 30 minutes of play |
| Resource Boost | Every 4th piece picked up counts twice, for 30 minutes of play |
| Server-Wide Resource Boost | The same for everyone in the server, for 15 minutes |
| Repair Kit | Repairs everything in the bunker once, but not during a disaster |
| Additional Daily Quests | Three more quests, which stay until they are done. At most three can wait |

Cash bundles and resource boosts were ruled out in the first version of this document. The Phase 7 request asks for them, so they
are here and kept small. Tools and bunker tiers still need their level and depth.

## What we will not sell

- **Better odds.** Roblox counts paid luck as
  [paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items), which need published odds and are
  restricted for some players. That is why the resource boost has no chance in it: it is always the 4th piece, and what is found
  stays the same. Read that page again before release and answer the questionnaire about the game yourself.
- **Protection from disasters**, or repairs that only Robux can buy. The Repair Wrench and cash repairs stay.
- **Loot boxes, spins, or keys and tickets for them.**

## How a purchase works

- **Passes.** `EntitlementService` asks Roblox who owns what: on joining, after a purchase, and every five minutes. A closed purchase
  window is only a reason to ask again. Passes are never saved, because a free trial can end. If one ends, its pieces stay where
  they stand, no new ones can be built, and a second bunker waits in the save.
- **Products.** `PurchaseService` sets the game's only `ProcessReceipt`. `Receipts` puts the reward and the purchase id into the
  player's data in one step, saves, and confirms only when the save worked. A repeated receipt finds its id and gives nothing.

| What goes wrong | What happens |
|---|---|
| The same receipt comes twice, even at once | One reward, both confirmed |
| Saving fails | Not confirmed. The retry finds the id, saves and confirms |
| The player leaves before the save | Leaving saves reward and id together. The next visit confirms |
| The server crashes before any save | Neither was kept. The next visit gives the reward |
| The save could not be loaded | Nothing is given or confirmed, and the shop does not sell products |
| A product id that this version does not know | Never confirmed, and a warning in the log |

- **Prices** are read live, because Roblox can show players different ones. There is no price in the project.
- **The shop** offers nothing that has the id 0, is marked `comingSoon`, is already owned, or would go over four hours of a boost. It is
  closed during the warning and the disaster.
- Roblox now also has `BindReceiptHandler`, which would replace `ProcessReceipt`. The request names `ProcessReceipt`, and only
  `Marketplace.bindReceipts` would change. Never use both.

## Adding something

- **A pass or product:** an entry in `MonetizationConfig`. A new kind of reward also needs a giver in `PurchaseService`.
- **A collection:** an entry in `CosmeticCatalog`, its colors in `AssetStyles`, and a pass that grants it. Everything else follows.
- **A look:** an entry in `LookCatalog` and a pass that grants it.
- **A new kind of reward:** call `PurchaseService.setReward(...)` in an `Init`, as `QuestService` does. The giver gets the player and the reward,
  writes to their data, and must not yield.

## Trying it without Robux

In Studio, set the attribute `MockPurchases` on ServerStorage to true (a boolean) before pressing Play. Every offer then says Test and is
delivered through the same code as a real receipt. It does nothing outside Studio, whatever the attribute says.
