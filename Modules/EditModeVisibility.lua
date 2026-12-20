local _, ns = ...

local Visibility = {entries = {}, buttons = {}}
ns.EditModeVisibility = Visibility
local PADDING, CHECK_SIZE, ROW_HEIGHT, ROW_TOP = 14, 27, 31, 38
-- Leave the last glyph clear of the translucent frame's inner bevel.
local RIGHT_PADDING = PADDING + 6

function Visibility:IsEditing()
    local lib = ns.LibEditMode
    return lib and lib.IsInEditMode and lib:IsInEditMode() == true
end

function Visibility:CloseEditMode()
    local manager = EditModeManagerFrame
    if not (manager and manager.IsShown and manager:IsShown()) then return false end

    -- Edit Mode is a UIPanel. Hiding it directly runs its OnHide handler, but
    -- leaves the panel manager's stack stale and can block reopening /edit.
    if type(HideUIPanel) == 'function' then HideUIPanel(manager)
    else manager:Hide() end
    return true
end

function Visibility:IsVisible(key)
    return not (self.settings and self.settings.hidden[key] == true)
end

function Visibility:ApplySelection(entry)
    local current = self.entries[entry.key]
    if current ~= entry and current and current.frame == entry.frame then
        return self:ApplySelection(current)
    end
    if current ~= entry then
        local lib = ns.LibEditMode
        local selection = lib and lib.frameSelections and lib.frameSelections[entry.frame]
        if selection then
            local dialog = lib.internal and lib.internal.dialog
            if dialog and dialog.selection == selection then dialog:Hide() end
            selection.isSelected = false
            selection:Hide()
        end
        return
    end
    local lib = ns.LibEditMode
    local selection = lib and lib.frameSelections and lib.frameSelections[entry.frame]
    if not selection then return end
    local shown = self:IsEditing() and self:IsVisible(entry.key) and entry.frame:IsShown()
    if shown then
        if not selection:IsShown() then
            if selection.ShowHighlighted then selection:ShowHighlighted()
            else selection:Show() end
        end
    else
        local dialog = lib.internal and lib.internal.dialog
        if dialog and dialog.selection == selection then dialog:Hide() end
        selection.isSelected = false
        selection:Hide()
    end
end

function Visibility:Refresh()
    for _, entry in ipairs(self.entries) do
        entry.refresh()
        self:ApplySelection(entry)
        local button = self.buttons[entry.key]
        if button then button:SetChecked(self:IsVisible(entry.key)) end
    end
end

function Visibility:SetVisible(key, visible)
    if not self.settings then return end
    self.settings.hidden[key] = not visible or nil
    self:Refresh()
end

function Visibility:Dock()
    local panel, manager = self.panel, EditModeManagerFrame
    if not panel or not manager then return end
    if panel:GetParent() ~= manager then panel:SetParent(manager) end
    panel:ClearAllPoints()
    local right = manager.GetRight and manager:GetRight()
    local screenRight = UIParent.GetRight and UIParent:GetRight()
    local scale = manager:GetEffectiveScale()
    if right and screenRight and (right + panel:GetWidth() + 8) * scale > screenRight * UIParent:GetEffectiveScale() then
        panel:SetPoint('TOPRIGHT', manager, 'TOPLEFT', -8, 0)
    else
        panel:SetPoint('TOPLEFT', manager, 'TOPRIGHT', 8, 0)
    end
end

function Visibility:UpdatePanelVisibility()
    local editing = self:IsEditing()
    local hasEntries = #self.entries > 0
    if self.panel then self.panel:SetShown(hasEntries and editing and not (self.settings and self.settings.panelHidden)) end
    if self.panelToggle then self.panelToggle:SetShown(hasEntries and editing) end
end

function Visibility:EnsurePanelToggle(manager)
    if not self.panelToggle then
        local button = CreateFrame('Button', 'zTweaksEditModeVisibilityToggle', manager, 'UIPanelButtonTemplate')
        button:SetSize(88, 24)
        button:SetText('zTweaks')
        button:SetScript('OnClick', function()
            self.settings.panelHidden = not self.settings.panelHidden
            self:UpdatePanelVisibility()
        end)
        self.panelToggle = button
    end
    local button = self.panelToggle
    button:SetParent(manager)
    button:ClearAllPoints()
    local dropdown = manager.LayoutDropdown or manager.LayoutDropDown
    if dropdown then
        local managerRight = manager.GetRight and manager:GetRight()
        local dropdownRight = dropdown.GetRight and dropdown:GetRight()
        local offset = managerRight and dropdownRight and managerRight - dropdownRight - 20
            or manager:GetWidth() - dropdown:GetWidth() - 40
        button:SetPoint('RIGHT', dropdown, 'RIGHT', offset, 0)
    else
        button:SetPoint('TOPRIGHT', manager, 'TOPRIGHT', -20, -52)
    end
end

