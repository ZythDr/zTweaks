# Developer Testing

## Automated checks

Run the Lua checks from the addon directory with `lua dev/tests/run.lua .`.
LuaJIT is also supported. The suite exercises the module logic and UI API
boundaries with mocked game frames. It cannot verify in-game artwork, secure UI
behavior, taint, or WoW Forever-specific client behavior.

Run the radial texture checks with `python3 dev/tests/test_radial_masks.py` and
`python3 dev/tests/test_radial_satin.py`. Regenerate radial status bar textures
with `python3 dev/tools/generate_radial_status_masks.py`.

## In-game checks

Check the modules that interact with Blizzard UI in WoW Forever after `/reload`.

- **Edit Mode Tweaks:** confirm Ctrl+R still toggles the native FPS counter,
  move it in Edit Mode, and check the fade controls out of combat and in combat.
- **Vendor List:** check large inventories, limited stock, stack purchases,
  alternate currencies, recipe vendors, class-restricted items, buyback, both
  row layouts, and filters.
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
