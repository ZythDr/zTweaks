# Loot History Native Integration Implementation Plan

> Inline execution is authorized by the user's request to implement the supplied proposal. Tasks use checkbox syntax for tracking.

**Goal:** Render zTweaks history inside Blizzard's existing GroupLootHistoryFrame with native Loot Rolls styling and a switch back to Blizzard's untouched list.

**Architecture:** Keep collection in LootHistory.lua and the renderer in LootHistoryWindow.lua. Attach to GroupLootHistoryFrame through per-frame hooks, use an addon-owned ScrollBox and provider, and instantiate Blizzard's LootHistoryElementTemplate only for custom rows. Do not modify global Blizzard mixins or native providers.

**Tech Stack:** WoW Forever Lua API, Blizzard ScrollBox, native Loot History XML templates, Lua test harness.

**Spec:** /home/jk/.codex/attachments/585698cf-f2d9-41a4-b4f2-aa464f743ac5/Pasted text.txt

## Global Constraints

- Use the existing GroupLootHistoryFrame as the window.
- Preserve Blizzard's original ScrollBox and data provider.
- Keep custom records in zTweaks character SavedVariables.
- Retain poor/common personal loot for the current session and uncommon+ personal loot plus every group roll for the configured 1, 3, or 7 days.
- Do not replace global Blizzard mixins or API functions.
- Keep Loot Feed and Loot Rolls behavior intact.

## Review Focus

- Repeated native OnShow, SetInfoShown, and encounter refresh calls must not expose native content over History. Test per-frame hook behavior.
- Recycled native template instances must clear prior player result, icon, texture, and expanded metadata. Test row reinitialization and detail visibility.
- Persisted group rolls below uncommon quality must survive the configured retention. Test quality-independent storage and expiry.
- Clearing history followed by a delayed native update must not recreate the cleared record. Test clear tombstones.
- /loot must remain native when history is disabled, while /lh and /zt history explicitly open History. Test command routing and repeated open/close.

---

### Task 1: Correct retention and group-roll persistence

**Files:**
- Modify: Modules/LootHistory.lua
- Modify: dev/tests/loot_history.lua

**Interfaces:**
- Keep History:RecordAward(link, quantity, channel, group).
- Keep History:Clear(), History:Prune(), and History:Open(view) callable by existing modules.

- [x] Add tests for quality-independent group-roll persistence, common item session retention, repeated encounter updates, and clear tombstones.
- [x] Run the focused test to confirm failures.
- [x] Update the collector so group records persist for the configured duration, personal common/poor records remain in memory through the session, delayed metadata loading inserts records without loss, and cleared drop keys cannot be recreated.
- [x] Run focused collector tests.

### Task 2: Replace the standalone table with a native-frame History view

**Files:**
- Replace: Modules/LootHistoryWindow.lua
- Modify: Modules/LootHistory.lua
- Modify: Modules/LootFeed.lua
- Modify: Options.lua

**Interfaces:**
- History:Open(view) opens GroupLootHistoryFrame, selecting History by default.
- History:Open('personal') opens History with the Personal filter.
- History:Open('all') opens History with all record types.
- The native view switch leaves Blizzard's original ScrollBox and provider untouched.

- [x] Add UI harness coverage for custom/native view state, default open behavior, native provider preservation, filters, expansion, and disabled-module routing.
- [x] Add the native-frame assertions, then run the focused integration test after implementation.
- [x] Hook only the instantiated GroupLootHistoryFrame scripts/methods. Add two native tabs, an addon-owned ScrollBox/scrollbar, and compact filters. Keep custom and native content isolated.
- [x] Instantiate LootHistoryElementTemplate for rows, overriding only the custom row instance scripts. Render personal and group results, relative time, quality, and expanded detail within a variable extent.
- [x] Route /loot, /lh, /zt history, options, and Loot Feed clicks through the native window.
- [x] Run focused UI and entry-point tests.

### Task 3: Verify integration and document manual checks

**Files:**
- Modify: dev/tests/run.lua
- Modify: README.md

- [x] Run the focused Loot History tests and the complete Lua suite.
- [x] Run luac -p over changed Lua files and validate manifest paths.
- [x] Record the unrelated full-suite failure separately from the passing Loot History tests.
- [x] Document the native History and Loot Rolls views plus the in-game checks that require the running client.

