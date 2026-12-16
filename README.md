# zTweaks

A standalone, modular quality-of-life addon for WoW Forever. It bundles
LibEditMode for its Edit Mode mover integrations, including the FPS counter,
Loot Rolls, Loot Feed and Loot Log.

## Features at a glance

- **Vendor List:** compact or relaxed rows, search, filters, stock details and
  alternate-currency prices.
- **Crafting:** skill-up difficulty colors and crafted-item icons in recipe lists.
- **Edit Mode Tweaks:** move the native FPS counter and fade selected Blizzard
  frames while they are idle.
- **Cooldown Manager Bars:** compact Blizzard's tracked buff bars while keeping
  their native appearance and ordering.
- **Addon Compartment:** organize Blizzard and addon shortcuts in the native
  minimap menu.
- **Status Bars:** show XP and reputation as radial bars around the minimap.
- **Loot Rolls:** replace default group-roll popups with configurable frames.
- **Loot Feed:** show item, money, currency, Honor and reputation gains in a
  separate feed.
- **Loot Log:** review personal pickups and group-roll history across sessions.
- **Waylaid Costs:** estimate crate material costs and search for crate or
  Craftsman's Writ materials.
- **WorldMap Pins:** share Blizzard map pins with group members who use zTweaks.
- **Misc Tweaks:** toggle the CraftProfit summary from the crafting window.

Detailed descriptions of the modules follow.

## Vendor List View

Enabled by default. Use `/zt vendor list` or select Vendor List after opening zTweaks Settings
to open its options. Search and all item filters are available directly
in the vendor window's Filter dropdown, including expandable equipment-slot filters.

Hover a sale item and click the star on its icon to save it as a favorite.
Favorites are saved per character and follow the item across vendors. **Show
favorites only** in the Filter dropdown works alongside search and other filters.

Under **Prioritize items**, choose which items rise to the top. By default the
list shows favorites first, then reagents for tracked recipes, then reagents
for the selected recipe. Favorites are tinted gold and other prioritized
reagents are tinted teal. Search and stock filters still control which items
are visible.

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

When all priorities are enabled, selected recipe reagents come first, followed
by tracked recipe reagents and favorites. A favorited reagent keeps its star and
uses the reagent highlight. Recipe matches are highlighted even with their sort
priorities disabled. The Vendor List settings in `/zt` let you set the color and
opacity for favorites and recipe reagents independently.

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

With Vendor List enabled, known vendor reagents show a small bag near the
right side of the row. The bag lines up with CraftProfit's price text when
space allows. A glowing bag means the current vendor has the reagent in stock.
Click it to search that vendor's list. **Show Vendor Reagent Indicators**
toggles the bags in the Crafting settings.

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

**Combat behavior:** zTweaks compacts those bars as buffs appear or
expire **during combat** as well as out of combat. Before moving a bar in
combat, it checks protection on the viewer and every active visible bar;
protected changes are deferred until `PLAYER_REGEN_ENABLED`. Frame positions
are only written if they differ from the requested stack. Actual combat-time
compatibility depends on WoW Forever's UI behavior. If layout becomes unstable,
disable this module to restore Blizzard's native arrangement after combat.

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
disable, but this is not a documented public filtering API. If the Blizzard
menu cannot be updated, zTweaks restores the full list and does not hide
original shortcut buttons.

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

## Waylaid Costs

The optional Waylaid Costs module adds estimated prices beside Waylaid Supply
crate requirements when price data is available. It can use TradeSkillMaster or
Auctionator, choose a preferred source, and add search controls for finding the
cheapest crate materials and Craftsman's Writ materials at the Auction House.

## Loot Rolls

The optional Loot Rolls module replaces Blizzard's group-roll popups with
configurable roll frames for Need, Greed, Disenchant and Pass. Choose a visual
style, size, width, growth direction and frame strata, and position the frames
in Edit Mode. Per-item choices can be saved for later rolls. Blizzard still
handles bind-on-pickup confirmations; disable other roll-frame replacements
such as LootPop before enabling this module.

## Loot Feed

The optional Loot Feed shows item pickups, money, currency, Honor and reputation
gains in a separate feed, leaving Blizzard's loot toasts unchanged. It supports
two visual styles, left- or right-sided rows, quality filtering, adjustable
duration and size, and Edit Mode positioning. Repeated item awards are combined
and the feed can be previewed from its settings.

## Loot Log

The Loot Log adds zTweaks history to Blizzard's existing loot window, alongside
the native group-roll history. It records personal item pickups and group-roll
results, supports search and filters, and retains eligible records across
sessions for a configurable period. Identical personal pickups can be grouped;
group-roll records stay separate. History is saved per character.

## WorldMap Pins

Open `/zt pins` to configure sharing. Turn on the circular **Map Pin Sharing**
button on the world map, then place a Blizzard map pin with Ctrl-click or the
native Map Pin button. Party, raid and instance group members running zTweaks
receive the pin through addon messages.

By default, incoming pins appear in chat as clickable Blizzard links. Enable
**Automatically accept shared map pins** to place them immediately when the
game allows it. **Protect manually placed map pins** keeps your personal pin
and sends incoming pins to chat while it is active.

The optional **Share current map pin** mouse binding sends the current pin from
the map canvas, even when automatic broadcasting is off. Shift-clicking a
native pin opens chat and inserts its link if chat was closed, using your
normal chat channel.

## Misc Tweaks

When CraftProfit is installed, this module adds a button beside the crafting
window's Create button to hide or show CraftProfit's summary panel.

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
- `OptionsWindow.lua` and `Modules/VendorListOptions.lua`: standalone settings window and Vendor List page.
- `Options.lua`: Blizzard Settings launcher, module page registration and slash command routing.
- `zTweaks_Camelot.toc`: game manifest for WoW Forever.
- `Media/`: textures used by the addon.
- `dev/`: development tools and documentation; excluded from packaged releases.

New features belong in separate files under `Modules/`, with their own settings
and initialization registered through the addon namespace.

## Commands

Use `/zt` or `/ztweaks` to toggle the movable settings window. Use
`/zt vendor list` to go directly to Vendor List. The sidebar opens every module inside the same window. `/zt loot` opens Loot Rolls settings,
`/zt feed` opens Loot Feed settings, and `/lh` or `/zt history` opens the Loot
Log. Loot Roll and Loot Feed previews are available from their settings and
Edit Mode controls.

## License

zTweaks's original code is distributed under the MIT License in `LICENSE`.
Bundled LibEditMode files are provided under their own terms in
`Libs/LibEditMode/LICENSE.txt`. LibEditMode is by Adrian L Lange, and its
upstream source is [available here](https://github.com/p3lim-wow/LibEditMode/commit/550a52e7a0a56649d962c3fa2ceccaf50c3c77ed).
