# Edit Mode Tweaks Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an Edit Mode Tweaks module that makes the native FPS counter movable and adds opt-in mouseover fading for Blizzard action bars, the micro menu, and bag bar.

**Architecture:** Bundle the supported LibEditMode release in namespaced mode and load it before the new module. The module will persist FPS placement by Edit Mode layout, fall back to Shift-drag only if the library cannot provide a working handle, and apply event-driven alpha changes to the selected Blizzard frame groups. Options remain in a dedicated zTweaks subcategory.

**Tech Stack:** WoW Lua, Blizzard UI frames and Settings API, LibEditMode (bundled unchanged), Lua boundary-double tests.

**Spec:** `dev/docs/superpowers/specs/2026-10-07-edit-mode-tweaks-design.md`

## Global Constraints

- Keep Blizzard's native FPS text and Ctrl+R visibility behavior.
- Bundle LibEditMode unchanged with its license; use namespaced loading so zTweaks does not require a separate LibStub addon.
- Do not call Blizzard's internal `EditModeManagerFrame:RegisterSystemFrame`.
- Use separate toggles for Action Bars, Micro Menu, and Bag Bar, all defaulting off; the FPS Edit Mode option defaults on; shared faded opacity defaults to 30%.
- Use enter/leave hooks without per-frame polling.
- If the bundled LibEditMode integration cannot initialize or expose a handle, use Shift-drag with no Edit Mode integration.
- Target only known Blizzard roots and skip missing frames safely.
- The zTweaks folder has no Git repository; do not add commit steps or initialize Git as part of this feature.

## Review Focus

- FPS counter hidden during login and shown later: the feature must remain safe and make its handle available when the counter is shown. (Task 2 test.)
- Edit Mode layout changes, including a layout with no saved position: use independent per-layout positions and a valid default. (Task 2 test.)
- Missing/incompatible LibEditMode API: no load error; Shift-drag works only while Shift is held, with no Edit Mode registration. (Task 2 test.)
- Missing Blizzard group roots: skip unavailable targets and attach hooks to available roots without errors. (Task 3 test.)
- Pointer transitions between sibling buttons, including while the game is in combat: no flicker, no click interception, and restore original alpha on leave/disable. (Task 3 test.)

---

### Task 1: Bundle LibEditMode and wire its load order

**Files:**
- Create: `Libs/LibEditMode/namespaced.lua`
- Create: `Libs/LibEditMode/embed.xml`
- Create: `Libs/LibEditMode/LibEditMode.lua`
- Create: `Libs/LibEditMode/pools.lua`
- Create: `Libs/LibEditMode/widgets/button.lua`
- Create: `Libs/LibEditMode/widgets/checkbox.lua`
- Create: `Libs/LibEditMode/widgets/dialog.lua`
- Create: `Libs/LibEditMode/widgets/divider.lua`
- Create: `Libs/LibEditMode/widgets/dropdown.lua`
- Create: `Libs/LibEditMode/widgets/expander.lua`
- Create: `Libs/LibEditMode/widgets/extension.lua`
- Create: `Libs/LibEditMode/widgets/slider.lua`
- Create: `Libs/LibEditMode/widgets/colorpicker.lua`
- Create: `Libs/LibEditMode/LICENSE.txt`
- Modify: `zTweaks_Camelot.toc`
- Test: `dev/tests/run.lua`

**Interfaces:**
- Produces: `ns.LibEditMode`, initialized by namespaced.lua and populated by embed.xml before `Modules/EditModeTweaks.lua` loads.
- Preserve upstream Lua/XML files byte-for-byte from the release package supporting Forever 1.60.1; retain its license.

- [ ] **Step 1: Add a packaging assertion** named `libEditModeLoadsBeforeModulesAndRetainsLicense` that reads the TOC and asserts namespaced.lua precedes embed.xml, embed.xml precedes EditModeTweaks.lua, and the license file exists.
- [ ] **Step 2: Run** `lua dev/tests/run.lua .` and confirm this assertion fails because the dependency files and TOC entries are absent.
- [ ] **Step 3: Vendor the Forever-compatible LibEditMode release** unchanged, including all files referenced by its embed.xml and its license. Load namespaced.lua, then embed.xml, then EditModeTweaks.lua in the TOC.
- [ ] **Step 4: Run** `lua dev/tests/run.lua .` and confirm the packaging assertion passes.

### Task 2: Add FPS counter Edit Mode placement and fallback

**Files:**
- Create: `Modules/EditModeTweaks.lua`
- Modify: `dev/tests/run.lua`

**Interfaces:**
- Register module key `editModeTweaks`.
- Settings: `fpsInEditMode=true`, `fadeActionBars=false`, `fadeMicroMenu=false`, `fadeBagBar=false`, `fadeOpacity=0.30`, and `positions={}`.
- Implement `EditModeTweaks:Initialize() -> boolean` and `EditModeTweaks:OnSettingsChanged(setting)`.
- Create `EditModeTweaks.fpsHandle`, a transparent frame sized and positioned over the native `FramerateFrame`; register the helper with `ns.LibEditMode:AddFrame(fpsHandle, onPositionChanged, defaultPosition, 'FPS Counter')`.
- Implement `EditModeTweaks:RefreshFPSHandle()` to show the helper only while Edit Mode is active, `fpsInEditMode` is true, and `FramerateFrame:IsShown()` is true. Keep the native frame anchored to the helper so the original FPS text moves.
- Consume LibEditMode callbacks `layout`, `enter`, and `exit`. Position callback signature is `(frame, layoutName, point, x, y)`.