function Visibility:EnsurePanel()
    local manager = EditModeManagerFrame
    if not manager or #self.entries == 0 then return end
    if not self.panel then
        -- Own panel and controls; never insert into Blizzard's settings table.
        local panel = CreateFrame('Frame', 'zTweaksEditModeVisibility', manager)
        panel:SetFrameStrata('DIALOG')
        panel:SetFrameLevel(manager:GetFrameLevel() + 10)
        panel:SetClampedToScreen(true)
        panel:EnableMouse(true)
        panel:Hide()
        local border = CreateFrame('Frame', nil, panel, 'DialogBorderTranslucentTemplate')
        border:SetAllPoints(panel)
        local title = panel:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
        title:SetPoint('TOPLEFT', panel, 'TOPLEFT', PADDING, -12)
        title:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -PADDING, -12)
        title:SetHeight(18)
        title:SetJustifyH('CENTER')
        title:SetTextColor(1, 1, 1)
        title:SetText('zTweaks Movers')
        local options = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
        options:SetHeight(24)
        options:SetPoint('BOTTOMLEFT', panel, 'BOTTOMLEFT', PADDING, PADDING)
        options:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', -PADDING, PADDING)
        options:SetText('zTweaks Options')
        options:SetScript('OnClick', function()
            self:CloseEditMode()
            ns:OpenOptions('overview')
        end)
        self.optionsButton = options
        self.panel = panel
    end
    local widestLabel = 0
    for key, button in pairs(self.buttons) do
        if not self.entries[key] then button:Hide() end
    end
    for index, entry in ipairs(self.entries) do
        local button = self.buttons[entry.key]
        if not button then
            button = CreateFrame('CheckButton', nil, self.panel, 'InterfaceOptionsCheckButtonTemplate')
            button.Text:SetText(entry.name)
            button:SetSize(CHECK_SIZE, CHECK_SIZE)
            local font, size, flags = button.Text:GetFont()
            button.Text:SetFont(font, size + 3, flags)
            button.Text:SetTextColor(1, 1, 1)
            button.Text:SetWordWrap(false)
            button.Text:ClearAllPoints()
            button.Text:SetPoint('LEFT', button, 'RIGHT', 3, 0)
            button:SetScript('OnClick', function(check) self:SetVisible(entry.key, check:GetChecked() == true) end)
            self.buttons[entry.key] = button
        end
        button:ClearAllPoints()
        button:SetPoint('TOPLEFT', self.panel, 'TOPLEFT', PADDING, -ROW_TOP - (index - 1) * ROW_HEIGHT)
        button:SetChecked(self:IsVisible(entry.key))
        button:Show()
        widestLabel = math.max(widestLabel, button.Text.GetStringWidth and button.Text:GetStringWidth() or #entry.name * 7)
    end
    self.panel:SetSize(math.max(180, math.ceil(widestLabel) + CHECK_SIZE + 3 + PADDING + RIGHT_PADDING),
        ROW_TOP + (#self.entries - 1) * ROW_HEIGHT + CHECK_SIZE + 12 + 24 + PADDING)
    self:Dock()
    self:EnsurePanelToggle(manager)
    self:UpdatePanelVisibility()
end

function Visibility:Register(key, name, frame, refresh)
    if self.entries[key] then return end
    local entry = {key = key, name = name, frame = frame, refresh = refresh}
    self.entries[key] = entry
    self.entries[#self.entries + 1] = entry
    table.sort(self.entries, function(a, b) return a.name < b.name end)
    local lib = ns.LibEditMode
    local selection = lib and lib.frameSelections and lib.frameSelections[frame]
    if selection then
        selection:SetFrameStrata('HIGH')
        selection:HookScript('OnShow', function() self:ApplySelection(entry) end)
    end
    frame:HookScript('OnShow', function() self:ApplySelection(entry) end)
    if self.initialized then
        self:Refresh()
        if self:IsEditing() then
            self:EnsurePanel()
            self:UpdatePanelVisibility()
        end
    end
end

function Visibility:Unregister(key)
    local entry = self.entries[key]
    if not entry then return false end
    self.entries[key] = nil
    for index, registered in ipairs(self.entries) do
        if registered == entry then
            table.remove(self.entries, index)
            break
        end
    end

    local lib = ns.LibEditMode
    local selection = lib and lib.frameSelections and lib.frameSelections[entry.frame]
    if selection then
        local dialog = lib.internal and lib.internal.dialog
        if dialog and dialog.selection == selection then dialog:Hide() end
        selection.isSelected = false
        selection:Hide()
    end
    local button = self.buttons[key]
    if button then button:Hide() end

    if self.initialized then
        if #self.entries > 0 then
            self:Refresh()
            if self:IsEditing() then self:EnsurePanel() end
        else
            if self.panel then self.panel:Hide() end
            if self.panelToggle then self.panelToggle:Hide() end
        end
        self:UpdatePanelVisibility()
    end
    return true
end

function Visibility:Initialize()
    self.settings = ns:GetSettings('editModeVisibility')
    local lib = ns.LibEditMode
    if not (lib and lib.RegisterCallback and lib.IsInEditMode) then return false end
    self.initialized = true
    lib:RegisterCallback('enter', function()
        self:EnsurePanel()
        self:Refresh()
        self:UpdatePanelVisibility()
    end)
    lib:RegisterCallback('exit', function()
        if self.panel then self.panel:Hide() end
        if self.panelToggle then self.panelToggle:Hide() end
        self:Refresh()
    end)
    self:Refresh()
    if self:IsEditing() then
        self:EnsurePanel()
        self:UpdatePanelVisibility()
    end
    return true
end

ns:RegisterModule('editModeVisibility', Visibility, {hidden = {}})
