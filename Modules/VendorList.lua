local _, ns = ...
local VendorList = {rows = {}, entries = {}, visibleEntries = {}, active = false, rowHeight = 24}
local slotDefaults = {}
for _, option in ipairs(ns.VendorFilters.slotOptions) do slotDefaults[option.key] = true end
ns:RegisterModule('vendorList', VendorList, {
    enabled = true, rowHeight = 24, hideUnusable = false, hideSoldOut = false,
    filterProfessions = false, filterClasses = false, sizeOverride = false,
    itemTextSize = 14, currencySize = 14, slots = slotDefaults,
})
local updateEvents = {'MERCHANT_UPDATE', 'MERCHANT_FILTER_ITEM_UPDATE', 'PLAYER_MONEY',
    'BAG_UPDATE_DELAYED', 'CURRENCY_DISPLAY_UPDATE', 'GET_ITEM_INFO_RECEIVED'}
local QUANTITY_BUTTON_WIDTH = 14
-- Blizzard's MoneyFrame places the final coin 13 px inside the frame itself.
local MONEY_FRAME_RIGHT_INSET, ALT_CURRENCY_RIGHT_INSET = 7, 17
local SCROLLBAR_WIDTH, SCROLLBAR_OFFSET = 8, 1
local MERCHANT_LIST_BOTTOM, BUYBACK_LIST_BOTTOM = 86, 34
local unpackValues = unpack or table.unpack

local function ApplyFontSize(fontString, size)
    if not fontString or not fontString.GetFont or not fontString.SetFont then return end
    if not fontString.zTweaksBaseFont then
        local file, originalSize, flags = fontString:GetFont()
        fontString.zTweaksBaseFont = {file, originalSize, flags}
    end
    local base = fontString.zTweaksBaseFont
    fontString:SetFont(base[1], size or base[2], base[3])
    return base[2] or size or 12
end

local function ApplySizedTexture(texture, baseKey, size)
    if not texture or not texture.GetWidth or not texture.SetSize then return end
    local width, height = texture:GetWidth(), texture:GetHeight()
    if not texture[baseKey] then texture[baseKey] = {width, height} end
    local base = texture[baseKey]
    if size and size > 0 then texture:SetSize(size, size)
    elseif base[1] and base[2] then texture:SetSize(base[1], base[2]) end
end