- [ ] **Step 1: Extend the test frame double** with alpha/anchor/movement methods and create a fake `FramerateFrame` plus a LibEditMode stub. Add failing tests named `fpsCounterUsesLibEditModeAndPersistsPositionsByLayout`, `fpsHandleVisibilityFollowsSettingEditModeAndCounterVisibility`, `fpsCounterHandlesHiddenStartupAndLaterShow`, and `fpsCounterFallsBackToShiftDragWhenLibEditModeIsUnavailable`.
- [ ] **Step 2: Run** `lua dev/tests/run.lua .` and verify those tests fail before the module is loaded.
- [ ] **Step 3: Implement FPS registration and persistence** in `Modules/EditModeTweaks.lua`. Create a transparent helper frame and anchor the native `FramerateFrame` to it; register the helper with LibEditMode so its native selection overlay can be shown or hidden cleanly when the option changes. Keep Ctrl+R as the visibility switch, restore saved coordinates on each layout callback, store drag coordinates under that layout name, and derive the unsaved-layout default from the counter's current screen position. Use `HookScript` on the counter's `OnShow`/`OnHide` and LibEditMode's enter/exit callbacks to refresh helper visibility. If LibEditMode is unavailable, lacks required methods, or errors during registration, install a Shift-only drag fallback on the native counter without Edit Mode hooks.
- [ ] **Step 4: Run** `lua dev/tests/run.lua .` and verify all four FPS tests pass, including separate saved coordinates after switching away from and back to a layout.

### Task 3: Add opt-in group mouseover fading

**Files:**
- Modify: `Modules/EditModeTweaks.lua`
- Modify: `dev/tests/run.lua`

**Interfaces:**
- Add internal `AttachFadeGroup(key, frameNames)` and `RefreshFadeGroups()` helpers.
- Resolve standard bar roots (`MainActionBar`, `MultiBarBottomLeft`, `MultiBarBottomRight`, `MultiBarLeft`, `MultiBarRight`, `MultiBar5`, `MultiBar6`, `MultiBar7`, `PetActionBar`, `StanceBar`, `PossessActionBar`, `TotemFrame`, `OverrideActionBar`, `ExtraAbilityContainer`, `ZoneAbilityFrame`), `MicroMenu`/`MicroMenuContainer`, and `BagsBar`.
- Each action bar root fades independently under the shared Action Bars toggle. Micro Menu and Bag Bar each fade as their own group. Preserve each root's baseline alpha and use the shared `fadeOpacity` setting.

- [ ] **Step 1: Add failing tests** named `fadeGroupsDefaultOffAndRestoreOriginalAlpha`, `fadeTracksPointerAcrossDescendantButtonsWithoutFlicker`, `fadeActionBarsFadeIndependently`, and `fadeSkipsMissingRootsAndPreservesClickScripts`. Include combat-state coverage in the descendant transition test.
- [ ] **Step 2: Run** `lua dev/tests/run.lua .` and verify these tests fail before fade behavior exists.
- [ ] **Step 3: Implement event-driven fading** with HookScript enter/leave handlers and a hover count per fade target. Apply 0.30 by default only when an enabled target is not hovered; defer leave reconciliation through `C_Timer.After(0, ...)` so moving between nested/sibling descendants does not flash. Restore captured original alpha while hovered or when a toggle is disabled. Do not add OnUpdate polling or replace click scripts.
- [ ] **Step 4: Run** `lua dev/tests/run.lua .` and verify all four tests pass, including safe behavior when any or all roots are missing.

### Task 4: Add the Edit Mode Tweaks options subcategory

**Files:**
- Modify: `Options.lua`
- Modify: `dev/tests/run.lua`

**Interfaces:**
- Register an options subcategory named `Edit Mode Tweaks`.
- Controls: `zTweaksEditModeFPSToggle`, `zTweaksFadeActionBarsToggle`, `zTweaksFadeMicroMenuToggle`, `zTweaksFadeBagBarToggle`, and an opacity slider bound to `fadeOpacity` with range 0.10–1.00, step 0.05, default 0.30.
- Route control changes through `ns:SetSetting('editModeTweaks', setting, value)`.

- [ ] **Step 1: Add failing tests** named `editModeTweaksHasItsOwnSettingsSubcategory` and `editModeTweaksControlsUpdateTheirSettings`.
- [ ] **Step 2: Run** `lua dev/tests/run.lua .` and verify the category and controls are missing.
- [ ] **Step 3: Add the panel** using the existing `CreateModulePanel` and `Check` helpers; add a slider control that displays the percentage and immediately refreshes fade state.
- [ ] **Step 4: Run** `lua dev/tests/run.lua .` and confirm the category is a child of zTweaks and every control updates the expected SavedVariable.

### Task 5: Verify package and client behavior

**Files:**
- Test: `dev/tests/run.lua`
- Verify: `zTweaks_Camelot.toc`, `Libs/LibEditMode/LICENSE.txt`, `Modules/EditModeTweaks.lua`

- [ ] **Step 1: Run** `luac -p Core.lua Options.lua Modules/*.lua dev/tests/run.lua Libs/LibEditMode/*.lua Libs/LibEditMode/widgets/*.lua`; confirm there are no syntax errors.
- [ ] **Step 2: Run** `lua dev/tests/run.lua .`; confirm the full suite passes and prints the total test count.
- [ ] **Step 3: Inspect** `Modules/EditModeTweaks.lua` for OnUpdate scripts and confirm none are present.
- [ ] **Step 4: In WoW Forever, verify** Ctrl+R still toggles the native FPS text; the Edit Mode handle appears only when enabled and the counter is shown; its position persists by layout; the Shift-drag fallback activates only if the library cannot initialize; and all enabled fade groups restore their original alpha on hover/disable without blocking clicks.
