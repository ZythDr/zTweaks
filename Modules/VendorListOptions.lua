local _, ns = ...
local KEY = 'vendorList'

local animationChoices = {{'off', 'Off'}, {'fast', 'Fast'}, {'medium', 'Medium'}, {'slow', 'Slow'}}
local anchorChoices = {
    {'TOPLEFT', 'Top Left'}, {'TOP', 'Top'}, {'TOPRIGHT', 'Top Right'},
    {'LEFT', 'Left'}, {'CENTER', 'Center'}, {'RIGHT', 'Right'},
    {'BOTTOMLEFT', 'Bottom Left'}, {'BOTTOM', 'Bottom'}, {'BOTTOMRIGHT', 'Bottom Right'},
}
local highlights = {
    {'Favorites', 'favorite', 'Favorite'},
    {'Recipe reagents', 'reagent', 'Reagent'},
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

    page.layout:Heading('Row colors and opacity')
    for _, highlight in ipairs(highlights) do
        local label, prefix, suffix = unpack(highlight)
        local name = 'zTweaksVendor' .. suffix .. 'Highlight'
        UI.Number(page, name .. 'Opacity', label, prefix .. 'HighlightOpacity', 0, 1, .01, '%',
            nil, prefix .. 'HighlightColor', name .. 'Swatch')
    end
    page.layout:Text('Search and item filters are available directly on the merchant window.')
end)
