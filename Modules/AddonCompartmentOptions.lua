local _, ns = ...
local Module = ns.AddonCompartment

local function MakeButton(parent, label, width, callback)
    local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
    button:SetSize(width or 92, 24)
    button:SetText(label)
    button:SetScript('OnClick', callback)
    return button
end

local function At(frame, x, y)
    frame:ClearAllPoints()
    frame:SetPoint('TOPLEFT', x, y)
end

function Module:CreateOptions(panel)
    if self.optionsBuilt then return end
    self.optionsBuilt = true

    -- Blizzard Settings supplies a viewport, not an infinitely tall canvas.
    -- Keep the module toggles in Options.lua at the top, and scroll just the
    -- more complicated configuration instead of letting children escape.
    local viewport = CreateFrame('ScrollFrame', 'zTweaksAddonCompartmentOptionsViewport', panel, 'UIPanelScrollFrameTemplate')
    viewport:SetPoint('TOPLEFT', panel, 'TOPLEFT', 8, -168)
    viewport:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', -30, 16)
    local content = CreateFrame('Frame', nil, viewport)
    content:SetSize(740, 612)
    viewport:SetScrollChild(content)
    self.optionsViewport = viewport
    self.optionsContent = content

    local refresh = MakeButton(content, 'Refresh discovery', 140, function()
        if self.active then self:RefreshDiscovery(true) end
        self:RefreshOptions()
    end)
    At(refresh, 16, -4)
    self.refreshButton = refresh

    local status = content:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    At(status, 16, -37)
    status:SetWidth(700)
    status:SetHeight(40)
    status:SetJustifyH('LEFT')
    if status.SetJustifyV then status:SetJustifyV('TOP') end
    status:SetWordWrap(true)
    self.optionsStatus = status

    local search = CreateFrame('EditBox', nil, content, 'InputBoxTemplate')
    At(search, 18, -86)
    search:SetSize(380, 24)
    search:SetAutoFocus(false)
    search:SetText('')
    search:SetScript('OnTextChanged', function() self:RefreshOptions() end)
    self.searchBox = search

    local includedTitle = content:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    At(includedTitle, 16, -124)
    includedTitle:SetText('Included')
    local availableTitle = content:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    availableTitle:SetText('Not in compartment')
    self.availableTitle = availableTitle

    local function MakeList(name)
        local scroll = CreateFrame('ScrollFrame', name, content, 'UIPanelScrollFrameTemplate')
        scroll:SetSize(342, 184)
        -- Match Blizzard's understated charcoal inset panels. Draw behind the
        -- scroll child so rows and the existing scrollbar remain fully usable.
        local inset = scroll:CreateTexture(nil, 'BACKGROUND')
        inset:SetAllPoints(scroll)
        inset:SetColorTexture(0.025, 0.018, 0.012, 0.82)
        scroll.insetBackground = inset
        local border = CreateFrame('Frame', nil, scroll, 'BackdropTemplate')
        border:SetAllPoints(scroll)
        if border.EnableMouse then border:EnableMouse(false) end
        if border.SetBackdrop then
            border:SetBackdrop({edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border', edgeSize = 12,
                insets = {left = 0, right = 0, top = 0, bottom = 0}})
            border:SetBackdropBorderColor(0.45, 0.35, 0.22, 0.75)
        end
        scroll.insetBorder = border
        local child = CreateFrame('Frame', name .. 'Content', scroll)
        child:SetSize(315, 1)
        scroll:SetScrollChild(child)
        scroll.rows = {}
        scroll.content = child
        return scroll
    end
    self.includedList = MakeList('zTweaksAddonCompartmentIncludedList')
    self.availableList = MakeList('zTweaksAddonCompartmentAvailableList')
    At(self.includedList, 16, -145)

    self.transferOut = MakeButton(content, 'Make available >', 136, function()
        if self.selectedIncluded then
            self:SetEntryPreference(self.selectedIncluded.sourceId, 'included', false)
            self:RefreshOptions()
        end
    end)
    At(self.transferOut, 16, -342)
    self.moveUp = MakeButton(content, 'Up', 54, function()
        if self.selectedIncluded then self:MoveEntry(self.selectedIncluded.sourceId, -1); self:RefreshOptions() end
    end)
    At(self.moveUp, 162, -342)
    self.moveDown = MakeButton(content, 'Down', 64, function()
        if self.selectedIncluded then self:MoveEntry(self.selectedIncluded.sourceId, 1); self:RefreshOptions() end
    end)
    At(self.moveDown, 223, -342)
    self.transferIn = MakeButton(content, '< Include', 108, function()
        if self.selectedAvailable then
            self:SetEntryPreference(self.selectedAvailable.sourceId, 'included', true)
            self:RefreshOptions()
        end
    end)

    local detail = content:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    At(detail, 16, -382)
    detail:SetWidth(700)
    detail:SetHeight(50)
    detail:SetJustifyH('LEFT')
    if detail.SetJustifyV then detail:SetJustifyV('TOP') end
    detail:SetWordWrap(true)
    self.detailText = detail

    local customLabel = CreateFrame('EditBox', nil, content, 'InputBoxTemplate')
    At(customLabel, 18, -446)
    customLabel:SetSize(200, 22)
    customLabel:SetAutoFocus(false)
    customLabel:SetText('')
    customLabel:SetScript('OnEnterPressed', function(box)
        if self.selectedRecord then
            self:SetCustomLabel(self.selectedRecord.sourceId, box:GetText())
            box:ClearFocus()
            self:RefreshOptions()
        end
    end)
    self.customLabelBox = customLabel

    local keep = CreateFrame('CheckButton', nil, content, 'InterfaceOptionsCheckButtonTemplate')
    At(keep, 228, -444)
    keep.Text:SetText('Show original minimap button')
    keep:SetScript('OnClick', function(button)
        if self.selectedRecord then
            self:SetEntryPreference(self.selectedRecord.sourceId, 'minimapButtonVisible', button:GetChecked() == true)
            self:RefreshOptions()
        end
    end)
    self.keepButtonCheck = keep
    local useDefault = MakeButton(content, 'Default', 72, function()
        if self.selectedRecord then
            self:SetEntryPreference(self.selectedRecord.sourceId, 'minimapButtonVisible', nil)
            self:RefreshOptions()
        end
    end)
    At(useDefault, 555, -444)
    useDefault:SetScript('OnEnter', function(button)
        if GameTooltip then
            GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
            GameTooltip:SetText('Use global minimap button visibility')
            GameTooltip:AddLine('Returns this entry to the Hide imported original minimap buttons default.', 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    useDefault:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
    self.minimapVisibilityDefaultButton = useDefault
    self.resetButton = MakeButton(content, 'Reset entry', 100, function()
        if self.selectedRecord then self:ResetEntry(self.selectedRecord.sourceId); self:RefreshOptions() end
    end)
    At(self.resetButton, 16, -481)

    local mergeID = CreateFrame('EditBox', nil, content, 'InputBoxTemplate')
    At(mergeID, 126, -482)
    mergeID:SetSize(240, 22)
    mergeID:SetAutoFocus(false)
    self.mergeIDBox = mergeID
    self.mergeButton = MakeButton(content, 'Merge with ID', 116, function()
        if not self.selectedRecord then return end
        local other = mergeID:GetText()
        if not other or other == '' then return end
        if not self:SetMergeOverride(self.selectedRecord.sourceId, other, true) then
            self.optionsStatus:SetText('Merge requires two distinct discovered source IDs and cannot create a cycle.')
        else
            self:RefreshOptions()
        end
    end)

    self.actionChoice = MakeButton(content, 'Alternate action', 130, function()
        local record = self.selectedRecord
        if not record or not record.alternateActions then return end
        local ids = {}
        for id in pairs(record.alternateActions) do ids[#ids + 1] = id end
        table.sort(ids)
        if #ids < 2 then return end
        local prefs = ns:GetSettings('addonCompartment').entryPrefs[record.sourceId]
        local selected = prefs and prefs.preferredAction
        local index = 0
        for i, id in ipairs(ids) do if id == selected then index = i end end
        self:SetPreferredAction(record.sourceId, ids[index % #ids + 1])
        self:RefreshOptions()
    end)

    local manualTitle = content:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    At(manualTitle, 16, -531)
    manualTitle:SetText('Advanced manual registration')
    self.manualKind = 'auto'
    self.manualKindButton = MakeButton(content, 'Type: AUTO', 108, function()
        local nextKind = {auto = 'frame', frame = 'ldb', ldb = 'auto'}
        self.manualKind = nextKind[self.manualKind]
        self.manualKindButton:SetText('Type: ' .. self.manualKind:upper())
    end)
    At(self.manualKindButton, 16, -553)
    local manualName = CreateFrame('EditBox', nil, content, 'InputBoxTemplate')
    At(manualName, 132, -553)
    manualName:SetSize(248, 22)
    manualName:SetAutoFocus(false)
    self.manualNameBox = manualName
    self.manualAddButton = MakeButton(content, 'Add', 58, function()
        local name = manualName:GetText()
        if name and name ~= '' then
            local record, err = self:ResolveManual(self.manualKind, name)
            self:RefreshOptions()
            if not record then self.optionsStatus:SetText(err or 'Unable to register this source')
            elseif record.pending then self.optionsStatus:SetText(record.status) end
        end
    end)
    self.manualRemoveButton = MakeButton(content, 'Remove', 76, function()
        local name = manualName:GetText()
        if name and name ~= '' then self:RemoveManual(self.manualKind, name); self:RefreshOptions() end
    end)

    local function Relayout(_, width)
        -- No fixed 790px-wide child layout: stay inside the Settings panel.
        local available = math.max(560, width - 23)
        content:SetWidth(available)
        local column = math.floor((available - 72) / 2)
        local right = 16 + column + 36
        self.includedList:SetWidth(column)
        self.availableList:SetWidth(column)
        self.includedList.content:SetWidth(column - 24)
        self.availableList.content:SetWidth(column - 24)
        At(self.availableList, right, -145)
        At(self.availableTitle, right, -124)
        At(self.transferIn, right, -342)
        status:SetWidth(available - 36)
        detail:SetWidth(available - 36)
        search:SetWidth(math.min(430, available - 40))
        At(self.mergeButton, 374, -481)
        At(self.actionChoice, 500, -481)
        At(self.manualAddButton, 393, -553)
        At(self.manualRemoveButton, 459, -553)
        At(self.minimapVisibilityDefaultButton, math.min(555, available - 90), -444)
        for _, list in ipairs({self.includedList, self.availableList}) do
            for _, row in ipairs(list.rows) do row:SetWidth(column - 27) end
        end
    end
    viewport:SetScript('OnSizeChanged', Relayout)
    Relayout(viewport, viewport:GetWidth())
    panel:HookScript('OnShow', function() self:RefreshOptions() end)
    self:RefreshOptions()
end

function Module:RefreshOptions()
    if not self.optionsBuilt then return end
    self:Reconcile()
    local capability = self.capability or self:GetCapabilityStatus()
    local line = capability.blizzard
        and 'Uses Blizzard\'s original compartment button, menu and entry callbacks. Other shortcuts are imported into the native menu.'
        or 'Blizzard registry not detected. Compatible LDB, LibDBIcon, and manual sources can still be used.'
    if not self.active then line = line .. ' Enable this module to discover sources.' end
    if self.libraryWarning then line = self.libraryWarning end
    self.optionsStatus:SetText(line)

    local query = (self.searchBox:GetText() or ''):lower()
    local settings = ns:GetSettings('addonCompartment')
    local function populate(scroll, records, listName)
        local visible = {}
        for _, record in ipairs(records) do
            local haystack = (record.displayLabel .. ' ' .. record.sourceKind .. ' ' .. record.sourceId):lower()
            if query == '' or haystack:find(query, 1, true) then visible[#visible + 1] = record end
        end
        for i, record in ipairs(visible) do
            local row = scroll.rows[i]
            if not row then
                row = CreateFrame('Button', nil, scroll.content)
                row:SetSize(scroll:GetWidth() - 27, 24)
                local selected = row:CreateTexture(nil, 'BACKGROUND')
                selected:SetAllPoints(row)
                selected:SetColorTexture(1, 0.82, 0.2, 0.14)
                row.selectedTexture = selected
                row.icon = row:CreateTexture(nil, 'ARTWORK')
                row.icon:SetSize(18, 18)
                row.icon:SetPoint('LEFT', 2, 0)
                row.label = row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
                row.label:SetPoint('LEFT', row.icon, 'RIGHT', 4, 0)
                row.label:SetPoint('RIGHT', row, 'RIGHT', -4, 0)
                row.label:SetJustifyH('LEFT')
                row.label:SetWordWrap(false)
                row:SetScript('OnClick', function(button)
                    Module.selectedRecord = button.record
                    if button.listName == 'included' then
                        Module.selectedIncluded = button.record
                    else
                        Module.selectedAvailable = button.record
                    end
                    Module:RefreshOptions()
                end)
                scroll.rows[i] = row
            end
            row:SetWidth(scroll:GetWidth() - 27)
            row.record, row.listName = record, listName
            At(row, 0, -(i - 1) * 24)
            row.icon:SetTexture(record.icon or 'Interface\\Icons\\INV_Misc_QuestionMark')
            local sourceLabel = settings.showSourceLabels and (' |cff999999(' .. record.sourceKind .. ')|r') or ''
            row.label:SetText((record.isActionUsable and '' or '|cffff6666[unavailable] |r') .. record.displayLabel .. sourceLabel)
            row.selectedTexture:SetShown(self.selectedRecord and self.selectedRecord.sourceId == record.sourceId)
            row:Show()
        end
        for i = #visible + 1, #scroll.rows do scroll.rows[i]:Hide() end
        scroll.content:SetHeight(math.max(1, #visible * 24))
    end
    populate(self.includedList, self.includedEntries, 'included')
    populate(self.availableList, self.availableEntries, 'available')

    -- The original code kept old row objects selected after rediscovery.
    -- Reattach selection to the latest resolved entry when possible.
    local selected
    if self.selectedRecord then
        for _, record in ipairs(self.entries or {}) do
            if record.sourceId == self.selectedRecord.sourceId then selected = record; break end
        end
    end
    self.selectedRecord = selected
    if selected then
        if selected.included then self.selectedIncluded = selected else self.selectedAvailable = selected end
        self.detailText:SetText('ID: ' .. selected.sourceId .. '\nSource: ' .. selected.sourceKind ..
            '    Status: ' .. tostring(selected.status) .. '    Click: ' .. (selected.isActionUsable and 'available' or 'unavailable') ..
            '\nIcon: ' .. tostring(selected.iconSource or (selected.iconAtlas and 'atlas' or 'no artwork found')))
        -- Avoid resetting an in-progress edit on every search or selection redraw.
        if not (self.customLabelBox.HasFocus and self.customLabelBox:HasFocus()) then self.customLabelBox:SetText(selected.customLabel or '') end
        local actionCount = 0
        for _ in pairs(selected.alternateActions or {}) do actionCount = actionCount + 1 end
        self.actionChoice:SetShown(actionCount > 1)
        local hasButton = selected.originalFrame ~= nil
        self.keepButtonCheck:SetShown(hasButton)
        self.minimapVisibilityDefaultButton:SetShown(hasButton)
        self.keepButtonCheck:SetChecked(selected.minimapButtonVisible == true)
        self.minimapVisibilityDefaultButton:SetEnabled(selected.minimapButtonOverride ~= nil)
    else
        self.detailText:SetText('Select an entry. Compartment inclusion and original minimap button visibility are independent.')
        self.actionChoice:Hide()
        self.keepButtonCheck:Hide()
        self.minimapVisibilityDefaultButton:Hide()
    end
end
