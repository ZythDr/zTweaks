local _, ns = ...
local Autoscan = {}
ns.AuctionatorAutoscan = Autoscan

local MIN_OPEN_SECONDS, MAX_WAIT_SECONDS = 3, 12
local SCAN_NOW_UNLOCK_SECONDS = 1.5
local MIN_COUNTDOWN_SECONDS, MAX_COUNTDOWN_SECONDS, DEFAULT_COUNTDOWN_SECONDS = 3, 10, 5
local SCANNERS = {'IncrementalScan', 'FullScan'}
local events, bus, scanEvents, signalNames, overlay, visit, scanSession
local activeScans = {}
local guardedAuctionatorSearchBox
local RestoreAuctionatorSearchFocus

local function Settings()
    return ns:GetSettings('miscTweaks')
end

local function NormalizeCountdownDuration(value)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then
        value = DEFAULT_COUNTDOWN_SECONDS
    end
    value = math.max(MIN_COUNTDOWN_SECONDS, math.min(MAX_COUNTDOWN_SECONDS, value))
    return math.floor(value + .5)
end

local function Notify(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cff33ff99zTweaks:|r ' .. message) end
end

local function GetAuctionator()
    if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded('Auctionator') then
        return nil, 'Enable Auctionator to use zTweaks autoscan.'
    end
    local addon = Auctionator
    if not addon then return nil, 'Enable Auctionator to use zTweaks autoscan.' end
    local config, ah, eventBus = addon.Config, addon.AH, addon.EventBus
    if not (config and config.Options and config.Options.AUTOSCAN and config.Options.REPLICATE_SCAN
        and type(config.Get) == 'function' and ah and type(ah.IsNotThrottled) == 'function'
        and eventBus and type(eventBus.Register) == 'function' and type(eventBus.Unregister) == 'function'
        and addon.Variables and type(addon.Variables.GetConnectedRealmRoot) == 'function') then
        return nil, 'This version of Auctionator is incompatible with zTweaks autoscan.'
    end
    for _, scanner in ipairs(SCANNERS) do
        local signals = addon[scanner] and addon[scanner].Events
        if not (signals and signals.ScanStart and signals.ScanComplete and signals.ScanFailed) then
            return nil, 'This version of Auctionator is incompatible with zTweaks autoscan.'
        end
    end
    if config.Get(config.Options.AUTOSCAN) then
        return addon, 'Disable Auctionator’s built-in autoscan before using zTweaks autoscan.'
    end
    return addon
end

function Autoscan:GetCompatibilityNotice()
    local _, notice = GetAuctionator()
    return notice
end

local function GetAuctionatorSearchBox()
    -- Auctionator registers this Shopping tab under AuctionatorShoppingFrame;
    -- its XML template exposes the actual search EditBox as SearchOptions.SearchString.
    local shoppingFrame = _G and _G.AuctionatorShoppingFrame
    return shoppingFrame and shoppingFrame.SearchOptions and shoppingFrame.SearchOptions.SearchString
end

local function Dismiss(restoreSearchFocus)
    if visit then visit.done = true end
    scanSession = nil
    if overlay then
        overlay:SetScript('OnUpdate', nil)
        overlay:Hide()
    end
    if restoreSearchFocus == true and not next(activeScans) and RestoreAuctionatorSearchFocus then
        RestoreAuctionatorSearchFocus()
    end
end

local function SetScanProgress(request, progress)
    if scanSession ~= request or request.state ~= 'scanning' or request.visit ~= visit
        or request.visit.done or request.overlay ~= overlay or not overlay:IsVisible() then return end
    progress = tonumber(progress)
    if not progress or progress ~= progress then return end
    progress = math.max(0, math.min(1, progress))
    overlay.bar:SetValue(progress)
    local label = ('%d%%'):format(math.floor(progress * 100))
    if overlay.progressText:GetText() ~= label then overlay.progressText:SetText(label) end
end

local function BeginScanOverlay(request)
    if scanSession ~= request or request.visit ~= visit or request.visit.done
        or request.overlay ~= overlay or not overlay:IsVisible() then return false end
    request.state = 'scanning'
    overlay.state = 'scanning'
    overlay:SetScript('OnUpdate', nil)
    overlay.message:SetText('Auctionator is performing a full scan.')
    overlay.bar:SetMinMaxValues(0, 1)
    overlay.progressText:Show()
    overlay.scanNow:Hide()
    overlay.skipScan:SetText('Hide Progress')
    overlay.skipScan:ClearAllPoints()
    overlay.skipScan:SetPoint('TOP', overlay.panel, 'TOP', 0, -91)
    overlay.instruction:SetText('Click outside this panel to hide progress.')
    overlay.instruction:SetShown(Settings().auctionatorBackgroundSkip)
    SetScanProgress(request, 0)
    return true
end

local function CompleteScanOverlay(request)
    if scanSession ~= request then return end
    if not overlay or request.overlay ~= overlay or request.visit ~= visit or request.visit.done
        or not overlay:IsVisible() or overlay.state ~= 'scanning' then
        scanSession = nil
        return
    end
    request.state = 'complete'
    overlay.state = 'complete'
    overlay.bar:SetValue(1)
    overlay.progressText:SetText('100%')
    overlay.message:SetText('Scan complete.')
    C_Timer.After(.75, function()
        if scanSession == request and overlay == request.overlay and visit == request.visit
            and not request.visit.done and overlay:IsVisible() and overlay.state == 'complete' then
            Dismiss(true)
        end
    end)
end

function Autoscan:ReceiveEvent(event, eventData)
    local signal = scanEvents and scanEvents[event]
    if not signal then return end
    if signal.kind == 'ScanStart' then
        activeScans[signal.scanner] = true
        local request = scanSession
        if request and request.state == 'requested' and request.scanner == signal.scanner
            and request.visit == visit and not request.visit.done then
            if request.progressEvent then
                if not BeginScanOverlay(request) then scanSession = nil end
            else
                -- Older Auctionator builds without progress events retain the
                -- previous behavior and do not show fabricated progress.
                Dismiss()
            end
        elseif overlay and overlay:IsVisible() and overlay.state == 'countdown' then
            -- A separate manual Auctionator scan supersedes this countdown,
            -- but does not get a zTweaks progress overlay.
            Dismiss()
        end
    elseif signal.kind == 'ScanProgress' then
        if scanSession and scanSession.scanner == signal.scanner then
            SetScanProgress(scanSession, eventData)
        end
    else
        activeScans[signal.scanner] = nil
        if signal.kind == 'ScanComplete' then
            -- Auctionator emits this after price database processing finishes.
            local key = Auctionator.Variables.GetConnectedRealmRoot()
            local saved = zTweaksDB.auctionatorLastSuccessfulScan or {}
            zTweaksDB.auctionatorLastSuccessfulScan = saved
            saved[key] = time()
            if scanSession and scanSession.scanner == signal.scanner then
                CompleteScanOverlay(scanSession)
            end
        elseif scanSession and scanSession.scanner == signal.scanner then
            -- Auctionator emits ScanFailed on interruption (including closing
            -- the house). End our presentation without claiming success.
            local request = scanSession
            scanSession = nil
            if overlay and overlay == request.overlay and overlay:IsVisible() then Dismiss(true) end
        end
    end
end

local function ListenToAuctionator(addon)
    if bus or not addon then return end
    bus, scanEvents, signalNames = addon.EventBus, {}, {}
    for _, scanner in ipairs(SCANNERS) do
        for _, kind in ipairs({'ScanStart', 'ScanProgress', 'ScanComplete', 'ScanFailed'}) do
            local name = addon[scanner].Events[kind]
            if name then
                scanEvents[name] = {scanner = scanner, kind = kind}
                signalNames[#signalNames + 1] = name
            end
        end
    end
    bus:Register(Autoscan, signalNames)
end

local function Scanning(addon)
    local state = addon.State or {}
    return next(activeScans) ~= nil
        or (state.FullScanFrameRef and state.FullScanFrameRef.inProgress)
        or (state.IncrementalScanFrameRef and state.IncrementalScanFrameRef.doingFullScan)
end

local function SelectedScanner(addon)
    local config = addon.Config
    local replicate = config.Get(config.Options.REPLICATE_SCAN)
    local state = addon.State or {}
    local scanner
    if replicate then scanner = state.FullScanFrameRef
    else scanner = state.IncrementalScanFrameRef end
    if scanner and type(scanner.InitiateScan) == 'function'
        and (not replicate or type(scanner.CanInitiate) == 'function') then
        return scanner, replicate
    end
end

local function UpdateCountdown(requestScan)
    if not visit or visit.done or not overlay or overlay.state ~= 'countdown' then return end
    local now = GetTime()
    local remaining = math.max(0, visit.deadline - now)
    overlay.bar:SetValue(remaining)
    local seconds = math.ceil(remaining)
    if overlay.seconds ~= seconds then
        overlay.seconds = seconds
        overlay.message:SetText(seconds > 0 and
            ('Auctionator will begin a full scan in %d seconds.'):format(seconds) or 'Waiting for Auction House…')
    end
    if now >= visit.deadline + MAX_WAIT_SECONDS then
        Dismiss(true)
        Notify('Auctionator was unable to start a full scan during the countdown.')
        return
    end

    -- Update readiness periodically while visible and always recheck on a click.
    if not requestScan and now < visit.nextCheck then return end
    visit.nextCheck = now + .15
    local addon, notice = GetAuctionator()
    if notice then
        Dismiss(AuctionHouseFrame:IsVisible())
        Notify(notice)
        return
    end
    if not AuctionHouseFrame:IsVisible() or Scanning(addon) then
        Dismiss()
        return
    end
    local scanner, replicate = SelectedScanner(addon)
    local queue = addon.AH.Queue and addon.AH.Queue.queue
    local auctionatorReady = scanner
        and addon.AH.IsNotThrottled()
        and (not queue or #queue == 0)
        and (not replicate or scanner:CanInitiate())
    local scanNowUnlocked = now >= visit.opened + SCAN_NOW_UNLOCK_SECONDS
    local automaticReady = now >= visit.opened + MIN_OPEN_SECONDS and auctionatorReady
    overlay.scanNow:SetEnabled(not not scanNowUnlocked)
    if (requestScan and scanNowUnlocked) or (not requestScan and automaticReady and remaining == 0) then
        if not scanner then
            Notify('Auctionator is still preparing its scan controls.')
            return
        end
        local scanType = replicate and 'FullScan' or 'IncrementalScan'
        local request = {
            scanner = scanType,
            scannerFrame = scanner,
            visit = visit,
            overlay = overlay,
            progressEvent = addon[scanType].Events.ScanProgress,
            state = 'requested',
        }
        scanSession = request
        local ok = pcall(request.scannerFrame.InitiateScan, request.scannerFrame)
        if not ok then
            if scanSession == request then Dismiss(true) end
            Notify('Auctionator could not start the full scan.')
        elseif scanSession == request and request.state == 'requested' then
            -- Auctionator rejected the request without emitting ScanStart.
            Dismiss(true)
        end
    end
end

local function CreateProgressController(clip, fillWidth)
    local progress = {clip = clip, fillWidth = fillWidth, minimum = 0, maximum = 1, value = 0}
    function progress:SetMinMaxValues(minimum, maximum)
        self.minimum, self.maximum = minimum, maximum
    end
    function progress:SetValue(value)
        self.value = value
        local span = self.maximum - self.minimum
        local fraction = span > 0 and (value - self.minimum) / span or 0
        fraction = math.max(0, math.min(1, fraction))
        self.clip:SetWidth(self.fillWidth * fraction)
        self.clip:SetShown(fraction > 0)
    end
    function progress:GetValue()
        return self.value
    end
    return progress
end

local RED_BUTTON_STATES = {
    normal = {'128-RedButton-Left', '_128-RedButton-Center', '128-RedButton-Right'},
    pressed = {'128-RedButton-Left-Pressed', '_128-RedButton-Center-Pressed', '128-RedButton-Right-Pressed'},
    disabled = {'128-RedButton-Left-Disabled', '_128-RedButton-Center-Disabled', '128-RedButton-Right-Disabled'},
}

local function ApplyNativeRedButton(button)
    for _, getter in ipairs({'GetNormalTexture', 'GetPushedTexture', 'GetDisabledTexture'}) do
        local texture = button[getter](button)
        if texture then texture:SetAlpha(0) end
    end
    local height, scale = button:GetHeight(), button:GetHeight() / 128
    local left, center, right = button:CreateTexture(nil, 'ARTWORK', nil, -1),
        button:CreateTexture(nil, 'ARTWORK', nil, -1), button:CreateTexture(nil, 'ARTWORK', nil, -1)
    left:SetSize(114 * scale, height)
    left:SetPoint('TOPLEFT'); left:SetPoint('BOTTOMLEFT')
    center:SetPoint('TOPLEFT', left, 'TOPRIGHT')
    center:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', -292 * scale, 0)
    right:SetSize(292 * scale, height)
    right:SetPoint('TOPRIGHT'); right:SetPoint('BOTTOMRIGHT')
    local highlight
    if button.SetHighlightAtlas then
        button:SetHighlightAtlas('128-RedButton-Highlight', 'ADD')
    else
        button:SetHighlightTexture('Interface\\Buttons\\UI-Panel-Button-Highlight', 'ADD')
        highlight = button:GetHighlightTexture()
        if highlight then highlight:SetAtlas('128-RedButton-Highlight', false) end
    end
    highlight = button:GetHighlightTexture()
    if highlight then highlight:SetAllPoints(button) end
    local function UpdateArtwork()
        local atlases = RED_BUTTON_STATES[not button:IsEnabled() and 'disabled'
            or button:GetButtonState() == 'PUSHED' and 'pressed' or 'normal']
        left:SetAtlas(atlases[1], false)
        center:SetAtlas(atlases[2], false)
        right:SetAtlas(atlases[3], false)
    end
    button:HookScript('OnEnable', UpdateArtwork)
    button:HookScript('OnDisable', UpdateArtwork)
    button:HookScript('OnMouseDown', UpdateArtwork)
    button:HookScript('OnMouseUp', UpdateArtwork)
    button:HookScript('OnEnter', UpdateArtwork)
    button:HookScript('OnLeave', UpdateArtwork)
    button:HookScript('OnShow', UpdateArtwork)
    UpdateArtwork()
end

local function CreateOverlay(parent)
    local frame = CreateFrame('Frame', nil, parent)
    frame:SetAllPoints(parent)
    frame:SetFrameStrata('DIALOG')
    frame:Hide()
    frame:SetScript('OnHide', Dismiss)
    frame.state = 'countdown'

    local background = CreateFrame('Button', nil, frame)
    background:SetAllPoints(frame)
    background:RegisterForClicks('AnyUp')
    background:SetScript('OnClick', function()
        if Settings().auctionatorBackgroundSkip then Dismiss(true) end
    end)
    local dim = background:CreateTexture(nil, 'BACKGROUND')
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, .38)

    -- Reuse the game's native metal NineSlice frame and hide its portrait and
    -- close button. This is the same frame family used by the zTweaks options.
    local panel = CreateFrame('Frame', nil, frame, 'PortraitFrameTemplate')
    panel:SetSize(390, 176)
    panel:SetPoint('CENTER')
    panel:SetFrameLevel(background:GetFrameLevel() + 1)
    panel:EnableMouse(true)
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(panel) end
    if panel.CloseButton then panel.CloseButton:Hide() end
    if panel.SetTitle then panel:SetTitle('Auction House Scan')
    elseif panel.TitleText then panel.TitleText:SetText('Auction House Scan') end
    if panel.TitleText then panel.TitleText:SetJustifyH('CENTER') end

    local interior = panel:CreateTexture(nil, 'BORDER', nil, -1)
    interior:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, -26)
    interior:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', 0, 0)
    interior:SetColorTexture(.055, .034, .018, 1)
    frame.interior = interior

    frame.message = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
    frame.message:SetPoint('TOPLEFT', panel, 'TOPLEFT', 22, -39)
    frame.message:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -22, -39)
    frame.message:SetJustifyH('CENTER')

    -- Keep both atlas regions at a fixed aspect ratio. The clipped viewport
    -- narrows from the right, so the textured fill never gets compressed.
    local barWidth = 320
    local barHeight = barWidth * 34 / 736
    local fillWidth = barWidth * 721 / 736
    local fillHeight = barWidth * 25 / 736
    local barBackground = panel:CreateTexture(nil, 'ARTWORK')
    barBackground:SetAtlas('housing-dashboard-fillbar-bar-bg', false)
    barBackground:SetSize(barWidth, barHeight)
    barBackground:SetPoint('TOP', panel, 'TOP', 0, -65)
    local fillClip = CreateFrame('Frame', nil, panel)
    fillClip:SetClipsChildren(true)
    fillClip:SetSize(fillWidth, fillHeight)
    fillClip:SetPoint('LEFT', barBackground, 'LEFT', (barWidth - fillWidth) / 2, 0)
    fillClip:SetPoint('TOP', barBackground, 'TOP', 0, -(barHeight - fillHeight) / 2)
    local fill = fillClip:CreateTexture(nil, 'ARTWORK')
    fill:SetAtlas('housing-dashboard-fillbar-fill', false)
    fill:SetSize(fillWidth, fillHeight)
    fill:SetPoint('LEFT', fillClip, 'LEFT', 0, 0)
    local progressTextFrame = CreateFrame('Frame', nil, panel)
    progressTextFrame:SetAllPoints(barBackground)
    progressTextFrame:SetFrameLevel(fillClip:GetFrameLevel() + 1)
    frame.progressText = progressTextFrame:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
    frame.progressText:SetPoint('CENTER', progressTextFrame, 'CENTER', 0, 0)
    frame.progressText:SetTextColor(1, 1, 1, 1)
    frame.progressText:SetShadowOffset(1, -1)
    frame.progressText:Hide()
    frame.progressBackground = barBackground
    frame.fillClip = fillClip
    frame.fillTexture = fill
    frame.bar = CreateProgressController(fillClip, fillWidth)

    frame.scanNow = ns.OptionsUI.CreateButton(panel, nil, 'Scan Now', 116, function() UpdateCountdown(true) end)
    frame.scanNow:SetPoint('TOPRIGHT', panel, 'TOP', -6, -91)
    ApplyNativeRedButton(frame.scanNow)
    local skip = ns.OptionsUI.CreateButton(panel, nil, 'Skip Scan', 116, function() Dismiss(true) end)
    skip:SetPoint('TOPLEFT', panel, 'TOP', 6, -91)
    ApplyNativeRedButton(skip)
    frame.skipScan = skip
    frame.instruction = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    frame.instruction:SetPoint('TOPLEFT', panel, 'TOPLEFT', 20, -132)
    frame.instruction:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -20, -132)
    frame.instruction:SetJustifyH('CENTER')
    frame.instruction:SetTextColor(.68, .64, .56, 1)
    frame.instruction:SetText('Click outside this panel to skip.')
    frame.panel = panel
    return frame
