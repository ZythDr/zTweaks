local _, ns = ...
local VendorList = {rows = {}, entries = {}, visibleEntries = {}, active = false, rowHeight = 24}
local slotDefaults = {}
for _, option in ipairs(ns.VendorFilters.slotOptions) do slotDefaults[option.key] = true end
ns:RegisterModule('vendorList', VendorList, {
    enabled = true, rowHeight = 24, hideUnusable = false, hideSoldOut = false, favoritesOnly = false,
    prioritizeFavorites = true, prioritizeTrackedReagents = true, prioritizeSelectedReagents = true,
    reorderAnimation = 'fast',
    tooltipAnchorPoint = 'TOPLEFT', tooltipRelativePoint = 'TOPRIGHT',
    favoriteHighlightColor = {0.84, 0.65, 0.24}, favoriteHighlightOpacity = 0.12,
    reagentHighlightColor = {0.267, 0.624, 0.608}, reagentHighlightOpacity = 0.20,
    unusableHighlightColor = {1, 60 / 255, 53 / 255}, unusableHighlightOpacity = 0.24,
    soldOutHighlightColor = {0.38, 0.38, 0.38}, soldOutHighlightOpacity = 0.20,
    alternateHighlightColor = {0.15, 0.15, 0.15}, alternateHighlightOpacity = 0.13,
    normalHighlightColor = {1, 1, 1}, normalHighlightOpacity = 0.05,
    quantityHighlightColor = {1, 0.80, 0.20}, quantityHighlightOpacity = 0.60,
    filterProfessions = false, filterClasses = false, sizeOverride = false,
    itemTextSize = 14, currencySize = 14, slots = slotDefaults,
})
local updateEvents = {'MERCHANT_UPDATE', 'MERCHANT_FILTER_ITEM_UPDATE', 'PLAYER_MONEY',
    'BAG_UPDATE_DELAYED', 'CURRENCY_DISPLAY_UPDATE', 'GET_ITEM_INFO_RECEIVED'}
local QUANTITY_BUTTON_WIDTH = 14
local QUANTITY_GRADIENT_ATLAS = 'spellbook-Tab-Frame-glow-gradient-C60'
local ITEM_ICON_LEFT_INSET = 3
local ITEM_TOOLTIP_GAP = 5
local ITEM_TOOLTIP_SCREEN_INSET = 4
local ROW_BACKGROUND_ATLAS = 'friends-card-disabled'
local ROW_COLOR_MASK_ATLAS = 'friends-card-disabled'
local ROW_GRADIENT_BOTTOM_MULTIPLIER = 0.65
local ROW_BACKGROUND_ALPHA = 1.0
local ROW_BACKGROUND_ROTATION = 0
local ROW_HOVER_ATLAS = 'friends-card-selected'
local ROW_HOVER_ALPHA = 0.90
local ROW_ARTWORK_INSET_X = 0
local ROW_ARTWORK_INSET_Y = 1
local ROW_ICON_SIZE_REDUCTION = 2
local ROW_ICON_TEXCOORD_INSET = 0.015625
local TOOLTIP_ANCHOR_POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true,
    LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}
local ITEM_BUTTON_ART_REGIONS = {
    'Icon', 'IconBorder', 'IconQuestTexture', 'Count', 'Stock', 'Cooldown',
    'Flash', 'NewItemTexture', 'IconOverlay',
}
local ITEM_BUTTON_ART_TEXTURE_GETTERS = {'GetNormalTexture', 'GetPushedTexture', 'GetHighlightTexture'}
local FAVORITE_STAR_WIDTH, FAVORITE_STAR_HEIGHT = 15, 14.25
local FAVORITE_STAR_ATLAS, UNFAVORITED_STAR_ATLAS = 'tradeskills-star', 'tradeskills-star-off'
local FAVORITE_STAR_HIT_INSET = 1
local FAVORITES_FILTER_LABEL = 'Show favorites only'
local FAVORITES_FILTER_DESCRIPTION = 'Show only items this character has marked as favorites.'
local REORDER_PRESETS = {
    fast = {duration = 0.250, distance = 0.30, overlap = 0.50,
        filter = {membershipDuration = 0.100, displacedDuration = 0.250, distance = 0.25}},
    medium = {duration = 0.350, distance = 0.50, overlap = 0.50,
        filter = {membershipDuration = 0.150, displacedDuration = 0.350, distance = 0.25}},
    slow = {duration = 0.500, distance = 0.70, overlap = 0.50,
        filter = {membershipDuration = 0.200, displacedDuration = 0.500, distance = 0.25}},
}
local FILTER_SETTINGS = {
    hideUnusable = true, hideSoldOut = true, favoritesOnly = true,
    filterProfessions = true, filterClasses = true, slots = true,
}
local REORDER_DEPARTURE_FRACTION, REORDER_DISPLACED_FRACTION = 0.52, 0.94
-- Long moves shortcut at three row pitches, including spacing from the configured row height.
local SHORTCUT_THRESHOLD_ROWS = 3
-- Blizzard's MoneyFrame places the final coin 13 px inside the frame itself.
local MONEY_FRAME_RIGHT_INSET, ALT_CURRENCY_RIGHT_INSET = 2, 12
local BUYBACK_MONEY_RIGHT_INSET = -7
local SCROLLBAR_WIDTH, SCROLLBAR_OFFSET = 8, 1
local MERCHANT_LIST_BOTTOM, BUYBACK_LIST_BOTTOM = 86, 34
local unpackValues = unpack or table.unpack
local currentVendorItems
local watchedCraftProfit, providerUpdatePending
local VENDOR_UPDATED_EVENT = 'zTweaks.VendorList.Updated'
local PRIORITY_OPTIONS = {
    {key = 'prioritizeSelectedReagents', label = 'Selected recipe reagents first',
        description = 'Prioritize reagents for the selected profession recipe.'},
    {key = 'prioritizeTrackedReagents', label = 'Tracked recipe reagents first',
        description = 'Prioritize tracked recipe reagents after the selected recipe.'},
    {key = 'prioritizeFavorites', label = 'Favorites first',
        description = 'Move favorites ahead of regular stock, after prioritized recipe reagents.'},
}
local professionEvents = {
    'TRADE_SKILL_SHOW', 'TRADE_SKILL_CLOSE', 'TRADE_SKILL_LIST_UPDATE',
    'TRADE_SKILL_DATA_SOURCE_CHANGED', 'TRADE_SKILL_DETAILS_UPDATE',
}

local function IsItemID(value)
    return type(value) == 'number' and value > 0 and value % 1 == 0
end

local function IsPurchasePrice(value)
    return type(value) == 'number' and value > 0 and value < math.huge
end

local function NotifyVendorUpdate(reason)
    if EventRegistry and EventRegistry.TriggerEvent then EventRegistry:TriggerEvent(VENDOR_UPDATED_EVENT, reason) end
end

local function QueueProviderUpdate()
    if providerUpdatePending then return end
    providerUpdatePending = true
    C_Timer.After(0, function()
        providerUpdatePending = nil
        NotifyVendorUpdate('knowledge')
    end)
end

local function WatchCraftProfit()
    local addon = _G.CraftProfit
    if type(addon) ~= 'table' or addon == watchedCraftProfit or type(addon.On) ~= 'function' then return end
    if pcall(addon.On, addon, 'VENDOR_UPDATED', QueueProviderUpdate) then watchedCraftProfit = addon end
end

function VendorList:IsKnownVendorItem(itemID)
    if not IsItemID(itemID) then return false end
    local known = zTweaksDB and zTweaksDB.knownVendorItems
    if currentVendorItems and currentVendorItems[itemID] then return true end
    if type(known) == 'table' and known[itemID] == true then return true end

    local craftProfit = _G.CraftProfit
    local vendor = type(craftProfit) == 'table' and craftProfit.Vendor
    if type(vendor) == 'table' and type(vendor.GetPrice) == 'function' then
        local ok, price = pcall(vendor.GetPrice, vendor, itemID)
        if ok and IsPurchasePrice(price) then return true end
    end
    local auctionator = _G.Auctionator
    local api = type(auctionator) == 'table' and auctionator.API
    local v1 = type(api) == 'table' and api.v1
    if type(v1) == 'table' and type(v1.GetVendorPriceByItemID) == 'function' then
        local ok, price = pcall(v1.GetVendorPriceByItemID, ns.name, itemID)
        if ok and IsPurchasePrice(price) then return true end
    end
    return false
end

function VendorList:GetCurrentVendorItem(itemID)
    local item = IsItemID(itemID) and currentVendorItems and currentVendorItems[itemID]
    if item then
        return {name = item.name, inStock = item.inStock, merchantIndex = item.merchantIndex, entryCount = item.entryCount}
    end
    return nil
end

function VendorList:IsMerchantListAvailable()
    return self.active and MerchantFrame.selectedTab ~= 2 and self.scroll:IsVisible() and self.searchBox:IsVisible()
end

function VendorList:SearchForItem(itemID)
    if not self:IsMerchantListAvailable() then return false, 'unavailable' end
    local item = IsItemID(itemID) and currentVendorItems and currentVendorItems[itemID]
    if not item then return false, 'not-offered' end
    if not item.name then return false, 'item-data-pending' end
    self.searchBox:SetText(item.name)
    for _, entry in ipairs(self.visibleEntries) do
        if entry.itemID == itemID then return true end
    end
    return false, 'filtered'
end

local function ReadRecipeReagents(recipeID, isRecraft, level, schematic)
    if type(schematic) ~= 'table' or type(schematic.reagentSlotSchematics) ~= 'table'
        or (schematic.recipeID and schematic.recipeID ~= recipeID) then
        if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return end
        local ok, data = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, isRecraft, level)
        if not ok or type(data) ~= 'table' or type(data.reagentSlotSchematics) ~= 'table'
            or (data.recipeID and data.recipeID ~= recipeID) then return end
        schematic = data
    end
    local ids = {}
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
    for _, slot in ipairs(schematic.reagentSlotSchematics) do
        if slot.required or (slot.required == nil and basic ~= nil and slot.reagentType == basic) then
            local reagents = slot.reagents
            if type(reagents) ~= 'table' or #reagents == 0 then return end
            for _, reagent in ipairs(reagents) do
                if IsItemID(reagent.itemID) then ids[reagent.itemID] = true end
            end
        end
    end
    return ids
end

local function SameReagentItems(before, after)
    if before == after then return true end
    for itemID in pairs(before or {}) do
        if not (after and after[itemID]) then return false end
    end
    for itemID in pairs(after or {}) do
        if not (before and before[itemID]) then return false end
    end
    return true
end

function VendorList:RefreshSelectedRecipe()
    local crafting = ns.modules.crafting
    local recipeID, schematic, isRecraft, level
    if crafting and crafting.GetSelectedVendorRecipe then
        recipeID, schematic, isRecraft, level = crafting:GetSelectedVendorRecipe()
    end
    local previous = self.selectedRecipeReagents
    if IsItemID(recipeID) then
        if schematic and self.selectedVendorSchematic == schematic and self.selectedVendorRecipeID == recipeID
            and previous then return false end
        self.selectedRecipeReagents = ReadRecipeReagents(recipeID, isRecraft, level, schematic)
    else
        self.selectedRecipeReagents = nil
    end
    self.selectedVendorSchematic, self.selectedVendorRecipeID = schematic, recipeID
    return not SameReagentItems(previous, self.selectedRecipeReagents)
