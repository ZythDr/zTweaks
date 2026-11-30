# Edit Mode Tweaks Design

Date: 2026-10-07
Status: Approved conversational design; awaiting spec review

## Intent

Add a lightweight zTweaks module named **Edit Mode Tweaks**. It makes Blizzard's existing Ctrl+R FPS counter movable with an Edit Mode selection handle when the counter is shown, and adds opt-in mouseover fading for the standard action bars, micro menu, and bag bar. Keep the native FPS text and keep each feature in the module's own Lua file.

## Chosen approach

Bundle the current LibEditMode release into zTweaks, unchanged and with its license. Use its supported namespaced loading mode so zTweaks does not need a separate LibStub addon. LibEditMode's AddFrame integration uses Blizzard's Edit Mode selection template and saves frame placement through layout callbacks. Do not call Blizzard's internal EditModeManagerFrame:RegisterSystemFrame directly.

The current library release lists WoW Forever 1.60.1 support. Verify its runtime integration in the installed client before considering the feature complete. If the library cannot provide a functioning Edit Mode handle on this client, use the user's fallback: Shift-drag the native FPS counter, with no Edit Mode integration.

## Module and options

Add Modules/EditModeTweaks.lua and load it from zTweaks_Camelot.toc. Add an **Edit Mode Tweaks** options subcategory in Options.lua.

The FPS option controls whether the native FramerateFrame is available for placement in Edit Mode. The counter remains controlled by Blizzard's Ctrl+R shortcut and is not replaced or continuously reconstructed. Store counter positions per active Edit Mode layout in zTweaks SavedVariables.

Add separate toggles for mouseover fading of **Action Bars**, **Micro Menu**, and **Bag Bar**, plus one shared faded-opacity slider. Group toggles default off so the module does not change the appearance of these frames until selected. The FPS Edit Mode option defaults on. The shared opacity defaults to 30%.

## Fade behavior and runtime safety

When an enabled group is not under the mouse, apply the chosen faded opacity; restore the frame's captured normal alpha while the pointer is over the group. Use enter/leave hooks on the relevant frame roots and their interactive descendants, without per-frame polling. Handle overlapping descendants so moving between buttons does not briefly fade the whole group.

Target only the known Blizzard frame roots for these three groups, skipping missing frames safely. Do not alter action assignments, visibility, secure attributes, or frame anchoring as part of fading. Avoid direct private Edit Mode registration. If the bundled LibEditMode integration cannot initialize or expose a handle, leave the FPS counter movable only through the stated fallback path and leave fade options non-fatal.

## Validation

- Lua syntax-check the module, options, and TOC-loaded sources.
- Add focused tests for option defaults, layout-specific position save/load, mouse enter/leave alpha transitions, and disabled/missing-frame behavior.
- Confirm there is no OnUpdate polling in the module.
- In the client, verify that Ctrl+R shows the same native counter; entering Edit Mode exposes a selectable drag handle; dragging persists separately per layout; and the three fade groups respond to hovering without disrupting clicks or action-bar behavior.

## References

- [LibEditMode AddFrame API](https://github.com/p3lim-wow/LibEditMode/wiki/LibEditMode)
- [LibEditMode releases and Forever compatibility](https://www.curseforge.com/wow/addons/libeditmode/files/all)
- [LibEditMode license](https://github.com/p3lim-wow/LibEditMode/blob/master/LICENSE.txt)
