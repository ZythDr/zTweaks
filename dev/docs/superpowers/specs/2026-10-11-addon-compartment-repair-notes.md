# Addon Compartment: UI repair and remaining work (2026-10-11)

The initial Codex implementation was reviewed after an in-game screenshot showed controls escaping the Blizzard Settings panel and no readily visible zTweaks launcher.

## Repair applied

- `Modules/AddonCompartmentOptions.lua`: controls beyond the master toggles now live within a clipped, resizable `ScrollFrame`. Its scroll child has a finite height, and Included / Available retain their own bounded scroll lists. The status and detail messages are width-constrained, labels are non-wrapping inside list rows, and horizontal positions respond to the panel width.
- `Modules/AddonCompartment.lua`: the launcher uses a visible 28×28 gear icon and opaque background, is parented to the minimap cluster or a stable parent rather than inside the map, and has explicit HIGH strata. It anchors beside Blizzard's native trigger if the native frame is positioned, otherwise near the minimap border.
- `Modules/AddonCompartment.lua`: the popup has an opaque background and border, as opposed to floating unbacked text over the game world.
- `Modules/AddonCompartment.lua`: exact manual names containing `Minimap` are no longer rejected wholesale; only actual UI control frames are forbidden.
- `dev/tests/run.lua`: new regression test covers the dedicated options scroll area, external launcher placement, popup background and the manual-frame name case.

`texlua dev/tests/run.lua .` passes 70 boundary tests, but these tests use a fake WoW API and do not validate layout, textures, input, security/taint or runtime callbacks in the Forever beta client.

## Still incomplete; do not call the original design complete

- Blizzard-registered entries are recognized but marked unverified and disabled inside zTweaks' custom menu. Their native entries remain accessible. Retail's programmatic callback convention passes `(button, {buttonName = mouseButton}, menu)` to `entry.func`, but actual Forever behavior must be checked before forwarding safely. TOC-based registrations can be different.
- Automatic unification of independent Blizzard compartment entries with matching minimap buttons has not been implemented. The existing code only merges LibDBIcon/LDB during their own discovery path and supports manual merge overrides. Implement deterministic owner/name matching conservatively and preserve distinct actions.
- The popup is not yet scrollable for exceptionally long lists.
- The module needs a live in-game check with zTweaks radial minimap bars, Blizzard default UI, LibDBIcon plugins, LDB-only objects, protected buttons, loading addons after login and after reload.
- Consider a more intuitive GUI for merge selection (two explicit selection pickers instead of a raw source ID textbox) after core functionality is verified.

## Initial in-game checks

1. Enable the module and `/reload`. The new 28px gear icon should appear beside Blizzard's compartment icon or near the minimap border. It should still be visible after closing the settings window.
2. Click the gear icon. A dark, bordered shortcut menu should open; standalone LDB / imported unprotected minimap actions should remain clickable.
3. Open `/ztweaks`, navigate to Addon Compartment and verify that the bottom manual-registration controls are reachable *inside* the scrollable settings area at normal and reduced UI scales.
4. Verify Blizzard's original compartment still opens functional native entries. Do not hide it as part of this repair.
5. Test `/run local b=_G.zTweaksAddonCompartmentTrigger; print('zTweaks launcher', b and b:IsShown(), b and b:GetParent() and b:GetParent():GetName())` if the new icon is still invisible.
