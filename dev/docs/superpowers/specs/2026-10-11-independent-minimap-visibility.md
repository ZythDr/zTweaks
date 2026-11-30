# Compartment membership and minimap visibility: independent preferences

The two-list GUI controls **compartment membership only**. Moving a record into
**Not in compartment** does not show its original minimap button. Original button
visibility is configured separately for any discovered source with an actual button.

| In compartment | Original minimap button visible | Result |
| --- | --- | --- |
| yes | yes | Both |
| yes | no | Compartment only |
| no | yes | Minimap only |
| no | no | Neither shortcut |

## Data model

- `entryPrefs[sourceId].included`: true/false/nil (default per source).
- `entryPrefs[sourceId].minimapButtonVisible`: true = show, false = hide,
  nil = follow module-level `hideOriginalButtons` default.
- Legacy `keepMinimapButton` and `keepVisible` true values are honored until
  replaced or reset through the new control.
- Entry merging uses an explicit target-record visibility override first, then
  source-level overrides, then legacy keep-visible, then global default.
- For any recognized unprotected, hide-eligible button, the visibility manager
  honors the above independently of `record.included` and action usability.
- A button currently owned by another addon or not safely identified will not
  be force-hidden. Protected Blizzard UI/clock are excluded.
- The **Show original minimap button** checkbox writes explicit true/false.
  The adjacent **Default** button removes the explicit override.

## Performance and testing

- Discovery remains event-driven with one-shot startup and refresh passes.
- A bounded `EnumerateFrames` candidate pass now also recognizes named addon
  minimap buttons anchored near the minimap but parented to UIParent.
  Global enumeration is used at startup, an addon-load change, the final
  startup settling pass, and explicit manual refresh, not on every hover.
- Existing `OnShow` hooks rehide managed addon buttons after later `Show()`
  calls. There is no permanent `OnUpdate` loop.
- Local regression tests validate the four visibility combinations, global
  defaults versus per-entry overrides, legacy preference reset, native clock
  protection, and detached minimap-button discovery.

## In-game validation

1. Include an imported minimap entry. Confirm it appears in Blizzard's native
   menu and its original button is hidden when the global hide option is on.
2. Move it to Not in compartment. Confirm **both** shortcuts are now hidden.
3. Select the same entry, check Show original minimap button. Confirm the icon
   returns but the native menu entry remains excluded.
4. Move it back to Included. Confirm both menu and original icon are visible.
5. Uncheck Show original minimap button. Confirm menu remains, original icon
   hides. Press Default to follow the global setting again.
6. Toggle global hide off; verify explicit per-entry overrides still win.
7. Ensure Blizzard's built-in clock remains intact. Compare Leatrix Plus on/off.
