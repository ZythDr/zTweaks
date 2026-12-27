local _, ns = ...

local function RegisterAddonCompartmentEntry()
    local compartment = _G.AddonCompartmentFrame
    if not compartment or type(compartment.RegisterAddon) ~= 'function' then return end
    if ns.addonCompartmentEntry then return end

    local addonName = ns.name or 'zTweaks'
    local registered = type(compartment.registeredAddons) == 'table' and compartment.registeredAddons or {}
    for _, entry in ipairs(registered) do
        if type(entry) == 'table' and entry.addonName == addonName and entry.text == 'zTweaks' then
            ns.addonCompartmentEntry = entry
            return
        end
    end

    local entry = {
        text = 'zTweaks',
        addonName = addonName,
        icon = 'Interface\\Icons\\INV_Misc_Gear_01',
        notCheckable = true,
        registerForAnyClick = true,
        func = function(_, inputData)
            local buttonName = type(inputData) == 'table' and inputData.buttonName or inputData
            if not buttonName or buttonName == 'LeftButton' then ns:ToggleOptions() end
        end,
        funcOnEnter = function(button)
            if not GameTooltip then return end
            GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
            GameTooltip:SetText('zTweaks')
            GameTooltip:AddLine('Left-click to open or close zTweaks settings.', 1, 1, 1, true)
            GameTooltip:Show()
        end,
        funcOnLeave = function()
            if GameTooltip then GameTooltip:Hide() end
        end,
    }
    local ok = pcall(compartment.RegisterAddon, compartment, entry)
    if ok then ns.addonCompartmentEntry = entry end
end

local function AddLauncher(panel, anchor, label, key)
    local button = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
    button:SetSize(190, 24)
    button:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, -16)
    button:SetText(label)
    button:SetScript('OnClick', function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        ns:OpenOptions(key)
    end)
    return button
end

