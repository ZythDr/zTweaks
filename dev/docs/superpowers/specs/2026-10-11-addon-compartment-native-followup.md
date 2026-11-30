# Native Addon Compartment follow-up (experimental)

**Goal:** Make zTweaks look and behave like the original Blizzard UI, not an addon-made imitation.

## Implementation

- Removed the extra zTweaks cogwheel button and its custom popup. The actual `AddonCompartmentFrame` counter and Blizzard-rendered menu remain visible.
- Captures and preserves the original `registeredAddons` entries, including their native callbacks, and builds an ordered, filtered projection from the zTweaks Included list.
- Adds usable non-native LDB/minimap shortcuts to that same Blizzard list using Blizzard-compatible `text` / `icon` / `func` descriptors.
- Original Blizzard menu entries retain their original table identities and callbacks. The existing Blizzard renderer supplies row highlighting, graphics, click behavior and button counter.
- Conservative identity-based matching merges unambiguous Blizzard/LDB/minimap duplicates without losing their source records. Explicit manual merge overrides still work.
- Introduced dark list backdrops into zTweaks options, while keeping native scrolling and selection.
- Automatic button hiding is restricted to LibDBIcon sources (plus user-approved manual frames), not every clickable child of the minimap. This protects the default minimap clock and similar controls.
- Hooks late Blizzard registration and handles combat deferral. Disabling restores the original native entry order and any zTweaks-hidden buttons.

## Caveat / risk

`AddonCompartmentFrame.registeredAddons` is an internal Blizzard table, not a publicly supported filtering API. Mutating it may be incompatible with future Forever builds or provoke Blizzard secure UI taint. No Forever binary is available in the local test harness. The code uses `UpdateDisplay` under `pcall` and attempts rollback to unfiltered entries on failure; always verify in game. No `OnUpdate` scans are introduced.

## In-game tests

1. `/reload` with zTweaks enabled. Expect only the original numbered Blizzard compartment button; no extra gear.
2. Open the original compartment. Expect Blizzard's exact native border, menu highlights, tooltips, and clickable official entries.
3. Move AtlasLoot/another official entry from Included to Available. Expect the counter and dropdown to update. Move back and verify the original click action.
4. Import a LibDBIcon launcher and verify left/right-click callbacks and tooltips. Enable Hide imported minimap buttons, ensuring its original icon hides and the entry remains functional.
5. Confirm built-in minimap clock remains visible when Hide imported minimap buttons is enabled.
6. Disable Addon Compartment module. Expect Blizzard's original entry list and visibility to be restored without reload.
7. Test adding a load-on-demand addon and changing settings during combat. Check for taint/errors.

If a Blizzard client update prevents native registry manipulation, prefer restoring the default compartment unchanged to drawing a lookalike.
