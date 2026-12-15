local _, ns = ...

local function CreateVendorHighlightOptions(panel, top)
    local heading = panel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    heading:SetPoint('TOPLEFT', 18, top)
    heading:SetText('Row colors and opacity')

    local function AddHighlight(label, key, name, x, y)
        local colorSetting, opacitySetting = key .. 'HighlightColor', key .. 'HighlightOpacity'
        local caption = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
        caption:SetPoint('TOPLEFT', x, y - 5)
        caption:SetText(label)

        local swatch = CreateFrame('Button', name .. 'Swatch', panel, 'ColorSwatchTemplate')
        swatch:SetSize(24, 24)
        swatch:SetPoint('TOPLEFT', x + 106, y)
        local function ShowColor(color)
            swatch:SetColorRGB(color[1], color[2], color[3])
        end
        swatch:SetScript('OnShow', function() ShowColor(ns:GetSettings('vendorList')[colorSetting]) end)
        swatch:SetScript('OnClick', function()
            local picker = ColorPickerFrame
            if not (picker and picker.SetupColorPickerAndShow) then return end
            local previous = ns:GetSettings('vendorList')[colorSetting]
            local function ApplyColor(color)
                ns:SetSetting('vendorList', colorSetting, color)
                ShowColor(color)
            end
            picker:SetupColorPickerAndShow({
                r = previous[1], g = previous[2], b = previous[3], hasOpacity = false,
                swatchFunc = function() ApplyColor({picker:GetColorRGB()}) end,
                cancelFunc = function() ApplyColor(previous) end,
            })
        end)

        local slider = CreateFrame('Slider', name .. 'Opacity', panel, 'OptionsSliderTemplate')
        slider:SetPoint('TOPLEFT', x + 138, y - 4)
        slider:SetWidth(74)
        slider:SetMinMaxValues(0, 1)
        slider:SetValueStep(.01)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
        local value = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
        value:SetPoint('LEFT', slider, 'RIGHT', 10, 0)
        slider:SetScript('OnValueChanged', function(_, opacity)
            local percent = math.floor(opacity * 100 + .5)
            value:SetText(percent .. '%')
            if ns:GetSettings('vendorList')[opacitySetting] ~= percent / 100 then
                ns:SetSetting('vendorList', opacitySetting, percent / 100)
            end
        end)
        local function RefreshOpacity()
            local opacity = ns:GetSettings('vendorList')[opacitySetting]
            value:SetText(math.floor(opacity * 100 + .5) .. '%')
            slider:SetValue(opacity)
        end
        slider:SetScript('OnShow', RefreshOpacity)
        ShowColor(ns:GetSettings('vendorList')[colorSetting])
        RefreshOpacity()
    end

    AddHighlight('Favorites', 'favorite', 'zTweaksVendorFavoriteHighlight', 18, top - 24)
    AddHighlight('Recipe reagents', 'reagent', 'zTweaksVendorReagentHighlight', 18, top - 56)
    AddHighlight('Unusable', 'unusable', 'zTweaksVendorUnusableHighlight', 18, top - 88)
    AddHighlight('Brighter rows', 'normal', 'zTweaksVendorNormalHighlight', 278, top - 24)
    AddHighlight('Darker rows', 'alternate', 'zTweaksVendorAlternateHighlight', 278, top - 56)
    AddHighlight('Sold out', 'soldOut', 'zTweaksVendorSoldOutHighlight', 278, top - 88)
    AddHighlight('Quantity glow', 'quantity', 'zTweaksVendorQuantityHighlight', 18, top - 120)
end

