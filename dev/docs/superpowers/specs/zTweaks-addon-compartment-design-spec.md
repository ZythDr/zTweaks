# zTweaks — Unified Addon Compartment: Design and Implementation Specification

**Date:** 2026-10-11  
**Status:** Proposed implementation contract for Codex  
**Target:** World of Warcraft: Forever (Camelot), `Interface: 16001`  
**Scope:** One optional, isolated zTweaks module. This specification is **not** an implementation.

## 1. Objective

Implement a lightweight, user-configurable replacement for Blizzard's minimap Addon Compartment. Show a single shortcut for duplicate representations of the *same function* when confidently matched. Unify (a) existing Blizzard compartment entries, (b) compatible dedicated minimap buttons including LibDBIcon buttons, (c) discovered LibDataBroker (LDB) objects, and (d) explicitly entered manual registrations.

Expose two independently configurable lists in `/ztweaks` → **Addon Compartment**: **Included** (shown in zTweaks' menu) and **Available / Hidden** (discovered, but omitted from zTweaks' menu). Never automatically insert every LDB object; an addon may expose many unrelated data sources.

If a supported original minimap button has an included functional replacement, zTweaks may hide that original button. Users can mark individual original buttons **Keep visible** even when the shortcut is included. Respect the user's custom menu order. No continuous frame polling, no animation loop, and no invasive changes to other zTweaks modules.

## 2. Existing project integration (verified in attached source)

The current project contains:

- `zTweaks_Camelot.toc` — `Interface: 16001`, `AllowLoadGameType: camelot`, `SavedVariables: zTweaksDB`; loads `Core.lua`, `Modules/*.lua`, and finally `Options.lua`.
- `Core.lua` — `ns:RegisterModule(key, module, defaults)`; `ns:GetSettings`, `ns:SetSetting`, `ns:SetEnabled`; calls `module:Initialize()` after `PLAYER_LOGIN`, and `module:OnSettingsChanged(setting)` on changes.
- `Options.lua` — `Settings.RegisterCanvasLayoutCategory` / `Settings.RegisterCanvasLayoutSubcategory`, native frame widgets, `Check(...)` helper, `/ztweaks` slash command; settings categories indexed in `ns.settingsCategories`.
- `dev/tests/run.lua` — a sizable fake WoW runtime and addon behavioral test suite.
- `README.md` and `dev/docs/superpowers/specs/` — established documentation conventions.

**Integration requirements:**

