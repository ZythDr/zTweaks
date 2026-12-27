local _, ns = ...
local History = ns.LootHistory

local attachedFrame
local filterDropdown, filterResetButton, searchBox
local customScroll, customScrollBar, customProvider
local customEmpty
local tabs = {}
local historyInfoButton
local historyHelpFrame
local currentSource, currentQuality, searchText = 'all', -1, ''
local MISCELLANEOUS_QUALITY, HIGHEST_MISCELLANEOUS_QUALITY = 6, 8
local expandedEntry
local attachWatcher
local mover, moverLayout, defaultMoverPosition
local sessionWindowPositioned = false
local opacityGroup, opacityAnimation
local idleFadeToken = 0
local newLootRevealUntil = 0
local lastHistoryInteraction = 0
local historyTooltipActive = false
local historyTooltipHooked = false
local opacityTarget = 1
local activeInsertAnimation
local nativeFrameScale
local rollTooltipColumns = {}
local rollTooltipCleanupHooked = false
-- The side tabs begin below the window's top edge, so the mover shares the
-- native window's top-left origin and only needs extra width for the tabs.
local ROW_SPACING = 8
local MERGED_EVENT_ROW_HEIGHT = 18
local MERGED_EVENT_TOP_GAP = 4
local INSERT_SLIDE_DURATION = 0.22
local INSERT_FADE_DELAY = INSERT_SLIDE_DURATION * 0.8
local INSERT_FADE_DURATION = INSERT_SLIDE_DURATION - INSERT_FADE_DELAY
local IDLE_FADE_IN_DURATION = 0.18
local IDLE_FADE_OUT_DURATION = 1
local DEFAULT_IDLE_DELAY = 3
local NEW_LOOT_REVEAL_DURATION = 3
local states = Enum and Enum.EncounterLootDropRollState or {}
local frameStrataOrder = {
    BACKGROUND = 1,
    LOW = 2,
    MEDIUM = 3,
    HIGH = 4,
    DIALOG = 5,
    FULLSCREEN = 6,
    FULLSCREEN_DIALOG = 7,
    TOOLTIP = 8,
}
local frameStrataOptions = {
    {text = 'Background', value = 'BACKGROUND'},
    {text = 'Low', value = 'LOW'},
    {text = 'Medium', value = 'MEDIUM'},
    {text = 'High', value = 'HIGH'},
    {text = 'Dialog', value = 'DIALOG'},
    {text = 'Fullscreen', value = 'FULLSCREEN'},
    {text = 'Fullscreen Dialog', value = 'FULLSCREEN_DIALOG'},
    {text = 'Tooltip', value = 'TOOLTIP'},
}
local nativeFrameStrata

local function GetIdleOpacity()
    local value = tonumber(History.settings and History.settings.idleOpacity) or 0.45
    value = math.max(0.10, math.min(1, value))
    return math.floor(value * 20 + 0.5) / 20
end

local function GetIdleDelay()
    local value = tonumber(History.settings and History.settings.idleDelay) or DEFAULT_IDLE_DELAY
    return math.max(1, math.min(10, math.floor(value + 0.5)))
end

local function Now()
    return GetTime and GetTime() or time()
end

local function IsHistoryHovered()
    if historyTooltipActive then return true end
    if attachedFrame and attachedFrame.IsMouseOver and attachedFrame:IsMouseOver() then return true end
    for _, tab in pairs(tabs) do
        if tab and tab.IsShown and tab:IsShown() and tab.IsMouseOver and tab:IsMouseOver() then return true end
    end
    return (filterDropdown and filterDropdown.IsMouseOver and filterDropdown:IsMouseOver())
        or (searchBox and searchBox.IsMouseOver and searchBox:IsMouseOver())
        or (customScroll and customScroll.IsMouseOver and customScroll:IsMouseOver())
        or (customScrollBar and customScrollBar.IsMouseOver and customScrollBar:IsMouseOver()) or false
end

local function SetWindowAlpha(alpha)
    if not attachedFrame then return end
    if opacityGroup and opacityGroup:IsPlaying() then
        local currentAlpha = attachedFrame:GetAlpha()
        opacityGroup:Stop()
        attachedFrame:SetAlpha(currentAlpha)
    end
    local currentAlpha = attachedFrame:GetAlpha()
    if math.abs(currentAlpha - alpha) < 0.01 then
        attachedFrame:SetAlpha(alpha)
        return
    end
    if opacityGroup and opacityAnimation then
        opacityTarget = alpha
        opacityAnimation:SetFromAlpha(currentAlpha)
        opacityAnimation:SetToAlpha(alpha)
        opacityAnimation:SetDuration(alpha < currentAlpha and IDLE_FADE_OUT_DURATION or IDLE_FADE_IN_DURATION)
        opacityGroup:Play()
    else
        attachedFrame:SetAlpha(alpha)
    end
end

local function CancelIdleFade()
    idleFadeToken = idleFadeToken + 1
end

local function ScheduleIdleFade(delay)
    if not (attachedFrame and attachedFrame:IsShown() and History.settings
        and History.settings.enabled == true and History.settings.fadeWhenIdle == true) then return end
    CancelIdleFade()
    local token = idleFadeToken
    local revealDelay = math.max(0, newLootRevealUntil - Now())
    delay = math.max(tonumber(delay) or GetIdleDelay(), revealDelay)
    local function FadeIfIdle()
        if token ~= idleFadeToken or not attachedFrame or not attachedFrame:IsShown()
            or not History.settings or History.settings.enabled ~= true
            or History.settings.fadeWhenIdle ~= true then return end
        local now = Now()
        if IsHistoryHovered() then
            lastHistoryInteraction = now
            SetWindowAlpha(1)
            if C_Timer and C_Timer.After then ScheduleIdleFade(GetIdleDelay()) end
            return
        end
        if now < newLootRevealUntil then
            ScheduleIdleFade(newLootRevealUntil - now)
            return
        end
        local remainingIdleDelay = GetIdleDelay() - (now - lastHistoryInteraction)
        if remainingIdleDelay > 0 then
            ScheduleIdleFade(remainingIdleDelay)
            return
        end
        SetWindowAlpha(GetIdleOpacity())
    end
    if C_Timer and C_Timer.After then C_Timer.After(delay, FadeIfIdle)
    else FadeIfIdle() end
end

function History:RefreshWindowOpacity()
    if not attachedFrame then return end
    CancelIdleFade()
    if not (History.settings and History.settings.enabled == true
        and History.settings.fadeWhenIdle == true) then
        SetWindowAlpha(1)
    elseif IsHistoryHovered() or Now() < newLootRevealUntil then
        if IsHistoryHovered() then lastHistoryInteraction = Now() end
        SetWindowAlpha(1)
        ScheduleIdleFade(GetIdleDelay())
    else
        SetWindowAlpha(GetIdleOpacity())
    end
end

local function OnHistoryMouseEnter()
    lastHistoryInteraction = Now()
    CancelIdleFade()
    SetWindowAlpha(1)
end

local function OnHistoryMouseLeave()
    lastHistoryInteraction = Now()
    ScheduleIdleFade(GetIdleDelay())
end

local function HookIdleMouse(frame)
    if not (frame and frame.HookScript) or frame.ztHistoryIdleHooks then return end
    frame.ztHistoryIdleHooks = true
    frame:HookScript('OnEnter', OnHistoryMouseEnter)
    frame:HookScript('OnLeave', OnHistoryMouseLeave)
end

local function SetupWindowOpacity(frame)
    opacityGroup, opacityAnimation = nil, nil
    if frame.CreateAnimationGroup then
        opacityGroup = frame:CreateAnimationGroup()
        opacityAnimation = opacityGroup:CreateAnimation('Alpha')
        opacityAnimation:SetDuration(IDLE_FADE_IN_DURATION)
        opacityGroup:SetScript('OnFinished', function()
            if attachedFrame and attachedFrame:IsShown() then
                attachedFrame:SetAlpha(opacityTarget)
            end
        end)
    end

    HookIdleMouse(frame)
    frame:HookScript('OnShow', function()
        newLootRevealUntil = 0
        lastHistoryInteraction = Now()
        SetWindowAlpha(1)
        ScheduleIdleFade(GetIdleDelay())
    end)
    frame:HookScript('OnHide', function()
        CancelIdleFade()
        newLootRevealUntil = 0
        historyTooltipActive = false
        SetWindowAlpha(1)
    end)
    for _, tab in pairs(tabs) do
        HookIdleMouse(tab)
    end
    if GameTooltip and GameTooltip.HookScript and not historyTooltipHooked then
        GameTooltip:HookScript('OnHide', function()
            if not historyTooltipActive then return end
            historyTooltipActive = false
            OnHistoryMouseLeave()
        end)
        historyTooltipHooked = true
    end
end

local function NormalizeFrameStrata(value)
    for _, option in ipairs(frameStrataOptions) do
        if option.value == value then return value end
    end
    return 'DIALOG'
end

local function ApplyFrameStrata()
    if not attachedFrame then return end
    if History.settings and History.settings.enabled == true then
        History.settings.historyStrata = NormalizeFrameStrata(History.settings.historyStrata)
        attachedFrame:SetFrameStrata(History.settings.historyStrata)
    elseif nativeFrameStrata then
        attachedFrame:SetFrameStrata(nativeFrameStrata)
    end
end

local function GetHighestChildFrameLayer(root)
    local highestStrata = root:GetFrameStrata()
    local highestStrataRank = frameStrataOrder[highestStrata] or 0
    local highestLevel = root:GetFrameLevel()

    local function Visit(parent)
        for _, child in ipairs({parent:GetChildren()}) do
            local strata = child:GetFrameStrata()
            local strataRank = frameStrataOrder[strata] or 0
            local level = child:GetFrameLevel()
            if strataRank > highestStrataRank then
                highestStrata = strata
                highestStrataRank = strataRank
                highestLevel = level
            elseif strataRank == highestStrataRank then
                highestLevel = math.max(highestLevel, level)
            end
            Visit(child)
        end
    end

    Visit(root)
    return highestStrata, highestLevel
end

local function HasActiveFilters()
    return currentSource ~= 'all' or currentQuality ~= -1 or searchText ~= ''
end

local function UpdateFilterResetButton(historyShown)
    if filterResetButton then
        filterResetButton:SetShown(historyShown and HasActiveFilters())
    end
end