local function ApplyCurrencySizing(money, alt, enabled, size)
    local scale = 1
    local desiredSize = tonumber(size) or 14
    local buttons = {}
    if money and money.GetName then
        local prefix = money:GetName()
        for _, denomination in ipairs({'Gold', 'Silver', 'Copper'}) do
            local button = _G[prefix .. denomination .. 'Button']
            local text = _G[prefix .. denomination .. 'ButtonText']
                or (button and (button.Text or (button.GetFontString and button:GetFontString())))
            if text then
                local baseSize = ApplyFontSize(text, enabled and desiredSize or nil)
                local factor = enabled and desiredSize / math.max(1, baseSize) or 1
                scale = factor
                local icon = button and button.GetNormalTexture and button:GetNormalTexture()
                ApplySizedTexture(icon, 'zTweaksBaseIconSize', enabled and desiredSize or nil)
                if not text.zTweaksBasePoints and text.GetNumPoints and text.GetPoint then
                    text.zTweaksBasePoints = {}
                    for pointIndex = 1, text:GetNumPoints() do
                        text.zTweaksBasePoints[pointIndex] = {text:GetPoint(pointIndex)}
                    end
                end
                if enabled and button and text.SetPoint and text.ClearAllPoints then
                    text:ClearAllPoints()
                    text:SetPoint('RIGHT', button, 'RIGHT', -(icon and icon.GetWidth and icon:GetWidth() or 0), MONEY_TEXT_VADJUST or 0)
                elseif text.zTweaksBasePoints and text.ClearAllPoints and text.SetPoint then
                    text:ClearAllPoints()
                    for _, point in ipairs(text.zTweaksBasePoints) do text:SetPoint(unpackValues(point)) end
                end
                buttons[#buttons + 1] = {button = button, text = text, icon = icon, factor = factor}
            end
        end
    end
    if alt and alt.GetName then
        local prefix = alt:GetName()
        local altWidth = 0
        local visibleTokens = 0
        for index = 1, MAX_ITEM_COST do
            local name = prefix .. 'Item' .. index
            local button = _G[name]
            local text = _G[name .. 'Text'] or (button and (button.Text or button.Count))
            local icon = _G[name .. 'Texture'] or (button and (button.Texture or button.Icon))
            local baseSize
            if text then baseSize = ApplyFontSize(text, enabled and desiredSize or nil) end
            local factor = enabled and desiredSize / math.max(1, baseSize or 12) or 1
            ApplySizedTexture(icon, 'zTweaksBaseIconSize', enabled and desiredSize or nil)
            if button and button.SetWidth then
                if enabled and text and text.GetStringWidth and icon and icon.GetWidth then
                    button:SetWidth(text:GetStringWidth() + icon:GetWidth() + 1)
                elseif button.zTweaksBaseWidth then
                    button:SetWidth(button.zTweaksBaseWidth * factor)
                else
                    button.zTweaksBaseWidth = button:GetWidth()
                    button:SetWidth(button.zTweaksBaseWidth * factor)
                end
            end
            if button and button.IsShown and button:IsShown() then
                visibleTokens = visibleTokens + 1
                altWidth = altWidth + button:GetWidth()
            end
        end
        if enabled and alt.SetWidth then alt:SetWidth(altWidth + math.max(0, visibleTokens - 1) * 4) end
    end
    if enabled and money and money.SetWidth then
        local extraWidth = 0
        for _, item in ipairs(buttons) do
            local button, text, icon = item.button, item.text, item.icon
            if button and text and button.SetWidth and text.GetStringWidth then
                local oldWidth = button:GetWidth()
                local iconWidth = icon and icon.GetWidth and icon:GetWidth() or 0
                local newWidth = text:GetStringWidth() + iconWidth
                button:SetWidth(newWidth)
                if button:IsShown() then extraWidth = extraWidth + newWidth - oldWidth end
            end
        end
        money:SetWidth(math.max(1, money:GetWidth() + extraWidth))
    end
end

local function FadeScrollbarArt(object)
    if not object then return end
    if object.GetObjectType and object:GetObjectType() == 'Texture' then
        object:SetAlpha(0)
    elseif object.GetRegions then
        for _, region in ipairs({object:GetRegions()}) do
            if region.GetObjectType and region:GetObjectType() == 'Texture' then region:SetAlpha(0) end
        end
    end
end

local function CreateScrollbarSlices(host, prefix, middleAtlas, inset)
    local art = {}
    for _, key in ipairs({'Begin', 'Middle', 'End'}) do
        art[key] = host:CreateTexture(nil, 'ARTWORK')
        art[key]:SetWidth(8)
    end
    art.Begin:SetAtlas(prefix .. '-top', true)
    art.Begin:SetWidth(8)
    art.Begin:SetPoint('TOP', host, 'TOP', 0, -inset)
    art.End:SetAtlas(prefix .. '-bottom', true)
    art.End:SetWidth(8)
    art.End:SetPoint('BOTTOM', host, 'BOTTOM', 0, inset)
    art.Middle:SetAtlas(middleAtlas)
    art.Middle:SetPoint('TOPLEFT', art.Begin, 'BOTTOMLEFT')
    art.Middle:SetPoint('BOTTOMRIGHT', art.End, 'TOPRIGHT')
    return art
end

local function StyleScrollbarStepper(button, direction)
    if not button then return end
    button:SetAlpha(1)
    if button.zTweaksArrow then return end
    FadeScrollbarArt(button)
    for _, method in ipairs({'GetNormalTexture', 'GetPushedTexture', 'GetDisabledTexture', 'GetHighlightTexture'}) do
        if type(button[method]) == 'function' then FadeScrollbarArt(button[method](button)) end
    end
    local arrow = button:CreateTexture(nil, 'OVERLAY')
    arrow:SetSize(17, 11)
    arrow:SetPoint('CENTER', button, 'CENTER')
    button.zTweaksArrow = arrow
    local hovered, pressed = false, false
    local function Update()
        local enabled = not button.IsEnabled or button:IsEnabled()
        local suffix = enabled and (pressed and '-down' or hovered and '-over' or '') or ''
        arrow:SetAtlas('minimal-scrollbar-arrow-' .. direction .. suffix)
        arrow:SetAlpha(enabled and 1 or 0.45)
    end
    if button.HookScript then
        button:HookScript('OnEnter', function() hovered = true; Update() end)
        button:HookScript('OnLeave', function() hovered = false; pressed = false; Update() end)
        button:HookScript('OnMouseDown', function() pressed = true; Update() end)
        button:HookScript('OnMouseUp', function() pressed = false; Update() end)
        button:HookScript('OnEnable', Update)
        button:HookScript('OnDisable', Update)
    end
    Update()
end

local function StyleVendorScrollbar(bar, scroll, getMaxScroll)
    if not bar or (bar.IsForbidden and bar:IsForbidden()) or bar.zTweaksMinimalStyled then return end
    bar.zTweaksMinimalStyled = true
    local points = {}
    if bar.GetNumPoints and bar.GetPoint then
        for index = 1, bar:GetNumPoints() do points[index] = {bar:GetPoint(index)} end
    end
    bar:SetWidth(SCROLLBAR_WIDTH)
    if #points > 0 then
        -- Keep the template's outside-the-content anchor and nudge it 1 px left.
        bar:ClearAllPoints()
        for _, point in ipairs(points) do
            local x = point[4] or 0
            point[4] = x - SCROLLBAR_OFFSET
            bar:SetPoint(unpackValues(point))
        end
    end
    FadeScrollbarArt(bar)
    for _, key in ipairs({'Background', 'Backplate', 'Top', 'Bottom', 'TopTexture', 'BottomTexture'}) do
        local part = bar[key]
        if part and part.SetAlpha then part:SetAlpha(0) end
    end
    local name = bar.GetName and bar:GetName()
    local back = bar.Back or bar.ScrollUpButton or bar.UpButton
        or (name and _G[name .. 'ScrollUpButton'])
    local forward = bar.Forward or bar.ScrollDownButton or bar.DownButton
        or (name and _G[name .. 'ScrollDownButton'])
    StyleScrollbarStepper(back, 'top')
    StyleScrollbarStepper(forward, 'bottom')

    local function UpdateScrollEndStates(value)
        value = tonumber(value) or (bar.GetValue and bar:GetValue()) or 0
        local maximum = getMaxScroll and getMaxScroll()
        if maximum == nil and bar.GetMinMaxValues then
            local minimum
            minimum, maximum = bar:GetMinMaxValues()
            maximum = math.max(0, (maximum or 0) - (minimum or 0))
        end
        maximum = math.max(0, maximum or 0)
        if back then back:SetEnabled(value > 0.5) end
        if forward then forward:SetEnabled(value < maximum - 0.5) end
    end
    if bar.HookScript then
        bar:HookScript('OnValueChanged', function(_, value) UpdateScrollEndStates(value) end)
    end
    bar.zTweaksUpdateEndStates = UpdateScrollEndStates
    UpdateScrollEndStates()

    local track = bar.Track
    if track then FadeScrollbarArt(track) end
    -- The legacy Track frame can stop short of the slider's usable height.
    -- Skin the slider itself so the caps and middle meet without vertical gaps.
    bar.zTweaksTrack = CreateScrollbarSlices(bar, 'minimal-scrollbar-track',
        '!minimal-scrollbar-track-middle', 0)
    local thumb = (bar.GetThumb and bar:GetThumb())
        or (bar.GetThumbTexture and bar:GetThumbTexture()) or bar.Thumb or (track and track.Thumb)
    if not thumb then return end
    local stateOwner = thumb
    if thumb.GetObjectType and thumb:GetObjectType() == 'Texture' then
        thumb:SetAlpha(0)
        stateOwner = thumb:GetParent() or bar
    else
        FadeScrollbarArt(thumb)
    end
    -- Keep the native thumb at its template size for correct slider dragging.
    -- The taller proportional handle is purely visual and follows the value.
    local visualHost = CreateFrame('Frame', nil, bar)
    visualHost:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 1) + 1)
    visualHost:EnableMouse(false)
    bar.zTweaksThumbOverlay = visualHost
    bar.zTweaksThumb = CreateScrollbarSlices(visualHost, 'minimal-scrollbar-small-thumb',
        'minimal-scrollbar-small-thumb-middle', 0)
    local function SetShown(region, shown)
        if region.SetShown then region:SetShown(shown)
        elseif shown then region:Show()
        else region:Hide() end
    end
    local function UpdateThumbSize()
        local maximum = getMaxScroll and getMaxScroll()
        if maximum == nil and scroll and scroll.GetVerticalScrollRange then
            maximum = scroll:GetVerticalScrollRange()
        end
        maximum = math.max(0, tonumber(maximum) or 0)
        local viewportHeight = scroll and scroll.GetHeight and scroll:GetHeight() or 0
        local trackHeight = bar.GetHeight and bar:GetHeight() or 0
        local canScroll = maximum > 0.5 and viewportHeight > 0 and trackHeight > 0
        SetShown(thumb, canScroll)
        SetShown(visualHost, canScroll)
        if not canScroll then return end

        local contentHeight = viewportHeight + maximum
        local height = trackHeight * viewportHeight / contentHeight
        height = math.max(math.min(16, trackHeight), math.min(trackHeight, height))
        local minValue = 0
        if bar.GetMinMaxValues then minValue = select(1, bar:GetMinMaxValues()) or 0 end
        local value = bar.GetValue and bar:GetValue() or minValue
        local progress = math.max(0, math.min(1, (value - minValue) / maximum))
        local offset = (trackHeight - height) * progress
        visualHost:ClearAllPoints()
        visualHost:SetPoint('TOPLEFT', bar, 'TOPLEFT', 0, -offset)
        visualHost:SetSize(SCROLLBAR_WIDTH, height)
    end
    bar.zTweaksUpdateThumb = UpdateThumbSize
    if bar.HookScript then bar:HookScript('OnValueChanged', UpdateThumbSize) end
    if scroll and scroll.HookScript then
        scroll:HookScript('OnScrollRangeChanged', UpdateThumbSize)
        scroll:HookScript('OnSizeChanged', UpdateThumbSize)
    end
    UpdateThumbSize()
    local function SetThumbState(suffix)
        local art = bar.zTweaksThumb
        art.Begin:SetAtlas('minimal-scrollbar-small-thumb-top' .. suffix)
        art.Middle:SetAtlas('minimal-scrollbar-small-thumb-middle' .. suffix)
        art.End:SetAtlas('minimal-scrollbar-small-thumb-bottom' .. suffix)
    end
    if stateOwner.HookScript then
        stateOwner:HookScript('OnEnter', function() SetThumbState('-over') end)
        stateOwner:HookScript('OnLeave', function() SetThumbState('') end)
        stateOwner:HookScript('OnMouseDown', function() SetThumbState('-down') end)
        stateOwner:HookScript('OnMouseUp', function() SetThumbState('') end)
    end
