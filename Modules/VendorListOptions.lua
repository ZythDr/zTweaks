local _, ns = ...
local KEY = 'vendorList'

local animationChoices = {{'off', 'Off'}, {'fast', 'Fast'}, {'medium', 'Medium'}, {'slow', 'Slow'}}
local questHighlightStyleChoices = {
    {'row', 'Row color'}, {'icon', 'Icon glow'}, {'both', 'Both'},
}
local anchorChoices = {
    {'TOPLEFT', 'Top Left'}, {'TOP', 'Top'}, {'TOPRIGHT', 'Top Right'},
    {'LEFT', 'Left'}, {'CENTER', 'Center'}, {'RIGHT', 'Right'},
    {'BOTTOMLEFT', 'Bottom Left'}, {'BOTTOM', 'Bottom'}, {'BOTTOMRIGHT', 'Bottom Right'},
}
local highlights = {
    {'Favorites', 'favorite', 'Favorite'},
    {'Recipe reagents', 'reagent', 'Reagent'},
    {'Already known', 'known', 'Known'},
    {'Required quest items', 'quest', 'Quest'},
    {'Unusable', 'unusable', 'Unusable'},
    {'Brighter rows', 'normal', 'Normal'},
    {'Darker rows', 'alternate', 'Alternate'},
    {'Sold out', 'soldOut', 'SoldOut'},
    {'Quantity glow', 'quantity', 'Quantity'},
}

local UI = ns.OptionsUI

ns:RegisterOptionsPage(KEY, function(page)
    UI.Check(page, 'zTweaksVendorListToggle', 'Enable Vendor List', 'enabled',
        'Replace the merchant item grid with a searchable list. The Blizzard vendor window and controls remain in place.')

    page.layout:Heading('Appearance and sizing')
    UI.Number(page, 'zTweaksVendorRowHeightSlider', 'Vendor row height', 'rowHeight', 20, 40, 2, 'px')
    UI.Choice(page, 'zTweaksVendorReorderAnimation', 'List animations', 'reorderAnimation', animationChoices,
        'Smoothly animate vendor items when their sorting priority or visibility changes.')
    UI.Check(page, 'zTweaksVendorSizeOverrideToggle', 'Override vendor text and currency sizes', 'sizeOverride',
        'Enable separate item name and price sizing. Coin and alternate currency icons scale with the currency text size.')
    UI.Number(page, 'zTweaksVendorItemTextSizeSlider', 'Item name size', 'itemTextSize', 10, 18, 1, 'px', 'sizeOverride')
    UI.Number(page, 'zTweaksVendorCurrencySizeSlider', 'Currency size', 'currencySize', 10, 18, 1, 'px', 'sizeOverride')

    page.layout:Heading('Tooltip positioning')
    UI.Choice(page, 'zTweaksVendorTooltipAnchorPoint', 'Tooltip corner', 'tooltipAnchorPoint', anchorChoices,
        'Choose which tooltip corner attaches to the vendor row.')
    UI.Choice(page, 'zTweaksVendorTooltipRowPoint', 'Row corner', 'tooltipRelativePoint', anchorChoices,
        'Choose the point on the vendor row that the tooltip attaches to.')

    page.layout:Heading('Sorting')
    UI.Check(page, 'zTweaksVendorPrioritizeQuestItems', 'Prioritize required quest items', 'prioritizeQuestItems',
        'Move merchant items needed for outstanding item-collection quest objectives to the top of the list.')

    page.layout:Heading('Quest item highlighting')
    UI.Choice(page, 'zTweaksVendorQuestHighlightStyle', 'Quest item highlight style', 'questHighlightStyle',
        questHighlightStyleChoices,
        'Choose whether required quest items use row coloration, an icon glow, or both.')
    local glowOpacity = UI.Number(page, 'zTweaksVendorQuestIconGlowOpacity', 'Icon glow opacity',
        'questIconGlowOpacity', 0, 1, .01, '%')

    page.layout:Heading('Row colors and opacity')
    local questRowOpacity
    for _, highlight in ipairs(highlights) do
        local label, prefix, suffix = unpack(highlight)
        local name = 'zTweaksVendor' .. suffix .. 'Highlight'
        local slider = UI.Number(page, name .. 'Opacity', label, prefix .. 'HighlightOpacity', 0, 1, .01, '%',
            nil, prefix .. 'HighlightColor', name .. 'Swatch')
        if prefix == 'quest' then questRowOpacity = slider end
    end

    local function SetDependentControlActive(slider, editName, swatchName, active)
        local row = slider and slider:GetParent() and slider:GetParent():GetParent()
        if row then row:SetAlpha(active and 1 or 0.5) end
        if slider then slider:SetEnabled(active) end
        local edit = editName and _G[editName]
        if edit then
            if not active then edit:ClearFocus() end
            edit:EnableMouse(active)
            edit:EnableKeyboard(active)
        end
        local swatch = swatchName and _G[swatchName]
        if swatch then swatch:SetEnabled(active) end
    end

    local function UpdateQuestHighlightControlAvailability()
        local style = ns:GetSettings(KEY).questHighlightStyle or 'both'
        SetDependentControlActive(glowOpacity, 'zTweaksVendorQuestIconGlowOpacityValue', nil,
            style ~= 'row')
        SetDependentControlActive(questRowOpacity, 'zTweaksVendorQuestHighlightOpacityValue',
            'zTweaksVendorQuestHighlightSwatch', style ~= 'icon')
    end
    page:Watch('questHighlightStyle', UpdateQuestHighlightControlAvailability)
    UpdateQuestHighlightControlAvailability()

    page.layout:Text('Search and item filters are available directly on the merchant window.')
end)
