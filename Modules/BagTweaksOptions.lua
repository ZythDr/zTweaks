local _, ns = ...
local KEY = 'bagTweaks'
local UI = ns.OptionsUI

ns:RegisterOptionsModule(KEY, 'Bag Tweaks',
    'Open lootables, manage vendor sales and marked-item deletion, and inspect deletion candidates.',
    'bag-tweaks-v1.2')

ns:RegisterOptionsPage(KEY, function(page)
    local integrationDropdown
    local categoryControls = {}
    local categoryHeadingAdded = false
    local function Check(label, setting, description, dependsOn, badge)
        return UI.Check(page, nil, label, setting, description, dependsOn, false, nil, badge)
    end

    page.layout:Heading('General')
    Check('Enable Bag Tweaks', 'enabled', 'Enable the Bag Tweaks utility buttons and configured bag enhancements.', nil,
        'bag-tweaks-enable-v1.2')
    integrationDropdown = UI.Choice(page, nil, 'Bag integration', 'integrationMode', function()
        local choices = {
            {'automatic', 'Automatic'}, {'blizzard', 'Blizzard Bags'},
            {'baganator', 'Baganator'}, {'generic', 'Generic / Custom Frame'},
        }
        for _, integration in ipairs(ns.BagTweaksAPI.GetRegisteredIntegrations()) do
            choices[#choices + 1] = {'plugin:' .. integration.id, integration.label}
        end
        return choices
    end, 'Automatic follows the bag interface currently in use. Auto Sell is unavailable in Generic mode.')
    Check('Dry-run mode', 'dryRun',
        'Dry run is enabled by default. It reports the same candidates and rules without using, selling, moving, or deleting any item.')

    page.layout:Heading('Open Lootables')
    Check('Enable Open Lootables', 'openLootablesEnabled',
        'Click to open eligible containers in your bags one at a time outside combat. Only unlocked containers that do not require a skill are queued. Click again to stop.')
    local function FullOpenLootablesAvailable()
        local settings = ns:GetSettings(KEY)
        local integration = ns.BagTweaks:GetIntegration()
        return settings.enabled == true and settings.openLootablesEnabled == true
            and integration.full == true and integration.available == true
    end
    Check('Show eligible item count', 'openLootablesShowCount',
        'Show the number of eligible stacks on the button and preview those stacks in its tooltip.', FullOpenLootablesAvailable)
    Check('Hide button when no lootables are available', 'openLootablesHideUnavailable',
        'Available in full integrations. The button is hidden when no supported, skill-free lootable is present.',
        FullOpenLootablesAvailable)

    page.layout:Heading('Delete Cheapest Item')
    Check('Enable Delete Cheapest Item', 'deleteCheapestEnabled',
        'Choose an eligible stack to destroy and ask for confirmation.')
    Check('Prioritize marked items', 'deletePreferMarked',
        'Prefer stacks already marked for destruction, then the eligible Auto Sell stack with the lowest total vendor value. Auto Sell uses its own rules for quality and materials. The settings below apply to the cheapest-stack fallback. Items without a vendor value must be marked for destruction first.',
        'deleteCheapestEnabled')
    Check('Only offer deletion when carried bags are full', 'deleteOnlyWhenFull',
        'Treats carried inventory as full only when every regular carried slot is occupied. Specialized bag acceptance is not inferred.')
    Check('Limit fallback to Poor-quality items', 'deletePoorOnly',
        'Only consider Poor-quality items when falling back to the cheapest unmarked stack.', 'deleteCheapestEnabled')
    Check('Protect trade goods', 'deleteProtectTradeGoods',
        'Exclude trade goods from the cheapest-stack fallback.', 'deleteCheapestEnabled')
    Check('Protect crafting reagents', 'deleteProtectReagents',
        'Exclude items the game identifies as crafting reagents from the cheapest-stack fallback.', function()
            local settings = ns:GetSettings(KEY)
            return settings.enabled and settings.deleteCheapestEnabled
                and C_Item and type(C_Item.IsCraftingReagent) == 'function'
        end)

    local function CanUseAutoSell()
        local integrationMode = ns:GetSettings(KEY).integrationMode
        local diagnostics = ns.BagTweaks:GetDiagnostics()
        return ns:GetSettings(KEY).enabled == true and integrationMode ~= 'generic'
            and diagnostics.autoSellAvailable == true
    end
    page.layout:Heading('Auto Sell')
    local function AutoSellActive()
        return CanUseAutoSell() and ns:GetSettings(KEY).autoSellEnabled == true
    end
    local function DeleteMarkedActive()
        return CanUseAutoSell() and ns:GetSettings(KEY).deleteMarkedAtVendorEnabled == true
    end
    local function ManualMarkingAvailable()
        local settings = ns:GetSettings(KEY)
        return CanUseAutoSell() and (settings.autoSellEnabled == true or settings.deleteMarkedAtVendorEnabled == true)
    end
    local autoSell = Check('Enable Auto Sell', 'autoSellEnabled',
        'Evaluate carried items when a merchant opens. Poor quality is the only quality rule enabled by default; enable other quality rules to include them. Dry-run reports candidates without selling.', nil,
        'bag-tweaks-autosell-v1.2')
    -- The master control itself is unavailable unless a live full provider exists.
    page.layout:Text('Quality rules', UI.labelFont)
    Check('Poor quality', 'autoSellPoor', 'Automatically sell poor-quality items with a positive vendor price.', AutoSellActive)
    Check('Common quality', 'autoSellCommon', 'Automatically sell common-quality items.', AutoSellActive)
    Check('Uncommon quality', 'autoSellUncommon', 'Automatically sell uncommon-quality items.', AutoSellActive)
    Check('Rare quality', 'autoSellRare', 'Automatically sell rare-quality items.', AutoSellActive)
    Check('Epic quality', 'autoSellEpic', 'Automatically sell epic-quality items.', AutoSellActive)
    Check('Class-inappropriate equipment', 'autoSellUnwantedEquipment',
        'Opt-in rule based on Forever numeric item class and subclass data. It leaves cloaks alone and does nothing if the required enum data is unavailable.', AutoSellActive)
    Check('Restrict automatic non-junk sales to soulbound items', 'autoSellSoulboundOnly',
        'Applies to automatic non-poor rules. Manual marks and poor-quality junk are not restricted.', AutoSellActive)

    page.layout:Heading('Manual item rules')
    Check('Delete manually marked items when visiting a vendor', 'deleteMarkedAtVendorEnabled',
        'Use the selected modifier + right-click to mark any item with no positive vendor value for deletion, including quest and profession items. Locked items, unknown item or vendor-value data, manually protected items, and blacklisted item IDs are skipped. When a merchant opens, zTweaks asks once before deleting marked stacks. Dry-run mode only reports candidates.',
        CanUseAutoSell, 'bag-tweaks-delete-marked-v1.2.2')
    Check('Confirm before deleting marked items', 'deleteMarkedAtVendorConfirm',
        'Show a confirmation listing the marked stacks before deleting them. Keep this enabled unless you deliberately want vendor visits to delete marked items immediately.', DeleteMarkedActive)
    Check('Enable modifier-click item marks', 'autoSellManualMarking',
        'Use the selected modifier + right-click to set manual item rules. With Auto Sell, this marks a positive-value item for sale or exempts an automatic match; with vendor deletion enabled, an item without positive vendor value can be marked for deletion. Manual marks ignore quality filters. Use the selected modifier + middle-click to toggle a per-character blacklist for that item ID; blacklisted items are ignored by Auto Sell and deletion. Hold a second modifier (Shift when Control is selected; otherwise Control) + right-click to toggle manual protection.', ManualMarkingAvailable)
    UI.Choice(page, nil, 'Marking modifier', 'autoSellModifier', {
        {'CTRL', 'Control'}, {'ALT', 'Alt'}, {'SHIFT', 'Shift'},
    }, 'Use this key with right-click to mark or exempt an item, or middle-click to toggle its item-ID blacklist. A second modifier + right-click toggles manual protection.', function()
        return ManualMarkingAvailable() and ns:GetSettings(KEY).autoSellManualMarking == true
    end)
    Check('Show item selling indicators', 'autoSellShowIndicators',
        'Show a coin marker on items selected by selling rules, and a lock marker on protected items.', AutoSellActive)
    UI.Choice(page, nil, 'Selling marker style', 'autoSellIndicatorStyle', {
        {'native', 'Loot Rolls coin'}, {'prominent', 'Prominent gold coin'}, {'peddler', 'Peddler coin'},
    }, 'Choose the coin shown on items marked for sale. Items marked for destruction show the red Loot Rolls Pass icon.', function()
        return AutoSellActive() and ns:GetSettings(KEY).autoSellShowIndicators == true
    end)
    local function SellingMarkerOptionsAvailable()
        return AutoSellActive() and ns:GetSettings(KEY).autoSellShowIndicators == true
    end
    local function MarkerArtworkAvailable()
        return SellingMarkerOptionsAvailable() or DeleteMarkedActive()
    end
    local function SellingMarkerPositionAvailable()
        local integration = ns.BagTweaks:GetIntegration()
        return MarkerArtworkAvailable() and integration.available == true and integration.full == true
            and integration.kind ~= 'generic'
    end
    local function SellingMarkerCornerAvailable()
        local integration = ns.BagTweaks:GetIntegration()
        return SellingMarkerPositionAvailable() and integration.kind ~= 'baganator'
    end
    UI.Choice(page, nil, 'Marker corner', 'autoSellIndicatorCorner', {
        {'TOPLEFT', 'Top left'}, {'TOPRIGHT', 'Top right'},
        {'BOTTOMLEFT', 'Bottom left'}, {'BOTTOMRIGHT', 'Bottom right'},
    }, 'Choose which corner of each item icon receives the selling or protection marker. Baganator controls the corner in Customize Baganator > Icons > Icon Corners.', SellingMarkerCornerAvailable)
    local markerScale = UI.Number(page, nil, 'Marker scale', 'autoSellIndicatorScale', .5, 2, .05, 'x', MarkerArtworkAvailable)
    UI.Tooltip(markerScale, 'Marker scale',
        'In Baganator, this scale is relative to its configured item icon size.')
    local markerX = UI.Number(page, nil, 'Marker X offset', 'autoSellIndicatorXOffset', -16, 16, 1, 'px', SellingMarkerPositionAvailable)
    local markerY = UI.Number(page, nil, 'Marker Y offset', 'autoSellIndicatorYOffset', -16, 16, 1, 'px', SellingMarkerPositionAvailable)
    UI.Tooltip(markerX, 'Marker X offset', 'Nudge the marker horizontally. With Baganator, the offset is applied relative to the corner selected in Baganator.')
    UI.Tooltip(markerY, 'Marker Y offset', 'Nudge the marker vertically. With Baganator, the offset is applied relative to the corner selected in Baganator.')
    Check('Stop at the merchant buyback limit', 'autoSellLimitBuyback',
        'Leave room in the merchant buyback list for recently sold items. Forever uses a 12-item buyback list.', AutoSellActive)
    Check('Show a sale summary', 'autoSellSummary', 'Report only sales confirmed by a live slot change.', AutoSellActive)
    Check('Allow selling alongside another auto-sell addon', 'autoSellAllowCompeting',
        'By default Bag Tweaks will not start real sales while Peddler, SellJunk, Scrap, or Dejunk is loaded.', AutoSellActive)
    page.layout:Text('Protected items always stay protected. Manual selling marks do not make an item eligible for Delete Cheapest Item. Baganator chooses the marker corner; the X and Y offsets remain available to nudge it within that corner.')

    page.layout:Heading('Generic / Custom Frame')
    page.layout:Text('Generic mode only adds the two utility buttons. It scans live carried bags only when a button is clicked and never enables Auto Sell, item indicators, or inventory tracking.')
    local frameRow = CreateFrame('Frame', nil, page)
    local frameLabel = frameRow:CreateFontString(nil, 'ARTWORK', UI.labelFont)
    frameLabel:SetText('Parent frame name')
    frameLabel:SetPoint('LEFT', frameRow, 'LEFT', 0, 0)
    local frameName = UI.CreateEditBox(frameRow, nil, 220)
    frameName:SetPoint('LEFT', frameLabel, 'RIGHT', 10, 0)
    frameName:SetAutoFocus(false)
    page.layout:Add(frameRow, function(width)
        frameLabel:SetWidth(156)
        frameName:SetWidth(math.max(100, width - 168))
        return 24
    end)
    frameName:SetScript('OnEnterPressed', function(self)
        local text = self:GetText() or ''
        text = text:match('^%s*(.-)%s*$')
        if text == '' or text:match('^[%w_]+$') then
            ns:SetSetting(KEY, 'genericParentFrame', text)
            self:ClearFocus()
        else
            self:SetText(ns:GetSettings(KEY).genericParentFrame or '')
            self:ClearFocus()
        end
    end)
    frameName:SetScript('OnEscapePressed', function(self)
        self:SetText(ns:GetSettings(KEY).genericParentFrame or '')
        self:ClearFocus()
    end)

    local genericControls = {}
    local function IsGenericMode()
        local settings = ns:GetSettings(KEY)
        return settings.enabled == true and settings.integrationMode == 'generic'
    end
    genericControls[#genericControls + 1] = UI.Choice(page, nil, 'Anchor point', 'genericAnchor', {
        {'TOPLEFT','Top left'}, {'TOP','Top'}, {'TOPRIGHT','Top right'},
        {'LEFT','Left'}, {'CENTER','Center'}, {'RIGHT','Right'},
        {'BOTTOMLEFT','Bottom left'}, {'BOTTOM','Bottom'}, {'BOTTOMRIGHT','Bottom right'},
    }, 'Anchor the utility buttons to the selected target frame.', IsGenericMode)
    genericControls[#genericControls + 1] = UI.Number(page, nil, 'X offset', 'genericXOffset', -300, 300, 1, 'px', IsGenericMode)
    genericControls[#genericControls + 1] = UI.Number(page, nil, 'Y offset', 'genericYOffset', -300, 300, 1, 'px', IsGenericMode)
    genericControls[#genericControls + 1] = UI.Number(page, nil, 'Scale', 'genericScale', .5, 2, .05, 'x', IsGenericMode)
    local resetPosition = UI.Action(page, nil, 'Reset button position', 170, function()
        ns:SetSetting(KEY, 'genericParentFrame', '')
        ns:SetSetting(KEY, 'genericAnchor', 'BOTTOMRIGHT')
        ns:SetSetting(KEY, 'genericXOffset', 0)
        ns:SetSetting(KEY, 'genericYOffset', 0)
        ns:SetSetting(KEY, 'genericScale', 1)
        frameName:SetText('')
    end, 'enabled')
    genericControls[#genericControls + 1] = resetPosition

    page.layout:Heading('Integration status')
    local status = page.layout:Text('')
    local function RefreshCategoryControls()
        local categories = ns.BagTweaksAPI.GetAvailableCategories()
        if #categories > 0 and not categoryHeadingAdded then
            page.layout:Heading('Bag category protections')
            page.layout:Text('These protections are saved per character and apply to both automatic selling and Delete Cheapest Item.')
            categoryHeadingAdded = true
        end
        for _, category in ipairs(categories) do
            if not categoryControls[category] then
                local row = CreateFrame('Frame', nil, page)
                local label = row:CreateFontString(nil, 'ARTWORK', UI.labelFont)
                label:SetText(category)
                label:SetJustifyH('LEFT')
                local sell = UI.CreateCheckbox(row, nil, 'Protect from Auto Sell', false)
                local delete = UI.CreateCheckbox(row, nil, 'Protect from deletion', false)
                sell:SetPoint('LEFT', row, 'LEFT', 0, 0)
                delete:SetPoint('LEFT', sell, 'RIGHT', 170, 0)
                page.layout:Add(row, function(width)
                    label:SetWidth(190)
                    label:SetPoint('LEFT', row, 'LEFT', 0, 0)
                    sell:ClearAllPoints()
                    sell:SetPoint('LEFT', label, 'RIGHT', 10, 0)
                    delete:ClearAllPoints()
                    delete:SetPoint('LEFT', sell, 'RIGHT', 150, 0)
                    return 28
                end)
                UI.Tooltip(sell, 'Protect from Auto Sell', 'Items in this category will never be sold automatically.')
                UI.Tooltip(delete, 'Protect from deletion', 'Items in this category will never be offered by Delete Cheapest Item.')
                sell:SetScript('OnClick', function(self)
                    ns.BagTweaksAPI.SetCategoryProtected(category, 'selling', self:GetChecked() == true)
                end)
                delete:SetScript('OnClick', function(self)
                    ns.BagTweaksAPI.SetCategoryProtected(category, 'deletion', self:GetChecked() == true)
                end)
                categoryControls[category] = {sell = sell, delete = delete}
            end
            local controls = categoryControls[category]
            controls.sell:SetChecked(ns.BagTweaksAPI.IsCategoryProtected(category, 'selling'))
            controls.delete:SetChecked(ns.BagTweaksAPI.IsCategoryProtected(category, 'deletion'))
        end
    end
    local function RefreshStatus()
        local diagnostics = ns.BagTweaks:GetDiagnostics()
        local lines = {
            'Active integration: ' .. tostring(diagnostics.integration),
            'Inventory provider: ' .. tostring(diagnostics.provider),
            'Live current-character data: ' .. (diagnostics.live and 'available' or 'unavailable'),
            'Auto Sell: ' .. (diagnostics.autoSellAvailable and 'available' or 'unavailable for this integration'),
            'Bag category data: ' .. (diagnostics.categoryInformationAvailable and 'available' or 'not exposed by the public integration API'),
            'Current mode: ' .. (diagnostics.dryRun and 'dry run' or 'real item operations'),
        }
        status:SetText(table.concat(lines, '\n'))
        local integrationMode = ns:GetSettings(KEY).integrationMode
        local canSell = diagnostics.autoSellAvailable and integrationMode ~= 'generic'
        autoSell:SetEnabled(ns:GetSettings(KEY).enabled and canSell)
        autoSell:SetAlpha(autoSell:IsEnabled() and 1 or .5)
        local generic = ns:GetSettings(KEY).enabled and integrationMode == 'generic'
        frameName:SetEnabled(generic)
        frameName:SetAlpha(generic and 1 or .5)
        for _, control in ipairs(genericControls) do
            control:SetEnabled(generic)
            control:SetAlpha(generic and 1 or .5)
        end
        frameName:SetText(ns:GetSettings(KEY).genericParentFrame or '')
        if integrationDropdown and integrationDropdown.RefreshChoices then integrationDropdown:RefreshChoices() end
        RefreshCategoryControls()
        page:Reflow()
    end
    for _, setting in ipairs({'enabled','integrationMode','dryRun','openLootablesEnabled','deleteCheapestEnabled',
        'autoSellEnabled','autoSellManualMarking','autoSellShowIndicators','deleteMarkedAtVendorEnabled'}) do
        page:Watch(setting, RefreshStatus)
    end
    page:HookScript('OnShow', RefreshStatus)
    ns.BagTweaks.RefreshOptionsStatus = RefreshStatus
    ns.BagTweaks.RefreshIntegrationOptions = function()
        if integrationDropdown and integrationDropdown.RefreshChoices then integrationDropdown:RefreshChoices() end
    end
    RefreshStatus()
end)