end

function VendorList:RefreshTrackedRecipes()
    local prior = self.trackedRecipeCache or {}
    local cache, reagents, seen = {}, {}, {}
    local missing, listUnavailable = 0, false
    local getTracked = C_TradeSkillUI and C_TradeSkillUI.GetRecipesTracked
    if getTracked and C_TradeSkillUI.GetRecipeSchematic then
        for _, isRecraft in ipairs({false, true}) do
            local ok, recipeIDs = pcall(getTracked, isRecraft)
            if ok and type(recipeIDs) == 'table' then
                for _, id in ipairs(recipeIDs) do
                    if IsItemID(id) then
                        local key = isRecraft and -id or id
                        if not seen[key] then
                            seen[key] = true
                            local items = prior[key] or ReadRecipeReagents(id, isRecraft)
                            cache[key] = items
                            if items then
                                for itemID in pairs(items) do reagents[itemID] = true end
                            else
                                missing = missing + 1
                            end
                        end
                    end
                end
            else
                listUnavailable = true
            end
        end
    else
        listUnavailable = true
    end
    local changed = not SameReagentItems(self.trackedRecipeReagents, reagents)
    self.trackedRecipeCache, self.trackedRecipeReagents = cache, reagents
    self.trackedRecipeMissing, self.trackedRecipeListUnavailable = missing, listUnavailable
    return changed
end

function VendorList:QueueRecipeRefresh(refreshTracked)
    if not ns:GetSettings('vendorList').enabled then return end
    self.refreshTrackedRecipes = self.refreshTrackedRecipes or refreshTracked
    if self.recipeRefreshPending then return end
    self.recipeRefreshPending = true
    C_Timer.After(0, function()
        local shouldRefreshTracked = self.refreshTrackedRecipes
        self.recipeRefreshPending, self.refreshTrackedRecipes = nil, nil
        local settings = ns:GetSettings('vendorList')
        if not settings.enabled then return end
        local selectedChanged = self:RefreshSelectedRecipe()
        local trackedChanged = shouldRefreshTracked and self:RefreshTrackedRecipes()
        if not self:IsMerchantListAvailable() or not (selectedChanged or trackedChanged) then return end
        if (settings.prioritizeSelectedReagents and selectedChanged)
            or (settings.prioritizeTrackedReagents and trackedChanged) then
            self:ApplyFilters(false, true)
        else
            self:RefreshItemHighlights(true)
        end
    end)
end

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

local function IsVendorItemTooltipRowValid(row, button)
    return row and button and not row.isReorderProxy and row.ItemButton == button
        and VendorList.active and row:IsShown() and (not row.IsVisible or row:IsVisible())
        and not row.reorderLocked
        and button.hasItem and row.boundEntry and row.identity == row.boundEntry.key
end

local function GetVendorTooltipScreenCorrection()
    if not UIParent or not GameTooltip.GetLeft or not GameTooltip.GetRight
        or not GameTooltip.GetTop or not GameTooltip.GetBottom then
        return 0, 0
    end

    local left, right = GameTooltip:GetLeft(), GameTooltip:GetRight()
    local top, bottom = GameTooltip:GetTop(), GameTooltip:GetBottom()
    local screenLeft = UIParent.GetLeft and UIParent:GetLeft() or 0
    local screenTop = UIParent.GetTop and UIParent:GetTop()
    local screenRight = UIParent.GetRight and UIParent:GetRight()
        or (screenLeft + (UIParent.GetWidth and UIParent:GetWidth() or 0))
    local screenBottom = UIParent.GetBottom and UIParent:GetBottom()
        or (screenTop and UIParent.GetHeight and (screenTop - UIParent:GetHeight()))
    if not (left and right and top and bottom and screenTop and screenRight and screenBottom) then
        return 0, 0
    end

    local xCorrection, yCorrection = 0, 0
    if left < screenLeft + ITEM_TOOLTIP_SCREEN_INSET then
        xCorrection = screenLeft + ITEM_TOOLTIP_SCREEN_INSET - left
    elseif right > screenRight - ITEM_TOOLTIP_SCREEN_INSET then
        xCorrection = screenRight - ITEM_TOOLTIP_SCREEN_INSET - right
    end
    if bottom < screenBottom + ITEM_TOOLTIP_SCREEN_INSET then
        yCorrection = screenBottom + ITEM_TOOLTIP_SCREEN_INSET - bottom
    elseif top > screenTop - ITEM_TOOLTIP_SCREEN_INSET then
        yCorrection = screenTop - ITEM_TOOLTIP_SCREEN_INSET - top
    end
    return xCorrection, yCorrection
end

local function AnchorVendorItemTooltip(row, button)
    if not GameTooltip or not GameTooltip:IsOwned(button) then return end
    if not IsVendorItemTooltipRowValid(row, button) then
        GameTooltip:Hide()
        return
    end
    if not GameTooltip:IsShown() then return end
    local settings = ns:GetSettings('vendorList')
    local tooltipPoint = settings.tooltipAnchorPoint
    local rowPoint = settings.tooltipRelativePoint
    if not TOOLTIP_ANCHOR_POINTS[tooltipPoint] then tooltipPoint = 'TOPLEFT' end
    if not TOOLTIP_ANCHOR_POINTS[rowPoint] then rowPoint = 'TOPRIGHT' end

    local xOffset, yOffset = 0, 0
    local tooltipOnLeft = tooltipPoint == 'LEFT' or tooltipPoint:find('LEFT')
    local tooltipOnRight = tooltipPoint == 'RIGHT' or tooltipPoint:find('RIGHT')
    local rowOnLeft = rowPoint == 'LEFT' or rowPoint:find('LEFT')
    local rowOnRight = rowPoint == 'RIGHT' or rowPoint:find('RIGHT')
    if tooltipOnLeft and rowOnRight then
        xOffset = ITEM_TOOLTIP_GAP
    elseif tooltipOnRight and rowOnLeft then
        xOffset = -ITEM_TOOLTIP_GAP
    end

    local tooltipOnTop = tooltipPoint == 'TOP' or tooltipPoint:find('TOP')
    local tooltipOnBottom = tooltipPoint == 'BOTTOM' or tooltipPoint:find('BOTTOM')
    local rowOnTop = rowPoint == 'TOP' or rowPoint:find('TOP')
    local rowOnBottom = rowPoint == 'BOTTOM' or rowPoint:find('BOTTOM')
    if tooltipOnBottom and rowOnTop then
        yOffset = ITEM_TOOLTIP_GAP
    elseif tooltipOnTop and rowOnBottom then
        yOffset = -ITEM_TOOLTIP_GAP
    end

    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint(tooltipPoint, row, rowPoint, xOffset, yOffset)

    local screenX, screenY = GetVendorTooltipScreenCorrection()
    if screenX ~= 0 or screenY ~= 0 then
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint(tooltipPoint, row, rowPoint, xOffset + screenX, yOffset + screenY)
    end
end

local function HookVendorItemTooltip(row, button)
    if button.zTweaksVendorTooltipWrapped then return end
    local nativeUpdate = button.UpdateTooltip or MerchantItemButton_OnEnter
    if type(nativeUpdate) ~= 'function' then return end

    button.zTweaksNativeTooltipUpdate = nativeUpdate
    button.UpdateTooltip = function(owner, ...)
        if owner ~= button or not IsVendorItemTooltipRowValid(row, button) then
            if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
            return
        end
        nativeUpdate(owner, ...)
        AnchorVendorItemTooltip(row, button)
    end
    button.zTweaksVendorTooltipWrapped = true
end

local function CaptureButtonRegionLayout(region)
    if not region then return end
    local layout = {
        width = region.GetWidth and region:GetWidth() or nil,
        height = region.GetHeight and region:GetHeight() or nil,
        points = {},
    }
    local pointCount = region.GetNumPoints and region:GetNumPoints() or 0
    for index = 1, pointCount do
        local point, relativeTo, relativePoint, x, y = region:GetPoint(index)
        if point then
            layout.points[#layout.points + 1] = {
                point = point, relativeTo = relativeTo, relativePoint = relativePoint,
                x = x or 0, y = y or 0,
            }
        end
    end
    return layout
end

local function CaptureItemButtonNode(node, artwork, seen, root)
    if not node or seen[node] then return end
    seen[node] = true
    if not root then artwork[node] = CaptureButtonRegionLayout(node) end
    if node.GetRegions then
        for _, region in ipairs({node:GetRegions()}) do
            if region and not seen[region] then
                seen[region] = true
                artwork[region] = CaptureButtonRegionLayout(region)
            end
        end
    end
    if node.GetChildren then
        for _, child in ipairs({node:GetChildren()}) do
            CaptureItemButtonNode(child, artwork, seen, false)
        end
    end
end

local function CaptureItemButtonArtwork(row)
    if row.itemButtonArtwork then return end
    local button, artwork, seen = row.ItemButton, {}, {}
    CaptureItemButtonNode(button, artwork, seen, true)
    -- Keep named-region fallbacks for client templates that expose artwork as
    -- fields but omit it from GetRegions/GetChildren enumeration.
    for _, key in ipairs(ITEM_BUTTON_ART_REGIONS) do
        local region = button[key]
        if region and not seen[region] then
            seen[region] = true
            artwork[region] = CaptureButtonRegionLayout(region)
        end
    end
    for _, getter in ipairs(ITEM_BUTTON_ART_TEXTURE_GETTERS) do
        if button[getter] then
            local region = button[getter](button)
            if region and not seen[region] then
                seen[region] = true
                artwork[region] = CaptureButtonRegionLayout(region)
            end
        end
    end
    row.itemButtonArtwork = artwork
end

local function ApplyItemButtonRegionLayout(row, region, scale)
    local layout = row.itemButtonArtwork and row.itemButtonArtwork[region]
    if not layout then return end
    if layout.width and layout.height and region.SetSize then
        region:SetSize(layout.width * scale, layout.height * scale)
    end
    if #layout.points > 0 and region.ClearAllPoints and region.SetPoint then
        region:ClearAllPoints()
        for _, point in ipairs(layout.points) do
            region:SetPoint(point.point, point.relativeTo, point.relativePoint,
                point.x * scale, point.y * scale)
        end
    end
end

local function ScaleItemButtonArtwork(row, scale)
    for region in pairs(row.itemButtonArtwork or {}) do
        ApplyItemButtonRegionLayout(row, region, scale)
    end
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
    local moneyInset = buyback and BUYBACK_MONEY_RIGHT_INSET or MONEY_FRAME_RIGHT_INSET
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

local ROW_STATUS_STYLES = {unusable = true, soldOut = true, alternate = true, normal = true}

local function CreateRowColorLayer(row, sublevel)
    local texture = row:CreateTexture(nil, 'BACKGROUND', nil, sublevel)
    texture:SetAllPoints(row.StatusArtwork)
    texture:SetBlendMode('BLEND')
    -- Use an image as the gradient source rather than a solid-color texture.
    texture:SetTexture([[Interface\Buttons\WHITE8x8]])
    texture:AddMaskTexture(row.StatusMask)
    texture:Hide()
    return texture
end

local function ApplyQuantityGlowColor(texture, settings)
    local color = settings.quantityHighlightColor
    texture:SetColorTexture(color[1], color[2], color[3], 1)
    texture:SetAlpha(settings.quantityHighlightOpacity)