function ns:InitializeOptions()
    local root = CreateFrame('Frame', 'zTweaksOptions')
    local rootTitle = root:CreateFontString(nil, 'ARTWORK', 'GameFontNormalLarge')
    rootTitle:SetPoint('TOPLEFT', 16, -16)
    rootTitle:SetText('zTweaks')
    local rootDescription = root:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    rootDescription:SetPoint('TOPLEFT', rootTitle, 'BOTTOMLEFT', 0, -10)
    rootDescription:SetText('Choose a module to configure its quality-of-life features.')

    local parentCategory = Settings.RegisterCanvasLayoutCategory(root, 'zTweaks')
    Settings.RegisterAddOnCategory(parentCategory)

    local function CreateModulePanel(name, description)
        local panel = CreateFrame('Frame', 'zTweaks' .. name:gsub('%s+', '') .. 'Options')
        local title = panel:CreateFontString(nil, 'ARTWORK', 'GameFontNormalLarge')
        title:SetPoint('TOPLEFT', 16, -16)
        title:SetText(name)
        local note = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
        note:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -10)
        note:SetText(description)
        local category
        if Settings.RegisterCanvasLayoutSubcategory then
            category = Settings.RegisterCanvasLayoutSubcategory(parentCategory, panel, name)
        else
            category = Settings.RegisterCanvasLayoutCategory(panel, 'zTweaks - ' .. name)
            Settings.RegisterAddOnCategory(category)
        end
        return panel, category
    end

    local vendorPanel, vendorCategory = CreateModulePanel('Vendor List',
        'Search, filter, and browse merchant items with adjustable row sizing.')
    local craftingPanel, craftingCategory = CreateModulePanel('Crafting',
        'Color recipes by skill-up difficulty and show uncropped icons for crafted items.')
    local editModePanel, editModeCategory = CreateModulePanel('Edit Mode Tweaks',
        'Move the native FPS counter in Edit Mode and fade selected Blizzard frames while the pointer is away.')
    local statusBarsPanel, statusBarsCategory = CreateModulePanel('Status Bars',
        'Add radial XP and reputation progress rings with optional hiding of Blizzard’s horizontal bars.')
    local cooldownBarsPanel, cooldownBarsCategory = CreateModulePanel('Cooldown Manager Bars',
        'Keep Blizzard tracked buff bars together, growing upward or downward without replacing their artwork.')
    local lootRollsPanel, lootRollsCategory = CreateModulePanel('Loot Rolls',
        'Compact Need / Greed roll frames with group choices and an Edit Mode mover.')
    local lootFeedPanel, lootFeedCategory = CreateModulePanel('Loot Feed',
        'A compact feed for item, gold, currency, Honor and reputation gains, with two visual styles and an Edit Mode mover.')
    local historyPanel, historyCategory = CreateModulePanel('Loot Log',
        'Browse your character’s item pickups and group roll results.')
    local addonCompartmentPanel, addonCompartmentCategory = CreateModulePanel('Addon Compartment',
        'Build a configurable minimap shortcut menu from safe Blizzard, LDB, LibDBIcon, and manual sources.')
    local mapPinsPanel, mapPinsCategory = CreateModulePanel('WorldMap Pins',
        'Share native personal map pins with your group and choose how to receive them.')
    local miscPanel, miscCategory = CreateModulePanel('Misc Tweaks',
        'Optional adjustments for other addons.')
    local waylaidPanel, waylaidCategory = CreateModulePanel('Waylaid Costs',
        'Show the estimated cost of Waylaid Crate materials and search crate or Craftsman’s Writ materials at the Auction House.')
    ns.settingsCategories = {
        root = parentCategory,
        vendorList = vendorCategory,
        crafting = craftingCategory,
        editModeTweaks = editModeCategory,
        statusBars = statusBarsCategory,
        cooldownBars = cooldownBarsCategory,
        lootRolls = lootRollsCategory,
        lootFeed = lootFeedCategory,
        lootHistory = historyCategory,
        addonCompartment = addonCompartmentCategory,
        worldMapPings = mapPinsCategory,
        miscTweaks = miscCategory,
        waylaidCosts = waylaidCategory,
    }


    -- Use the existing Blizzard Settings subcategories instead of duplicating
    -- controls on the landing page. Shortcuts remain usable even when disabled.
    local modules = {
        {key = 'vendorList', name = 'Vendor List', category = vendorCategory, setting = 'enabled'},
        {key = 'crafting', name = 'Crafting', category = craftingCategory, setting = 'enabled'},
        {key = 'editModeTweaks', name = 'Edit Mode Tweaks', category = editModeCategory, setting = 'enabled'},
        {key = 'statusBars', name = 'Status Bars', category = statusBarsCategory, setting = 'enabled'},
        {key = 'cooldownBars', name = 'Cooldown Manager Bars', category = cooldownBarsCategory, setting = 'enabled'},
        {key = 'lootRolls', name = 'Loot Rolls', category = lootRollsCategory, setting = 'enabled'},
        {key = 'lootFeed', name = 'Loot Feed', category = lootFeedCategory, setting = 'enabled'},
        {key = 'lootHistory', name = 'Loot Log', category = historyCategory, setting = 'enabled'},
        {key = 'addonCompartment', name = 'Addon Compartment', category = addonCompartmentCategory, setting = 'enabled'},
        {key = 'worldMapPings', name = 'WorldMap Pins', category = mapPinsCategory, setting = 'enabled'},
        {key = 'miscTweaks', name = 'Misc Tweaks', category = miscCategory, setting = 'enabled'},
        {key = 'waylaidCosts', name = 'Waylaid Costs', category = waylaidCategory, setting = 'enabled'},
    }
    local section = root:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    section:SetPoint('TOPLEFT', root, 'TOPLEFT', 18, -80)
    section:SetText('Modules')
    local landingRows = {}
    for index, entry in ipairs(modules) do
        local row = CreateFrame('Frame', nil, root)
        row:SetPoint('TOPLEFT', root, 'TOPLEFT', 18, -94 - (index - 1) * 43)
        row:SetPoint('RIGHT', root, 'RIGHT', -18, 0)
        row:SetHeight(40)
        local label = row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
        label:SetPoint('LEFT', row, 'LEFT', 2, 0)
        label:SetText(entry.name)
        local nav = CreateFrame('Button', nil, row, 'UIPanelButtonTemplate')
        nav:SetSize(100, 24)
        nav:SetPoint('RIGHT', row, 'RIGHT', -2, 0)
        nav:SetText('Configure')
        nav:SetScript('OnClick', function() Settings.OpenToCategory(entry.category:GetID()) end)
        local state = row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
        state:SetPoint('RIGHT', nav, 'LEFT', -10, 0)
        state:SetWidth(70)
        state:SetJustifyH('RIGHT')
        local line = row:CreateTexture(nil, 'BACKGROUND')
        line:SetColorTexture(.65, .52, .30, .14)
        line:SetPoint('BOTTOMLEFT', row, 'BOTTOMLEFT', 0, 0)
        line:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', 0, 0)
        line:SetHeight(1)
        landingRows[#landingRows + 1] = {entry = entry, state = state, button = nav}
    end
    local profileTitle = root:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    profileTitle:SetPoint('TOPLEFT', root, 'TOPLEFT', 18, -94 - #modules * 43 - 14)
    profileTitle:SetText('Settings scope')
    local scopeButton = CreateFrame('Button', 'zTweaksSettingsScopeButton', root, 'UIPanelButtonTemplate')
    scopeButton:SetSize(225, 24)
    scopeButton:SetPoint('TOPLEFT', root, 'TOPLEFT', 18, -94 - #modules * 43 - 34)
    local scopeNote = root:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    scopeNote:SetPoint('TOPLEFT', root, 'TOPLEFT', 18, -94 - #modules * 43 - 68)
    scopeNote:SetPoint('RIGHT', root, 'RIGHT', -20, 0)
    scopeNote:SetJustifyH('LEFT')
    scopeNote:SetText('Account-wide shares settings across characters. Character-specific keeps a separate copy for this character. Switching reloads the UI.')
    local function RefreshHome()
        for _, row in ipairs(landingRows) do
            local entry = row.entry
            if entry.setting then
                row.state:SetText(ns:GetSettings(entry.key)[entry.setting] == true and '|cff33ff77On|r' or '|cffaaaaaaOff|r')
            else
                row.state:SetText('Multiple')
            end
        end
        scopeButton:SetText(ns:IsCharacterSettings() and 'Mode: This character' or 'Mode: Account-wide')
    end
    scopeButton:SetScript('OnClick', function()
        if not ns:SetCharacterSettings(not ns:IsCharacterSettings()) then
            scopeNote:SetText('|cffff5555Cannot switch settings during combat or without ReloadUI.|r')
        end
    end)
    root:SetScript('OnShow', RefreshHome)
    RefreshHome()

    local function Check(panel, name, label, module, setting, y, tooltip)
        local check = CreateFrame('CheckButton', name, panel, 'InterfaceOptionsCheckButtonTemplate')
        check:SetPoint('TOPLEFT', 14, y)
        check.Text:SetText(label)
        check:SetScript('OnClick', function(button)
            ns:SetSetting(module, setting, button:GetChecked() == true)
        end)
        check:SetScript('OnEnter', function()
            GameTooltip:SetOwner(check, 'ANCHOR_RIGHT')
            GameTooltip:SetText(label)
            GameTooltip:AddLine(tooltip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        check:SetScript('OnLeave', GameTooltip_Hide)
        check:SetScript('OnShow', function(button)
            button:SetChecked(ns:GetSettings(module)[setting])
        end)
        check:SetChecked(ns:GetSettings(module)[setting])
        return check
    end

    ns:BuildWorldMapPinsOptions(mapPinsPanel, Check)

    Check(miscPanel, 'zTweaksMiscCraftProfitToggle', 'Show CraftProfit toggle beside Create',
        'miscTweaks', 'enabled', -76, 'Hide or show the CraftProfit summary using the arrow beside the crafting button.')

    Check(waylaidPanel, 'zTweaksWaylaidCostsEnabled', 'Enable Waylaid Costs',
        'waylaidCosts', 'enabled', -76, 'Show a price beside each crate requirement when a price is available.')
    local priceSourceLabel = waylaidPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    priceSourceLabel:SetPoint('TOPLEFT', 18, -118)
    priceSourceLabel:SetText('Price source')
    local priceSource = CreateFrame('DropdownButton', nil, waylaidPanel, 'WowStyle1DropdownTemplate')
    priceSource:SetPoint('TOPLEFT', priceSourceLabel, 'BOTTOMLEFT', 0, -6)
    priceSource:SetSize(220, 25)
    local sourceLabels = {AUTO = 'Automatic', TSM = 'TradeSkillMaster', AUCTIONATOR = 'Auctionator'}
    local priceSourceNote = waylaidPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    priceSourceNote:SetPoint('TOPLEFT', priceSource, 'BOTTOMLEFT', 0, -12)
    priceSourceNote:SetPoint('RIGHT', waylaidPanel, 'RIGHT', -24, 0)
    priceSourceNote:SetJustifyH('LEFT')
    local function RefreshWaylaidSource()
        local source = ns.WaylaidCosts:GetSource()
        priceSource:OverrideText(sourceLabels[source])
        if ns.WaylaidCosts:IsStandaloneLoaded() then
            priceSourceNote:SetText('Disable the standalone Waylaid Costs addon and reload to use zTweaks prices.')
        elseif source == 'AUTO' then
            priceSourceNote:SetText('Prefers TradeSkillMaster. Uses Auctionator when TSM has no price.')
        elseif not ns.WaylaidCosts:GetPriceLookup(source) then
            priceSourceNote:SetText(sourceLabels[source] .. ' is unavailable. Load it or select another price source.')
        else
            priceSourceNote:SetText(source == 'TSM' and 'Uses TradeSkillMaster Minimum Buyout estimates.'
                or 'Uses Auctionator’s last recorded auction prices.')
        end
    end
    priceSource:SetupMenu(function(_, menu)
        for _, source in ipairs({'AUTO', 'TSM', 'AUCTIONATOR'}) do
            menu:CreateRadio(sourceLabels[source],
                function(value) return ns.WaylaidCosts:GetSource() == value end,
                function(value)
                    ns:SetSetting('waylaidCosts', 'priceSource', value)
                    RefreshWaylaidSource()
                end, source)
        end
    end)
    waylaidPanel:SetScript('OnShow', RefreshWaylaidSource)
    RefreshWaylaidSource()

    local searchModifierLabel = waylaidPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    searchModifierLabel:SetPoint('TOPLEFT', priceSourceNote, 'BOTTOMLEFT', 0, -18)
    searchModifierLabel:SetText('Auction House search modifier')
    local searchModifier = CreateFrame('DropdownButton', nil, waylaidPanel, 'WowStyle1DropdownTemplate')
    searchModifier:SetPoint('TOPLEFT', searchModifierLabel, 'BOTTOMLEFT', 0, -6)
    searchModifier:SetSize(220, 25)
    local modifierLabels = {SHIFT = 'Shift + Right-click', ALT = 'Alt + Right-click', CTRL = 'Ctrl + Right-click'}
    local function RefreshWaylaidModifier()
        searchModifier:OverrideText(modifierLabels[ns.WaylaidCosts:GetSearchModifier()])
    end
    searchModifier:SetupMenu(function(_, menu)
        for _, modifier in ipairs({'SHIFT', 'ALT', 'CTRL'}) do
            menu:CreateRadio(modifierLabels[modifier],
                function(value) return ns.WaylaidCosts:GetSearchModifier() == value end,
                function(value)
                    ns:SetSetting('waylaidCosts', 'searchModifier', value)
                    RefreshWaylaidModifier()
                end, modifier)
        end
    end)
    local searchModifierNote = waylaidPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    searchModifierNote:SetPoint('TOPLEFT', searchModifier, 'BOTTOMLEFT', 0, -10)
    searchModifierNote:SetPoint('RIGHT', waylaidPanel, 'RIGHT', -24, 0)
    searchModifierNote:SetJustifyH('LEFT')
    searchModifierNote:SetText('While the Auction House is open, use this modifier with right-click on a Waylaid Crate or Craftsman’s Writ to create an Auctionator material search. TSM does not expose a public multi-search API to addons.')
    searchModifier:SetScript('OnShow', RefreshWaylaidModifier)
    RefreshWaylaidModifier()

    local cheapestOnly = Check(waylaidPanel, 'zTweaksWaylaidSearchCheapestOnly', 'Search only the cheapest crate material',
        'waylaidCosts', 'searchCheapestOnly', -260,
        'Search for the full quantity of the cheapest priced bundle using the selected tooltip price source.')
    cheapestOnly:ClearAllPoints()
    cheapestOnly:SetPoint('TOPLEFT', searchModifierNote, 'BOTTOMLEFT', -4, -12)

    local lootRollsMaster = Check(lootRollsPanel, 'zTweaksLootRollsEnabled', 'Enable Loot Rolls',
        'lootRolls', 'enabled', -76,
        'Replace the default roll frames. Disable other roll replacements such as LootPop first. Blizzard still handles bind-on-pickup confirmation.')
    local lootTest = CreateFrame('Button', 'zTweaksLootRollsTest', lootRollsPanel, 'UIPanelButtonTemplate')
    lootTest:SetSize(180, 24)
    lootTest:SetPoint('TOPLEFT', 18, -120)
    lootTest:SetText('Test Loot Roll Frames')
    lootTest:SetScript('OnClick', function() ns.LootRolls.Test() end)
    local function UpdateLootRollControls()
        lootTest:SetEnabled(ns:GetSettings('lootRolls').enabled == true)
    end
    lootRollsMaster:SetScript('OnClick', function(button)
        ns:SetSetting('lootRolls', 'enabled', button:GetChecked() == true)
        UpdateLootRollControls()
    end)
    lootRollsMaster:SetScript('OnShow', function(button)
        button:SetChecked(ns:GetSettings('lootRolls').enabled == true)
        UpdateLootRollControls()
    end)
    UpdateLootRollControls()
    local lootStyleLabel = lootRollsPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    lootStyleLabel:SetPoint('TOPLEFT', 18, -163)
    lootStyleLabel:SetText('Loot Roll Style')
    local lootStyle = CreateFrame('DropdownButton', 'zTweaksLootRollStyle', lootRollsPanel, 'WowStyle1DropdownTemplate')
    lootStyle:SetSize(250, 25)
    lootStyle:SetPoint('TOPLEFT', 18, -184)
    local function RefreshLootStyle()
        lootStyle:OverrideText(ns.LootRollStyles.names[ns.LootRollStyles:GetStyle(ns:GetSettings('lootRolls').style)])
    end
    lootStyle:SetupMenu(function(_, menu)
        for index, name in ipairs(ns.LootRollStyles.names) do
            menu:CreateRadio(name,
                function() return ns.LootRollStyles:GetStyle(ns:GetSettings('lootRolls').style) == index end,
                function() ns:SetSetting('lootRolls', 'style', index); RefreshLootStyle() end)
        end
    end)
    lootStyle:SetScript('OnShow', RefreshLootStyle)
    RefreshLootStyle()
    local lootNote = lootRollsPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    lootNote:SetPoint('TOPLEFT', 18, -228)
    lootNote:SetPoint('RIGHT', lootRollsPanel, 'RIGHT', -25, 0)
    lootNote:SetJustifyH('LEFT')
    lootNote:SetText('Move enabled roll frames in Edit Mode. Select their overlay for scale, width, growth and a settings shortcut. Tests preview frames only while this module is enabled and never submit real rolls. Commands: /zt loot test, /zt loot clear. Disable LootPop Need / Greed bars before enabling this module.')

    Check(lootRollsPanel, 'zTweaksFixedRollSlots', 'Keep fixed slots',
        'lootRolls', 'fixedSlots', -285,
        'New rolls take the first free slot. Existing rolls stay in place. Blizzard-style frames still fade.')
    local savedTitle = lootRollsPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    savedTitle:SetPoint('TOPLEFT', 18, -330)
    savedTitle:SetText('Saved rolls for this character')
    local savedNote = lootRollsPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    savedNote:SetPoint('TOPLEFT', 18, -352)
    savedNote:SetText('Right-click a roll choice to save it. Open an item below to change or forget it.')
    local rulesMenu = CreateFrame('DropdownButton', nil, lootRollsPanel, 'WowStyle1DropdownTemplate')
    rulesMenu:SetPoint('TOPLEFT', 18, -374)
    rulesMenu:SetSize(250, 25)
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

    local lootFeedMaster = Check(lootFeedPanel, 'zTweaksLootFeedEnabled', 'Enable Loot Feed',
        'lootFeed', 'enabled', -76,
        'Show your item pickups, gold, currency, Honor and reputation gains in a separate feed. Blizzard loot toasts remain unchanged.')
    local feedTest = CreateFrame('Button', 'zTweaksLootFeedTest', lootFeedPanel, 'UIPanelButtonTemplate')
    feedTest:SetSize(180, 24)
    feedTest:SetPoint('TOPLEFT', 18, -120)
    feedTest:SetText('Test Loot Feed')
    feedTest:SetScript('OnClick', function() ns.LootFeed.Test() end)
    local function UpdateLootFeedControls()
        feedTest:SetEnabled(ns:GetSettings('lootFeed').enabled == true)
    end
    lootFeedMaster:SetScript('OnClick', function(button)
        ns:SetSetting('lootFeed', 'enabled', button:GetChecked() == true)
        UpdateLootFeedControls()
    end)
    lootFeedMaster:SetScript('OnShow', function(button)
        button:SetChecked(ns:GetSettings('lootFeed').enabled == true)
        UpdateLootFeedControls()
    end)
    UpdateLootFeedControls()
    local feedNote = lootFeedPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    feedNote:SetPoint('TOPLEFT', 18, -158)
    feedNote:SetPoint('RIGHT', lootFeedPanel, 'RIGHT', -25, 0)
    feedNote:SetJustifyH('LEFT')
    feedNote:SetText('The feed listens for normal, stacked, pushed, created, bonus-roll and roll-won item messages, plus gold, currency, Honor and reputation gains. Choose a style, left/right layout, visible row count, minimum item quality, display duration, scale, width and growth in Edit Mode. Commands: /zt feed test, /zt feed clear.')

    local historyMaster = Check(historyPanel, 'zTweaksLootHistoryEnabled', 'Enable Loot Log', 'lootHistory', 'enabled', -76,
        'Record personal item pickups and group rolls, including rolls won by other players.')
    local retentionLabel = historyPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    retentionLabel:SetPoint('TOPLEFT', 18, -124)
    retentionLabel:SetText('Retention period')
    local retention = CreateFrame('DropdownButton', nil, historyPanel, 'WowStyle1DropdownTemplate')
    retention:SetPoint('TOPLEFT', 18, -146)
    retention:SetSize(160, 25)
    local function RetentionText(days)
        return days == 1 and '1 Day' or days .. ' Days'
    end
    retention:SetupMenu(function(_, menu)
        for _, days in ipairs({1, 3, 7}) do
            menu:CreateRadio(RetentionText(days),
                function() return ns:GetSettings('lootHistory').retentionDays == days end,
                function()
                    ns:SetSetting('lootHistory', 'retentionDays', days)
                    retention:OverrideText(RetentionText(days))
                end)
        end
    end)
    retention:OverrideText(RetentionText(ns:GetSettings('lootHistory').retentionDays))
    local appearanceLabel = historyPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    appearanceLabel:SetPoint('TOPLEFT', 205, -124)
    appearanceLabel:SetText('List appearance')
    local appearance = CreateFrame('DropdownButton', nil, historyPanel, 'WowStyle1DropdownTemplate')
    appearance:SetPoint('TOPLEFT', 205, -146)
    appearance:SetSize(160, 25)
    local function HistoryStyleText(style)
        return style == 'COMPACT' and 'Compact' or 'Default'
    end
    appearance:SetupMenu(function(_, menu)
        for _, style in ipairs({'DEFAULT', 'COMPACT'}) do
            menu:CreateRadio(HistoryStyleText(style),
                function() return ns:GetSettings('lootHistory').historyStyle == style end,
                function()
                    ns:SetSetting('lootHistory', 'historyStyle', style)
                    appearance:OverrideText(HistoryStyleText(style))
                end)
        end
    end)
    appearance:OverrideText(HistoryStyleText(ns:GetSettings('lootHistory').historyStyle))
    Check(historyPanel, 'zTweaksLootHistoryMergeItems',
        'Merge identical loot', 'lootHistory', 'mergeSameItems', -174,
        'Combine consecutive identical non-roll pickups into one entry with a growing total. Any different loot breaks the group, and time passing never splits it. Expand the entry to review each pickup and timestamp. Group-roll items always remain separate.')
    Check(historyPanel, 'zTweaksLootHistoryFadeWhenIdle', 'Fade when idle',
        'lootHistory', 'fadeWhenIdle', -210,
        'Fade the Loot Rolls and Loot Log window while the pointer is away.')
    local idleOpacityLabel = historyPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    idleOpacityLabel:SetPoint('TOPLEFT', 18, -244)
    idleOpacityLabel:SetText('Idle opacity')
    local idleOpacityValue = historyPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    idleOpacityValue:SetPoint('LEFT', idleOpacityLabel, 'RIGHT', 10, 0)
    local idleOpacitySlider = CreateFrame('Slider', 'zTweaksLootHistoryIdleOpacity', historyPanel,
        'OptionsSliderTemplate')
    idleOpacitySlider:SetPoint('TOPLEFT', 18, -266)
    idleOpacitySlider:SetWidth(250)
    idleOpacitySlider:SetMinMaxValues(0.10, 1.00)
    idleOpacitySlider:SetValueStep(0.05)
    if idleOpacitySlider.SetObeyStepOnDrag then idleOpacitySlider:SetObeyStepOnDrag(true) end
    if idleOpacitySlider.Low then idleOpacitySlider.Low:SetText('10%') end
    if idleOpacitySlider.High then idleOpacitySlider.High:SetText('100%') end
    local function RefreshHistoryOpacitySlider()
        local opacity = ns:GetSettings('lootHistory').idleOpacity or 0.45
        idleOpacityValue:SetText(string.format('%d%%', math.floor(opacity * 100 + 0.5)))
        idleOpacitySlider:SetValue(opacity)
    end
    idleOpacitySlider:SetScript('OnValueChanged', function(_, value)
        local opacity = math.max(0.10, math.min(1, math.floor(value * 20 + 0.5) / 20))
        idleOpacityValue:SetText(string.format('%d%%', math.floor(opacity * 100 + 0.5)))
        ns:SetSetting('lootHistory', 'idleOpacity', opacity)
    end)
    idleOpacitySlider:SetScript('OnShow', RefreshHistoryOpacitySlider)
    RefreshHistoryOpacitySlider()
    local idleDelayLabel = historyPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    idleDelayLabel:SetPoint('TOPLEFT', 18, -302)
    idleDelayLabel:SetText('Idle delay')
    local idleDelayValue = historyPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    idleDelayValue:SetPoint('LEFT', idleDelayLabel, 'RIGHT', 10, 0)
    local idleDelaySlider = CreateFrame('Slider', 'zTweaksLootHistoryIdleDelay', historyPanel,
        'OptionsSliderTemplate')
    idleDelaySlider:SetPoint('TOPLEFT', 18, -324)
    idleDelaySlider:SetWidth(250)
    idleDelaySlider:SetMinMaxValues(1, 10)
    idleDelaySlider:SetValueStep(1)
    if idleDelaySlider.SetObeyStepOnDrag then idleDelaySlider:SetObeyStepOnDrag(true) end
    if idleDelaySlider.Low then idleDelaySlider.Low:SetText('1 sec') end
    if idleDelaySlider.High then idleDelaySlider.High:SetText('10 sec') end
    local function RefreshHistoryIdleDelaySlider()
        local delay = tonumber(ns:GetSettings('lootHistory').idleDelay) or 3
        delay = math.max(1, math.min(10, math.floor(delay + 0.5)))
        idleDelayValue:SetText(delay .. ' sec')
        idleDelaySlider:SetValue(delay)
    end
    idleDelaySlider:SetScript('OnValueChanged', function(_, value)
        local delay = math.max(1, math.min(10, math.floor(value + 0.5)))
        idleDelayValue:SetText(delay .. ' sec')
        ns:SetSetting('lootHistory', 'idleDelay', delay)
    end)
    idleDelaySlider:SetScript('OnShow', RefreshHistoryIdleDelaySlider)
    RefreshHistoryIdleDelaySlider()
    Check(historyPanel, 'zTweaksLootHistoryRestoreOnNewLoot', 'Restore opacity on new loot',
        'lootHistory', 'restoreOnNewLoot', -360,
        'When the history window is open, briefly restore full opacity when a new item or group roll arrives.')
    historyPanel:SetScript('OnShow', function()
        retention:OverrideText(RetentionText(ns:GetSettings('lootHistory').retentionDays))
        appearance:OverrideText(HistoryStyleText(ns:GetSettings('lootHistory').historyStyle))
        RefreshHistoryOpacitySlider()
        RefreshHistoryIdleDelaySlider()
    end)
    local historyNote = historyPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    historyNote:SetPoint('TOPLEFT', 18, -394)
    historyNote:SetPoint('RIGHT', historyPanel, 'RIGHT', -25, 0)
    historyNote:SetJustifyH('LEFT')
    historyNote:SetText('Poor/common personal loot lasts this session. History data is per character; this retention also applies to every group roll.')
    local openHistory = CreateFrame('Button', nil, historyPanel, 'UIPanelButtonTemplate')
    openHistory:SetPoint('TOPLEFT', 18, -432)
    openHistory:SetSize(185, 24)
    openHistory:SetText('Open Loot Log')
    local function UpdateHistoryControls()
        local enabled = ns:GetSettings('lootHistory').enabled == true
        openHistory:SetEnabled(enabled)
    end
    historyMaster:SetScript('OnClick', function(button)
        ns:SetSetting('lootHistory', 'enabled', button:GetChecked() == true)
        UpdateHistoryControls()
    end)
    historyMaster:SetScript('OnShow', function(button)
        button:SetChecked(ns:GetSettings('lootHistory').enabled == true)
        UpdateHistoryControls()
    end)
    openHistory:SetScript('OnClick', function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        ns.LootHistory:Open()
    end)
    UpdateHistoryControls()

    Check(cooldownBarsPanel, 'zTweaksCooldownBarsEnabled', 'Enable Cooldown Manager Bars',
        'cooldownBars', 'enabled', -76,
        'Reflow visible Blizzard tracked bars, including in combat when the frames are unprotected. Protected positioning is deferred.')
    Check(cooldownBarsPanel, 'zTweaksCooldownBarsGrowUp', 'Grow upward from the bottom',
        'cooldownBars', 'growUp', -110,
        'Checked: the bottom bar is the first slot. Unchecked: bars grow down from the top. Uses the order set in Cooldown Manager.')
    local cooldownWarning = cooldownBarsPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    cooldownWarning:SetPoint('TOPLEFT', cooldownBarsPanel, 'TOPLEFT', 18, -156)
    cooldownWarning:SetPoint('RIGHT', cooldownBarsPanel, 'RIGHT', -25, 0)
    cooldownWarning:SetJustifyH('LEFT')
    cooldownWarning:SetText('Uses Blizzard bars and their configured order. Unprotected bars reflow during combat; protected changes wait until combat ends. No per-frame polling.')

    Check(addonCompartmentPanel, 'zTweaksAddonCompartmentToggle', 'Enable Addon Compartment',
        'addonCompartment', 'enabled', -76,
        'Add a zTweaks minimap shortcut menu. Blizzard’s original compartment remains available while this client’s callback behavior is unverified.')
    Check(addonCompartmentPanel, 'zTweaksAddonCompartmentHideButtons', 'Hide imported original minimap buttons',
        'addonCompartment', 'hideOriginalButtons', -108,
        'Hide only included, confirmed, unprotected shortcut buttons. Available entries and unsupported buttons remain accessible.')
    Check(addonCompartmentPanel, 'zTweaksAddonCompartmentSourceLabels', 'Show source labels in settings',
        'addonCompartment', 'showSourceLabels', -140,
        'Show source type labels in the Included and Available lists.')
    if ns.AddonCompartment and ns.AddonCompartment.CreateOptions then
        ns.AddonCompartment:CreateOptions(addonCompartmentPanel)
    end

    Check(vendorPanel, 'zTweaksVendorListToggle', 'Enable Vendor List', 'vendorList', 'enabled', -76,
        'Replace the merchant item grid with a searchable list. The Blizzard vendor window and controls remain in place.')
    local rowHeightLabel = vendorPanel:CreateFontString('zTweaksVendorRowHeightSliderLabel', 'ARTWORK', 'GameFontNormal')
    rowHeightLabel:SetPoint('TOPLEFT', 18, -112)
    rowHeightLabel:SetText('Vendor Row Height')
    local rowHeightValue = vendorPanel:CreateFontString('zTweaksVendorRowHeightSliderValue', 'ARTWORK', 'GameFontHighlightSmall')
    rowHeightValue:SetPoint('LEFT', rowHeightLabel, 'RIGHT', 10, 0)
    zTweaksVendorRowHeightSlider = CreateFrame('Slider', 'zTweaksVendorRowHeightSlider', vendorPanel, 'OptionsSliderTemplate')
    zTweaksVendorRowHeightSlider:SetPoint('TOPLEFT', 18, -136)
    zTweaksVendorRowHeightSlider:SetWidth(250)
    zTweaksVendorRowHeightSlider:SetMinMaxValues(20, 40)
    zTweaksVendorRowHeightSlider:SetValueStep(2)
    if zTweaksVendorRowHeightSlider.SetObeyStepOnDrag then zTweaksVendorRowHeightSlider:SetObeyStepOnDrag(true) end
    if zTweaksVendorRowHeightSlider.Low then zTweaksVendorRowHeightSlider.Low:SetText('20 px') end
    if zTweaksVendorRowHeightSlider.High then zTweaksVendorRowHeightSlider.High:SetText('40 px') end
    zTweaksVendorRowHeightSlider:SetScript('OnValueChanged', function(_, value)
        local height = math.floor(value / 2 + 0.5) * 2
        rowHeightValue:SetText(height .. ' px')
        ns:SetSetting('vendorList', 'rowHeight', height)
    end)
    zTweaksVendorRowHeightSlider:SetScript('OnShow', function(slider)
        slider:SetValue(ns:GetSettings('vendorList').rowHeight)
    end)
    zTweaksVendorRowHeightSlider:SetValue(ns:GetSettings('vendorList').rowHeight)

    local reorderAnimationLabel = vendorPanel:CreateFontString('zTweaksVendorReorderAnimationLabel',
        'ARTWORK', 'GameFontNormal')
    reorderAnimationLabel:SetPoint('TOPLEFT', 18, -164)
    reorderAnimationLabel:SetText('List animations')
    local reorderAnimation = CreateFrame('DropdownButton', 'zTweaksVendorReorderAnimation',
        vendorPanel, 'WowStyle1DropdownTemplate')
    reorderAnimation:SetPoint('TOPLEFT', 18, -184)
    reorderAnimation:SetSize(250, 25)
    local reorderAnimationChoices = {
        {'off', 'Off'}, {'fast', 'Fast'}, {'medium', 'Medium'}, {'slow', 'Slow'},
    }
    local function RefreshVendorReorderAnimation()
        local selected = ns:GetSettings('vendorList').reorderAnimation or 'fast'
        for _, choice in ipairs(reorderAnimationChoices) do
            if choice[1] == selected then reorderAnimation:OverrideText(choice[2]); return end
        end
        reorderAnimation:OverrideText('Fast')
    end
    reorderAnimation:SetupMenu(function(_, menu)
        for _, choice in ipairs(reorderAnimationChoices) do
            local key, label = choice[1], choice[2]
            menu:CreateRadio(label,
                function() return (ns:GetSettings('vendorList').reorderAnimation or 'fast') == key end,
                function()
                    ns:SetSetting('vendorList', 'reorderAnimation', key)
                    RefreshVendorReorderAnimation()
                end, key)
        end
    end)
    reorderAnimation:SetScript('OnShow', RefreshVendorReorderAnimation)
    reorderAnimation:SetScript('OnEnter', function(button)
        GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
        GameTooltip:SetText('List animations')
        GameTooltip:AddLine('Smoothly animate vendor items when their sorting priority or visibility changes.',
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    reorderAnimation:SetScript('OnLeave', GameTooltip_Hide)
    RefreshVendorReorderAnimation()

    local tooltipAnchorHeading = vendorPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    tooltipAnchorHeading:SetPoint('TOPLEFT', 18, -222)
    tooltipAnchorHeading:SetText('Tooltip position')
    local tooltipAnchorChoices = {
        {'TOPLEFT', 'Top Left'}, {'TOP', 'Top'}, {'TOPRIGHT', 'Top Right'},
        {'LEFT', 'Left'}, {'CENTER', 'Center'}, {'RIGHT', 'Right'},
        {'BOTTOMLEFT', 'Bottom Left'}, {'BOTTOM', 'Bottom'}, {'BOTTOMRIGHT', 'Bottom Right'},
    }
    local function CreateTooltipAnchorDropdown(name, label, setting, x, description)
        local caption = vendorPanel:CreateFontString(name .. 'Label', 'ARTWORK', 'GameFontHighlight')
        caption:SetPoint('TOPLEFT', x, -246)
        caption:SetText(label)

        local dropdown = CreateFrame('DropdownButton', name, vendorPanel, 'WowStyle1DropdownTemplate')
        dropdown:SetPoint('TOPLEFT', x, -264)
        dropdown:SetSize(180, 25)

        local function Refresh()
            local selected = ns:GetSettings('vendorList')[setting]
            for _, choice in ipairs(tooltipAnchorChoices) do
                if choice[1] == selected then
                    dropdown:OverrideText(choice[2])
                    return
                end
            end
            dropdown:OverrideText(tooltipAnchorChoices[1][2])
        end
        dropdown:SetupMenu(function(_, menu)
            for _, choice in ipairs(tooltipAnchorChoices) do
                local key, display = choice[1], choice[2]
                menu:CreateRadio(display,
                    function() return ns:GetSettings('vendorList')[setting] == key end,
                    function()
                        ns:SetSetting('vendorList', setting, key)
                        Refresh()
                    end, key)
            end
        end)
        dropdown:SetScript('OnShow', Refresh)
        dropdown:SetScript('OnEnter', function(button)
            GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
            GameTooltip:SetText(label)
            GameTooltip:AddLine(description, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        dropdown:SetScript('OnLeave', GameTooltip_Hide)
        Refresh()
        return dropdown
    end
    CreateTooltipAnchorDropdown('zTweaksVendorTooltipAnchorPoint', 'Tooltip corner',
        'tooltipAnchorPoint', 18, 'Choose which tooltip corner attaches to the vendor row.')
    CreateTooltipAnchorDropdown('zTweaksVendorTooltipRowPoint', 'Row corner',
        'tooltipRelativePoint', 216, 'Choose the point on the vendor row that the tooltip attaches to.')

    local function UpdateVendorSizeControls()
        local enabled = ns:GetSettings('vendorList').sizeOverride == true
        zTweaksVendorItemTextSizeSlider:SetEnabled(enabled)
        zTweaksVendorCurrencySizeSlider:SetEnabled(enabled)
    end
    local vendorSizeToggle = Check(vendorPanel, 'zTweaksVendorSizeOverrideToggle',
        'Override Vendor Text & Currency Sizes', 'vendorList', 'sizeOverride', -296,
        'Enable separate item-name and price sizing for vendor rows. Coin and alternate-currency icons scale with the currency text size.')
    vendorSizeToggle:SetScript('OnClick', function(button)
        ns:SetSetting('vendorList', 'sizeOverride', button:GetChecked() == true)
        UpdateVendorSizeControls()
    end)
    vendorSizeToggle:SetScript('OnShow', function(button)
        button:SetChecked(ns:GetSettings('vendorList').sizeOverride == true)
        UpdateVendorSizeControls()
    end)

    local function VendorSizeSlider(name, label, setting, labelY, sliderY)
        local caption = vendorPanel:CreateFontString(name .. 'Label', 'ARTWORK', 'GameFontNormal')
        caption:SetPoint('TOPLEFT', 18, labelY)
        caption:SetText(label)
        local valueText = vendorPanel:CreateFontString(name .. 'Value', 'ARTWORK', 'GameFontHighlightSmall')
        valueText:SetPoint('LEFT', caption, 'RIGHT', 10, 0)
        local slider = CreateFrame('Slider', name, vendorPanel, 'OptionsSliderTemplate')
        slider:SetPoint('TOPLEFT', 18, sliderY)
        slider:SetWidth(250)
        slider:SetMinMaxValues(10, 18)
        slider:SetValueStep(1)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
        if slider.Low then slider.Low:SetText('10 px') end
        if slider.High then slider.High:SetText('18 px') end
        slider:SetScript('OnValueChanged', function(_, value)
            local size = math.floor(value + 0.5)
            valueText:SetText(size .. ' px')
            ns:SetSetting('vendorList', setting, size)
        end)
        slider:SetScript('OnShow', function(widget)
            widget:SetValue(ns:GetSettings('vendorList')[setting] or 14)
            UpdateVendorSizeControls()
        end)
        slider:SetValue(ns:GetSettings('vendorList')[setting] or 14)
        return slider
    end
    zTweaksVendorItemTextSizeSlider = VendorSizeSlider('zTweaksVendorItemTextSizeSlider',
        'Item Name Size', 'itemTextSize', -332, -356)
    zTweaksVendorCurrencySizeSlider = VendorSizeSlider('zTweaksVendorCurrencySizeSlider',
        'Currency Size', 'currencySize', -388, -412)
    UpdateVendorSizeControls()

    local vendorNote = vendorPanel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    vendorNote:SetPoint('TOPLEFT', 18, -442)
    vendorNote:SetText('Search and all item filters are available directly on the vendor window. Custom sizing is off by default.')
    CreateVendorHighlightOptions(vendorPanel, -476)

    Check(craftingPanel, 'zTweaksCraftingToggle', 'Enable Crafting Features',
        'crafting', 'enabled', -76,
        'Color recipes by skill-up difficulty and show each crafted item as an uncropped icon with an item-quality border.')
    Check(craftingPanel, 'zTweaksCraftingSquareBorderToggle', 'Use Solid Square Quality Border',
        'crafting', 'squareQualityBorder', -112,
        'Use the simple square quality border instead of Blizzard’s textured item-quality frame.')
    Check(craftingPanel, 'zTweaksCraftingVendorReagentToggle', 'Show Vendor Reagent Indicators',
        'crafting', 'vendorReagentIndicators', -148,
        'Mark vendor-sold reagents. Click a glowing bag to find the reagent in the current vendor’s list.')

    Check(editModePanel, 'zTweaksEditModeMasterToggle', 'Enable Edit Mode Tweaks',
        'editModeTweaks', 'enabled', -76,
        'Allow FPS and notification movers, plus optional action bar, micro menu, and bag bar fading.')
    Check(editModePanel, 'zTweaksEditModeFPSToggle', 'FPS Counter in Edit Mode',
        'editModeTweaks', 'fpsInEditMode', -108,
        'Show an Edit Mode drag handle for Blizzard’s native Ctrl+R FPS counter. If Edit Mode placement is unavailable, hold Shift while dragging the counter.')
    Check(editModePanel, 'zTweaksFadeActionBarsToggle', 'Fade Action Bars on Mouseover',
        'editModeTweaks', 'fadeActionBars', -140,
        'Fade Blizzard action bars while the pointer is away. Each bar becomes fully visible while hovered.')
    Check(editModePanel, 'zTweaksFadeMicroMenuToggle', 'Fade Micro Menu on Mouseover',
        'editModeTweaks', 'fadeMicroMenu', -172,
        'Fade the micro menu while the pointer is away, and restore it while hovered.')
    Check(editModePanel, 'zTweaksFadeBagBarToggle', 'Fade Bag Bar on Mouseover',
        'editModeTweaks', 'fadeBagBar', -204,
        'Fade the bag bar while the pointer is away, and restore it while hovered.')

    local function CreateFadeOpacitySlider(name, label, setting, y)
        local opacityLabel = editModePanel:CreateFontString(name .. 'Label', 'ARTWORK', 'GameFontNormal')
        opacityLabel:SetPoint('TOPLEFT', 18, y)
        opacityLabel:SetText(label)
        local opacityValue = editModePanel:CreateFontString(name .. 'Value', 'ARTWORK', 'GameFontHighlightSmall')
        opacityValue:SetPoint('LEFT', opacityLabel, 'RIGHT', 10, 0)

        local opacitySlider = CreateFrame('Slider', name, editModePanel, 'OptionsSliderTemplate')
        opacitySlider:SetPoint('TOPLEFT', 18, y - 24)
        opacitySlider:SetWidth(250)
        opacitySlider:SetMinMaxValues(0.10, 1.00)
        opacitySlider:SetValueStep(0.05)
        if opacitySlider.SetObeyStepOnDrag then opacitySlider:SetObeyStepOnDrag(true) end
        if opacitySlider.Low then opacitySlider.Low:SetText('10%') end
        if opacitySlider.High then opacitySlider.High:SetText('100%') end
        opacitySlider:SetScript('OnValueChanged', function(_, value)
            local opacity = math.floor((value * 100) + 0.5) / 100
            opacityValue:SetText(string.format('%d%%', math.floor(opacity * 100 + 0.5)))
            ns:SetSetting('editModeTweaks', setting, opacity)
        end)
        opacitySlider:SetScript('OnShow', function(slider)
            slider:SetValue(ns:GetSettings('editModeTweaks')[setting])
        end)
        opacitySlider:SetValue(ns:GetSettings('editModeTweaks')[setting])
    end

    CreateFadeOpacitySlider('zTweaksActionBarsOpacitySlider', 'Action Bars Faded Opacity',
        'fadeActionBarsOpacity', -243)
    CreateFadeOpacitySlider('zTweaksMicroMenuOpacitySlider', 'Micro Menu Faded Opacity',
        'fadeMicroMenuOpacity', -323)
    CreateFadeOpacitySlider('zTweaksBagBarOpacitySlider', 'Bag Bar Faded Opacity',
        'fadeBagBarOpacity', -403)

    Check(editModePanel, 'zTweaksStackNotificationsToggle', 'Stack Battle.net Toast and Shard Transfer Alert',
        'editModeTweaks', 'stackNotifications', -472,
        'Use the Battle.net Toast mover for both notifications. A lone notification uses the bottom slot. Set the shared scale and order in Edit Mode.')

    local STYLE_CHOICES = {{'classic', 'Classic Glow'}, {'borderless', 'Borderless'}, {'satin', 'Modern Satin'}}
    local DAY_CYCLE_STYLE_CHOICES = {{'default', 'Default'}, {'compact', 'Compact'}}
    local STRATA_CHOICES = {
        {'BACKGROUND', 'Background'}, {'LOW', 'Low'}, {'MEDIUM', 'Medium'}, {'HIGH', 'High'},
        {'DIALOG', 'Dialog'}, {'FULLSCREEN', 'Fullscreen'},
        {'FULLSCREEN_DIALOG', 'Fullscreen Dialog'}, {'TOOLTIP', 'Tooltip'},
    }
    local function AddStatusBarControls(panel, inEditMode)
        local suffix = inEditMode and 'EditMode' or ''
        local y = inEditMode and -36 or -76
        local refreshers, activeControls = {}, {}
        local function ShowWhenRingsEnabled(control)
            if inEditMode then activeControls[#activeControls + 1] = control end
        end
        local function RefreshControls()
            local settings = ns:GetSettings('statusBars')
            for _, refresh in ipairs(refreshers) do refresh(settings) end
            if inEditMode then
                for _, control in ipairs(activeControls) do control:SetShown(settings.radialEnabled == true) end
                panel:SetHeight(settings.radialEnabled and 270 or 112)
            end
        end
        local function AddCheckbox(name, label, setting, tooltip)
            if inEditMode then
                local row = CreateFrame('Frame', name .. suffix, panel, 'EditModeSettingCheckboxTemplate')
                row:SetSize(320, 32)
                row:SetPoint('TOPLEFT', 18, y)
                row.Label:SetText(label)
                function row:OnCheckButtonClick()
                    local checked = not ns:GetSettings('statusBars')[setting]
                    self.Button:SetChecked(checked)
                    ns:SetSetting('statusBars', setting, checked)
                end
                refreshers[#refreshers + 1] = function(settings) row.Button:SetChecked(settings[setting]) end
                if setting ~= 'radialEnabled' then ShowWhenRingsEnabled(row) end
                row:Show()
            else
                Check(panel, name, label, 'statusBars', setting, y, tooltip)
            end
            y = y - 32
        end
        local function AddDropdown(name, label, setting, choices, alwaysVisible)
            local title = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightMedium')
            title:SetPoint('TOPLEFT', 16, y - 6)
            title:SetText(label)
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
            refreshers[#refreshers + 1] = Refresh
            y = y - 32
        end
        if not inEditMode then
            AddCheckbox('zTweaksStatusBarsMasterToggle', 'Enable Status Bars', 'enabled',
                'Allow radial XP and reputation indicators and their related display settings.')
        end
        AddCheckbox('zTweaksStatusBarsToggle', 'Enable Minimap Status Bars', 'radialEnabled',
            'Show XP and reputation progress arcs around the minimap.')
        if inEditMode then
            AddDropdown('zTweaksMinimapDayCycleStyle', 'Day/Night Indicator', 'dayCycleStyle',
                DAY_CYCLE_STYLE_CHOICES, true)
        end
        AddCheckbox('zTweaksStatusBarHideNativeToggle', 'Hide Blizzard XP & Reputation Bars', 'hideNativeBars',
            'Hide Blizzard’s horizontal XP and reputation bars and their Edit Mode movers while minimap Status Bars are enabled.')
        AddDropdown('zTweaksStatusBarStyleButton', 'Visual Style', 'style', STYLE_CHOICES)
        AddCheckbox('zTweaksStatusBarAnimateGains', 'Animate Gains', 'animateGains',
            'Ease new XP and reputation forward and briefly highlight the gain in Modern Satin.')
        if not inEditMode then
            AddCheckbox('zTweaksStatusBarShowEndpoints', 'Show Illuminated Endpoints', 'showEndpoints',
                'Mark current XP, rested XP and reputation progress on the minimap bars.')
        end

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
        local syncing
        slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
            if not syncing then ns:SetSetting('statusBars', 'thickness', value) end
        end, slider)
        refreshers[#refreshers + 1] = function(settings)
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
    AddStatusBarControls(statusBarsPanel, false)

    local dialog = EditModeSystemSettingsDialog
    if dialog and dialog.UpdateDialog and hooksecurefunc then
        local minimapOptions, refreshControls
        local currentPlacement, positionFade
        local function FadeMinimapStatusBarOptions()
            if not minimapOptions.CreateAnimationGroup then return end
            if not positionFade then
                positionFade = minimapOptions:CreateAnimationGroup()
                local alpha = positionFade:CreateAnimation('Alpha')
                alpha:SetFromAlpha(0.65)
                alpha:SetToAlpha(1)
                alpha:SetDuration(0.14)
                positionFade:SetScript('OnFinished', function()
                    if minimapOptions then minimapOptions:SetAlpha(1) end
                end)
            end
            positionFade:Stop()
            minimapOptions:SetAlpha(1)
            positionFade:Play()
        end
        local function PositionMinimapStatusBarOptions()
            if not minimapOptions or not dialog.GetTop then return end

            local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
            local dialogLeft, dialogRight = dialog:GetLeft(), dialog:GetRight()
            local dialogTop, dialogBottom = dialog:GetTop(), dialog:GetBottom()
            local panelWidth, panelHeight = minimapOptions:GetWidth(), minimapOptions:GetHeight()
            if not (screenWidth and screenHeight and dialogLeft and dialogRight and dialogTop
                and dialogBottom and panelWidth and panelHeight) then return end

            local gap = 8
            local placeBelow = dialogBottom - gap >= panelHeight
            local placeAbove = screenHeight - dialogTop - gap >= panelHeight
            local sideTopFits = dialogTop >= panelHeight
            local sideBottomFits = screenHeight - dialogBottom >= panelHeight
            local placeRight = screenWidth - dialogRight - gap >= panelWidth
                and (sideTopFits or sideBottomFits)
            local placeLeft = dialogLeft - gap >= panelWidth and (sideTopFits or sideBottomFits)
            local placement = placeBelow and 'below'
                or placeAbove and 'above'
                or placeRight and (sideTopFits and 'right-top' or 'right-bottom')
                or placeLeft and (sideTopFits and 'left-top' or 'left-bottom')
                or 'clamped'
            local placementChanged = currentPlacement ~= nil and currentPlacement ~= placement
            currentPlacement = placement

            minimapOptions:ClearAllPoints()
            if placeBelow then
                minimapOptions:SetPoint('TOPLEFT', dialog, 'BOTTOMLEFT', 0, -gap)
            elseif placeAbove then
                minimapOptions:SetPoint('BOTTOMLEFT', dialog, 'TOPLEFT', 0, gap)
            elseif placeRight then
                if sideTopFits then
                    minimapOptions:SetPoint('TOPLEFT', dialog, 'TOPRIGHT', gap, 0)
                else
                    minimapOptions:SetPoint('BOTTOMLEFT', dialog, 'BOTTOMRIGHT', gap, 0)
                end
            elseif placeLeft then
                if sideTopFits then
                    minimapOptions:SetPoint('TOPRIGHT', dialog, 'TOPLEFT', -gap, 0)
                else
                    minimapOptions:SetPoint('BOTTOMRIGHT', dialog, 'BOTTOMLEFT', -gap, 0)
                end
            else
                -- If the native panel is boxed in, keep the child on-screen and
                -- re-evaluate its position whenever Blizzard updates the dialog.
                local left = math.max(0, math.min(dialogLeft, screenWidth - panelWidth))
                local bottom = math.max(0, math.min(dialogBottom - gap - panelHeight,
                    screenHeight - panelHeight))
                minimapOptions:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', left, bottom)
            end
            if placementChanged then FadeMinimapStatusBarOptions() end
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
                local border = CreateFrame('Frame', nil, minimapOptions, 'DialogBorderTranslucentTemplate')
                border:SetAllPoints(minimapOptions)
                local title = minimapOptions:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
                title:SetPoint('TOP', 0, -12)
                title:SetText('zTweaks Status Bars')
                refreshControls = AddStatusBarControls(minimapOptions, true)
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
        if command == '' then Settings.OpenToCategory(parentCategory:GetID())
        elseif command == 'ringinfo' then ns.modules.statusBars:PrintRingGeometry()
        elseif command == 'log' or command == 'history' then ns.LootHistory:Open()
        elseif command == 'loot' then Settings.OpenToCategory(lootRollsCategory:GetID())
        elseif command == 'loot test' then ns.LootRolls.Test()
        elseif command == 'loot clear' then ns.LootRolls.ClearTests()
        elseif command == 'feed' then Settings.OpenToCategory(lootFeedCategory:GetID())
        elseif command == 'feed test' then ns.LootFeed.Test()
        elseif command == 'feed clear' then ns.LootFeed.ClearTests()
        elseif command == 'pins' or command == 'pings' then Settings.OpenToCategory(mapPinsCategory:GetID())
        else print('zTweaks: /zt opens settings, /zt log, /zt history or /lh opens Loot Log, /zt loot opens Loot Rolls, /zt loot test|clear controls roll previews, /zt feed opens Loot Feed, /zt feed test|clear controls feed previews, and /zt pins opens WorldMap Pins.') end
    end
end
