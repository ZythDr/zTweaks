# zTweaks

A standalone, modular quality-of-life addon for WoW Forever (Camelot,
interface 16001). It has no EllesmereUI dependency and bundles LibEditMode for
the FPS counter's Edit Mode handle.

## Vendor List View

Enabled by default. Open `/ztweaks` or Settings → AddOns → zTweaks → Vendor List
to change the list layout. Search and all item filters are available directly
in the vendor window's Filter dropdown, including expandable equipment-slot filters.

The original merchant window, footer, repair controls and tabs stay in place.
Compact rows keep the current single-line arrangement; Relaxed rows add more
height and a larger icon. Both use Blizzard's item art and quality colors, and
show stock, stack size, gold prices and alternate currencies. Unusable rows get
a soft red tint; sold-out rows are muted. Search is a case-insensitive literal
match on item names. The Usable and In Stock checkboxes filter the displayed
results.

The Filter dropdown can hide unusable or sold-out items, recipes for professions
the character has not learned, class-restricted items, and selected equipment
slots. Profession recipe types use item data already exposed by the client. Class
tooltip checks are only queued when that filter is enabled, run in small batches,
and cache per item. Search filters cached names and does not scan tooltips.

Purchases, modified clicks, dragging, purchase-quantity selection and stack
splitting use Blizzard's merchant handlers. The renderer creates only enough rows for the visible list
and one partial row, reuses them while scrolling, and unregisters its vendor
events when the merchant closes. There is no per-frame update loop.

## Crafting

Settings → AddOns → zTweaks → Crafting controls recipe-list styling. Enabled by
default, it colors recipe names by skill-up difficulty and replaces the skill-up
marker with an uncropped crafted-item icon using Blizzard's textured,
quality-tinted item frame. A separate setting enables the solid square quality
border. Output icons remain visible on trivial recipes even when Blizzard hides
the skill-up control; item data is requested only when an output's icon, link,
or quality is not yet available.

## Edit Mode Tweaks

Settings → AddOns → zTweaks → Edit Mode Tweaks controls the native FPS counter
handle and mouseover opacity for Blizzard's action bars, micro menu, and bag
bar. The handle is available in Edit Mode while the Ctrl+R FPS counter is
visible. Its padded selection can magnetically align with nearby Blizzard Edit
Mode frames when snapping is enabled, and a checkbox in the FPS handle menu can
disable this counter's snapping. If LibEditMode cannot initialize, hold
Shift while dragging the native counter. Fade groups are opt-in and restore
their original alpha on hover; the shared opacity slider defaults to 30%.

## Cooldown Manager Bars

Optional and disabled by default. Settings → AddOns → zTweaks → Cooldown Manager
Bars contains an enable toggle and **Grow upward from the bottom** toggle.
When enabled, existing Blizzard `BuffBarCooldownViewer` rows are compacted in
their native Cooldown Manager order, starting at the bottom (up) or top (down)
of their Edit Mode viewer. Hidden rows consume no space. Blizzard supplies the
artwork, tracking and timer text; zTweaks only adjusts bar frame anchors.

The module attaches to the existing viewer/pool and hooks visibility and layout
changes; it has **no permanent OnUpdate** or polling scan. It never reads aura
duration, sorts on secret values, reparents protected frames, or modifies the
Cooldown Manager's saved layout. Edit Mode retains the original slot preview;
disabling restores Blizzard's original grid arrangement.

**Combat behavior:** WoW Forever reports the tracked-bar viewer and tested
bar frames as unprotected. zTweaks now compacts those bars as buffs appear or
expire **during combat** as well as out of combat. Before moving a bar in
combat, it checks protection on the viewer and every active visible bar;
protected changes are deferred until `PLAYER_REGEN_ENABLED`. Frame positions
are only written if they differ from the requested stack. Actual combat-time
compatibility, Blizzard layout interaction, and taint still require in-game
testing. If layout becomes unstable, disable this module to restore Blizzard's
native arrangement after combat.

## Addon Compartment

This optional module is disabled by default and integrates into **Blizzard's actual
Addon Compartment**, including its numbered minimap button and native dropdown
styling, instead of creating an additional cogwheel button or popup.

