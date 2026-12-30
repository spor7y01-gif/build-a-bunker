# Monetization

Nothing here is on sale. No products exist on the Creator Dashboard, and purchase code is planned for
Phase 7.

## Principles

1. Every structure, tool, layer and disaster is reachable without paying.
2. Players see exactly what they get before they buy.
3. No paid random rewards.
4. No pressure: no fake discounts, no countdowns on permanent items, no prompt during a disaster or
   after a death, and no prompt the player did not open.

## Catalog

The list lives in `src/shared/Config/ProductCatalog.luau`.

| Item | Type | What it gives |
|---|---|---|
| VIP | Game pass | Name tag, gold hard hat, VIP furniture |
| Extra Bunker Slot | Game pass | One more bunker save |
| Blueprint Kit | Game pass | Copy and paste rooms; structures still cost cash |
| Neon Tool Skins | Game pass | Appearance only |
| 30-Minute Sell Boost | Developer product | 25% more sale cash; the timer runs only while playing |

Furniture and seasonal cosmetic sets can be added later under the same principles.

## What we will not sell

- **Cash.** It would let players skip the game.
- **Better ore odds.** Roblox counts paid probability boosts, such as luck boosts, as
  [paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items), which
  need published odds and are restricted for some players.
- **Protection from disasters**, or repairs that only Robux can buy.
- **Loot boxes, spins, or keys and tickets for them.**

## Rules for the purchase code

- Use `MarketplaceService` only, and grant items only on the server.
- Handle developer product receipts in one place. Roblox now offers
  [`BindReceiptHandler`](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService)
  as the newer alternative to `ProcessReceipt`. Choose one when Phase 7 starts.
- Record the receipt's purchase id in the player's saved data together with the reward. Confirm the
  receipt only after that save succeeds. If the player has left or the save fails, leave it
  unprocessed so that Roblox sends it again.
- Never grant from `PromptProductPurchaseFinished`, which does not prove that a purchase succeeded.
- Show live prices from `MarketplaceService`. Do not write a price in code or art, because Roblox can
  show players different prices.
- Hide any item whose `robloxId` is 0.
- Check game pass ownership on join and again after a purchase in the session.

## Check before release

Roblox changes these rules, so read the current policy pages again before Phase 7, and test every item
with a second account.
