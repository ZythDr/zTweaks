local _, ns = ...
local Feed = {}
ns.LootFeed = Feed

local defaults = {
    enabled = false,
    previewEnabled = false,
    style = 1,
    feedScale = 1,
    feedWidth = 320,
    rowHeightPercent = 100,
    feedGrow = 'UP',
    feedSide = 'LEFT',
    feedStrata = 'LOW',
    visibleRows = 6,
    minimumQuality = -1,
    displaySeconds = 6,
    positions = {},
}
local Styles = ns.LootFeedStyles
local defaultPosition = {point = 'CENTER', x = -560, y = 300}
local MAX_SAMPLE_ROWS, MAX_RENDERED_ROWS = 7, 10
local FRAME_STRATA = {'BACKGROUND', 'LOW', 'MEDIUM', 'HIGH', 'DIALOG', 'FULLSCREEN', 'FULLSCREEN_DIALOG', 'TOOLTIP'}
local FRAME_STRATA_INDEX, FRAME_STRATA_OPTIONS = {}, {
    {text = 'Background', value = 'BACKGROUND'},
    {text = 'Low', value = 'LOW'},
    {text = 'Medium', value = 'MEDIUM'},
    {text = 'High', value = 'HIGH'},
    {text = 'Dialog', value = 'DIALOG'},
    {text = 'Fullscreen', value = 'FULLSCREEN'},
    {text = 'Fullscreen Dialog', value = 'FULLSCREEN_DIALOG'},
    {text = 'Tooltip', value = 'TOOLTIP'},
}
for index, strata in ipairs(FRAME_STRATA) do FRAME_STRATA_INDEX[strata] = index end
local GAP = 3
local FADE_IN_SECONDS, FADE_OUT_SECONDS = .12, 1
local AWARD_PAIR_WINDOW = .75
local UNKNOWN_ICON = 'Interface\\Icons\\INV_Misc_QuestionMark'
local MONEY_ICON = 'Interface\\Icons\\INV_Misc_Coin_02'
local CURRENCY_ICON = 'Interface\\Icons\\INV_Misc_Coin_01'
local HONOR_ATLAS = 'Crosshair_PVP_64'
local REPUTATION_ICON = 'Interface\\Icons\\INV_Misc_Note_02'
local anchor, events
local activeRows, queuedRows, pool = {}, {}, {}
local awardReports = {}

local function DB() return Feed.settings end

local function Plain(value, kind)
    if issecretvalue and issecretvalue(value) then return nil end
    if kind and type(value) ~= kind then return nil end
    return value
end

local function QualityColor(quality)
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    if color then return color.r or 1, color.g or 1, color.b or 1 end
    return 1, 1, 1
end

local function NormalizeScale(value)
    value = tonumber(value) or defaults.feedScale
    value = math.floor(value * 10 + 0.5) / 10
    return math.max(.5, math.min(2, value))
end

local function FormatScale(value)
    return ('%.1f'):format(NormalizeScale(value))
end

local function NormalizeVisibleRows(value)
    value = tonumber(value) or defaults.visibleRows
    return math.max(1, math.min(MAX_RENDERED_ROWS, math.floor(value + .5)))
end

local function NormalizeSide(value)
    return value == 'RIGHT' and 'RIGHT' or 'LEFT'
end

local function NormalizeFrameStrata(value)
    return FRAME_STRATA_INDEX[value] and value or defaults.feedStrata
end


local function NormalizeQuality(value)
    value = tonumber(value)
    if not value or value < 0 then return -1 end
    return math.max(0, math.min(8, math.floor(value + .5)))
end

local function NormalizeDuration(value)
    value = tonumber(value) or defaults.displaySeconds
    return math.max(1, math.min(10, math.floor(value + .5)))
end

local function FormatDuration(value)
    return NormalizeDuration(value) .. ' sec'
end

local function EscapePattern(text)
    return (text:gsub('[%^%$%(%)%.%[%]%*%+%-%?%%]', '%%%0'))
end