end

local function CancelBinding(button)
    local row = button and button:GetParent()
    if StackSplitFrame and (StackSplitFrame.owner == button or (row and StackSplitFrame.owner == row.Quantity)) then
        StackSplitFrame:Hide()
    end
    if GameTooltip and GameTooltip:IsOwned(button) then
        GameTooltip:Hide(); MerchantFrame.itemHover = nil; ResetCursor()
    end
    if MerchantFrame.extendedCost == button then MerchantFrame.extendedCost = nil end
    if MerchantFrame.highPrice == button then MerchantFrame.highPrice = nil end
end

local function UpdateCosts(row, index, info, buyback, iconSize)
    local prefix = row:GetName()
    local money, alt = _G[prefix .. 'MoneyFrame'], _G[prefix .. 'AltCurrencyFrame']
    local price = info.price or 0
    local affordable = buyback and GetMoney() >= price or (not buyback and CanAffordMerchantItem(index))
    local used, width = 0, 0
    if not buyback and info.hasExtendedCost then
        for slot = 1, math.min(GetMerchantItemCostInfo(index), MAX_ITEM_COST) do
            local texture, amount, link = GetMerchantItemCostItem(index, slot)
            if texture then
                used = used + 1
                local name = prefix .. 'AltCurrencyFrameItem' .. used
                local button = _G[name]
                button.index, button.item, button.itemLink = index, slot, link
                AltCurrencyFrame_Update(name, texture, amount, affordable)
                button:Show()
                width = width + button:GetWidth() + (used > 1 and 4 or 0)
            end
        end
    end
    for slot = used + 1, MAX_ITEM_COST do _G[prefix .. 'AltCurrencyFrameItem' .. slot]:Hide() end
    local hasQuantityButton = row.Quantity and row.Quantity:IsShown()
    local moneyInset = buyback and (MONEY_FRAME_RIGHT_INSET - QUANTITY_BUTTON_WIDTH) or MONEY_FRAME_RIGHT_INSET
    alt:ClearAllPoints()
    alt:SetWidth(math.max(1, width))
    alt:SetPoint('RIGHT', row, 'RIGHT', -ALT_CURRENCY_RIGHT_INSET, 0)
    alt:SetShown(used > 0)
    money:ClearAllPoints()
    if used > 0 then money:SetPoint('RIGHT', alt, 'LEFT', -5, 0)
    else money:SetPoint('RIGHT', row, 'RIGHT', -moneyInset, 0) end
    money:SetShown(not info.hasExtendedCost or price > 0 or buyback)
    if money:IsShown() then
        MoneyFrame_SetMaxDisplayWidth(money,
            math.max(40, math.min(120, row:GetWidth() - iconSize
                - (used > 0 and ALT_CURRENCY_RIGHT_INSET or moneyInset) - width)))
        MoneyFrame_Update(money:GetName(), price)
        SetMoneyFrameColor(money, affordable == false and 'gray' or nil)
        local settings = ns:GetSettings('vendorList')
        if settings.sizeOverride then
            local currencySize = tonumber(settings.currencySize) or 14
            for _, denomination in ipairs({'Gold', 'Silver', 'Copper'}) do
                local text = _G[money:GetName() .. denomination .. 'ButtonText']
                ApplyFontSize(text, currencySize)
            end
            -- Re-run Blizzard's denomination fitting with the chosen font size.
            MoneyFrame_Update(money:GetName(), price)
        end
    end
    row.Name:ClearAllPoints()
    row.Name:SetPoint('LEFT', row, 'LEFT', iconSize + 10, 0)
    local cost = money:IsShown() and money or (used > 0 and alt or (hasQuantityButton and row.Quantity) or row)
    row.Name:SetPoint('RIGHT', cost, cost == row and 'RIGHT' or 'LEFT', -6, 0)
    local settings = ns:GetSettings('vendorList')
    local custom = settings.sizeOverride == true
    ApplyFontSize(row.Name, custom and (tonumber(settings.itemTextSize) or 14) or nil)
    if row.Name.SetHeight then row.Name:SetHeight(custom and math.max(16, (tonumber(settings.itemTextSize) or 14) + 2) or 16) end
    ApplyCurrencySizing(money, alt, custom, settings.currencySize)
end

function VendorList:GetRowStyle(entry, index)
    local info = entry.info or {}
    if info.isUsable == false or info.isPurchasable == false then return 'unusable' end
    if not entry.buyback and info.numAvailable == 0 then return 'soldOut' end
    return index % 2 == 0 and 'alternate' or 'normal'
end