local function SafeText(value)
    return type(value) == 'string' and value or ''
end

local function QualityName(index)
    if index == -1 then return 'All quality' end
    if index >= MISCELLANEOUS_QUALITY and index <= HIGHEST_MISCELLANEOUS_QUALITY then
        return 'Miscellaneous'
    end
    return _G['ITEM_QUALITY' .. index .. '_DESC'] or tostring(index)
end

local function RelativeTime(timestamp)
    local elapsed = math.max(0, time() - (tonumber(timestamp) or time()))
    if elapsed < 60 then return 'now' end
    if elapsed < 3600 then return math.floor(elapsed / 60) .. 'm' end
    if elapsed < 86400 then return math.floor(elapsed / 3600) .. 'h' end
    return math.floor(elapsed / 86400) .. 'd'
end

local function ItemMergeIdentity(entry)
    -- Group-roll wins and their personal award notifications stay separate.
    if not entry or entry.kind ~= 'personal' or entry.rollAward == true
        or entry.dropKey or entry.rolls or entry.winner or entry.playerRollState ~= nil
        or entry.source == 'Group roll' or type(entry.link) ~= 'string' then return nil end
    -- Hyperlinks can carry different suffix/bonus fields for the same base
    -- item, so use the stable item ID for pickup grouping.
    local itemID = entry.link:match('item:(%d+)')
    return itemID and ('item:' .. itemID) or nil
end

local function DisplayKey(entry)
    if entry and entry.isMerged then return entry.mergeKey end
    return entry
end

local function IsCompactStyle()
    return History.settings and History.settings.historyStyle == 'COMPACT'
end

local function BaseRowHeight()
    return IsCompactStyle() and 32 or 58
end

local function ClassColor(classFile)
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if not color then return '|cffffffff' end
    return ('|cff%02x%02x%02x'):format((color.r or 1) * 255, (color.g or 1) * 255, (color.b or 1) * 255)
end

