# Edit Mode mover visibility

Request: a compact checkbox list attached beside the top of the HUD Edit Mode
window, similar in purpose to WIM's separate list beneath it.

Implementation: `Modules/EditModeVisibility.lua` registers available custom
movers and stores unchecked keys in the current profile's `editModeVisibility`
module settings. A native-styled, single-column panel attaches at the top right,
falling back to the left when needed. All movers start checked. Registration is
explicit: FPS Counter, Battle.net Toast, Shard Transfer Alert and Loot Rolls.
Blizzard's own movers (including tracked bars) remain managed by Blizzard.

Visibility is limited to Edit Mode previews and selection handles. The real
FPS frame, notifications and loot-roll behavior retain their existing settings.
Hiding Loot Rolls removes its looping Edit Mode previews while preserving real
rolls and explicit slash-command previews. Rechecking recreates its previews.
Selection OnShow hooks prevent library refreshes from revealing unchecked movers.
No edits to Blizzard's settingsCheckButtons table or to WIM are made.

- [x] Inspect WIM panel ownership and existing zTweaks custom mover lifecycles.
- [x] Add failing visibility tests before implementation.
- [x] Add saved visibility registry and separate panel; wire all custom movers.
- [x] Verify reentry, late registration, library reshow and gameplay visibility.
- [x] Run existing suite and Lua syntax checks; document live verification.

Live check: reopen Edit Mode, toggle all available movers, reopen again to
confirm persistence, and confirm WIM and native toggles still work. Position
and visual fidelity of the attached panel require in-game review.