function VendorList:BuildVisibleEntries()
    local settings = ns:GetSettings('vendorList')
    local buybackTab = MerchantFrame and MerchantFrame.selectedTab == 2
    local query = not buybackTab and self.searchBox and self.searchBox:GetText() or ''
    query = (query or ''):lower():match('^%s*(.-)%s*$')
    local needsRules = not buybackTab and (settings.filterProfessions or settings.filterClasses
        or (ns.VendorFilters and ns.VendorFilters:HasSlotFilter(settings))
    )
    if needsRules and (settings.filterProfessions or settings.filterClasses) and ns.VendorFilters then
        ns.VendorFilters:Prepare()
    end
    local visible = {}
    for _, entry in ipairs(self.entries) do
        local exemptFromMerchantFilters = buybackTab or entry.buyback
        local match = exemptFromMerchantFilters or query == '' or entry.searchText:find(query, 1, true) ~= nil
        local filtered = not exemptFromMerchantFilters and ns.VendorFilters
            and ns.VendorFilters:ShouldHide(entry, settings)
        if match and not filtered then
            visible[#visible + 1] = entry
        end
    end
    self.visibleEntries = visible
    self.count = #visible
    return self.count
end

function VendorList:ApplyFilters(resetScroll)
    if not self.scroll then return end
    self:BuildVisibleEntries()
    self.revision = (self.revision or 0) + 1
    self.child:SetWidth(self.scroll:GetWidth())
    self.child:SetHeight(math.max(1, self.count * self.rowPitch))
    self.scroll:UpdateScrollChildRect()
    local value = resetScroll and 0 or math.min(self.scroll:GetVerticalScroll(), math.max(0, self.count * self.rowPitch - self.scroll:GetHeight()))
    self.scroll:SetVerticalScroll(value)
    local bar = self.scroll.ScrollBar or _G[self.scroll:GetName() .. 'ScrollBar']
    if bar then
        bar:SetValue(value)
        if bar.zTweaksUpdateEndStates then bar.zTweaksUpdateEndStates(value) end
    end
    if bar and bar.zTweaksUpdateThumb then bar.zTweaksUpdateThumb() end
    self:Render()
end

function VendorList:SetRowHeight(height)
    height = tonumber(height) or 24
    height = math.floor(height / 2 + 0.5) * 2
    height = math.max(20, math.min(40, height))
    self.rowHeight = height
    self.rowPitch = height + math.floor(math.max(0, height - 24) / 8 + 0.5)
    self.iconSize = math.max(17, math.min(34, math.floor(20 + (height - 24) * 12 / 14 + 0.5)))
    if self.scroll then
        for _, row in ipairs(self.rows) do self:StyleRow(row) end
        self:ApplyFilters(false)
    end
end

function VendorList:StyleRow(row)
    local button = row.ItemButton
    local nativeIconSize = button:GetWidth()
    if not nativeIconSize or nativeIconSize <= 0 then
        nativeIconSize = 37
        button:SetSize(nativeIconSize, nativeIconSize)
    end
    local scale = self.iconSize / nativeIconSize
    row:SetHeight(self.rowHeight)
    button:SetScale(scale)
    row.SlotTexture:ClearAllPoints()
    row.SlotTexture:SetPoint('CENTER', button, 'CENTER')
    row.SlotTexture:SetSize(64 * scale, 64 * scale)
    row.Name:SetHeight(16)
    row.Name:SetMaxLines(1)
    row.Name:SetWordWrap(false)
    row.Name:SetJustifyH('LEFT')
    local highlight = row.BuyAreaHighlight
    if highlight then highlight:SetAllPoints() end
    if row.Quantity then
        row.Quantity:SetSize(QUANTITY_BUTTON_WIDTH, math.min(22, self.rowHeight - 2))
        row.Quantity:ClearAllPoints()
        row.Quantity:SetPoint('RIGHT', row, 'RIGHT', 0, 0)
    end
    if row.BuyArea then
        row.BuyArea:ClearAllPoints()
        row.BuyArea:SetPoint('TOPLEFT', row, 'TOPLEFT', self.iconSize + 8, 0)
        row.BuyArea:SetPoint('BOTTOMRIGHT', row.Quantity:IsShown() and row.Quantity or row,
            row.Quantity:IsShown() and 'BOTTOMLEFT' or 'BOTTOMRIGHT', row.Quantity:IsShown() and -2 or -4, 0)
    end
    local separator = row.Separator
    if separator then
        separator:ClearAllPoints()
        separator:SetPoint('BOTTOMLEFT', row, 'BOTTOMLEFT', self.iconSize + 8, 0)
        separator:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -4, 0)
    end
end

function VendorList:CreateRow(slot)
    local row = CreateFrame('Frame', 'zTweaksVendorRow' .. slot, self.child, 'MerchantItemTemplate')
    row:SetSize(self.scroll:GetWidth(), self.rowHeight)
    local button = row.ItemButton
    button:ClearAllPoints()
    button:SetPoint('LEFT', row, 'LEFT', 2, 0)
    _G[row:GetName() .. 'NameFrame']:Hide()
    row.Name:ClearAllPoints()

    row.StatusBackground = row:CreateTexture(nil, 'BACKGROUND', nil, -1)
    row.StatusBackground:SetAllPoints(row)
    row.StatusBackground:SetColorTexture(1, 1, 1, 0.035)
    local area = CreateFrame('Button', nil, row)
    area:SetPoint('TOPLEFT', row, 'TOPLEFT', self.iconSize + 8, 0)
    area:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -22, 0)
    area:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    area:RegisterForDrag('LeftButton')
    area:SetScript('OnClick', function(_, mouse)
        if not button.hasItem then return end
        if IsModifiedClick() then MerchantItemButton_OnModifiedClick(button, mouse)
        else MerchantItemButton_OnClick(button, mouse) end
    end)
    area:SetScript('OnDragStart', function() if button.hasItem then MerchantItemButton_OnClick(button, 'LeftButton') end end)
    area:SetScript('OnEnter', function() if button.hasItem then MerchantItemButton_OnEnter(button) end end)
    area:SetScript('OnLeave', function()
        GameTooltip:Hide(); ResetCursor(); MerchantFrame.itemHover = nil
    end)
    local highlight = area:CreateTexture(nil, 'HIGHLIGHT')
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.08)
    local separator = row:CreateTexture(nil, 'BACKGROUND')
    separator:SetHeight(1)
    separator:SetColorTexture(1, 1, 1, 0.08)
    local quantity = CreateFrame('Button', nil, row)
    quantity:SetSize(QUANTITY_BUTTON_WIDTH, math.min(22, self.rowHeight - 2))
    quantity:SetPoint('RIGHT', row, 'RIGHT', 0, 0)
    quantity:RegisterForClicks('LeftButtonUp')
    quantity:SetNormalTexture('Interface\\PaperDollInfoFrame\\UI-GearManager-FlyoutButton')
    quantity:SetHighlightTexture('Interface\\PaperDollInfoFrame\\UI-GearManager-FlyoutButton')
    quantity:GetNormalTexture():SetTexCoord(0.15625, 0.5, 0.84375, 0.5, 0.15625, 0, 0.84375, 0)
    quantity:GetHighlightTexture():SetTexCoord(0.15625, 1, 0.84375, 1, 0.15625, 0.5, 0.84375, 0.5)
    quantity:SetScript('OnClick', function(button)
        local itemButton = button.itemButton
        if not itemButton or not itemButton.hasItem or MerchantFrame.selectedTab ~= 1 then return end
        local itemIndex = itemButton:GetID()
        local info = C_MerchantFrame.GetItemInfo(itemIndex)
        local maxStack = GetMerchantItemMaxStack(itemIndex)
        if not info or not maxStack or maxStack <= 1 then return end

        local stackCount = info.stackCount or 1
        local canAfford
        if info.price and info.price > 0 then canAfford = math.floor(GetMoney() / (info.price / stackCount))
        else canAfford = maxStack end
        if info.hasExtendedCost then
            for costSlot = 1, math.min(GetMerchantItemCostInfo(itemIndex), MAX_ITEM_COST) do
                local _, amount, link, currencyName = GetMerchantItemCostItem(itemIndex, costSlot)
                if link and not currencyName then
                    local owned = C_Item.GetItemCount(link, false, false, true)
                    canAfford = math.min(canAfford, math.floor(owned / (amount / stackCount)))
                end
            end
        end
        local maximum = math.min(maxStack, canAfford)
        if maximum <= 1 then return end

        if StackSplitFrame and StackSplitFrame.OpenStackSplitFrame then
            StackSplitFrame:OpenStackSplitFrame(maximum, button, 'BOTTOMLEFT', 'TOPLEFT', stackCount)
        elseif OpenStackSplitFrame then
            OpenStackSplitFrame(maximum, button, 'BOTTOMLEFT', 'TOPLEFT')
        end
    end)
    quantity:SetScript('OnEnter', function(button)
        if not button:IsEnabled() then return end
        GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
        GameTooltip:SetText('Choose quantity')
        GameTooltip:Show()
    end)
    quantity:SetScript('OnLeave', GameTooltip_Hide)
    quantity:Hide()
    quantity.SplitStack = function(_, split)
        if row.ItemButton and row.ItemButton.SplitStack then row.ItemButton.SplitStack(row.ItemButton, split) end
    end
    area:SetPoint('BOTTOMRIGHT', quantity, 'BOTTOMLEFT', -2, 0)
    row.Quantity, row.BuyArea, row.BuyAreaHighlight, row.Separator = quantity, area, highlight, separator
    self.rows[slot] = row
    self:StyleRow(row)
    return row
