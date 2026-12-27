local _, ns = ...

local ChildPanels = {
    panels = {},
    hookedFrames = setmetatable({}, {__mode = 'k'}),
    hookedDialogs = setmetatable({}, {__mode = 'k'}),
    hookedDialogMethods = setmetatable({}, {__mode = 'k'}),
    hookedManagers = setmetatable({}, {__mode = 'k'}),
    scheduled = false,
}
ns.EditModeChildPanels = ChildPanels

local PANEL_GAP = 8
local SCREEN_MARGIN = 10

local function IsShown(frame)
    return frame and frame.IsShown and frame:IsShown()
end

local function Clamp(value, minimum, maximum)
    if maximum < minimum then return minimum end
    return math.max(minimum, math.min(value, maximum))
end

function ChildPanels:Schedule(dialog)
    self.pendingDialog = dialog or self.pendingDialog or EditModeSystemSettingsDialog
    if self.scheduled then return end
    self.scheduled = true

    local function Update()
        self.scheduled = false
        local pendingDialog = self.pendingDialog
        self.pendingDialog = nil
        self:Position(pendingDialog)
    end

    if C_Timer and C_Timer.After then
        C_Timer.After(0, Update)
    else
        Update()
    end
end

function ChildPanels:Register(key, frame, dialog, order)
    if not key or not frame then return false end
    dialog = dialog or EditModeSystemSettingsDialog
    self.panels[key] = {
        frame = frame,
        dialog = dialog,
        order = order or 100,
    }

    if not self.hookedFrames[frame] and frame.HookScript then
        self.hookedFrames[frame] = true
        frame:HookScript('OnShow', function() self:Schedule(dialog) end)
        frame:HookScript('OnHide', function() self:Schedule(dialog) end)
        frame:HookScript('OnSizeChanged', function() self:Schedule(dialog) end)
    end

    if dialog and not self.hookedDialogs[dialog] and dialog.HookScript then
        self.hookedDialogs[dialog] = true
        dialog:HookScript('OnShow', function() self:Schedule(dialog) end)
        dialog:HookScript('OnHide', function() self:Schedule(dialog) end)
        dialog:HookScript('OnSizeChanged', function() self:Schedule(dialog) end)
        dialog:HookScript('OnDragStop', function() self:Schedule(dialog) end)
    end

    if dialog and hooksecurefunc and not self.hookedDialogMethods[dialog]
        and type(dialog.UpdateDialog) == 'function' then
        self.hookedDialogMethods[dialog] = true
        hooksecurefunc(dialog, 'UpdateDialog', function() self:Schedule(dialog) end)
    end

    local manager = EditModeManagerFrame
    if manager and manager.SelectSystem and hooksecurefunc and not self.hookedManagers[manager] then
        self.hookedManagers[manager] = true
        hooksecurefunc(manager, 'SelectSystem', function() self:Schedule(dialog) end)
    end

    self:Schedule(dialog)
    return true
end

function ChildPanels:Position(dialog)
    dialog = dialog or EditModeSystemSettingsDialog
    if not IsShown(dialog) then return end

    local visible = {}
    for key, entry in pairs(self.panels) do
        if entry.dialog == dialog and IsShown(entry.frame) then
            visible[#visible + 1] = {key = key, frame = entry.frame, order = entry.order}
        end
    end
    if #visible == 0 then return end

    table.sort(visible, function(a, b)
        if a.order == b.order then return a.key < b.key end
        return a.order < b.order
    end)

    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    local dialogLeft, dialogRight = dialog:GetLeft(), dialog:GetRight()
    local dialogTop, dialogBottom = dialog:GetTop(), dialog:GetBottom()
    if not (screenWidth and screenHeight and dialogLeft and dialogRight and dialogTop and dialogBottom) then return end

    local totalHeight, maxWidth = 0, 0
    for _, entry in ipairs(visible) do
        local width, height = entry.frame:GetWidth(), entry.frame:GetHeight()
        if not width or not height or width <= 0 or height <= 0 then return end
        entry.width, entry.height = width, height
        totalHeight = totalHeight + height
        maxWidth = math.max(maxWidth, width)
    end
    totalHeight = totalHeight + PANEL_GAP * (#visible - 1)

    local topFromScreen = screenHeight - dialogTop
    local belowRoom = dialogBottom - PANEL_GAP - SCREEN_MARGIN
    local aboveRoom = screenHeight - dialogTop - PANEL_GAP - SCREEN_MARGIN
    local rightRoom = screenWidth - dialogRight - PANEL_GAP - SCREEN_MARGIN
    local leftRoom = dialogLeft - PANEL_GAP - SCREEN_MARGIN

    local placement
    if belowRoom >= totalHeight then
        placement = 'below'
    elseif aboveRoom >= totalHeight then
        placement = 'above'
    elseif totalHeight <= screenHeight - SCREEN_MARGIN * 2 and maxWidth <= rightRoom then
        placement = 'right'
    elseif totalHeight <= screenHeight - SCREEN_MARGIN * 2 and maxWidth <= leftRoom then
        placement = 'left'
    elseif rightRoom >= leftRoom then
        placement = 'right-clamped'
    else
        placement = 'left-clamped'
    end

    local left = Clamp(dialogLeft, SCREEN_MARGIN, screenWidth - maxWidth - SCREEN_MARGIN)
    local groupTop
    if placement == 'below' then
        groupTop = screenHeight - dialogBottom + PANEL_GAP
    elseif placement == 'above' then
        groupTop = topFromScreen - PANEL_GAP - totalHeight
    else
        groupTop = Clamp(topFromScreen, SCREEN_MARGIN, screenHeight - totalHeight - SCREEN_MARGIN)
        if placement == 'right' or placement == 'right-clamped' then
            left = Clamp(dialogRight + PANEL_GAP, SCREEN_MARGIN, screenWidth - maxWidth - SCREEN_MARGIN)
        else
            left = Clamp(dialogLeft - PANEL_GAP - maxWidth, SCREEN_MARGIN, screenWidth - maxWidth - SCREEN_MARGIN)
        end
    end

    for _, entry in ipairs(visible) do
        entry.frame:ClearAllPoints()
        entry.frame:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', left, -groupTop)
        groupTop = groupTop + entry.height + PANEL_GAP
    end
end