end

local gradientBottom = CreateColor(1, 1, 1, 1)
local gradientTop = CreateColor(1, 1, 1, 1)

local function ApplyFlatRowColor(texture, color, opacity)
    texture:SetColorTexture(1, 1, 1, 1)
    texture:SetVertexColor(color[1], color[2], color[3])
    texture:SetAlpha(opacity)
    texture.ztFlatRowColor = true
end

local function ApplyRowColor(texture, color, opacity)
    if texture.ztFlatRowColor then
        texture:SetTexture([[Interface\Buttons\WHITE8x8]])
        texture:SetVertexColor(1, 1, 1, 1)
        texture.ztFlatRowColor = nil
    end
    local r, g, b = color[1], color[2], color[3]
    local multiplier = ROW_GRADIENT_BOTTOM_MULTIPLIER
    -- Gradient vertices carry opacity on Forever. Keep region alpha neutral.
    texture:SetAlpha(1)
    gradientBottom:SetRGBA(r * multiplier, g * multiplier, b * multiplier, opacity)
    gradientTop:SetRGBA(r, g, b, opacity)
    texture:SetGradient('VERTICAL', gradientBottom, gradientTop)
end

local function RestoreRowTint(row)
    local color, opacity = row.appliedTint, row.appliedTintOpacity
    if color and opacity > 0 then
        ApplyRowColor(row.ItemTint, color, opacity)
        row.ItemTint:Show()
    else
        row.ItemTint:Hide()
    end
end

local function ApplyRowStatusStyle(row, style)
    style = ROW_STATUS_STYLES[style] and style or 'normal'
    row.statusStyle = style
    local settings = ns:GetSettings('vendorList')
    local color, opacity = settings[style .. 'HighlightColor'], settings[style .. 'HighlightOpacity']
    if opacity == 0 then
        row.StatusBackground:Hide()
        return
    end
    if style == 'unusable' or style == 'soldOut' then
        ApplyRowColor(row.StatusBackground, color, opacity)
    else
        ApplyFlatRowColor(row.StatusBackground, color, opacity)
    end
    row.StatusBackground:Show()
end

local function IsFavorite(itemID)
    local favorites = zTweaksCharDB.vendorFavorites
    return itemID ~= nil and favorites and favorites[itemID] == true
end

local function GetReagentPriority(itemID, tracked, selected)
    if selected and selected[itemID] then return 1 end
    if tracked and tracked[itemID] then return 2 end
end

local function ResolveItemHighlight(list, itemID, statusStyle)
    local favorite = IsFavorite(itemID) == true
    if statusStyle == 'unusable' then return nil, nil, favorite end
    local settings = ns:GetSettings('vendorList')
    local reagent = itemID and ((list.selectedRecipeReagents and list.selectedRecipeReagents[itemID])
        or (list.trackedRecipeReagents and list.trackedRecipeReagents[itemID]))
    if reagent then return settings.reagentHighlightColor, settings.reagentHighlightOpacity, favorite end
    if favorite then return settings.favoriteHighlightColor, settings.favoriteHighlightOpacity, favorite end
    return nil, nil, favorite
end

local function ShowFavoriteTooltip(favorite)
    GameTooltip:SetText(favorite and 'Remove from favorites' or 'Add to favorites')
    GameTooltip:Show()
end

local UpdateItemHighlight

local function ClearHoveredRow(list, row)
    local previous = list.hoveredRow
    if previous and (not row or previous == row) then
        list.hoveredRow = nil
        UpdateItemHighlight(list, previous)
    end
end

local function RefreshRowHover(list, row, target)
    local scroll = list.scroll
    local targetHovered = target and target.IsMouseOver and target:IsMouseOver()
    local rowHovered = row:IsMouseOver()
    local canHover = list.active and row.boundEntry and not row.isReorderProxy
        and not row.reorderLocked and row:IsVisible()
        and scroll and scroll:IsVisible() and scroll:IsMouseOver()
        and (targetHovered or rowHovered)
    if canHover then
        local previous = list.hoveredRow
        list.hoveredRow = row
        if previous and previous ~= row then UpdateItemHighlight(list, previous) end
    elseif list.hoveredRow == row then
        list.hoveredRow = nil
    end
    UpdateItemHighlight(list, row)
end

UpdateItemHighlight = function(list, row)
    local star = row.FavoriteStar
    local itemID = row.favoriteItemID
    local color, opacity, favorite = ResolveItemHighlight(list, itemID, row.statusStyle)
    local scroll = list.scroll
    local hovered = list.hoveredRow == row and list.active and row.boundEntry
        and not row.isReorderProxy and not row.reorderLocked and row:IsVisible()
        and scroll and scroll:IsVisible() and scroll:IsMouseOver()
    if row.BuyAreaHighlight then row.BuyAreaHighlight:SetShown(not not hovered) end
    local atlas = favorite and FAVORITE_STAR_ATLAS or UNFAVORITED_STAR_ATLAS
    if star.Icon:GetAtlas() ~= atlas then star.Icon:SetAtlas(atlas, false) end
    local changed = row.appliedTint ~= color or row.appliedTintOpacity ~= opacity
    row.appliedTint, row.appliedTintOpacity = color, opacity
    if changed and not (row.ztTintGroup and row.ztTintGroup:IsPlaying()) then
        RestoreRowTint(row)
    end
    star:SetShown(favorite or not not (itemID and hovered))
    if star:IsShown() and GameTooltip:IsOwned(star) and GameTooltip:IsShown() then
        ShowFavoriteTooltip(favorite)
    end
end

local function BindItemTint(list, row, itemID)
    if row.favoriteItemID ~= itemID and GameTooltip:IsOwned(row.FavoriteStar) then GameTooltip:Hide() end
    row.favoriteItemID = itemID
    UpdateItemHighlight(list, row)
end

local CaptureSnapshotVisible, CopyHighlight

function VendorList:RefreshItemHighlights(animate)
    local previousState = self.renderedState
    self:CancelReorderTransition()
    for _, row in ipairs(self.rows) do UpdateItemHighlight(self, row) end
    local animationEnabled = REORDER_PRESETS[ns:GetSettings('vendorList').reorderAnimation or 'fast'] ~= nil
    if not self.active or not animationEnabled then
        self.renderedState, self.builtRenderedState, self.priorityByKey = nil, nil, nil
        return
    end
    if self.CaptureRenderedState then
        local state
        if previousState then
            state = {
                keys = previousState.keys, positions = previousState.positions,
                priorities = previousState.priorities, visuals = {},
                first = previousState.first, visible = previousState.visible,
                scroll = self.scroll and self.scroll:GetVerticalScroll() or previousState.scroll,
                rowPitch = self.rowPitch, tab = MerchantFrame and MerchantFrame.selectedTab,
            }
            CaptureSnapshotVisible(self, state)
        else
            state = self:CaptureRenderedState()
        end
        self.renderedState = state
        if animate and previousState then
            local rowsByKey = {}
            for _, row in ipairs(self.rows) do
                if row.boundEntry and row:IsShown() then rowsByKey[row.boundEntry.key] = row end
            end
            self:StartReorderTransition({previousState = previousState}, state, rowsByKey)
        end
    end
end

function VendorList:ToggleFavorite(itemID)
    local favorites = zTweaksCharDB.vendorFavorites or {}
    zTweaksCharDB.vendorFavorites = favorites
    if favorites[itemID] then favorites[itemID] = nil
    else favorites[itemID] = true end
    local favoritesOnly = ns:GetSettings('vendorList').favoritesOnly
    self:ApplyFilters(false, not favoritesOnly, favoritesOnly)
end

