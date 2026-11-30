# Radial Status Bars Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Add optional XP and reputation progress arcs around the circular minimap or Blizzard PlayerFrame portrait, while leaving Blizzard's native status bars untouched.

**Architecture:** Replace the current replica and native-bar customization code in `Modules/StatusBars.lua` with normalized XP/reputation state, a feature-detected radial renderer, and a reusable-segment fallback. Keep layout, anchoring, event handling, hover tooltips, and native-bar non-interference in that module; replace the Status Bars options with a small radial settings page.

**Tech Stack:** WoW Lua (Interface 16001/Camelot), Blizzard frame and texture APIs, `CreateFrame`, event-driven updates with `C_Timer.After`, and the existing Lua test harness (`lua dev/tests/run.lua`).

**Spec:** `dev/docs/superpowers/specs/2026-10-09-radial-status-bars-design.md`

## Global Constraints

- The feature is opt-in and the new setting defaults to `false`, including for users whose legacy `statusBars.enabled` value is already `true`.
- Never hide, resize, recolor, reparent, or replace Blizzard's horizontal XP or reputation bars or their text.
- Show no persistent arc labels; present values only in hover tooltips over narrow arc hit regions.
- Use radial texture methods only when the runtime exposes the required methods; otherwise use reusable fixed segments.
- Update only from relevant game/host events and coalesce event bursts; do not poll every frame.
- Keep the implementation within the existing `StatusBars` module and Options page unless a concrete API constraint requires another file.
- The zTweaks directory has no Git repository, so implementation commits cannot be created here.

## Review Focus

- Missing or partially available radial texture methods must select the segment fallback without Lua errors; test all required methods present, one method absent, and texture construction failure in Task 2.
- XP or faction APIs returning nil, zero range, negative values, or out-of-range values must hide invalid progress or clamp valid progress safely; test in Task 1.
- Existing saved variables with `enabled = true` must not enable the radial overlay or alter native bars; test in Task 4.
- A hidden or unavailable host must hide its overlay and recover when it returns; test host transitions in Task 3.
- Pointer interaction must remain constrained to the arc bands; assert interior click-through geometry and verify map/portrait controls in-game in Task 3.

---

### Task 1: Normalize XP and reputation state

**Files:**
- Modify: `Modules/StatusBars.lua`
- Modify: `dev/tests/run.lua`

**Interfaces:**
- Produces `StatusBars:GetXPState()` returning `nil` when XP progress does not apply, otherwise `{current, maximum, fraction, percent, restedXP, color}`.
- Produces `StatusBars:GetReputationState()` returning `nil` when watched-faction data is incomplete, otherwise `{name, standing, current, maximum, fraction, color}`. Here `current` and `maximum` are progress relative to the standing's minimum, and `color` comes from `FACTION_BAR_COLORS[standing]`.
- Both functions clamp `fraction` to `[0, 1]`; XP color uses Blizzard purple with no rested XP and Blizzard blue while rested XP remains.

- [x] **Step 1: Write failing normalization tests** for normal/rested XP, zero XP maximum, negative and over-maximum XP, reputation with nonzero minimum, missing faction data, zero reputation range, and reputation fraction clamping.
- [x] **Step 2: Run `lua dev/tests/run.lua`** and confirm the new tests fail because the state functions do not exist yet.
- [x] **Step 3: Implement the two state functions** in `Modules/StatusBars.lua`; keep the functions independent of frames and settings so their output is deterministic.
- [x] **Step 4: Run `lua dev/tests/run.lua`** and confirm the new assertions and existing unrelated tests pass.

### Task 2: Add radial rendering with segment fallback

**Files:**
- Modify: `Modules/StatusBars.lua`
- Modify: `dev/tests/run.lua`
- Create: `Media/RadialStatusRing.tga` only if no stock annular texture can be used
- Modify: `zTweaks_Camelot.toc` only if the renderer needs a new media/source entry

**Interfaces:**
- Produces `StatusBars:CreateArc(parent, kind, startAngle, sweepAngle)` where angles are radians and positive sweep is clockwise; it returns an arc object with `SetProgress(fraction)`, `SetColor(r, g, b, a)`, `Show()`, and `Hide()` methods.
- Produces `StatusBars:HasRadialTextureAPI(texture)` which returns true only when percent, start/end offset, reverse, and feather methods are callable.
- Radial path requires both the runtime API and a usable annular source texture; otherwise it allocates a fixed bank of 256 tangent-aligned segments once per arc and updates only shown/fractional state. The minimap layout uses a variable-width crescent profile, while the portrait layout stays uniform. Prefer a suitable stock annular texture; if none exists, add a minimal transparent annular texture asset and load it through the addon's normal media path.

