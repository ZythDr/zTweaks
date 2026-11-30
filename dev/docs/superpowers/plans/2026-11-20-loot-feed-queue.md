# Loot Feed Queue and Layout Implementation Plan

> **For agentic workers:** Execute natively in this workspace. Keep changes within the existing loot-feed module and its docs.

**Goal:** Add a configurable visible-row limit with FIFO overflow, short fades, a remaining-time bar, left/right mirroring, and denomination-colored money.

**Architecture:** `LootFeed.lua` owns visible and queued row state, promotion, timing, and Edit Mode settings. `LootFeedStyles.lua` places icons/text/timer bars and mirrors the RPG gradient. Pending entries are lightweight records; visible UI rows are acquired only when promoted.

**Tech Stack:** Lua, WoW Forever (`Interface: 16001`), the existing zTweaks saved-settings and LibEditMode patterns.

**Spec:** `dev/docs/superpowers/specs/2026-11-20-loot-feed-queue-design.md`

## Global Constraints

- Keep the feed disabled by default and preserve all current loot, currency, Honor, reputation, quality-filter, and preview behavior.
- Keep the visible-row count between 1 and 10, default 6; start each queued row's duration when it becomes visible.
- Merge repeated items by item ID in both visible rows and the queue; reset the visible row's timer on repeated loot.
- Keep **Grow upward** independent of the new **Left / Right** layout setting.
- Fade in over 0.12 seconds and fade out over 1 second after the configured display duration.
- Do not add or run tests. Validate Lua syntax and inspect changed settings/docs/TOC instead.

## Review Focus

- Lowering and raising the visible-row limit preserves FIFO order and does not discard queued entries.
- Edit Mode previews remain prioritized; exiting Edit Mode removes preview entries and promotes queued real loot.
- Duplicate item reports update a queued or visible row once, including late roll-award quantity corrections.
- Recycled rows reset timer-bar value, direction, visibility, and fade state.
- Left/right layout mirrors the icon, text alignment, gradient, and timer-bar drain direction without clipping the copper border.

---

### Task 1: Visible rows and FIFO queue

**Files:**
- Modify `Modules/LootFeed.lua`

- [x] Add `visibleRows = 6` setting and normalize it to 1–10.
- [x] Maintain a FIFO of pending data entries separately from visible frame rows; merge matching keys in either collection.
- [x] Promote queued entries when a visible slot is freed, starting their display timer at promotion; preserve FIFO for live loot.
- [x] Keep Edit Mode samples ahead of live rows and clear queued samples when Edit Mode closes or its mover is hidden. Promote live loot ahead of queued manual samples.
- [x] Reflow rows when the visible limit changes, preserving queued entries and the existing growth direction.
- [x] Add the visible-frame slider to Loot Feed Edit Mode settings.

### Task 2: Fade timing and timer progress

**Files:**
- Modify `Modules/LootFeed.lua`
- Modify `Modules/LootFeedStyles.lua`

- [x] Change fade timing to 0.12-second fade-in and 1-second fade-out.
- [x] Add a thin StatusBar at each visible row's lower edge; drain it over the row's configured display duration and empty it during fade-out.
- [x] Reset progress and fade state when a visible row is refreshed or reused; do not run countdowns for queued rows.

### Task 3: Mirrored layout and money colors

**Files:**
- Modify `Modules/LootFeed.lua`
- Modify `Modules/LootFeedStyles.lua`
- Modify `Options.lua` if the Loot Feed description needs updating

- [x] Add a Left / Right Edit Mode dropdown, default Left, while retaining the **Grow upward** checkbox.
- [x] In Right mode, place the icon at the right, right-align item names, move details to the left, reverse Style 1's gradient, and reverse the timer-bar fill.
- [x] Color gold, silver, and copper amount segments with their standard denomination colors, including the gold sample.

### Task 4: Documentation and verification

**Files:**
- Modify `README.md`
- Modify `dev/docs/superpowers/specs/2026-11-20-loot-feed-design.md`
- Modify `zTweaks_Camelot.toc`

- [x] Document queueing, visible-row and left/right settings, fades, timer progress, and denomination colors.
- [x] Bump the addon version to `0.5.0`.
- [x] Run `luac -p Modules/LootFeed.lua Modules/LootFeedStyles.lua Options.lua` and inspect the changed files and TOC load order.
