return function(ns, test, eq, event, flush, frame, lib)
    UnitName = function() return 'Test Player' end
    GetLootRollItemInfo = function(id)
        if id == 99 then return nil end
        return 'icon', 'Test item', 1, 3, id == 42, true, true, false, nil, nil, 2, 100
    end
    GetLootRollTimeLeft = function() return 30000 end
    GetLootRollItemLink = function() return '|Hitem:123:0|h[Test item]|h' end
    GetActiveLootRollIDs = function() return {} end
    test('lootCommandsAndPreviewDoNotRollOrTakeOver', function()
        local rolls = assert(ns.LootRolls, 'Loot Rolls module must be loaded')
        eq(SLASH_ZTWEAKS2, '/zt')
        local calls = 0
        RollOnLoot = function() calls = calls + 1 end
        SlashCmdList.ZTWEAKS('loot test')
        eq(rolls.Count(), 3)
        eq(ns:GetSettings('lootRolls').enabled, false)
        local bar = rolls.bars[1]
        eq(bar.buttons.need.count:GetText(), 1)
        eq(bar.buttons.greed.count:GetText(), 2)
        bar.buttons.need.scripts.OnClick(bar.buttons.need)
        eq(calls, 0, 'preview must never submit a real roll')
        eq(rolls.Count(), 2)
        SlashCmdList.ZTWEAKS('loot test')
        eq(rolls.Count(), 3, 'retesting replaces only previews')
        SlashCmdList.ZTWEAKS('loot clear')
        eq(rolls.Count(), 0)
        local category
        local oldOpen = Settings.OpenToCategory
        Settings.OpenToCategory = function(id) category = id end
        SlashCmdList.ZTWEAKS('')
        assert(zTweaksOptionsWindow:IsShown())
        eq(category,nil,'/zt must not open Blizzard Settings')
        SlashCmdList.ZTWEAKS('loot')
        eq(zTweaksOptionsWindow.activeKey, 'lootRolls')
        eq(category,nil)
        Settings.OpenToCategory = oldOpen
    end)

    test('lootRollLifecycleRestoresNativeFramesAndConfirmation', function()
        local rolls = assert(ns.LootRolls)
        local native = frame('GroupLootFrame1', UIParent)
        local child = frame(nil, native)
        native.rollID = 41
        native:SetAlpha(.7); native:EnableMouse(true); child:EnableMouse(true)
        UIParent:RegisterEvent('START_LOOT_ROLL')
        UIParent:RegisterEvent('CONFIRM_LOOT_ROLL')
        GetFramesRegisteredForEvent = function() return UIParent end
        local opened, submitted = {}, {}
        GroupLootFrame_OpenNewFrame = function(id) opened[#opened + 1] = id end
        RollOnLoot = function(id, kind) submitted[#submitted + 1] = {id, kind} end
        ns:SetEnabled('lootRolls', true)
        event('START_LOOT_ROLL', 41, 30000)
        eq(rolls.Count(), 1)
        eq(UIParent.events.START_LOOT_ROLL, nil)
        eq(UIParent.events.CONFIRM_LOOT_ROLL, true, 'keep the native confirmation handler')
        flush()
        eq(native:GetAlpha(), 0)
        eq(child:IsMouseEnabled(), false)
        native:SetAlpha(1); child:EnableMouse(true)
        rolls.watch.scripts.OnUpdate(rolls.watch, .21)
        eq(native:GetAlpha(), 0, 'watch must catch a native popup becoming visible again')
        eq(child:IsMouseEnabled(), false)
        local bar = rolls.bars[1]
        eq(bar.buttons.disenchant:IsEnabled(), false)
        bar.buttons.need.scripts.OnClick(bar.buttons.need)
        eq(submitted[1][1], 41); eq(submitted[1][2], 1)
        event('START_LOOT_ROLL', 42, 30000)
        local bop = rolls.bars[2]
        bop.buttons.greed.scripts.OnClick(bop.buttons.greed)
        eq(bop.choice, nil, 'BoP click waits for confirmation before claiming a choice')
        event('CANCEL_LOOT_ROLL', 41)
        eq(rolls.Count(), 1)
        event('START_LOOT_ROLL', 99, 30000)
        for i = 1, 6 do flush() end
        eq(opened[#opened], 99, 'missing item data falls back to the game')
        event('START_LOOT_ROLL', 99, 30000)
        event('CANCEL_LOOT_ROLL', 99)
        local before = #opened
        for i = 1, 6 do flush() end
        eq(#opened, before, 'cancelled retries cannot reopen a roll')
        ns:SetEnabled('lootRolls', false)
        eq(rolls.Count(), 0)
        eq(UIParent.events.START_LOOT_ROLL, true)
        eq(native:GetAlpha(), .7, 'restore original native opacity')
        eq(child:IsMouseEnabled(), true)
        eq(opened[#opened], 42, 'disabling hands active rolls back to Blizzard')
        eq(rolls.watch:GetScript('OnUpdate'), nil)
        native:Hide()
    end)

    test('lootChoicesAndEditModeSettings', function()
        local rolls = assert(ns.LootRolls)
        LOOT_ROLL_NEED = '%s has selected Need for: %s'
        LOOT_ROLL_GREED = '%s has selected Greed for: %s'
        ns:SetEnabled('lootRolls', true)
        event('START_LOOT_ROLL', 51, 30000)
        event('START_LOOT_ROLL', 52, 30000)
        event('CHAT_MSG_LOOT', 'Jake Bidle has selected Need for: |Hitem:123:0|h[Test item]|h')
        eq(rolls.bars[1].buttons.need.count:GetText(), 1)
        event('CHAT_MSG_LOOT', 'Jake Bidle has selected Need for: |Hitem:123:0|h[Test item]|h')
        eq(rolls.bars[2].buttons.need.count:GetText(), 1, 'same-item drops track separate choices')
        event('CHAT_MSG_LOOT', 'Tamsin has selected Greed for: |Hitem:123:0|h[Test item]|h')
        eq(rolls.bars[1].buttons.greed.count:GetText(), 1)
        ns:SetSetting('lootRolls', 'rollGrow', 'DOWN')
        eq(rolls.bars[2]:GetPoint(1), 'TOPLEFT')
        assert(lib.frameSettings[rolls.anchor], 'mover must offer configuration')
        assert(lib.frameButtons[rolls.anchor], 'mover must link to the module toggle')
        lib.positionCallbacks[rolls.anchor](rolls.anchor, 'Modern', 'CENTER', 17, 29)
        eq(rolls.settings.positions.Modern.x, 17)
        event('CANCEL_ALL_LOOT_ROLLS')
        eq(rolls.Count(), 0)
        ns:SetEnabled('lootRolls', false)
        eq(rolls.anchor:IsShown(), false, 'disabled idle module must not leave an Edit Mode overlay')
    end)

    test('lootHistoryUpdatesStayOnOneDrop', function()
        local rolls = ns.LootRolls
        C_LootHistory = {GetSortedInfoForDrop = function()
            return {itemHyperlink = 'item:123', rollInfos = {{playerName = 'Jake Bidle', state = 1}}}
        end}
        ns:SetEnabled('lootRolls', true)
        event('START_LOOT_ROLL', 61, 30000)
        event('START_LOOT_ROLL', 62, 30000)
        event('LOOT_HISTORY_UPDATE_DROP', 10, 1)
        event('LOOT_HISTORY_UPDATE_DROP', 10, 1)
        eq(rolls.bars[1].buttons.need.count:GetText(), 1)
        eq(rolls.bars[2].buttons.need.count:GetText(), '', 'repeated history must not copy one choice onto another drop')
        event('LOOT_HISTORY_UPDATE_DROP', 10, 2)
        eq(rolls.bars[2].buttons.need.count:GetText(), 1)
        event('CANCEL_ALL_LOOT_ROLLS')
        ns:SetEnabled('lootRolls', false)
        C_LootHistory = nil
    end)

    test('lootRetryRecoveryConflictAndSecretValues', function()
        local rolls = ns.LootRolls
        local opened = {}
        GroupLootFrame_OpenNewFrame = function(id) opened[#opened + 1] = id end
        ns:SetEnabled('lootRolls', true)
        event('START_LOOT_ROLL', 99, 30000)
        ns:SetEnabled('lootRolls', false)
        eq(opened[#opened], 99, 'pending rolls must be returned on disable')
        local before = #opened
        ns:SetEnabled('lootRolls', true)
        for i = 1, 6 do flush() end
        eq(rolls.Count(), 0, 'old callbacks must not create rolls after reenabling')
        eq(#opened, before)
        GetActiveLootRollIDs = function() return 71, 72 end
        event('PLAYER_ENTERING_WORLD')
        eq(rolls.Count(), 2, 'recover legacy list form of active rolls')
        local secret = {}
        issecretvalue = function(value) return value == secret end
        event('START_LOOT_ROLL', secret, 30000)
        event('CHAT_MSG_LOOT', secret)
        eq(rolls.Count(), 2)
        event('CANCEL_ALL_LOOT_ROLLS')
        GetActiveLootRollIDs = function() return {} end
        issecretvalue = nil
        ns:SetEnabled('lootRolls', false)
        local oldAddons = C_AddOns
        C_AddOns = C_AddOns or {}
        local oldLoaded = C_AddOns.IsAddOnLoaded
        C_AddOns.IsAddOnLoaded = function(name) return name == 'LootPop' end
        LootPopDB = {rolls = true}
        ns:SetEnabled('lootRolls', true)
        eq(rolls.active, false, 'never compete with enabled LootPop roll frames')
        eq(rolls.watch:GetScript('OnUpdate'), nil)
        LootPopDB.rolls = false
        ns:SetSetting('lootRolls', 'rollScale', 1.1)
        eq(rolls.active, true, 'LootPop feed can stay enabled when its rolls are off')
        ns:SetEnabled('lootRolls', false)
        C_AddOns.IsAddOnLoaded = oldLoaded
        C_AddOns = oldAddons
        LootPopDB = nil
    end)

    test('lootPreviewTimersExpireAndReuseCleanFrames', function()
        local rolls = ns.LootRolls
        local oldTime = GetTime
        local now = 100
        GetTime = function() return now end
        rolls.Test()
        local preview = rolls.bars[1]
        now = 121
        for i = #rolls.bars, 1, -1 do
            local bar = rolls.bars[i]
            bar.scripts.OnUpdate(bar, .1)
        end
        eq(rolls.Count(), 0, 'previews expire without game events')
        eq(rolls.anchor:IsShown(), false)
        rolls.Test()
        eq(rolls.Count(), 3)
        eq(rolls.bars[3].buttons.need.count:GetText(), '', 'pooled counts must not leak between items')
        assert(preview == rolls.bars[1] or preview == rolls.bars[2] or preview == rolls.bars[3], 'reuse released frames')
        rolls.ClearTests()
        GetTime = oldTime
    end)

    test('lootEditModeLoopsPreviewsAndKeepsMoverAboveControls', function()
        local rolls = ns.LootRolls
        ns:SetEnabled('lootRolls', false)
        local oldTime = GetTime
        local now = 100
        GetTime = function() return now end
        rolls.Test()
        lib.editing = true
        lib.callbacks.enter()
        eq(rolls.Count(), 3, 'Edit Mode previews must work without enabling real roll replacement')
        local selection = lib.frameSelections[rolls.anchor]
        local function belowMover(f)
            assert(selection:GetFrameLevel() > f:GetFrameLevel(), 'mover must render and receive clicks above every roll control')
            for _, child in ipairs({f:GetChildren()}) do belowMover(child) end
        end
        for _, bar in ipairs(rolls.bars) do belowMover(bar) end
        for cycle = 1, 4 do
            now = now + 25
            for i = #rolls.bars, 1, -1 do
                local bar = rolls.bars[i]
                bar.scripts.OnUpdate(bar, .1)
                assert(bar.timer:GetValue() > 0, 'Edit Mode countdown must restart')
            end
            eq(rolls.Count(), 3)
            eq(rolls.anchor:IsShown(), true)
        end
        local preview = rolls.bars[1]
        preview.buttons.need.scripts.OnClick(preview.buttons.need)
        eq(rolls.Count(), 3, 'Edit Mode previews cannot be dismissed by a roll click')
        lib.editing = false
        lib.callbacks.exit()
        eq(rolls.Count(), 0)
        eq(rolls.anchor:IsShown(), false)
        rolls.Test()
        eq(rolls.Count(), 3)
        now = now + 25
        for i = #rolls.bars, 1, -1 do
            local bar = rolls.bars[i]
            bar.scripts.OnUpdate(bar, .1)
        end
        eq(rolls.Count(), 0, 'slash previews must still expire after leaving Edit Mode')
        GetTime = oldTime
    end)

    test('lootManualPreviewAndSettingsCannotRemoveEditModeMover', function()
        local rolls = ns.LootRolls
        ns:SetEnabled('lootRolls', false)
        local oldTime = GetTime
        local now = 100
        GetTime = function() return now end
        lib.editing = true
        lib.callbacks.enter()
        SlashCmdList.ZTWEAKS('loot test')
        eq(rolls.Count(), 6, 'manual previews remain independent of Edit Mode previews')
        now = 125
        for i = #rolls.bars, 1, -1 do
            local bar = rolls.bars[i]
            bar.scripts.OnUpdate(bar, .1)
        end
        eq(rolls.Count(), 3, 'manual previews expire while Edit Mode previews continue')
        SlashCmdList.ZTWEAKS('loot clear')
        eq(rolls.Count(), 3)
        ns:SetSetting('lootRolls', 'rollScale', 1.2)
        eq(rolls.Count(), 3, 'changing settings must retain Edit Mode previews')
        eq(rolls.anchor:IsShown(), true)
        lib.editing = false
        lib.callbacks.exit()
        eq(rolls.Count(), 0)
        eq(rolls.anchor:IsShown(), false)
        GetTime = oldTime
    end)

    test('lootStylesSwitchWithoutResettingLiveRolls', function()
        local rolls = ns.LootRolls
        eq(rolls.settings.style, 1, 'existing profiles keep the current default appearance')
        ns:SetEnabled('lootRolls', true)
        event('START_LOOT_ROLL', 81, 30000)
        local bar = rolls.bars[1]
        bar.timer:SetValue(12345)
        for _, style in ipairs({2, 3, 1}) do
            ns:SetSetting('lootRolls', 'style', style)
            eq(rolls.bars[1], bar, 'style switches reuse the active roll frame')
            eq(bar.rollID, 81)
            eq(bar.timer:GetValue(), 12345, 'style switching preserves the countdown')
            eq(bar.buttons.disenchant:IsEnabled(), false)
            eq(bar.style, style)
        end
        event('CANCEL_LOOT_ROLL', 81)
        ns:SetEnabled('lootRolls', false)
    end)

    test('lootStyleSelectorUpdatesPreviewsAndEditModeGeometry', function()
        local rolls = ns.LootRolls
        rolls.Test()
        local first = rolls.bars[1]
        ns:SetSetting('lootRolls', 'style', 2)
        eq(rolls.Count(), 3, 'disabled module previews survive style changes')
        eq(rolls.bars[1], first)
        local compactHeight = first:GetHeight()
        ns:SetSetting('lootRolls', 'style', 3)
        assert(first:GetHeight() > compactHeight, 'minimal layout leaves room for a separate timer')
        local settings = lib.frameSettings[rolls.anchor]
        local styleControl
        for _, control in ipairs(settings) do if control.name == 'Style' then styleControl = control end end
        assert(styleControl, 'Edit Mode needs a style selector')
        eq(#styleControl.values, 3)
        styleControl.set('Modern', 1)
        eq(rolls.settings.style, 1)
        assert(zTweaksLootRollStyle, 'native Loot Rolls settings need a style selector')
        rolls.ClearTests()
        lib.editing = true; lib.callbacks.enter()
        ns:SetSetting('lootRolls', 'style', 2)
        local _, _, _, _, offset = rolls.bars[2]:GetPoint(1)
        eq(math.abs(offset), rolls.bars[1]:GetHeight() + 5, 'mover stacking follows selected style height')
        ns:SetSetting('lootRolls', 'style', 1)
        lib.editing = false; lib.callbacks.exit()
    end)
end