-- Compile a localized Blizzard format into captures while honoring indexed
-- placeholders such as %2$s as well as ordinary %s and %d fields.
local compiledFormats = {}
local function MatchFormat(key, text, loose)
    local formatString = _G[key]
    if type(formatString) ~= 'string' or formatString == '' then return end
    local cacheKey = key .. (loose and ':loose' or ':exact')
    local compiled = compiledFormats[cacheKey]
    if not compiled or compiled.source ~= formatString then
        local parts, order, offset, captureIndex = {}, {}, 1, 0
        while true do
            local first, last, position, kind = formatString:find('%%(%d*)%$?([sd])', offset)
            local literal = formatString:sub(offset, first and first - 1 or -1)
            parts[#parts + 1] = EscapePattern(literal)
            if not first then break end
            captureIndex = captureIndex + 1
            order[captureIndex] = tonumber(position) or captureIndex
            parts[#parts + 1] = kind == 'd' and '(%d+)' or '(.-)'
            offset = last + 1
        end
        compiled = {
            source = formatString,
            pattern = loose and table.concat(parts) or ('^' .. table.concat(parts) .. '$'),
            order = order,
            count = captureIndex,
        }
        compiledFormats[cacheKey] = compiled
    end

    local captures = {text:match(compiled.pattern)}
    if captures[1] == nil then return end
    local values = {}
    for index = 1, compiled.count do values[compiled.order[index]] = captures[index] end
    return values[1], values[2], values
end

local function ItemID(link)
    local plain = Plain(link, 'string')
    return plain and tonumber(plain:match('item:(%d+)'))
end

local function PositiveCount(value)
    value = Plain(value)
    if type(value) == 'string' then value = tonumber(value) end
    if type(value) ~= 'number' or value <= 0 or value ~= math.floor(value) then return nil end
    return value
end

local function ItemString(text)
    if type(text) ~= 'string' then return end
    local link = text:match('(|c%x%x%x%x%x%x%x%x|Hitem:.-|h%[.-%]|h|r)')
        or text:match('(|cnIQ%d+:|Hitem:.-|h%[.-%]|h|r)')
        or text:match('(|Hitem:.-|h%[.-%]|h)')
    if link then return link end
    local name = text:match('^%[(.-)%]$') or text
    local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(getInstant) ~= 'function' then return end
    local ok, first, second = pcall(getInstant, name)
    if not ok then return end
    local id = Plain(first, 'number') or Plain(second, 'number')
    return id and ('item:' .. id)
end

local function FormatAmount(value)
    local number = BreakUpLargeNumbers or tostring
    return number(value)
end

local function MoneyText(copper)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local coins = copper % 100
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = FormatAmount(gold) .. '|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t'
    end
    if silver > 0 then
        parts[#parts + 1] = FormatAmount(silver) .. '|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t'
    end
    if coins > 0 or #parts == 0 then
        parts[#parts + 1] = FormatAmount(coins) .. '|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t'
    end
    return '|cffffffff' .. table.concat(parts, ' ') .. '|r'
end

local function MoneyFromText(text)
    local total = 0
    for _, entry in ipairs({
        {'GOLD_AMOUNT', 10000},
        {'SILVER_AMOUNT', 100},
        {'COPPER_AMOUNT', 1},
    }) do
        local amount = MatchFormat(entry[1], text, true)
        amount = amount and tonumber(amount)
        if amount then total = total + amount * entry[2] end
    end
    return total
end

local ITEM_FORMATS = {
    {key = 'LOOT_ITEM_SELF_MULTIPLE', source = 'chat'},
    {key = 'LOOT_ITEM_SELF', source = 'chat'},
    {key = 'LOOT_ITEM_PUSHED_SELF_MULTIPLE'},
    {key = 'LOOT_ITEM_PUSHED_SELF'},
    {key = 'LOOT_ITEM_CREATED_SELF_MULTIPLE'},
    {key = 'LOOT_ITEM_CREATED_SELF'},
    {key = 'LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE'},
    {key = 'LOOT_ITEM_BONUS_ROLL_SELF'},
}

local HONOR_FORMATS = {
    {'COMBATLOG_HONORGAIN_EXHAUSTION1', 3},
    {'COMBATLOG_HONORGAIN', 3},
    {'COMBATLOG_HONORGAIN_NO_RANK_EXHAUSTION1', 2},
    {'COMBATLOG_HONORGAIN_NO_RANK', 2},
    {'COMBATLOG_HONORAWARD', 1},
}
local REPUTATION_FORMATS = {
    'FACTION_STANDING_INCREASED',
    'FACTION_STANDING_INCREASED_ACH_BONUS',
    'FACTION_STANDING_INCREASED_BONUS',
    'FACTION_STANDING_INCREASED_DOUBLE_BONUS',
}

local function IsVisibleInEditMode()
    return not ns.EditModeVisibility or ns.EditModeVisibility:IsVisible('lootFeed')
end

local function FindEntry(key)
    for _, row in ipairs(activeRows) do
        if row.key == key then return row end
    end
    for _, row in ipairs(queuedRows) do
        if row.key == key then return row end
    end
end

local function RaiseEditModeSelection()
    if not Feed.editing then return end
    local lib = ns.LibEditMode
    local selection = lib and lib.frameSelections and lib.frameSelections[anchor]
    if not selection then return end
    local highest = anchor:GetFrameLevel()
    local function Visit(frame)
        highest = math.max(highest, frame:GetFrameLevel() or 0)
        for _, child in ipairs({frame:GetChildren()}) do Visit(child) end
    end
    for _, row in ipairs(activeRows) do
        if row.frame then Visit(row.frame) end
    end
    selection:SetFrameStrata('HIGH')
    selection:SetFrameLevel(highest + 1)
end

local function GrowthShift(point)
    local vertical = point:find('TOP') and .5 or (point:find('BOTTOM') and -.5 or 0)
    return DB().feedGrow == 'UP' and (.5 + vertical) or (vertical - .5)
end

local function SelectVisibleRows()
    local selected, visible = {}, {}
    if Feed.editing and IsVisibleInEditMode() then
        for _, row in ipairs(activeRows) do
            if (row.editPreview or (Feed.testMode and row.simulation))
                and #visible < NormalizeVisibleRows(DB().visibleRows) then
                visible[#visible + 1] = row
                selected[row] = true
            end
        end
        for _, row in ipairs(activeRows) do
            if not row.test and not selected[row] and #visible < NormalizeVisibleRows(DB().visibleRows) then
                visible[#visible + 1] = row
                selected[row] = true
            end
        end
    end
    for _, row in ipairs(activeRows) do
        if not selected[row] and #visible < NormalizeVisibleRows(DB().visibleRows) then
            visible[#visible + 1] = row
            selected[row] = true
        end
    end
    local ordered = {}
    for _, row in ipairs(activeRows) do
        if selected[row] then ordered[#ordered + 1] = row end
    end
    local positions = {}
    for index, row in ipairs(ordered) do
        positions[row] = #ordered - index + 1
    end
    return positions, ordered
end

-- Offsets are relative to the growth edge, which stays fixed when the stack resizes.
local function PositionRow(row, y)
    if row.drawY ~= y then
        row:SetPoint(row.slotPoint, anchor, row.slotPoint, 0, y)
        row.drawY = y
    end
end

local function SetRowProgress(row, value)
    value = math.max(0, math.min(1, value))
    row.timerProgress = value
    if not row.timerPixels then return end
    local pixels = math.floor(value * row.timerPixels + .5)
    if pixels == row.drawnPixels then return end
    local fill = row.style == 2 and row.panelTimerFill or row.timerBar
    if row.drawnPixels == nil or (row.drawnPixels == 0) ~= (pixels == 0) then
        fill:SetShown(pixels > 0)
    end
    row.drawnPixels = pixels
    if row.style == 2 then
        if pixels > 0 then fill:SetWidth(row.timerWidth * pixels / row.timerPixels) end
    else
        fill:SetValue(pixels / row.timerPixels)
    end
end

local function Layout()
    if not anchor then return end
    local style = Styles:GetStyle(DB().style)
    local height = Styles:GetHeight(style, DB().rowHeightPercent)
    local selected, visibleRows = SelectVisibleRows()
    local visibleCount = #visibleRows
    local slots = Feed.editing and NormalizeVisibleRows(DB().visibleRows) or math.max(1, visibleCount)
    local nextHeight = slots * (height + GAP) - GAP
    local oldHeight = Feed.layoutHeight
    anchor:SetScale(NormalizeScale(DB().feedScale))
    anchor:SetSize(DB().feedWidth, nextHeight)
    if oldHeight and oldHeight ~= nextHeight then
        local point = Feed.appliedPoint or (Feed.settings.positions[Feed.layout] or defaultPosition).point
        local shift = GrowthShift(point)
        local y = Feed.appliedY or (Feed.settings.positions[Feed.layout] or defaultPosition).y
        Feed.appliedY = y + shift * (nextHeight - oldHeight)
        anchor:ClearAllPoints()
        anchor:SetPoint(point, UIParent, point, Feed.appliedX or 0, Feed.appliedY)
    end
    Feed.layoutHeight = nextHeight
    anchor:SetShown(Feed.settings and Feed.settings.enabled == true
        and (visibleCount > 0 or (Feed.editing and IsVisibleInEditMode())))
    local pixelsPerUnit = anchor:GetEffectiveScale()
    if GetPhysicalScreenSize then
        local width = GetPhysicalScreenSize()
        if width and width > 0 and UIParent:GetWidth() > 0 then
            pixelsPerUnit = pixelsPerUnit * width / (UIParent:GetWidth() * UIParent:GetEffectiveScale())
        end
    end
    for _, row in ipairs(activeRows) do
        local index = selected[row]
        local frame = row.frame
        if index then
            frame:Show()
            frame:SetWidth(DB().feedWidth)
            frame.timerWidth = DB().feedWidth - (style == 2 and 6 or 0)
            frame.timerPixels = math.max(1, math.floor(frame.timerWidth * pixelsPerUnit + .5))
            frame.drawnPixels = nil
            SetRowProgress(frame, frame.timerProgress or 1)
            local offset = (index - 1) * (height + GAP)
            local up = DB().feedGrow == 'UP'
            local point = up and 'BOTTOMLEFT' or 'TOPLEFT'
            frame.outermost = index == visibleCount
            local target = up and offset or -offset
            if frame.slotPoint ~= point then
                frame:ClearAllPoints()
                frame.slotPoint, frame.slotY, frame.drawY = point, nil, nil
            end
            if style == 2 and not row.editPreview then
                if target ~= frame.slotY then
                    frame.slideFrom = frame.drawY or (target + (up and -1 or 1) * (height + GAP))
                    frame.slideStart = GetTime()
                    PositionRow(frame, frame.slideFrom)
                end
            else
                frame.slideStart = nil
                PositionRow(frame, target)
            end
            frame.slotY = target
        else
            frame:Hide()
        end
    end
    RaiseEditModeSelection()
end

local function TooltipEnter(row)
    local entry = row.entry
    if entry and not entry.editPreview and not entry.simulation then
        row.holdingTimer = true
        entry.expires = GetTime() + entry.duration
        row:SetAlpha(1)
        SetRowProgress(row, 1)
    end
    GameTooltip:SetOwner(row, 'ANCHOR_LEFT')
    if row.link and GameTooltip.SetHyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, row.link) then
        -- SetHyperlink already filled the tooltip.
    else
        GameTooltip:SetText(row.itemName or row.name:GetText() or '')
    end
    GameTooltip:Show()
end

local function RowClick(row)
    if row.fallbackDragging then return end
    if row.link and IsModifiedClick and IsModifiedClick('CHATLINK') and ChatEdit_InsertLink then
        ChatEdit_InsertLink(row.link)
    elseif row.link and ns.LootHistory and row.entry and not row.entry.test then
        ns.LootHistory:Open('personal')
    end
end

local function SaveFallbackPosition()
    local point, _, _, x, y = anchor:GetPoint(1)
    Feed.settings.positions.__fallback = {point = point, x = x, y = y, height = anchor:GetHeight()}
    Feed.appliedPoint, Feed.appliedX, Feed.appliedY = point, x, y
end

local function NewRow()
    local row = CreateFrame('Button', nil, anchor, 'BackdropTemplate')
    row:RegisterForClicks('LeftButtonUp')
    row:SetScript('OnEnter', TooltipEnter)
    row:SetScript('OnLeave', function(self)
        if self.holdingTimer and self.entry then
            self.entry.expires = GetTime() + self.entry.duration
        end
        self.holdingTimer = nil
        GameTooltip:Hide()
    end)
    row:SetScript('OnClick', RowClick)
    if Feed.fallbackDrag then
        row:RegisterForDrag('LeftButton')
        row:SetScript('OnDragStart', function(self)
            if IsShiftKeyDown and IsShiftKeyDown() then
                self.fallbackDragging = true
                anchor:StartMoving()
            end
        end)
        row:SetScript('OnDragStop', function(self)
            if not self.fallbackDragging then return end
            anchor:StopMovingOrSizing()
            SaveFallbackPosition()
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function() self.fallbackDragging = nil end)
            else
                self.fallbackDragging = nil
            end
        end)
    end

    row.icon = row:CreateTexture(nil, 'ARTWORK')
    row.icon:SetTexCoord(.08, .92, .08, .92)
    row.name = row:CreateFontString(nil, 'OVERLAY')
    row.name:SetFontObject('GameFontNormal')
    row.name:SetJustifyH('LEFT')
    row.name:SetWordWrap(false)
    row.detail = row:CreateFontString(nil, 'OVERLAY')
    row.detail:SetFontObject('GameFontHighlightSmall')
    row.detail:SetJustifyH('RIGHT')
    row.detail:SetWordWrap(false)
    row.timerBar = CreateFrame('StatusBar', nil, row)
    row.timerBar:SetStatusBarTexture('Interface\\TargetingFrame\\UI-StatusBar')
    row.timerBar:SetMinMaxValues(0, 1)
    row.timerBar:SetValue(1)
    Styles:CreateIconBorders(row)
    return row
end

local function SetQuestGlow(row, enabled)
    if enabled and not row.questGlow then
        local glow = row:CreateTexture(nil, 'OVERLAY', nil, 5)
        glow:SetAllPoints(row.icon)
        glow:SetTexture(TEXTURE_ITEM_QUEST_BORDER or 'Interface\\ContainerFrame\\UI-Icon-QuestBorder')
        local pulse = glow:CreateAnimationGroup()
        pulse:SetLooping('BOUNCE')
        local alpha = pulse:CreateAnimation('Alpha')
        alpha:SetFromAlpha(.55)
        alpha:SetToAlpha(1)
        alpha:SetDuration(.85)
        alpha:SetSmoothing('IN_OUT')

        local marker = row:CreateTexture(nil, 'OVERLAY', nil, 6)
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo('QuestNormal') then
            marker:SetAtlas('QuestNormal')
        else
            marker:SetTexture('Interface\\GossipFrame\\AvailableQuestIcon')
        end
        marker:SetSize(18, 18)
        marker:SetPoint('BOTTOMRIGHT', row.icon, 'BOTTOMRIGHT', 3, 1)
        row.questGlow, row.questPulse, row.questMarker = glow, pulse, marker
    end
    if row.questGlow then
        row.questGlow:SetShown(enabled == true)
        row.questMarker:SetShown(enabled == true)
        if enabled then
            if not row.questPulse:IsPlaying() then row.questPulse:Play() end
        else
            row.questPulse:Stop()
        end
    end
end

local function ReleaseFrame(row)
    SetQuestGlow(row, false)
    row.slotPoint, row.slotY, row.drawY, row.slideStart = nil, nil, nil, nil
    row.holdingTimer = nil
    row:Hide()
    row.entry = nil
    row.key, row.link, row.itemName, row.total, row.quality = nil, nil, nil, nil, nil
    row.test, row.editPreview, row.expires = nil, nil, nil
    row.timerPixels, row.drawnPixels, row.timerProgress = nil, nil, 1
    pool[#pool + 1] = row
end

local function AcquireFrame()
    local row = table.remove(pool) or NewRow()
    row:SetAlpha(0)
    row:Show()
    return row
end

local IsFeedQuestItem

local function Fill(row, data)
    if data.itemID then
        data.questItem = IsFeedQuestItem(data.itemID, data.itemName, data.permanentQuestItem)
    end
    if data.atlas then
        row.icon:SetAtlas(data.atlas)
    else
        row.icon:SetTexture(data.icon or UNKNOWN_ICON)
        row.icon:SetTexCoord(.08, .92, .08, .92)
    end
    SetQuestGlow(row, data.questItem)
    if data.r then
        row.qualityR, row.qualityG, row.qualityB = data.r, data.g or data.r, data.b or data.r
    else
        row.qualityR, row.qualityG, row.qualityB = QualityColor(data.quality)
    end
    row.name:SetText(data.name or '')
    row.name:SetTextColor(row.qualityR, row.qualityG, row.qualityB)
    row.detail:SetText(data.detail or '')
    row.detail:SetTextColor(data.detailR or .82, data.detailG or .82, data.detailB or .82)
    row.detail:SetShown(data.detail ~= nil and data.detail ~= '')
    row.itemName = data.itemName or data.name
    row.link = data.link
    row.quality = data.quality
    Styles:Apply(row, DB().style, DB().feedSide, DB().rowHeightPercent)
end

local function ReleaseEntry(entry)
    for index, active in ipairs(activeRows) do
        if active == entry then table.remove(activeRows, index); break end
    end
    for index, queued in ipairs(queuedRows) do
        if queued == entry then table.remove(queuedRows, index); break end
    end
    if entry.frame then
        ReleaseFrame(entry.frame)
        entry.frame = nil
    end
    entry.key, entry.data, entry.total, entry.quality = nil, nil, nil, nil
    entry.pending, entry.expires = nil, nil
    entry.simulation = nil
end

local function MakeRoom(test, editPreview)
    if not test then return end
    local count, oldest
    for _, collection in ipairs({activeRows, queuedRows}) do
        for _, entry in ipairs(collection) do
            if entry.test and not entry.simulation
                and (entry.editPreview == true) == editPreview then
                count = (count or 0) + 1
                if not oldest or (entry.createdAt or 0) < (oldest.createdAt or 0) then oldest = entry end
            end
        end
    end
    if (count or 0) >= MAX_SAMPLE_ROWS and oldest then ReleaseEntry(oldest) end
end

local function HasTimedRows()
    for _, row in ipairs(activeRows) do
        if not row.editPreview then return true end
    end
    return false
end

local PromoteQueuedRows

local function UpdateRows()
    local time = GetTime()
    local removed = false
    for index = #activeRows, 1, -1 do
        local entry = activeRows[index]
        local row = entry.frame
        if not entry.editPreview then
            local alpha
            if row.holdingTimer then
                entry.expires = time + entry.duration
                alpha = 1
            elseif time >= entry.expires then
                alpha = 1 - (time - entry.expires) / FADE_OUT_SECONDS
                if alpha <= 0 then ReleaseEntry(entry); removed = true; alpha = nil end
            else
                alpha = math.min(1, (time - entry.born) / FADE_IN_SECONDS)
            end
            if alpha then
                if row:GetAlpha() ~= alpha then row:SetAlpha(alpha) end
                if row.style == 2 and row.slotY then
                    local y = row.slotY
                    if row.slideStart then
                        local t = math.min(1, (time - row.slideStart) / .18)
                        y = y + (row.slideFrom - y) * (1 - t)^2
                        if t == 1 then row.slideStart = nil end
                    end
                    if time > entry.expires then
                        local direction = row.slotPoint == 'BOTTOMLEFT' and 1 or -1
                        local distance = row.outermost and (row:GetHeight() + GAP) or 10
                        y = y + direction * distance * (1 - alpha)
                    end
                    PositionRow(row, y)
                end
                local remaining = math.max(0, math.min(1, (entry.expires - time) / (entry.duration or 1)))
                SetRowProgress(row, remaining)
            end
        end
    end
    if removed then
        PromoteQueuedRows()
        Layout()
    end
end

local function UpdateTicker()
    if HasTimedRows() then anchor:SetScript('OnUpdate', UpdateRows)
    else anchor:SetScript('OnUpdate', nil) end
end

local function MakeVisible(entry, now)
    local row = AcquireFrame()
    entry.frame = row
    entry.pending = false
    entry.born = now
    entry.duration = entry.seconds or NormalizeDuration(DB().displaySeconds)
    entry.expires = entry.editPreview and math.huge or now + entry.duration
    row.entry = entry
    Fill(row, entry.data)
    SetRowProgress(row, 1)
    if entry.editPreview then row:SetAlpha(1) end
    activeRows[#activeRows + 1] = entry
end

PromoteQueuedRows = function()
    local limit = NormalizeVisibleRows(DB().visibleRows)
    local now = GetTime()
    while #activeRows < limit and #queuedRows > 0 do
        local index
        if Feed.editing and IsVisibleInEditMode() then
            for candidate, entry in ipairs(queuedRows) do
                if entry.editPreview or (Feed.testMode and entry.simulation) then
                    index = candidate
                    break
                end
            end
        end
        if not index then
            for candidate, entry in ipairs(queuedRows) do
                if not entry.test then index = candidate; break end
            end
        end
        index = index or 1
        local entry = table.remove(queuedRows, index)
        if entry.key then MakeVisible(entry, now) end
    end
    UpdateTicker()
end

local function PrependQueuedEntries(entries, originalOrder)
    table.sort(entries, function(a, b) return originalOrder[a] < originalOrder[b] end)
    for index = #entries, 1, -1 do
        table.insert(queuedRows, 1, entries[index])
    end
end

local function Emit(key, delta, build, seconds, test, editPreview, simulation)
    if not anchor then return end
    local entry = FindEntry(key)
    local now = GetTime()
    local rowIsVisible = entry and entry.frame ~= nil
    local rowIsActive = entry and (not rowIsVisible or now < (entry.expires or math.huge))
    local total = (rowIsActive and entry.total or 0) + (delta or 0)
    local data = build(total, rowIsActive == true)
    if not data then return end
    if not entry then
        MakeRoom(test == true and simulation ~= true, editPreview == true)
        entry = {
            generation = 1,
            createdAt = now,
            test = test == true,
            editPreview = editPreview == true,
            simulation = simulation == true,
        }
    elseif not rowIsActive then
        entry.generation = (entry.generation or 0) + 1
        entry.createdAt = now
        if entry.frame then
            for index, active in ipairs(activeRows) do
                if active == entry then table.remove(activeRows, index); break end
            end
            activeRows[#activeRows + 1] = entry
            entry.born = now
            entry.frame.slotPoint = nil
            entry.frame:SetAlpha(0)
        end
    end
    entry.key, entry.total, entry.data, entry.quality = key, total, data, data.quality
    entry.test, entry.editPreview = test == true or entry.test, editPreview == true or entry.editPreview
    entry.simulation = simulation == true or entry.simulation
    entry.seconds = seconds or entry.seconds
    if entry.frame then
        entry.duration = entry.seconds or NormalizeDuration(DB().displaySeconds)
        entry.expires = entry.editPreview and math.huge or now + entry.duration
        if entry.editPreview then
            entry.frame:SetAlpha(1)
        elseif not rowIsActive then
            entry.frame:SetAlpha(0)
        end
        Fill(entry.frame, data)
        SetRowProgress(entry.frame, 1)
    elseif not entry.pending then
        entry.pending = true
        entry.expires = math.huge
        table.insert(queuedRows, entry)
    else
        entry.expires = math.huge
    end
    if not entry.frame then
        PromoteQueuedRows()
    end
    Layout()
    UpdateTicker()
    return entry, entry.generation
end

local function ClearRows(predicate)
    for index = #activeRows, 1, -1 do
        if predicate(activeRows[index]) then ReleaseEntry(activeRows[index]) end
    end
    for index = #queuedRows, 1, -1 do
        if predicate(queuedRows[index]) then ReleaseEntry(queuedRows[index]) end
    end
    if anchor then PromoteQueuedRows() end
    Layout()
end

-- Use the same native bag flags and quest requirements as the bag and quest-log UIs.
local bagQuestItems, requiredQuestItems
local function BagQuestItems()
    if bagQuestItems then return bagQuestItems end
    bagQuestItems = {}
    local bags = C_Container
    if bags and bags.GetContainerItemQuestInfo and bags.GetContainerItemID then
        for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
            for slot = 1, bags.GetContainerNumSlots(bag) or 0 do
                local info = bags.GetContainerItemQuestInfo(bag, slot)
                if info and (Plain(info.isQuestItem) or Plain(info.questID)) then
                    local id = Plain(bags.GetContainerItemID(bag, slot), 'number')
                    if id then bagQuestItems[id] = true end
                end
            end
        end
    end
    return bagQuestItems
end

local activeQuestIDs, objectiveNames, questMatches

local function RefreshQuestIndex()
    requiredQuestItems, activeQuestIDs, objectiveNames, questMatches = {}, {}, {}, {}
    local log = C_QuestLog
    if not (log and log.GetNumQuestLogEntries and log.GetInfo) then return end
    for index = 1, log.GetNumQuestLogEntries() do
        local info = log.GetInfo(index)
        local id = info and Plain(info.questID, 'number')
        if id and id > 0 and not info.isHeader then
            activeQuestIDs[id] = true
            for _, item in ipairs(log.GetQuestRequiredItems and log.GetQuestRequiredItems(id) or {}) do
                local itemID = Plain(item.itemID, 'number')
                if itemID then requiredQuestItems[itemID] = true end
            end
            if KerzosQuestLog and log.GetQuestObjectives then
                for _, objective in ipairs(log.GetQuestObjectives(id) or {}) do
                    local text = Plain(objective.text, 'string')
                    if text and objective.type == 'item' then
                        objectiveNames[#objectiveNames + 1] = text:lower()
                    end
                end
            end
        end
    end
end

local function MatchesKerzoQuest(id, name)

    -- Kerzo's tooltip lookup also consults the hovered bag slot. Its Questie
    -- bridge takes just an item ID, so it works independently of the cursor.
    local bridge = KerzosQuestLog.Questie
    if bridge and bridge.ObtenerMisionesDeObjeto then
        local ok, quests = pcall(bridge.ObtenerMisionesDeObjeto, bridge, id)
        if ok and type(quests) == 'table' then
            for _, questID in ipairs(quests) do
                if activeQuestIDs[questID] then return true end
            end
        end
    end
    local needle = name:lower()
    for _, text in ipairs(objectiveNames) do
        if #needle >= 3 and text:find(needle, 1, true) then return true end
    end
    return false
end

IsFeedQuestItem = function(id, name, permanent)
    if permanent or BagQuestItems()[id] then return true end
    if not requiredQuestItems then RefreshQuestIndex() end
    if requiredQuestItems[id] then return true end
    if not KerzosQuestLog then return false end
    if questMatches[id] == nil then questMatches[id] = MatchesKerzoQuest(id, name) end
    return questMatches[id]
end

local function ShowItem(link, count, retried, onEmit, onFailure, getCount)
    if not Feed.active then
        if onFailure then onFailure() end
        return
    end
    link = Plain(link, 'string')
    if not link then
        if onFailure then onFailure() end
        return
    end
    local id = ItemID(link)
    if not id then
        if onFailure then onFailure() end
        return
    end

    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(getItemInfo) ~= 'function' then
        if onFailure then onFailure() end
        return
    end
    local name, fullLink, quality, itemLevel, minimumLevel, itemType, itemSubType, stackCount, equipLoc, icon, price, classID, subclassID, bindType
    local ok = pcall(function()
        name, fullLink, quality, itemLevel, minimumLevel, itemType, itemSubType, stackCount, equipLoc, icon, price, classID, subclassID, bindType = getItemInfo(link)
    end)
    name = ok and Plain(name, 'string')
    if not name then
        if retried then
            if onFailure then onFailure() end
            return
        end
        if Item and Item.CreateFromItemLink then
            local created, item = pcall(Item.CreateFromItemLink, Item, link)
            if created and item and item.ContinueOnItemLoad then
                local queued = pcall(item.ContinueOnItemLoad, item,
                    function() ShowItem(link, count, true, onEmit, onFailure, getCount) end)
                if queued then return end
            end
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(.5, function() ShowItem(link, count, true, onEmit, onFailure, getCount) end)
        else
            if onFailure then onFailure() end
        end
        return
    end

    if getCount then count = getCount() end
    count = Plain(count, 'number')
    if not count or count ~= math.floor(count) then count = 0 end
    fullLink = Plain(fullLink, 'string')
    if fullLink then link = fullLink end
    quality = Plain(quality, 'number') or 1
    icon = Plain(icon) or UNKNOWN_ICON
    if quality < NormalizeQuality(DB().minimumQuality) then
        if onFailure then onFailure() end
        return
    end
    local r, g, b = QualityColor(quality)
    local permanent = Plain(classID) == (Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12)
        or Plain(bindType) == (LE_ITEM_BIND_QUEST or 4)
    local row, generation = Emit('item:' .. id, count, function(total)
        return {
            icon = icon,
            name = name,
            detail = total > 1 and ('x' .. FormatAmount(total)) or '',
            quality = quality,
            r = r, g = g, b = b,
            link = link,
            itemName = name,
            itemID = id,
            permanentQuestItem = permanent,
        }
    end)
    if onEmit then onEmit(row, generation, count) end
    return row, generation
end

local function RemoveAwardGroup(itemID, group)
    if not group.active then return end
    group.active = false
    local list = awardReports[itemID]
    if not list then return end
    for index = #list, 1, -1 do
        if list[index] == group then table.remove(list, index); break end
    end
    if #list == 0 then awardReports[itemID] = nil end
end

local function AwardCount(group)
    return PositiveCount(group.counts.event)
        or PositiveCount(group.counts.chat)
        or PositiveCount(group.counts.chatRoll)
        or 0
end

local function UpdateAwardDisplay(link, group)
    local count = AwardCount(group)
    if count <= 0 then return end
    group.desiredCount = count

    local row = group.row
    if row then
        local itemKey = 'item:' .. group.itemID
        if row.key ~= itemKey or row.generation ~= group.rowGeneration
            or (row.frame and GetTime() >= (row.expires or 0)) then
            group.rowEvicted = true
            return
        end
        local delta = count - group.renderedCount
        if delta ~= 0 then
            row.total = math.max(0, (row.total or 0) + delta)
            local detail = row.total > 1 and ('x' .. FormatAmount(row.total)) or ''
            row.data.detail = detail
            if row.frame then
                local now = GetTime()
                row.duration = NormalizeDuration(DB().displaySeconds)
                row.expires = now + row.duration
                row.frame.detail:SetText(detail)
                row.frame.detail:SetShown(detail ~= '')
                SetRowProgress(row.frame, 1)
                UpdateTicker()
            end
        end
        group.renderedCount = count
        return
    end
    if group.rowEvicted or group.renderPending then return end

    group.renderPending = true
    local function RememberRow(emittedRow, generation, emittedCount)
        group.renderPending = false
        if not emittedRow then return end
        group.row = emittedRow
        group.rowGeneration = generation
        group.renderedCount = emittedCount
    end
    local function RenderFailed()
        group.renderPending = false
    end
    ShowItem(link, count, false, RememberRow, RenderFailed, function()
        return group.desiredCount
    end)
end

local function ScheduleAwardExpiry(itemID, group)
    if C_Timer and C_Timer.After then
        C_Timer.After(AWARD_PAIR_WINDOW, function() RemoveAwardGroup(itemID, group) end)
    end
end

local function ReportAward(link, count, source)
    local history = ns.LootHistory
    if not Feed.active and not (history and history.active) then return end
    link = Plain(link, 'string')
    local itemID = link and ItemID(link)
    if not itemID then return end

    local now = GetTime()
    local list = awardReports[itemID]
    if not list then list = {}; awardReports[itemID] = list end
    for index = #list, 1, -1 do
        local group = list[index]
        if not group.active or group.expires <= now then RemoveAwardGroup(itemID, group) end
    end
    list = awardReports[itemID] or {}
    awardReports[itemID] = list

    local itemKey = link:match('|H(item:[^|]+)') or link
    local group
    for _, candidate in ipairs(list) do
        local sameItem = candidate.itemKey == itemKey or itemKey == 'item:' .. itemID
            or candidate.itemKey == 'item:' .. itemID
        if candidate.active and sameItem and not candidate.sources[source]
            and now - candidate.createdAt <= AWARD_PAIR_WINDOW then
            group = candidate
            break
        end
    end

    if not group then
        group = {
            active = true,
            itemID = itemID,
            itemKey = itemKey,
            createdAt = now,
            expires = now + AWARD_PAIR_WINDOW,
            sources = {},
            counts = {},
            renderedCount = 0,
        }
        list[#list + 1] = group
        ScheduleAwardExpiry(itemID, group)
    end

    group.sources[source] = true
    group.counts[source] = PositiveCount(count)
    if history and history.active then history:RecordAward(link, AwardCount(group), source, group) end
    if Feed.active then UpdateAwardDisplay(link, group) end
end

local function ResetAwardReports()
    for _, list in pairs(awardReports) do
        for _, group in ipairs(list) do group.active = false end
    end
    awardReports = {}
end

local function ShowItemText(itemText, count, source, formatKey)
    local function Deliver(link)
        if source then
            ReportAward(link, count, source)
        else
            if ns.LootHistory and ns.LootHistory.active then
                ns.LootHistory:RecordAward(link, count, formatKey)
            end
            if Feed.active then ShowItem(link, count) end
        end
    end
    local link = ItemString(itemText)
    if link then Deliver(link); return end

    local plain = Plain(itemText, 'string')
    if plain and not plain:find('|Hitem:') and C_Timer and C_Timer.After then
        C_Timer.After(.5, function()
            local retryLink = ItemString(plain)
            if retryLink then Deliver(retryLink) end
        end)
    end
end

local function HandleLootChat(text)
    if type(text) ~= 'string' then return end
    local wonItem = MatchFormat('LOOT_ROLL_YOU_WON', text)
    if wonItem then
        ShowItemText(wonItem, 1, 'chatRoll')
        return
    end
    for _, entry in ipairs(ITEM_FORMATS) do
        local itemText, amount = MatchFormat(entry.key, text)
        if itemText then
            ShowItemText(itemText, PositiveCount(amount) or 1, entry.source, entry.key)
            return
        end
    end
end

local function ShowMoney(copper)
    if not Feed.active or type(copper) ~= 'number' or copper <= 0 then return end
    Emit('money', copper, function(total)
        return {icon = MONEY_ICON, name = MoneyText(total), r = 1, g = .82, b = .2}
    end)
end

local function ShowHonor(amount)
    if not Feed.active then return end
    amount = PositiveCount(amount)
    if not amount then return end
    Emit('honor', amount, function(total)
        return {
            atlas = HONOR_ATLAS, name = HONOR or 'Honor', detail = '+' .. FormatAmount(total),
            quality = 2, r = 1, g = .82, b = .2,
        }
    end)
end

local function HandleHonorChat(text)
    if type(text) ~= 'string' then return end
    for _, entry in ipairs(HONOR_FORMATS) do
        local _, _, values = MatchFormat(entry[1], text)
        local amount = values and PositiveCount(values[entry[2]])
        if amount then
            ShowHonor(amount)
            return
        end
    end
end

local function ShowReputation(faction, amount)
    if not Feed.active or type(faction) ~= 'string' then return end
    amount = PositiveCount(amount)
    if not amount then return end
    Emit('reputation:' .. faction, amount, function(total)
        return {
            icon = REPUTATION_ICON, name = faction, detail = '+' .. FormatAmount(total),
            quality = 2, r = .5, g = .75, b = 1,
        }
    end)
end

local function HandleReputationChat(text)
    if type(text) ~= 'string' then return end
    for _, key in ipairs(REPUTATION_FORMATS) do
        local faction, amount = MatchFormat(key, text, true)
        if faction and PositiveCount(amount) then
            ShowReputation(faction, amount)
            return
        end
    end
end

local function ShowCurrency(id, change)
    if not Feed.active or not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo) then return end
    local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, id)
    if not ok or type(info) ~= 'table' then return end
    local name = Plain(info.name, 'string')
    if not name then return end
    local icon = Plain(info.iconFileID) or UNKNOWN_ICON
    local quality = Plain(info.quality, 'number') or 1
    local r, g, b = QualityColor(quality)
    Emit('currency:' .. id, change, function(total)
        return {
            icon = icon, name = name, detail = '+' .. FormatAmount(total),
            quality = quality, r = r, g = g, b = b,
            itemName = name,
        }
    end)
end

local questRefreshQueued
local function RefreshVisibleQuestItems()
    questRefreshQueued = false
    if not Feed.active then return end
    -- Active item rows are already merged by item ID. Queued rows read the
    -- current indexes in Fill when a slot opens.
    for _, entry in ipairs(activeRows) do
        local data = entry.data
        if data.itemID and not data.permanentQuestItem then
            local glow = IsFeedQuestItem(data.itemID, data.itemName, false)
            if data.questItem ~= glow then
                data.questItem = glow
                SetQuestGlow(entry.frame, glow)
            end
        end
    end
end

local function OnEvent(_, event, ...)
    if event == 'QUEST_LOG_UPDATE' or event == 'BAG_UPDATE_DELAYED' then
        if event == 'QUEST_LOG_UPDATE' then requiredQuestItems = nil
        else bagQuestItems = nil end
        if #activeRows > 0 and not questRefreshQueued then
            questRefreshQueued = true
            C_Timer.After(0, RefreshVisibleQuestItems)
        end
    elseif event == 'CHAT_MSG_LOOT' then
        HandleLootChat(Plain((...), 'string'))
    elseif event == 'CHAT_MSG_MONEY' then
        local text = Plain((...), 'string')
        if text then ShowMoney(MoneyFromText(text)) end
    elseif event == 'CURRENCY_DISPLAY_UPDATE' then
        local id, _, change = ...
        id, change = Plain(id, 'number'), Plain(change, 'number')
        if id and change and change > 0 then ShowCurrency(id, change) end
    elseif event == 'CHAT_MSG_COMBAT_HONOR_GAIN' then
        -- Modern clients report Honor Points as a currency. Keep combat chat
        -- parsing only as a fallback for clients without the currency API.
        if not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo) then
            HandleHonorChat(Plain((...), 'string'))
        end
    elseif event == 'CHAT_MSG_COMBAT_FACTION_CHANGE' then
        HandleReputationChat(Plain((...), 'string'))
    elseif event == 'LOOT_ITEM_ROLL_WON' then
        local link, quantity = ...
        link = Plain(link, 'string')
        if link then ReportAward(link, quantity, 'event') end
    end
end

local SAMPLES = {
    {key = 'test:item:sword', icon = 'Interface\\Icons\\INV_Sword_04', name = 'Thornblade', detail = '', quality = 3},
    {key = 'test:item:linen', icon = 'Interface\\Icons\\INV_Fabric_Linen_01', name = 'Linen Cloth', detail = 'x6', quality = 1},
    {key = 'test:money', icon = MONEY_ICON, name = MoneyText(123567), r = 1, g = .82, b = .2},
    {key = 'test:currency', icon = CURRENCY_ICON, name = "Merchant's Favor", detail = '+12', quality = 2},
    {key = 'test:honor', atlas = HONOR_ATLAS, name = HONOR or 'Honor', detail = '+250', quality = 2, r = 1, g = .82, b = .2},
    {key = 'test:reputation', icon = REPUTATION_ICON, name = 'Stormwind Rep', detail = '+350', quality = 2, r = .5, g = .75, b = 1},
    {key = 'test:item:quest', icon = 'Interface\\Icons\\INV_Misc_Bandana_03', name = 'Red Linen Bandana', quality = 1, questItem = true},
}
local commandTestGeneration = 0

local function SampleData(sample, total)
    local data = {}
    for key, value in pairs(sample) do
        if key ~= 'key' then data[key] = value end
    end
    if sample.key == 'test:item:linen' then
        data.detail = 'x' .. FormatAmount(6 * total)
    elseif sample.key == 'test:item:sword' then
        data.detail = total > 1 and ('x' .. FormatAmount(total)) or ''
    elseif sample.key == 'test:money' then
        data.name = MoneyText(123567 * total)
    elseif sample.key == 'test:currency' then
        data.detail = '+' .. FormatAmount(12 * total)
    elseif sample.key == 'test:honor' then
        data.detail = '+' .. FormatAmount(250 * total)
    elseif sample.key == 'test:reputation' then
        data.detail = '+' .. FormatAmount(350 * total)
    end
    return data
end

local function AddSamples(editPreview, first, last)
    local prefix = editPreview and 'edit:' or 'test:'
    for index = first, last do
        local sample = SAMPLES[index]
        local data = SampleData(sample, 1)
        Emit(prefix .. sample.key, 1, function() return data end, nil, true, editPreview)
    end
end

local function StartCommandTest()
    local generation = commandTestGeneration
    if not (C_Timer and C_Timer.After) then
        AddSamples(false, 1, #SAMPLES)
        return
    end

    local function ArriveAfter(delay, first, last)
        C_Timer.After(delay, function()
            if generation == commandTestGeneration and Feed.active then
                AddSamples(false, first, last)
            end
        end)
    end

    AddSamples(false, 1, 2)
    ArriveAfter(.45, 3, 4)
    ArriveAfter(1.1, 5, 5)
    ArriveAfter(1.75, 6, #SAMPLES)
end

local function SimulationInterval()
    local eligible = 0
    local minimumQuality = NormalizeQuality(DB().minimumQuality)
    for _, sample in ipairs(SAMPLES) do
        local isItem = sample.key:sub(1, 10) == 'test:item:'
        if not isItem or sample.quality >= minimumQuality then eligible = eligible + 1 end
    end
    local slots = math.min(math.max(1, eligible), NormalizeVisibleRows(DB().visibleRows))
    return (NormalizeDuration(DB().displaySeconds) + FADE_OUT_SECONDS) / slots
end

local function EmitSimulationSample()
    if not Feed.testMode or not Feed.editing or not IsVisibleInEditMode() then return end
    local minimumQuality = NormalizeQuality(DB().minimumQuality)
    for _ = 1, #SAMPLES do
        Feed.simulationIndex = (Feed.simulationIndex or 0) % #SAMPLES + 1
        local sample = SAMPLES[Feed.simulationIndex]
        local isItem = sample.key:sub(1, 10) == 'test:item:'
        if not isItem or sample.quality >= minimumQuality then
            Emit('preview:' .. sample.key, 1, function(total)
                return SampleData(sample, total)
            end, nil, true, false, true)
            return
        end
    end
end

local function ScheduleSimulation(generation)
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(SimulationInterval(), function()
        if not Feed.testMode or Feed.simulationGeneration ~= generation then return end
        EmitSimulationSample()
        ScheduleSimulation(generation)
    end)
end

local function RestartSimulationSchedule()
    if not Feed.testMode then return end
    Feed.simulationGeneration = (Feed.simulationGeneration or 0) + 1
    ScheduleSimulation(Feed.simulationGeneration)
end

local function ClearSimulatedRows()
    ClearRows(function(entry) return entry.simulation == true end)
end

function Feed:SetTestMode(enabled)
    if not (self.settings and self.settings.enabled == true) then return end
    self.settings.previewEnabled = enabled == true
    self:RefreshEditModeVisibility()
end

function Feed:RunPreview(enabled)
    enabled = enabled == true and self.editing == true and IsVisibleInEditMode()
    if not enabled then
        self.testMode = false
        self.simulationGeneration = (self.simulationGeneration or 0) + 1
        ClearSimulatedRows()
        return
    end
    if self.testMode then return end
    self.testMode = true
    self.simulationGeneration = (self.simulationGeneration or 0) + 1
    self.simulationIndex = 0
    local generation = self.simulationGeneration
    EmitSimulationSample()
    ScheduleSimulation(generation)
end

local function PrepareEditModeSampleSlots()
    local wanted = math.min(#SAMPLES, NormalizeVisibleRows(DB().visibleRows))
    local needed = math.max(0, #activeRows + wanted - NormalizeVisibleRows(DB().visibleRows))
    local originalOrder = {}
    for index, entry in ipairs(activeRows) do originalOrder[entry] = index end
    local demoted = {}
    for index = #activeRows, 1, -1 do
        if needed <= 0 then break end
        local entry = activeRows[index]
        if not entry.editPreview then
            table.remove(activeRows, index)
            ReleaseFrame(entry.frame)
            entry.frame = nil
            entry.pending = true
            entry.expires, entry.born, entry.duration = nil, nil, nil
            demoted[#demoted + 1] = entry
            needed = needed - 1
        end
    end
    if needed > 0 then
        for index = #activeRows, 1, -1 do
            if needed <= 0 then break end
            local entry = table.remove(activeRows, index)
            ReleaseFrame(entry.frame)
            entry.frame = nil
            entry.pending = true
            entry.expires, entry.born, entry.duration = nil, nil, nil
            demoted[#demoted + 1] = entry
            needed = needed - 1
        end
    end
    PrependQueuedEntries(demoted, originalOrder)
end

function Feed.Test(editPreview)
    if not anchor or not (Feed.settings and Feed.settings.enabled == true) then return end
    editPreview = editPreview == true
    Feed.ClearTests(editPreview)
    if editPreview then
        PrepareEditModeSampleSlots()
        AddSamples(true, 1, #SAMPLES)
    else
        StartCommandTest()
    end
end

function Feed.ClearTests(editPreview)
    editPreview = editPreview == true
    if not editPreview then commandTestGeneration = commandTestGeneration + 1 end
    ClearRows(function(row)
        return row.test and not row.simulation and (row.editPreview == true) == editPreview
    end)
end

function Feed.Count()
    return #activeRows + #queuedRows
end

function Feed:Place(layout)
    self.layout = layout or self.layout or '__fallback'
    if type(self.settings.positions) ~= 'table' then self.settings.positions = {} end
    local position = self.settings.positions[self.layout] or defaultPosition
    anchor:ClearAllPoints()
    local point = type(position.point) == 'string' and position.point or defaultPosition.point
    local x = tonumber(position.x) or defaultPosition.x
    local baseHeight = tonumber(position.height) or Styles:GetHeight(DB().style, DB().rowHeightPercent)
    local currentHeight = self.layoutHeight or baseHeight
    local y = (tonumber(position.y) or defaultPosition.y)
        + GrowthShift(point) * (currentHeight - baseHeight)
    anchor:SetPoint(point, UIParent, point, x, y)
    self.appliedPoint, self.appliedX, self.appliedY = point, x, y
end

function Feed:RefreshEditModeVisibility()
    local shown = self.settings.enabled == true and self.editing and IsVisibleInEditMode()
    local run = shown == true and self.settings.previewEnabled == true
    if run ~= (self.testMode == true) then self:RunPreview(run) end
    Feed.ClearTests(true)
    Layout()
end

function Feed:SetEditMode(editing)
    self.editing = self.settings and self.settings.enabled == true and editing == true
    anchor:SetFrameStrata(self.editing and 'MEDIUM' or self.settings.feedStrata)
    self:RefreshEditModeVisibility()
end

function Feed:SetupEditMode()
    if not (self.settings and self.settings.enabled == true) then return false end
    if self.editModeSetup then
        if ns.EditModeVisibility then
            ns.EditModeVisibility:Register('lootFeed', 'Loot Feed', anchor,
                function() self:RefreshEditModeVisibility() end)
        end
        local lib = ns.LibEditMode
        if lib and lib.IsInEditMode and lib:IsInEditMode() then self:SetEditMode(true) end
        self:RefreshEditModeVisibility()
        return true
    end
    local lib = ns.LibEditMode
    if not (lib and lib.AddFrame and lib.RegisterCallback) then
        self.fallbackDrag = true
        anchor:SetMovable(true)
        anchor:EnableMouse(true)
        anchor:RegisterForDrag('LeftButton')
        anchor:SetScript('OnDragStart', function()
            if IsShiftKeyDown and IsShiftKeyDown() then anchor:StartMoving() end
        end)
        anchor:SetScript('OnDragStop', function()
            anchor:StopMovingOrSizing()
            SaveFallbackPosition()
        end)
        self.editModeSetup = true
        return
    end

    lib:AddFrame(anchor, function(_, layout, point, x, y)
        self.layout = layout or '__fallback'
        self.settings.positions[self.layout] = {point = point, x = x, y = y, height = anchor:GetHeight()}
        self.appliedPoint, self.appliedX, self.appliedY = point, x, y
    end, {point = defaultPosition.point, x = defaultPosition.x, y = defaultPosition.y}, 'Loot Feed')

    local selection = lib.frameSelections and lib.frameSelections[anchor]
    if selection then selection:HookScript('OnShow', RaiseEditModeSelection) end

    if lib.AddFrameSettings and lib.SettingType then
        local types, controls = lib.SettingType, {}
        if types.Dropdown then
            local values = {}
            for index, name in ipairs(Styles.names) do values[#values + 1] = {text = name, value = index} end
            controls[#controls + 1] = {
                kind = types.Dropdown, name = 'Style', default = 1, values = values,
                get = function() return Styles:GetStyle(self.settings.style) end,
                set = function(_, value) ns:SetSetting('lootFeed', 'style', value) end,
            }

            controls[#controls + 1] = {
                kind = types.Dropdown, name = 'Layout', default = 'LEFT',
                values = {{text = 'Left', value = 'LEFT'}, {text = 'Right', value = 'RIGHT'}},
                get = function() return NormalizeSide(self.settings.feedSide) end,
                set = function(_, value) ns:SetSetting('lootFeed', 'feedSide', value) end,
            }

            controls[#controls + 1] = {
                kind = types.Dropdown, name = 'Frame strata', default = defaults.feedStrata,
                desc = 'Choose how high the loot feed draws relative to other interface frames.',
                values = FRAME_STRATA_OPTIONS,
                get = function() return NormalizeFrameStrata(self.settings.feedStrata) end,
                set = function(_, value) ns:SetSetting('lootFeed', 'feedStrata', value) end,
            }

            local qualityValues = {{text = 'Any quality', value = -1}}
            for quality = 0, 8 do
                if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
                    qualityValues[#qualityValues + 1] = {
                        text = _G['ITEM_QUALITY' .. quality .. '_DESC'] or ('Quality ' .. quality),
                        value = quality,
                    }
                end
            end
            controls[#controls + 1] = {
                kind = types.Dropdown, name = 'Minimum item quality', default = defaults.minimumQuality,
                values = qualityValues,
                get = function() return NormalizeQuality(self.settings.minimumQuality) end,
                set = function(_, value) ns:SetSetting('lootFeed', 'minimumQuality', value) end,
            }
        end
        if types.Slider then
            for _, entry in ipairs({
                {'Scale', 'feedScale', .5, 2, .1},
                {'Width', 'feedWidth', 240, 520, 10},
                {'Row height (%)', 'rowHeightPercent', 70, 150, 5},
                {'Visible frames', 'visibleRows', 1, MAX_RENDERED_ROWS, 1},
                {'Display duration', 'displaySeconds', 1, 10, 1},
            }) do
                local label, key, low, high, step = (unpack or table.unpack)(entry)
                controls[#controls + 1] = {
                    kind = types.Slider, name = label, default = defaults[key],
                    minValue = low, maxValue = high, valueStep = step,
                    formatter = key == 'feedScale' and FormatScale
                        or (key == 'displaySeconds' and FormatDuration or nil),
                    get = function()
                        if key == 'feedScale' then return NormalizeScale(self.settings[key]) end
                        if key == 'visibleRows' then return NormalizeVisibleRows(self.settings[key]) end
                        if key == 'displaySeconds' then return NormalizeDuration(self.settings[key]) end
                        return self.settings[key]
                    end,
                    set = function(_, value)
                        if key == 'feedScale' then value = NormalizeScale(value) end
                        if key == 'visibleRows' then value = NormalizeVisibleRows(value) end
                        if key == 'displaySeconds' then value = NormalizeDuration(value) end
                        ns:SetSetting('lootFeed', key, value)
                    end,
                }
            end
        end
        if types.Checkbox then
            controls[#controls + 1] = {
                kind = types.Checkbox, name = 'Grow upward', default = true,
                get = function() return self.settings.feedGrow == 'UP' end,
                set = function(_, value) ns:SetSetting('lootFeed', 'feedGrow', value and 'UP' or 'DOWN') end,
            }
            controls[#controls + 1] = {
                kind = types.Checkbox, name = 'Test mode', default = false,
                desc = 'Simulate incoming loot to preview the feed timer, fades, queue and layout.',
                get = function() return self.settings.previewEnabled == true end,
                set = function(_, value) self:SetTestMode(value) end,
            }
        end
        lib:AddFrameSettings(anchor, controls)
    end

    if lib.AddFrameSettingsButtons then
        lib:AddFrameSettingsButtons(anchor, {{text = 'Open Loot Feed Settings', click = function()
            if EditModeManagerFrame and EditModeManagerFrame:IsShown() then EditModeManagerFrame:Hide() end
            local category = ns.settingsCategories and ns.settingsCategories.lootFeed
            if category then Settings.OpenToCategory(category:GetID()) end
        end}})
    end
    lib:RegisterCallback('layout', function(layout) self:Place(layout) end)
    lib:RegisterCallback('enter', function() self:SetEditMode(true) end)
    lib:RegisterCallback('exit', function() self:SetEditMode(false) end)
    if lib.GetActiveLayoutName then self:Place(lib:GetActiveLayoutName()) end
    if lib.IsInEditMode and lib:IsInEditMode() then self:SetEditMode(true) end
    RaiseEditModeSelection()
    if ns.EditModeVisibility then
        ns.EditModeVisibility:Register('lootFeed', 'Loot Feed', anchor, function()
            self:RefreshEditModeVisibility()
        end)
    end
    self.editModeSetup = true
    return true
end

local function ReflowVisibleRows()
    local limit = NormalizeVisibleRows(DB().visibleRows)
    local originalOrder = {}
    for index, entry in ipairs(activeRows) do originalOrder[entry] = index end
    local demoted = {}
    while #activeRows > limit do
        local index = #activeRows
        for candidate = #activeRows, 1, -1 do
            if not activeRows[candidate].editPreview then index = candidate; break end
        end
        local entry = table.remove(activeRows, index)
        ReleaseFrame(entry.frame)
        entry.frame = nil
        entry.pending = true
        entry.expires, entry.born, entry.duration = nil, nil, nil
        demoted[#demoted + 1] = entry
    end
    PrependQueuedEntries(demoted, originalOrder)
    PromoteQueuedRows()
    Layout()
    UpdateTicker()
end

-- Both consumers use the same localized messages and roll-award correlation.
function Feed:RefreshItemEvents()
    if not events then return end
    -- Loot History consumes the feed's shared localized loot parser for award
    -- counts even when its visual feed is disabled.
    if self.active or (ns.LootHistory and ns.LootHistory.active) then
        events:RegisterEvent('CHAT_MSG_LOOT')
        pcall(events.RegisterEvent, events, 'LOOT_ITEM_ROLL_WON')
    else
        events:UnregisterEvent('CHAT_MSG_LOOT')
        pcall(events.UnregisterEvent, events, 'LOOT_ITEM_ROLL_WON')
        ResetAwardReports()
    end
end

function Feed:OnSettingsChanged(setting)
    if not self.settings then return end
    self.settings.rowHeightPercent = math.max(70, math.min(150, tonumber(self.settings.rowHeightPercent) or 100))
    self.settings.feedScale = NormalizeScale(self.settings.feedScale)
    self.settings.style = Styles:GetStyle(self.settings.style)
    self.settings.feedSide = NormalizeSide(self.settings.feedSide)
    self.settings.feedStrata = NormalizeFrameStrata(self.settings.feedStrata)
    self.settings.visibleRows = NormalizeVisibleRows(self.settings.visibleRows)
    self.settings.minimumQuality = NormalizeQuality(self.settings.minimumQuality)
    self.settings.displaySeconds = NormalizeDuration(self.settings.displaySeconds)
    local width = tonumber(self.settings.feedWidth) or defaults.feedWidth
    self.settings.feedWidth = math.max(240, math.min(520, width))
    if type(self.settings.positions) ~= 'table' then self.settings.positions = {} end
    if setting == 'enabled' then
        if self.settings.enabled then
            self:SetupEditMode()
        else
            self.editing = false
            self.simulationGeneration = (self.simulationGeneration or 0) + 1
            commandTestGeneration = commandTestGeneration + 1
            if ns.EditModeVisibility then ns.EditModeVisibility:Unregister('lootFeed') end
        end
    end
    anchor:SetFrameStrata(self.editing and 'MEDIUM' or self.settings.feedStrata)
    if self.settings.feedGrow ~= 'UP' and self.settings.feedGrow ~= 'DOWN' then
        self.settings.feedGrow = defaults.feedGrow
    end
    if setting == 'style' or setting == 'rowHeightPercent' then
        for _, entry in ipairs(activeRows) do
            Styles:Apply(entry.frame, self.settings.style, self.settings.feedSide, self.settings.rowHeightPercent)
        end
        Layout()
        return
    elseif setting == 'feedSide' then
        for _, entry in ipairs(activeRows) do
            Styles:Apply(entry.frame, self.settings.style, self.settings.feedSide, self.settings.rowHeightPercent)
        end
        Layout()
        return
    elseif setting == 'feedStrata' then
        RaiseEditModeSelection()
        Layout()
        return
    elseif setting == 'visibleRows' then
        ReflowVisibleRows()
        RestartSimulationSchedule()
        return
    end
    if setting == 'minimumQuality' then
        ClearRows(function(row)
            local isItem = row.key and row.key:sub(1, 5) == 'item:'
            if row.simulation and row.key then isItem = row.key:find('test:item:', 1, true) ~= nil end
            return (not row.test or row.simulation) and isItem
                and type(row.quality) == 'number' and row.quality < self.settings.minimumQuality
        end)
        RestartSimulationSchedule()
        return
    elseif setting == 'displaySeconds' then
        local now = GetTime()
        for _, entry in ipairs(activeRows) do
            if not entry.editPreview then
                entry.born = now
                entry.duration = self.settings.displaySeconds
                entry.expires = now + entry.duration
                entry.frame:SetAlpha(1)
                SetRowProgress(entry.frame, 1)
            end
        end
        UpdateTicker()
        RestartSimulationSchedule()
        return
    end

    anchor:SetScale(self.settings.feedScale)
    self:Place()
    events:UnregisterAllEvents()
    if self.settings.enabled then
        self.active = true
        bagQuestItems, requiredQuestItems = nil, nil
        events:RegisterEvent('QUEST_LOG_UPDATE')
        events:RegisterEvent('BAG_UPDATE_DELAYED')
        events:RegisterEvent('CHAT_MSG_MONEY')
        pcall(events.RegisterEvent, events, 'CURRENCY_DISPLAY_UPDATE')
        pcall(events.RegisterEvent, events, 'CHAT_MSG_COMBAT_HONOR_GAIN')
        pcall(events.RegisterEvent, events, 'CHAT_MSG_COMBAT_FACTION_CHANGE')
    else
        self.active = false
        ClearRows(function() return true end)
    end
    self:RefreshItemEvents()
    self:RefreshEditModeVisibility()
    Layout()
end

function Feed:Initialize()
    self.settings = ns:GetSettings('lootFeed')
    self.settings.rowHeightPercent = math.max(70, math.min(150, tonumber(self.settings.rowHeightPercent) or 100))
    self.settings.feedScale = NormalizeScale(self.settings.feedScale)
    self.settings.style = Styles:GetStyle(self.settings.style)
    self.settings.feedSide = NormalizeSide(self.settings.feedSide)
    self.settings.feedStrata = NormalizeFrameStrata(self.settings.feedStrata)
    self.settings.visibleRows = NormalizeVisibleRows(self.settings.visibleRows)
    self.settings.minimumQuality = NormalizeQuality(self.settings.minimumQuality)
    self.settings.displaySeconds = NormalizeDuration(self.settings.displaySeconds)
    local width = tonumber(self.settings.feedWidth) or defaults.feedWidth
    self.settings.feedWidth = math.max(240, math.min(520, width))
    if type(self.settings.positions) ~= 'table' then self.settings.positions = {} end
    anchor = CreateFrame('Frame', 'zTweaksLootFeed', UIParent)
    anchor:SetFrameStrata(self.editing and 'MEDIUM' or self.settings.feedStrata)
    anchor:SetClampedToScreen(true)
    self.layoutHeight = Styles:GetHeight(self.settings.style, self.settings.rowHeightPercent)
    anchor:SetSize(self.settings.feedWidth, self.layoutHeight)
    self.anchor = anchor
    events = CreateFrame('Frame')
    events:SetScript('OnEvent', OnEvent)
    self.events = events
    self:OnSettingsChanged()
    self:SetupEditMode()
    return true
end

ns:RegisterModule('lootFeed', Feed, defaults)