end

local function SetAllSlots(enabled)
    local slots = {}
    for _, option in ipairs(ns.VendorFilters.slotOptions) do slots[option.key] = enabled end
    ns:SetSetting('vendorList', 'slots', slots)
end

local function ToggleSetting(setting)
    local settings = ns:GetSettings('vendorList')
    ns:SetSetting('vendorList', setting, not settings[setting])
end

local function ToggleSlot(key)
    local settings = ns:GetSettings('vendorList')
    local slots = {}
    for _, option in ipairs(ns.VendorFilters.slotOptions) do
        local selected = not settings.slots or settings.slots[option.key] ~= false
        slots[option.key] = selected
    end
    slots[key] = not slots[key]
    ns:SetSetting('vendorList', 'slots', slots)
end

function VendorList:HasActiveFilters()
    local settings = ns:GetSettings('vendorList')
    if settings.hideUnusable or settings.hideSoldOut
        or settings.filterProfessions or settings.filterClasses then
        return true
    end
    for _, option in ipairs(ns.VendorFilters.slotOptions) do
        if settings.slots and settings.slots[option.key] == false then return true end
    end
    return false
end

function VendorList:UpdateFilterResetButton()
    if self.filterResetButton then
        self.filterResetButton:SetShown(self.active and self:HasActiveFilters())
    end
end

function VendorList:ResetFilters()
    local settings = ns:GetSettings('vendorList')
    settings.hideUnusable = false
    settings.hideSoldOut = false
    settings.filterProfessions = false
    settings.filterClasses = false
    local slots = {}
    for _, option in ipairs(ns.VendorFilters.slotOptions) do slots[option.key] = true end
    settings.slots = slots
    if ns.VendorFilters then ns.VendorFilters:CancelClassScans() end
    self:UpdateFilterResetButton()
    if self.active then self:ApplyFilters(true) end
end

local function AddMenuTooltip(description, title, body)
    if description and description.SetTooltip then
        description:SetTooltip(function(tooltip)
            tooltip:SetText(title)
            tooltip:AddLine(body, 1, 1, 1, true)
        end)
    end
end

local function AddLegacyCheckbox(level, label, checked, callback, description)
    UIDropDownMenu_AddButton({text=label, checked=checked, isNotRadio=true,
        keepShownOnClick=true, func=callback,
        tooltipTitle=description and label,
        tooltipText=description,
        tooltipOnButton=description and true or nil}, level)
end