local function Matches(entry, source, quality, query)
    if source ~= 'all' and entry.kind ~= source then return false end
    if quality == MISCELLANEOUS_QUALITY then
        if entry.quality ~= 6 and entry.quality ~= 7 and entry.quality ~= 8 then return false end
    elseif quality ~= -1 and entry.quality ~= quality then
        return false
    end
    if query == '' then return true end
    query = query:lower()
    local terms = {SafeText(entry.name), SafeText(entry.source), SafeText(entry.zone),
        SafeText(entry.winner), SafeText(entry.link)}
    for _, roll in ipairs(entry.rolls or {}) do
        terms[#terms + 1] = SafeText(roll.name)
        if roll.roll then terms[#terms + 1] = tostring(roll.roll) end
    end
    local haystack = table.concat(terms, '\n'):lower()
    return haystack:find(query, 1, true) ~= nil
end

function History:GetVisibleRecords(source, quality, query)
    local ordered, result = {}, {}
    for index, entry in ipairs(self.records or {}) do
        if type(entry) == 'table' then
            ordered[#ordered + 1] = {entry = entry, index = index}
        end
    end
    table.sort(ordered, function(a, b)
        if a.entry.timestamp == b.entry.timestamp then return a.index > b.index end
        return (a.entry.timestamp or 0) > (b.entry.timestamp or 0)
    end)

    local canMerge = self.settings and self.settings.mergeSameItems == true
    local index = 1
    while index <= #ordered do
        local record = ordered[index]
        local firstRecord = record.entry
        local identity = canMerge and ItemMergeIdentity(firstRecord)
        local mergedEvents
        if identity then
            mergedEvents = {firstRecord}
            local candidateIndex = index + 1
            while candidateIndex <= #ordered
                and ItemMergeIdentity(ordered[candidateIndex].entry) == identity do
                mergedEvents[#mergedEvents + 1] = ordered[candidateIndex].entry
                candidateIndex = candidateIndex + 1
            end
        end

        if mergedEvents and #mergedEvents > 1 then
            local mergedView = {}
            for key, value in pairs(firstRecord) do mergedView[key] = value end
            local totalQuantity = 0
            for _, event in ipairs(mergedEvents) do
                totalQuantity = totalQuantity + math.max(1, tonumber(event.quantity) or 1)
            end
            mergedView.isMerged = true
            mergedView.eventCount = #mergedEvents
            mergedView.quantity = totalQuantity
            mergedView.events = mergedEvents
            -- The oldest event keeps the row's expansion identity stable as
            -- new identical pickups extend this adjacent run at the top.
            mergedView.mergeKey = mergedEvents[#mergedEvents]
            local matches = false
            for _, event in ipairs(mergedEvents) do
                if Matches(event, source or 'all', quality or -1, query or '') then
                    matches = true
                    break
                end
            end
            if matches then result[#result + 1] = mergedView end
            index = index + #mergedEvents
        else
            if Matches(firstRecord, source or 'all', quality or -1, query or '') then
                result[#result + 1] = firstRecord
            end
            index = index + 1
        end
    end
    return result
end

local function RollDescription(roll)
    local state = roll.state
    local function IsState(name, fallback)
        return (states[name] ~= nil and state == states[name]) or state == fallback
    end
    if IsState('NeedMainSpec', 0) or IsState('NeedOffSpec', 1) then
        return 'lootroll-icon-need', IsState('NeedOffSpec', 1) and 'Need (off spec)' or 'Need'
    elseif IsState('Transmog', 2) then
        return 'lootroll-icon-transmog', 'Transmog'
    elseif IsState('Greed', 3) then
        return 'lootroll-icon-greed', 'Greed'
    elseif IsState('Pass', 5) then
        return 'lootroll-icon-pass', 'Pass'
    elseif IsState('Disenchant', 6) then
        return nil, 'Disenchant'
    elseif IsState('NoRoll', 4) then
        return nil, 'Waiting'
    end
    return nil, 'Unknown roll'
end

local function RollTooltipIcon(state)
    local _, choice = RollDescription({state = state})
    if choice == 'Need' or choice == 'Need (off spec)' then
        return '|TInterface\\Buttons\\UI-GroupLoot-Dice-Up:16:16|t'
    elseif choice == 'Greed' then
        return '|TInterface\\Buttons\\UI-GroupLoot-Coin-Up:16:16|t'
    elseif choice == 'Disenchant' then
        return '|TInterface\\Buttons\\UI-GroupLoot-DE-Up:16:16|t'
    elseif choice == 'Pass' then
        return '|TInterface\\Buttons\\UI-GroupLoot-Pass-Up:16:16|t'
    elseif choice == 'Transmog' then
        return '|A:lootroll-toast-icon-transmog-up:16:16|a'
    end
    return ''
end

local ROLL_TOOLTIP_ICON_COLUMN = 19
local ROLL_TOOLTIP_VALUE_COLUMN = 26
local ROLL_TOOLTIP_NAME_GAP = 2
local ROLL_TOOLTIP_FALLBACK_NAME_WIDTH = 220
local ROLL_TOOLTIP_HORIZONTAL_PADDING = 24
local PERSISTED_ROW_ALPHA = 0.80
local PERSISTED_BACKGROUND_ALPHA = 0.65

local function ClearRollTooltipColumns()
    for _, columns in ipairs(rollTooltipColumns) do
        columns.value:Hide()
        columns.name:Hide()
    end
    if GameTooltip and GameTooltip.SetMinimumWidth then
        GameTooltip:SetMinimumWidth(0)
    end
end

local function EnsureRollTooltipCleanupHook()
    if rollTooltipCleanupHooked or not (GameTooltip and GameTooltip.HookScript) then return end
    GameTooltip:HookScript('OnHide', ClearRollTooltipColumns)
    rollTooltipCleanupHooked = true
end

local function GetRollTooltipColumns(index, lineText)
    local columns = rollTooltipColumns[index]
    if not columns then
        columns = {
            value = GameTooltip:CreateFontString(nil, 'OVERLAY'),
            name = GameTooltip:CreateFontString(nil, 'OVERLAY'),
        }
        rollTooltipColumns[index] = columns
    end

    for _, fontString in ipairs({columns.value, columns.name}) do
        fontString:ClearAllPoints()
        if lineText.GetFontObject and fontString.SetFontObject then
            fontString:SetFontObject(lineText:GetFontObject())
        end
        fontString:SetWordWrap(false)
    end

    columns.value:SetWidth(ROLL_TOOLTIP_VALUE_COLUMN)
    columns.value:SetJustifyH('LEFT')
    columns.value:SetPoint('LEFT', lineText, 'LEFT', ROLL_TOOLTIP_ICON_COLUMN, 0)

    columns.name:SetJustifyH('LEFT')
    columns.name:SetPoint('LEFT', lineText, 'LEFT',
        ROLL_TOOLTIP_ICON_COLUMN + ROLL_TOOLTIP_VALUE_COLUMN + ROLL_TOOLTIP_NAME_GAP, 0)
    return columns
end

local function RollSortPriority(roll)
    local _, choice = RollDescription(roll)
    if choice == 'Waiting' then return 1 end
    if choice == 'Need' or choice == 'Need (off spec)' then return 2 end
    if choice == 'Transmog' then return 3 end
    if choice == 'Greed' then return 4 end
    if choice == 'Disenchant' then return 5 end
    if choice == 'Pass' then return 6 end
    return 7
end

local function RollValuePriority(choice)
    if choice == 'Need' or choice == 'Need (off spec)' then return 1 end
    if choice == 'Transmog' then return 2 end
    if choice == 'Greed' or choice == 'Disenchant' then return 3 end
end

local function SetRollRow(row, entry)
    row.PlayerRoll:Hide()
    row.AllPassedInfo:Hide()
    row.WinningRollInfo:Hide()
    row.PendingRollInfo:Hide()
    if row.WinningRollInfo.WinningRoll then row.WinningRollInfo.WinningRoll:SetText('') end
    if row.PendingRollInfo.WaitAnim then row.PendingRollInfo.WaitAnim:Stop() end
    if row.PendingRollInfo.WaitDot1 then row.PendingRollInfo.WaitDot1:Hide() end
    if row.PendingRollInfo.WaitDot2 then row.PendingRollInfo.WaitDot2:Hide() end
    if row.PendingRollInfo.CurrentWinnerText then row.PendingRollInfo.CurrentWinnerText:SetText('') end

    if entry.kind ~= 'group' then
        return
    end

    if entry.playerRollState ~= nil and row.PlayerRoll.PlayerRollIcon then
        local atlas
        if entry.playerRollState == states.NeedMainSpec or entry.playerRollState == states.NeedOffSpec
            or entry.playerRollState == 0 or entry.playerRollState == 1 then
            atlas = 'lootroll-rollicon-yourolled-need'
        elseif entry.playerRollState == states.Transmog or entry.playerRollState == 2 then
            atlas = 'lootroll-rollicon-yourolled-transmog'
        elseif entry.playerRollState == states.Greed or entry.playerRollState == 3 then
            atlas = 'lootroll-rollicon-yourolled-greed'
        end
        if atlas then row.PlayerRoll.PlayerRollIcon:SetAtlas(atlas); row.PlayerRoll:Show() end
    end

    if entry.allPassed then
        row.AllPassedInfo:Show()
    elseif not entry.winner and entry.currentLeader and entry.currentLeader.name then
        row.PendingRollInfo:Show()
        local text = entry.isTied and (LOOT_HISTORY_ROLL_TIE or 'Roll tie')
            or entry.currentLeader.name
        if entry.currentLeader.roll then text = text .. ' (' .. entry.currentLeader.roll .. ')' end
        row.PendingRollInfo.CurrentWinnerText:SetText(text)
    end
end

local function AddPickupTooltipDetails(entry)
    if entry.source then GameTooltip:AddLine('Source: ' .. entry.source, 0.75, 0.75, 0.75) end
    if entry.zone and entry.zone ~= entry.source then
        GameTooltip:AddLine('Location: ' .. entry.zone, 0.75, 0.75, 0.75)
    end
    local timestamp = tonumber(entry.timestamp)
    if timestamp then
        GameTooltip:AddLine('Received: ' .. date('%Y-%m-%d %H:%M:%S', timestamp) .. '  (' .. RelativeTime(timestamp) .. ')',
            0.75, 0.75, 0.75)
    end
end

local function Tooltip(itemButton, entry)
    if not entry.link or not GameTooltip then return end
    ClearRollTooltipColumns()
    OnHistoryMouseEnter()
    GameTooltip:SetOwner(itemButton, 'ANCHOR_RIGHT')
    GameTooltip:SetHyperlink(entry.link)
    if not entry.isMerged then AddPickupTooltipDetails(entry) end
    historyTooltipActive = true
    GameTooltip:Show()
end

local function RollTooltip(owner, entry)
    if not (GameTooltip and entry and entry.kind == 'group') then return false end
    ClearRollTooltipColumns()
    EnsureRollTooltipCleanupHook()
    OnHistoryMouseEnter()
    GameTooltip:SetOwner(owner, 'ANCHOR_RIGHT')
    if GameTooltip.ClearLines then GameTooltip:ClearLines() end
    local quality = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[entry.quality]
    GameTooltip:SetText(SafeText(entry.name), quality and quality.r or 1,
        quality and quality.g or 1, quality and quality.b or 1)

    local rollCount = 0
    local hasSelfRoll = false
    local winnerDisplayed = false
    local rolls = {}
    local valuePriority
    for _, roll in ipairs(entry.rolls or {}) do
        local _, choice = RollDescription(roll)
        if entry.allPassed and (not roll.state or choice == 'Unknown roll') then choice = 'Pass' end
        if roll.isSelf and choice ~= 'Waiting' and choice ~= 'Unknown roll' then hasSelfRoll = true end
        if choice ~= 'Waiting' and choice ~= 'Unknown roll' then
            rolls[#rolls + 1] = {roll = roll, choice = choice}
            local priority = RollValuePriority(choice)
            if priority and (not valuePriority or priority < valuePriority) then valuePriority = priority end
        end
    end
    if entry.playerRollState ~= nil and not hasSelfRoll then
        local _, choice = RollDescription({state = entry.playerRollState})
        if choice ~= 'Waiting' and choice ~= 'Unknown roll' then
            local playerName = UnitName and SafeText(UnitName('player')) or ''
            if playerName == '' then playerName = 'You' end
            local playerClass
            if UnitClass then local _, class = UnitClass('player'); playerClass = class end
            local roll = {state = entry.playerRollState, roll = tonumber(entry.playerRoll),
                name = playerName, class = playerClass, isSelf = true, isWinner = entry.winnerIsSelf}
            rolls[#rolls + 1] = {roll = roll, choice = choice}
            local priority = RollValuePriority(choice)
            if priority and (not valuePriority or priority < valuePriority) then valuePriority = priority end
            hasSelfRoll = true
        end
    end
    table.sort(rolls, function(a, b)
        -- Lua's sort comparator must be a strict ordering. Defensive nil
        -- handling also protects older clients' sort implementation from
        -- malformed records while keeping the ordering deterministic.
        if a == b then return false end
        if a == nil then return false end
        if b == nil then return true end
        local rollA, rollB = a.roll, b.roll
        local priorityA, priorityB = RollSortPriority(rollA), RollSortPriority(rollB)
        if priorityA ~= priorityB then return priorityA < priorityB end
        local valueA, valueB = tonumber(rollA.roll), tonumber(rollB.roll)
        if valueA ~= valueB then
            if valueA == nil then return false end
            if valueB == nil then return true end
            return valueA > valueB
        end
        return SafeText(rollA.name) < SafeText(rollB.name)
    end)

    local maxNameWidth = 0
    for _, result in ipairs(rolls) do
        local roll, choice = result.roll, result.choice
        local iconState = roll.state
        if not iconState and choice == 'Pass' then iconState = states.Pass or 5 end
        local name = SafeText(roll.name)
        if roll.isSelf then
            hasSelfRoll = true
        end
        local icon = RollTooltipIcon(iconState)
        GameTooltip:AddLine(icon ~= '' and icon or ' ')
        local lineIndex = GameTooltip:NumLines()
        local lineText = _G['GameTooltipTextLeft' .. lineIndex]
        local numericRoll = tonumber(roll.roll)
        local showRollValue = numericRoll ~= nil and RollValuePriority(choice) == valuePriority
        local valueColumn = showRollValue and ('|cffffd100%d|r'):format(numericRoll) or ''
        local nameColumn = ClassColor(roll.class) .. name .. '|r'
        local isWinner = roll.isWinner == true or (entry.winner and roll.name == entry.winner)
        if isWinner then
            nameColumn = nameColumn .. ' |A:lootroll-icon-checkmark:16:16|a'
            winnerDisplayed = true
        end

        if lineText then
            local columns = GetRollTooltipColumns(rollCount + 1, lineText)
            columns.value:SetText(valueColumn)
            columns.value:Show()
            columns.name:SetText(nameColumn)
            -- Forever can protect the measured width when the font string is anchored to GameTooltip.
            local nameWidth = columns.name:GetStringWidth()
            if (issecretvalue and issecretvalue(nameWidth)) or type(nameWidth) ~= 'number' then
                nameWidth = ROLL_TOOLTIP_FALLBACK_NAME_WIDTH
            else
                nameWidth = math.max(1, nameWidth + 2)
            end
            columns.name:SetWidth(nameWidth)
            columns.name:Show()
            maxNameWidth = math.max(maxNameWidth, nameWidth)
        end
        rollCount = rollCount + 1
    end
    if rollCount > 0 and GameTooltip.SetMinimumWidth then
        GameTooltip:SetMinimumWidth(ROLL_TOOLTIP_ICON_COLUMN + ROLL_TOOLTIP_VALUE_COLUMN
            + ROLL_TOOLTIP_NAME_GAP + maxNameWidth + ROLL_TOOLTIP_HORIZONTAL_PADDING)
    end
    if rollCount == 0 then
        if entry.allPassed then
            GameTooltip:AddLine(LOOT_HISTORY_ALL_PASSED or 'Everyone passed.', 1, 0.82, 0.2)
        elseif entry.winner then
            GameTooltip:AddLine('|A:lootroll-icon-checkmark:16:16|a  ' .. SafeText(entry.winner), 1, 0.82, 0.2)
            winnerDisplayed = true
        elseif not entry.winner and entry.currentLeader and entry.currentLeader.name then
            local leader = entry.currentLeader.name
            if entry.currentLeader.roll then leader = '|cffffd100' .. entry.currentLeader.roll .. '|r  ' .. leader end
            GameTooltip:AddLine(leader, 1, 1, 1)
        else
            GameTooltip:AddLine('Roll details are unavailable.', 0.75, 0.75, 0.75)
        end
    elseif entry.allPassed then
        GameTooltip:AddLine(LOOT_HISTORY_ALL_PASSED or 'Everyone passed.', 1, 0.82, 0.2)
    elseif not entry.winner and entry.currentLeader and entry.currentLeader.name then
        local leader = entry.currentLeader.name
        if entry.currentLeader.roll then leader = '|cffffd100' .. entry.currentLeader.roll .. '|r  ' .. leader end
        if entry.isTied then leader = leader .. ' — ' .. (LOOT_HISTORY_ROLL_TIE or 'Roll tie') end
        GameTooltip:AddLine(leader, 1, 1, 1)
    elseif entry.isTied then
        GameTooltip:AddLine(LOOT_HISTORY_ROLL_TIE or 'Roll tie', 1, 0.82, 0.2)
    end
    if entry.winner and rollCount > 0 and not winnerDisplayed then
        GameTooltip:AddLine('|A:lootroll-icon-checkmark:16:16|a  ' .. SafeText(entry.winner), 1, 0.82, 0.2)
    end
    AddPickupTooltipDetails(entry)
    historyTooltipActive = true
    GameTooltip:Show()
    return true
end

local function RowTooltip(owner, entry)
    if not (GameTooltip and entry) then return false end
    if RollTooltip(owner, entry) then return true end
    ClearRollTooltipColumns()
    GameTooltip:SetOwner(owner, 'ANCHOR_RIGHT')
    if entry.isMerged then
        GameTooltip:SetText(expandedEntry == DisplayKey(entry) and 'Click to collapse' or 'Click to expand')
    else
        GameTooltip:SetText(SafeText(entry.name))
        AddPickupTooltipDetails(entry)
    end
    historyTooltipActive = true
    GameTooltip:Show()
    return true
end

local function ToggleExpanded(entry)
    if not entry.isMerged then return end
    local key = DisplayKey(entry)
    if expandedEntry == key then expandedEntry = nil else expandedEntry = key end
    History:WindowChanged(false)
end

local function GetMergedEventRow(wrapper, index)
    wrapper.mergeEventRows = wrapper.mergeEventRows or {}
    local eventRow = wrapper.mergeEventRows[index]
    if not eventRow then
        eventRow = CreateFrame('Button', nil, wrapper)
        eventRow:SetHeight(MERGED_EVENT_ROW_HEIGHT)
        eventRow:EnableMouse(true)
        eventRow.background = eventRow:CreateTexture(nil, 'BACKGROUND')
        eventRow.background:SetAllPoints(eventRow)
        eventRow.background:SetColorTexture(0, 0, 0, 0.22)
        eventRow.name = eventRow:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
        eventRow.name:SetPoint('LEFT', eventRow, 'LEFT', 7, 0)
        eventRow.name:SetPoint('RIGHT', eventRow, 'RIGHT', -42, 0)
        eventRow.name:SetJustifyH('LEFT')
        eventRow.name:SetWordWrap(false)
        eventRow.quantity = eventRow:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
        eventRow.quantity:SetPoint('RIGHT', eventRow, 'RIGHT', -7, 0)
        eventRow.quantity:SetWidth(32)
        eventRow.quantity:SetJustifyH('RIGHT')
        eventRow:SetScript('OnEnter', function(self)
            OnHistoryMouseEnter()
            local event = self.ztLootEvent
            if not (GameTooltip and event) then return end
            historyTooltipActive = true
            GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
            GameTooltip:ClearLines()
            local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[tonumber(event.quality)]
            if color then GameTooltip:AddLine(SafeText(event.name), color.r, color.g, color.b)
            else GameTooltip:AddLine(SafeText(event.name), 1, 1, 1) end
            AddPickupTooltipDetails(event)
            GameTooltip:Show()
        end)
        eventRow:SetScript('OnLeave', function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        HookIdleMouse(eventRow)
        wrapper.mergeEventRows[index] = eventRow
    end
    eventRow:ClearAllPoints()
    eventRow:SetPoint('TOPLEFT', wrapper.row, 'BOTTOMLEFT', 14,
        -MERGED_EVENT_TOP_GAP - ((index - 1) * MERGED_EVENT_ROW_HEIGHT))
    eventRow:SetPoint('RIGHT', wrapper.row, 'RIGHT', -1, 0)
    return eventRow
end

local function RenderDetails(wrapper, entry)
    for _, eventRow in ipairs(wrapper.mergeEventRows or {}) do eventRow:Hide() end
    if not entry.isMerged or expandedEntry ~= DisplayKey(entry) then return end
    for index, event in ipairs(entry.events) do
        local eventRow = GetMergedEventRow(wrapper, index)
        eventRow.ztLootEvent = event
        eventRow.name:SetText(SafeText(event.name))
        local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[tonumber(event.quality)]
        if color then eventRow.name:SetTextColor(color.r or 1, color.g or 1, color.b or 1)
        else eventRow.name:SetTextColor(1, 1, 1) end
        eventRow.quantity:SetText('x' .. math.max(1, tonumber(event.quantity) or 1))
        eventRow:SetAlpha(wrapper.row.ztRecordAlpha or 1)
        eventRow:Show()
    end
end

local function EnsureMergedUpdatePulse(row)
    if row.ztMergePulseGroup or row.ztMergePulseUnavailable then return end
    local group = row:CreateAnimationGroup()
    local grow = group:CreateAnimation('Scale')
    if type(grow.SetScaleFrom) ~= 'function' or type(grow.SetScaleTo) ~= 'function' then
        row.ztMergePulseUnavailable = true
        return
    end
    grow:SetScaleFrom(1, 1)
    grow:SetScaleTo(1.045, 1.045)
    grow:SetDuration(0.09)
    grow:SetSmoothing('OUT')
    grow:SetOrigin('CENTER', 0, 0)
    grow:SetOrder(1)

    local settle = group:CreateAnimation('Scale')
    settle:SetScaleFrom(1.045, 1.045)
    settle:SetScaleTo(1, 1)
    settle:SetDuration(0.14)
    settle:SetSmoothing('IN_OUT')
    settle:SetOrigin('CENTER', 0, 0)
    settle:SetOrder(2)
    group:SetScript('OnFinished', function() row:SetScale(1) end)
    group:SetScript('OnStop', function() row:SetScale(1) end)
    row.ztMergePulseGroup = group
end

local function PlayMergedUpdatePulse(row)
    EnsureMergedUpdatePulse(row)
    local group = row.ztMergePulseGroup
    if not group then return end
    if group:IsPlaying() then group:Stop() end
    row:SetScale(1)
    group:Play()
end

local function RenderRow(wrapper, entry)
    wrapper.entry = entry
    local row = wrapper.row
    row:Show()
    local currentSessionEntry = History.IsCurrentSessionEntry and History:IsCurrentSessionEntry(entry) or false
    if entry.isMerged then
        for _, event in ipairs(entry.events or {}) do
            if History.IsCurrentSessionEntry and History:IsCurrentSessionEntry(event) then
                currentSessionEntry = true
                break
            end
        end
    end
    local rowAlpha = currentSessionEntry and 1 or PERSISTED_ROW_ALPHA
    row.ztRecordAlpha = rowAlpha
    if row.BackgroundArtFrame and row.BackgroundArtFrame.SetAlpha then
        row.BackgroundArtFrame:SetAlpha(currentSessionEntry and 1 or PERSISTED_BACKGROUND_ALPHA)
    end
    if row.ztFadeGroup and row.ztFadeGroup:IsPlaying() then
        if row.ztFade then row.ztFade:SetToAlpha(rowAlpha) end
    else
        row:SetAlpha(rowAlpha)
    end
    local compact = IsCompactStyle()
    local iconSize = compact and 26 or 48
    row:SetHeight(BaseRowHeight())
    row.Item:SetSize(iconSize, iconSize)
    row.Item:ClearAllPoints()
    row.Item:SetPoint('LEFT', row, 'LEFT', 8, 0)
    row.ItemName:ClearAllPoints()
    if compact then
        row.ItemName:SetPoint('LEFT', row.Item, 'RIGHT', 6, 0)
    else
        row.ItemName:SetPoint('TOPLEFT', row.Item, 'TOPRIGHT', 8, -5)
    end
    row.ItemName:SetHeight(compact and 16 or 30)
    if row.ItemName.SetJustifyV then row.ItemName:SetJustifyV('MIDDLE') end
    row.ItemName:SetWordWrap(not compact)
    if row.ItemName.SetMaxLines then row.ItemName:SetMaxLines(compact and 1 or 2) end
    row.ztTimestamp:ClearAllPoints()
    if compact then
        row.ztTimestamp:SetPoint('RIGHT', row, 'RIGHT', -8, 0)
        row.ztTimestamp:SetWidth(38)
        row.ztTimestamp:SetJustifyH('RIGHT')
    else
        row.ztTimestamp:SetPoint('BOTTOMLEFT', row, 'BOTTOMLEFT', iconSize + 12, 6)
        row.ztTimestamp:SetWidth(100)
        row.ztTimestamp:SetJustifyH('LEFT')
    end
    row.ztTimestamp:SetHeight(14)
    row.ztMergeCount:ClearAllPoints()
    if compact then
        row.ztMergeCount:SetPoint('RIGHT', row.ztTimestamp, 'LEFT', -4, 0)
        row.ztMergeCount:SetWidth(30)
    else
        row.ztMergeCount:SetPoint('TOPRIGHT', row, 'TOPRIGHT', -8, -5)
        row.ztMergeCount:SetWidth(40)
    end
    row.ztMergeCount:SetHeight(16)
    row.ztMergeCount:SetJustifyH('RIGHT')
    local isPersonal = entry.kind == 'personal'
    local displayQuantity = entry.isMerged and entry.quantity or (isPersonal and entry.quantity)
    if displayQuantity and tonumber(displayQuantity) and tonumber(displayQuantity) > 0 then
        row.ztMergeCount:Show()
    else
        row.ztMergeCount:Hide()
    end
    local displayEventCount = entry.isMerged and entry.quantity or (isPersonal and entry.quantity or nil)
    local displayKey = entry.isMerged and entry.mergeKey or (isPersonal and entry or nil)
    if displayKey and row.ztMergeKey == displayKey and displayEventCount
        and row.ztLastMergedQuantity and displayEventCount > row.ztLastMergedQuantity and entry.isMerged then
        PlayMergedUpdatePulse(row)
    end
    row.ztMergeKey = displayKey
    row.ztLastMergedQuantity = displayEventCount
    row.ztMergeCount:SetText(displayQuantity and ('x' .. displayQuantity) or '')
    if compact then
        local nameBoundary = row.ztTimestamp
        if row.ztMergeCount:IsShown() then nameBoundary = row.ztMergeCount end
        row.ItemName:SetPoint('RIGHT', nameBoundary, 'LEFT', -4, 0)
    elseif row.ztMergeCount:IsShown() then
        row.ItemName:SetPoint('RIGHT', row.ztMergeCount, 'LEFT', -4, 0)
    else
        row.ItemName:SetPoint('RIGHT', row, 'RIGHT', -8, 0)
    end

    row.ItemName:SetText(SafeText(entry.name))
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[entry.quality]
    if color then row.ItemName:SetVertexColor(color.r or 1, color.g or 1, color.b or 1)
    else row.ItemName:SetVertexColor(1, 1, 1) end
    row.Item.icon:SetTexture(entry.icon or 'Interface\\Icons\\INV_Misc_QuestionMark')
    if row.Item.Count then row.Item.Count:SetText('') end
    local quality = tonumber(entry.quality)
    if SetItemButtonQuality then SetItemButtonQuality(row.Item, quality or 0, entry.link) end
    -- The template's quality border has its own fixed dimensions; resizing the
    -- item button alone leaves that border at the default-style size.
    if row.Item.IconBorder then row.Item.IconBorder:SetSize(iconSize, iconSize) end
    row.ztTimestamp:SetText(RelativeTime(entry.timestamp))
    SetRollRow(row, entry)

    row:SetScript('OnShow', function() end)
    row:SetScript('OnHide', function() end)
    row:SetScript('OnEvent', function() end)
    row:UnregisterAllEvents()
    row:SetScript('OnEnter', function(self) RowTooltip(self, self.ztEntry) end)
    row:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
    HookIdleMouse(row)
    row:SetScript('OnMouseUp', function(self, button)
        if button == 'LeftButton' and self.ztEntry then ToggleExpanded(self.ztEntry) end
    end)
    row.ztEntry = entry
    row:EnableMouse(true)

    row.Item:SetScript('OnEnter', function(self)
        OnHistoryMouseEnter()
        if row.ztEntry then Tooltip(self, row.ztEntry) end
    end)
    row.Item:SetScript('OnLeave', function()
        if not (row:IsMouseOver() and RowTooltip(row, row.ztEntry)) and GameTooltip then
            GameTooltip:Hide()
        end
    end)
    HookIdleMouse(row.Item)
    row.Item:SetScript('OnClick', function(_, button)
        local currentEntry = row.ztEntry
        if IsModifiedClick and IsModifiedClick('CHATLINK') and currentEntry and currentEntry.link then
            if HandleModifiedItemClick then HandleModifiedItemClick(currentEntry.link)
            elseif ChatEdit_InsertLink then ChatEdit_InsertLink(currentEntry.link) end
        elseif button == 'LeftButton' then
            if row.ztEntry then ToggleExpanded(row.ztEntry) end
        end
    end)
    RenderDetails(wrapper, entry)
end

local function ListHeight(entry)
    local base = BaseRowHeight()
    if not entry.isMerged or expandedEntry ~= DisplayKey(entry) then return base end
    return base + MERGED_EVENT_TOP_GAP + #entry.events * MERGED_EVENT_ROW_HEIGHT + 4
end

local function CurrentList()
    return History:GetVisibleRecords(currentSource, currentQuality, searchText)
end

local function EnsureRowAnimations(row)
    if row.ztSlideGroup then return end

    local slideGroup = row:CreateAnimationGroup()
    local slide = slideGroup:CreateAnimation('Translation')
    slide:SetDuration(INSERT_SLIDE_DURATION)
    slide:SetSmoothing('OUT')
    slideGroup:SetScript('OnFinished', function(group)
        local wrapper = row:GetParent()
        row:ClearAllPoints()
        row:SetPoint('TOPLEFT', wrapper, 'TOPLEFT')
        group:Stop()
    end)

    local fadeGroup = row:CreateAnimationGroup()
    local fade = fadeGroup:CreateAnimation('Alpha')
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetStartDelay(INSERT_FADE_DELAY)
    fade:SetDuration(INSERT_FADE_DURATION)
    fade:SetSmoothing('IN')
    if fadeGroup.SetToFinalAlpha then fadeGroup:SetToFinalAlpha(true) end
    fadeGroup:SetScript('OnFinished', function() row:SetAlpha(row.ztRecordAlpha or 1) end)

    row.ztSlideGroup, row.ztSlide = slideGroup, slide
    row.ztFadeGroup, row.ztFade = fadeGroup, fade
end

local function ResetRowAnimations(wrapper)
    local row = wrapper.row
    if row.ztSlideGroup then row.ztSlideGroup:Stop() end
    if row.ztFadeGroup then row.ztFadeGroup:Stop() end
    if row.ztMergePulseGroup then row.ztMergePulseGroup:Stop() end
    row:SetAlpha(1)
    row:SetScale(1)
    row:ClearAllPoints()
    row:SetPoint('TOPLEFT', wrapper, 'TOPLEFT')
end

local function AnimateInsertedRow(wrapper, entry, animation)
    local row = wrapper.row
    if animation.newEntries[entry] then
        row:SetAlpha(0)
        row.ztFade:SetToAlpha(row.ztRecordAlpha or 1)
        row.ztFadeGroup:Play()
    elseif animation.incrementalMerges[entry] then
        -- The existing top row only gains a count; it does not occupy a new slot.
    elseif animation.existingEntries[entry] then
        row:SetPoint('TOPLEFT', wrapper, 'TOPLEFT', 0, animation.shift)
        row.ztSlide:SetOffset(0, -animation.shift)
        row.ztSlideGroup:Play()
    end
end

local function BuildInsertAnimation(list, arrivals, reset)
    if reset or type(arrivals) ~= 'table' or #arrivals == 0 then return nil end
    local scrollPosition = customScroll.GetScrollPercentage and customScroll:GetScrollPercentage() or 0
    if scrollPosition > 0.001 then return nil end

    local arrivalSet, newEntries, incrementalMerges = {}, {}, {}
    for _, entry in ipairs(arrivals) do arrivalSet[entry] = true end
    for _, entry in ipairs(list) do
        if entry.isMerged then
            local hasArrival, hasExistingEvent = false, false
            for _, event in ipairs(entry.events or {}) do
                if arrivalSet[event] then hasArrival = true else hasExistingEvent = true end
            end
            if hasArrival then
                if hasExistingEvent then incrementalMerges[entry] = true
                else newEntries[entry] = true end
            end
        elseif arrivalSet[entry] then
            newEntries[entry] = true
        end
    end

    local addedAtTop = 0
    local shift = 0
    for index, entry in ipairs(list) do
        if not newEntries[entry] then break end
        addedAtTop = addedAtTop + 1
        shift = shift + ListHeight(entry) + ROW_SPACING
    end
    if addedAtTop == 0 then return nil end

    local existingEntries = {}
    for index = addedAtTop + 1, #list do
        existingEntries[list[index]] = true
    end
    return {newEntries = newEntries, incrementalMerges = incrementalMerges,
        existingEntries = existingEntries, shift = shift}
end

local function RefreshList(reset, arrivals)
    if not (attachedFrame and customScroll and customProvider) then return end
    local list = CurrentList()
    activeInsertAnimation = BuildInsertAnimation(list, arrivals, reset)
    customProvider = CreateDataProvider(list)
    local scrollPolicy = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition
    if reset and ScrollBoxConstants then scrollPolicy = ScrollBoxConstants.DiscardScrollPosition end
    customScroll:SetDataProvider(customProvider, scrollPolicy)
    activeInsertAnimation = nil
    customEmpty:SetShown(#list == 0)
    if #list == 0 then
        customEmpty:SetText(History.active and 'No matching Loot Log entries.' or 'Loot Log recording is disabled.')
    end
end

function History:WindowChanged(reset, arrivals)
    if arrivals and #arrivals > 0 then expandedEntry = nil end
    if arrivals and #arrivals > 0 and History.settings and History.settings.restoreOnNewLoot == true
        and attachedFrame and attachedFrame:IsShown() then
        newLootRevealUntil = (GetTime and GetTime() or 0) + NEW_LOOT_REVEAL_DURATION
        SetWindowAlpha(1)
        ScheduleIdleFade(NEW_LOOT_REVEAL_DURATION)
    end
    if attachedFrame and attachedFrame:IsShown() and attachedFrame.ztView == 'history' then
        RefreshList(reset, arrivals)
    end
end

local function ApplyView(frame, key)
    if key == 'history' and not (History.settings and History.settings.enabled == true) then
        key = 'native'
    end
    if key ~= 'history' and key ~= 'native' then key = 'history' end
    frame.ztView = key
    local isHistory = key == 'history'
    if historyHelpFrame and not isHistory then historyHelpFrame:Hide() end
    frame.ScrollBox:SetShown(not isHistory)
    frame.ScrollBar:SetShown(not isHistory)
    frame.EncounterDropdown:SetShown(not isHistory)
    frame.Timer:SetShown(not isHistory)
    frame.NoInfoString:SetShown(not isHistory and frame.NoInfoString:IsShown())
    customScroll:SetShown(isHistory)
    customScrollBar:SetShown(isHistory)
    if historyInfoButton then historyInfoButton:SetShown(isHistory) end
    filterDropdown:SetShown(isHistory)
    searchBox:SetShown(isHistory)
    UpdateFilterResetButton(isHistory)
    customEmpty:SetShown(false)
    if tabs.history then tabs.history:SetChecked(isHistory) end
    if tabs.native then tabs.native:SetChecked(not isHistory) end
    if isHistory then
        if frame.PerfectAnimFrame then
            if frame.PerfectAnimFrame.StopPerfectRollAnim then frame.PerfectAnimFrame:StopPerfectRollAnim() end
            frame.PerfectAnimFrame:Hide()
        end
        frame.TitleContainer.TitleText:SetText('Loot Log')
        RefreshList(false)
    else
        frame.TitleContainer.TitleText:SetText(LOOT_ROLLS or 'Loot Rolls')
        -- Let Blizzard decide whether its list or its native empty state is visible.
        if frame.SetInfoShown then frame:SetInfoShown(frame:GetSelectedEncounterID() ~= nil) end
    end
end

local function SetSourceFilter(source)
    currentSource = source
    UpdateFilterResetButton(attachedFrame and attachedFrame.ztView == 'history')
    RefreshList(true)
end

local function SetQualityFilter(quality)
    if quality >= MISCELLANEOUS_QUALITY and quality <= HIGHEST_MISCELLANEOUS_QUALITY then
        quality = MISCELLANEOUS_QUALITY
    end
    currentQuality = quality
    UpdateFilterResetButton(attachedFrame and attachedFrame.ztView == 'history')
    RefreshList(true)
end

local function ResetFilters()
    currentSource, currentQuality, searchText = 'all', -1, ''
    if searchBox then searchBox:SetText('') end
    UpdateFilterResetButton(attachedFrame and attachedFrame.ztView == 'history')
    RefreshList(true)
end

local function ShowClearHistoryConfirmation()
    StaticPopup_Show('ZTWEAKS_CLEAR_LOOT_HISTORY')
end

local function AddLegacyFilterRadio(level, label, checked, callback)
    UIDropDownMenu_AddButton({text = label, checked = checked, func = callback}, level)
end

local function SetupFilterMenuModern(dropdown)
    dropdown:SetupMenu(function(_, root)
        local sourceMenu = root:CreateButton('Loot source')
        local sourceOptions = {
            {'All entries', 'all'},
            {'Personal loot', 'personal'},
            {'Group rolls', 'group'},
        }
        for _, option in ipairs(sourceOptions) do
            local label, value = option[1], option[2]
            sourceMenu:CreateRadio(label,
                function() return currentSource == value end,
                function() SetSourceFilter(value) end)
        end

        local qualityMenu = root:CreateButton('Item quality')
        for index = -1, MISCELLANEOUS_QUALITY do
            local quality = index
            qualityMenu:CreateRadio(QualityName(quality),
                function() return currentQuality == quality end,
                function() SetQualityFilter(quality) end)
        end

        root:CreateDivider()
        root:CreateButton('Clear History...', ShowClearHistoryConfirmation)
    end)
end

local function SetupFilterMenuLegacy(dropdown)
    UIDropDownMenu_Initialize(dropdown, function(_, level, menuList)
        if level == 2 and menuList == 'source' then
            AddLegacyFilterRadio(level, 'All entries', currentSource == 'all', function() SetSourceFilter('all') end)
            AddLegacyFilterRadio(level, 'Personal loot', currentSource == 'personal', function() SetSourceFilter('personal') end)
            AddLegacyFilterRadio(level, 'Group rolls', currentSource == 'group', function() SetSourceFilter('group') end)
        elseif level == 2 and menuList == 'quality' then
            for index = -1, MISCELLANEOUS_QUALITY do
                local quality = index
                AddLegacyFilterRadio(level, QualityName(quality), currentQuality == quality,
                    function() SetQualityFilter(quality) end)
            end
        elseif level == 1 then
            UIDropDownMenu_AddButton({text = 'Loot source', hasArrow = true,
                menuList = 'source', notCheckable = true}, level)
            UIDropDownMenu_AddButton({text = 'Item quality', hasArrow = true,
                menuList = 'quality', notCheckable = true}, level)
            UIDropDownMenu_AddButton({text = ' ', isTitle = true, notCheckable = true}, level)
            UIDropDownMenu_AddButton({text = 'Clear History...', notCheckable = true,
                func = ShowClearHistoryConfirmation}, level)
        end
    end)
end

local function CreateFilterDropdown(frame)
    local template
    if type(DoesTemplateExist) == 'function' then
        if DoesTemplateExist('WowStyle1FilterDropdownTemplate') then
            template = 'WowStyle1FilterDropdownTemplate'
        elseif DoesTemplateExist('WowStyle1DropdownTemplate') then
            template = 'WowStyle1DropdownTemplate'
        end
    end

    local ok, dropdown = pcall(CreateFrame, 'DropdownButton', nil, frame, template)
    if not ok and ((C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn) then
        if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, 'Blizzard_Menu')
        else pcall(LoadAddOn, 'Blizzard_Menu') end
        ok, dropdown = pcall(CreateFrame, 'DropdownButton', nil, frame, template)
    end

    local useModernMenu = ok and dropdown and type(dropdown.SetupMenu) == 'function'
    if not useModernMenu then
        dropdown = CreateFrame('Frame', nil, frame, 'UIDropDownMenuTemplate')
        UIDropDownMenu_SetWidth(dropdown, 75)
        UIDropDownMenu_SetText(dropdown, FILTER or 'Filter')
    else
        local label = dropdown.Text or (dropdown.GetFontString and dropdown:GetFontString())
        if not label then label = dropdown:CreateFontString(nil, 'OVERLAY', 'GameFontNormal') end
        if dropdown.OverrideText then pcall(dropdown.OverrideText, dropdown, FILTER or 'Filter') end
        label:ClearAllPoints()
        label:SetPoint('CENTER', dropdown, 'CENTER', 0, 0)
        if label.SetJustifyH then label:SetJustifyH('CENTER') end
        label:SetText(FILTER or 'Filter')
    end

    dropdown:SetSize(75, 20)
    dropdown:SetPoint('RIGHT', frame, 'TOPRIGHT', -9, -43)
    if not useModernMenu and UIDropDownMenu_JustifyText then UIDropDownMenu_JustifyText(dropdown, 'CENTER') end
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
    filterResetButton = CreateFrame('Button', nil, dropdown, resetTemplate)
    filterResetButton:SetSize(23, 23)
    if not resetTemplate then
        local normal = filterResetButton:CreateTexture(nil, 'ARTWORK')
        normal:SetAtlas('auctionhouse-ui-filter-redx')
        normal:SetAllPoints(filterResetButton)
        local highlight = filterResetButton:CreateTexture(nil, 'HIGHLIGHT')
        highlight:SetAtlas('auctionhouse-ui-filter-redx')
        highlight:SetAlpha(0.4)
        highlight:SetAllPoints(filterResetButton)
    end
    filterResetButton:SetPoint('CENTER', dropdown, 'TOPRIGHT', -3, 0)
    local topFrameStrata, topFrameLevel = GetHighestChildFrameLayer(frame)
    filterResetButton:SetFrameStrata(topFrameStrata)
    filterResetButton:SetFrameLevel(topFrameLevel + 10)
    filterResetButton:SetHitRectInsets(-2, -2, -2, -2)
    filterResetButton:SetScript('OnClick', function()
        ResetFilters()
        if dropdown.CloseMenu then dropdown:CloseMenu()
        elseif CloseDropDownMenus then CloseDropDownMenus() end
    end)
    HookIdleMouse(filterResetButton)

    if useModernMenu then SetupFilterMenuModern(dropdown)
    else SetupFilterMenuLegacy(dropdown) end
    filterDropdown = dropdown
end

local function SetupFilterControls(frame)
    searchBox = CreateFrame('EditBox', nil, frame, 'SearchBoxTemplate')
    searchBox:SetAutoFocus(false)
    searchBox:SetHeight(22)
    searchBox:SetPoint('TOPLEFT', frame, 'TOPLEFT', 20, -32)
    if searchBox.Instructions then searchBox.Instructions:SetText(SEARCH or 'Search') end
    local function UpdateSearchPlaceholder(self)
        if SearchBoxTemplate_OnTextChanged then SearchBoxTemplate_OnTextChanged(self) end
        if self.Instructions then
            self.Instructions:SetShown((self:GetText() or '') == '' and not self:HasFocus())
        end
    end
    searchBox:SetScript('OnTextChanged', function(self)
        UpdateSearchPlaceholder(self)
        searchText = self:GetText() or ''
        UpdateFilterResetButton(attachedFrame and attachedFrame.ztView == 'history')
        RefreshList(true)
    end)
    searchBox:HookScript('OnEditFocusGained', UpdateSearchPlaceholder)
    searchBox:HookScript('OnEditFocusLost', UpdateSearchPlaceholder)
    UpdateSearchPlaceholder(searchBox)

    CreateFilterDropdown(frame)
    HookIdleMouse(searchBox)
    HookIdleMouse(filterDropdown)
    searchBox:SetPoint('RIGHT', filterDropdown, 'LEFT', -4, 0)

    StaticPopupDialogs.ZTWEAKS_CLEAR_LOOT_HISTORY = {
        text = 'Clear zTweaks Loot Log for this character? Blizzard Loot Rolls history will remain unchanged.',
        button1 = CLEAR or 'Clear', button2 = CANCEL or 'Cancel', timeout = 0,
        whileDead = true, hideOnEscape = true, preferredIndex = 3,
        OnAccept = function() expandedEntry = nil; History:Clear() end,
    }
    UpdateFilterResetButton(false)
end

local function CreateList(frame)
    customScroll = CreateFrame('Frame', nil, frame, 'WowScrollBoxList')
    -- Extend the list viewport leftward so each row's visible border aligns
    -- with the search field; the fixed-width rows then also clear the scrollbar.
    customScroll:SetPoint('TOPLEFT', searchBox, 'BOTTOMLEFT', -12, -8)
    customScroll:SetPoint('BOTTOMRIGHT', frame.ScrollBox, 'BOTTOMRIGHT')
    customScrollBar = CreateFrame('EventFrame', nil, frame, 'MinimalScrollBar')
    customScrollBar:SetPoint('TOPLEFT', customScroll, 'TOPRIGHT', 3, 2)
    customScrollBar:SetPoint('BOTTOMLEFT', customScroll, 'BOTTOMRIGHT', 0, 3)
    HookIdleMouse(customScroll)
    HookIdleMouse(customScrollBar)
    local view = CreateScrollBoxListLinearView(7, 7, 7, 7, 8)
    view:SetElementFactory(function(factory)
        factory('Frame', function(wrapper, entry)
            local previousKey = wrapper.entryKey
            if not wrapper.row then
                wrapper.row = CreateFrame('Frame', nil, wrapper, 'LootHistoryElementTemplate')
                wrapper.row:SetSize(218, 58)
                wrapper.row:SetPoint('TOPLEFT', wrapper, 'TOPLEFT')
                EnsureRowAnimations(wrapper.row)
                wrapper.row.ztTimestamp = wrapper.row:CreateFontString(nil, 'ARTWORK', 'GameFontDisableSmall')
                wrapper.row.ztTimestamp:SetPoint(
                    'BOTTOMLEFT', wrapper.row, 'BOTTOMLEFT',
                    wrapper.row.Item:GetWidth() + 12, 6
                )
                wrapper.row.ztTimestamp:SetWidth(55)
                wrapper.row.ztTimestamp:SetJustifyH('LEFT')
                wrapper.row.ztTimestamp:SetWordWrap(false)
                wrapper.row.ztMergeCount = wrapper.row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
                wrapper.row:SetScript('OnShow', function() end)
                wrapper.row:SetScript('OnHide', function() end)
                wrapper.row:SetScript('OnEvent', function() end)
            end
            wrapper:SetHeight(ListHeight(entry))
            wrapper.entryKey = DisplayKey(entry)
            if previousKey ~= wrapper.entryKey then ResetRowAnimations(wrapper) end
            RenderRow(wrapper, entry)
            if activeInsertAnimation then AnimateInsertedRow(wrapper, entry, activeInsertAnimation) end
        end)
    end)
    view:SetElementExtentCalculator(function(_, entry) return ListHeight(entry) end)
    ScrollUtil.InitScrollBoxWithScrollBar(customScroll, customScrollBar, view)
    customProvider = CreateDataProvider()
    customScroll:SetDataProvider(customProvider)
    customEmpty = frame:CreateFontString(nil, 'OVERLAY', 'GameFontDisable')
    customEmpty:SetPoint('CENTER', customScroll, 'CENTER')
    customEmpty:SetText('No Loot Log entries recorded yet.')
end

local function CreateTabs(frame)
    local title = frame.TitleContainer and frame.TitleContainer.TitleText
    if title then title:SetText('Loot Log'); title:Show() end

    local function CreateSideTab(key, label, icon)
        local tab = CreateFrame('Frame', nil, frame, 'LargeSideTabButtonTemplate')
        tab:SetFrameLevel(frame:GetFrameLevel() + 200)
        tab:EnableMouse(true)
        tab.Icon:SetTexture(icon)
        tab.Icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
        tab.tooltipText = label
        tab:SetFillToInterior(true)
        tab:SetChecked(false)
        tab:SetCustomOnMouseUpHandler(function(self, button, upInside)
            if button == 'LeftButton' and upInside then ApplyView(frame, key) end
        end)
        tab:Show()
        tabs[key] = tab
        return tab
    end

    tabs.native = CreateSideTab('native', 'Loot Rolls - Blizzard', 'Interface\\Icons\\INV_Misc_Dice_02')
    tabs.native:SetPoint('TOPLEFT', frame, 'TOPRIGHT', 0, -30)
    tabs.history = CreateSideTab('history', 'Loot Log - zTweaks', 'Interface\\Icons\\INV_Misc_Note_01')
    tabs.history:SetPoint('TOPLEFT', tabs.native, 'BOTTOMLEFT', 0, -2)

    historyInfoButton = CreateFrame('Button', nil, frame)
    historyInfoButton:SetSize(36, 36)
    historyInfoButton:SetPoint('CENTER', frame, 'TOPLEFT', 8, -2)
    local topFrameStrata, topFrameLevel = GetHighestChildFrameLayer(frame)
    historyInfoButton:SetFrameStrata(topFrameStrata)
    historyInfoButton:SetFrameLevel(topFrameLevel + 10)
    historyInfoButton:SetNormalTexture('Interface\\Common\\help-i')
    historyInfoButton:SetHighlightTexture('Interface\\Common\\help-i')
    historyInfoButton:GetHighlightTexture():SetAlpha(0.45)
    historyHelpFrame = CreateFrame('Frame', nil, frame, 'GlowBoxTemplate')
    historyHelpFrame:SetSize(390, 165)
    historyHelpFrame:SetPoint('TOPLEFT', historyInfoButton, 'BOTTOMLEFT', -4, -7)
    historyHelpFrame:EnableMouse(true)
    historyHelpFrame:SetFrameStrata(topFrameStrata)
    historyHelpFrame:SetFrameLevel(topFrameLevel + 20)
    historyHelpFrame.Arrow = historyHelpFrame:CreateTexture(nil, 'ARTWORK', 'HelpPlateArrowDOWN')
    historyHelpFrame.Arrow:SetSize(40, 20)
    historyHelpFrame.Arrow:SetPoint('BOTTOMLEFT', historyHelpFrame, 'TOPLEFT', -4, -2)
    if historyHelpFrame.Arrow.SetRotation then
        historyHelpFrame.Arrow:SetRotation(math.pi)
    elseif SetClampedTextureRotation then
        SetClampedTextureRotation(historyHelpFrame.Arrow, 180)
    end
    historyHelpFrame.title = historyHelpFrame:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    historyHelpFrame.title:SetPoint('TOPLEFT', historyHelpFrame, 'TOPLEFT', 18, -16)
    historyHelpFrame.title:SetTextColor(1, 0.82, 0.15)
    historyHelpFrame.body = historyHelpFrame:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
    historyHelpFrame.body:SetPoint('TOPLEFT', historyHelpFrame.title, 'BOTTOMLEFT', 0, -10)
    historyHelpFrame.body:SetPoint('RIGHT', historyHelpFrame, 'RIGHT', -20, 0)
    historyHelpFrame.body:SetHeight(85)
    historyHelpFrame.body:SetJustifyH('LEFT')
    historyHelpFrame.body:SetJustifyV('TOP')
    historyHelpFrame.body:SetWordWrap(true)
    historyHelpFrame.next = CreateFrame('Button', nil, historyHelpFrame, 'UIPanelButtonTemplate')
    historyHelpFrame.next:SetSize(126, 24)
    historyHelpFrame.next:SetPoint('BOTTOM', historyHelpFrame, 'BOTTOM', 0, 11)

    local helpPages = {
        {
            title = 'Welcome to the zTweaks Loot Log',
            body = 'An improved Loot Rolls window.\n\nzTweaks\' Loot Log does everything Blizzard\'s Loot Rolls tab does, and adds some improvements such as cross-session item retention and tracking personal loot.',
        },
        {
            title = 'Loot Log retention',
            body = 'zTweaks Loot Log will remember items across UI reloads and gameplay sessions.\nOnly items of Uncommon/Green or higher quality will be remembered.\nLoot Log item retention can be set to 1, 3, or 7 days.',
        },
        {
            title = 'Customize Loot Log in Options or Edit Mode',
            body = 'There you can:\n- Adjust idle delay, idle opacity, and scale.\n- Toggle “Merge identical loot”.\n- Switch between Default and Compact layouts.\n- Adjust item retention duration.',
        },
    }
    local function ShowHelpPage(step)
        historyHelpFrame.step = step
        local page = helpPages[step]
        historyHelpFrame.title:SetText(page.title)
        historyHelpFrame.body:SetText(page.body)
        historyHelpFrame.next:SetText(step == #helpPages and (DONE or 'Done') or (NEXT or 'Next'))
    end
    historyHelpFrame.next:SetScript('OnClick', function()
        if historyHelpFrame.step < #helpPages then ShowHelpPage(historyHelpFrame.step + 1)
        else historyHelpFrame:Hide() end
    end)
    historyHelpFrame:Hide()
    historyInfoButton:SetScript('OnClick', function()
        if historyHelpFrame:IsShown() then
            historyHelpFrame:Hide()
        else
            ShowHelpPage(1)
            historyHelpFrame:Show()
        end
    end)
    HookIdleMouse(historyInfoButton)
    HookIdleMouse(historyHelpFrame)
    historyInfoButton:Hide()
end

local function KeepNativeState(frame)
    if frame.ztView == 'history' then
        frame.ScrollBox:Hide()
        frame.ScrollBar:Hide()
        frame.EncounterDropdown:Hide()
        frame.Timer:Hide()
        frame.NoInfoString:Hide()
    end
end

local function GetDefaultMoverPosition(frame)
    local left, top = frame.GetLeft and frame:GetLeft(), frame.GetTop and frame:GetTop()
    local parentLeft = UIParent.GetLeft and UIParent:GetLeft() or 0
    local parentTop = UIParent.GetTop and UIParent:GetTop() or UIParent:GetHeight()
    if left and top and parentTop then
        return {
            point = 'TOPLEFT',
            x = left - parentLeft,
            y = top - parentTop,
        }
    end

    local point, relativeTo, _, x, y = frame:GetPoint(1)
    if point == 'TOPLEFT' and (not relativeTo or relativeTo == UIParent) then
        return {point = 'TOPLEFT', x = x or 150, y = y or -150}
    end
    return {point = 'TOPLEFT', x = 150, y = -150}
end

local function ResizeMover(frame)
    if not mover then return end
    local tabWidth = tabs.native and tabs.native:GetWidth() or 64
    mover:SetSize((frame:GetWidth() or 261) + tabWidth, frame:GetHeight() or 590)
end

local function NormalizeHistoryScale(value)
    value = tonumber(value) or 1
    value = math.floor(value * 10 + 0.5) / 10
    return math.max(0.5, math.min(2, value))
end

local function ApplyWindowScale()
    if not History.settings then return end
    local scale = History.settings.enabled == true
        and NormalizeHistoryScale(History.settings.historyScale) or nativeFrameScale or 1
    if attachedFrame and attachedFrame.SetScale then attachedFrame:SetScale(scale) end
    if mover then
        mover:SetScale(scale)
        if attachedFrame then ResizeMover(attachedFrame) end
    end
end

function History:RefreshWindowScale()
    ApplyWindowScale()
end

local function PlaceMover(layout)
    if not mover then return end
    moverLayout = layout or moverLayout or '__fallback'
    local positions = History.settings.positions
    local position = positions[moverLayout] or defaultMoverPosition
    local point = position.point or defaultMoverPosition.point
    mover:ClearAllPoints()
    mover:SetPoint(point, UIParent, point, position.x or defaultMoverPosition.x, position.y or defaultMoverPosition.y)
end

local function PlaceWindowAtMover(frame)
    if not mover then return false end
    local left, top = mover:GetLeft(), mover:GetTop()
    if not (left and top) then return false end
    local parentLeft = UIParent.GetLeft and UIParent:GetLeft() or 0
    local parentBottom = UIParent.GetBottom and UIParent:GetBottom() or 0
    frame:ClearAllPoints()
    frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left - parentLeft,
        top - parentBottom)
    return true
end

function History:RefreshEditModeVisibility()
    if not mover then return end
    local lib = ns.LibEditMode
    local editing = lib and lib.IsInEditMode and lib:IsInEditMode() == true or false
    mover:SetShown(self.settings and self.settings.enabled == true and editing)
    mover:SetFrameStrata(editing and 'MEDIUM' or 'BACKGROUND')
end

local function SetupEditModeMover(frame)
    if not (History.settings and History.settings.enabled == true) then return false end
    if mover then
        if ns.EditModeVisibility then
            ns.EditModeVisibility:Register('lootHistory', 'Loot Log', mover,
                function() History:RefreshEditModeVisibility() end)
        end
        History:RefreshEditModeVisibility()
        return true
    end
    local lib = ns.LibEditMode
    if not (lib and lib.AddFrame and lib.RegisterCallback) then return false end

    History.settings.positions = type(History.settings.positions) == 'table' and History.settings.positions or {}
    defaultMoverPosition = GetDefaultMoverPosition(frame)
    mover = CreateFrame('Frame', 'zTweaksLootHistoryMover', UIParent)
    mover:SetClampedToScreen(true)
    mover:SetFrameStrata('BACKGROUND')
    ResizeMover(frame)
    ApplyWindowScale()
    History.mover = mover

    local initialLayout = lib.GetActiveLayoutName and lib:GetActiveLayoutName() or '__fallback'
    moverLayout = initialLayout
    PlaceMover(initialLayout)
    lib:AddFrame(mover, function(_, layout, point, x, y)
        moverLayout = layout or moverLayout or '__fallback'
        History.settings.positions[moverLayout] = {
            point = point or defaultMoverPosition.point,
            x = tonumber(x) or defaultMoverPosition.x,
            y = tonumber(y) or defaultMoverPosition.y,
        }
    end, defaultMoverPosition, 'Loot Log')

    if lib.AddFrameSettings and lib.SettingType and lib.SettingType.Dropdown then
        local controls = {{
            kind = lib.SettingType.Dropdown,
        name = 'Loot Log retention',
            desc = 'Keep group rolls and uncommon-or-better loot for this many days.',
            default = 7,
            values = {
                {text = '1 Day', value = 1},
                {text = '3 Days', value = 3},
                {text = '7 Days', value = 7},
            },
            get = function() return History.settings.retentionDays or 7 end,
            set = function(_, value) ns:SetSetting('lootHistory', 'retentionDays', value) end,
        }}
        table.insert(controls, {
            kind = lib.SettingType.Dropdown,
            name = 'List appearance',
        desc = 'Choose the standard or compact Loot Log row layout.',
            default = 'DEFAULT',
            values = {
                {text = 'Default', value = 'DEFAULT'},
                {text = 'Compact', value = 'COMPACT'},
            },
            get = function() return History.settings.historyStyle or 'DEFAULT' end,
            set = function(_, value) ns:SetSetting('lootHistory', 'historyStyle', value) end,
        })
        if lib.SettingType.Checkbox then
            table.insert(controls, {
                kind = lib.SettingType.Checkbox,
                name = 'Merge identical loot',
                desc = 'Combine consecutive identical non-roll pickups into one entry with a growing total. Any different loot breaks the group, and time passing never splits it. Expand the entry to review each pickup and timestamp. Group-roll items always remain separate.',
                default = true,
                get = function() return History.settings.mergeSameItems == true end,
                set = function(_, value) ns:SetSetting('lootHistory', 'mergeSameItems', value == true) end,
            })
            table.insert(controls, {
                kind = lib.SettingType.Checkbox,
                name = 'Fade when idle',
                desc = 'Fade the Loot Rolls and Loot Log window while the pointer is away.',
                default = false,
                get = function() return History.settings.fadeWhenIdle == true end,
                set = function(_, value) ns:SetSetting('lootHistory', 'fadeWhenIdle', value == true) end,
            })
            table.insert(controls, {
                kind = lib.SettingType.Checkbox,
                name = 'Restore on new loot',
                desc = 'Briefly restore full opacity when a new item or group roll enters the history.',
                default = true,
                get = function() return History.settings.restoreOnNewLoot ~= false end,
                set = function(_, value) ns:SetSetting('lootHistory', 'restoreOnNewLoot', value == true) end,
            })
        end
        if lib.SettingType.Slider then
            table.insert(controls, {
                kind = lib.SettingType.Slider,
                name = 'Scale',
                desc = 'Change the size of the Loot Rolls and Loot Log window.',
                default = 1,
                minValue = 0.5, maxValue = 2, valueStep = 0.1,
                formatter = function(value) return ('%.1f'):format(NormalizeHistoryScale(value)) end,
                get = function() return NormalizeHistoryScale(History.settings.historyScale) end,
                set = function(_, value) ns:SetSetting('lootHistory', 'historyScale', NormalizeHistoryScale(value)) end,
            })
            table.insert(controls, {
                kind = lib.SettingType.Slider,
                name = 'Idle delay (sec)',
                desc = 'Keep the window fully visible this long after the pointer leaves before fading it.',
                default = DEFAULT_IDLE_DELAY,
                minValue = 1, maxValue = 10, valueStep = 1,
                formatter = function(value) return math.floor(value + 0.5) end,
                get = function() return GetIdleDelay() end,
                set = function(_, value) ns:SetSetting('lootHistory', 'idleDelay', math.floor(value + 0.5)) end,
            })
            table.insert(controls, {
                kind = lib.SettingType.Slider,
                name = 'Idle opacity (%)',
                desc = 'Set the opacity used while the window is idle.',
                default = 0.45,
                minValue = 0.10, maxValue = 1.00, valueStep = 0.05,
                formatter = function(value) return math.floor(value * 100 + 0.5) end,
                get = function() return GetIdleOpacity() end,
                set = function(_, value) ns:SetSetting('lootHistory', 'idleOpacity', value) end,
            })
        end
        table.insert(controls, {
            kind = lib.SettingType.Dropdown,
            name = 'Frame strata',
            desc = 'Choose how high the Loot Log window draws relative to other interface frames.',
            default = 'DIALOG',
            values = frameStrataOptions,
            get = function() return NormalizeFrameStrata(History.settings.historyStrata) end,
            set = function(_, value) ns:SetSetting('lootHistory', 'historyStrata', value) end,
        })
        lib:AddFrameSettings(mover, controls)
    end

    if lib.AddFrameSettingsButtons then
        lib:AddFrameSettingsButtons(mover, {{text = 'Open Loot Log Settings', click = function()
            if ns.EditModeVisibility then ns.EditModeVisibility:CloseEditMode() end
            ns:OpenOptions('lootHistory')
        end}})
    end

    lib:RegisterCallback('layout', function(layout) PlaceMover(layout) end)
    lib:RegisterCallback('enter', function() History:RefreshEditModeVisibility() end)
    lib:RegisterCallback('exit', function() History:RefreshEditModeVisibility() end)
    if lib.GetActiveLayoutName then PlaceMover(lib:GetActiveLayoutName()) end
    if ns.EditModeVisibility then
        ns.EditModeVisibility:Register('lootHistory', 'Loot Log', mover,
            function() History:RefreshEditModeVisibility() end)
    end
    frame:HookScript('OnSizeChanged', function() ResizeMover(frame) end)
    History:RefreshEditModeVisibility()
    return true
end

function History:AttachNativeFrame(frame)
    -- The ADDON_LOADED watcher can see Blizzard's frame before Core has
    -- initialized this module's settings. Leave attachment pending until then.
    if not self.settings then return false end
    if self.settings.enabled ~= true then return false end
    frame = frame or GroupLootHistoryFrame
    if not frame or attachedFrame == frame then return frame ~= nil end
    if not (frame.ScrollBox and frame.ScrollBar and frame.EncounterDropdown and frame.Timer
        and frame.NoInfoString and frame.TitleContainer) then return false end
    nativeFrameScale = nativeFrameScale or (frame.GetScale and frame:GetScale()) or 1
    attachedFrame = frame
    ApplyWindowScale()
    nativeFrameStrata = frame:GetFrameStrata()
    ApplyFrameStrata()
    CreateTabs(frame)
    SetupWindowOpacity(frame)
    SetupFilterControls(frame)
    CreateList(frame)
    SetupEditModeMover(frame)
    frame.ztView = nil
    frame:HookScript('OnShow', function(self)
        local requested = self.ztPendingView
        self.ztPendingView = nil
        if requested then ApplyView(self, requested)
        elseif History.active then ApplyView(self, 'history')
        else ApplyView(self, 'native') end
    end)
    frame:HookScript('OnShow', function(self)
        -- Apply the Edit Mode origin only once per client session. The native
        -- window keeps its own free-drag behavior after its first appearance.
        if History.settings and History.settings.enabled == true and not sessionWindowPositioned and PlaceWindowAtMover(self) then
            sessionWindowPositioned = true
        end
    end)
    if frame:IsShown() and not sessionWindowPositioned and PlaceWindowAtMover(frame) then
        sessionWindowPositioned = true
    end
    frame:HookScript('OnEvent', function(self, event)
        if self.ztView == 'history' and event == 'LOOT_HISTORY_ONE_HUNDRED_ROLL' and self.PerfectAnimFrame then
            if self.PerfectAnimFrame.StopPerfectRollAnim then self.PerfectAnimFrame:StopPerfectRollAnim() end
            self.PerfectAnimFrame:Hide()
        end
    end)
    if hooksecurefunc then
        hooksecurefunc(frame, 'SetInfoShown', function(self) KeepNativeState(self) end)
    end
    self:WindowChanged(true)
    self:RefreshWindowOpacity()
    self:RefreshAvailability()
    return true
end

function History:RefreshAvailability()
    if not self.settings then return end
    local enabled = self.settings.enabled == true
    if enabled then
        if not attachedFrame then self:AttachNativeFrame() end
        if attachedFrame then
            if tabs.native then tabs.native:Show() end
            if tabs.history then tabs.history:Show() end
            ApplyFrameStrata()
            SetupEditModeMover(attachedFrame)
            if attachedFrame:IsShown() and not sessionWindowPositioned and PlaceWindowAtMover(attachedFrame) then
                sessionWindowPositioned = true
            end
        end
    else
        if attachedFrame then
            if attachedFrame.ztView == 'history' then ApplyView(attachedFrame, 'native') end
            if tabs.native then tabs.native:Hide() end
            if tabs.history then tabs.history:Hide() end
            ApplyFrameStrata()
        end
        if mover then mover:Hide() end
        if ns.EditModeVisibility then ns.EditModeVisibility:Unregister('lootHistory') end
    end
    self:RefreshEditModeVisibility()
end

attachWatcher = CreateFrame('Frame')
attachWatcher:RegisterEvent('PLAYER_LOGIN')
attachWatcher:RegisterEvent('PLAYER_ENTERING_WORLD')
attachWatcher:RegisterEvent('ADDON_LOADED')
attachWatcher:SetScript('OnEvent', function(self)
    if History.settings and History.settings.enabled ~= true then
        self:UnregisterAllEvents()
        return
    end
    if History:AttachNativeFrame() then self:UnregisterAllEvents() end
end)

function History:Open(filter)
    if not (self.settings and self.settings.enabled == true) then return false end
    if not attachedFrame then self:AttachNativeFrame() end
    if not attachedFrame then return false end
    self:Prune()
    currentSource = filter == 'personal' and 'personal' or 'all'
    searchText = ''
    if searchBox then searchBox:SetText('') end
    attachedFrame.ztPendingView = 'history'
    attachedFrame:Show()
    -- Show does not run OnShow when /loot is already open. Do not leave the
    -- requested view queued for a later, unrelated reopen of Blizzard's frame.
    attachedFrame.ztPendingView = nil
    attachedFrame:Raise()
    ApplyView(attachedFrame, 'history')
    UpdateFilterResetButton(true)
    RefreshList(true)
    OnHistoryMouseEnter()
    ScheduleIdleFade(GetIdleDelay())
    return true
end

function History:OpenNative()
    if not attachedFrame then self:AttachNativeFrame() end
    if not attachedFrame then return false end
    attachedFrame.ztPendingView = 'native'
    attachedFrame:Show()
    attachedFrame.ztPendingView = nil
    attachedFrame:Raise()
    ApplyView(attachedFrame, 'native')
    return true
end