1. New module key: `addonCompartment`. Files: `Modules/AddonCompartment.lua` (discovery, registry, actions, menu, visibility) and, if warranted by UI complexity, `Modules/AddonCompartmentOptions.lua` (only this module's two-list options view). No new framework or mandatory third-party dependency.
2. Register with `ns:RegisterModule('addonCompartment', module, defaults)` and add file(s) before `Options.lua` in the TOC.
3. In `Options.lua`, create a subcategory using existing `CreateModulePanel('Addon Compartment', ...)`, add `addonCompartment` to `ns.settingsCategories`, and call a module-owned options-construction method. Do not bury the entire complex two-list UI inside the existing large `Options.lua`.
4. Keep the familiar module master checkbox at the top of this subcategory; the **module defaults to disabled** to prevent surprise changes to a user's interface. When off, the stock Blizzard compartment and all original minimap buttons must behave normally.
5. Existing `Core.lua` shallow-copies nested default tables. Avoid mutable nested tables in `ns:RegisterModule` defaults, or explicitly initialize/migrate independent nested per-module SavedVariables tables. Do not share default subtable references or require a global deep-copy refactor.
6. Reuse `ns:GetSettings('addonCompartment')` and `ns:SetSetting('addonCompartment', ...)` for scalar settings. For nested per-entry changes, expose a module method that validates and updates the SavedVariables table, then refreshes only affected UI/visibility. Support the current core `OnSettingsChanged` lifecycle; disabling must perform cleanup even though the core does not call a dedicated `Disable()` method.
7. Existing modules, their defaults, and the `/ztweaks` command must stay unchanged. No Ace3/LibStub/LibDataBroker bundle required: access the *optional already-loaded* libraries through `LibStub` if present.

## 3. Functional and UX requirements

### 3.1 Menu presentation

- When the module is enabled and its Blizzard adapter is supported, hide only the **original Blizzard Addon Compartment trigger** and show a zTweaks trigger in approximately the same minimap area. Match the native minimap aesthetic and scale; do not move, reparent, or alter the minimap itself.
- The new dropdown should resemble Blizzard's compartment (icon, label, optional tooltip, normal left/right-click behavior) and show **Included** entries in user-defined order. Auto-discovered entries can be sorted by display name when no order is saved.
- Provide empty-menu feedback, a clear route to `/ztweaks` → Addon Compartment, and a standard fallback icon when an object exposes no valid texture.
- Support optional show/hide of source labels/icons in *settings*; the actual menu should remain uncluttered. The module must not render high-frequency LDB values live.
- No default slash commands beyond existing `/ztweaks`; any developer-only diagnostic command must be clearly namespaced and optional.

### 3.2 Configuration UI

At top: **Enable Unified Addon Compartment**; **Hide imported original minimap buttons** (default on *when module is enabled*); **Refresh discovery** button. Optional **Show source labels in settings** can default on.

Underneath: one search box across both columns and two scrollable lists:

| Included (left) | Available / Hidden (right) |
|---|---|
| Entries shown in zTweaks' dropdown | All discovered shortcuts not shown in zTweaks' dropdown |
| Move to Available action | Move to Included action |
| Up / Down order buttons for selected item | Alphabetical order sufficient |

Rows show display name, icon if available, and source badges/text (**Blizzard**, **Minimap**, **LibDBIcon**, **LDB launcher**, **LDB data**, **Manual**); merged entries may list multiple sources. Selecting a row exposes a detail area:

- Stable source identifier(s), originating library/frame, discovery status, and whether a functional click action was confirmed.
- **Show in menu** (the two-list action).
- **Keep original minimap button visible** (only when one exists; independent of menu inclusion).
- **Use Blizzard action / use minimap action** selector only if truly different usable actions remain after matching; never silently erase distinct actions.
- Optional **Custom label** (blank = original), **Merge with...** (manual duplicate mapping), and **Reset entry to defaults**.
- Incompatible/unresolved manual entries should be visible in settings with a clear reason, not silently discarded.

At bottom: **Advanced manual registration** with type selector **Auto / Frame / LDB**, identifier text field, Add and Remove. For a frame, accept exact global names such as `LibDBIcon10_AtlasLootClassic`; lookup the global frame, otherwise try the corresponding registered LibDBIcon/LDB object if the identifier has a recognizable prefix. For LDB, accept the *exact object name*. Persist unresolved user inputs and reattempt after later addon loads or explicit refresh. Deduplicate manual entries by identifier and resolved source identity.

**Important:** “Available / Hidden” means *not displayed in zTweaks' menu*. It does **not**, by itself, force-hide that addon's original minimap button. This avoids accidentally removing the only access to a plugin. If a user explicitly requests both to be hidden, show a warning before applying.

### 3.3 Initial inclusion policy

| Source discovered | Default Included? | Original button policy |
|---|---|---|
| Blizzard compartment only | Yes | None |
| Ordinary minimap button only (supported) | Yes | Hide when a working imported action exists and global auto-hide is on |
| Same functional shortcut in Blizzard and minimap | One Blizzard-preferred menu entry | Hide matched minimap button unless Keep visible |
| LibDBIcon + associated LDB object | One entry, not two | Same as supported minimap button |
| LDB `launcher` without displayed minimap button | No; list under Available | None |
| LDB `data source` without displayed minimap button | No; list under Available | None |
| Explicit manual registration | Yes, when resolved (or record pending) | Only hide original if a working menu action exists |

A registered LDB **data source that already has a minimap button** follows the minimap-button policy; classification by LDB type must not accidentally suppress a real shortcut. If a plugin exposes multiple *distinct* actions, preserve each as a distinct child/entry rather than blindly collapsing every object under the same addon name.

## 4. Discovery adapters

All adapters populate one canonical in-memory registry. Every record should include at least: `sourceKind`, `sourceId`, `displayName`, `icon`, `ownerHint` (when available), `actionDescriptor` (click/tooltip dispatch), `originalFrame` (optional), `isActionUsable`, and `status`. Never serialize frame/function/userdata references.

1. **Blizzard compartment adapter:** Inspect the actual **Forever 16001** Addon Compartment registration data and/or live Blizzard FrameXML. Capture both TOC-registered callbacks and `AddonCompartmentFrame:RegisterAddon(...)` registrations, including registrations that arrive after startup. Determine stable identifiers and dispatch signatures from the live client. Public descriptions document differing signatures between TOC and programmatic registration; do not assume they are interchangeable. Prefer preserving Blizzard's native callback behavior through the verified path. **Do not mutate Blizzard's own list or call a nonexistent unregister API.** Treat access to Blizzard's existing registry as an implementation validation gate, not as a known public API. If reliable enumeration is impossible, retain the original Blizzard trigger and expose degraded/partial-support status; never present a fake complete replacement.
2. **LibDBIcon adapter:** Discover already-loaded `LibDBIcon-1.0` via `LibStub('LibDBIcon-1.0', true)` and correlate objects via loaded `LibDataBroker-1.1`. Prefer available documented library methods such as `IsRegistered`, `GetMinimapButton`, `Hide`, `Show`; do not take ownership of another addon's SavedVariables `db.hide` flag. Record `LibDBIcon10_<objectName>` aliases and associated data objects. If the library registers after startup, discover on a relevant addon load or manual refresh. Its internal `objects` registry, if consulted, is version-dependent and must be guarded.
3. **LDB adapter:** Query optional `LibStub('LibDataBroker-1.1', true)` and enumerate `DataObjectIterator()`. Register `LibDataBroker_DataObjectCreated` via LDB's callback interface, only while active if unregister is supported; otherwise callbacks become inert when disabled. Do not subscribe to frequently changing `LibDataBroker_AttributeChanged` notifications just to update a closed menu. `OnClick`, `OnEnter`, `OnLeave`, and `OnTooltipShow` should be supported where feasible without fabricating secure actions. Only LDB objects selected for inclusion need a menu adapter.
4. **Custom minimap frame adapter:** Conservatively inspect direct/relevant minimap-cluster descendants at startup or explicit refresh. Require positive evidence of a third-party clickable shortcut (frame type, button handler, identification, icon, recognizable ancestry), and explicitly exclude Blizzard's native zoom, tracking, calendar, mail, and other standard minimap controls. Never treat all children of `Minimap` as addon buttons. Do not enumerate every global UI frame on every addon load; avoid broad `EnumerateFrames()` as normal gameplay behavior. Unknown or protected buttons may remain undiscovered unless manually named.
5. **Manual adapter:** Resolve exact frame and LDB names with type checks and safety validation. Manual registration improves discovery, **not** the permissions of the WoW protected-action system. An unresolved name remains saved as `pending` and can be retried; a nonclickable object may be offered as informational-only, never presented as guaranteed interactive.

### Late-loaded addons

Listen to appropriate `ADDON_LOADED` events and hook proven registration functions *once* where safe. Coalesce bursts with a single scheduled reconciliation and prefer targeted registry changes over full rescan. Do not watch continuously for newly created arbitrary custom frames; provide **Refresh discovery** for such cases. Disabled modules should not perform discovery or repeated work. Hooks installed via `hooksecurefunc` cannot be undone; use an `enabled` guard and install them only when necessary.

## 5. Identity, merging, and user overrides

Use stable, source-qualified identifiers such as `blizzard:<verified-owner-or-registered-key>`, `ldb:<exact-object-name>`, and `minimap:<frame-name>`. Avoid relying on changing array indices or UI display names as the only persistent identity. Handle duplicate names with qualified keys; store explicit mapping when Blizzard data lacks a stable owner.

Matching priority:

1. Same *known underlying object* (LibDBIcon frame ↔ corresponding LDB object): merge automatically.
2. Same *verified addon identity and equivalent action* (Blizzard ↔ minimap): merge automatically, prefer native Blizzard action.
3. Unique, unambiguous normalized names as an optional conservative heuristic, never the sole reason to hide a button if there is meaningful ambiguity.
4. Explicit user **Merge with...** mapping overrides uncertain automatic matching; allow clearing it.
5. If uncertain, retain separate entries, mark possible duplicates in settings, and leave originals visible.

**Do not merge all LDB objects belonging to one addon.** An LDB publisher can expose several different launchers or data sources. Deduplication is about equivalent shortcuts, not merely an addon-folder name.

Example expected AtlasLoot behavior (if the two representations can be matched): Blizzard compartment entry + AtlasLoot minimap button → a single *Blizzard-backed* zTweaks menu item, with the original minimap button hidden unless Keep visible. If matching is uncertain, both remain available until the user manually links them.

## 6. Action fidelity, tooltips, and combat safety

- Forward left/right click correctly and do not replace an existing Blizzard click action with `ToggleFrame` or a guessed slash command.
- For Blizzard entries, preserve the client-specific TOC and programmatic callback conventions after checking Forever's runtime behavior.
- For LDB, call the object's original `OnClick(displayFrame, buttonName)` when supported and provide an appropriate visible menu-row context. Support `OnTooltipShow`, `OnEnter`, and `OnLeave` where sensible; otherwise show a safe name/source tooltip.
- For ordinary unprotected minimap buttons, prefer a verified legal dispatch path; confirm whether `Button:Click` works when the source is hidden, and otherwise use a cautiously validated `OnClick` fallback for *unprotected* frames. Preserve right-click semantics. Do not simulate hardware clicks, invoke protected scripts improperly, or bypass secure execution.
- Reject or mark protected/specialized buttons as unsupported for automatic action import; **do not hide their original button**. Some interactions (dragging, scroll wheels, modified hardware clicks, secure actions) may not map to simple dropdown entries; disclose limitations in the details UI.
- On combat lockdown, never show/hide or reanchor protected frames or perform forbidden protected operations. Queue allowable changes until `PLAYER_REGEN_ENABLED` where appropriate. For an unsupported protected action, leave the original accessible instead of claiming it works in the menu.
- Errors in one third-party callback must not break the entire menu. Use narrow defensive error handling and show actionable diagnostic state. Do not wrap every frame of gameplay in `pcall`; execute callbacks only upon user interaction.

## 7. Visibility lifecycle and disable behavior

- Only hide an original minimap button after a functional, included replacement is established, `hideOriginalButtons == true`, and its per-entry `keepMinimapButton` override is not enabled.
- Record which buttons zTweaks itself hid and the observable visibility state at takeover. Do **not** simply call `Show()` on every discovered button when disabling; some were already hidden by their own addon or configuration.
- Restore only changes owned by this module, and avoid forcing an original button visible if its owner subsequently requested it hidden. If this state cannot be determined safely, choose conservative restoration and flag the limitation for in-game verification.
- Disabling, reload, a failed adapter, or an incompatible game API must leave the stock Blizzard trigger available and must not permanently alter any other addon's SavedVariables. Do not delete or rewrite third-party LDB objects.
- No `SetParent` reparenting and no permanent override of original `OnClick` scripts. Prefer narrowly scoped APIs/hide operations; apply compatibility patches only to specific known offenders.
- Prevent recursive menu rebuilding or `OnShow`/`OnHide` hook loops. Changing Included/Available or Keep visible should apply immediately without `/reload` unless a specific client restriction makes deferral necessary.

## 8. SavedVariables schema and defaults

Store in `zTweaksDB.modules.addonCompartment`. Proposed shape (representative, not mandatory literal code):

```lua
{
    enabled = false,
    hideOriginalButtons = true,
    showSourceLabels = true,
    entryPrefs = {
        ["blizzard:AtlasLoot"] = {included = true, keepMinimapButton = false, customLabel = nil},
        ["ldb:GoldTracker"] = {included = false},
    },
    order = {"blizzard:AtlasLoot", "minimap:MyLayerTrackerMinimapButton"},
    manual = {
        {kind = "frame", identifier = "LibDBIcon10_AtlasLootClassic"},
    },
    mergeOverrides = {
        ["minimap:LibDBIcon10_AtlasLootClassic"] = "blizzard:AtlasLoot",
    },
}
```

Examples are illustrative, not assertions about live frame names. Do not prepopulate sample AtlasLoot/GoldTracker entries. Defaults for a newly discovered source come from the policy in §3.3; avoid serializing hundreds of default-valued LDB entries until the user changes a preference. Sanitize missing/incorrect fields from old settings; do not store frames, userdata, callbacks, entire discovered catalogs, or generated tooltips. Preserve preferences for temporarily absent addons and omit such entries from the *active* menu; optionally show them as unavailable in options.

## 9. Performance budget and isolation

**Hard requirements:**

- Zero permanent `OnUpdate` loops; zero recurring timers; zero combat-log listeners; no polling of minimap child frames.
- No per-frame table reconstruction, tooltip inspection, high-frequency LDB attribute subscriptions, or unbounded event-driven rescanning.
- Single discovery pass on activation; additional passes only for relevant registration/load events or explicit user refresh, coalesced when needed.
- Cache discovery results and the merged registry. Rebuild sorted visible entries only after input, configuration changes, or source registration changes, not while moving/playing.
- Lazily create configuration rows and use reusable/scrollable widgets to handle hundreds of LDB entries. Construct dropdown rows only on open or reuse a fixed pool.
- When the master toggle is disabled: no hidden Blizzard trigger, no hidden original addon buttons, no active menu interception, no expensive discovery, and (aside from unavoidable previously installed inert secure hooks) no ongoing module work.
- Do not introduce LibDBIcon/LibDataBroker/Ace3 as required dependencies. Keep this module independent of `StatusBars.lua`, which also uses the minimap area.

Measure actual addon CPU/memory where possible. “No ongoing scanning” is a design guarantee; literal zero runtime cost or zero memory footprint is not.

## 10. Capability gates and fallback behavior

**Before implementation**, Codex should inspect actual Forever client FrameXML or run non-invasive `/run` probes to verify:

1. How `AddonCompartmentFrame` stores/enumerates TOC and runtime registrations; whether hooking `RegisterAddon` safely observes late registrations.
2. Actual click and tooltip callback argument shapes, both TOC and programmatic.
3. The native compartment trigger's location and whether a custom button can be placed nearby without touching secure UI hierarchy.
4. LibDBIcon and LDB availability, and the behavior of clicked *hidden* source buttons.
5. Combat restrictions and whether the relevant trigger/buttons are protected.

Do **not** hard-code an undocumented Blizzard table/key without checking this build. If reliable Blizzard-enumeration cannot be achieved, degrade explicitly: keep Blizzard's original compartment fully usable and expose only safe externally discovered shortcuts via zTweaks, with a visible limitation in settings. Do not ship a pretend “complete unified compartment” or suppress the Blizzard trigger when entries would be lost. Record verified build-specific findings in code comments or the README.

## 11. Test and acceptance criteria

Extend `dev/tests/run.lua` (or add a focused test file wired into the existing command), using fake Blizzard compartment, LibStub, LibDBIcon, LDB, minimap frame, settings, and combat interfaces. Tests must cover:

1. Enabled default off; enabling/disabling restores original UI; other modules/settings remain unaffected.
2. Blizzard-only, minimap-only, both, LDB-only launcher/data source, custom frame, and unresolved manual-source discovery.
3. AtlasLoot-like duplicate: one Blizzard-preferred entry; original minimap hidden; Keep visible restores it; manually linking uncertain names merges correctly.
4. Multiple *different* LDB objects from one addon never automatically collapse into one; standalone LDB objects default to Available.
5. Included/Available transfers, custom order, search, custom label, per-entry state, resetting preferences, and persistence schema/migration.
6. A hidden menu item does not implicitly hide its original minimap button. Hiding a button without any accessible replacement needs explicit user intent.
7. Right/left-click routing, tooltip enter/leave for both registration conventions, and graceful fallback for unsupported action contexts.
8. Existing hidden buttons remain hidden after disabling; buttons hidden *by zTweaks* are restored correctly; no changed third-party `db.hide` state.
9. Late `ADDON_LOADED`, LDB object-creation callbacks, delayed LibDBIcon registrations, and explicit refresh add entries without duplicates.
10. Combat deferred mutations and secure-button rejection never cause forbidden-action errors or inaccessible actions.
11. Missing `AddonCompartmentFrame`, absent `LibStub`, missing LDB/LibDBIcon, and other feature gaps fail safely; Blizzard trigger remains available when its registry cannot be read.
12. No `OnUpdate` script, periodic timer, or repeated full-frame scans. Callback hooks are installed at most once.

Run `lua dev/tests/run.lua .` and `luac -p` on all changed Lua sources. Update `README.md` with functionality, limits, settings, and manual-registration instructions. Provide a short implementation report with changed files, tests, live-client validation still needed, and any unverified Forever-specific API assumptions.

**Mandatory live-client smoke tests:** Start with only zTweaks and a few representative addons, then test with AtlasLoot (both paths), an ordinary LibDBIcon-only addon, MyLayerTracker's custom button, one LDB-only launcher/data source, and an addon with several LDB objects. Verify combat, reload/login, load-on-demand addons, minimap dragging/zooming, UI scale changes, and interactions with the existing radial status bars. Confirm that enabling/disabling the feature does not create taint or make any shortcut inaccessible.

## 12. Implementation sequence for Codex

1. **Capability investigation**: confirm Forever client APIs, registered-entry enumeration, and safe action dispatch. Document what was observed; identify unsupported paths before hiding any UI.
2. **Module skeleton + tests**: TOC, defaults, lifecycle, cache, in-memory record model, preference persistence, master toggle.
3. **Adapters**: native Blizzard entries, LDB/LibDBIcon, conservative custom button inspection, manual identifiers, late registration.
4. **Reconciliation + visibility**: stable IDs, conservative equivalent-action merging, manual alias overrides, original-state restoration, combat rules.
5. **Dropdown**: minimap trigger, cached list rendering, action/tooltip adapters, fallback indicators, source icon handling.
6. **Settings**: native zTweaks subcategory, Included/Available scrolling panes, order controls, search, selection/details, keep-visible, manual add/remove, refresh.
7. **Regression + documentation**: automated suite, no-polling audit, README, and live-client checklist.

**Do not consider the implementation complete merely because the Lua test harness passes.** UI internals and secure behavior must be checked in Forever itself. Where access to the game client is unavailable, label those steps explicitly as pending, rather than presenting simulated tests as real gameplay validation.

## Background references (verify against Forever, do not assume identical APIs)

- Warcraft Wiki: [Addon compartment](https://warcraft.wiki.gg/wiki/Addon_compartment) — registration conventions and callback distinctions.
- LibDBIcon: [library usage](https://www.curseforge.com/wow/addons/libdbicon-1-0) and [source example](https://github.com/Jimmerz28/WoW-Addons/blob/master/Interface/AddOns/Skada/lib/LibDBIcon-1.0/LibDBIcon-1.0.lua).
- LibDataBroker: [source](https://github.com/tekkub/libdatabroker-1-1/blob/master/LibDataBroker-1.1.lua) — object iterator and creation callback.
