return function(ns, test, eq, frame, lib)
    test('editModeOptionsShortcutClosesEditorBeforeOpeningSettings', function()
        local visibility = ns.EditModeVisibility
        local oldManager, oldOpen = EditModeManagerFrame, Settings.OpenToCategory
        local manager = frame(nil, UIParent)
        EditModeManagerFrame = manager
        manager:SetScript('OnHide', function()
            lib.editing = false
            lib.callbacks.exit()
        end)
        lib.editing = true; lib.callbacks.enter()
        local button = assert(visibility.optionsButton, 'mover list needs an options shortcut')
        local category
        Settings.OpenToCategory = function(id)
            eq(manager:IsShown(), false, 'close Edit Mode before opening Settings')
            eq(lib.editing, false)
            eq(ns.LootRolls.Count(), 0, 'editor previews must be cleaned up')
            category = id
        end
        button.scripts.OnClick(button)
        eq(category, ns.settingsCategories.root:GetID())
        eq(visibility.panel:IsShown(), false)
        Settings.OpenToCategory, EditModeManagerFrame = oldOpen, oldManager
    end)

    test('editModeVisibilityPanelToggleDoesNotChangeMoverChoices', function()
        local visibility = ns.EditModeVisibility
        local oldManager = EditModeManagerFrame
        EditModeManagerFrame = frame(nil, UIParent)
        EditModeManagerFrame.LayoutDropdown = frame(nil, EditModeManagerFrame)
        lib.editing = true; lib.callbacks.enter()
        local toggle = assert(visibility.panelToggle, 'main Edit Mode window needs a zTweaks button')
        eq(toggle:GetText(), 'zTweaks')
        eq(toggle:GetParent(), EditModeManagerFrame)
        eq(select(2, toggle:GetPoint(1)), EditModeManagerFrame.LayoutDropdown)
        local before = visibility:IsVisible('lootRolls')
        toggle.scripts.OnClick(toggle)
        eq(visibility.panel:IsShown(), false)
        eq(visibility:IsVisible('lootRolls'), before, 'collapsing the list must not change its choices')
        visibility:EnsurePanel()
        eq(visibility.panel:IsShown(), false, 'refresh must respect a collapsed list')
        lib.editing = false; lib.callbacks.exit()
        lib.editing = true; lib.callbacks.enter()
        eq(visibility.panel:IsShown(), false, 'collapsed state must survive reopening Edit Mode')
        eq(toggle:IsShown(), true, 'main button must remain available to reopen the list')
        toggle.scripts.OnClick(toggle)
        eq(visibility.panel:IsShown(), true)
        lib.editing = false; lib.callbacks.exit()
        eq(toggle:IsShown(), false)
        lib.editing = true; lib.callbacks.enter()
        eq(toggle:IsShown(), true)
        eq(visibility.panel:IsShown(), true)
        lib.editing = false; lib.callbacks.exit()
        EditModeManagerFrame = oldManager
    end)

    test('editModeVisibilityPanelControlsOnlyMoversAndPreviews', function()
        local visibility = assert(ns.EditModeVisibility, 'mover visibility controller must load')
        local rolls = ns.LootRolls
        local oldManager = EditModeManagerFrame
        EditModeManagerFrame = frame('zTweaksTestEditModeManager', UIParent)
        local nativeSettings = {sentinel = true}
        EditModeManagerFrame.settingsCheckButtons = nativeSettings
        ns:SetEnabled('lootRolls', true)
        lib.editing = true; lib.callbacks.enter()
        assert(visibility.panel and visibility.panel:IsShown())
        eq(visibility.panel:GetParent(), EditModeManagerFrame)
        eq(select(3, visibility.panel:GetPoint(1)), 'TOPRIGHT')
        local toggle = assert(visibility.buttons.lootRolls)
        local selection = lib.frameSelections[rolls.anchor]
        toggle:SetChecked(false); toggle.scripts.OnClick(toggle)
        eq(rolls.Count(), 0, 'unchecked loot preview disappears')
        eq(selection:IsShown(), false)
        eq(ns:GetSettings('lootRolls').enabled, true, 'mover toggle must not disable gameplay feature')
        eq(ns:GetSettings('editModeVisibility').hidden.lootRolls, true)
        selection:Show()
        eq(selection:IsShown(), false, 'library reshow cannot bypass saved visibility')
        rolls:SetEditMode(true)
        eq(rolls.Count(), 0, 'Edit Mode refresh cannot recreate hidden previews')
        toggle:SetChecked(true); toggle.scripts.OnClick(toggle)
        eq(rolls.Count(), 3)
        eq(selection:IsShown(), true)
        toggle:SetChecked(false); toggle.scripts.OnClick(toggle)
        lib.editing = false; lib.callbacks.exit()
        eq(visibility.panel:IsShown(), false)
        lib.editing = true; lib.callbacks.enter()
        eq(toggle:GetChecked(), false, 'hidden choice must survive reopening Edit Mode')
        eq(rolls.Count(), 0)
        eq(EditModeManagerFrame.settingsCheckButtons, nativeSettings)
        eq(nativeSettings.sentinel, true)
        toggle:SetChecked(true); toggle.scripts.OnClick(toggle)
        lib.editing = false; lib.callbacks.exit()
        ns:SetEnabled('lootRolls', false)
        EditModeManagerFrame = oldManager
    end)

    test('editModeVisibilityHandlesLateRegistrationAndHiddenSelections', function()
        local visibility = assert(ns.EditModeVisibility)
        local oldManager = EditModeManagerFrame
        EditModeManagerFrame = frame(nil, UIParent)
        lib.editing = true; lib.callbacks.enter()
        local handle = frame(nil, UIParent)
        local gameplay = frame(nil, UIParent)
        lib:AddFrame(handle, function() end, {point = 'CENTER', x = 0, y = 0}, 'Late Test')
        ns:GetSettings('editModeVisibility').hidden.lateTest = true
        visibility:Register('lateTest', 'Late Test', handle, function()
            handle:SetShown(lib.editing and visibility:IsVisible('lateTest'))
        end)
        eq(handle:IsShown(), false)
        eq(gameplay:IsShown(), true, 'preview hiding cannot hide the real frame')
        assert(visibility.buttons.lateTest, 'late movers must appear in the open panel')
        local toggle = visibility.buttons.lateTest
        toggle:SetChecked(true); toggle.scripts.OnClick(toggle)
        eq(handle:IsShown(), true)
        eq(lib.frameSelections[handle]:IsShown(), true)
        lib.editing = false; lib.callbacks.exit()
        eq(handle:IsShown(), false)
        eq(gameplay:IsShown(), true)
        EditModeManagerFrame = oldManager
    end)

    test('editModeVisibilityPreservesActualFPSAndNotificationFrames', function()
        local visibility = ns.EditModeVisibility
        local edit = ns.modules.editModeTweaks
        local oldManager, oldBN, oldShard = EditModeManagerFrame, BNToastFrame, ShardTransferImminentFrame
        EditModeManagerFrame = frame(nil, UIParent)
        BNToastFrame = frame(nil, UIParent)
        ShardTransferImminentFrame = frame(nil, UIParent)
        edit:SetupNotificationEditModeFrames()
        edit.fpsFrame:Show()
        ns:SetSetting('editModeTweaks', 'fpsInEditMode', true)
        lib.editing = true; lib.callbacks.enter()
        for _, key in ipairs({'fps', 'BNToastFrame', 'ShardTransferImminentFrame'}) do
            local entry = assert(visibility.entries[key], 'each custom mover needs a toggle')
            local toggle = assert(visibility.buttons[key])
            toggle:SetChecked(false); toggle.scripts.OnClick(toggle)
            eq(entry.frame:IsShown(), false)
            eq(lib.frameSelections[entry.frame]:IsShown(), false)
            eq(edit.fpsFrame:IsShown(), true)
            eq(BNToastFrame:IsShown(), true)
            eq(ShardTransferImminentFrame:IsShown(), true)
            toggle:SetChecked(true); toggle.scripts.OnClick(toggle)
            eq(entry.frame:IsShown(), true)
        end
        lib.editing = false; lib.callbacks.exit()
        EditModeManagerFrame, BNToastFrame, ShardTransferImminentFrame = oldManager, oldBN, oldShard
    end)
end
