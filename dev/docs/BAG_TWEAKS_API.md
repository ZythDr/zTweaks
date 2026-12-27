# Bag Tweaks compatibility API v1

Bag Tweaks exposes a small adapter API for standalone bag compatibility addons. The API translates a bag addon's current-character inventory and widgets into Bag Tweaks; item use, deletion, selling, protections, and final slot validation remain in zTweaks.

The API is available as both `ZTweaksBagTweaksAPI` and `ns.BagTweaksAPI` to zTweaks addon files. Compatibility addons should declare zTweaks as an optional dependency and register after `ADDON_LOADED` reports `zTweaks` (or register immediately if the global already exists).

## Register an integration

```lua
local ok, reason = ZTweaksBagTweaksAPI.RegisterIntegration({
    id = 'examplebags',             -- letters, numbers, underscore, hyphen
    label = 'Example Bags',
    apiVersion = ZTweaksBagTweaksAPI.version,

    isActive = function() end,
    getInventory = function() end,
    getBagFrame = function() end,
    getItemButtonLocation = function(button) end,
    forEachItemButton = function(callback) end,
    attachUtilityButtons = function(container, bagTweaksAPI) end,
    requestItemButtonsRefresh = function() end,
    subscribe = function(callback) end,
    unsubscribe = function(callback) end,

    -- Optional:
    getCategories = function(item) end,
    getCategoryNames = function() end,
})
```

Required callbacks:

- `isActive()` is true only while this is the bag interface in use.
- `getInventory()` returns `{ isLive = true, items = {...} }` for the logged-in character's carried inventory only. Each item must include numeric `bag`, `slot`, and `itemID`. `count`, `link`, quality, and other metadata may be supplied when already cached. Do not return bank, guild, offline-character, or speculative data.
- `getBagFrame()` returns the bag frame used by the integration, or nil if the integration has no single root.
- `getItemButtonLocation(button)` returns `bagID, slotID` for a visible item button.
- `forEachItemButton(callback)` calls the callback for visible/recycled item buttons that can show markers or manual controls.
- `attachUtilityButtons(container, api)` places the shared Open Lootables and Delete Cheapest Item button container and returns true when attached. Plugins should return false when they cannot attach it.
- `requestItemButtonsRefresh()` asks the bag addon to repaint item widgets after a Bag Tweaks rule changes.
- `subscribe(callback)` and `unsubscribe(callback)` manage current-character inventory change notifications. Call `callback()` after relevant inventory changes; do not run periodic scans.

Optional `getCategories(item)` returns either an array of category names or a set such as `{ Consumables = true }`. If provided, its result must be complete for the item or Bag Tweaks treats missing category data as unknown and blocks sale/deletion. `getCategoryNames()` may return all supported names so the options page can display category protection checkboxes without scanning the inventory.

Registration requires the exact API version. Use `CheckCompatibility(version)` before registration if the plugin needs to support multiple versions. If integration activation changes after registration, call `IntegrationChanged()`. The integration selector will expose registered entries as `plugin:<id>`; Automatic mode selects a plugin only when its `isActive()` says that interface is in use.

## Shared operations and rule notifications

Compatibility code can query or update zTweaks rules without performing item actions itself:

- `ClassifyItem(bagID, slotID)` returns a classification record with the live entry plus selling/deletion eligibility and reasons, including `markedForDeletion` and `blacklisted`.
- `ToggleManualItem(bagID, slotID, mode)` cycles selling/exemption marks; `mode = 'protect'` toggles explicit protection, and `mode = 'delete'` toggles a manual vendor-deletion mark when that feature is enabled and the item passes its safeguards.
- `ToggleItemBlacklist(bagID, slotID)` toggles a per-character blacklist entry keyed by item ID. Blacklisted IDs are ignored by Auto Sell, Delete Cheapest Item, and manually marked vendor deletion.
- `IsItemBlacklisted(bagID, slotID)` reports whether the live item's ID is blacklisted for this character.
- `SetItemProtected(bagID, slotID, protected)` changes explicit protection.
- `ShouldShowSellingIndicator(bagID, slotID)` returns whether and what marker should appear (`sell`, `protected`, or `delete`).
- `SetCategoryProtected(category, 'selling'|'deletion', protected)` and `IsCategoryProtected(...)` access per-character category protection.
- `RequestItemRefresh()` requests the normal rule and widget refresh.
- `OnRulesChanged(callback)` subscribes to rule/mark changes and returns an unsubscribe function.
- `GetDiagnostics()` reports the active integration, provider, live-data status, category availability, and dry-run mode.
- `GetUtilityButtonContainer()` returns the shared frame. `AttachUtilityButtons(parent, point, relativePoint, x, y)` is a small helper for attaching it.

All item operations are revalidated by Bag Tweaks immediately before use. A plugin must not sell, open, delete, move, or split items on Bag Tweaks' behalf. Generic mode is deliberately not a full provider and cannot enable Auto Sell, manual markers, or category data.

When **Delete manually marked items when visiting a vendor** is enabled, manual deletion marks are considered on `MERCHANT_SHOW`. Bag Tweaks can show one confirmation for the marked stacks and rechecks every live slot, item identity, stack quantity, lock state, manual protection, blacklist status, and vendor value before deleting. Any manually marked item with no positive vendor price can qualify, including quest or profession items; items with a positive vendor price should be handled by Auto Sell instead. Dry-run mode only reports candidates.

Delete Cheapest Item can also select these destruction marks outside a vendor visit. With **Prioritize marked items** enabled, it checks destruction marks first, then eligible Auto Sell stacks by total vendor value, then the regular cheapest eligible stack. Each click confirms one stack, and the module rechecks its priority and eligibility before deleting.

With modifier-click item marks enabled, the configured modifier + right-click sets or clears sale/deletion rules. The same modifier + middle-click toggles the item's ID blacklist and prints a short chat confirmation. Attempting to mark a blacklisted, locked, or explicitly protected item for sale/deletion prints the reason and leaves it unchanged.

## Minimal adapter example

See [`dev/examples/BagTweaksCompatibility/`](../examples/BagTweaksCompatibility/) for a small template. Its `ExampleBags.API` calls are the only bag-addon-specific portion and are expected to be translated to the target addon's public API.
