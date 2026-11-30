# Radial Status Bars Design

## Goal

Add optional curved XP and reputation progress indicators to zTweaks while leaving Blizzard's horizontal status bars and their text untouched. The arcs should sit around the circular minimap or around the Blizzard PlayerFrame portrait, with little or no visible text and useful details available on hover.

## Approved behavior

- The feature is opt-in and draws overlays only. Enabling or disabling it never hides, resizes, recolors, reparents, or replaces Blizzard's XP and reputation bars.
- The **Minimap** layout displays two arcs around the circular Minimap: XP on the left and the watched faction's reputation on the right.
- The **PlayerFrame** layout displays one full ring around Blizzard's PlayerFrame portrait. The user chooses XP or reputation for this layout.
- The arcs display no persistent labels. Hovering an XP arc shows current/required XP, percent, and rested XP. Hovering a reputation arc shows the watched faction, standing, and current/maximum progress.
- Hover targets follow only the narrow arc bands, leaving the minimap surface and portrait controls clickable.
- XP color follows rested state: Blizzard blue while rested XP remains and Blizzard purple otherwise. Reputation progress and color follow the watched faction and `FACTION_BAR_COLORS` for its standing.
- The current zTweaks horizontal-bar width, height, custom-text, and quest-preview modifications are removed. Existing saved values are ignored safely; disabling radial bars leaves Blizzard's native horizontal behavior in control.

## Rendering

Use radial texture rendering when the current client exposes the radial texture methods (`SetRadialProgressBarPercent`, start/end offset, reverse, and feather). The current Blizzard UI schema includes a `RadialProgressBar` texture field and the generated `SimpleTextureBaseAPI` documentation describes these methods. Runtime detection is still required because zTweaks targets interface 16001/Camelot, and the local client FrameXML is not unpacked.

The radial path uses a transparent annular texture for both the track and progress fill. Two independently configured textures form the left and right half-arcs in Minimap layout; one full-ring texture is used in PlayerFrame layout. Arc offsets and direction keep XP and reputation advancing along their respective sides.

If radial texture methods are unavailable, render progress as a fixed bank of short, tangent-aligned texture segments. The minimap XP and reputation arcs use a crescent profile: thin at the top and bottom ends, widening smoothly toward the left and right sides. The single PlayerFrame ring remains uniformly thick. Reuse the same circle geometry, colors, and progress math. Allocate segment frames once per active layout and only update their shown/fractional states when data changes; do not use a per-frame update loop. Use enough segments to avoid visible stair-stepping at supported host sizes.

## Anchoring and interaction

- Minimap layout anchors a non-interactive overlay to the live `Minimap` center and dimensions. It defaults to `BACKGROUND` strata and provides a strata selector, with the arcs sitting against the rim and an adjustable signed radius offset. Default radius offset is -2 px. Recalculate geometry on host size changes, UI-scale/display changes, and Edit Mode layout changes.
- Reputation progress appears only while Blizzard's native `ReputationWatchBar` is shown; the overlay follows its show/hide state.
- PlayerFrame layout resolves the portrait bounds from Blizzard's `PlayerFrame` hierarchy and anchors a non-interactive overlay around those bounds. If the portrait cannot be found or is hidden, hide the overlay rather than drawing at a stale position.
- Arc-only hit regions are positioned beside the visible progress bands. They show the appropriate tooltip on hover and do not cover the interior map or portrait controls.
- No LibEditMode handles are added: each overlay follows the native host's position and scale.

## Data and updates

- XP fraction is `UnitXP("player") / UnitXPMax("player")`; rested color is selected from whether `GetXPExhaustion()` is positive. Clamp values to the current level range and hide the XP arc when no XP progress is applicable.
- Reputation fraction is `(current - minimum) / (maximum - minimum)` from `GetWatchedFactionInfo()`. Clamp it to 0–1. Hide that arc when no faction is watched or the API returns incomplete data.
- Update from XP, level, exhaustion/resting, faction, entering-world, host size, UI-scale, and display-size events. Coalesce event bursts through a short timer. Avoid polling.
- Tooltip content is generated from the same normalized values used by the arcs, so the visual and details remain in sync.

## Settings

The Status Bars page will provide:

- An enable toggle (off by default).
- A layout selector: **Minimap** or **PlayerFrame**.
- In PlayerFrame layout, a selector for **XP** or **Reputation**.
- Ring thickness and signed radius offset controls, applied consistently to both arcs in Minimap layout and to the single ring in PlayerFrame layout.
- Frame strata control, defaulting to `BACKGROUND` so the arcs render behind the minimap.

The current horizontal width/height sliders and custom XP/reputation text controls are removed because Blizzard's horizontal bars remain untouched. The quest XP preview control is also removed; quest prediction is not part of this radial overlay.

## Files and boundaries

- `Modules/StatusBars.lua`: replace the horizontal replica/customization path with radial host discovery, renderer selection, arc geometry, XP/reputation progress, and hover tooltips.
- `Options.lua`: replace obsolete width/height/text controls with the radial settings above.
- `Media/`: add the minimal annular texture required by the radial-texture renderer, if no suitable stock texture exists. The fallback segment renderer uses built-in solid texture regions.
- `dev/tests/run.lua`: test progress normalization, client capability fallback, both layouts, native-bar non-interference, tooltip values, and hidden/missing anchors.
- `zTweaks_Camelot.toc`: include any new media or source file only if the implementation needs one.

## Validation

Automated tests must verify API feature detection, segment fallback, mode-specific visibility, color/progress calculations, tooltip text, resizing/reanchoring behavior, and that native bar alpha, dimensions, text, and visibility are not changed. In-game validation must check both layouts at multiple UI scales, confirm that minimap/portrait clicks still work, and confirm that arcs track the circular minimap and Blizzard PlayerFrame through movement and scaling.

## Reference

- Blizzard UI schema: <https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_SharedXML/UI.xsd>
- Blizzard generated texture API: <https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua>
