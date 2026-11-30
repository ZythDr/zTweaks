# zTweaks Loot Feed Design

**Date:** 2026-11-20  
**Status:** Approved by user  
**Target:** World of Warcraft: Forever (Camelot), `Interface: 16001`

## Intent

Add an optional, lightweight loot feed to zTweaks. It should make acquired items easier to notice and read while matching the two requested visual references: RPGLootFeed's compact, quality-accented rows and LootPop's simple item rows, adapted to use Blizzard-style borders and textures consistent with zTweaks loot rolls.

## Goals

- Show all item awards to the player, not only loot-roll wins: normal and multiple item pickups, pushed items, created/crafted items, bonus-roll items, and loot-roll wins.
- Also show gained gold, currencies, Honor, and faction reputation.
- Merge repeat pickups of the same item while its row is visible and show the accumulated quantity.
- Queue rows that exceed the visible-row limit. Merge repeated pickups into queued rows too, and start their display timer only after promotion to a visible slot.
- Provide two preset styles with shared feed contents and behavior:
  - **Style 1 — RPG:** RPGLootFeed-inspired translucent black horizontal gradient, no per-row border, and a brighter quality-colored LootToast border around the item icon.
  - **Style 2 — Blizzard:** LootPop-like compact rows with a dark fill inset inside the frame, Blizzard tooltip-style copper outer border, and a quality-colored LootToast icon border.
- Reuse zTweaks' `LibEditMode` mover integration and `EditModeVisibility` checklist. Add an Edit Mode **Test mode** checkbox. For Loot Rolls, it shows the existing looping roll previews; for Loot Feed, it repeatedly sends sample gains through the normal queue and timed-row path. Stop the feed simulation when Test mode is switched off, Edit Mode closes, or its mover is hidden. Samples cover a weapon, reagent, gold, a named currency, Honor, and reputation.
- Keep customization deliberately small: enable toggle, style, left/right layout, frame strata (Low by default), 1–10 visible rows, minimum item quality, display duration from 1 to 10 seconds, scale, width, and growth direction. Manual and simulated samples are capped independently; they do not delete live entries, and queued live loot is promoted ahead of manual samples outside test mode.
- Add frame-strata dropdowns to both Loot Feed and Loot Rolls movers. Default Feed to Low and Loot Rolls to High; keep each Edit Mode selection handle at Dialog strata or higher so it remains reachable.
- Fade rows in over 0.12 seconds and out over one second. Show a thin quality-colored timer line along each row's bottom edge.
- In right layout, mirror the icon and text, reverse the RPG gradient and timer-line direction, and color gold, silver, and copper amounts by denomination.
- Keep the RPG gradient black; slightly reduce item-name text and enlarge quantity/detail text so scaled rows remain readable.
- Add a test preview and an options shortcut from the mover.

## Non-goals

- Do not replace, hide, or restyle Blizzard's loot-toast frames.
- Do not show party members' loot, experience, item prices, or auction-house data.
- Do not add dependencies on LootPop, RPGLootFeed, or third-party libraries beyond the LibEditMode already bundled in zTweaks.
- Do not reproduce either addon’s code or copy its artwork. Use the local implementations as behavioral and visual references only.

## Existing project fit

- `Core.lua` owns module settings and calls module initialization and settings-change hooks.
- `Modules/LootRolls.lua` demonstrates saved positions per Edit Mode layout, style/scale/width/growth controls, test previews, and a mover-options shortcut.
- `Modules/EditModeVisibility.lua` automatically lists registered movers in the single-column **zTweaks Movers** panel.
- LootPop's installed `Feed.lua` demonstrates localized loot-chat format matching and short-lived rows. RPGLootFeed's installed `ItemLoot` and `LootDisplay` show quality-accented item rows.

## Chosen approach