- [x] **Step 1: Add mock texture radial methods and write failing renderer tests** for capability detection, radial progress/color updates, fallback selection when any method or source texture is unavailable, segment reuse, and fractions at 0, 0.5, and 1.
- [x] **Step 2: Run the focused renderer tests via `lua dev/tests/run.lua`** and confirm expected failures before implementation.
- [x] **Step 3: Implement the radial texture path and segment renderer** with guarded API calls; renderer must not create or update textures from an `OnUpdate` script.
- [x] **Step 4: Run `lua dev/tests/run.lua`** and verify both rendering paths and existing suite pass.

### Task 3: Build the two layouts, narrow hover targets, and event refresh

**Files:**
- Modify: `Modules/StatusBars.lua`
- Modify: `dev/tests/run.lua`

**Interfaces:**
- Produces `StatusBars:CreateMinimapLayout()` with an XP 180-degree left half-arc and reputation 180-degree right half-arc anchored to the live circular `Minimap` bounds.
- Produces `StatusBars:CreatePlayerFrameLayout()` with one full ring around Blizzard `PlayerFrame`'s portrait, selecting XP or reputation from settings.
- Produces `StatusBars:Refresh()` which resolves current host visibility/geometry and applies normalized state to the active layout.
- Arc tooltip text is generated from the state objects in Task 1; the minimap layout exposes independently hoverable XP and reputation arcs, and the portrait layout exposes the selected arc only.

- [x] **Step 1: Write failing layout tests** for both arc placements, player selection, missing/hidden hosts, host resize/re-show, tooltip values, no persistent text, and hit regions outside the minimap interior and portrait controls.
- [x] **Step 2: Run `lua dev/tests/run.lua`** and confirm the tests fail on absent layout and tooltip behavior.
- [x] **Step 3: Implement layout construction and host tracking** using frame size/show hooks plus display/UI-scale and status data events; coalesce bursts with a zero-delay timer and avoid per-frame polling.
- [x] **Step 4: Run `lua dev/tests/run.lua`** and verify layout, tooltip, and host-transition tests pass.
- [ ] **Step 5: In-game verify** map drag/click/zoom and portrait controls remain usable, the arcs stay outside their hosts, and both layouts follow host scaling. Deferred: no live game client is available in the implementation environment.

### Task 4: Replace old Status Bars settings and preserve Blizzard behavior

**Files:**
- Modify: `Options.lua`
- Modify: `Modules/StatusBars.lua`
- Modify: `dev/tests/run.lua`

**Interfaces:**
- New settings are `radialEnabled = false`, `layout = "minimap"`, `playerFrameStat = "xp"`, `thickness = 4`, `radiusOffset = -2`, and `strata = "BACKGROUND"`.
- The options page exposes enable, layout, portrait stat, ring thickness, a signed radius offset, and frame strata; the portrait selector is relevant only in PlayerFrame layout.
- Legacy settings (`enabled`, width/height, XP/reputation text, rested text, quest preview, and Edit Mode positions) are ignored; radial activation reads only `radialEnabled`.

- [x] **Step 1: Write failing settings and non-interference tests** asserting the new defaults, prior saved `enabled = true` does not activate the feature, toggle/layout/stat/geometry changes refresh the overlay, and native bar/text properties remain unchanged.
- [x] **Step 2: Run `lua dev/tests/run.lua`** and confirm failures on legacy settings behavior and the removed controls.
- [x] **Step 3: Replace the old customization UI and remove replica, text-hook, quest-preview, native sizing, alpha, and LibEditMode paths**; retain only radial settings and event-driven rendering.
- [x] **Step 4: Run `lua dev/tests/run.lua`** and confirm all new and existing suite tests pass.

### Task 5: Final integration checks

**Files:**
- Modify only files identified by failures in Tasks 1–4.

- [x] **Step 1: Run `lua dev/tests/run.lua`** from the zTweaks directory and require the full suite to pass.
- [x] **Step 2: Run `luac -p Modules/StatusBars.lua Options.lua dev/tests/run.lua`** and require no syntax errors.
- [ ] **Step 3: In-game check** radial API and fallback capability where possible, both layouts at two UI scales, rested/non-rested XP colors, each reputation standing color, tooltip contents, and minimap/portrait interaction. Deferred: no live game client is available in the implementation environment.
- [x] **Step 4: Review the final diff against the approved spec** and remove any remaining obsolete horizontal customization code or controls.
