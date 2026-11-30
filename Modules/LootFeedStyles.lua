local _, ns = ...
local Styles = {}
ns.LootFeedStyles = Styles

Styles.names = {'Style 1 - RPG', 'Style 2 - Blizzard'}
local heights = {42, 38}
local WHITE = 'Interface\\Buttons\\WHITE8X8'
local STATUS = 'Interface\\TargetingFrame\\UI-StatusBar'
local LOOT_TOAST = 'Interface\\LootFrame\\LootToast'
local TOOLTIP_BORDER = 'Interface\\Tooltips\\UI-Tooltip-Border'

function Styles:GetStyle(value)
    value = tonumber(value)
    return heights[value] and value or 1
end

function Styles:GetHeight(value, percent)
    return math.floor(heights[self:GetStyle(value)] * (percent or 100) / 100 + .5)
end

local function LootTexture(parent, layer, left, right, top, bottom)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetTexture(LOOT_TOAST)
    texture:SetTexCoord(left, right, top, bottom)
    return texture
end

-- The same neutral LootToast frame used by zTweaks' roll icon borders.
local function CreateLootBorder(parent, edgeSize, outset)
    edgeSize, outset = edgeSize or 8, outset or 0
    local u = {1 / 1024, 13 / 1024, 275 / 1024, 287 / 1024}
    local v = {112 / 256, 124 / 256, 176 / 256, 188 / 256}
    local border = {}
    for row = 1, 3 do
        for col = 1, 3 do
            if row ~= 2 or col ~= 2 then
                local piece = LootTexture(parent, 'OVERLAY', u[col], u[col + 1], v[row], v[row + 1])
                if row ~= 2 and col ~= 2 then
                    local point = (row == 1 and 'TOP' or 'BOTTOM') .. (col == 1 and 'LEFT' or 'RIGHT')
                    piece:SetSize(edgeSize, edgeSize)
                    piece:SetPoint(point, parent.icon, point, col == 1 and -outset or outset,
                        row == 1 and outset or -outset)
                elseif col == 2 then
                    local edge = row == 1 and 'TOP' or 'BOTTOM'
                    piece:SetHeight(edgeSize)
                    local y = row == 1 and outset or -outset
                    piece:SetPoint(edge .. 'LEFT', parent.icon, edge .. 'LEFT', edgeSize - outset, y)
                    piece:SetPoint(edge .. 'RIGHT', parent.icon, edge .. 'RIGHT', outset - edgeSize, y)
                else
                    local edge = col == 1 and 'LEFT' or 'RIGHT'
                    piece:SetWidth(edgeSize)
                    local x = col == 1 and -outset or outset
                    piece:SetPoint('TOP' .. edge, parent.icon, 'TOP' .. edge, x, outset - edgeSize)
                    piece:SetPoint('BOTTOM' .. edge, parent.icon, 'BOTTOM' .. edge, x, edgeSize - outset)
                end
                border[#border + 1] = piece
            end
        end
    end
    return border
end

function Styles:CreateIconBorders(row)
    row.background = row:CreateTexture(nil, 'BACKGROUND')
    row.background:SetTexture(STATUS)
    row.outerBorder = CreateFrame('Frame', nil, row, 'BackdropTemplate')
    row.outerBorder:SetAllPoints(row)

    row.flatBorder = {}
    local top = row:CreateTexture(nil, 'OVERLAY')
    top:SetPoint('TOPLEFT', row.icon, 'TOPLEFT', -1, 1)
    top:SetPoint('TOPRIGHT', row.icon, 'TOPRIGHT', 1, 1)
    top:SetHeight(2)
    row.flatBorder[#row.flatBorder + 1] = top
    local bottom = row:CreateTexture(nil, 'OVERLAY')
    bottom:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMLEFT', -1, -1)
    bottom:SetPoint('BOTTOMRIGHT', row.icon, 'BOTTOMRIGHT', 1, -1)
    bottom:SetHeight(2)
    row.flatBorder[#row.flatBorder + 1] = bottom
    local left = row:CreateTexture(nil, 'OVERLAY')
    left:SetPoint('TOPLEFT', row.icon, 'TOPLEFT', -1, 1)
    left:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMLEFT', -1, -1)
    left:SetWidth(2)
    row.flatBorder[#row.flatBorder + 1] = left
    local right = row:CreateTexture(nil, 'OVERLAY')
    right:SetPoint('TOPRIGHT', row.icon, 'TOPRIGHT', 1, 1)
    right:SetPoint('BOTTOMRIGHT', row.icon, 'BOTTOMRIGHT', 1, -1)
    right:SetWidth(2)
    row.flatBorder[#row.flatBorder + 1] = right
    row.nativeBorder = CreateLootBorder(row, 8, 2)
    row.timerTrack = row:CreateTexture(nil, 'ARTWORK')
    row.timerTrack:SetColorTexture(0, 0, 0, .85)
    row.panelTimerFill = row:CreateTexture(nil, 'ARTWORK')
    row.panelTimerFill:SetTexture(STATUS)
end

local function SetFont(fontString, object, size)
    fontString:SetFontObject(object)
    local path = _G[object]:GetFont()
    if path and size then fontString:SetFont(path, size, 'OUTLINE') end
end

local function SetRPGBackground(texture, side)
    texture:SetTexture(WHITE)
    texture:SetVertexColor(1, 1, 1, 1)

    local leftAlpha, rightAlpha = side == 'RIGHT' and 0 or .8, side == 'RIGHT' and .8 or 0
    if texture.SetGradient and CreateColor then
        local ok = pcall(texture.SetGradient, texture, 'HORIZONTAL',
            CreateColor(0, 0, 0, leftAlpha), CreateColor(0, 0, 0, rightAlpha))
        if ok then return end
    end
    if texture.SetGradientAlpha then
        local ok = pcall(texture.SetGradientAlpha, texture, 'HORIZONTAL',
            0, 0, 0, leftAlpha, 0, 0, 0, rightAlpha)
        if ok then return end
    end
    texture:SetVertexColor(0, 0, 0, .45)
end

local function SetSolidBackgroundGradient(texture)
    if texture.SetGradient and CreateColor then
        local ok = pcall(texture.SetGradient, texture, 'HORIZONTAL',
            CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1))
        if ok then return end
    end
    if texture.SetGradientAlpha then
        pcall(texture.SetGradientAlpha, texture, 'HORIZONTAL', 1, 1, 1, 1, 1, 1, 1, 1)
    end
end

local function BrightenQualityColor(r, g, b)
    return math.min(1, r * 1.15), math.min(1, g * 1.15), math.min(1, b * 1.15)
end

function Styles:Apply(row, value, side, percent)
    local style = self:GetStyle(value)
    side = side == 'RIGHT' and 'RIGHT' or 'LEFT'
    row.style = style
    local height = self:GetHeight(style, percent)
    local ratio = height / heights[style]
    row:SetHeight(height)
    local r, g, b = row.qualityR or 1, row.qualityG or 1, row.qualityB or 1
    row:SetBackdrop(nil)
    row.background:ClearAllPoints()
    row.timerTrack:ClearAllPoints()
    row.panelTimerFill:ClearAllPoints()
    row.timerBar:ClearAllPoints()
    local timerInset = style == 2 and 5 or 0
    local timerBottom = style == 2 and 4 or 0
    row.timerTrack:SetPoint('BOTTOMLEFT', row, 'BOTTOMLEFT', timerInset, timerBottom)
    row.timerTrack:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -timerInset, timerBottom)
    row.timerTrack:SetHeight(2)
    row.timerBar:SetPoint('BOTTOMLEFT', row, 'BOTTOMLEFT', timerInset, timerBottom)
    row.timerBar:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -timerInset, timerBottom)
    row.timerBar:SetHeight(2)
    row.timerBar:SetFrameLevel(row:GetFrameLevel() + 1)
    local timerR, timerG, timerB = BrightenQualityColor(r, g, b)
    row.timerBar:SetStatusBarColor(timerR, timerG, timerB, 1)
    if row.timerBar.SetFillStyle and Enum and Enum.StatusBarFillStyle then
        local fillStyle = side == 'RIGHT' and Enum.StatusBarFillStyle.Reverse or Enum.StatusBarFillStyle.Standard
        pcall(row.timerBar.SetFillStyle, row.timerBar, fillStyle)
    elseif row.timerBar.SetReverseFill then
        row.timerBar:SetReverseFill(side == 'RIGHT')
    end
    if style == 1 then
        row.timerTrack:Show()
        row.timerBar:SetValue(row.timerProgress or 1)
        row.timerBar:SetShown((row.timerProgress or 1) > 0)
        row.panelTimerFill:Hide()
        SetRPGBackground(row.background, side)
        row.background:SetPoint('TOPLEFT', row, 'TOPLEFT', 0, -2)
        row.background:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', 0, 2)
        row.background:Show()
        row.outerBorder:Hide()
        row.icon:ClearAllPoints()
        row.icon:SetDrawLayer('ARTWORK')
        row.icon:SetSize(30 * ratio, 30 * ratio)
        row.icon:SetPoint(side, row, side, side == 'LEFT' and 6 or -6, 0)
        for _, piece in ipairs(row.flatBorder) do piece:Hide() end
        local borderR, borderG, borderB = BrightenQualityColor(r, g, b)
        for _, piece in ipairs(row.nativeBorder) do
            piece:SetVertexColor(borderR, borderG, borderB, 1)
            piece:Show()
        end
        SetFont(row.name, 'GameFontNormal', 14 * ratio)
        SetFont(row.detail, 'GameFontHighlightSmall', 12 * ratio)
        row.detail:SetJustifyH(side == 'LEFT' and 'RIGHT' or 'LEFT')
        row.name:ClearAllPoints()
        row.detail:ClearAllPoints()
        if side == 'LEFT' then
            row.name:SetPoint('LEFT', row.icon, 'RIGHT', 9, 0)
            row.name:SetPoint('RIGHT', row.detail, 'LEFT', -6, 0)
            row.detail:SetPoint('RIGHT', row, 'RIGHT', -8, 0)
            row.name:SetJustifyH('LEFT')
        else
            row.name:SetPoint('LEFT', row.detail, 'RIGHT', 6, 0)
            row.name:SetPoint('RIGHT', row.icon, 'LEFT', -9, 0)
            row.detail:SetPoint('LEFT', row, 'LEFT', 8, 0)
            row.name:SetJustifyH('RIGHT')
        end
    else
        row.timerTrack:Hide()
        row.timerBar:Hide()
        row.panelTimerFill:SetPoint(side == 'LEFT' and 'TOPLEFT' or 'TOPRIGHT', row, side == 'LEFT' and 'TOPLEFT' or 'TOPRIGHT', side == 'LEFT' and 3 or -3, -3)
        row.panelTimerFill:SetPoint(side == 'LEFT' and 'BOTTOMLEFT' or 'BOTTOMRIGHT', row, side == 'LEFT' and 'BOTTOMLEFT' or 'BOTTOMRIGHT', side == 'LEFT' and 3 or -3, 3)
        row.panelTimerFill:SetWidth(math.max(0, row:GetWidth() - 6) * (row.timerProgress or 1))
        row.panelTimerFill:SetVertexColor(timerR, timerG, timerB, .65)
        row.panelTimerFill:SetShown((row.timerProgress or 1) > 0)
        row.background:SetTexture(WHITE)
        SetSolidBackgroundGradient(row.background)
        row.background:SetVertexColor(0, 0, 0, .75)
        row.background:SetPoint('TOPLEFT', row, 'TOPLEFT', 3, -3)
        row.background:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -3, 3)
        row.background:Show()
        row.outerBorder:SetFrameLevel(row:GetFrameLevel() + 2)
        row.outerBorder:SetBackdrop({edgeFile = TOOLTIP_BORDER, edgeSize = 10})
        row.outerBorder:SetBackdropBorderColor(1, .82, .58, 1)
        row.outerBorder:Show()
        row.icon:ClearAllPoints()
        row.icon:SetDrawLayer('OVERLAY')
        row.icon:SetSize(28 * ratio, 28 * ratio)
        row.icon:SetPoint(side, row, side, side == 'LEFT' and 7 or -7, 0)
        for _, piece in ipairs(row.flatBorder) do piece:Hide() end
        local borderR, borderG, borderB = BrightenQualityColor(r, g, b)
        for _, piece in ipairs(row.nativeBorder) do
            piece:SetVertexColor(borderR, borderG, borderB, 1)
            piece:Show()
        end
        SetFont(row.name, 'GameFontHighlight', 14 * ratio)
        SetFont(row.detail, 'GameFontHighlightSmall', 12 * ratio)
        row.detail:SetJustifyH(side == 'LEFT' and 'RIGHT' or 'LEFT')
        row.name:ClearAllPoints()
        row.detail:ClearAllPoints()
        if side == 'LEFT' then
            row.name:SetPoint('LEFT', row.icon, 'RIGHT', 9, 0)
            row.name:SetPoint('RIGHT', row.detail, 'LEFT', -4, 0)
            row.detail:SetPoint('RIGHT', row, 'RIGHT', -10, 0)
            row.name:SetJustifyH('LEFT')
        else
            row.name:SetPoint('LEFT', row.detail, 'RIGHT', 4, 0)
            row.name:SetPoint('RIGHT', row.icon, 'LEFT', -9, 0)
            row.detail:SetPoint('LEFT', row, 'LEFT', 10, 0)
            row.name:SetJustifyH('RIGHT')
        end
    end
end