Settings → AddOns → zTweaks → Addon Compartment provides Included and
Not in compartment lists, search, ordering, custom labels, manual Frame / LDB entries,
source merging and visibility preferences. Standalone LDB objects begin in
Available. Included Blizzard entries retain their original Blizzard callbacks;
imported launchers are added as native-style menu descriptors. A matching
minimap/LDB source is merged into one existing Blizzard entry when its identity
is unambiguous. LibDBIcon and matching LibDataBroker objects are tracked as
separate sources but present as a single shortcut. Unlinked LDB-only plugins
remain available for manual inclusion by default, to avoid crowding the menu.
The displayed name can use the native Blizzard entry or identified addon TOC
title, independently of the action. Icons prefer a working Blizzard icon,
then the original minimap-button artwork, then a broker icon, with an optional
TOC IconTexture fallback. A question-mark icon does not take priority over
usable artwork from another source. Temporary native icon changes are restored
when the module is disabled. Ambiguous duplicates can still be merged manually.

The list panels have dark, bounded backdrops and scroll independently within
Blizzard's settings window. Compartment inclusion and minimap button visibility
are independent: an entry can be in both places, either place, or neither.
Moving an entry into **Not in compartment** never restores its original
minimap button. Enabling **Hide imported original minimap buttons** changes
only the default visibility for identified compatible addon buttons, never
Blizzard's clock or protected UI controls. Selecting an entry exposes an
independent **Show original minimap button** checkbox; checking or clearing it
explicitly overrides the global default, and **Default** clears the override.
Disabling the module restores zTweaks-owned hiding and native registrations.

The addon discovers shortcuts at login, during a bounded number of one-shot
post-login refreshes, when other addons register/finish loading, and when the
native compartment button is hovered. There is no permanent OnUpdate scan.
Imported custom shortcuts use the owning addon's TOC title when it can be
resolved from `C_AddOns.GetAddOnInfo`, otherwise a cleaned frame identifier.
Both imported LDB names and Blizzard's native entry names remain configurable.

Leatrix Plus compatibility: some versions of **Enhance minimap** replace
nonstandard shortcuts with frames named `LeaPlusCustomIcon_<original button>`.
zTweaks strips that wrapper prefix when resolving the owning addon and tracks
buttons in a small bounded minimap-container hierarchy. If an imported button
is shown again by another addon, a per-button `OnShow` hook re-applies hiding;
there is no global frame loop. If both addons attempt to control visibility
continuously, turn off Leatrix Plus' own minimap button management (rather than
disabling all of Leatrix Plus). Individual visibility exceptions are set independently for each
entry in zTweaks' configuration.

The main zTweaks Settings page contains buttons to jump directly into every
module. It also lets each character choose **Account-wide** or **This character**
settings, with the previous global settings preserved when switching profiles.
Switching scopes reloads the UI because modules hold references to their
settings tables. The first switch to character settings copies the global
configuration; subsequent switches reuse that character's saved configuration.
The addon declares both `SavedVariables: zTweaksDB` and
`SavedVariablesPerCharacter: zTweaksCharDB`.

**Compatibility warning:** Forever's Addon Compartment is an internal Blizzard
implementation, and this module currently filters its `registeredAddons` table
in-place. It reuses original entry tables and callbacks and restores them on
disable, but this is not a documented public filtering API. Test in the Forever
client for taint, native count updates, click and tooltip fidelity, late addon
registration and combat restrictions. If the Blizzard menu cannot be updated,
zTweaks restores the full list and does not hide original shortcut buttons.
The local Lua tests do not verify that in-game behavior.

