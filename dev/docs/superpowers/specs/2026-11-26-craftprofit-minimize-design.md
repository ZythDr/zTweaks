# CraftProfit Minimize Button

## Intent

Add a Misc Tweaks feature that frees space by minimizing CraftProfit's docked profit summary while keeping its `CraftProfit` titlebar available to restore the panel.

## Design

- Add a `miscTweaks` module and a Misc Tweaks settings page with an enable checkbox, enabled by default so the requested control is available immediately.
- Add a small minimize/restore button to CraftProfit's dock titlebar. Minimize hides the summary body and reduces the dock to its titlebar; restore returns the dock to its current full size.
- Keep minimized state for the current UI session. Reapply it when CraftProfit repositions or resizes the dock. Do not modify CraftProfit files or settings.
- When CraftProfit is not loaded or has not created its dock, the feature does nothing until it becomes available.

## Approaches

- A toggle beside the profession Create button would hide the entire dock, but occupies Blizzard's crafting controls area.
- A titlebar minimize button keeps the control next to the panel and leaves a narrow restore handle. This is the user's selected approach.

## Scope

Add the module to the addon's TOC and Settings navigation, handle CraftProfit loading and dock relayouts, and keep the existing CraftProfit panel behavior when Misc Tweaks is disabled.
