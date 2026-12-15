# Vendor List internal interface

Consumers use `ns.modules.vendorList` with numeric item IDs.

| Method | Result |
| --- | --- |
| `IsKnownVendorItem(itemID)` | Boolean. A true result means the item has been offered by a merchant. A false result means its vendor source is unknown. |
| `GetCurrentVendorItem(itemID)` | A fresh table with `name`, `inStock`, `merchantIndex` and `entryCount`, or nil when the current merchant inventory has no offer for that item. |
| `IsMerchantListAvailable()` | True while the normal Vendor List purchase tab and search field are visible. |
| `SearchForItem(itemID)` | Uses the existing localized name search. Returns true if any row with that ID is visible, or false and a reason. The search leaves all checkbox filters in place. |

`inStock` is true if any offer has stock, including unlimited stock. It is
false when every offer is sold out and nil when stock data is incomplete and no
offer is confirmed in stock. Stock describes the vendor's quantity. Character
eligibility, currency and affordability are handled by the normal merchant UI.
`merchantIndex` is the first stocked merchant slot when one exists, otherwise
the first matching slot. It is a merchant slot index, independent of scrolling
and filtering. `name` can be nil while the client loads item data.

Search can return `unavailable` (the purchase tab is closed, disabled or on
Buyback), `not-offered` (the merchant inventory has no matching ID),
`item-data-pending` (the name is unavailable), or `filtered` (the search text
was applied and the requested ID is hidden by the active filters).
Search leaves sorting preferences and active filters in place.

## Recipe priorities

Vendor List matches item IDs from the recipe's direct required reagent slots.
Selected recipe priority reads the active profession schematic via
`Crafting:GetSelectedVendorRecipe()` and listens for
`zTweaks.Crafting.SelectedRecipeChanged`. Tracked recipe priority reads both
native tracking lists with `C_TradeSkillUI.GetRecipesTracked(isRecraft)` and reacts to
`TRACKED_RECIPE_UPDATE` and profession data events. Successful tracked
schematics are cached for the session, so they can be used after the profession
window closes. The tracked priority tooltip reports missing schematic data.
Vendor List retries that data on relevant events.

The display order is a stable partition of visible entries. Favorites lead,
followed by tracked reagents, selected reagents and ordinary items. Each
priority is a saved Vendor List preference. The merchant inventory and
original slot indices are retained for item lookup and purchasing.

## Notifications

```lua
local vendorList = ns.modules.vendorList
EventRegistry:RegisterCallback('zTweaks.VendorList.Updated', function(owner, reason)
    owner:RefreshVendorIndicators(vendorList)
end, consumer)
```

`inventory` fires after the merchant inventory or selected tab is refreshed.
This includes opening the merchant and re-collecting offers when delayed item
data arrives. `closed` fires after the merchant closes or Vendor List is
disabled with a merchant open. `availability` fires when the Vendor List
module is toggled while no merchant is active. `knowledge` fires when an
optional provider loads or CraftProfit signals a vendor update.
Use `EventRegistry:UnregisterCallback` with the same
event name and owner when the consumer no longer needs notifications.

## Data sources

Vendor List learns from the full sale inventory, including sold-out entries,
and saves item IDs as a set in the account-wide `zTweaksDB.knownVendorItems`.
The session inventory remains available on the Buyback tab and is released on
close or disable. Favorites continue to use `zTweaksCharDB.vendorFavorites`.

The lookup checks the current merchant and saved knowledge before querying the
optional providers. CraftProfit's `Vendor:GetPrice` reads its live learned
prices and seed data. Auctionator's `API.v1.GetVendorPriceByItemID` reads
merchant purchase prices it recorded for unlimited-stock offers with a coin price. Auctionator
provides no vendor-specific update callback in the inspected build, so queries
read its latest cache on demand. A positive purchase price supplies evidence
that a merchant has offered the item. Current stock always comes from the
current merchant. Each provider owns its data and loads independently.