end

local function ClearAuctionatorSearchFocus()
    local searchBox = GetAuctionatorSearchBox()
    if not searchBox then return end

    if guardedAuctionatorSearchBox ~= searchBox then
        searchBox:HookScript('OnEditFocusGained', function(editBox)
            if overlay and overlay:IsVisible() then editBox:ClearFocus() end
        end)
        guardedAuctionatorSearchBox = searchBox
    end
    searchBox:ClearFocus()
end

RestoreAuctionatorSearchFocus = function()
    local searchBox = GetAuctionatorSearchBox()
    if not searchBox or not AuctionHouseFrame or not AuctionHouseFrame:IsVisible()
        or not searchBox:IsVisible() then return end
    local addon = GetAuctionator()
    if next(activeScans) or (addon and Scanning(addon)) then return end
    searchBox:SetFocus()
end

local function Schedule()
    if not visit or visit.done or visit.deadline then return end
    local addon, notice = GetAuctionator()
    if not addon or notice then
        Dismiss()
        if addon then Notify(notice) end
        return
    end
    ListenToAuctionator(addon)
    if Scanning(addon) then Dismiss(); return end
    local house = AuctionHouseFrame
    if not (house and house:IsVisible() and SelectedScanner(addon)) then return end

    local settings = Settings()
    local interval = settings.auctionatorScanInterval * 60
    local saved = zTweaksDB.auctionatorLastSuccessfulScan
    local last = saved and saved[addon.Variables.GetConnectedRealmRoot()]
    if last and interval > 0 and time() - last < interval then Dismiss(); return end

    overlay = overlay or CreateOverlay(house)
    local duration = NormalizeCountdownDuration(settings.auctionatorCountdownDuration)
    settings.auctionatorCountdownDuration = duration
    scanSession = nil
    overlay.state = 'countdown'
    visit.deadline, visit.nextCheck = GetTime() + duration, 0
    overlay.seconds = nil
    overlay.bar:SetMinMaxValues(0, duration)
    overlay.progressText:SetText('')
    overlay.progressText:Hide()
    overlay.scanNow:ClearAllPoints()
    overlay.scanNow:SetPoint('TOPRIGHT', overlay.panel, 'TOP', -6, -91)
    overlay.scanNow:Show()
    overlay.skipScan:SetText('Skip Scan')
    overlay.skipScan:ClearAllPoints()
    overlay.skipScan:SetPoint('TOPLEFT', overlay.panel, 'TOP', 6, -91)
    overlay.instruction:SetText('Click outside this panel to skip.')
    overlay.instruction:SetShown(settings.auctionatorBackgroundSkip)
    overlay.scanNow:Disable()
    overlay:SetScript('OnUpdate', function() UpdateCountdown(false) end)
    overlay:Show()
    ClearAuctionatorSearchFocus()
    UpdateCountdown(false)