function ns:InitializeOptions()
    RegisterAddonCompartmentEntry()
    local root = CreateFrame('Frame', 'zTweaksOptions')
    local rootTitle = root:CreateFontString(nil, 'ARTWORK', 'GameFontNormalLarge')
    rootTitle:SetPoint('TOPLEFT', 16, -16)
    rootTitle:SetText('zTweaks')
    local rootDescription = root:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    rootDescription:SetPoint('TOPLEFT', rootTitle, 'BOTTOMLEFT', 0, -10)
    rootDescription:SetPoint('RIGHT', root, 'RIGHT', -16, 0)
    rootDescription:SetJustifyH('LEFT')
    rootDescription:SetText('Lightweight improvements for the Blizzard UI. You can also open zTweaks with /zt.')
    AddLauncher(root, rootDescription, 'Open zTweaks Settings', 'overview')

    local parentCategory = Settings.RegisterCanvasLayoutCategory(root, 'zTweaks')
    Settings.RegisterAddOnCategory(parentCategory)
    self.settingsCategories = {root = parentCategory}

    ns:RegisterOptionsModule('vendorList', 'Vendor List',
        'Search, filter, and browse merchant items with adjustable row sizing.')
    ns:RegisterOptionsModule('crafting', 'Crafting',
        'Color recipes by skill-up difficulty and show uncropped icons for crafted items.')
    ns:RegisterOptionsModule('editModeTweaks', 'Edit Mode Tweaks',
        'Move the native FPS counter in Edit Mode and configure visibility for each selected Blizzard frame.',
        'edit-mode-frame-fading-v1.2')
    ns:RegisterOptionsModule('statusBars', 'Status Bars',
        'Add radial XP and reputation progress rings with optional hiding of Blizzard’s horizontal bars.')
    ns:RegisterOptionsModule('comboPlates', 'Combo Plates',
        'Show Rogue and Cat Form Druid combo points on the current hostile target’s nameplate.',
        'comboPlates-v1.1')
    ns:RegisterOptionsModule('cooldownBars', 'Cooldown Manager Bars',
        'Keep Blizzard tracked buff bars together, growing upward or downward without replacing their artwork.')
    ns:RegisterOptionsModule('lootRolls', 'Loot Rolls',
        'Compact Need / Greed roll frames with group choices and an Edit Mode mover.')
    ns:RegisterOptionsModule('lootFeed', 'Loot Feed',
        'A compact feed for item, gold, currency, Honor and reputation gains, with two visual styles and an Edit Mode mover.')
    ns:RegisterOptionsModule('lootHistory', 'Loot Log',
        'Browse your character’s item pickups and group roll results.')
    ns:RegisterOptionsModule('addonCompartment', 'Addon Compartment',
        'Build a configurable minimap shortcut menu from safe Blizzard, LDB, LibDBIcon, and manual sources.')
    ns:RegisterOptionsModule('worldMapPings', 'WorldMap Pins',
        'Share native personal map pins with your group and choose how to receive them.')
    ns:RegisterOptionsModule('miscTweaks', 'Misc Tweaks',
        'Small, standalone quality-of-life improvements.')
    ns:RegisterOptionsModule('waylaidCosts', 'Waylaid Costs',
        'Show the estimated cost of Waylaid Crate materials and search crate or Craftsman’s Writ materials at the Auction House.')
    local UI = ns.OptionsUI

    ns:RegisterOptionsPage('miscTweaks', function(page)
        page.layout:Heading('Auction House')
        UI.Check(page, 'zTweaksAuctionSaleSoundEnabled', 'Play a sound when an auction sells',
            'auctionSaleSoundEnabled', 'Play a native coin sound when one of your auctions sells.')
        local soundDropdown = UI.Choice(page, 'zTweaksAuctionSaleSoundChoice', 'Notification sound',
            'auctionSaleSound', {{'random', 'Random'}, {'coin1', 'Coin 1'}, {'coin2', 'Coin 2'}},
            'Choose the sound played when one of your auctions sells.', 'auctionSaleSoundEnabled')
        local soundControl = soundDropdown:GetParent()
        soundDropdown:ClearAllPoints()
        soundDropdown:SetPoint('LEFT', soundControl, 'LEFT', 0, 0)
        soundDropdown:SetSize(148, 24)
        local preview = UI.CreateButton(soundControl, 'zTweaksAuctionSaleSoundPreview', 'Play Preview', 104,
            function() ns.modules.miscTweaks:PlayAuctionSaleSound() end)
        preview:SetPoint('LEFT', soundDropdown, 'RIGHT', 8, 0)
        UI.Tooltip(preview, 'Play Preview', 'Play the currently selected notification sound.')
        UI.Number(page, 'zTweaksAuctionSaleSoundVolume', 'Notification volume', 'auctionSaleSoundVolume',
            0, 1, .05, '%', 'auctionSaleSoundEnabled')
        local function RefreshPreview()
            preview:SetEnabled(ns:GetSettings('miscTweaks').auctionSaleSoundEnabled == true)
        end
        page:Watch('auctionSaleSoundEnabled', RefreshPreview)
        RefreshPreview()

        page.layout:Heading('Addon Tweaks')
        -- This controls the CraftProfit compatibility button, not the page's master styling.
        UI.Check(page, 'zTweaksMiscCraftProfitToggle', 'Show CraftProfit toggle beside Create', 'enabled',
            'Hide or show the CraftProfit summary using the arrow beside the crafting button.', nil, false, false)
        local enabledKey = 'auctionatorAutoscanEnabled'
        UI.Check(page, 'zTweaksAuctionatorAutoscan', 'Enable Auctionator autoscan', enabledKey,
            'Schedule an Auctionator full scan when you open the Auction House and a scan is due.')
        UI.Choice(page, 'zTweaksAuctionatorScanInterval', 'Interval between autoscans', 'auctionatorScanInterval',
            {{0, 'Every visit'}, {5, '5 minutes'}, {10, '10 minutes'}, {15, '15 minutes'},
                {30, '30 minutes'}, {60, '60 minutes'}}, nil, enabledKey)
        UI.Number(page, 'zTweaksAuctionatorCountdownDuration', 'Countdown duration',
            'auctionatorCountdownDuration', 3, 10, 1, 'sec', enabledKey)
        UI.Check(page, 'zTweaksAuctionatorBackgroundSkip', 'Click outside the countdown to skip scan',
            'auctionatorBackgroundSkip', nil, enabledKey)
        UI.Check(page, 'zTweaksAuctionatorSkipPostponesNextScan', 'Skip Scan postpones the next scan by one interval',
            'auctionatorSkipPostponesNextScan',
            'Wait one configured scan interval before showing another countdown. Outside clicks, tab clicks, and inventory shortcuts still skip only the current visit.',
            enabledKey)
        local notice = page.layout:Text('')
        local function RefreshCompatibility()
            local message = ns.AuctionatorAutoscan:GetCompatibilityNotice()
            notice:SetText(message or '')
            notice:SetShown(message ~= nil)
            page:Reflow()
        end
        page:Watch(enabledKey, RefreshCompatibility)
    end)

    ns:RegisterOptionsPage('waylaidCosts', function(page)
        UI.Check(page, 'zTweaksWaylaidCostsEnabled', 'Enable Waylaid Costs', 'enabled',
            'Show a price beside each crate requirement when a price is available.')
        local choices = {{'AUTO', 'Automatic'}, {'TSM', 'TradeSkillMaster'}, {'AUCTIONATOR', 'Auctionator'}}
        UI.Choice(page, nil, 'Price source', 'priceSource', choices)
        local priceSourceNote = page.layout:Text('')
        local function RefreshSourceNote()
            local source = ns.WaylaidCosts:GetSource()
            local name = source == 'TSM' and 'TradeSkillMaster' or 'Auctionator'
            if ns.WaylaidCosts:IsStandaloneLoaded() then
                priceSourceNote:SetText('Disable the standalone Waylaid Costs addon and reload to use zTweaks prices.')
            elseif source == 'AUTO' then
                priceSourceNote:SetText('Prefers TradeSkillMaster. Uses Auctionator when TSM has no price.')
            elseif not ns.WaylaidCosts:GetPriceLookup(source) then
                priceSourceNote:SetText(name .. ' is unavailable. Load it or select another price source.')
            else
                priceSourceNote:SetText(source == 'TSM' and 'Uses TradeSkillMaster Minimum Buyout estimates.'
                    or 'Uses Auctionator’s last recorded auction prices.')
            end
        end
        page:Watch('priceSource', function(setting)
            RefreshSourceNote()
            if setting then page:Reflow() end
        end)

        page.layout:Heading('Auction House search')
        UI.Choice(page, nil, 'Search modifier', 'searchModifier',
            {{'SHIFT', 'Shift + Right-click'}, {'ALT', 'Alt + Right-click'}, {'CTRL', 'Ctrl + Right-click'}},
            'Use this modifier with right-click on a Waylaid Crate or Craftsman’s Writ while the Auction House is open. Auctionator supports material searches.')
        UI.Check(page, 'zTweaksWaylaidSearchCheapestOnly', 'Search only the cheapest crate material', 'searchCheapestOnly',
            'Search for the full quantity of the cheapest priced bundle using the selected tooltip price source.')
    end)

    ns:RegisterOptionsPage('lootRolls', function(page)
        UI.Check(page, 'zTweaksLootRollsEnabled', 'Enable Loot Rolls', 'enabled',
            'Replace the default roll frames. Disable other roll replacements such as LootPop first. Blizzard still handles bind-on-pickup confirmation.')
        page.layout:Heading('Roll frames')
        local styles = {}
        for index, name in ipairs(ns.LootRollStyles.names) do styles[index] = {index, name} end
        UI.Choice(page, 'zTweaksLootRollStyle', 'Loot roll style', 'style', styles)
        UI.Check(page, 'zTweaksFixedRollSlots', 'Keep fixed slots', 'fixedSlots',
            'New rolls take the first free slot. Existing rolls stay in place. Blizzard-style frames still fade.')
        UI.Action(page, 'zTweaksLootRollsTest', 'Test Loot Roll Frames', 180, function() ns.LootRolls.Test() end, 'enabled')
        page.layout:Text('Use Edit Mode to position and size the roll frames. Use /zt loot clear to clear a test.')

        page.layout:Heading('Saved rolls')
        page.layout:Text('Right-click a roll choice to save it. Open an item below to change or forget it.')
        local rulesMenu = UI.Dropdown(page, nil, 'Saved rolls for this character')
        rulesMenu:SetupMenu(function(_, menu)
            local rules = ns.LootRolls.savedRules or {}
            local keys = {}
            for key in pairs(rules) do keys[#keys + 1] = key end
            table.sort(keys, function(a, b)
                if rules[a].name == rules[b].name then return a < b end
                return rules[a].name < rules[b].name
            end)
            if #keys == 0 then menu:CreateTitle('No saved rolls') end
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            local labels = {need = NEED or 'Need', greed = GREED or 'Greed',
                disenchant = DISENCHANT or 'Disenchant', pass = PASS or 'Pass'}
            for _, key in ipairs(keys) do
                local rule = rules[key]
                local item = menu:CreateButton(rule.name .. '  (' .. labels[rule.choice] .. ')')
                for _, choice in ipairs({'need', 'greed', 'disenchant', 'pass'}) do
                    item:CreateRadio(labels[choice], function() return rule.choice == choice end,
                        function() rule.choice = choice end)
                end
                item:CreateButton('Forget this item', function() rules[key] = nil end)
            end
        end)
        rulesMenu:OverrideText('Manage saved rolls')
    end)

    ns:RegisterOptionsPage('lootFeed', function(page)
        UI.Check(page, 'zTweaksLootFeedEnabled', 'Enable Loot Feed', 'enabled',
            'Show your item pickups, gold, currency, Honor and reputation gains in a separate feed. Blizzard loot toasts remain unchanged.')
        page.layout:Heading('Appearance and layout')
        local styles = {}
        for index, name in ipairs(ns.LootFeedStyles.names) do styles[index] = {index, name} end
        UI.Choice(page, 'zTweaksLootFeedStyle', 'Feed style', 'style', styles, nil, 'enabled')
        UI.Choice(page, 'zTweaksLootFeedSide', 'Feed alignment', 'feedSide',
            {{'LEFT', 'Left'}, {'RIGHT', 'Right'}}, nil, 'enabled')
        UI.Choice(page, 'zTweaksLootFeedStrata', 'Frame strata', 'feedStrata', {
            {'BACKGROUND', 'Background'}, {'LOW', 'Low'}, {'MEDIUM', 'Medium'}, {'HIGH', 'High'},
            {'DIALOG', 'Dialog'}, {'FULLSCREEN', 'Fullscreen'},
            {'FULLSCREEN_DIALOG', 'Fullscreen Dialog'}, {'TOOLTIP', 'Tooltip'},
        }, 'Choose how high the loot feed draws relative to other interface frames.', 'enabled')
        UI.Number(page, 'zTweaksLootFeedScale', 'Scale', 'feedScale', .5, 2, .1, 'x', 'enabled')
        UI.Number(page, 'zTweaksLootFeedWidth', 'Width', 'feedWidth', 240, 520, 10, 'px', 'enabled')
        UI.Number(page, 'zTweaksLootFeedRowHeight', 'Row height (%)', 'rowHeightPercent', 70, 150, 5, '', 'enabled')
        UI.Number(page, 'zTweaksLootFeedVisibleRows', 'Rows to show', 'visibleRows', 1, 10, 1, 'rows', 'enabled')
        UI.Choice(page, 'zTweaksLootFeedGrowth', 'Growth direction', 'feedGrow',
            {{'UP', 'Up'}, {'DOWN', 'Down'}}, nil, 'enabled')

        page.layout:Heading('Feed content')
        local qualityChoices = {{-1, 'Any quality'}}
        for quality = 0, 5 do
            if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
                qualityChoices[#qualityChoices + 1] = {
                    quality, _G['ITEM_QUALITY' .. quality .. '_DESC'] or ('Quality ' .. quality),
                }
            end
        end
        if ITEM_QUALITY_COLORS and (ITEM_QUALITY_COLORS[6] or ITEM_QUALITY_COLORS[7] or ITEM_QUALITY_COLORS[8]) then
            qualityChoices[#qualityChoices + 1] = {6, 'Miscellaneous'}
        end
        UI.Choice(page, 'zTweaksLootFeedMinimumQuality', 'Minimum item quality', 'minimumQuality', qualityChoices,
            'Items below this quality are omitted from the feed.', 'enabled')
        UI.Number(page, 'zTweaksLootFeedDisplayDuration', 'Display duration', 'displaySeconds',
            1, 10, 1, 'sec', 'enabled')

        page.layout:Heading('Preview')
        UI.Check(page, 'zTweaksLootFeedPreviewMode', 'Preview while in Edit Mode', 'previewEnabled',
            'Simulate incoming loot to preview the feed timer, fades, queue and layout.', 'enabled')
        UI.Action(page, 'zTweaksLootFeedTest', 'Test Loot Feed', 180, function() ns.LootFeed.Test() end, 'enabled')
        page.layout:Text('Use Edit Mode to position the feed. Use /zt feed clear to clear a test.')
    end)

    ns:RegisterOptionsPage('lootHistory', function(page)
        UI.Check(page, 'zTweaksLootHistoryEnabled', 'Enable Loot Log', 'enabled',
            'Record personal item pickups and group rolls, including rolls won by other players.')
        page.layout:Heading('History')
        UI.Choice(page, nil, 'Retention period', 'retentionDays', {{1, '1 Day'}, {3, '3 Days'}, {7, '7 Days'}})
        UI.Check(page, 'zTweaksLootHistoryMergeItems', 'Merge identical loot', 'mergeSameItems',
            'Combine consecutive identical non-roll pickups into one row. Expand it to review each pickup and timestamp.')
        page.layout:Text('Poor and common personal loot lasts this session. History is per character. The retention period also applies to group rolls.')

        page.layout:Heading('Appearance')
        UI.Choice(page, nil, 'List appearance', 'historyStyle', {{'DEFAULT', 'Default'}, {'COMPACT', 'Compact'}})

        page.layout:Heading('Idle fading')
        UI.Check(page, 'zTweaksLootHistoryFadeWhenIdle', 'Fade when idle', 'fadeWhenIdle',
            'Fade the Loot Rolls and Loot Log window while the pointer is away.')
        UI.Number(page, 'zTweaksLootHistoryIdleOpacity', 'Idle opacity', 'idleOpacity', .10, 1, .05, '%', 'fadeWhenIdle')
        UI.Number(page, 'zTweaksLootHistoryIdleDelay', 'Idle delay', 'idleDelay', 1, 10, 1, 'sec', 'fadeWhenIdle')
        UI.Check(page, 'zTweaksLootHistoryRestoreOnNewLoot', 'Restore opacity on new loot', 'restoreOnNewLoot',
            'When the history window is open, briefly restore full opacity when a new item or group roll arrives.', 'fadeWhenIdle')
        UI.Action(page, nil, 'Open Loot Log', 185, function() ns.LootHistory:Open() end, 'enabled')
    end)

    ns:RegisterOptionsPage('cooldownBars', function(page)
        UI.Check(page, 'zTweaksCooldownBarsEnabled', 'Enable Cooldown Manager Bars', 'enabled',
            'Reflow visible Blizzard tracked bars. Protected positioning is deferred during combat.')
        UI.Check(page, 'zTweaksCooldownBarsGrowUp', 'Grow upward from the bottom', 'growUp',
            'Place the first bar at the bottom. Uses the order set in Cooldown Manager.')
    end)

    ns:RegisterOptionsPage('addonCompartment', function(page)
        UI.Check(page, 'zTweaksAddonCompartmentToggle', 'Enable Addon Compartment', 'enabled',
            'Add a zTweaks minimap shortcut menu.')
        UI.Check(page, 'zTweaksAddonCompartmentHideButtons', 'Hide imported original minimap buttons', 'hideOriginalButtons',
            'Hide only included, confirmed, unprotected shortcut buttons. Available entries and unsupported buttons remain accessible.')
        UI.Check(page, 'zTweaksAddonCompartmentSourceLabels', 'Show source labels in settings', 'showSourceLabels',
            'Show source type labels in the Included and Available lists.')
        if ns.AddonCompartment and ns.AddonCompartment.CreateOptions then
            page.layout:Heading('Menu entries')
            ns.AddonCompartment:CreateOptions(page, page.layout)
        end
    end)

    ns:RegisterOptionsPage('crafting', function(page)
        UI.Check(page, 'zTweaksCraftingToggle', 'Enable Crafting Features', 'enabled',
            'Color recipes by skill-up difficulty and show each crafted item as an uncropped icon with an item-quality border.')
        page.layout:Heading('Recipe list')
        UI.Check(page, 'zTweaksCraftingSquareBorderToggle', 'Use solid square quality border', 'squareQualityBorder',
            'Use the simple square quality border instead of Blizzard’s textured item-quality frame.')
        page.layout:Heading('Reagent shortcuts')
        UI.Check(page, 'zTweaksCraftingVendorReagentToggle', 'Show vendor reagent indicators', 'vendorReagentIndicators',
            'Mark vendor-sold reagents. Click a glowing bag to find the reagent in the current vendor’s list.')
    end)

    ns:RegisterOptionsPage('editModeTweaks', function(page)
        UI.Check(page, 'zTweaksEditModeMasterToggle', 'Enable Edit Mode Tweaks', 'enabled',
            'Allow FPS and notification movers, plus per-frame visibility settings in Edit Mode.')
        page.layout:Heading('Edit Mode')
        UI.Check(page, 'zTweaksEditModeFPSToggle', 'FPS counter in Edit Mode', 'fpsInEditMode',
            'Show an Edit Mode drag handle for Blizzard’s native Ctrl+R FPS counter. If Edit Mode placement is unavailable, hold Shift while dragging the counter.')

        page.layout:Heading('Notifications')
        UI.Check(page, 'zTweaksStackNotificationsToggle', 'Stack Battle.net Toast and Shard Transfer Alert', 'stackNotifications',
            'Use the Battle.net Toast mover for both notifications. A lone notification uses the bottom slot. Set the shared scale and order in Edit Mode.')
    end)

    ns:RegisterOptionsPage('worldMapPings', function(page)
        ns:BuildWorldMapPinsOptions(page, UI)
    end)

    local STRATA_CHOICES = {
        {'BACKGROUND', 'Background'}, {'LOW', 'Low'}, {'MEDIUM', 'Medium'}, {'HIGH', 'High'},
        {'DIALOG', 'Dialog'}, {'FULLSCREEN', 'Fullscreen'},
        {'FULLSCREEN_DIALOG', 'Fullscreen Dialog'}, {'TOOLTIP', 'Tooltip'},
    }
    local function AddEditModeStatusBarControls(panel)
        local suffix = 'EditMode'
        local y = -36
        local refreshers, activeControls = {}, {}
        local function ShowWhenRingsEnabled(control)
            activeControls[#activeControls + 1] = control
        end
        local function RefreshControls(setting)
            local settings = ns:GetSettings('statusBars')
            if type(setting) == 'string' then
                if refreshers[setting] then refreshers[setting](settings) end
            else
                for _, refresh in pairs(refreshers) do refresh(settings) end
            end
            for _, control in ipairs(activeControls) do control:SetShown(settings.radialEnabled == true) end
            panel:SetHeight(settings.radialEnabled and 238 or 112)
        end
        local function AddCheckbox(name, label, setting, alwaysVisible, readChecked, toSettingValue)
            local row = CreateFrame('Frame', name .. suffix, panel, 'EditModeSettingCheckboxTemplate')
            row:SetSize(320, 32)
            row:SetPoint('TOPLEFT', 18, y)
            row.Label:SetText(label)
            function row:OnCheckButtonClick()
                local settings = ns:GetSettings('statusBars')
                local current = readChecked and readChecked(settings) or settings[setting] == true
                local checked = not current
                self.Button:SetChecked(checked)
                ns:SetSetting('statusBars', setting, toSettingValue and toSettingValue(checked) or checked)
            end
            refreshers[setting] = function(settings)
                row.Button:SetChecked(readChecked and readChecked(settings) or settings[setting] == true)
            end
            if not alwaysVisible and setting ~= 'radialEnabled' then ShowWhenRingsEnabled(row) end
            row:Show()
            y = y - 32
        end
        local function AddDropdown(name, label, setting, choices, alwaysVisible)
            local title = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightMedium')
            title:SetText(label)
            title:SetPoint('TOPLEFT', 16, y - 6)
            local dropdown = CreateFrame('DropdownButton', name .. suffix, panel, 'WowStyle1DropdownTemplate')
            dropdown:SetSize(178, 26)
            dropdown:SetPoint('TOPLEFT', 152, y)
            if not alwaysVisible then
                ShowWhenRingsEnabled(title)
                ShowWhenRingsEnabled(dropdown)
            end
            local function Refresh(settings)
                local value = settings[setting]
                for _, choice in ipairs(choices) do
                    if value == choice[1] then
                        dropdown:OverrideText(choice[2])
                        return
                    end
                end
                dropdown:OverrideText(choices[1][2])
            end
            dropdown:SetupMenu(function(_, menu)
                for _, choice in ipairs(choices) do
                    menu:CreateRadio(choice[2], function(value)
                        return (ns:GetSettings('statusBars')[setting] or choices[1][1]) == value
                    end, function(value)
                        ns:SetSetting('statusBars', setting, value)
                        Refresh(ns:GetSettings('statusBars'))
                    end, choice[1])
                end
            end)
            refreshers[setting] = Refresh
            y = y - 32
        end
        AddCheckbox('zTweaksStatusBarsToggle', 'Enable Minimap Status Bars', 'radialEnabled')
        AddCheckbox('zTweaksMinimapDayCycleToggle', 'Custom Day/Night Indicator', 'dayCycleStyle', true,
            function(settings) return settings.dayCycleStyle == 'compact' end,
            function(checked) return checked and 'compact' or 'default' end)
        AddCheckbox('zTweaksStatusBarHideNativeToggle', 'Hide Blizzard XP & Reputation Bars', 'hideNativeBars')
        AddCheckbox('zTweaksStatusBarAnimateGains', 'Animate Gains', 'animateGains')

        local label = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightMedium')
        label:SetPoint('TOPLEFT', 16, y - 8)
        label:SetText('Bar Thickness')
        local slider = CreateFrame('Frame', 'zTweaksStatusBarThicknessSlider' .. suffix, panel, 'MinimalSliderWithSteppersTemplate')
        slider:SetSize(181, 32)
        slider:SetPoint('TOPLEFT', 152, y)
        ShowWhenRingsEnabled(label)
        ShowWhenRingsEnabled(slider)
        local rightLabel = MinimalSliderWithSteppersMixin.Label.Right
        local formatters = {[rightLabel] = CreateMinimalSliderFormatter(rightLabel, function(value) return value .. ' px' end)}
        local syncing, changing
        slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
            if syncing then return end
            changing = true
            ns:SetSetting('statusBars', 'thickness', value)
            changing = nil
        end, slider)
        refreshers.thickness = function(settings)
            if changing then return end
            syncing = true
            slider:Init(settings.thickness, 4, 20, 8, formatters)
            syncing = false
        end
        y = y - 32
        AddDropdown('zTweaksStatusBarStrataButton', 'Bar Strata', 'strata', STRATA_CHOICES)
        panel:HookScript('OnShow', RefreshControls)
        RefreshControls()
        return RefreshControls
    end
    ns:RegisterOptionsPage('statusBars', function(page)
        UI.Check(page, 'zTweaksStatusBarsMasterToggle', 'Enable Status Bars', 'enabled',
            'Allow radial XP and reputation indicators and their related display settings.')
        page.layout:Heading('Visibility')
        UI.Check(page, 'zTweaksStatusBarsToggle', 'Enable minimap status bars', 'radialEnabled',
            'Show XP and reputation progress arcs around the minimap.')
        UI.Check(page, 'zTweaksStatusBarHideNativeToggle', 'Hide Blizzard XP and reputation bars', 'hideNativeBars',
            'Hide Blizzard’s horizontal XP and reputation bars and their Edit Mode movers while the minimap bars are enabled.',
            'radialEnabled')

        page.layout:Heading('Appearance')
        UI.Number(page, 'zTweaksStatusBarThicknessSlider', 'Bar thickness', 'thickness', 4, 20, 2, 'px', 'radialEnabled')
        UI.Choice(page, 'zTweaksStatusBarStrataButton', 'Bar strata', 'strata', STRATA_CHOICES, nil, 'radialEnabled')

        page.layout:Heading('Effects')
        UI.Check(page, 'zTweaksStatusBarAnimateGains', 'Animate gains', 'animateGains',
            'Ease new XP and reputation forward and briefly highlight the gain in Modern Satin.', 'radialEnabled')
        UI.Check(page, 'zTweaksStatusBarShowEndpoints', 'Show illuminated endpoints', 'showEndpoints',
            'Mark current XP, rested XP and reputation progress on the minimap bars.', 'radialEnabled')
    end)

    ns:RegisterOptionsPage('comboPlates', function(page)
        UI.Check(page, 'zTweaksComboPlatesEnabled', 'Enable Combo Plates', 'enabled',
            'Show combo points on the current hostile target’s nameplate for Rogues and Druids in Cat Form.')
        page.layout:Heading('Display')
        UI.Choice(page, 'zTweaksComboPlatesDisplayStyle', 'Display style', 'displayStyle', {
            {'individual', 'Individual'}, {'numeric', 'Numeric'},
        }, 'Choose individual combo point slots or a single numbered point for any layout.', 'enabled')
        UI.Choice(page, 'zTweaksComboPlatesLayout', 'Layout', 'layout', {
            {'topCenter', 'Top Center'},
            {'topLeft', 'Top Left'},
            {'topRight', 'Top Right'},
            {'belowCastbar', 'Below Castbar'},
            {'custom', 'Custom'},
        }, 'Choose where combo points appear on the target nameplate.', 'enabled')
        UI.Choice(page, 'zTweaksComboPlatesTheme', 'Theme', 'theme', {
            {'class', 'Class default'},
            {'rogue', 'Rogue Red'},
            {'rogueBlue', 'Rogue Blue'},
            {'druid', 'Druid'},
        }, 'Choose Rogue red, Rogue blue or Druid combo point artwork. Class default follows your character.',
            'enabled', 'comboPlates-theme-v1.1')
        UI.Check(page, 'zTweaksComboPlatesAnimate', 'Animate combo point gains', 'animate',
            'Play the class-specific acquisition effect only for newly gained combo points.', 'enabled')
        local testModeButton = UI.Action(page, 'zTweaksComboPlatesTestMode', 'Start test mode', 190, function()
            local settings = ns:GetSettings('comboPlates')
            ns:SetSetting('comboPlates', 'testMode', not settings.testMode)
        end, 'enabled')
        local function RefreshTestModeButton()
            testModeButton:SetText(ns:GetSettings('comboPlates').testMode and 'Stop test mode' or 'Start test mode')
        end
        UI.Tooltip(testModeButton, 'Combo Plates test mode',
            'Cycle a simulated 0–5 combo point count once per second on your current hostile target’s visible nameplate. This does not change your actual combo points.')
        page:Watch('testMode', RefreshTestModeButton)
        RefreshTestModeButton()

        local customHeading = page.layout:Heading('Custom layout')
        local customAnchor = UI.Choice(page, 'zTweaksComboPlatesCustomAnchor', 'Anchor point', 'customAnchor', {
            {'TOPLEFT', 'Top Left'}, {'TOP', 'Top'}, {'TOPRIGHT', 'Top Right'},
            {'LEFT', 'Left'}, {'CENTER', 'Center'}, {'RIGHT', 'Right'},
            {'BOTTOMLEFT', 'Bottom Left'}, {'BOTTOM', 'Bottom'}, {'BOTTOMRIGHT', 'Bottom Right'},
        }, 'Anchor to the matching point on the target healthbar.', 'enabled')
        local customScale = UI.Number(page, 'zTweaksComboPlatesCustomScale', 'Scale', 'customScale',
            .4, 2, .05, '%', 'enabled')
        local customX = UI.Number(page, 'zTweaksComboPlatesCustomX', 'X offset', 'customX',
            -100, 100, 1, 'px', 'enabled')
        local customY = UI.Number(page, 'zTweaksComboPlatesCustomY', 'Y offset', 'customY',
            -100, 100, 1, 'px', 'enabled')
        local customRows = {
            customAnchor:GetParent():GetParent(),
            customScale:GetParent():GetParent(),
            customX:GetParent():GetParent(),
            customY:GetParent():GetParent(),
        }
        local function RefreshCustomVisibility()
            local shown = ns:GetSettings('comboPlates').layout == 'custom'
            customHeading:SetShown(shown)
            for _, row in ipairs(customRows) do row:SetShown(shown) end
            page:Reflow()
        end
        page:Watch('layout', RefreshCustomVisibility)
        RefreshCustomVisibility()
    end)

    local dialog = EditModeSystemSettingsDialog
    if dialog and dialog.UpdateDialog and hooksecurefunc then
        local minimapOptions, refreshControls
        local function PositionMinimapStatusBarOptions()
            if ns.EditModeChildPanels then ns.EditModeChildPanels:Schedule(dialog) end
        end
        local function UpdateMinimapStatusBars(setting)
            local show = MinimapCluster and dialog.attachedToSystem == MinimapCluster
                and ns:GetSettings('statusBars').enabled
            if show and not minimapOptions then
                minimapOptions = CreateFrame('Frame', 'zTweaksMinimapStatusBarOptions', dialog)
                minimapOptions.ignoreInLayout = true
                minimapOptions:SetWidth(dialog:GetWidth())
                minimapOptions:SetFrameStrata(dialog:GetFrameStrata())
                minimapOptions:SetFrameLevel(dialog:GetFrameLevel() + 10)
                minimapOptions:EnableMouse(true)
                if ns.EditModeChildPanels then
                    ns.EditModeChildPanels:Register('status-bars-minimap', minimapOptions, dialog, 10)
                end
                local border = CreateFrame('Frame', nil, minimapOptions, 'DialogBorderTranslucentTemplate')
                border:SetAllPoints(minimapOptions)
                local title = minimapOptions:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
                title:SetPoint('TOP', 0, -12)
                title:SetText('zTweaks Status Bars')
                refreshControls = AddEditModeStatusBarControls(minimapOptions)
            end
            if minimapOptions then
                minimapOptions:SetShown(not not show)
                if show then PositionMinimapStatusBarOptions() end
            end
            if show and setting == 'radialEnabled' then
                refreshControls()
                PositionMinimapStatusBarOptions()
            end
        end
        hooksecurefunc(dialog, 'UpdateDialog', UpdateMinimapStatusBars)
        dialog:HookScript('OnShow', UpdateMinimapStatusBars)
        dialog:HookScript('OnDragStop', PositionMinimapStatusBarOptions)
        dialog:HookScript('OnSizeChanged', function()
            if minimapOptions then minimapOptions:SetWidth(dialog:GetWidth()) end
            PositionMinimapStatusBarOptions()
        end)
        dialog:HookScript('OnHide', function()
            if minimapOptions then minimapOptions:Hide() end
        end)
        ns.RefreshMinimapStatusBarOptions = UpdateMinimapStatusBars
    end

    SLASH_ZTWEAKSHISTORY1 = '/lh'
    SlashCmdList.ZTWEAKSHISTORY = function() ns.LootHistory:Open() end
    SLASH_ZTWEAKS1 = '/ztweaks'
    SLASH_ZTWEAKS2 = '/zt'
    SlashCmdList.ZTWEAKS = function(message)
        local command = (message or ''):lower():match('^%s*(.-)%s*$'):gsub('%s+', ' ')
        if command == '' then ns:ToggleOptions()
        elseif command == 'ringinfo' then ns.modules.statusBars:PrintRingGeometry()
        elseif command == 'log' or command == 'history' then ns.LootHistory:Open()
        elseif command == 'loot' then ns:OpenOptions('lootRolls')
        elseif command == 'loot test' then ns.LootRolls.Test()
        elseif command == 'loot clear' then ns.LootRolls.ClearTests()
        elseif command == 'feed' then ns:OpenOptions('lootFeed')
        elseif command == 'feed test' then ns.LootFeed.Test()
        elseif command == 'feed clear' then ns.LootFeed.ClearTests()
        elseif command == 'pins' or command == 'pings' then ns:OpenOptions('worldMapPings')
        elseif ns:OpenOptionsCommand(command) then return
        else print('zTweaks: /zt opens settings, /zt log, /zt history or /lh opens Loot Log, /zt loot opens Loot Rolls, /zt loot test|clear controls roll previews, /zt feed opens Loot Feed, /zt feed test|clear controls feed previews, and /zt pins opens WorldMap Pins.') end
    end
end
