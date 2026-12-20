local _, ns = ...
local unpack = unpack or table.unpack

local Crafting = {
    rows = setmetatable({}, {__mode = 'k'}),
    rowsByItemID = {},
    itemVisuals = {},
    recipeOutputs = {},
    requestedItemIDs = {},
    pendingItemIDs = {},
    itemDataAttempts = {},
    recipeWarmupGeneration = 0,
    recipesByOutput = {},
    indexedOutputs = {},
    professionRecipeIDs = {},
    reagentTabs = {},
    vendorReagentButtons = {},
    vendorReagentHooks = setmetatable({}, {__mode = 'k'}),
    shortcutMaterials = {},
    recipeTrail = {},
}
ns:RegisterModule('crafting', Crafting, {
    enabled = true,
    squareQualityBorder = false,
    vendorReagentIndicators = true,
})

local function IsEnabled()
    return ns:GetSettings('crafting').enabled == true
end

local function SafeCall(fn, ...)
    if type(fn) ~= 'function' then return end
    local ok, a, b, c, d, e, f, g, h, i = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g, h, i end
end

local function GetDifficultyColor(info)
    if info.disabled or info.learned ~= true or info.canSkillUp == false then
        return DISABLED_FONT_COLOR
    end
    local difficulty = Enum and Enum.TradeskillRelativeDifficulty
    if not difficulty then return end
    local value = info.relativeDifficulty
    if value == difficulty.Optimal then return DIFFICULT_DIFFICULTY_COLOR end
    if value == difficulty.Medium then return FAIR_DIFFICULTY_COLOR end
    if value == difficulty.Easy then return EASY_DIFFICULTY_COLOR end
    if difficulty.Trivial ~= nil and value == difficulty.Trivial then return DISABLED_FONT_COLOR end
end

local function SetRecipeTextColor(row, color)
    if not color then return end
    if row.SetLabelFontColors then
        row:SetLabelFontColors(color)
        return
    end
    if not color.GetRGB then return end
    local r, g, b = color:GetRGB()
    if row.Label and row.Label.SetTextColor then row.Label:SetTextColor(r, g, b) end
    if row.Count and row.Count.SetTextColor then row.Count:SetTextColor(r, g, b) end
end

local function GetOutputItemID(output)
    if not output then return end
    local itemID = tonumber(output.itemID or output.itemId)
    local link = output.hyperlink or output.itemLink or output.link
    if not itemID and type(link) == 'string' then itemID = tonumber(link:match('item:(%d+)')) end
    return itemID, link
end

local function GetItemQualityColor(quality)
    local color = quality ~= nil and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if not color then return .42, .42, .42 end
    if type(color.r) == 'number' and type(color.g) == 'number' and type(color.b) == 'number' then
        return color.r, color.g, color.b
    end
    if color.GetRGB then return color:GetRGB() end
    return .42, .42, .42
end

local function GetOutputVisualData(output)
    local itemID, link = GetOutputItemID(output)
    local icon = output and (output.icon or output.iconFileID or output.iconID or output.texture)
    local quality
    local cached = itemID and Crafting.itemVisuals[itemID]
    if cached then
        link, icon, quality = link or cached.link, icon or cached.icon, quality or cached.quality
    end
    if itemID and C_Item then
        quality = quality or SafeCall(C_Item.GetItemQualityByID, itemID)
        link = link or SafeCall(C_Item.GetItemLinkByID, itemID)
        icon = icon or SafeCall(C_Item.GetItemIconByID, itemID)
        if not quality or not link or not icon then
            local _, infoLink, infoQuality, _, _, _, _, _, _, infoIcon = SafeCall(C_Item.GetItemInfo, link or itemID)
            link, quality, icon = link or infoLink, quality or infoQuality, icon or infoIcon
        end
        -- Instant item data can include the icon before full item details have
        -- loaded. This is also the fallback used by the EllesmereTweaks copy.
        if not icon and C_Item.GetItemInfoInstant then
            local _, _, _, _, instantIcon = SafeCall(C_Item.GetItemInfoInstant, itemID)
            icon = instantIcon
        end
        if itemID and (not quality or not icon or not link) then Crafting:RequestItemData(itemID) end
    end
    if type(icon) ~= 'number' and type(icon) ~= 'string' then icon = nil end
    if itemID then Crafting.itemVisuals[itemID] = {link = link, icon = icon, quality = quality} end
    return itemID, type(link) == 'string' and link or nil, icon, quality
end

local function GetRecipeOutput(recipeInfo)
    local recipeID = recipeInfo and tonumber(recipeInfo.recipeID)
    if not (recipeID and C_TradeSkillUI and C_TradeSkillUI.GetRecipeOutputItemData) then return end
    if Crafting.recipeOutputs[recipeID] then return Crafting.recipeOutputs[recipeID] end
    local output = SafeCall(C_TradeSkillUI.GetRecipeOutputItemData, recipeID, {})
    -- Blizzard can return an empty result while the profession list is still
    -- populating. Keep any output without a resolved icon retryable so row
    -- Init can pick up completed data, as the EllesmereTweaks implementation does.
    if type(output) == 'table' then
        local _, _, icon = GetOutputVisualData(output)
        if type(icon) == 'number' or type(icon) == 'string' then
            Crafting.recipeOutputs[recipeID] = output
        end
    end
    return output
end

local function MakeEdge(host, points, width, height, r, g, b)
    local edge = host:CreateTexture(nil, 'OVERLAY')
    edge:SetColorTexture(r, g, b, 1)
    for _, point in ipairs(points) do edge:SetPoint(unpack(point)) end
    if width then edge:SetWidth(width) end
    if height then edge:SetHeight(height) end
    return edge
end

function Crafting:EnsureOutputHost(row)
    local skillUps = row.SkillUps
    if not skillUps then return end
    local host = row._ztCraftOutputHost
    if not host then
        host = CreateFrame('Frame', nil, skillUps)
        host:SetSize(18, 18)
        host:SetPoint('CENTER', skillUps, 'CENTER', 0, 0)
        if host.SetFrameLevel and skillUps.GetFrameLevel then
            host:SetFrameLevel(skillUps:GetFrameLevel() + 1)
        end
        local image = host:CreateTexture(nil, 'ARTWORK')
        image:SetAllPoints(host)
        row._ztCraftOutputHost = host
        row._ztCraftOutputTexture = image
    end
    return host, row._ztCraftOutputTexture
end