function VendorList:CreateFilterDropdown()
    local dropdownName = 'zTweaksVendorFilterDropdown'
    local dropdownTemplate
    if type(DoesTemplateExist) == 'function' then
        if DoesTemplateExist('WowStyle1FilterDropdownTemplate') then
            dropdownTemplate = 'WowStyle1FilterDropdownTemplate'
        elseif DoesTemplateExist('WowStyle1DropdownTemplate') then
            dropdownTemplate = 'WowStyle1DropdownTemplate'
        end
    end
    local ok, dropdown = pcall(CreateFrame, 'DropdownButton', nil, MerchantFrame, dropdownTemplate)
    if not ok and (C_AddOns and C_AddOns.LoadAddOn or LoadAddOn) then
        if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, 'Blizzard_Menu')
        else pcall(LoadAddOn, 'Blizzard_Menu') end
        ok, dropdown = pcall(CreateFrame, 'DropdownButton', nil, MerchantFrame, dropdownTemplate)
    end
    local useModernMenu = ok and dropdown and type(dropdown.SetupMenu) == 'function'
    if not useModernMenu then
        dropdown = CreateFrame('Frame', dropdownName, MerchantFrame, 'UIDropDownMenuTemplate')
        UIDropDownMenu_SetWidth(dropdown, 96)
        UIDropDownMenu_SetText(dropdown, FILTER or 'Filter')
    else
        local label = dropdown.Text or (dropdown.GetFontString and dropdown:GetFontString())
        if not label then label = dropdown:CreateFontString(nil, 'OVERLAY', 'GameFontNormal') end
        if dropdown.OverrideText then pcall(dropdown.OverrideText, dropdown, FILTER or 'Filter') end
        label:ClearAllPoints()
        label:SetPoint('CENTER', dropdown, 'CENTER', 0, 0)
        if label.SetJustifyH then label:SetJustifyH('CENTER') end
        label:SetText(FILTER or 'Filter')
        dropdown.filterLabel = label
    end
    dropdown:SetPoint('LEFT', self.searchBox, 'RIGHT', 8, 0)
    dropdown:SetSize(98, 20)
    if not useModernMenu and UIDropDownMenu_JustifyText then
        UIDropDownMenu_JustifyText(dropdown, 'CENTER')
    end
    local arrow = dropdown.Arrow
    if not arrow and dropdown.GetRegions then
        for _, region in ipairs({dropdown:GetRegions()}) do
            local atlas = region.GetAtlas and region:GetAtlas()
            if type(atlas) == 'string' and atlas:lower():find('arrow', 1, true) then
                arrow = region
                break
            end
        end
    end
    if arrow and arrow.SetScale then arrow:SetScale(0.85) end

    local resetTemplate = type(DoesTemplateExist) == 'function'
        and DoesTemplateExist('UIResetButtonTemplate') and 'UIResetButtonTemplate' or nil
    local reset = CreateFrame('Button', 'zTweaksVendorFilterReset', dropdown, resetTemplate)
    reset:SetSize(23, 23)
    if not resetTemplate then
        local normal = reset:CreateTexture(nil, 'ARTWORK')
        normal:SetAtlas('auctionhouse-ui-filter-redx')
        normal:SetAllPoints(reset)
        local highlight = reset:CreateTexture(nil, 'HIGHLIGHT')
        highlight:SetAtlas('auctionhouse-ui-filter-redx')
        highlight:SetAlpha(0.4)
        highlight:SetAllPoints(reset)
    end
    reset:Hide()
    reset:SetPoint('CENTER', dropdown, 'TOPRIGHT', -3, 0)
    local topFrameLevel = math.max(dropdown:GetFrameLevel(), MerchantFrame:GetFrameLevel())
    local closeButton = _G.MerchantFrameCloseButton
    if closeButton and closeButton.GetFrameLevel then
        topFrameLevel = math.max(topFrameLevel, closeButton:GetFrameLevel())
    end
    reset:SetFrameStrata(dropdown:GetFrameStrata())
    reset:SetFrameLevel(topFrameLevel + 10)
    reset:SetHitRectInsets(-2, -2, -2, -2)
    reset:SetScript('OnClick', function()
        self:ResetFilters()
        if dropdown.CloseMenu then dropdown:CloseMenu()
        elseif CloseDropDownMenus then CloseDropDownMenus() end
    end)
    self.filterResetButton = reset

    if useModernMenu then
        dropdown:SetupMenu(function(_, root)
            local function addFilter(label, setting, description)
                local item = root:CreateCheckbox(label,
                    function() return ns:GetSettings('vendorList')[setting] == true end,
                    function() ToggleSetting(setting) end)
                AddMenuTooltip(item, label, description)
            end
            addFilter('Usable items only', 'hideUnusable',
                'Hide items this character cannot use or purchase.')
            addFilter('In stock only', 'hideSoldOut',
                'Hide items the vendor is currently sold out of.')
            root:CreateDivider()
            addFilter('Hide recipes for other professions', 'filterProfessions',
                'Hide recipes for professions this character has not learned.')
            addFilter('Hide class-restricted items', 'filterClasses',
                'Hide items restricted to other classes or unusable armor and weapons.')
            local slots = root:CreateButton(SLOTS or 'Slots')
            AddMenuTooltip(slots, SLOTS or 'Slots',
                'Choose which equipment-slot categories stay visible in the vendor list.')
            local checkAll = slots:CreateButton(CHECK_ALL or 'Check All', function() SetAllSlots(true) end)
            checkAll:SetSelectionIgnored()
            AddMenuTooltip(checkAll, CHECK_ALL or 'Check All', 'Enable every slot category.')
            local uncheckAll = slots:CreateButton(UNCHECK_ALL or 'Uncheck All', function() SetAllSlots(false) end)
            uncheckAll:SetSelectionIgnored()
            AddMenuTooltip(uncheckAll, UNCHECK_ALL or 'Uncheck All', 'Disable every slot category.')
            slots:CreateDivider()
            for _, option in ipairs(ns.VendorFilters.slotOptions) do
                local slotKey, slotLabel = option.key, option.label
                slots:CreateCheckbox(slotLabel,
                    function()
                        local values = ns:GetSettings('vendorList').slots
                        return not values or values[slotKey] ~= false
                    end,
                    function() ToggleSlot(slotKey) end)
            end
        end)
    else
        UIDropDownMenu_Initialize(dropdown, function(_, level, menuList)
            local settings = ns:GetSettings('vendorList')
            if level == 2 and menuList == 'slots' then
                UIDropDownMenu_AddButton({text=CHECK_ALL or 'Check All', notCheckable=true,
                    func=function() SetAllSlots(true); CloseDropDownMenus() end,
                    tooltipTitle=CHECK_ALL or 'Check All', tooltipText='Enable every slot category.',
                    tooltipOnButton=true}, level)
                UIDropDownMenu_AddButton({text=UNCHECK_ALL or 'Uncheck All', notCheckable=true,
                    func=function() SetAllSlots(false); CloseDropDownMenus() end,
                    tooltipTitle=UNCHECK_ALL or 'Uncheck All', tooltipText='Disable every slot category.',
                    tooltipOnButton=true}, level)
                for _, option in ipairs(ns.VendorFilters.slotOptions) do
                    local slotKey = option.key
                    AddLegacyCheckbox(level, option.label,
                        not settings.slots or settings.slots[slotKey] ~= false,
                        function() ToggleSlot(slotKey) end)
                end
                return
            end
            AddLegacyCheckbox(level, 'Usable items only', settings.hideUnusable,
                function() ToggleSetting('hideUnusable') end,
                'Hide items this character cannot use or purchase.')
            AddLegacyCheckbox(level, 'In stock only', settings.hideSoldOut,
                function() ToggleSetting('hideSoldOut') end,
                'Hide items the vendor is currently sold out of.')
            UIDropDownMenu_AddButton({text=' ', isTitle=true, notCheckable=true}, level)
            AddLegacyCheckbox(level, 'Hide recipes for other professions', settings.filterProfessions,
                function() ToggleSetting('filterProfessions') end,
                'Hide recipes for professions this character has not learned.')
            AddLegacyCheckbox(level, 'Hide class-restricted items', settings.filterClasses,
                function() ToggleSetting('filterClasses') end,
                'Hide items restricted to other classes or unusable armor and weapons.')
            UIDropDownMenu_AddButton({text=SLOTS or 'Slots', hasArrow=true, notCheckable=true,
                value='slots', menuList='slots', tooltipTitle=SLOTS or 'Slots',
                tooltipText='Choose which equipment-slot categories stay visible in the vendor list.',
                tooltipOnButton=true}, level)
        end)
    end
    return dropdown
end

