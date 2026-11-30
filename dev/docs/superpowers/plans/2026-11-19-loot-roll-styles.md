# Three loot roll styles

Implement the user's four screenshot references as two new alternatives to the
current default. Style 1 (Blizzard) preserves the current 50 px row, assets and
padding. Style 2 (Compact) uses a short row with a quality-colored countdown
behind the controls, buttons beside the icon, name to the right, and a native
bronze border around the row. Style 3 (Minimal) removes the panel and name-well
art, keeps the cropped icon, puts name/BoP/buttons above a full-width timer
extending from the icon to the right edge, and frames just that timer in bronze.
Use native Forever bronze artwork rather than copying other addons' media.

Reuse one pool and one timer per active roll. Apply layout and textures on
creation/settings changes, not on every timer tick. Keep real roll IDs, choices,
countdown progress, eligibility, item tooltips and BoP confirmation intact.
Preserve looping Edit Mode previews, mover visibility, growth and saved positions.
Add a persistent style selector in native options and the Edit Mode popup.

- [x] Add failing tests covering live style changes and persistence.
- [x] Implement style application, per-style heights and native bronze border.
- [x] Wire settings selectors; maintain previews during disabled style changes.
- [x] Verify behavior suite, Lua syntax, layout widths, and document live checks.

References supplied by user:
https://www.wowace.com/projects/xloot-group
https://www.curseforge.com/wow/addons/lootui
https://github.com/tukui-org/ElvUI

Validation: 106 tests pass, including live style changes, disabled previews,
Edit Mode stacking and returning to the default style. Lua syntax, whitespace
and manifest checks pass. Native art and bronze border rendering still need
in-game review. Existing roll logic and OnUpdate cadence are unchanged.