function Crafting:ShowQualityBorder(row, quality)
    local host = self:EnsureOutputHost(row)
    if not host then return end
    local r, g, b = GetItemQualityColor(quality)

    local nativeBorder = row._ztCraftNativeQualityBorder
    if not nativeBorder then
        nativeBorder = host:CreateTexture(nil, 'OVERLAY')
        nativeBorder:SetTexture('Interface\\Common\\WhiteIconFrame')
        nativeBorder:SetSize(18, 18)
        nativeBorder:SetPoint('CENTER', host, 'CENTER', 0, 0)
        row._ztCraftNativeQualityBorder = nativeBorder
    end
    nativeBorder:SetVertexColor(r, g, b, 1)

    local border = row._ztCraftQualityBorder
    if not border then
        border = {}
        border.edgeTop = MakeEdge(host, {
            {'TOPLEFT', host, 'TOPLEFT', -1, 1}, {'TOPRIGHT', host, 'TOPRIGHT', 1, 1}}, nil, 1, r, g, b)
        border.edgeBottom = MakeEdge(host, {
            {'BOTTOMLEFT', host, 'BOTTOMLEFT', -1, -1}, {'BOTTOMRIGHT', host, 'BOTTOMRIGHT', 1, -1}}, nil, 1, r, g, b)
        border.edgeLeft = MakeEdge(host, {
            {'TOPLEFT', host, 'TOPLEFT', -1, 1}, {'BOTTOMLEFT', host, 'BOTTOMLEFT', -1, -1}}, 1, nil, r, g, b)
        border.edgeRight = MakeEdge(host, {
            {'TOPRIGHT', host, 'TOPRIGHT', 1, 1}, {'BOTTOMRIGHT', host, 'BOTTOMRIGHT', 1, -1}}, 1, nil, r, g, b)
        row._ztCraftQualityBorder = border
    else
        for _, edge in pairs(border) do edge:SetColorTexture(r, g, b, 1) end
    end

    local useSquare = ns:GetSettings('crafting').squareQualityBorder == true
    nativeBorder:SetShown(not useSquare)
    for _, edge in pairs(border) do edge:SetShown(useSquare) end
end