function VendorList:Render()
    if not self.active or self.rendering then return end
    local first = math.floor(self.scroll:GetVerticalScroll() / self.rowPitch) + 1
    local visible = math.ceil(self.scroll:GetHeight() / self.rowPitch) + 1
    if self.renderFirst == first and self.renderRevision == self.revision and self.renderVisible == visible then return end
    self.rendering = true
    for slot = 1, visible do
        local displayIndex = first + slot - 1
        local row = self.rows[slot] or self:CreateRow(slot)
        local entry = self.visibleEntries[displayIndex]
        local button = row.ItemButton
        if row.identity ~= (entry and entry.key) then CancelBinding(button); row.identity = entry and entry.key end
        row:ClearAllPoints()
        row:SetPoint('TOPLEFT', self.child, 'TOPLEFT', 0, -(displayIndex - 1) * self.rowPitch)
        row:SetWidth(self.scroll:GetWidth())
        if entry then
            local info, sourceIndex = entry.info, entry.index
            button:SetID(sourceIndex)
            button.name, button.texture, button.link = info.name, info.texture, entry.link
            button.hasItem = true
            button.extendedCost = not entry.buyback and info.hasExtendedCost or nil
            button.price = (not button.extendedCost or (info.price or 0) > 0) and (info.price or 0) or nil
            button.showNonrefundablePrompt = not entry.buyback and C_MerchantFrame.IsMerchantItemRefundable
                and not C_MerchantFrame.IsMerchantItemRefundable(sourceIndex) or false
            row.Quantity.itemButton = button
            local maxStack = not entry.buyback and GetMerchantItemMaxStack(sourceIndex) or 0
            row.Quantity:SetShown(maxStack and maxStack > 1 or false)
            row.Quantity:SetEnabled(maxStack and maxStack > 1 or false)
            row.BuyArea:ClearAllPoints()
            row.BuyArea:SetPoint('TOPLEFT', row, 'TOPLEFT', self.iconSize + 8, 0)
            row.BuyArea:SetPoint('BOTTOMRIGHT', row.Quantity:IsShown() and row.Quantity or row,
                row.Quantity:IsShown() and 'BOTTOMLEFT' or 'BOTTOMRIGHT', row.Quantity:IsShown() and -2 or -4, 0)
            local stock = info.numAvailable
            local stockText = not entry.buyback and stock and stock >= 0 and ('[' .. stock .. '] ') or ''
            local stackText = (info.stackCount or 1) > 1 and (' x' .. info.stackCount) or ''
            row.Name:SetText(stockText .. info.name .. stackText)
            SetItemButtonTexture(button, info.texture)
            SetItemButtonCount(button, info.stackCount)
            SetItemButtonStock(button, entry.buyback and -1 or stock)
            if button.Count then button.Count:Hide() end
            if button.Stock then button.Stock:Hide() end
            MerchantFrameItem_UpdateQuality(row, entry.link, info.isBound)
            if button.IconQuestTexture then
                if TEXTURE_ITEM_QUEST_BANG then button.IconQuestTexture:SetTexture(TEXTURE_ITEM_QUEST_BANG) end
                button.IconQuestTexture:SetShown(not not info.isQuestStartItem)
            end
            local style = self:GetRowStyle(entry, displayIndex)
            if style == 'unusable' then row.StatusBackground:SetColorTexture(0.55, 0.025, 0.015, 0.24)
            elseif style == 'soldOut' then row.StatusBackground:SetColorTexture(0.38, 0.38, 0.38, 0.2)
            elseif style == 'alternate' then row.StatusBackground:SetColorTexture(0.15, 0.15, 0.15, 0.13)
            else row.StatusBackground:SetColorTexture(1, 1, 1, 0.035) end
            local r, g, b = 1, 1, 1
            if info.isUsable == false or info.isPurchasable == false then g, b = 0, 0 end
            if not entry.buyback and stock == 0 then r, g, b = r * 0.5, g * 0.5, b * 0.5 end
            local icon = button.Icon or _G[button:GetName() .. 'IconTexture']
            if icon then icon:SetVertexColor(r, g, b) end
            UpdateCosts(row, sourceIndex, info, entry.buyback, self.iconSize)
            row:Show(); button:Show()
        else
            button.hasItem = nil
            row.Quantity.itemButton = nil
            row.Quantity:Hide()
            row:Hide()
        end
    end
    for slot = visible + 1, #self.rows do CancelBinding(self.rows[slot].ItemButton); self.rows[slot]:Hide() end
    self.renderFirst, self.renderRevision, self.renderVisible = first, self.revision, visible
    self.rendering = false
end

