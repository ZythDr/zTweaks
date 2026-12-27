# Developer Testing

## Automated checks

Run the Lua checks from the addon directory with `lua dev/tests/run.lua .`.
LuaJIT is also supported. The suite exercises the module logic and UI API
boundaries with mocked game frames. It cannot verify in-game artwork, secure UI
behavior, taint, or WoW Forever-specific client behavior.

Run the radial texture checks with `python3 dev/tests/test_radial_masks.py` and
`python3 dev/tests/test_radial_satin.py`. Regenerate radial status bar textures
with `python3 dev/tools/generate_radial_status_masks.py`.

Run `lua dev/tests/world_map_pings.lua` for local protocol and module checks.
The harness covers a 40-sender burst and the 120-record limit using synthetic
data and a local send spy.

## In-game checks

Check the modules that interact with Blizzard UI in WoW Forever after `/reload`.

- **Edit Mode Tweaks:** confirm Ctrl+R still toggles the native FPS counter,
  move it in Edit Mode, and check the fade controls out of combat and in combat.
  With fading enabled, verify action buttons still show tooltips, accept left
  and right clicks, activate spells, and drag while unlocked. Repeat while
  entering and leaving combat and Edit Mode, then disable fading.
- **Vendor List:** check large inventories, limited stock, stack purchases,
  alternate currencies, recipe vendors, class-restricted items, buyback, both
  row layouts, and filters. Check selected recipe priority with both windows
  open, then change recipes and close the profession window. Track recipes
  from two professions and check how tracked reagents are ordered after closing
  the profession window. Try all priority toggles and check gold and teal
  tints, favorite clicks, filtering, and Buyback. With each reordering preset,
  select recipes that promote several reagents at once and switch between
  recipes so items move in both directions. Confirm displaced rows slide by
  their actual distance, unchanged rows stay still, and highlight-only updates
  still animate when reagent sorting is off. Try Off, then interrupt an active
  animation by scrolling, searching, changing tabs, changing row height,
  refreshing stock, closing the merchant, and disabling the module. Check that
  favorite, item-link, quantity, and purchase clicks never act on a different
  item during movement.
- **Crafting vendor reagent indicators:** select a recipe with a known vendor
  reagent, then open a merchant that stocks it while the profession window
  is visible. Click the glowing bag, combine it with a vendor filter, and
  check Buyback, sold-out stock, recipe changes, and module toggles. Check a
  reagent with a recipe bookmark at the same time. Toggle CraftProfit reagent
  prices and compare placement next to short and long coin strings, below-name
  prices, and a multi-column layout.
- **Loot Rolls:** try Need, Greed, Pass, and eligible Disenchant rolls. Accept
  and decline a bind-on-pickup prompt, check multiple copies of an item, group
  counts and tooltips, expiry, reload during a roll, and disabling the module
  with a roll active. Disable LootPop's Need / Greed bars while checking zTweaks.
- **Addon Compartment:** check the native menu, click and tooltip behavior,
  late addon registration, minimap button visibility, and taint.
- **Cooldown Manager Bars:** check growth direction, bar changes during combat,
  protected-frame deferral, and restoration when the module is disabled.
- **Minimap Status Bars:** check all visual styles, thicknesses, UI scales,
  progress endpoints, the minimap border, nearby controls, and coordinate
  placement. For Modern Satin, watch XP and reputation gains, compare the arcs
  near the top at high progress, and inspect the bottom seam with both bars and
  with only one visible. Switch minimap scale and bar thickness; check the LFG
  eye, zoom buttons, and day/night indicator. Switch to Classic Glow and toggle
  the bars off and on to check animation and coordinate reset.

Forever's Addon Compartment uses an undocumented internal filtering table.
Check for native menu count updates, click and tooltip fidelity, late addon
registration, combat restrictions, and taint. The local Lua tests do not cover
this behavior.

Loot Rolls is off by default. Use `/zt loot` to enable it. `/zt loot test`
shows a short preview, while Edit Mode Test mode runs looping preview rolls.
`/zt loot clear` removes the short preview. Loot Feed has equivalent `/zt feed`
and `/zt feed test` controls.

### WorldMap Pins

Run `lua dev/tests/world_map_pings.lua .` for the native API and two-peer
simulation. Use two Forever clients on the same updated build for live checks.

1. With both characters in the same party, enable **Broadcast map pins** on
   the sender using the circular map button. Verify that `/zt pins` reflects
   the setting. Place a pin with Ctrl-click, then with Blizzard's Map Pin
   button. Verify that the recipient gets a native clickable link and that
   there is no outgoing message in group chat. Repeat in a raid and instance
   group.
2. With the recipient's map closed, open, minimized and maximized, receive a
   pin in manual and automatic acceptance modes. Check artwork, zoom, map
   dimensions, quest log layout and tracking. Clicking a chat link should
   behave like clicking a native pin link from another source.
3. Enable broadcasting and automatic acceptance on both clients. Verify
   that a received pin is applied once and can be replaced by the next one.
   Manually place a pin or accept a native chat link and verify that it is
   protected by default. Turn protection off and confirm replacement. Try
   an unsupported map and combat for the chat fallback.
4. Remove a pin, leave the group, close the map, disable the module and
   reload the UI. Verify that those actions do not send or clear other
   players' pins. Check that the recipient's existing pin is protected
   after a reload.
5. Assign **Share current map pin** and test with broadcast off, including
   ordinary map navigation and dragging. With chat closed and open, test
   the configured native chat-link modifier on a pin and check the edit
   box's channel.
6. Test the button stack with Questie and Leatrix Maps installed and without
   either addon. Compare the map dimensions and button spacing in both
   display sizes. Test the two atlas states, the tooltip and module
   disablement while the map is open.

### Bag Tweaks

Run the focused regression cases with `lua dev/tests/run.lua . 'Bag Tweaks dry run reports candidates without item actions'` and select another `Bag Tweaks ...` test name to run a specific case. The default dry-run mode is on; do not disable it until the dry-run classifications and protections look correct.

1. In Blizzard combined bags and separate bags, test Open Lootables with ordinary items, a clam, a locked slot, a stacked container, full inventory, combat, and a loot window already open. Confirm one click uses at most one eligible container.
2. Test Delete Cheapest Item with an empty slot and a full inventory. Review the item, stack count, vendor value, and slot in the confirmation. Change or move the candidate before accepting and confirm deletion aborts. Keep dry run on for the first pass.
3. With Baganator and Syndicator enabled, test both backpack layouts and a cached view of another character. Current-character operations should work from Syndicator's cache; viewing another character must suppress actionable buttons. With category data unavailable through public APIs, category controls should stay absent.
4. In Generic / Custom Frame mode, verify the utility frame tracks the selected frame and scale. Confirm status checks and unrelated bag updates do not enumerate inventory; scans happen only after clicking Open Lootables or Delete Cheapest Item.
5. In Auto Sell dry run, inspect each would-sell item and exclusion reason at a merchant. Then, only on a disposable test character with valuable items protected, test one poor stack at a time, manual selling/exemption/protection marks, buyback capacity, competing sellers, merchant close, and combat cancellation.
6. Confirm manual marks and category protections remain character-specific across the account/character settings scope switch. Check that no utility frame or runtime inventory events remain when all three features are disabled.

The local tests use mocked item APIs and verify dry-run guards, classification, providers, integration subscriptions, and idle event registration. They do not prove in-game `hasLoot` coverage, protected-action behavior, native click hooks, Baganator layouts, or actual merchant sale confirmation; verify those in Forever before using destructive mode.