function Crafting:EnsureTooltipOverlay(row)
    local host = row._ztCraftOutputHost
    if not host then return end
    local overlay = row._ztCraftTooltipOverlay
    if not overlay then
        overlay = CreateFrame('Button', nil, host)
        overlay:SetAllPoints(host)
        overlay:EnableMouse(false)
        overlay:RegisterForClicks('AnyUp')
        if overlay.SetFrameLevel and host.GetFrameLevel then
            overlay:SetFrameLevel(host:GetFrameLevel() + 1)
        end
        overlay:SetScript('OnEnter', function()
            local record = self.rows[row]
            if not (record and record.link and GameTooltip) then return end
            GameTooltip:SetOwner(overlay, 'ANCHOR_RIGHT')
            GameTooltip:SetHyperlink(record.link)
            GameTooltip:Show()
        end)
        overlay:SetScript('OnLeave', function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        overlay:SetScript('OnClick', function(_, button, down)
            local click = row.GetScript and row:GetScript('OnClick')
            if click then click(row, button, down) end
        end)
        row._ztCraftTooltipOverlay = overlay
    end
    return overlay
end

function Crafting:TrackItemRow(itemID, row)
    if not itemID then return end
    local rows = self.rowsByItemID[itemID]
    if not rows then
        rows = setmetatable({}, {__mode = 'k'})
        self.rowsByItemID[itemID] = rows
    end
    rows[row] = true
end

function Crafting:UntrackRow(row, record)
    record = record or self.rows[row]
    if not (record and record.itemID) then return end
    local rows = self.rowsByItemID[record.itemID]
    if rows then
        rows[row] = nil
        if not next(rows) then self.rowsByItemID[record.itemID] = nil end
    end
end

function Crafting:RequestItemData(itemID)
    if not itemID or self.requestedItemIDs[itemID] or not (C_Item and C_Item.RequestLoadItemDataByID) then return end
    self.itemDataAttempts[itemID] = (self.itemDataAttempts[itemID] or 0) + 1
    self.requestedItemIDs[itemID], self.pendingItemIDs[itemID] = true, true
    if self.events then self.events:RegisterEvent('ITEM_DATA_LOAD_RESULT') end
    C_Item.RequestLoadItemDataByID(itemID)
end

local MAX_ITEM_DATA_ATTEMPTS = 3

function Crafting:RetryItemData(itemID)
    if not (itemID and C_Timer and C_Timer.After) then return end
    if (self.itemDataAttempts[itemID] or 0) >= MAX_ITEM_DATA_ATTEMPTS then return end
    C_Timer.After(0.25, function()
        if not IsEnabled() or self.requestedItemIDs[itemID] then return end
        local cached = self.itemVisuals[itemID]
        if cached and cached.icon then return end
        self:RequestItemData(itemID)
    end)
end

function Crafting:CacheLoadedItemVisuals(itemID)
    if not (itemID and C_Item) then return end
    local link = SafeCall(C_Item.GetItemLinkByID, itemID)
    local icon = SafeCall(C_Item.GetItemIconByID, itemID)
    local quality = SafeCall(C_Item.GetItemQualityByID, itemID)
    if not link or not icon or not quality then
        local _, infoLink, infoQuality, _, _, _, _, _, _, infoIcon = SafeCall(C_Item.GetItemInfo, link or itemID)
        link, quality, icon = link or infoLink, quality or infoQuality, icon or infoIcon
    end
    if not icon and C_Item.GetItemInfoInstant then
        local _, _, _, _, instantIcon = SafeCall(C_Item.GetItemInfoInstant, itemID)
        icon = instantIcon
    end
    self.itemVisuals[itemID] = {link = link, icon = icon, quality = quality}
end

local RECIPE_WARMUP_BATCH_SIZE = 24

local function CreateRecipeBackButton(parent, onClick)
    local button = CreateFrame('Button', nil, parent)
    button:SetSize(22, 22)
    button:SetFrameLevel(parent:GetFrameLevel() + 5)
    local hoverMask = button:CreateMaskTexture(nil, 'ARTWORK')
    hoverMask:SetSize(26, 26)
    hoverMask:SetPoint('CENTER')
    hoverMask:SetAtlas('uitools-window-background-shadow')
    local hoverGlow = button:CreateTexture(nil, 'ARTWORK', nil, -1)
    hoverGlow:SetSize(26, 26)
    hoverGlow:SetPoint('CENTER')
    hoverGlow:SetColorTexture(1, 1, 1, 1)
    hoverGlow:AddMaskTexture(hoverMask)
    hoverGlow:SetVertexColor(1, .72, .12, .9)
    hoverGlow:Hide()
    local icon = button:CreateTexture(nil, 'ARTWORK')
    icon:SetSize(18, 22)
    icon:SetPoint('CENTER', button, 'CENTER', -1, 0)
    icon:SetAtlas('poi-traveldirections-arrow2')
    button:SetScript('OnClick', onClick)
    button:SetScript('OnEnter', function(self)
        hoverGlow:Show()
        if not self.recipeName then return end
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:SetText('Back to ' .. self.recipeName)
        GameTooltip:Show()
    end)
    button:SetScript('OnLeave', function()
        hoverGlow:Hide()
        GameTooltip_Hide()
    end)
    button:SetScript('OnHide', function()
        hoverGlow:Hide()
    end)
    button:Hide()
    return button
end

-- Size and position relative to the native reagent button.
local TAB_HEIGHT_RATIO = .80
local TAB_EXPOSED_WIDTH_RATIO = .26
local TAB_OVERLAP_RATIO = .035
local TAB_Y_OFFSET = 0
local TAB_PANEL_INSET = 3
local TAB_MIN_WIDTH = 5
local TAB_ICON_SIZE_RATIO = .95
local TAB_ICON_LEFT_INSET = 1
local TAB_ICON_Y_OFFSET = 0
local TAB_ICON_IDLE_ALPHA = .70
local TAB_ICON_PRESSED_BRIGHTNESS = .82
local TAB_PULSE_COUNT = 2
local TAB_HIGHLIGHT_X_OFFSET = -2
local TAB_HIGHLIGHT_VERTICAL_OUTSET = 1
local TAB_PULSE_DELAY = 2
local TAB_PULSE_SECONDS = .7
local TAB_PULSE_MIN_ALPHA = 0
local TAB_PULSE_MAX_ALPHA = .80

local TAB_ATLASES = {'common-internaltab', 'common-internaltab-hover', 'common-internaltab-selected'}
local VENDOR_BAG_ACTIVE_ATLAS = 'Crosshair_buy_48'
local VENDOR_BAG_INACTIVE_ATLAS = 'Crosshair_unablebuy_48'
local VENDOR_BAG_SIZE = 20
local VENDOR_BAG_ICON_SIZE = 19
local VENDOR_BAG_OFFSET_X, VENDOR_BAG_OFFSET_Y = 6, 6
local VENDOR_BAG_GLOW_ATLAS = 'services-ring-large-glowspin'
local VENDOR_BAG_GLOW_SIZE = 36
local VENDOR_BAG_GLOW_ALPHA = .85
local VENDOR_BAG_GLOW_ROTATION_DURATION = 10
local VENDOR_UPDATED_EVENT = 'zTweaks.VendorList.Updated'
-- Common classic vendor supplies. Prefer other required ingredients when present.
local VENDOR_REAGENTS = {
    [2320] = true, [2321] = true, [4291] = true, [8343] = true, [14341] = true, -- Thread
    [4289] = true, -- Salt
    [3371] = true, [3372] = true, [8925] = true, [18256] = true, -- Vials
}

local function SetTabAtlas(texture, atlas, fraction)
    texture:SetAtlas(atlas)
    local left, top, _, bottom, right = texture:GetTexCoord()
    local exposedBottom = top + (bottom - top) * fraction
    -- Rotate clockwise, then crop only at the open edge facing the reagent.
    texture:SetTexCoord(left, top, right, top, left, exposedBottom, right, exposedBottom)
end

function Crafting:GetShortcutMaterials(recipeID)
    local cached = self.shortcutMaterials[recipeID]
    if cached then return cached end
    local schematic = SafeCall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
    if not (schematic and schematic.reagentSlotSchematics) then return end
    local basic = Enum.CraftingReagentType.Basic
    local materials = {required = {}, complete = true}
    local fallback
    for _, slot in ipairs(schematic.reagentSlotSchematics) do
        local required = slot.required or (slot.required == nil and slot.reagentType == basic)
        if required and (slot.quantityRequired or 0) > 0 then
            local choices = slot.reagents or {}
            local first = choices[1]
            if #choices == 1 and first.itemID then
                materials.required[#materials.required + 1] = {itemID = first.itemID, count = slot.quantityRequired}
            else
                materials.complete = false
            end
            if slot.reagentType == basic then
                for _, reagent in ipairs(choices) do
                    local itemID = reagent.itemID
                    if itemID and itemID > 0 then
                        fallback = fallback or itemID
                        if not VENDOR_REAGENTS[itemID] then materials.iconItemID = materials.iconItemID or itemID end
                    end
                end
            end
        end
    end
    materials.iconItemID = materials.iconItemID or fallback
    self.shortcutMaterials[recipeID] = materials
    return materials
end

local function CreateRecipeGlow(form)
    -- All gold textures share the opacity of this frame and the same animation.
    local glow = CreateFrame('Frame', nil, form)
    glow:SetAllPoints(form)
    glow:EnableMouse(false)
    glow:Hide()

    local pulse = glow:CreateAnimationGroup()
    pulse:SetLooping('REPEAT')
    local function AddFade(order, from, to, duration)
        local alpha = pulse:CreateAnimation('Alpha')
        alpha:SetOrder(order)
        alpha:SetFromAlpha(from)
        alpha:SetToAlpha(to)
        alpha:SetDuration(duration)
        alpha:SetSmoothing('IN_OUT')
    end
    AddFade(1, 0, 0, TAB_PULSE_DELAY)
    for index = 1, TAB_PULSE_COUNT * 2 do
        local rising = index % 2 == 1
        AddFade(index + 1, rising and TAB_PULSE_MIN_ALPHA or TAB_PULSE_MAX_ALPHA,
            rising and TAB_PULSE_MAX_ALPHA or TAB_PULSE_MIN_ALPHA, TAB_PULSE_SECONDS)
    end
    glow.pulse = pulse
    return glow
end

local function RefreshRecipeGlow()
    local glow = Crafting.recipeGlow
    if not glow then return end
    local hovered = glow.hoveredTab
    local highestLevel
    for _, tab in pairs(Crafting.reagentTabs) do
        local visible = tab.recipeID ~= nil and tab:IsVisible()
        tab.attention:SetShown(visible and not hovered)
        if visible then highestLevel = math.max(highestLevel or 0, tab:GetFrameLevel()) end
    end
    if not highestLevel or TAB_PULSE_COUNT <= 0 then
        glow.pulse:Stop()
        glow:Hide()
        return
    end
    glow:SetFrameLevel(highestLevel + 1)
    glow:Show()
    if hovered then
        if glow.pulse:IsPlaying() then glow.pulse:Stop() end
    elseif not glow.pulse:IsPlaying() then
        glow.pulse:Play()
    end
end

local function HideTabTooltip(tab)
    if GameTooltip:IsOwned(tab) then GameTooltip:Hide() end
end

local function ShowTabTooltip(tab)
    if not tab.recipeName then return end
    GameTooltip:SetOwner(tab, 'ANCHOR_LEFT')
    GameTooltip:SetText(tab.recipeName)
    local profession = tab.profession
    if profession then GameTooltip:AddLine(profession, 1, 1, 1) end

    local materials = tab.materials
    if materials and materials.complete and #materials.required > 0 and C_Item then
        local lines = {}
        for _, material in ipairs(materials.required) do
            local name = SafeCall(C_Item.GetItemNameByID, material.itemID)
                or SafeCall(C_Item.GetItemInfo, material.itemID)
            if name then
                lines[#lines + 1] = ('%dx %s'):format(material.count, name)
            elseif (Crafting.itemDataAttempts[material.itemID] or 0) < MAX_ITEM_DATA_ATTEMPTS then
                Crafting:RequestItemData(material.itemID)
            end
        end
        if #lines == #materials.required then
            GameTooltip:AddLine(' ')
            GameTooltip:AddLine(REQUIRES_LABEL or 'Requires:', 1, .82, 0)
            for _, line in ipairs(lines) do GameTooltip:AddLine(line, 1, 1, 1) end
        end
    end
    GameTooltip:AddLine(' ')
    GameTooltip:AddLine('Click to view the complete recipe', 0, 1, 0)
    GameTooltip:Show()
end

local function ResetTabHover(tab)
    tab.hover:Hide()
    tab.icon:SetAlpha(TAB_ICON_IDLE_ALPHA)
    tab.icon:SetVertexColor(1, 1, 1)
    HideTabTooltip(tab)
end

local function ResetReagentTab(tab)
    tab.attention:Hide()
    ResetTabHover(tab)
    tab.icon:SetTexture(nil)
    tab.recipeID, tab.recipeName, tab.materials, tab.profession = nil, nil, nil, nil
    local glow = Crafting.recipeGlow
    if glow.hoveredTab == tab then
        glow.hoveredTab = nil
        RefreshRecipeGlow()
    end
end

local function CreateReagentTab(reagent, glow)
    local tab = CreateFrame('Button', nil, reagent)
    tab:SetFrameLevel(reagent:GetFrameLevel() + 1)
    tab:SetPoint('RIGHT', reagent, 'LEFT', 0, TAB_Y_OFFSET)
    tab:SetHitRectInsets(1, 0, 2, 2)
    tab:RegisterForClicks('LeftButtonUp')

    tab.background = tab:CreateTexture(nil, 'BACKGROUND')
    tab.icon = tab:CreateTexture(nil, 'ARTWORK')
    tab.hover = tab:CreateTexture(nil, 'OVERLAY')
    tab.attention = glow:CreateTexture(nil, 'OVERLAY')
    tab.attention:SetBlendMode('BLEND')
    tab.layers = {tab.background, tab.hover, tab.attention}
    tab.background:SetAllPoints()
    for _, highlight in ipairs({tab.hover, tab.attention}) do
        highlight:SetPoint('TOPLEFT', tab, 'TOPLEFT', TAB_HIGHLIGHT_X_OFFSET, TAB_HIGHLIGHT_VERTICAL_OUTSET)
        highlight:SetPoint('BOTTOMRIGHT', tab, 'BOTTOMRIGHT', 0, -TAB_HIGHLIGHT_VERTICAL_OUTSET)
    end
    tab.icon:SetPoint('LEFT', tab, 'LEFT', TAB_ICON_LEFT_INSET, TAB_ICON_Y_OFFSET)
    -- The foreground reagent casts a shadow onto the adjoining edge of the tab.
    tab.shadow = tab:CreateTexture(nil, 'ARTWORK', nil, 1)
    tab.shadow:SetColorTexture(1, 1, 1, 1)
    tab.shadow:SetGradient('HORIZONTAL', CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, .38))
    tab.shadow:SetPoint('TOPRIGHT', tab.icon, 'TOPRIGHT')
    tab.shadow:SetPoint('BOTTOMRIGHT', tab.icon, 'BOTTOMRIGHT')

    tab:SetScript('OnEnter', function(self)
        glow.hoveredTab = self
        RefreshRecipeGlow()
        self.hover:Show()
        self.icon:SetAlpha(1)
        ShowTabTooltip(self)
    end)
    tab:SetScript('OnLeave', function(self)
        ResetTabHover(self)
        if glow.hoveredTab == self then
            glow.hoveredTab = nil
            RefreshRecipeGlow()
        end
    end)
    tab:SetScript('OnHide', ResetReagentTab)
    tab:SetScript('OnMouseDown', function(self, button)
        if button == 'LeftButton' then
            self.icon:SetVertexColor(TAB_ICON_PRESSED_BRIGHTNESS, TAB_ICON_PRESSED_BRIGHTNESS, TAB_ICON_PRESSED_BRIGHTNESS)
        end
    end)
    tab:SetScript('OnMouseUp', function(self) self.icon:SetVertexColor(1, 1, 1) end)
    tab:SetScript('OnClick', function(self)
        if not IsModifierKeyDown() then Crafting:NavigateRecipe(self.recipeID, false) end
    end)
    tab:Hide()
    ResetReagentTab(tab)
    return tab
end

local function UpdateTabIcon(tab, requestData)
    local itemID = tab.materials and tab.materials.iconItemID
    local cached = itemID and Crafting.itemVisuals[itemID]
    local icon = cached and cached.icon or (itemID and C_Item and SafeCall(C_Item.GetItemIconByID, itemID))
    if not icon and itemID and C_Item then
        local _, _, _, _, instantIcon = SafeCall(C_Item.GetItemInfoInstant, itemID)
        icon = instantIcon
    end
    tab.icon:SetTexture(icon)
    if requestData and itemID and not icon and (Crafting.itemDataAttempts[itemID] or 0) < MAX_ITEM_DATA_ATTEMPTS then
        Crafting:RequestItemData(itemID)
    end
end

function Crafting:ShowReagentTab(reagent, target, seen)
    local width, height = reagent:GetSize()
    local exposed = width * TAB_EXPOSED_WIDTH_RATIO
    local form = self.recipeForm
    local reagentLeft, formLeft = reagent:GetLeft(), form:GetLeft()
    if reagentLeft and formLeft then
        local scale = reagent:GetEffectiveScale()
        local gap = reagentLeft - formLeft * form:GetEffectiveScale() / scale
        exposed = math.min(exposed, gap - TAB_PANEL_INSET)
    end
    if exposed < TAB_MIN_WIDTH or height <= 0 then return end

    local tab = self.reagentTabs[reagent]
    if not tab then
        for _, atlas in ipairs(TAB_ATLASES) do
            if not (C_Texture and SafeCall(C_Texture.GetAtlasInfo, atlas)) then return end
        end
        self.recipeGlow = self.recipeGlow or CreateRecipeGlow(form)
        tab = CreateReagentTab(reagent, self.recipeGlow)
        self.reagentTabs[reagent] = tab
    end
    local targetChanged = tab.recipeID ~= target.recipeID
    if targetChanged then ResetReagentTab(tab) end

    local tabHeight = height * TAB_HEIGHT_RATIO
    if tab.width ~= width or tab.exposed ~= exposed or tab.height ~= tabHeight then
        tab.width, tab.exposed, tab.height = width, exposed, tabHeight
        tab:SetSize(exposed, tabHeight)
        local fraction = exposed / (width * (TAB_EXPOSED_WIDTH_RATIO + TAB_OVERLAP_RATIO))
        for index, layer in ipairs(tab.layers) do SetTabAtlas(layer, TAB_ATLASES[index], fraction) end
        -- Crop the square icon at the reagent edge instead of squeezing it horizontally.
        local iconSize = tabHeight * TAB_ICON_SIZE_RATIO
        local iconWidth = math.min(iconSize, exposed - TAB_ICON_LEFT_INSET)
        tab.icon:SetSize(iconWidth, iconSize)
        tab.shadow:SetWidth(iconWidth * .60)
        tab.icon:SetTexCoord(0, iconWidth / iconSize, 0, 1)
    end

    tab.recipeID, tab.recipeName = target.recipeID, target.name
    tab.materials = self:GetShortcutMaterials(target.recipeID)
    tab.profession = self.shortcutProfession
    UpdateTabIcon(tab, true)
    tab:Show()
    if targetChanged and tab:IsMouseOver() then
        tab:GetScript('OnEnter')(tab)
    end
    seen[reagent] = true
end

function Crafting:HideRecipeArrows()
    for _, tab in pairs(self.reagentTabs) do tab:Hide() end
    RefreshRecipeGlow()
    if self.recipeBack then self.recipeBack:Hide() end
end

function Crafting:FindReagentRecipe(itemID, currentID)
    local recipes = itemID and self.recipesByOutput[itemID]
    if not recipes then return end
    for _, recipeID in ipairs(recipes) do
        if recipeID ~= currentID and self.professionRecipeIDs[recipeID] then
            local info = SafeCall(C_TradeSkillUI.GetRecipeInfo, recipeID)
            if info and info.learned == true and not info.disabled then return info end
        end
    end
end

local function GetVendorList()
    local vendor = ns.modules.vendorList
    local settings = vendor and ns:GetSettings('vendorList')
    if settings and settings.enabled and vendor.IsKnownVendorItem and vendor.GetCurrentVendorItem
        and vendor.IsMerchantListAvailable and vendor.SearchForItem then
        return vendor
    end
end

local function FindVendorBagAtlases()
    local getAtlas = C_Texture and C_Texture.GetAtlasInfo
    if SafeCall(getAtlas, VENDOR_BAG_ACTIVE_ATLAS) and SafeCall(getAtlas, VENDOR_BAG_INACTIVE_ATLAS) then
        return {active = VENDOR_BAG_ACTIVE_ATLAS, inactive = VENDOR_BAG_INACTIVE_ATLAS}
    end
end

local function ShowVendorBagTooltip(button)
    if not button.itemID then return end
    GameTooltip:SetOwner(button, 'ANCHOR_LEFT')
    local state = button.state
    if state == 'available' then
        GameTooltip:SetText('Available from this vendor')
        GameTooltip:AddLine('Click to find this item in the Vendor List', 0, 1, 0, true)
    elseif state == 'soldOut' or state == 'pending' then
        GameTooltip:SetText('Sold by this vendor')
        GameTooltip:AddLine(state == 'soldOut' and 'Currently out of stock' or 'Checking availability', 1, 1, 1)
    else
        GameTooltip:SetText('Vendor reagent')
        GameTooltip:AddLine('This item can be purchased from vendors.', 1, 1, 1, true)
        GameTooltip:AddLine('Check vendor prices before purchasing from the Auction House.', 1, .82, 0, true)
    end
    GameTooltip:Show()
end

local vendorSearchErrors = {
    filtered = 'The current Vendor List filters hide this item.',
    ['item-data-pending'] = 'The vendor item name is still loading.',
}

local function SearchVendorReagent(button, mouseButton)
    if mouseButton ~= 'LeftButton' or not button:IsVisible() or button.state ~= 'available' then return end
    local vendor = GetVendorList()
    if not vendor or not vendor:IsMerchantListAvailable() then return end
    local offer = vendor:GetCurrentVendorItem(button.itemID)
    if not offer or offer.inStock ~= true then return end
    local ok, reason = vendor:SearchForItem(button.itemID)
    local message = not ok and vendorSearchErrors[reason]
    if message and UIErrorsFrame then UIErrorsFrame:AddMessage(message, 1, .82, 0) end
end

local function ApplyVendorReagentState(button, itemID, state, atlases)
    local active = state == 'available'
    local idle = state == 'known'
    local changed = button.itemID ~= itemID or button.state ~= state
    button.itemID, button.state = itemID, state
    if changed then button.icon:SetAtlas((active or idle) and atlases.active or atlases.inactive, false) end
    button.icon:SetAlpha(1)
    button:EnableMouse(true)
    if button.SetMouseClickEnabled then button:SetMouseClickEnabled(active) end
    button:Show()
    local glowing = active and button.hasGlow and button:IsVisible()
    button.glow:SetShown(glowing)
    if glowing and not button.rotation:IsPlaying() then
        button.rotation:Play()
    elseif not glowing and button.rotation and button.rotation:IsPlaying() then
        button.rotation:Stop()
    end
    if changed and GameTooltip:IsOwned(button) and GameTooltip:IsShown() then ShowVendorBagTooltip(button) end
end

local function CreateVendorReagentButton(anchor)
    local button = CreateFrame('Button', nil, anchor)
    button:SetFrameLevel(anchor:GetFrameLevel() + 1)
    button:SetSize(VENDOR_BAG_SIZE, VENDOR_BAG_SIZE)
    button:SetPoint('TOPRIGHT', anchor, 'TOPRIGHT', VENDOR_BAG_OFFSET_X, VENDOR_BAG_OFFSET_Y)
    button:RegisterForClicks('LeftButtonUp')
    button.icon = button:CreateTexture(nil, 'ARTWORK')
    button.icon:SetSize(VENDOR_BAG_ICON_SIZE, VENDOR_BAG_ICON_SIZE)
    button.icon:SetPoint('CENTER', button, 'CENTER', -1, 1)
    button.glow = button:CreateTexture(nil, 'BACKGROUND')
    button.glow:SetSize(VENDOR_BAG_GLOW_SIZE, VENDOR_BAG_GLOW_SIZE)
    button.glow:SetPoint('CENTER', button, 'CENTER', 0, -2)
    button.glow:SetAlpha(VENDOR_BAG_GLOW_ALPHA)
    button.hasGlow = not not (C_Texture and SafeCall(C_Texture.GetAtlasInfo, VENDOR_BAG_GLOW_ATLAS))
    if button.hasGlow then
        button.glow:SetAtlas(VENDOR_BAG_GLOW_ATLAS, false)
        button.rotation = button.glow:CreateAnimationGroup()
        button.rotation:SetLooping('REPEAT')
        local rotation = button.rotation:CreateAnimation('Rotation')
        rotation:SetOrigin('CENTER', 0, 0)
        rotation:SetDegrees(-360)
        rotation:SetDuration(VENDOR_BAG_GLOW_ROTATION_DURATION)
        rotation:SetSmoothing('NONE')
    end

    button:SetScript('OnEnter', ShowVendorBagTooltip)
    button:SetScript('OnLeave', HideTabTooltip)
    button:SetScript('OnClick', SearchVendorReagent)
    button:SetScript('OnHide', function(self)
        self.itemID, self.state = nil, nil
        self:EnableMouse(false)
        self.icon:SetTexture(nil)
        if self.rotation and self.rotation:IsPlaying() then self.rotation:Stop() end
        self.glow:Hide()
        HideTabTooltip(self)
    end)
    button:Hide()
    return button
end

function Crafting:HideVendorReagents()
    for _, button in pairs(self.vendorReagentButtons) do button:Hide() end
end

function Crafting:QueueVendorReagentRefresh()
    local form = self.recipeForm
    if self.vendorReagentRefreshPending or not (form and form:IsVisible() and IsEnabled()
        and ns:GetSettings('crafting').vendorReagentIndicators and GetVendorList()) then return end
    self.vendorReagentRefreshPending = true
    C_Timer.After(0, function()
        self.vendorReagentRefreshPending = nil
        self:UpdateVendorReagents()
    end)
end

function Crafting:WatchVendorReagentSlot(slot)
    if self.vendorReagentHooks[slot] then return end
    self.vendorReagentHooks[slot] = true
    local anchor = slot.Button
    local function QueueRefresh()
        local button = self.vendorReagentButtons[anchor]
        local reagent = SafeCall(anchor.GetReagent, anchor)
        if button and button.itemID ~= (reagent and reagent.itemID) then button:Hide() end
        self:QueueVendorReagentRefresh()
    end
    for _, method in ipairs({'Init', 'SetReagent', 'Clear'}) do
        if anchor[method] then hooksecurefunc(anchor, method, QueueRefresh) end
    end
    slot:HookScript('OnShow', QueueRefresh)
    slot:HookScript('OnHide', function()
        local button = self.vendorReagentButtons[anchor]
        if button then button:Hide() end
    end)
end

function Crafting:UpdateVendorReagents()
    local form = self.recipeForm
    if not (form and form:IsVisible() and not form.isInspection and not form.forCraftingOrders
        and IsEnabled() and ns:GetSettings('crafting').vendorReagentIndicators) then
        self:HideVendorReagents()
        return
    end
    local vendor = GetVendorList()
    if not vendor then self:HideVendorReagents(); return end
    local info = SafeCall(form.GetRecipeInfo, form)
    if not (info and info.recipeID) then self:HideVendorReagents(); return end

    local slots, seen = {}, {}
    local reagentTypes = Enum and Enum.CraftingReagentType
    for _, key in ipairs({'Basic', 'Modifying', 'Finishing'}) do
        local reagentType = reagentTypes and reagentTypes[key]
        local group = reagentType ~= nil and SafeCall(form.GetSlotsByReagentType, form, reagentType)
        for _, slot in ipairs(group or {}) do
            if slot.Button and slot:IsVisible() and slot.Button:IsVisible() then slots[#slots + 1] = slot end
        end
    end
    local vendorOpen = vendor:IsMerchantListAvailable()
    for _, slot in ipairs(slots) do
        local anchor = slot.Button
        self:WatchVendorReagentSlot(slot)
        local reagent = SafeCall(anchor.GetReagent, anchor)
        local itemID = reagent and reagent.itemID
        if itemID and vendor:IsKnownVendorItem(itemID) then
            if self.vendorBagAtlases == nil then self.vendorBagAtlases = FindVendorBagAtlases() or false end
            if not self.vendorBagAtlases then break end
            local offer = vendorOpen and vendor:GetCurrentVendorItem(itemID)
            local state = 'known'
            if vendorOpen then
                if offer and offer.inStock == true then state = 'available'
                elseif offer and offer.inStock == false then state = 'soldOut'
                elseif offer then state = 'pending'
                end
            end
            local button = self.vendorReagentButtons[anchor]
            if not button then
                button = CreateVendorReagentButton(anchor)
                self.vendorReagentButtons[anchor] = button
            end
            ApplyVendorReagentState(button, itemID, state, self.vendorBagAtlases)
            seen[anchor] = true
        end
    end
    for anchor, button in pairs(self.vendorReagentButtons) do
        if not seen[anchor] then button:Hide() end
    end
end

function Crafting:NavigateRecipe(recipeID, back)
    local form, page = self.recipeForm, self.recipePage
    if not (IsEnabled() and form and form:IsVisible() and recipeID) then return end
    local current = SafeCall(form.GetRecipeInfo, form)
    local target = self.professionRecipeIDs[recipeID] and SafeCall(C_TradeSkillUI.GetRecipeInfo, recipeID)
    if not (current and current.recipeID and target) or current.recipeID == recipeID
        or (not back and target.learned ~= true) then return end
    self.navigatingRecipe = true
    local ok = pcall(page.SelectRecipe, page, target)
    local selected = SafeCall(form.GetRecipeInfo, form)
    if ok and selected and selected.recipeID ~= current.recipeID then
        if back then table.remove(self.recipeTrail)
        else self.recipeTrail[#self.recipeTrail + 1] = current.recipeID end
    end
    self:UpdateRecipeArrows()
    self.navigatingRecipe = false
end

function Crafting:UpdateRecipeArrows()
    local form = self.recipeForm
    if not (IsEnabled() and form and form:IsVisible()) or form.isInspection or form.forCraftingOrders then
        self:HideRecipeArrows()
        self:HideVendorReagents()
        return
    end
    local info = SafeCall(form.GetRecipeInfo, form)
    local recipeID = info and info.recipeID
    if self.selectedRecipeID ~= recipeID then
        if not self.navigatingRecipe then self.recipeTrail = {} end
        self:HideRecipeArrows()
        self.selectedRecipeID = recipeID
        self.shortcutMaterials = {}
        local profession = SafeCall(C_TradeSkillUI.GetBaseProfessionInfo)
        self.shortcutProfession = profession and profession.professionName
    end
    if not recipeID then self:HideVendorReagents(); return end
    if self.recipeBack then self.recipeBack:Hide() end

    local previousID = self.recipeTrail[#self.recipeTrail]
    local previous = previousID and self.professionRecipeIDs[previousID] and SafeCall(C_TradeSkillUI.GetRecipeInfo, previousID)
    if previous then
        if not self.recipeBack then
            self.recipeBack = CreateRecipeBackButton(form, function(button)
                self:NavigateRecipe(button.recipeID, true)
            end)
            self.recipeBack:SetPoint('TOPLEFT', form, 'TOPLEFT', 5, -7)
        end
        self.recipeBack.recipeID, self.recipeBack.recipeName = previousID, previous.name
        self.recipeBack:Show()
    end

    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
    local slots = basic ~= nil and SafeCall(form.GetSlotsByReagentType, form, basic)
    local seen = {}
    for _, slot in ipairs(slots or {}) do
        local anchor = slot.Button
        if anchor and slot:IsVisible() then
            local reagent = SafeCall(anchor.GetReagent, anchor)
            local target = self:FindReagentRecipe(reagent and reagent.itemID, recipeID)
            if target then
                self:ShowReagentTab(anchor, target, seen)
            end
        end
    end
    for reagent, tab in pairs(self.reagentTabs) do
        if not seen[reagent] then tab:Hide() end
    end
    RefreshRecipeGlow()
    self:UpdateVendorReagents()
end

function Crafting:GetSelectedVendorRecipe()
    local form = self.recipeForm
    if not (form and form:IsVisible()) or form.isInspection or form.forCraftingOrders then return end
    local info = SafeCall(form.GetRecipeInfo, form)
    if info then
        local isRecraft = form.isRecraft or info.isRecraft
        return info.recipeID, form.recipeSchematic, isRecraft == true, SafeCall(form.GetCurrentRecipeLevel, form)
    end
end

local function NotifyVendorRecipeChanged()
    if EventRegistry and EventRegistry.TriggerEvent then
        EventRegistry:TriggerEvent('zTweaks.Crafting.SelectedRecipeChanged')
    end
end

function Crafting:InstallRecipeNavigation()
    if self.recipeForm then return end
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local form = page and page.SchematicForm
    if not (form and form.Init and form.GetSlotsByReagentType and page.SelectRecipe and hooksecurefunc) then return end
    self.recipePage, self.recipeForm = page, form

    local function RefreshRecipe()
        self:UpdateRecipeArrows()
        self:QueueVendorReagentRefresh()
        NotifyVendorRecipeChanged()
    end
    hooksecurefunc(form, 'Init', RefreshRecipe)
    form:HookScript('OnShow', RefreshRecipe)
    form:HookScript('OnSizeChanged', function() self:QueueVendorReagentRefresh() end)
    form:HookScript('OnHide', function()
        self:HideRecipeArrows()
        self:HideVendorReagents()
        NotifyVendorRecipeChanged()
    end)
    page:HookScript('OnHide', function()
        self.recipeTrail, self.selectedRecipeID = {}, nil
        self:HideRecipeArrows()
        self:HideVendorReagents()
        NotifyVendorRecipeChanged()
    end)
end

function Crafting:ProcessRecipeWarmup(generation)
    if generation ~= self.recipeWarmupGeneration or not IsEnabled() then return end
    local queue = self.recipeWarmupQueue
    if not queue then return end

    local lastIndex = math.min(self.recipeWarmupCursor + RECIPE_WARMUP_BATCH_SIZE - 1, #queue)
    while self.recipeWarmupCursor <= lastIndex do
        local recipeID = queue[self.recipeWarmupCursor]
        self.recipeWarmupCursor = self.recipeWarmupCursor + 1
        local output = GetRecipeOutput({recipeID = recipeID})
        local itemID = GetOutputItemID(output)
        if itemID and not self.indexedOutputs[recipeID] then
            local recipes = self.recipesByOutput[itemID]
            if not recipes then recipes = {}; self.recipesByOutput[itemID] = recipes end
            recipes[#recipes + 1] = recipeID
            self.indexedOutputs[recipeID] = true
        end
    end

    if self.recipeWarmupCursor <= #queue then
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() self:ProcessRecipeWarmup(generation) end)
        else
            self:ProcessRecipeWarmup(generation)
        end
    else
        self.recipeWarmupQueue, self.recipeWarmupCursor = nil, nil
        self:ApplyVisibleRows()
        self:UpdateRecipeArrows()
    end
end

function Crafting:WarmProfessionRecipes()
    if not (IsEnabled() and C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return end
    self:InstallRecipeNavigation()
    local availableIDs = SafeCall(C_TradeSkillUI.GetAllRecipeIDs)
    if type(availableIDs) ~= 'table' then return end

    local recipeIDs, seen = {}, {}
    for _, value in pairs(availableIDs) do
        local recipeID = tonumber(value)
        if recipeID and recipeID > 0 and not seen[recipeID] then
            seen[recipeID] = true
            recipeIDs[#recipeIDs + 1] = recipeID
        end
    end
    table.sort(recipeIDs)
    self.professionRecipeIDs = seen
    self:UpdateRecipeArrows()

    local queue = {}
    for _, recipeID in ipairs(recipeIDs) do
        local missingOutput = not self.recipeOutputs[recipeID]
        if missingOutput or not self.indexedOutputs[recipeID] then queue[#queue + 1] = recipeID end
    end
    if #queue == 0 then return end

    self.recipeWarmupGeneration = self.recipeWarmupGeneration + 1
    self.recipeWarmupQueue, self.recipeWarmupCursor = queue, 1
    self:ProcessRecipeWarmup(self.recipeWarmupGeneration)
end

function Crafting:CancelRecipeWarmup()
    self.recipeWarmupGeneration = self.recipeWarmupGeneration + 1
    self.recipeWarmupQueue, self.recipeWarmupCursor = nil, nil
end

function Crafting:ApplyOutput(row, record)
    local itemID, link, icon, quality = GetOutputVisualData(record.output)
    if not icon and record.info then icon = record.info.icon end
    if record.itemID ~= itemID then
        self:UntrackRow(row, record)
        record.itemID = itemID
        self:TrackItemRow(itemID, row)
    end
    record.link = link

    local host, image = self:EnsureOutputHost(row)
    if not (host and image and icon) then
        if host then host:Hide() end
        if row.SkillUps.Icon then row.SkillUps.Icon:Show() end
        if row.SkillUps.Text then row.SkillUps.Text:Show() end
        if row._ztCraftTooltipOverlay then row._ztCraftTooltipOverlay:Hide() end
        return
    end
    host:SetSize(18, 18)
    image:SetTexture(icon)
    if image.SetVertexColor then image:SetVertexColor(1, 1, 1, 1) end
    row.SkillUps.Icon:Hide()
    row.SkillUps.Text:Hide()
    row.SkillUps:Show()
    host:Show()
    self:ShowQualityBorder(row, quality)
    local overlay = self:EnsureTooltipOverlay(row)
    overlay:EnableMouse(type(link) == 'string')
    overlay:SetShown(type(link) == 'string')
end

function Crafting:IsCraftingRecipeRow(row)
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local list = page and page.RecipeList
    local scrollBox = list and list.ScrollBox
    if not (scrollBox and row and row.GetElementData) then return false end
    local elementData = row:GetElementData()
    if not elementData then return false end
    if scrollBox.FindFrame then
        local ok, match = pcall(scrollBox.FindFrame, scrollBox, elementData)
        if ok and match then return match == row end
    end
    local parent = row
    while parent do
        if parent == scrollBox or parent == list or parent == scrollBox.ScrollTarget then return true end
        parent = parent.GetParent and parent:GetParent()
    end
    return false
end

function Crafting:ApplyRow(row, node, info, hideCraftableCount)
    if not (row and row.SkillUps and row.Label and info) then return end
    self:UntrackRow(row, self.rows[row])
    local record = {node = node, info = info, hideCount = hideCraftableCount, output = GetRecipeOutput(info)}
    self.rows[row] = record
    SetRecipeTextColor(row, GetDifficultyColor(info))
    self:ApplyOutput(row, record)
end

function Crafting:OnRecipeInit(row, node, hideCraftableCount)
    if not IsEnabled() or not (node and node.GetData) or not self:IsCraftingRecipeRow(row) then return end
    local data = SafeCall(node.GetData, node)
    local info = data and data.recipeInfo
    if not info then return end
    if Professions and Professions.GetHighestLearnedRecipe then
        info = SafeCall(Professions.GetHighestLearnedRecipe, info) or info
    end
    self:ApplyRow(row, node, info, hideCraftableCount)
end

function Crafting:ApplyVisibleRows()
    local frame = ProfessionsFrame
    local list = frame and frame.CraftingPage and frame.CraftingPage.RecipeList
    local scrollBox = list and list.ScrollBox
    if not (frame and frame.IsShown and frame:IsShown() and scrollBox and scrollBox.ForEachFrame) then return end
    scrollBox:ForEachFrame(function(row)
        if not (row and row.GetElementData) then return end
        local elementData = row:GetElementData()
        local data = elementData and elementData.data
        local info = data and data.recipeInfo
        if info and Professions and Professions.GetHighestLearnedRecipe then
            info = SafeCall(Professions.GetHighestLearnedRecipe, info) or info
        end
        if info then self:ApplyRow(row, {GetData = function() return data end}, info, list.hideCraftableCount) end
    end)
end

function Crafting:OnItemDataResult(itemID, success)
    itemID = tonumber(itemID) or itemID
    if not self.pendingItemIDs[itemID] then return end
    self.pendingItemIDs[itemID] = nil
    self.requestedItemIDs[itemID] = nil
    if not next(self.pendingItemIDs) and self.events then self.events:UnregisterEvent('ITEM_DATA_LOAD_RESULT') end
    if not IsEnabled() then return end
    if not success then
        self:RetryItemData(itemID)
        return
    end
    self:CacheLoadedItemVisuals(itemID)
    for _, tab in pairs(self.reagentTabs) do
        if tab:IsVisible() and tab.materials then
            if tab.materials.iconItemID == itemID then UpdateTabIcon(tab) end
            if GameTooltip:IsOwned(tab) then
                for _, material in ipairs(tab.materials.required) do
                    if material.itemID == itemID then
                        ShowTabTooltip(tab)
                        break
                    end
                end
            end
        end
    end
    local cached = self.itemVisuals[itemID]
    if cached and cached.icon then
        self.itemDataAttempts[itemID] = nil
    else
        self:RetryItemData(itemID)
    end
    for row in pairs(self.rowsByItemID[itemID] or {}) do
        local record = self.rows[row]
        if record and record.itemID == itemID then self:ApplyOutput(row, record) end
    end
end

function Crafting:RestoreRows()
    for row, record in pairs(self.rows) do
        if row and record.node and row.Init then pcall(row.Init, row, record.node, record.hideCount) end
        if row._ztCraftOutputHost then row._ztCraftOutputHost:Hide() end
        if row.SkillUps and row.SkillUps.Icon then row.SkillUps.Icon:Show() end
        if row.SkillUps and row.SkillUps.Text then row.SkillUps.Text:Show() end
        if row._ztCraftTooltipOverlay then row._ztCraftTooltipOverlay:Hide() end
        self:UntrackRow(row, record)
        self.rows[row] = nil
    end
    self.rowsByItemID = {}
end

function Crafting:InstallHook()
    if self.hooked then return true end
    local mixin = ProfessionsRecipeListRecipeMixin
    if not (mixin and type(mixin.Init) == 'function' and hooksecurefunc) then return false end
    hooksecurefunc(mixin, 'Init', function(row, node, hideCraftableCount)
        self:OnRecipeInit(row, node, hideCraftableCount)
    end)
    if type(mixin.OnLeave) == 'function' then
        hooksecurefunc(mixin, 'OnLeave', function(row)
            local record = self.rows[row]
            if record then SetRecipeTextColor(row, GetDifficultyColor(record.info)) end
        end)
    end
    self.hooked = true
    return true
end

function Crafting:OnSettingsChanged(setting)
    if setting == 'vendorReagentIndicators' then self:UpdateVendorReagents(); return end
    if IsEnabled() then
        self:InstallHook()
        self:ApplyVisibleRows()
        self:WarmProfessionRecipes()
        self:UpdateVendorReagents()
    else
        self:CancelRecipeWarmup()
        self.recipeTrail, self.selectedRecipeID = {}, nil
        self:HideRecipeArrows()
        self:HideVendorReagents()
        self:RestoreRows()
        if self.events and not next(self.pendingItemIDs) then self.events:UnregisterEvent('ITEM_DATA_LOAD_RESULT') end
    end
end

function Crafting:Initialize()
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback(VENDOR_UPDATED_EVENT, self.UpdateVendorReagents, self)
    end
    self.events = CreateFrame('Frame')
    self.events:SetScript('OnEvent', function(_, event, first, second)
        if event == 'ADDON_LOADED' then
            if not self.hooked and self:InstallHook() and IsEnabled() then
                self:ApplyVisibleRows()
                self:WarmProfessionRecipes()
            end
            if self.hooked then self.events:UnregisterEvent('ADDON_LOADED') end
        elseif event == 'ITEM_DATA_LOAD_RESULT' then
            self:OnItemDataResult(first, second)
        elseif event == 'TRADE_SKILL_SHOW' or event == 'TRADE_SKILL_LIST_UPDATE' then
            self:InstallRecipeNavigation()
            self:WarmProfessionRecipes()
        end
    end)
    self.events:RegisterEvent('ADDON_LOADED')
    self.events:RegisterEvent('TRADE_SKILL_SHOW')
    self.events:RegisterEvent('TRADE_SKILL_LIST_UPDATE')
    self:InstallRecipeNavigation()
    if IsEnabled() then
        self:InstallHook()
        self:ApplyVisibleRows()
        self:WarmProfessionRecipes()
    end
    if self.hooked then self.events:UnregisterEvent('ADDON_LOADED') end
    return true
end

return Crafting
