local _, ns = ...
local Styles = {}
ns.LootRollStyles = Styles

Styles.names = {'Style 1 - Blizzard', 'Style 2 - Compact', 'Style 3 - Minimal'}
local heights = {50, 44, 50}
local WHITE = 'Interface\\Buttons\\WHITE8x8'
local STATUS = 'Interface\\TargetingFrame\\UI-StatusBar'

function Styles:GetStyle(value)
    return heights[value] and value or 1
end

function Styles:GetHeight(value)
    return heights[self:GetStyle(value)]
end

local function Area(frame, parent, left, top, right, bottom)
    frame:ClearAllPoints()
    frame:SetPoint('TOPLEFT', parent, 'TOPLEFT', left, -top)
    frame:SetPoint('BOTTOMRIGHT', parent, 'BOTTOMRIGHT', -right, bottom)
end

local function Buttons(bar, size, gap, leftAligned, topAligned, leftOffset)
    local previous
    local keys = leftAligned and {'need', 'greed', 'disenchant', 'pass'} or {'pass', 'disenchant', 'greed', 'need'}
    for _, key in ipairs(keys) do
        local button = bar.buttons[key]
        button:ClearAllPoints()
        button:SetSize(size, size)
        if previous then
            button:SetPoint(leftAligned and 'LEFT' or 'RIGHT', previous, leftAligned and 'RIGHT' or 'LEFT', leftAligned and gap or -gap, 0)
        elseif leftAligned then
            button:SetPoint('LEFT', bar.content, 'LEFT', leftOffset or 30, 0)
        elseif topAligned then
            button:SetPoint('TOPRIGHT', bar.content, 'TOPRIGHT', -2, 0)
        else
            button:SetPoint('RIGHT', bar.content, 'RIGHT', -8, 0)
        end
        previous = button
    end
end

function Styles:Apply(bar, value)
    local style = self:GetStyle(value)
    bar.style = style
    bar:SetHeight(heights[style])
    local content = bar.content
    local level = content:GetFrameLevel()
    -- The compact countdown runs behind the text and clickable controls.
    bar.timerWell:SetFrameLevel(level + 1)
    bar.timer:SetFrameLevel(level + 2)
    bar.nameWell:SetFrameLevel(level + 3)
    bar.item:SetFrameLevel(level + 4)
    for _, button in pairs(bar.buttons) do button:SetFrameLevel(level + 4) end
    bar.background:SetShown(style == 1)
    for _, piece in ipairs(bar.border) do piece:SetShown(style == 1) end
    bar.nameLeft:SetShown(style == 1)
    bar.nameMiddle:SetShown(style == 1)
    bar.nameRight:SetShown(style == 1)
    bar.item:ClearAllPoints()
    bar.timerWell:ClearAllPoints()
    bar.timerBorder:SetFrameLevel(level + 3)
    local r, g, b = bar.qualityR or 1, bar.qualityG or 1, bar.qualityB or 1
    if style == 1 then
        bar.timerBorder:Hide()
        bar.bind:Hide()
        bar.item:SetSize(28, 28)
        bar.item:SetPoint('LEFT', content, 'LEFT', 7, 0)
        Buttons(bar, 24, 5)
        Area(bar.nameWell, content, 43, 5, 127, 16)
        bar.timerWell:SetPoint('BOTTOMLEFT', content, 'BOTTOMLEFT', 43, 6)
        bar.timerWell:SetPoint('BOTTOMRIGHT', content, 'BOTTOMRIGHT', -127, 6)
        bar.timerWell:SetHeight(8)
        bar.timerWell:SetBackdrop({bgFile = WHITE, edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border', edgeSize = 8})
        bar.timerWell:SetBackdropColor(0, 0, 0, 1)
        bar.timerWell:SetBackdropBorderColor(.35, .35, .35, 1)
        bar.timer:SetStatusBarTexture(STATUS)
        bar.timer:SetStatusBarColor(1, .88, 0)
        bar.name:SetTextColor(r, g, b)
        bar.name:ClearAllPoints()
        bar.name:SetPoint('LEFT', bar.nameWell, 'LEFT', 6, 0)
    else
        bar.bind:SetShown(bar.bop and true or false)
        -- Draw the copper edge above the StatusBar so its square fill cannot
        -- cover the frame's angled corners.
        bar.timerWell:SetBackdrop(nil)
        bar.timerBorder:ClearAllPoints()
        bar.timerBorder:SetAllPoints(bar.timerWell)
        bar.timerBorder:SetBackdrop({
            edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
            edgeSize = 10,
        })
        bar.timerBorder:SetBackdropBorderColor(1, .82, .58, 1)
        bar.timerBorder:Show()
        bar.timer:SetStatusBarTexture(STATUS)
        bar.timer:SetStatusBarColor(r, g, b, .9)
        bar.name:ClearAllPoints()
        bar.name:SetPoint('LEFT', bar.nameWell, 'LEFT', 2, 0)
        if style == 2 then
            bar.item:SetSize(32, 32)
            bar.item:SetPoint('LEFT', content, 'LEFT', 1, 0)
            -- Keep the buttons clear of the larger icon. The timer starts
            -- under the icon so the icon masks the timer border's left edge.
            Buttons(bar, 22, 4, true, false, 40)
            Area(bar.nameWell, content, 148, 0, 2, 0)
            bar.timerWell:SetPoint('LEFT', content, 'LEFT', 23, 0)
            bar.timerWell:SetPoint('RIGHT', content, 'RIGHT', 0, 0)
            bar.timerWell:SetHeight(28)
            bar.name:SetTextColor(r, g, b)
        else
            bar.item:SetSize(34, 34)
            -- Align the expanded quality frame's bottom edge with the timer
            -- border: the icon frame extends 4px beyond the item button.
            bar.item:SetPoint('BOTTOMLEFT', bar.timerWell, 'BOTTOMLEFT', -41, 1)
            Buttons(bar, 22, 4, false, true)
            bar.nameWell:ClearAllPoints()
            bar.nameWell:SetPoint('TOPLEFT', content, 'TOPLEFT', 42, -1)
            bar.nameWell:SetPoint('TOPRIGHT', content, 'TOPRIGHT', -114, -1)
            bar.nameWell:SetHeight(21)
            bar.timerWell:SetPoint('BOTTOMLEFT', content, 'BOTTOMLEFT', 42, 2)
            bar.timerWell:SetPoint('BOTTOMRIGHT', content, 'BOTTOMRIGHT', -2, 2)
            bar.timerWell:SetHeight(18)
            bar.name:SetTextColor(1, 1, 1)
        end
    end
    if style == 1 then
        bar.name:SetPoint('RIGHT', bar.nameWell, 'RIGHT', -5, 0)
    else
        bar.name:SetPoint('RIGHT', bar.bind, 'LEFT', -4, 0)
    end
    bar.timer:ClearAllPoints()
    -- Keep the alternate-style fill close to the copper frame. The timer well
    -- has no square background, so a 2px inset clears the edge without a gap.
    local inset = style == 1 and 1 or 2
    bar.timer:SetPoint('TOPLEFT', bar.timerWell, 'TOPLEFT', inset, -inset)
    bar.timer:SetPoint('BOTTOMRIGHT', bar.timerWell, 'BOTTOMRIGHT', -inset, inset)
end