end

local function OnEvent(_, event, name)
    if event == 'ADDON_LOADED' then
        if name == 'Auctionator' then
            ListenToAuctionator(GetAuctionator())
            ns:RefreshOptionsState('miscTweaks', 'auctionatorAutoscanEnabled')
        end
    elseif event == 'AUCTION_HOUSE_CLOSED' then
        Dismiss()
        visit = nil
    elseif event == 'AUCTION_HOUSE_THROTTLED_SYSTEM_READY' then
        if visit and visit.deadline and not visit.done then
            visit.nextCheck = 0
            UpdateCountdown(false)
        end
    elseif event == 'AUCTION_HOUSE_SHOW' or (event == 'PLAYER_INTERACTION_MANAGER_FRAME_SHOW'
        and Enum.PlayerInteractionType and name == Enum.PlayerInteractionType.Auctioneer) then
        if visit then Schedule(); return end
        local opening = {opened = GetTime()}
        visit = opening
        Schedule()
        if not opening.deadline and not opening.done then
            -- Blizzard and Auctionator can finish opening their frames after our event handler.
            C_Timer.After(0, function()
                if visit == opening then Schedule() end
            end)
        end
    end
end

function Autoscan:Refresh(setting)
    if setting == 'auctionatorBackgroundSkip' then
        if overlay then overlay.instruction:SetShown(Settings().auctionatorBackgroundSkip) end
        return
    end
    if not Settings().auctionatorAutoscanEnabled then
        Dismiss()
        visit = nil
        if events then events:UnregisterAllEvents() end
        if bus then bus:Unregister(self, signalNames) end
        bus, scanEvents, signalNames = nil, nil, nil
        wipe(activeScans)
        return
    end
    if not events then
        events = CreateFrame('Frame')
        events:SetScript('OnEvent', OnEvent)
    end
    events:RegisterEvent('AUCTION_HOUSE_SHOW')
    events:RegisterEvent('AUCTION_HOUSE_CLOSED')
    events:RegisterEvent('PLAYER_INTERACTION_MANAGER_FRAME_SHOW')
    events:RegisterEvent('AUCTION_HOUSE_THROTTLED_SYSTEM_READY')
    events:RegisterEvent('ADDON_LOADED')
    ListenToAuctionator(GetAuctionator())
end