function VendorList:BuildVisibleEntries()
    local settings = ns:GetSettings('vendorList')
    local captureReorderState = REORDER_PRESETS[settings.reorderAnimation or 'fast'] ~= nil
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
    local tracked = not buybackTab and settings.prioritizeTrackedReagents and self.trackedRecipeReagents
    local selected = not buybackTab and settings.prioritizeSelectedReagents and self.selectedRecipeReagents
    local prioritizeFavorites = not buybackTab and settings.prioritizeFavorites
    local groups = (prioritizeFavorites or tracked or selected) and {{}, {}, {}, {}}
    local priorityByKey = captureReorderState and {} or nil
    local snapshot = captureReorderState and {
        keys = {}, positions = {}, priorities = priorityByKey, visuals = {},
    } or nil
    local function AppendVisible(entry)
        visible[#visible + 1] = entry
        if snapshot then
            local index = #visible
            snapshot.keys[index] = entry.key
            snapshot.positions[entry.key] = index
        end
    end
    for _, entry in ipairs(self.entries) do
        local exemptFromMerchantFilters = buybackTab or entry.buyback
        local match = exemptFromMerchantFilters or query == '' or entry.searchText:find(query, 1, true) ~= nil
        local filtered = not exemptFromMerchantFilters and ns.VendorFilters
            and ns.VendorFilters:ShouldHide(entry, settings)
        local favorite = not exemptFromMerchantFilters and (settings.favoritesOnly or prioritizeFavorites)
            and IsFavorite(entry.itemID)
        local priority = not exemptFromMerchantFilters and (GetReagentPriority(entry.itemID, tracked, selected)
            or (prioritizeFavorites and favorite and 3))
        local included = match and not filtered and (exemptFromMerchantFilters or not settings.favoritesOnly or favorite)
        if included then
            if priorityByKey then priorityByKey[entry.key] = priority or 4 end
            if groups then
                groups[priority or 4][#groups[priority or 4] + 1] = entry
            else
                AppendVisible(entry)
            end
        end
    end
    for _, group in ipairs(groups or {}) do
        for _, entry in ipairs(group) do AppendVisible(entry) end
    end
    self.visibleEntries = visible
    self.priorityByKey = priorityByKey
    self.count = #visible
    self.builtRenderedState = snapshot
    return self.count
end

CopyHighlight = function(color, opacity)
    if not color or not opacity or opacity <= 0 then return end
    return {color = {color[1], color[2], color[3]}, opacity = opacity}
end

local function SameHighlight(left, right)
    if left == right then return true end
    if not left or not right or left.opacity ~= right.opacity then return false end
    return left.color[1] == right.color[1] and left.color[2] == right.color[2]
        and left.color[3] == right.color[3]
end

CaptureSnapshotVisible = function(list, state)
    state.visuals = {}
    if not list.scroll then return end
    local first = state.first or math.floor(list.scroll:GetVerticalScroll() / list.rowPitch) + 1
    local visible = state.visible or math.ceil(list.scroll:GetHeight() / list.rowPitch) + 1
    local finalIndex = math.min(#list.visibleEntries, first + visible - 1)
    for index = first, finalIndex do
        local entry = list.visibleEntries[index]
        if entry then
            local statusStyle = list:GetRowStyle(entry, index)
            local color, opacity, favorite = ResolveItemHighlight(list, entry.itemID, statusStyle)
            state.visuals[entry.key] = {
                key = entry.key, entry = entry, index = index,
                priority = state.priorities[entry.key] or 4,
                highlight = CopyHighlight(color, opacity), favorite = favorite == true,
                statusStyle = statusStyle,
            }
        end
    end
end

function VendorList:CaptureRenderedState(first, visible)
    if not self.scroll or not REORDER_PRESETS[ns:GetSettings('vendorList').reorderAnimation or 'fast'] then return end
    first = first or math.floor(self.scroll:GetVerticalScroll() / self.rowPitch) + 1
    visible = visible or math.ceil(self.scroll:GetHeight() / self.rowPitch) + 1
    local state = self.builtRenderedState
    if state then
        self.builtRenderedState = nil
    else
        state = {keys = {}, positions = {}, priorities = {}, visuals = {}}
        for index, entry in ipairs(self.visibleEntries) do
            state.keys[index] = entry.key
            state.positions[entry.key] = index
            state.priorities[entry.key] = self.priorityByKey and self.priorityByKey[entry.key] or 4
        end
    end
    state.first, state.visible = first, visible
    state.scroll, state.rowPitch = self.scroll:GetVerticalScroll(), self.rowPitch
    state.tab = MerchantFrame and MerchantFrame.selectedTab
    CaptureSnapshotVisible(self, state)
    return state
end

local function IsPositionVisible(state, index)
    return index ~= nil and index >= state.first and index < state.first + state.visible
end

local function SetRowIndexPoint(list, row, index, extraY)
    row:ClearAllPoints()
    row:SetPoint('TOPLEFT', list.child, 'TOPLEFT', 0,
        -((index or 1) - 1) * list.rowPitch + (extraY or 0))
end

local function CaptureViewportAnchor(list)
    local scroll = list.scroll:GetVerticalScroll()
    local pitch = list.rowPitch
    local first = math.floor(scroll / pitch) + 1
    local visible = math.ceil(list.scroll:GetHeight() / pitch) + 1
    local keys = {}
    for index = first, math.min(#list.visibleEntries, first + visible) do
        local entry = list.visibleEntries[index]
        if entry then keys[#keys + 1] = entry.key end
    end
    return {
        scroll = scroll,
        atTop = scroll <= 0.01,
        fraction = scroll - (first - 1) * pitch,
        keys = keys,
    }
end

local function ResolveViewportScroll(anchor, entries, pitch, maxScroll)
    if not anchor or anchor.atTop then return 0 end
    local indexByKey = {}
    for index, entry in ipairs(entries) do indexByKey[entry.key] = index end
    local targetIndex
    for _, key in ipairs(anchor.keys) do
        targetIndex = indexByKey[key]
        if targetIndex then break end
    end
    local value = targetIndex and ((targetIndex - 1) * pitch + anchor.fraction) or anchor.scroll
    return math.max(0, math.min(maxScroll, value))
end

local function EnsureReorderAnimations(row)
    if row.ztReorderGroup then return end
    local group = row:CreateAnimationGroup()
    local translation = group:CreateAnimation('Translation')
    translation:SetSmoothing('OUT')
    local alpha = group:CreateAnimation('Alpha')
    alpha:SetSmoothing('IN')
    row.ztReorderGroup, row.ztReorderTranslation, row.ztReorderAlpha = group, translation, alpha
end

local function EnsureTintAnimations(row)
    if row.ztTintGroup then return end
    row.ItemTintTransition = CreateRowColorLayer(row, 1)
    row.ItemTintTransition:Hide()
    local group = row:CreateAnimationGroup()
    local oldAlpha = group:CreateAnimation('Alpha')
    oldAlpha:SetTarget(row.ItemTintTransition)
    oldAlpha:SetDuration(0.25)
    oldAlpha:SetSmoothing('IN')
    local newAlpha = group:CreateAnimation('Alpha')
    newAlpha:SetTarget(row.ItemTint)
    newAlpha:SetDuration(0.25)
    newAlpha:SetSmoothing('IN')
    row.ztTintGroup, row.ztTintOldAlpha, row.ztTintNewAlpha = group, oldAlpha, newAlpha
end

local function VisitRowTree(row, callback)
    callback(row)
    if not row.GetChildren then return end
    local children = {row:GetChildren()}
    for _, child in ipairs(children) do VisitRowTree(child, callback) end
end

local function LockRowInteractions(transition, row)
    if row.reorderLocked then return end
    row.reorderLocked = true
    transition.lockedRows[#transition.lockedRows + 1] = row
    VisitRowTree(row, function(node)
        if not node.IsMouseEnabled or not node.EnableMouse then return end
        local ok, enabled = pcall(node.IsMouseEnabled, node)
        if not ok then return end
        transition.mouseStates[#transition.mouseStates + 1] = {node, enabled}
        pcall(node.EnableMouse, node, false)
    end)
end

local function DisableRowTree(row)
    VisitRowTree(row, function(node)
        if node.EnableMouse then pcall(node.EnableMouse, node, false) end
        if node.SetMouseClickEnabled then pcall(node.SetMouseClickEnabled, node, false) end
    end)
end

local function ApplyCapturedVisual(row, visual)
    ApplyRowStatusStyle(row, visual.statusStyle)
    row.FavoriteStar.Icon:SetAtlas(visual.favorite and FAVORITE_STAR_ATLAS or UNFAVORITED_STAR_ATLAS, false)
    row.FavoriteStar:SetShown(visual.favorite)
    local highlight = visual.highlight
    row.appliedTint = highlight and highlight.color
    row.appliedTintOpacity = highlight and highlight.opacity
    RestoreRowTint(row)
end

function VendorList:GetReorderProxy()
    self.reorderProxies = self.reorderProxies or {}
    for _, proxy in ipairs(self.reorderProxies) do
        if not proxy:IsShown() then
            self:UpdateReorderProxyLayout(proxy)
            return proxy
        end
    end
    local proxy = self:CreateRow(#self.rows + #self.reorderProxies + 1, self.child, true)
    self.reorderProxies[#self.reorderProxies + 1] = proxy
    return proxy
end

function VendorList:CleanupReorderTransition(transition)
    if self.transition ~= transition then return end
    ClearHoveredRow(self)
    self.transition = nil
    for _, group in ipairs(transition.groups) do
        if group:IsPlaying() then group:Stop() end
        group:SetScript('OnFinished', nil)
    end
    for _, row in ipairs(transition.animatedRows) do
        row:SetAlpha(1)
        if row.ItemTint.ztFlatRowColor then RestoreRowTint(row) end
        if row.ItemTintTransition then
            row.ItemTintTransition:SetAlpha(1)
            row.ItemTintTransition:Hide()
        end
        row.reorderRole = nil
    end
    for _, row in ipairs(transition.lockedRows) do
        row.reorderLocked = nil
        SetRowIndexPoint(self, row, row.displayIndex)
    end
    for _, state in ipairs(transition.mouseStates) do
        pcall(state[1].EnableMouse, state[1], state[2])
    end
    for _, proxy in ipairs(transition.proxies) do
        CancelBinding(proxy.ItemButton)
        BindItemTint(self, proxy, nil)
        proxy:SetAlpha(1)
        proxy.identity, proxy.displayIndex, proxy.boundEntry = nil, nil, nil
        proxy:ClearAllPoints()
        proxy:Hide()
    end
end

function VendorList:CancelReorderTransition()
    local transition = self.transition
    if not transition then return end
    self:CleanupReorderTransition(transition)
end

function VendorList:AddTransitionGroup(transition, row, group, onFinished)
    transition.groups[#transition.groups + 1] = group
    transition.pending = transition.pending + 1
    group:SetScript('OnFinished', function()
        if self.transition ~= transition or transition.completed[group] then return end
        transition.completed[group] = true
        if onFinished then onFinished(row) end
        group:SetScript('OnFinished', nil)
        transition.pending = transition.pending - 1
        if transition.pending <= 0 then self:CleanupReorderTransition(transition) end
    end)
end

local function ConfigureRowMotion(list, transition, row, role, duration, delay, offsetY, alphaFrom, alphaTo)
    EnsureReorderAnimations(row)
    local group, translation, alpha = row.ztReorderGroup, row.ztReorderTranslation, row.ztReorderAlpha
    group:Stop()
    translation:SetDuration(duration)
    translation:SetStartDelay(delay or 0)
    translation:SetOffset(0, offsetY or 0)
    alpha:SetDuration(duration)
    alpha:SetStartDelay(delay or 0)
    alpha:SetFromAlpha(alphaFrom or 1)
    alpha:SetToAlpha(alphaTo or 1)
    if group.SetToFinalAlpha then group:SetToFinalAlpha(true) end
    row.reorderRole = role
    list:AddTransitionGroup(transition, row, group, function(completedRow)
        completedRow:SetAlpha(alphaTo or 1)
        if completedRow.isReorderProxy then
            completedRow:Hide()
        else
            SetRowIndexPoint(list, completedRow, completedRow.displayIndex)
        end
    end)
    transition.animatedRows[#transition.animatedRows + 1] = row
end

local function ConfigureHighlightTransition(list, transition, row, oldHighlight, newHighlight, duration)
    EnsureTintAnimations(row)
    local oldTexture, newTexture = row.ItemTintTransition, row.ItemTint
    local oldAlpha, newAlpha = row.ztTintOldAlpha, row.ztTintNewAlpha
    local changedColor = oldHighlight and newHighlight and (
        oldHighlight.color[1] ~= newHighlight.color[1] or oldHighlight.color[2] ~= newHighlight.color[2]
        or oldHighlight.color[3] ~= newHighlight.color[3])
    local group = row.ztTintGroup
    group:Stop()
    oldAlpha:SetDuration(duration); newAlpha:SetDuration(duration)
    oldAlpha:SetStartDelay(0); newAlpha:SetStartDelay(0)
    -- Use the known flat-color alpha path during native fades.
    if newHighlight then ApplyFlatRowColor(newTexture, newHighlight.color, 0) end
    if oldHighlight and (changedColor or not newHighlight) then
        ApplyFlatRowColor(oldTexture, oldHighlight.color, oldHighlight.opacity)
        oldTexture:Show()
        newTexture:SetAlpha(0)
        newTexture:SetShown(newHighlight ~= nil)
        newAlpha:SetFromAlpha(0); newAlpha:SetToAlpha(newHighlight and newHighlight.opacity or 0)
        oldAlpha:SetFromAlpha(oldHighlight.opacity); oldAlpha:SetToAlpha(0)
    elseif oldHighlight and newHighlight then
        oldTexture:Hide()
        newTexture:SetAlpha(oldHighlight.opacity)
        newAlpha:SetFromAlpha(oldHighlight.opacity); newAlpha:SetToAlpha(newHighlight.opacity)
        oldAlpha:SetFromAlpha(0); oldAlpha:SetToAlpha(0)
    elseif newHighlight then
        oldTexture:Hide()
        newTexture:SetAlpha(0)
        newAlpha:SetFromAlpha(0); newAlpha:SetToAlpha(newHighlight.opacity)
        oldAlpha:SetFromAlpha(0); oldAlpha:SetToAlpha(0)
    else
        return false
    end
    newAlpha:SetDuration(duration); oldAlpha:SetDuration(duration)
    if group.SetToFinalAlpha then group:SetToFinalAlpha(true) end
    list:AddTransitionGroup(transition, row, group, function(completedRow)
        completedRow.ItemTintTransition:SetAlpha(0)
        completedRow.ItemTintTransition:Hide()
        RestoreRowTint(completedRow)
    end)
    transition.animatedRows[#transition.animatedRows + 1] = row
    return true
end

function VendorList:StartReorderTransition(request, newState, rowsByKey)
    local presetName = ns:GetSettings('vendorList').reorderAnimation
    local preset = REORDER_PRESETS[presetName]
    local oldState = request and request.previousState
    local filterChange = request and request.kind == 'filter'
    if not preset or not oldState or not newState or oldState.tab ~= 1 or newState.tab ~= 1
        or oldState.rowPitch ~= newState.rowPitch or oldState.visible ~= newState.visible then return end
    if not filterChange and (oldState.first ~= newState.first or oldState.scroll ~= newState.scroll
        or #oldState.keys ~= #newState.keys) then return end

    local duration, slideDistance = preset.duration, self.rowHeight * preset.distance
    local arrivalDelay = duration * REORDER_DEPARTURE_FRACTION * (1 - preset.overlap)
    local arrivalDuration = duration - arrivalDelay
    local departureDuration = duration * REORDER_DEPARTURE_FRACTION
    local filterPreset = preset.filter
    local displacedDuration = filterChange and filterPreset.displacedDuration
        or duration * REORDER_DISPLACED_FRACTION
    local filterDistance = filterChange and self.rowHeight * filterPreset.distance or 0
    local transition = {
        groups = {}, proxies = {}, animatedRows = {}, lockedRows = {},
        mouseStates = {}, completed = {}, pending = 0,
    }
    local visualPlans = {}
    local candidates = {}
    local function AddVisibleCandidates(state)
        local finalIndex = math.min(#state.keys, state.first + state.visible - 1)
        for index = state.first, finalIndex do
            local key = state.keys[index]
            if key then candidates[key] = true end
        end
    end
    AddVisibleCandidates(oldState)
    AddVisibleCandidates(newState)
    for key in pairs(candidates) do
        local oldIndex, newIndex = oldState.positions[key], newState.positions[key]
        local oldVisible = IsPositionVisible(oldState, oldIndex)
        local newVisible = IsPositionVisible(newState, newIndex)
        local oldItem, newItem = oldState.visuals[key], newState.visuals[key]
        if not oldIndex and newIndex then
            if not filterChange then return end
            if newVisible and newItem then
                visualPlans[#visualPlans + 1] = {
                    kind = 'filterArrival', new = newItem, newIndex = newIndex,
                }
            end
        elseif oldIndex and not newIndex then
            if not filterChange then return end
            if oldVisible and oldItem then
                visualPlans[#visualPlans + 1] = {
                    kind = 'filterDeparture', old = oldItem, oldIndex = oldIndex,
                }
            end
        elseif oldIndex and newIndex then
            local offsetY = (oldIndex - newIndex) * self.rowPitch
                + newState.scroll - oldState.scroll
            local movementDistance = math.abs(offsetY)
            if movementDistance > 0.01 and (oldVisible or newVisible) then
                visualPlans[#visualPlans + 1] = {
                    kind = movementDistance >= self.rowPitch * SHORTCUT_THRESHOLD_ROWS and 'shortcut'
                        or 'displaced',
                    old = oldVisible and oldItem, new = newVisible and newItem,
                    oldIndex = oldIndex, newIndex = newIndex,
                    offsetY = offsetY,
                }
            end
            if oldIndex == newIndex and oldVisible and newVisible and oldItem and newItem
                and not SameHighlight(oldItem.highlight, newItem.highlight) then
                visualPlans[#visualPlans + 1] = {
                    kind = 'highlight', old = oldItem, new = newItem,
                    oldIndex = oldIndex, newIndex = newIndex,
                }
            end
        end
        if filterChange and oldIndex and newIndex and oldVisible and newVisible and oldItem and newItem
            and oldIndex ~= newIndex and SameHighlight(oldItem.highlight, newItem.highlight) == false then
            visualPlans[#visualPlans + 1] = {
                kind = 'highlight', old = oldItem, new = newItem,
                oldIndex = oldIndex, newIndex = newIndex,
            }
        end
    end
    if #visualPlans == 0 then return end
    ClearHoveredRow(self)
    self.transition = transition

    for _, plan in ipairs(visualPlans) do
        local oldVisible = IsPositionVisible(oldState, plan.oldIndex)
        local newVisible = IsPositionVisible(newState, plan.newIndex)
        if plan.kind == 'filterDeparture' then
            local proxy = self:GetReorderProxy()
            self:RenderEntry(proxy, plan.old.entry, plan.oldIndex)
            ApplyCapturedVisual(proxy, plan.old)
            SetRowIndexPoint(self, proxy, plan.oldIndex, oldState.scroll - newState.scroll)
            proxy.displayIndex = plan.oldIndex
            proxy:SetAlpha(1); proxy:Show()
            transition.proxies[#transition.proxies + 1] = proxy
            ConfigureRowMotion(self, transition, proxy, 'filterDeparture',
                filterPreset.membershipDuration, 0, filterDistance, 1, 0)
        elseif plan.kind == 'filterArrival' then
            local row = rowsByKey[plan.new.key]
            if row then
                SetRowIndexPoint(self, row, plan.newIndex, -filterDistance)
                row:SetAlpha(0)
                LockRowInteractions(transition, row)
                ConfigureRowMotion(self, transition, row, 'filterArrival',
                    filterPreset.membershipDuration, 0, filterDistance, 0, 1)
            end
        elseif plan.kind == 'shortcut' then
            if oldVisible then
                local proxy = self:GetReorderProxy()
                self:RenderEntry(proxy, plan.old.entry, plan.oldIndex)
                ApplyCapturedVisual(proxy, plan.old)
                SetRowIndexPoint(self, proxy, plan.oldIndex,
                    filterChange and oldState.scroll - newState.scroll or 0)
                proxy.displayIndex = plan.oldIndex
                proxy:SetAlpha(1); proxy:Show()
                transition.proxies[#transition.proxies + 1] = proxy
                local direction = plan.offsetY > 0 and 1 or -1
                ConfigureRowMotion(self, transition, proxy, 'departure', departureDuration, 0,
                    direction * slideDistance, 1, 0)
            end
            if newVisible then
                local row = rowsByKey[plan.new.key]
                if row then
                    local direction = plan.offsetY > 0 and 1 or -1
                    local offset = direction * slideDistance
                    SetRowIndexPoint(self, row, plan.newIndex, -offset)
                    row:SetAlpha(0)
                    LockRowInteractions(transition, row)
                    ConfigureRowMotion(self, transition, row, 'arrival', arrivalDuration,
                        arrivalDelay, offset, 0, 1)
                end
            end
        elseif plan.kind == 'displaced' then
            if newVisible then
                local row = rowsByKey[plan.new.key]
                if row then
                    LockRowInteractions(transition, row)
                    local offset = plan.offsetY
                    local startIndex, startOffset
                    if oldVisible then
                        startIndex = plan.oldIndex
                        startOffset = filterChange and oldState.scroll - newState.scroll or 0
                    else
                        startIndex, startOffset = plan.newIndex, -offset
                    end
                    SetRowIndexPoint(self, row, startIndex, startOffset)
                    ConfigureRowMotion(self, transition, row, 'displaced', displacedDuration, 0,
                        offset, 1, 1)
                end
            elseif oldVisible then
                local proxy = self:GetReorderProxy()
                self:RenderEntry(proxy, plan.old.entry, plan.oldIndex)
                ApplyCapturedVisual(proxy, plan.old)
                local offset = plan.offsetY
                SetRowIndexPoint(self, proxy, plan.oldIndex,
                    filterChange and oldState.scroll - newState.scroll or 0)
                proxy.displayIndex = plan.oldIndex
                proxy:SetAlpha(1); proxy:Show()
                transition.proxies[#transition.proxies + 1] = proxy
                ConfigureRowMotion(self, transition, proxy, 'displaced', displacedDuration, 0,
                    offset, 1, 1)
            end
        elseif newVisible then
            local row = rowsByKey[plan.new.key]
            if row then ConfigureHighlightTransition(self, transition, row,
                plan.old.highlight, plan.new.highlight, duration) end
        end
    end

    if transition.pending == 0 then
        self.transition = nil
        return
    end
    for _, group in ipairs(transition.groups) do group:Play() end
end

function VendorList:ApplyFilters(resetScroll, priorityChange, filterChange, classScanFilterChange)
    if not self.scroll then return end
    ClearHoveredRow(self)
    local settings = ns:GetSettings('vendorList')
    local animationEnabled = REORDER_PRESETS[settings.reorderAnimation or 'fast'] ~= nil
    local oldScroll = self.scroll:GetVerticalScroll()
    local viewportAnchor = filterChange and CaptureViewportAnchor(self) or nil
    local previousState = animationEnabled and (filterChange and self:CaptureRenderedState()
        or self.renderedState) or nil
    self:CancelReorderTransition()
    if classScanFilterChange and ns.VendorFilters then
        ns.VendorFilters:MarkClassScansForFilterTransition()
    end
    self:BuildVisibleEntries()
    self.revision = (self.revision or 0) + 1
    self.child:SetWidth(self.scroll:GetWidth())
    self.child:SetHeight(math.max(1, self.count * self.rowPitch))
    self.scroll:UpdateScrollChildRect()
    local maxScroll = math.max(0, self.count * self.rowPitch - self.scroll:GetHeight())
    local value = resetScroll and 0 or filterChange
        and ResolveViewportScroll(viewportAnchor, self.visibleEntries, self.rowPitch, maxScroll)
        or math.min(oldScroll, maxScroll)
    local bar = self.scroll.ScrollBar or _G[self.scroll:GetName() .. 'ScrollBar']
    local wasInternalScrollUpdate = self.internalScrollUpdate
    self.internalScrollUpdate = true
    self.scroll:SetVerticalScroll(value)
    if bar then
        bar:SetValue(value)
        if bar.zTweaksUpdateEndStates then bar.zTweaksUpdateEndStates(value) end
    end
    if bar and bar.zTweaksUpdateThumb then bar.zTweaksUpdateThumb() end
    self.internalScrollUpdate = wasInternalScrollUpdate
    if classScanFilterChange and ns.VendorFilters and not ns.VendorFilters.queueScheduled then
        ns.VendorFilters:ClearClassScanFilterTransition()
    end
    local request = animationEnabled and previousState and (filterChange
        and {previousState = previousState, kind = 'filter'}
        or priorityChange and {previousState = previousState}) or nil
    self:Render(request)
end

function VendorList:SetRowHeight(height)
    ClearHoveredRow(self)
    self:CancelReorderTransition()
    height = tonumber(height) or 24
    height = math.floor(height / 2 + 0.5) * 2
    height = math.max(20, math.min(40, height))
    self.rowHeight = height
    self.rowPitch = height + math.floor(math.max(0, height - 24) / 8 + 0.5)
    self.iconSize = math.max(17, math.min(34, math.floor(20 + (height - 24) * 12 / 14 + 0.5)))
    if self.scroll then
        for _, row in ipairs(self.rows) do self:StyleRow(row) end
        for _, row in ipairs(self.reorderProxies or {}) do self:UpdateReorderProxyLayout(row) end
        self:ApplyFilters(false)
    end
end

function VendorList:StyleRow(row)
    local button = row.ItemButton
    local nativeIconSize = row.nativeItemButtonWidth
    if not nativeIconSize or nativeIconSize <= 0 then
        nativeIconSize = button:GetWidth()
        if not nativeIconSize or nativeIconSize <= 0 then
            nativeIconSize = 37
            button:SetSize(nativeIconSize, nativeIconSize)
        end
        row.nativeItemButtonWidth = nativeIconSize
        CaptureItemButtonArtwork(row)
    end
    local iconSize = math.max(15, self.iconSize - ROW_ICON_SIZE_REDUCTION)
    local scale = iconSize / nativeIconSize
    row.displayedIconSize = iconSize
    row:SetHeight(self.rowHeight)
    button:SetScale(1)
    button:SetSize(iconSize, iconSize)
    ScaleItemButtonArtwork(row, scale)
    if button.Icon and button.Icon.SetTexCoord then
        local inset = ROW_ICON_TEXCOORD_INSET
        button.Icon:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
    end
    -- Keep the badge inside the row so the scroll frame and adjacent rows leave it visible.
    row.FavoriteStar:ClearAllPoints()
    row.FavoriteStar:SetPoint('CENTER', button, 'TOPLEFT',
        math.max(0, FAVORITE_STAR_WIDTH / 2 - ITEM_ICON_LEFT_INSET),
        -math.max(0, FAVORITE_STAR_HEIGHT / 2 - (self.rowHeight - iconSize) / 2))
    row.SlotTexture:ClearAllPoints()
    row.SlotTexture:SetPoint('CENTER', button, 'CENTER')
    row.SlotTexture:SetSize(64 * scale, 64 * scale)
    row.Name:SetHeight(16)
    row.Name:SetMaxLines(1)
    row.Name:SetWordWrap(false)
    row.Name:SetJustifyH('LEFT')
    local highlight = row.BuyAreaHighlight
    if highlight then highlight:SetAllPoints(row.StatusArtwork) end
    if row.Quantity then
        row.Quantity:SetSize(QUANTITY_BUTTON_WIDTH, math.min(22, self.rowHeight - 2))
        row.Quantity:ClearAllPoints()
        row.Quantity:SetPoint('RIGHT', row, 'RIGHT', 0, 0)
    end
    row.QuantityGradient:SetSize(self.rowHeight * 43 / 38, self.rowHeight)
    row.QuantityGradient:ClearAllPoints()
    row.QuantityGradient:SetPoint('CENTER', row.StatusArtwork, 'RIGHT', -self.rowHeight * 0.28, 0)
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

function VendorList:UpdateReorderProxyLayout(row)
    local width = self.scroll:GetWidth()
    if row.proxyLayoutWidth == width and row.proxyLayoutHeight == self.rowHeight
        and row.proxyLayoutIconSize == self.iconSize then return false end
    row:SetWidth(width)
    self:StyleRow(row)
    row.proxyLayoutWidth, row.proxyLayoutHeight, row.proxyLayoutIconSize = width, self.rowHeight, self.iconSize
    return true
end

function VendorList:CreateRow(slot, parent, isProxy)
    local name
    if isProxy then
        self.nextProxyID = (self.nextProxyID or 0) + 1
        name = 'zTweaksVendorReorderProxy' .. self.nextProxyID
        parent = parent or self.child
    else
        name = 'zTweaksVendorRow' .. slot
        parent = parent or self.child
    end
    local row = CreateFrame('Frame', name, parent, 'MerchantItemTemplate')
    row.isReorderProxy = isProxy == true
    row:SetSize(self.scroll:GetWidth(), self.rowHeight)
    if not isProxy then
        row:HookScript('OnHide', function() ClearHoveredRow(self, row) end)
    end
    local button = row.ItemButton
    if not isProxy then HookVendorItemTooltip(row, button) end
    if not isProxy and button.HookScript then
        button:HookScript('OnEnter', function() AnchorVendorItemTooltip(row, button) end)
    end
    button:ClearAllPoints()
    button:SetPoint('LEFT', row, 'LEFT', ITEM_ICON_LEFT_INSET, 0)
    _G[row:GetName() .. 'NameFrame']:Hide()
    row.Name:ClearAllPoints()

    local card = row:CreateTexture(nil, 'BACKGROUND', nil, -2)
    card:SetAtlas(ROW_BACKGROUND_ATLAS, false)
    card:SetBlendMode('BLEND')
    card:SetAlpha(ROW_BACKGROUND_ALPHA)
    card:SetRotation(ROW_BACKGROUND_ROTATION)
    card:SetPoint('TOPLEFT', row, 'TOPLEFT', ROW_ARTWORK_INSET_X, -ROW_ARTWORK_INSET_Y)
    card:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -ROW_ARTWORK_INSET_X, ROW_ARTWORK_INSET_Y)
    row.StatusArtwork = card

    local mask = row:CreateMaskTexture()
    mask:SetAtlas(ROW_COLOR_MASK_ATLAS, false)
    mask:SetRotation(ROW_BACKGROUND_ROTATION)
    mask:SetAllPoints(card)
    row.StatusMask = mask

    row.StatusBackground = CreateRowColorLayer(row, -1)
    row.ItemTint = CreateRowColorLayer(row, 0)
    row.ItemTint:Hide()
    local highlight = row:CreateTexture(nil, 'BACKGROUND', nil, 2)
    highlight:SetAtlas(ROW_HOVER_ATLAS, false)
    highlight:SetBlendMode('ADD')
    highlight:SetAlpha(ROW_HOVER_ALPHA)
    highlight:SetAllPoints(card)
    highlight:Hide()
    row.BuyAreaHighlight = highlight
    local area = CreateFrame('Button', nil, row)
    area:SetPoint('TOPLEFT', row, 'TOPLEFT', self.iconSize + 8, 0)
    area:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -22, 0)
    if not isProxy then
        area:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
        area:RegisterForDrag('LeftButton')
        area:SetScript('OnMouseDown', function(_, mouseButton)
            if mouseButton == 'LeftButton' or mouseButton == 'RightButton' then row.mouseDownIdentity = row.identity end
        end)
        area:SetScript('OnClick', function(_, mouse)
            local downIdentity = row.mouseDownIdentity
            row.mouseDownIdentity = nil
            if (downIdentity and downIdentity ~= row.identity) or row.reorderLocked or not button.hasItem then return end
            if IsModifiedClick() then MerchantItemButton_OnModifiedClick(button, mouse)
            else MerchantItemButton_OnClick(button, mouse) end
        end)
        area:SetScript('OnDragStart', function()
            local downIdentity = row.mouseDownIdentity
            row.mouseDownIdentity = nil
            if (downIdentity and downIdentity ~= row.identity) or row.reorderLocked or not button.hasItem then return end
            MerchantItemButton_OnClick(button, 'LeftButton')
        end)
        area:SetScript('OnEnter', function()
            if button.hasItem then
                MerchantItemButton_OnEnter(button)
                AnchorVendorItemTooltip(row, button)
            end
        end)
        area:SetScript('OnLeave', function()
            GameTooltip:Hide(); ResetCursor(); MerchantFrame.itemHover = nil
        end)
    end
    local separator = row:CreateTexture(nil, 'BACKGROUND', nil, 3)
    separator:SetHeight(1)
    separator:SetColorTexture(1, 1, 1, 0.08)
    separator:Hide()
    local quantity = CreateFrame('Button', nil, row)
    quantity:SetSize(QUANTITY_BUTTON_WIDTH, math.min(22, self.rowHeight - 2))
    quantity:SetPoint('RIGHT', row, 'RIGHT', 0, 0)
    if not isProxy then
        quantity:RegisterForClicks('LeftButtonUp')
        quantity:SetScript('OnMouseDown', function() row.mouseDownIdentity = row.identity end)
    end
    local quantityGradient = row:CreateTexture(nil, 'BACKGROUND', nil, 3)
    ApplyQuantityGlowColor(quantityGradient, ns:GetSettings('vendorList'))
    local quantityFade = row:CreateMaskTexture()
    quantityFade:SetAtlas(QUANTITY_GRADIENT_ATLAS, false)
    quantityFade:SetRotation(math.pi / 2)
    quantityFade:SetAllPoints(quantityGradient)
    quantityGradient:AddMaskTexture(quantityFade)
    quantityGradient:AddMaskTexture(row.StatusMask)
    quantityGradient:Hide()
    row.QuantityGradient = quantityGradient
    if not isProxy then
        quantity:SetScript('OnClick', function(button)
            local downIdentity = row.mouseDownIdentity
            row.mouseDownIdentity = nil
            if (downIdentity and downIdentity ~= row.identity) or row.reorderLocked then return end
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
        quantity.SplitStack = function(_, split)
            if row.ItemButton and row.ItemButton.SplitStack then row.ItemButton.SplitStack(row.ItemButton, split) end
        end
    end
    quantity:Hide()
    area:SetPoint('BOTTOMRIGHT', quantity, 'BOTTOMLEFT', -2, 0)
    row.Quantity, row.BuyArea, row.Separator = quantity, area, separator

    local star = CreateFrame('Button', nil, row)
    row.FavoriteStar = star
    star:SetSize(FAVORITE_STAR_WIDTH, FAVORITE_STAR_HEIGHT)
    if not isProxy then
        star:SetHitRectInsets(FAVORITE_STAR_HIT_INSET, FAVORITE_STAR_HIT_INSET,
            FAVORITE_STAR_HIT_INSET, FAVORITE_STAR_HIT_INSET)
    end
    star:SetFrameLevel(button:GetFrameLevel() + 1)
    if not isProxy then
        star:RegisterForClicks('LeftButtonUp')
        star:SetScript('OnMouseDown', function() row.mouseDownIdentity = row.identity end)
    end
    star.Icon = star:CreateTexture(nil, 'ARTWORK')
    star.Icon:SetAllPoints()
    star.Icon:SetAtlas(UNFAVORITED_STAR_ATLAS, false)
    star:Hide()
    if not isProxy then
        star:SetScript('OnClick', function(_, mouseButton)
            local downIdentity = row.mouseDownIdentity
            row.mouseDownIdentity = nil
            if not (downIdentity and downIdentity ~= row.identity) and not row.reorderLocked
                and mouseButton == 'LeftButton' and self.active and MerchantFrame.selectedTab ~= 2 and row.favoriteItemID then
                self:ToggleFavorite(row.favoriteItemID)
            end
        end)
        star:SetScript('OnEnter', function(button)
            if row.favoriteItemID then
                GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
                ShowFavoriteTooltip(IsFavorite(row.favoriteItemID))
            end
        end)
        star:SetScript('OnLeave', function(button)
            if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
        end)
        row:EnableMouse(true)
        if row.SetMouseClickEnabled then row:SetMouseClickEnabled(false) end
        local function RefreshFavoriteHover(target)
            RefreshRowHover(self, row, target)
        end
        local function HookFavoriteHover(target)
            if not target then return end
            target:HookScript('OnEnter', RefreshFavoriteHover)
            target:HookScript('OnLeave', RefreshFavoriteHover)
        end
        for _, target in ipairs({row, button, area, quantity, star}) do HookFavoriteHover(target) end
        for slot = 1, MAX_ITEM_COST do
            HookFavoriteHover(_G[row:GetName() .. 'AltCurrencyFrameItem' .. slot])
        end
        local nativeItemClick = button:GetScript('OnClick')
        local nativeItemMouseDown = button:GetScript('OnMouseDown')
        -- Preserve the template's native item-link and purchase behavior while
        -- refusing a mouse-up that belongs to a different pooled merchant entry.
        button:SetScript('OnMouseDown', function(target, mouseButton, ...)
            if mouseButton == 'LeftButton' or mouseButton == 'RightButton' then row.mouseDownIdentity = row.identity end
            if nativeItemMouseDown then nativeItemMouseDown(target, mouseButton, ...) end
        end)
        button:SetScript('OnClick', function(target, ...)
            local downIdentity = row.mouseDownIdentity
            row.mouseDownIdentity = nil
            if (downIdentity and downIdentity ~= row.identity) or row.reorderLocked then return end
            if nativeItemClick then nativeItemClick(target, ...) end
        end)
    end
    if not isProxy then self.rows[slot] = row end
    self:StyleRow(row)
    if isProxy then
        row.proxyLayoutWidth, row.proxyLayoutHeight, row.proxyLayoutIconSize =
            row:GetWidth(), self.rowHeight, self.iconSize
        DisableRowTree(row)
        row.proxyInteractionsDisabled = true
    end
    return row
end

function VendorList:RenderEntry(row, entry, displayIndex)
    local button = row.ItemButton
    if row.identity ~= entry.key then
        ClearHoveredRow(self, row)
        CancelBinding(button)
        row.identity = entry.key
    end
    row.displayIndex, row.boundEntry = displayIndex, entry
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
    local adjustableQuantity = maxStack and maxStack > 1 or false
    row.Quantity:SetShown(adjustableQuantity)
    row.Quantity:SetEnabled(adjustableQuantity)
    row.QuantityGradient:SetShown(adjustableQuantity)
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
    ApplyItemButtonRegionLayout(row, button.IconBorder, row.displayedIconSize / row.nativeItemButtonWidth)
    if button.IconQuestTexture then
        if TEXTURE_ITEM_QUEST_BANG then button.IconQuestTexture:SetTexture(TEXTURE_ITEM_QUEST_BANG) end
        button.IconQuestTexture:SetShown(not not info.isQuestStartItem)
    end
    ApplyRowStatusStyle(row, self:GetRowStyle(entry, displayIndex))
    local r, g, b = 1, 1, 1
    if info.isUsable == false or info.isPurchasable == false then g, b = 0, 0 end
    if not entry.buyback and stock == 0 then r, g, b = r * 0.5, g * 0.5, b * 0.5 end
    local icon = button.Icon or _G[button:GetName() .. 'IconTexture']
    if icon then icon:SetVertexColor(r, g, b) end
    UpdateCosts(row, sourceIndex, info, entry.buyback, self.iconSize)
    row:Show(); button:Show()
    BindItemTint(self, row, entry.itemID)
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
    if settings.hideUnusable or settings.hideSoldOut or settings.favoritesOnly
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
    settings.favoritesOnly = false
    settings.filterProfessions = false
    settings.filterClasses = false
    local slots = {}
    for _, option in ipairs(ns.VendorFilters.slotOptions) do slots[option.key] = true end
    settings.slots = slots
    if ns.VendorFilters then ns.VendorFilters:CancelClassScans() end
    self:UpdateFilterResetButton()
    if self.active then self:ApplyFilters(false, false, true) end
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

local function PriorityDescription(list, option)
    if option.key == 'prioritizeTrackedReagents'
        and (list.trackedRecipeListUnavailable or (list.trackedRecipeMissing or 0) > 0) then
        return option.description .. ' Some tracked recipe data is unavailable.'
    end
    return option.description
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
            local function addCheckbox(label, setting, description)
                local item = root:CreateCheckbox(label,
                    function() return ns:GetSettings('vendorList')[setting] == true end,
                    function() ToggleSetting(setting) end)
                AddMenuTooltip(item, label, description)
            end
            addCheckbox('Usable items only', 'hideUnusable',
                'Hide items this character cannot use or purchase.')
            addCheckbox('In stock only', 'hideSoldOut',
                'Hide items the vendor is currently sold out of.')
            addCheckbox(FAVORITES_FILTER_LABEL, 'favoritesOnly', FAVORITES_FILTER_DESCRIPTION)
            root:CreateDivider()
            addCheckbox('Hide recipes for other professions', 'filterProfessions',
                'Hide recipes for professions this character has not learned.')
            addCheckbox('Hide class-restricted items', 'filterClasses',
                'Hide items explicitly restricted to other classes, as well as armor and weapons your class cannot use.')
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
            root:CreateDivider()
            root:CreateTitle('Prioritize items')
            for _, option in ipairs(PRIORITY_OPTIONS) do
                addCheckbox(option.label, option.key, PriorityDescription(self, option))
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
            AddLegacyCheckbox(level, FAVORITES_FILTER_LABEL, settings.favoritesOnly,
                function() ToggleSetting('favoritesOnly') end, FAVORITES_FILTER_DESCRIPTION)
            UIDropDownMenu_AddButton({text=' ', isTitle=true, notCheckable=true}, level)
            AddLegacyCheckbox(level, 'Hide recipes for other professions', settings.filterProfessions,
                function() ToggleSetting('filterProfessions') end,
                'Hide recipes for professions this character has not learned.')
            AddLegacyCheckbox(level, 'Hide class-restricted items', settings.filterClasses,
                function() ToggleSetting('filterClasses') end,
                'Hide items explicitly restricted to other classes, as well as armor and weapons your class cannot use.')
            UIDropDownMenu_AddButton({text=SLOTS or 'Slots', hasArrow=true, notCheckable=true,
                value='slots', menuList='slots', tooltipTitle=SLOTS or 'Slots',
                tooltipText='Choose which equipment-slot categories stay visible in the vendor list.',
                tooltipOnButton=true}, level)
            UIDropDownMenu_AddButton({text='Prioritize items', isTitle=true, notCheckable=true}, level)
            for _, option in ipairs(PRIORITY_OPTIONS) do
                local setting = option.key
                AddLegacyCheckbox(level, option.label, settings[setting],
                    function() ToggleSetting(setting) end, PriorityDescription(self, option))
            end
        end)
    end
    return dropdown
end

function VendorList:Render(reorderRequest)
    if not self.active or self.rendering then return end
    if not reorderRequest then self:CancelReorderTransition() end
    local first = math.floor(self.scroll:GetVerticalScroll() / self.rowPitch) + 1
    local visible = math.ceil(self.scroll:GetHeight() / self.rowPitch) + 1
    if self.renderFirst == first and self.renderRevision == self.revision and self.renderVisible == visible then
        local animationEnabled = REORDER_PRESETS[ns:GetSettings('vendorList').reorderAnimation or 'fast'] ~= nil
        local state, captureVisuals
        if animationEnabled then
            if self.builtRenderedState then
                state, captureVisuals = self.builtRenderedState, true
            elseif self.renderedState then
                state = self.renderedState
            else
                state = self:CaptureRenderedState(first, visible)
            end
        end
        if state then
            state.first, state.visible = first, visible
            state.scroll, state.rowPitch = self.scroll:GetVerticalScroll(), self.rowPitch
            state.tab = MerchantFrame and MerchantFrame.selectedTab
            if captureVisuals then CaptureSnapshotVisible(self, state) end
            self.renderedState = state
        end
        self.builtRenderedState = nil
        return
    end
    self.rendering = true
    local rowsByKey = reorderRequest and {} or nil
    for slot = 1, visible do
        local displayIndex = first + slot - 1
        local row = self.rows[slot] or self:CreateRow(slot)
        local entry = self.visibleEntries[displayIndex]
        row:ClearAllPoints()
        row:SetPoint('TOPLEFT', self.child, 'TOPLEFT', 0, -(displayIndex - 1) * self.rowPitch)
        row:SetWidth(self.scroll:GetWidth())
        if entry then
            self:RenderEntry(row, entry, displayIndex)
            if rowsByKey then rowsByKey[entry.key] = row end
        else
            ClearHoveredRow(self, row)
            row.ItemButton.hasItem = nil
            row.Quantity.itemButton = nil
            row.identity, row.displayIndex, row.boundEntry = nil, displayIndex, nil
            row.Quantity:Hide()
            row.QuantityGradient:Hide()
            BindItemTint(self, row, nil)
            row:Hide()
        end
    end
    for slot = visible + 1, #self.rows do
        local row = self.rows[slot]
        ClearHoveredRow(self, row)
        CancelBinding(row.ItemButton)
        BindItemTint(self, row, nil)
        row.displayIndex, row.boundEntry = nil, nil
        row:Hide()
    end
    self.renderFirst, self.renderRevision, self.renderVisible = first, self.revision, visible
    self.rendering = false
    local animationEnabled = REORDER_PRESETS[ns:GetSettings('vendorList').reorderAnimation or 'fast'] ~= nil
    local renderedState = animationEnabled and (self.builtRenderedState or self.renderedState
        or self:CaptureRenderedState(first, visible)) or nil
    if renderedState then
        renderedState.first, renderedState.visible = first, visible
        renderedState.scroll, renderedState.rowPitch = self.scroll:GetVerticalScroll(), self.rowPitch
        renderedState.tab = MerchantFrame and MerchantFrame.selectedTab
        CaptureSnapshotVisible(self, renderedState)
    end
    self.renderedState = renderedState
    self.builtRenderedState = nil
    if reorderRequest then self:StartReorderTransition(reorderRequest, renderedState, rowsByKey) end
end

local function GetSaleItemID(index, info, link)
    if info and info.currencyID then return end
    local itemID
    if link then
        itemID = tonumber(link:match('|Hitem:(%d+)') or link:match('^item:(%d+)'))
    elseif GetMerchantItemID and not (info and info.spellID) then
        itemID = GetMerchantItemID(index)
    end
    if IsItemID(itemID) then return itemID end
end

local function RecordOffer(offers, itemID, index, info)
    local name, stock
    if info then name, stock = info.name, info.numAvailable end
    local inStock
    if stock ~= nil then inStock = stock == -1 or stock > 0 end
    local offer = offers[itemID]
    if not offer then
        offers[itemID] = {name = name, inStock = inStock, merchantIndex = index, entryCount = 1}
        return
    end
    offer.name = offer.name or name
    offer.entryCount = offer.entryCount + 1
    if inStock and not offer.inStock then
        offer.inStock, offer.merchantIndex = true, index
    elseif inStock == nil and not offer.inStock then
        offer.inStock = nil
    end
end

local function CollectInventory(buyback, offersOnly)
    local total = buyback and GetNumBuybackItems() or GetMerchantNumItems()
    local entries, offers, waitingForItems = {}, {}, false
    local settings = ns:GetSettings('vendorList')
    local needsRules = not offersOnly and ns.VendorFilters and (settings.filterClasses or settings.filterProfessions
        or ns.VendorFilters:HasSlotFilter(settings))
    local known = zTweaksDB.knownVendorItems
    if not buyback and type(known) ~= 'table' then
        known = {}
        zTweaksDB.knownVendorItems = known
    end
    for index = 1, total do
        local info, link, itemID
        if buyback then
            local name, texture, price, quantity, stock, usable, bound = GetBuybackItemInfo(index)
            if name then info = {name = name, texture = texture, price = price, stackCount = quantity,
                numAvailable = stock, isUsable = usable, isPurchasable = true, isBound = bound} end
            link = GetBuybackItemLink(index)
        else
            info = C_MerchantFrame.GetItemInfo(index)
            link = GetMerchantItemLink(index)
            itemID = GetSaleItemID(index, info, link)
            if itemID then
                known[itemID] = true
                RecordOffer(offers, itemID, index, info)
                if not (info and info.name) then waitingForItems = true end
            elseif not link and not (info and (info.currencyID or info.spellID)) then
                waitingForItems = true
            end
        end
        if not offersOnly and info and info.name then
            local name, texture, stock = info.name, info.texture, info.numAvailable
            if info.currencyID and CurrencyContainerUtil then
                name, texture, stock = CurrencyContainerUtil.GetCurrencyContainerInfo(info.currencyID, stock, name, texture, nil)
            end
            local entry = {index = index, info = info, link = link, buyback = buyback, itemID = itemID}
            if needsRules then entry.rules = ns.VendorFilters:GetRules(link) end
            info.name, info.texture, info.numAvailable = name, texture, stock
            entry.searchText = tostring(name):lower()
            entry.key = (buyback and 'buyback:' or 'vendor:') .. index .. ':' .. (link or name)
            entries[#entries + 1] = entry
        end
    end
    return entries, offers, waitingForItems
end

function VendorList:CollectEntries(rebuild)
    local buyback = MerchantFrame.selectedTab == 2
    if not buyback then
        self.entries, currentVendorItems, self.waitingForVendorItemData = CollectInventory(false)
    else
        self.entries = CollectInventory(true)
        if rebuild or not currentVendorItems then
            local _
            _, currentVendorItems, self.waitingForVendorItemData = CollectInventory(false, true)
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
        ClearHoveredRow(self)
        scroll:SetVerticalScroll(offset)
        if self.internalScrollUpdate then return end
        if scrollbar and scrollbar.zTweaksUpdateEndStates then scrollbar.zTweaksUpdateEndStates(offset) end
        self:Render()
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript('OnMouseWheel', function(_, delta)
        ClearHoveredRow(self)
        local maxScroll = math.max(0, self.count * self.rowPitch - scroll:GetHeight())
        local value = math.max(0, math.min(maxScroll, scroll:GetVerticalScroll() - delta * self.rowPitch * 2))
        local bar = scroll.ScrollBar or _G[scroll:GetName() .. 'ScrollBar']
        if bar then bar:SetValue(value) end
        scroll:SetVerticalScroll(value)
        if bar and bar.zTweaksUpdateEndStates then bar.zTweaksUpdateEndStates(value) end
        self:Render()
    end)
    scroll:HookScript('OnLeave', function()
        if not scroll:IsMouseOver() then ClearHoveredRow(self) end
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

function VendorList:QueueRefresh(rebuild, pricesOnly)
    if not self.active then return end
    self.pendingRebuild = self.pendingRebuild or rebuild
    self.pendingRefilter = self.pendingRefilter or not pricesOnly
    if self.pending then return end
    local ticket = {}
    self.pending = ticket
    C_Timer.After(0, function()
        if self.pending ~= ticket then return end
        local shouldRebuild, shouldRefilter = self.pendingRebuild, self.pendingRefilter
        self.pending, self.pendingRebuild, self.pendingRefilter = nil, nil, nil
        self:Refresh(shouldRebuild, shouldRefilter)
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
    ClearHoveredRow(self)
    self:CancelReorderTransition()
    local wasActive = self.active
    self.active, self.pending, self.pendingRebuild, self.pendingRefilter = false, nil, nil, nil
    currentVendorItems, self.waitingForVendorItemData = nil, false
    for _, event in ipairs(updateEvents) do self.events:UnregisterEvent(event) end
    if ns.VendorFilters then ns.VendorFilters:CancelClassScans() end
    if self.scroll then self.scroll:Hide() end
    if self.searchBox then self.searchBox:Hide() end
    if self.filterDropdown then self.filterDropdown:Hide() end
    if self.filterResetButton then self.filterResetButton:Hide() end
    for _, row in ipairs(self.rows) do
        CancelBinding(row.ItemButton)
        BindItemTint(self, row, nil)
    end
    self.cacheTab, self.lastTab, self.renderRevision = nil, nil, nil
    self.renderedState, self.builtRenderedState, self.priorityByKey = nil, nil, nil
    if wasActive then
        self:RestoreGrid()
        NotifyVendorUpdate('closed')
    end
end

function VendorList:Refresh(rebuild, refilter)
    self:CancelReorderTransition()
    if not MerchantFrame:IsShown() or not ns:GetSettings('vendorList').enabled then
        local wasActive = self.active
        self:Stop()
        if wasActive and MerchantFrame:IsShown() then MerchantFrame_Update() end
        return
    end
    if not self.scroll then self:CreateList() end
    if not self.active then
        self:RefreshSelectedRecipe()
        self:RefreshTrackedRecipes()
        self.active = true
        for _, event in ipairs(updateEvents) do self.events:RegisterEvent(event) end
        self.searchBox:Show(); self.filterDropdown:Show()
        self:UpdateFilterResetButton()
    elseif rebuild and (self.trackedRecipeMissing > 0 or self.trackedRecipeListUnavailable) then
        self:RefreshTrackedRecipes()
    end
    local tabChanged = self.cacheTab ~= MerchantFrame.selectedTab
    if tabChanged and ns.VendorFilters then ns.VendorFilters:CancelClassScans() end
    if (rebuild or tabChanged) and MerchantFrame.selectedTab ~= 2
        and ns:GetSettings('vendorList').filterClasses and ns.VendorFilters then
        ns.VendorFilters:RetryUnavailableClassScans()
    end
    if rebuild or tabChanged then self:CollectEntries(rebuild) end
    local reset = self.lastTab ~= MerchantFrame.selectedTab
    if reset then
        local bottom = MerchantFrame.selectedTab == 2 and BUYBACK_LIST_BOTTOM or MERCHANT_LIST_BOTTOM
        self.scroll:SetPoint('BOTTOMRIGHT', MerchantFrame, 'BOTTOMRIGHT', -27, bottom)
    end
    self.lastTab = MerchantFrame.selectedTab
    self.revision = (self.revision or 0) + 1
    if rebuild or tabChanged or refilter ~= false then self:BuildVisibleEntries() end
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
    if rebuild or tabChanged then NotifyVendorUpdate('inventory') end
end

function VendorList:OnSettingsChanged(setting)
    if setting == 'tooltipAnchorPoint' or setting == 'tooltipRelativePoint' then return end
    if setting == 'quantityHighlightColor' or setting == 'quantityHighlightOpacity' then
        local settings = ns:GetSettings('vendorList')
        for _, row in ipairs(self.rows) do ApplyQuantityGlowColor(row.QuantityGradient, settings) end
        for _, proxy in ipairs(self.reorderProxies or {}) do
            ApplyQuantityGlowColor(proxy.QuantityGradient, settings)
        end
        return
    end
    local statusStyle = setting:match('^(%a+)HighlightColor$') or setting:match('^(%a+)HighlightOpacity$')
    if ROW_STATUS_STYLES[statusStyle] then
        for _, row in ipairs(self.rows) do
            if row.statusStyle == statusStyle then ApplyRowStatusStyle(row, statusStyle) end
        end
        for _, proxy in ipairs(self.reorderProxies or {}) do
            if proxy.statusStyle == statusStyle then ApplyRowStatusStyle(proxy, statusStyle) end
        end
        return
    end
    if setting == 'favoriteHighlightColor' or setting == 'favoriteHighlightOpacity'
        or setting == 'reagentHighlightColor' or setting == 'reagentHighlightOpacity' then
        self:RefreshItemHighlights()
        return
    end
    self:UpdateFilterResetButton()
    if setting == 'enabled' then
        local wasActive = self.active
        self:Refresh(true)
        if not wasActive and not self.active then NotifyVendorUpdate('availability') end
    elseif setting == 'rowHeight' then
        self:SetRowHeight(ns:GetSettings('vendorList').rowHeight)
    elseif setting == 'reorderAnimation' then
        self:CancelReorderTransition()
        if self.active then
            local animationEnabled = REORDER_PRESETS[ns:GetSettings('vendorList').reorderAnimation or 'fast'] ~= nil
            if animationEnabled then self:ApplyFilters(false)
            else self.renderedState, self.builtRenderedState, self.priorityByKey = nil, nil, nil end
        end
    elseif setting == 'prioritizeFavorites' or setting == 'prioritizeTrackedReagents'
        or setting == 'prioritizeSelectedReagents' then
        if self.active then self:ApplyFilters(false, true) end
    elseif self.active and FILTER_SETTINGS[setting] then
        local classFilterEnabled = setting == 'filterClasses'
            and ns:GetSettings('vendorList').filterClasses == true
        if setting == 'filterClasses' and not classFilterEnabled and ns.VendorFilters then
            ns.VendorFilters:CancelClassScans()
        end
        self:ApplyFilters(false, false, true, classFilterEnabled)
    elseif self.active then
        self:ApplyFilters(true)
    end
end

function VendorList:Initialize()
    local settings = ns:GetSettings('vendorList')
    self:SetRowHeight(settings.rowHeight or 24)
    if not MerchantFrame or not MerchantFrame_Update or not C_MerchantFrame or not C_MerchantFrame.GetItemInfo then return false end
    self.events = CreateFrame('Frame')
    self.events:RegisterEvent('MERCHANT_SHOW')
    self.events:RegisterEvent('MERCHANT_CLOSED')
    self.events:RegisterEvent('ADDON_LOADED')
    local professionEventSet = {}
    for _, event in ipairs(professionEvents) do
        professionEventSet[event] = true
        pcall(self.events.RegisterEvent, self.events, event)
    end
    pcall(self.events.RegisterEvent, self.events, 'TRACKED_RECIPE_UPDATE')
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback('zTweaks.Crafting.SelectedRecipeChanged',
            function() self:QueueRecipeRefresh(false) end, self)
    end
    WatchCraftProfit()
    self.events:SetScript('OnEvent', function(_, event, arg1, arg2)
        if event == 'ADDON_LOADED' then
            if arg1 == 'CraftProfit' then WatchCraftProfit() end
            if arg1 == 'CraftProfit' or arg1 == 'Auctionator' then QueueProviderUpdate() end
        elseif event == 'TRACKED_RECIPE_UPDATE' then
            if self.trackedRecipeCache and IsItemID(arg1) then
                self.trackedRecipeCache[arg1], self.trackedRecipeCache[-arg1] = nil, nil
            end
            self:QueueRecipeRefresh(true)
        elseif professionEventSet[event] then
            local retryTracked = self.trackedRecipeCache == nil or self.trackedRecipeMissing > 0
                or self.trackedRecipeListUnavailable
            self:QueueRecipeRefresh(retryTracked)
        elseif event == 'MERCHANT_CLOSED' then self:Stop()
        elseif event == 'MERCHANT_SHOW' then
            if ns.VendorFilters then ns.VendorFilters:CancelClassScans() end
            if self.searchBox then self.searchBox:SetText('') end
            self:Refresh(true)
        elseif event == 'GET_ITEM_INFO_RECEIVED' then
            if arg2 ~= false and ns.VendorFilters then ns.VendorFilters:RetryClassScanForItem(arg1) end
            self:QueueRefresh(self.waitingForVendorItemData, false)
        else self:QueueRefresh(event == 'MERCHANT_UPDATE' or event == 'MERCHANT_FILTER_ITEM_UPDATE',
            event == 'PLAYER_MONEY') end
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
