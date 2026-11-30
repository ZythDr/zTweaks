# Loot Rolls implementation plan

Goal: implement the user's recovered request for LootPop-style roll frames,
`/zt`, and `/zt loot test` in the live zTweaks addon.

Design: a self-contained, opt-in `lootRolls` module, using LootPop's compact
layout and Forever-compatible roll handling as reference. Preserve Blizzard
confirmation dialogs, item tooltips, modified clicks, eligibility reasons,
group-choice counts, reload recovery and fallback to native roll frames.
No dependency on LootPop; no loot feed, reminder or win-toast changes in this
first iteration. Prefer adapting the installed, working roll implementation
over introducing a new roll protocol. Broader visual redesign comes later,
as requested in the previous conversation.

Controls: enable toggle and test button in native settings; scale, width,
growth direction and settings shortcut in the Edit Mode overlay. Position
persists per Edit Mode layout. Module is off by default; test remains available
without taking over real rolls. If LootPop's roll replacement is enabled,
leave native ownership alone and explain the conflict.

Files: `Modules/LootRolls.lua` owns roll UI, lifecycle and Edit Mode;
`Options.lua` owns settings navigation and slash commands; the TOC loads the
module; `dev/tests/loot_rolls.lua` supplies boundary tests through the existing
test harness; README documents use and live verification.

- [x] Add failing boundary tests for commands, preview isolation, real rolls,
  choice counts, confirmation, missing-data fallback and disable restoration.
- [x] Adapt roll rendering and reversible native-frame suppression; guard stale
  retries across cancellation, disable and world changes.
- [x] Integrate settings, commands, per-layout Edit Mode mover and manifest.
- [x] Run Lua syntax checks and the existing suite; inspect the final changes.

Live review focus: actual native roll suppression and BoP dialogs in combat;
localized/secret chat and history values; duplicate item drops; late item data;
coexistence with LootPop. Automated checks cannot prove in-game taint or art.

Implementation note: this directory has no usable Git repository. Work directly
in the authorized addon directory, retaining pre-edit copies under `/tmp`.

Validation: `lua dev/tests/run.lua .` passes 97 tests. `luac -p` passes for the
module, settings and both touched test files; manifest order and whitespace
checks pass. Final review performed locally against the bundled LibEditMode
contract and installed LootPop reference. A fresh reviewer could not start
because the inherited agent model was unavailable; no model escalation or
retries were attempted. Live game testing remains necessary.

Review fixes: history updates bind to a stable drop; disabled idle anchors hide;
native popup suppression reasserts opacity and click-through state; pending
callbacks are invalidated on disable/world changes; original opacity is restored.