Build a self-contained event-driven row queue in a new `Modules/LootFeed.lua`. It will parse Blizzard's localized self-loot format strings from `CHAT_MSG_LOOT`, including normal, multiple, pushed, created, bonus-roll, and roll-won formats. Correlate roll events with roll-won and normal self-loot chat, while keeping repeated reports from the same source as separate awards. Pushed, created, and bonus-roll formats display directly so unrelated awards of the same item cannot join a roll group. Prefer a readable event quantity; if it arrives after a chat fallback, correct the row only while its original row instance remains active. Ignore event-only awards whose quantity remains unreadable. Use `CHAT_MSG_MONEY` for money, positive currency deltas from `CURRENCY_DISPLAY_UPDATE`, and localized chat events for Honor and reputation gains. Do not hook Blizzard toast frames.

The alternative was to restyle Blizzard's existing toast frames. That would tie the two distinct layouts to Blizzard's fixed toast structure and make the feed interact more deeply with other loot UI addons, so the independent queue better fits the requested styles and existing zTweaks module pattern.

## Defaults and behavior

- Module defaults to **disabled** so enabling it is an explicit choice and avoids surprise duplicate notifications alongside Blizzard's own toasts.
- Start with Style 1 — RPG, scale `1.0`, width `320`, minimum quality set to Any, left layout, rows growing upward, 6 visible rows, and a 6-second display duration. Visible rows are configurable from 1 to 10, and duration from 1 to 10 seconds. Pending entries use data-only records and queue FIFO; samples do not delete live entries, and live loot is promoted ahead of manual samples.
- Item names use item-quality colors; icons use a quality edge. Duplicate item pickups merge by item ID while visible or queued, update their total, and refresh their display timer when visible. A queued row's timer starts on promotion.
- Rows fade in over 0.12 seconds and fade out over one second. A thin quality-colored timer line drains along the bottom edge.
- Currency gains merge by currency ID; gold and Honor gains merge into one row while visible; reputation gains merge by faction.
- Rows are pooled and reused. Fade/update work runs only while rows are visible.
- Save mover placement per active Edit Mode layout. Register the mover as **Loot Feed** so it appears in the zTweaks Movers list and can be hidden there.
- Test mode defaults off. When enabled in Edit Mode and the mover is visible, cycle representative sample gains at a pace based on configured duration and visible-row count. Simulated rows use the normal queue, display timers, fade-in/out, and timer-line behavior; turning test mode off removes the simulated rows without changing live loot.

## Files and integration

- Create `Modules/LootFeed.lua` for event parsing, row creation/pooling, rendering, preview rows, settings, and LibEditMode registration.
- Create `Modules/LootFeedStyles.lua` for the two preset render layouts, loaded before `LootFeed.lua`.
- Add both files to `zTweaks_Camelot.toc` before `Options.lua`.
- Add the **Loot Feed** Settings category and enable/test controls to `Options.lua`; add its category to `ns.settingsCategories` and the landing-page module list.
- Extend `/zt` with `/zt feed`, `/zt feed test`, and `/zt feed clear` shortcuts.
- Update `README.md` and bump the addon version.

## Constraints and verification

- Keep the implementation compatible with the addon's current Forever client target and existing event/secret-value guards.
- Use Blizzard UI textures and the copper tooltip-border treatment already established in `Modules/LootRollStyles.lua` for Style 2.
- Do not add or run tests. Before handoff, perform Lua syntax checks and inspect the changed files and TOC order. The user can verify both styles, positioning, item-source coverage, and Edit Mode preview behavior in the game client.

## Builder decisions

- Use only self-loot chat formats; other players' loot is outside this feed's scope.
- Keep gold and currency support enabled together with item loot; avoid fine-grained category toggles.
- Use a six-visible-row default and six-second default lifetime, with repeated pickups refreshing the same row. Limit manual and Edit Mode samples to six entries each.
- In right layout, mirror icon and text placement, reverse the RPG gradient and timer line, and use standard gold, silver, and copper colors for money amounts.
- Let the existing zTweaks Options and Edit Mode patterns determine control placement and visual conventions.
