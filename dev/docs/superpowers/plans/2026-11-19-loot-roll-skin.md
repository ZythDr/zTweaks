# Compact Blizzard loot-roll skin

Apply the user's references 2–4 to the existing horizontal roll frames.
Use Blizzard's own GroupLootFrame LootToast background/border UVs, native
item-quality icon border, native roll button atlases where available, and
UI-Character-Skills-Bar timer. Slice the neutral outer border to preserve
corners as width changes; use a separate inset name well so the original
277x67 layout is not stretched across the compact row. Target height: 42 px,
with a 28 px icon, 22 px horizontal buttons and a 6 px recessed timer.

Retain all roll handling, tooltips, counts, growth and Edit Mode settings.
No new customization or generated media. Fall back to the existing native
button texture paths when modern atlases are unavailable on Forever.

- [x] Implement compact, separately sized artwork in Modules/LootRolls.lua.
- [x] Update README to describe the new skin.
- [x] Run existing behavior tests and syntax checks; check width geometry at
      280, 320 and 600 px. Actual art fidelity requires the live client.

Reference: Blizzard GroupLootFrame.xml and GroupLootFrame.lua, mirrored at
https://github.com/Gethe/wow-ui-source/tree/live/Interface/AddOns/Blizzard_UIPanels_Game/Mainline
The CurseForge mover describes preserving the game's original appearance;
no code or assets from that addon are used.

Validation: 97 behavior tests pass; Lua syntax passes. The name well has
118, 158 and 438 px at configured widths 280, 320 and 600 px, respectively.
The icon ends 2 px above the timer well. Outer border corners retain 12 px
size. Native texture rendering and subjective similarity require in-game review.