Layout inspiration:
- EllesmereUI's vendor list, inspected as a reference without modifying it.
- [GnomishVendorShrinker](https://github.com/vaniron/MoP-GnomishVendorShrinker),
  used as a compact-layout reference; its legacy APIs and libraries are not used.

## Minimap Status Bars

In **zTweaks → Status Bars**, enable **Radial Status Bars** and choose a visual
style. **Classic Glow** is the default. **Modern Satin** uses solid XP and
reputation arcs with a bronze rim, a recessed track, and an illuminated tip.
The style, gain animation, and endpoint settings apply without a reload.
Thickness and strata work with either style. Ring placement follows the minimap,
and the coordinate label adjusts to the thickness at the bottom of the ring.
In Edit Mode, select **Minimap** to see the **zTweaks Status Bars** panel beneath
the mover settings when the Status Bars module is enabled.

To check Modern Satin in game, watch an XP gain and a reputation gain, then
compare the two arcs near the top of the minimap at high progress. Check the
bottom seam with both arcs available and with only one visible. Try a different
minimap scale and ring thickness, then check the LFG eye, zoom buttons, and
day/night indicator. Switch back to Classic Glow and toggle the rings off and on
to check that animations and coordinate placement reset cleanly.

## Structure

- `Core.lua`: saved settings and module initialization.
- `Modules/VendorList.lua`: list rendering, search, layout and vendor controls.
- `Modules/VendorFilters.lua`: cached profession and class rules.
- `Modules/Crafting.lua`: recipe difficulty colors and crafted-item icons.
- `Modules/EditModeTweaks.lua`: FPS counter placement and mouseover fading.
- `Modules/CooldownBars.lua`: optional tracked-bar growth and gap compaction.
- `Modules/AddonCompartment.lua`: optional source discovery, shortcut menu,
  conservative source visibility and preference handling.
- `Modules/AddonCompartmentOptions.lua`: searchable Included / Available lists
  and manual source controls for Addon Compartment.
- `Libs/LibEditMode/`: namespaced [LibEditMode source](https://github.com/p3lim-wow/LibEditMode/commit/550a52e7a0a56649d962c3fa2ceccaf50c3c77ed), copied unchanged with its license.
- `Modules/LootRolls.lua`: optional LootPop-style roll frames, group choices,
  safe previews and an Edit Mode mover; no LootPop dependency.
- `Modules/LootFeed.lua` and `Modules/LootFeedStyles.lua`: an independent,
  two-style feed for item, gold, currency, Honor and reputation gains, with
  pooled rows, quality filtering and an Edit Mode mover; no LootPop or
  RPGLootFeed dependency.
- `Options.lua`: native Blizzard module subcategories and `/ztweaks` / `/zt`.
- `zTweaks_Camelot.toc`: game manifest for WoW Forever.
- `Media/`: textures used by the addon.
- `dev/`: test runners, asset tools, and design notes. You can omit this folder from an in-game installation.

New features belong in separate files under `Modules/`, with their own settings
and initialization registered through the addon namespace.

## Validation

Loot Rolls is **off by default**. After `/reload`, use `/zt loot` and enable
**Loot Roll Frames** for real rolls. Disable LootPop's Need / Greed bars first
(its feed and reminders can remain enabled). `/zt loot test` shows three dummy
rolls even while the module is disabled; clicks only dismiss those previews.
`/zt loot clear` removes previews without touching live rolls. Previews expire
after about 20 seconds. Both `/zt` and `/ztweaks` open the zTweaks settings.

Use Edit Mode to move the Loot Rolls anchor and select its overlay for scale,
width, growth direction, frame strata, a **Test mode** checkbox and a shortcut
to its enable toggle. Frame strata defaults to High. Test mode shows the same
looping dummy rolls that previously appeared automatically, even while the
module is disabled; it turns off when Edit Mode closes or the mover is hidden.
`/zt loot test` remains a separate, expiring preview; `/zt loot clear` does not
remove Test mode previews or live rolls.

The **zTweaks Movers** checkbox list docks beside the top right of the HUD Edit
Mode window (or its left side when the right side has insufficient room).
It controls Edit Mode visibility for Loot Feed, Loot Rolls, FPS Counter,
Battle.net Toast and Shard Transfer Alert as those movers become available. Unchecking a row
hides its handle and preview without disabling the gameplay feature or hiding
actual notifications. Choices are remembered using the current zTweaks settings
scope. The panel uses its own controls and does not modify Blizzard's checkbox
registry or WIM's panel.
Use the **zTweaks** button opposite the Layout dropdown to show or hide the
list without changing any mover choices. The list's open/closed state is also
remembered. Larger white labels and checkboxes sit inside a padded panel sized
to its contents.
The **zTweaks Options** button at the bottom closes Edit Mode and opens the
main zTweaks settings page.

Positions are saved per Edit Mode layout. The compact frames use Blizzard's
loot-toast artwork: a beveled border tinted by item quality, a framed item
icon, an inset name panel, native roll buttons and a recessed yellow timer.

Loot Feed is **off by default**. Use `/zt feed` and enable it, or open its mover
in Edit Mode to choose **Style 1 - RPG** or **Style 2 - Blizzard**, left/right
layout, frame strata, scale, width, 1–10 visible rows, minimum item quality, a
1–10 second display duration, growth direction, and **Test mode**. Frame strata
defaults to Low. Style 1 uses a black
gradient with no row border and a brightened quality-colored LootToast icon
frame. Style 2 uses a dark fill inset inside a copper tooltip-style border,
with the same brightened quality-colored icon frame. Both styles show a thin
quality-colored timer line, fade in quickly and fade out over one second. The
right layout mirrors the icon and text, reverses the gradient and timer line,
and colors gold, silver and copper separately in money gains. Item names are a
little smaller and quantity/details are larger for readability at reduced scale.

The feed shows your normal, stacked, pushed, created, bonus-roll and roll-won
item awards, plus gold, currency, Honor and reputation gains. Identical items
merge by item ID whether visible or waiting in the queue. Their total updates,
and the display timer resets; queued entries start their timer only when they
become visible. Live loot keeps FIFO order and moves ahead of queued manual test
samples when a slot opens. Feed Test mode repeatedly simulates the weapon,
Linen Cloth, gold, Merchant's Favor, Honor and Stormwind reputation through the
normal timer, queue and fade behavior. It stops when switched off, when Edit
Mode closes, or when the mover is hidden. `/zt feed test` remains a separate
one-shot sample and `/zt feed clear` removes that sample. Blizzard loot toasts
remain unchanged, and the **Loot Feed** mover can be toggled in the zTweaks
Movers panel.

The zTweaks History view lives inside Blizzard's existing `/loot` window. While
history tracking is enabled, `/loot` opens the combined History list by default;
the **Loot Rolls** tab switches to Blizzard's original group-roll history. Open
History directly with `/lh`, `/zt history`, the Loot History settings button,
or by clicking a Loot Feed item. Click a row to expand its source, location,
timestamp and, for group rolls, player choices and roll values. Compact controls
filter all entries, personal loot or group rolls; filter by quality; and search
item names and source information. Clearing zTweaks History leaves Blizzard's
original Loot Rolls data untouched. Shift-clicking a feed item still inserts
its link in chat.

Tracking starts enabled and works with either loot display turned off. Poor and
common personal items last for the current session. Uncommon+ personal items
and all group-roll records are saved per character for seven days by default.
Choose one, three, or seven days in **Settings → AddOns → zTweaks → Loot
History**. The module setting scope follows your usual zTweaks profile; loot
records themselves always remain character-specific.

Loot Rolls offers three styles, selectable under `/zt loot` or in its Edit Mode
popup. **Style 1 - Blizzard** is the existing default. **Style 2 - Compact**
uses a quality-colored timer in a copper-tinted Blizzard tooltip-style frame;
its item icon is taller than the bar and overlaps the bar's left edge. **Style
3 - Minimal** keeps the icon, name and buttons above a long quality-colored
timer with the same native border, without a full-panel background. All
styles use a quality-tinted slice of the loot-toast frame around the item
image. Styles reuse the same roll frames and countdowns; switching does not
reset a roll or its choices. Item names, bind labels and roll counts use a
slightly larger font with the game's thin outline.

For live roll validation, test Need, Greed, Pass and eligible Disenchant;
accept and decline a bind-on-pickup confirmation; check group counts/tooltips,
two copies of the same drop, expiry, and `/reload` during a roll. Confirm that
disabling the module restores default frames for pending rolls. The enabled
module checks for stray native popups five times per second; the check stops
when disabled. Automated checks cannot prove taint-free behavior in the game.

From this directory: `lua dev/tests/run.lua .` (also runs with LuaJIT).
The boundary checks cover row reuse, source indices after scrolling, buyback,
alternate currencies, split-stack cancellation, search, filters, both layouts,
event coalescing, crafting icons and border modes, FPS positioning and fallback,
fade state transitions, and option controls. They cannot
verify actual in-game art, secure UI behavior or Forever-specific tooltip data.

The Addon Compartment boundary checks cover native registry filtering and
restoration, Blizzard click callback preservation, synthetic LDB descriptors,
minimap/clock visibility safeguards, late registration and hover refresh,
TOC-based names, character-profile isolation, navigation shortcuts,
pending/manual registrations, combat deferral, ordering, merging, bounded list
panels and optional-library fallback.
The Cooldown Manager Bars checks cover growth order, visibility compaction,
Edit Mode behavior, live combat stacking, protected-frame deferral, redundant-position avoidance, disabled-state restoration, and no OnUpdate.
Live Forever testing is still required for Blizzard's internal registry and
actual dropdown display, taint, click and tooltip fidelity and late registrations.

For the first in-game check, verify that Ctrl+R still toggles the native FPS
counter, move it in Edit Mode, then test each fade toggle and the opacity slider
both out of combat and in combat. Enable zTweaks with EllesmereUI and other
merchant replacement addons disabled; test a large vendor, a limited-stock
item, a stack purchase, a currency vendor, a recipe vendor, a class-restricted
item and buyback. Try both vendor layouts and toggle the filters. Restart the
game if the addon folder has not appeared in the addon list.