function VendorList:CollectEntries()
    local buyback = MerchantFrame.selectedTab == 2
    local total = buyback and GetNumBuybackItems() or GetMerchantNumItems()
    self.entries = {}
    for index = 1, total do
        local info, link
        if buyback then
            local name, texture, price, quantity, stock, usable, bound = GetBuybackItemInfo(index)
            if name then info = {name = name, texture = texture, price = price, stackCount = quantity,
                numAvailable = stock, isUsable = usable, isPurchasable = true, isBound = bound} end
            link = GetBuybackItemLink(index)
        else
            info = C_MerchantFrame.GetItemInfo(index)
            link = GetMerchantItemLink(index)
        end
        if info and info.name then
            local name, texture, stock = info.name, info.texture, info.numAvailable
            if info.currencyID and CurrencyContainerUtil then
                name, texture, stock = CurrencyContainerUtil.GetCurrencyContainerInfo(info.currencyID, stock, name, texture, nil)
            end
            local entry = {index = index, info = info, link = link, buyback = buyback}
            local settings = ns:GetSettings('vendorList')
            if ns.VendorFilters and (settings.filterClasses or settings.filterProfessions
                or ns.VendorFilters:HasSlotFilter(settings)) then
                entry.rules = ns.VendorFilters:GetRules(link)
            end
            info.name, info.texture, info.numAvailable = name, texture, stock
            entry.searchText = tostring(name):lower()
            entry.key = (buyback and 'buyback:' or 'vendor:') .. index .. ':' .. (link or name)
            self.entries[#self.entries + 1] = entry
        end
    end
    self.cacheTab = MerchantFrame.selectedTab
end

function VendorList:CreateList()
    local scroll = CreateFrame('ScrollFrame', 'zTweaksVendorScroll', MerchantFrame, 'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT', MerchantFrame, 'TOPLEFT', 11, -70)
    scroll:SetPoint('BOTTOMRIGHT', MerchantFrame, 'BOTTOMRIGHT', -27, MERCHANT_LIST_BOTTOM)
    local scrollbar = scroll.ScrollBar or _G[scroll:GetName() .. 'ScrollBar']
    StyleVendorScrollbar(scrollbar, scroll, function()
        return math.max(0, (self.count or 0) * (self.rowPitch or self.rowHeight or 24) - scroll:GetHeight())
    end)
    local child = CreateFrame('Frame', 'zTweaksVendorScrollChild', scroll)
    child:SetSize(scroll:GetWidth(), 1)
    scroll:SetScrollChild(child)
    scroll:SetScript('OnVerticalScroll', function(_, offset)
        scroll:SetVerticalScroll(offset)
        if scrollbar and scrollbar.zTweaksUpdateEndStates then scrollbar.zTweaksUpdateEndStates(offset) end
        self:Render()
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript('OnMouseWheel', function(_, delta)
        local maxScroll = math.max(0, self.count * self.rowPitch - scroll:GetHeight())
        local value = math.max(0, math.min(maxScroll, scroll:GetVerticalScroll() - delta * self.rowPitch * 2))
        local bar = scroll.ScrollBar or _G[scroll:GetName() .. 'ScrollBar']
        if bar then bar:SetValue(value) end
        scroll:SetVerticalScroll(value)
        if bar and bar.zTweaksUpdateEndStates then bar.zTweaksUpdateEndStates(value) end
        self:Render()
    end)

    local searchTemplate = type(DoesTemplateExist) == 'function'
        and DoesTemplateExist('SearchBoxTemplate') and 'SearchBoxTemplate' or 'InputBoxTemplate'
    local search = CreateFrame('EditBox', 'zTweaksVendorSearch', MerchantFrame, searchTemplate)
    search:SetSize(168, 20)
    search:SetTextInsets(searchTemplate == 'SearchBoxTemplate' and 19 or 8,
        searchTemplate == 'SearchBoxTemplate' and 22 or 5, 0, 0)
    search:SetAutoFocus(false)
    search:SetPoint('TOPLEFT', MerchantFrame, 'TOPLEFT', 60, -38)
    local placeholder = search.Instructions or search:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
    placeholder:ClearAllPoints()
    placeholder:SetPoint('LEFT', search, 'LEFT', searchTemplate == 'SearchBoxTemplate' and 19 or 8, 0)
    placeholder:SetText(ITEM_SEARCH or SEARCH or 'Search...')
    placeholder:SetJustifyH('LEFT')
    search:SetScript('OnTextChanged', function(box)
        if searchTemplate == 'SearchBoxTemplate' and SearchBoxTemplate_OnTextChanged then
            SearchBoxTemplate_OnTextChanged(box)
        end
        placeholder:SetShown(box:GetText() == '')
        if self.active then self:ApplyFilters(true) end
    end)
    search:SetScript('OnEnterPressed', function(box) box:ClearFocus() end)
    search:SetScript('OnEscapePressed', function(box) box:SetText(''); box:ClearFocus() end)
    if search.clearButton then
        search.clearButton:SetScript('OnClick', function()
            search:SetText('')
            search:SetFocus()
        end)
    end
    if SearchBoxTemplate_OnTextChanged then SearchBoxTemplate_OnTextChanged(search) end
    placeholder:SetShown(search:GetText() == '')
    self.searchBox, self.searchPlaceholder = search, placeholder
    self.filterDropdown = self:CreateFilterDropdown()
    self.scroll, self.child = scroll, child
end

function VendorList:HideGrid()
    for index = 1, math.max(MERCHANT_ITEMS_PER_PAGE or 10, BUYBACK_ITEMS_PER_PAGE or 12) do
        local row = _G['MerchantItem' .. index]
        if row then row:Hide() end
    end
    for _, name in ipairs({'MerchantPrevPageButton', 'MerchantNextPageButton', 'MerchantPageText'}) do
        if _G[name] then _G[name]:Hide() end
    end
end

function VendorList:QueueRefresh(rebuild)
    if not self.active then return end
    self.pendingRebuild = self.pendingRebuild or rebuild
    if self.pending then return end
    local ticket = {}
    self.pending = ticket
    C_Timer.After(0, function()
        if self.pending ~= ticket then return end
        local shouldRebuild = self.pendingRebuild
        self.pending, self.pendingRebuild = nil, nil
        self:Refresh(shouldRebuild)
    end)
end

function VendorList:RestoreGrid()
    for index = 1, math.max(MERCHANT_ITEMS_PER_PAGE or 10, BUYBACK_ITEMS_PER_PAGE or 12) do
        local row = _G['MerchantItem' .. index]
        if row then row:SetShown(index <= (MerchantFrame.selectedTab == 2
            and (BUYBACK_ITEMS_PER_PAGE or 12) or (MERCHANT_ITEMS_PER_PAGE or 10))) end
    end
end

function VendorList:Stop()
    local wasActive = self.active
    self.active, self.pending, self.pendingRebuild = false, nil, false
    for _, event in ipairs(updateEvents) do self.events:UnregisterEvent(event) end
    if ns.VendorFilters then ns.VendorFilters:CancelClassScans() end
    if self.scroll then self.scroll:Hide() end
    if self.searchBox then self.searchBox:Hide() end
    if self.filterDropdown then self.filterDropdown:Hide() end
    if self.filterResetButton then self.filterResetButton:Hide() end
    for _, row in ipairs(self.rows) do CancelBinding(row.ItemButton) end
    self.cacheTab, self.lastTab, self.renderRevision = nil, nil, nil
    if wasActive then self:RestoreGrid() end
end

function VendorList:Refresh(rebuild)
    if not MerchantFrame:IsShown() or not ns:GetSettings('vendorList').enabled then
        local wasActive = self.active
        self:Stop()
        if wasActive and MerchantFrame:IsShown() then MerchantFrame_Update() end
        return
    end
    if not self.scroll then self:CreateList() end
    if not self.active then
        self.active = true
        for _, event in ipairs(updateEvents) do self.events:RegisterEvent(event) end
        self.searchBox:Show(); self.filterDropdown:Show()
        self:UpdateFilterResetButton()
    end
    local tabChanged = self.cacheTab ~= MerchantFrame.selectedTab
    if rebuild or tabChanged or not self.cacheTab then self:CollectEntries() end
    local reset = self.lastTab ~= MerchantFrame.selectedTab
    if reset then
        local bottom = MerchantFrame.selectedTab == 2 and BUYBACK_LIST_BOTTOM or MERCHANT_LIST_BOTTOM
        self.scroll:SetPoint('BOTTOMRIGHT', MerchantFrame, 'BOTTOMRIGHT', -27, bottom)
    end
    self.lastTab = MerchantFrame.selectedTab
    self.revision = (self.revision or 0) + 1
    self:BuildVisibleEntries()
    self.child:SetWidth(self.scroll:GetWidth())
    self.child:SetHeight(math.max(1, self.count * self.rowPitch))
    self.scroll:UpdateScrollChildRect()
    local value = reset and 0 or math.min(self.scroll:GetVerticalScroll(), math.max(0, self.count * self.rowPitch - self.scroll:GetHeight()))
    self.scroll:SetVerticalScroll(value)
    local bar = self.scroll.ScrollBar or _G[self.scroll:GetName() .. 'ScrollBar']
    if bar then
        bar:SetValue(value)
        if bar.zTweaksUpdateEndStates then bar.zTweaksUpdateEndStates(value) end
    end
    if bar and bar.zTweaksUpdateThumb then bar.zTweaksUpdateThumb() end
    self:HideGrid()
    self.scroll:Show()
    self:Render()
end

function VendorList:OnSettingsChanged(setting)
    self:UpdateFilterResetButton()
    if setting == 'enabled' then
        self:Refresh(true)
    elseif setting == 'rowHeight' then
        self:SetRowHeight(ns:GetSettings('vendorList').rowHeight)
    elseif self.active then
        if setting == 'filterClasses' or setting == 'filterProfessions' then
            if not ns:GetSettings('vendorList').filterClasses and ns.VendorFilters then ns.VendorFilters:CancelClassScans() end
            self:ApplyFilters(true)
        else self:ApplyFilters(true) end
    end
end

function VendorList:Initialize()
    local settings = ns:GetSettings('vendorList')
    self:SetRowHeight(settings.rowHeight or 24)
    if not MerchantFrame or not MerchantFrame_Update or not C_MerchantFrame or not C_MerchantFrame.GetItemInfo then return false end
    self.events = CreateFrame('Frame')
    self.events:RegisterEvent('MERCHANT_SHOW')
    self.events:RegisterEvent('MERCHANT_CLOSED')
    self.events:SetScript('OnEvent', function(_, event)
        if event == 'MERCHANT_CLOSED' then self:Stop()
        elseif event == 'MERCHANT_SHOW' then
            if self.searchBox then self.searchBox:SetText('') end
            self:Refresh(true)
        else self:QueueRefresh(event == 'MERCHANT_UPDATE' or event == 'MERCHANT_FILTER_ITEM_UPDATE') end
    end)
    hooksecurefunc('MerchantFrame_Update', function()
        if self.active then self:HideGrid() end
        if MerchantFrame:IsShown() and ns:GetSettings('vendorList').enabled then
            if not self.active or self.cacheTab ~= MerchantFrame.selectedTab then self:Refresh(true)
            else self:QueueRefresh(false) end
        end
    end)
    MerchantFrame:HookScript('OnHide', function() self:Stop() end)
    return true
end
