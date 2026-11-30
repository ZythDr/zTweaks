# CraftProfit Minimize Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a Misc Tweaks module with a titlebar button that minimizes CraftProfit's dock to its `CraftProfit` titlebar and restores it on demand.

**Architecture:** The new module watches for CraftProfit, attaches to its exported `UI.DockFrame` creation function, and adds one control to the dock titlebar. A session-only minimized flag hides the CraftProfit panel visually and holds the dock at titlebar height through future layout changes. A Misc Tweaks Settings page controls the module.

**Tech Stack:** Lua, WoW Forever UI frame APIs, Blizzard Settings API.

**Spec:** [2026-11-26-craftprofit-minimize-design.md](../specs/2026-11-26-craftprofit-minimize-design.md)

## Global Constraints

- Leave CraftProfit's files and saved settings untouched.
- Make the feature available when CraftProfit loads after zTweaks or creates its dock later.
- Keep minimized state for the current UI session; restore its full panel geometry when expanded.
- Default Misc Tweaks to enabled, and keep the button unobtrusive in CraftProfit's titlebar.

## Review Focus

- CraftProfit absent or loading late: no errors or stray controls; attach once its exported dock API exists.
- Dock created on a later recipe: the minimize control appears on the new dock.
- Recipe selection or dock resizing while minimized: the summary stays hidden and the titlebar remains at 42 UI units high, matching CraftProfit's current 30-unit header offset plus 12-unit bottom inset.
- CraftProfit hides or moves the summary out of its dock: restore its alpha and do not leave a detached or invisible summary.
- Misc Tweaks disabled while minimized: restore the normal panel and hide the zTweaks control.

---

### Task 1: Add the Misc Tweaks CraftProfit minimizer

**Files:**
- Create: `Modules/MiscTweaks.lua`
- Modify: `zTweaks_Camelot.toc`
- Modify: `Options.lua`

**Interfaces:**
- Consumes: `CraftProfit.UI.DockFrame(panel, form)`, `panel.cpDock`, and the `CraftProfitPanelDock` title container when available.
- Produces: `ns.modules.miscTweaks`, its `enabled` setting, and the Misc Tweaks Settings category.

- [ ] Register `miscTweaks` with `enabled = true`; initialize an event frame that attaches immediately when CraftProfit is already loaded and on `ADDON_LOADED` otherwise.
- [ ] Hook `CraftProfit.UI.DockFrame` and attach a single minimize/restore button to each returned dock's titlebar; label the button with a compact state icon and a tooltip describing the action.
- [ ] In minimized state, keep the CraftProfit panel shown but set its alpha to zero, resize the dock to 42 UI units, and hook dock size changes to remember CraftProfit's requested full height while preserving the minimized height.
- [ ] In restored state, restore panel alpha and the latest requested dock height, then clear `panel.cpGeometry` so CraftProfit can recalculate layout.
- [ ] Handle Misc Tweaks being disabled by restoring any minimized panel and hiding the zTweaks button; leave CraftProfit's own show/hide decisions intact.
- [ ] Add `Modules\MiscTweaks.lua` to the TOC before `Options.lua`, and add a Misc Tweaks Settings category, landing-page row, and enable checkbox in `Options.lua`.
- [ ] Run `luac -p Modules/MiscTweaks.lua Options.lua` (or an equivalent per-file parse check) and inspect the final changed-file list. Do not add or run tests for this change.
