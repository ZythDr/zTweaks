local _, ns = ...
local UI = ns.OptionsUI

local LABEL_WIDTH, CONTROL_WIDTH = 156, 240
local INPUT_WIDTH, UNIT_WIDTH, FIELD_GAP = 52, 24, 8
local ROW_HEIGHT, SLIDER_HEIGHT = 24, 24
local LABEL_GAP, DEPENDENT_INSET, SWATCH_WIDTH = 10, 16, 20
local NUMERIC_SUFFIX = INPUT_WIDTH + UNIT_WIDTH + FIELD_GAP * 2
local FORM_WIDTH = LABEL_WIDTH + LABEL_GAP + CONTROL_WIDTH + NUMERIC_SUFFIX

local function Get(page, key)
    local value = ns:GetSettings(page.moduleKey)[key]
    if value == nil then return ns.defaults[page.moduleKey][key] end
    return value
end

local function Set(page, key, value)
    if Get(page, key) == value then return end
    if key == 'enabled' then ns:SetEnabled(page.moduleKey, value)
    else ns:SetSetting(page.moduleKey, key, value) end
end

function UI.Tooltip(control, label, description)
    if not description then return end
    if control.SetMotionScriptsWhileDisabled then control:SetMotionScriptsWhileDisabled(true) end
    control:HookScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:SetText(label)
        GameTooltip:AddLine(description, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    control:HookScript('OnLeave', function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end

function UI.CreateButton(parent, name, label, width, onClick)
    local button = CreateFrame('Button', name, parent, 'UIPanelButtonTemplate')
    button:SetSize(width, ROW_HEIGHT)
    button:SetText(label)
    if onClick then button:SetScript('OnClick', onClick) end
    return button
end

function UI.CreateEditBox(parent, name, width)
    local input = CreateFrame('EditBox', name, parent, 'InputBoxTemplate')
    input:SetSize(width, ROW_HEIGHT - 2)
    input:SetAutoFocus(false)
    return input
end

function UI.CreateCheckbox(parent, name, label, master)
    local check = CreateFrame('CheckButton', name, parent, 'InterfaceOptionsCheckButtonTemplate')
    check:SetSize(26, 26)
    check.Text:SetFontObject(master and GameFontNormal or GameFontHighlight)
    check.Text:SetText(label)
    check.Text:SetJustifyH('LEFT')
    check.Text:SetWordWrap(true)
    return check
end

local function Depend(page, key, apply)
    if not key then return end
    local function Refresh()
        local active
        if type(key) == 'function' then active = key(page)
        else active = Get(page, key) == true end
        apply(active == true)
    end
    if type(key) == 'string' then page:Watch(key, Refresh) end
    if type(key) == 'function' then
        page:Watch('enabled', Refresh)
        page:Watch('integrationMode', Refresh)
        page:Watch('openLootablesEnabled', Refresh)
        page:Watch('deleteCheapestEnabled', Refresh)
        page:Watch('autoSellEnabled', Refresh)
    end
    Refresh()
end

function UI.NewBadge(parent, id)
    return ns:CreateNewBadge(parent, id)
end

function UI.Check(page, name, label, setting, description, dependsOn, managesAvailability, masterStyle, newBadgeId)
    local row = CreateFrame('Frame', nil, page)
    if masterStyle == nil then masterStyle = setting == 'enabled' end
    local check = UI.CreateCheckbox(row, name, label, masterStyle)
    local badge = newBadgeId and UI.NewBadge(row, newBadgeId)
    if badge then badge:SetPoint('RIGHT', row, 'RIGHT', -2, 0) end
    local indent = dependsOn and DEPENDENT_INSET or 0
    check:SetPoint('LEFT', row, 'LEFT', indent, 0)
    page.layout:Add(row, function(width)
        check.Text:SetWidth(math.max(1, width - 28 - indent - (badge and badge:GetWidth() + FIELD_GAP or 0)))
        return math.max(26, check.Text:GetStringHeight() + 6)
    end)
    check:SetScript('OnClick', function(self) Set(page, setting, self:GetChecked() == true) end)
    UI.Tooltip(check, label, description)
    local function Refresh() check:SetChecked(Get(page, setting) == true) end
    page:Watch(setting, Refresh)
    Refresh()
    if not managesAvailability then
        Depend(page, dependsOn, function(enabled)
            check:SetEnabled(enabled)
            row:SetAlpha(enabled and 1 or .5)
        end)
    end
    return check
end

function UI.Action(page, name, label, width, clicked, dependsOn)
    local row = CreateFrame('Frame', nil, page)
    local button = UI.CreateButton(row, name, label, width, clicked)
    button:SetPoint('LEFT')
    page.layout:Add(row, function(available)
        button:SetWidth(math.min(width, available))
        return ROW_HEIGHT
    end)
    Depend(page, dependsOn, function(enabled) button:SetEnabled(enabled) end)
    return button
end

-- Label and control share a column boundary at comfortable widths. At minimum
-- width they stack, and the control keeps the numeric field beside its slider.
local function Form(page, label, preferredWidth, dependsOn, swatchName, newBadgeId)
    local row = CreateFrame('Frame', nil, page)
    local caption = row:CreateFontString(nil, 'ARTWORK', UI.labelFont)
    caption:SetJustifyH('LEFT')
    caption:SetWordWrap(true)
    caption:SetText(label)
    local control = CreateFrame('Frame', nil, row)
    local indent = dependsOn and DEPENDENT_INSET or 0
    local swatch
    if swatchName then
        swatch = CreateFrame('Button', swatchName, row, 'ColorSwatchTemplate')
        swatch:SetSize(SWATCH_WIDTH, SWATCH_WIDTH)
    end
    local badge = newBadgeId and UI.NewBadge(row, newBadgeId)
    page.layout:Add(row, function(width)
        local stacked = width < FORM_WIDTH
        local x = stacked and indent or LABEL_WIDTH + LABEL_GAP
        local labelWidth = (stacked and width or LABEL_WIDTH) - indent
        local textInset = swatch and SWATCH_WIDTH + FIELD_GAP or 0
        local badgeInset = badge and badge:GetWidth() + FIELD_GAP or 0
        caption:SetWidth(math.max(1, labelWidth - textInset - badgeInset))
        local labelHeight = math.max(swatch and SWATCH_WIDTH or 1, caption:GetStringHeight())
        local height = stacked and labelHeight + FIELD_GAP + ROW_HEIGHT or math.max(labelHeight, ROW_HEIGHT)
        local labelY = (stacked and labelHeight or height) / 2
        caption:ClearAllPoints()
        caption:SetPoint('LEFT', row, 'TOPLEFT', indent + textInset, -labelY)
        if badge then
            badge:ClearAllPoints()
            badge:SetPoint('LEFT', caption, 'LEFT', caption:GetStringWidth() + FIELD_GAP, 0)
        end
        if swatch then
            swatch:ClearAllPoints()
            swatch:SetPoint('LEFT', row, 'TOPLEFT', indent, -labelY)
        end
        control:ClearAllPoints()
        control:SetPoint('LEFT', row, 'TOPLEFT', x, -(stacked and height - ROW_HEIGHT / 2 or height / 2))
        control:SetSize(math.max(1, math.min(preferredWidth, width - x)), ROW_HEIGHT)
        return height
    end)
    return control, row, swatch
end

function UI.Dropdown(page, name, label, description, dependsOn, newBadgeId)
    local control, row = Form(page, label, CONTROL_WIDTH, dependsOn, nil, newBadgeId)
    local dropdown = CreateFrame('DropdownButton', name, control, 'WowStyle1DropdownTemplate')
    dropdown:SetSize(CONTROL_WIDTH, ROW_HEIGHT)
    dropdown:SetAllPoints(control)
    page:TrackDropdown(dropdown)
    UI.Tooltip(dropdown, label, description)
    Depend(page, dependsOn, function(enabled)
        dropdown:SetEnabled(enabled)
        row:SetAlpha(enabled and 1 or .5)
    end)
    return dropdown
end

function UI.Choice(page, name, label, setting, choices, description, dependsOn, newBadgeId)
    local dropdown = UI.Dropdown(page, name, label, description, dependsOn, newBadgeId)
    local function CurrentChoices()
        if type(choices) == 'function' then
            local ok, result = pcall(choices)
            if ok and type(result) == 'table' then return result end
            return {}
        end
        return choices
    end
    local function Labels()
        local labels = {}
        for _, choice in ipairs(CurrentChoices()) do labels[choice[1]] = choice[2] end
        return labels
    end
    local function Selected()
        local available = CurrentChoices()
        local labels = Labels()
        local value = Get(page, setting)
        if labels[value] then return value end
        return available[1] and available[1][1]
    end
    local function Refresh()
        local labels = Labels()
        dropdown:OverrideText(labels[Selected()] or '')
    end
    dropdown.RefreshChoices = Refresh
    dropdown:SetupMenu(function(_, menu)
        for _, choice in ipairs(CurrentChoices()) do
            menu:CreateRadio(choice[2],
                function(value) return Selected() == value end,
                function(value) Set(page, setting, value) end, choice[1])
        end
    end)
    page:Watch(setting, Refresh)
    Refresh()
    return dropdown
end

function UI.Number(page, name, label, setting, minimum, maximum, step, unit, dependsOn, colorSetting, swatchName, newBadgeId)
    local control, row, swatch = Form(page, label, CONTROL_WIDTH + NUMERIC_SUFFIX, dependsOn, swatchName, newBadgeId)
    local slider = CreateFrame('Frame', name, control, 'MinimalSliderWithSteppersTemplate')
    slider:SetSize(CONTROL_WIDTH, SLIDER_HEIGHT)
    slider:SetPoint('LEFT', control, 'LEFT', 0, 0)
    slider:SetPoint('RIGHT', control, 'RIGHT', -NUMERIC_SUFFIX, 0)

    local edit = UI.CreateEditBox(control, name and name .. 'Value', INPUT_WIDTH)
    edit:SetJustifyH('CENTER')
    edit:SetPoint('LEFT', slider, 'RIGHT', FIELD_GAP, 0)
    local units = control:CreateFontString(nil, 'ARTWORK', UI.noteFont)
    units:SetTextColor(UI.muted, UI.muted, UI.muted)
    units:SetPoint('LEFT', edit, 'RIGHT', FIELD_GAP, 0)
    units:SetText(unit)

    local scale = unit == '%' and 100 or 1
    local function Normalize(value)
        local clipped = math.max(minimum, math.min(maximum, value))
        local ticks = math.floor((clipped - minimum) / step + .5)
        return tonumber(('%.10g'):format(minimum + ticks * step))
    end
    local function Current()
        local value = tonumber(Get(page, setting)) or ns.defaults[page.moduleKey][setting] or minimum
        return Normalize(value)
    end
    local function Format(value) return ('%.10g'):format(value * scale) end
    local syncing, applying, canceling, enabled = false, false, false, true
    local displayed
    local function Display(value)
        displayed = Format(value)
        edit:SetText(displayed)
    end
    local function Refresh()
        local value = Current()
        syncing = true
        slider:SetValue(value)
        Display(value)
        syncing = false
    end

    local function Apply(value)
        applying = true
        Set(page, setting, Normalize(value))
        applying = false
    end

    slider:Init(Current(), minimum, maximum, math.floor((maximum - minimum) / step + .5), {})
    if slider.Slider and slider.Slider.SetObeyStepOnDrag then slider.Slider:SetObeyStepOnDrag(true) end
    slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
        if syncing or not enabled then return end
        Apply(value)
        Display(Current())
    end, slider)
    edit:HookScript('OnEditFocusGained', function(self) self:HighlightText() end)
    edit:SetScript('OnEditFocusLost', function(self)
        local text = self:GetText()
        local value = text ~= displayed and tonumber(text)
        if enabled and not canceling and value and value > -math.huge and value < math.huge then
            Apply(value / scale)
        end
        Refresh()
    end)
    edit:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
    edit:SetScript('OnEscapePressed', function(self)
        canceling = true
        self:ClearFocus()
        canceling = false
    end)
    page:TrackEditor(edit)
    local hint = ('Range: %s to %s %s. Step: %s %s.'):format(
        Format(minimum), Format(maximum), unit, Format(step), unit)
    UI.Tooltip(slider, label, hint)
    if slider.Slider then UI.Tooltip(slider.Slider, label, hint) end
    if slider.Back then UI.Tooltip(slider.Back, label, hint) end
    if slider.Forward then UI.Tooltip(slider.Forward, label, hint) end
    UI.Tooltip(edit, label, hint)
    page:Watch(setting, function()
        if not applying then Refresh() end
    end)
    Display(Current())

    Depend(page, dependsOn, function(active)
        enabled = active
        slider:SetEnabled(active)
        if not active then edit:ClearFocus() end
        edit:EnableMouse(active)
        edit:EnableKeyboard(active)
        row:SetAlpha(active and 1 or .5)
    end)

    if swatch then
        local function RefreshColor() swatch:SetColorRGB(unpack(Get(page, colorSetting))) end
        swatch:SetScript('OnClick', function()
            page:PickColor(Get(page, colorSetting), function(color) Set(page, colorSetting, color) end)
        end)
        UI.Tooltip(swatch, label, 'Choose the highlight color.')
        page:Watch(colorSetting, RefreshColor)
        RefreshColor()
    end
    return slider
end
