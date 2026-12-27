local _, ns = ...
local KEY = 'worldMapPings'
local Pins = {}
ns:RegisterModule(KEY, Pins, {
    enabled = true, broadcast = false, autoAccept = false, protectPersonalWaypoint = true,
    notifyWhenBroadcastDisabled = true, shareBinding = '', quickShare = true,
})

local PREFIX, VERSION = 'zTweaksMapPin', '1:'
local MAX_PAYLOAD = 254 - #PREFIX
local COOLDOWN = .5
local WAYPOINT_ROUNDING_TOLERANCE = .00015
local WAYPOINT_PIN = 'WaypointLocationPinTemplate'
local OBSERVER_PRIORITY = 91 -- Native waypoint handling runs at priority 90.
local ENABLED_ATLAS, DISABLED_ATLAS = 'crosshair_crosshairs_64', 'crosshair_unablecrosshairs_64'
local BUTTON_SPACING = 32
local BUTTON_EDGE_TOLERANCE = .5 -- Screen pixels. Adjacent buttons can share a rounded edge.
local MOUSE_BUTTONS = {MiddleButton = 'Middle click', Button4 = 'Mouse Button 4', Button5 = 'Mouse Button 5'}

local function Accessible(value)
    return not issecretvalue or not issecretvalue(value)
end

local function ReadableString(value)
    return Accessible(value) and type(value) == 'string'
end

local function FiniteNumber(value)
    return Accessible(value) and type(value) == 'number' and value > -math.huge and value < math.huge
end

local function InCombat()
    return InCombatLockdown and InCombatLockdown()
end

local function NativeCall(method, ...)
    local func = C_Map and C_Map[method]
    if not func then return false end
    local ok, value = pcall(func, ...)
    if ok and Accessible(value) then return true, value end
    return false
end

local function PointSnapshot(point)
    if not Accessible(point) or (type(point) ~= 'table' and type(point) ~= 'userdata') then return end
    local mapID, position = point.uiMapID, point.position
    if not FiniteNumber(mapID) or mapID < 1 or mapID % 1 ~= 0 or not Accessible(position)
        or (type(position) ~= 'table' and type(position) ~= 'userdata') then return end
    local x, y = position.x, position.y
    if FiniteNumber(x) and FiniteNumber(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        return {mapID = mapID, x = x, y = y}
    end
end

local function CurrentWaypoint()
    local ok, point = NativeCall('GetUserWaypoint')
    if not ok then return false end
    if not point then return true end
    local snapshot = PointSnapshot(point)
    return snapshot ~= nil, snapshot
end

local function SameWaypoint(first, second)
    return first and second and first.mapID == second.mapID and first.x == second.x and first.y == second.y
end

local function SameLocation(first, second)
    return first and second and first.mapID == second.mapID
        and math.abs(first.x - second.x) <= WAYPOINT_ROUNDING_TOLERANCE
        and math.abs(first.y - second.y) <= WAYPOINT_ROUNDING_TOLERANCE
end

local function ValidLink(link)
    if not ReadableString(link) or #VERSION + #link > MAX_PAYLOAD or link:find('%c') then return false end
    local markup = link:match('^|c%x%x%x%x%x%x%x%x(.+)|r$') or link
    local label = markup:match('^|Hworldmap:%d+:%d+:%d+|h%[([^%[%]]+)%]|h$')
    if not label then return false end
    -- The stock embedded waypoint atlas is the only markup allowed inside the label.
    label = label:gsub('|A:Waypoint%-MapPin%-ChatIcon:[%d:%-]+|a', '', 1)
    return not label:find('|', 1, true)
end

local function GroupChannel()
    if not IsInGroup then return end
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return 'INSTANCE_CHAT', LE_PARTY_CATEGORY_INSTANCE end
    if IsInRaid(LE_PARTY_CATEGORY_HOME) then return 'RAID', LE_PARTY_CATEGORY_HOME end
    if IsInGroup(LE_PARTY_CATEGORY_HOME) then return 'PARTY', LE_PARTY_CATEGORY_HOME end
end

local function RealmKey(name, realm)
    return (name .. '-' .. realm:gsub('%s+', '')):lower()
end

function Pins:RefreshRoster()
    local channel, category = GroupChannel()
    local roster, aliases = {}, {}
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if not ReadableString(realm) then realm = '' end
    local function AddAlias(alias, key)
        if aliases[alias] == nil then aliases[alias] = key
        elseif aliases[alias] ~= key then aliases[alias] = false end
    end
    local function Add(unit)
        local name, unitRealm = UnitFullName(unit)
        if not ReadableString(name) or name == '' or not Accessible(unitRealm) then return end
        local fullName = GetUnitName and GetUnitName(unit, true)
        local character = ReadableString(fullName) and fullName:match('^([^-]+)')
        -- Forever chat addresses can contain a first and last name.
        local surnameName = character and character:find(' ', 1, true) and character
        unitRealm = ReadableString(unitRealm) and unitRealm ~= '' and unitRealm or realm
        local key = surnameName and surnameName:lower() or RealmKey(name, unitRealm)
        if roster[key] then return end
        roster[key] = {name = surnameName or name, player = unit == 'player'}
        AddAlias(key, key)
        if surnameName then
            AddAlias(key:gsub(' ', '-'), key)
        elseif unitRealm == realm then
            AddAlias(name:lower(), key)
        end
    end
    if channel then
        Add('player')
        if IsInRaid(category) then
            for index = 1, GetNumGroupMembers(category) do Add('raid' .. index) end
        else
            for index = 1, GetNumSubgroupMembers(category) do Add('party' .. index) end
        end
    end
    if channel ~= self.channel then self.lastReceived = {} end
    for key in pairs(self.lastReceived) do
        if not roster[key] then self.lastReceived[key] = nil end
    end
    self.channel, self.roster, self.aliases = channel, roster, aliases
end

function Pins:ShareWaypoint()
    if not self.settings.enabled or not self.prefixRegistered or InCombat() then return end
    local channel = GroupChannel()
    local now = GetTime()
    if not channel or now < self.nextSend then return end
    local ok, link = NativeCall('GetUserWaypointHyperlink')
    if not ok or not ValidLink(link) then return end

    self.nextSend = now + COOLDOWN
    local sent, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, VERSION .. link, channel)
    local results = Enum and Enum.SendAddonMessageResult
    return sent and Accessible(result) and (result == true or (results and result == results.Success)
        or (not results and result == nil))
end

function Pins:TryAccept(point, incoming)
    if not self.settings.broadcast then return false, 'broadcast-disabled' end
    if not self.settings.autoAccept then return false, 'auto-accept-disabled' end
    if InCombat() then return false, 'combat' end
    if self.settings.protectPersonalWaypoint then
        local known, current = CurrentWaypoint()
        if not known then return false, 'waypoint-state-unavailable' end
        if current and not SameWaypoint(self.autoWaypoint, current) then return false, 'personal-protected' end
    end
    local allowed, canSet = NativeCall('CanSetUserWaypointOnMap', incoming.mapID)
    if not allowed or canSet ~= true then return false, 'cannot-place' end
    local previousOwner = self.autoWaypoint
    local ok, placed = NativeCall('SetUserWaypoint', point)
    -- Read back the stored coordinates because the client can normalize them.
    local _, current = CurrentWaypoint()
    if not ok or placed ~= true then
        self.autoWaypoint = SameWaypoint(previousOwner, current) and previousOwner or nil
        return false, 'placement-failed'
    end
    if SameLocation(current, incoming) then
        self.autoWaypoint = current
        return true
    end
    self.autoWaypoint = nil
    return false, 'readback-mismatch'
end

function Pins:Receive(prefix, message, channel, sender)
    if not self.settings.enabled or not ReadableString(prefix) or prefix ~= PREFIX
        or not ReadableString(channel) or not ReadableString(sender)
        or channel ~= self.channel or channel ~= GroupChannel()
        or not ReadableString(message) or #message > MAX_PAYLOAD or message:sub(1, #VERSION) ~= VERSION then return end

    local key = self.aliases[sender:lower()]
    if key == nil then
        local name, realm = sender:match('^([^%s-]+)%-(.+)$')
        if name then key = self.aliases[RealmKey(name, realm)] end
    end
    local member = key and self.roster[key]
    if not member or member.player then return end

    local now, last = GetTime(), self.lastReceived[key]
    if last and now - last < COOLDOWN then return end
    local link = message:sub(#VERSION + 1)
    if not ValidLink(link) then return end
    local ok, point = NativeCall('GetUserWaypointFromHyperlink', link)
    local snapshot = ok and PointSnapshot(point)
    if not snapshot then return end

    self.lastReceived[key] = now
    local accepted, reason = self:TryAccept(point, snapshot)
    if accepted then
        -- Forever's native waypoint flow uses this API to select a user waypoint.
        -- Its addon wrappers play the matching selection sound separately.
        if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == 'function' then
            pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
        end
        if PlaySound and SOUNDKIT and SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON then
            pcall(PlaySound, SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON)
        end
    end
    if DEFAULT_CHAT_FRAME and (self.settings.broadcast or self.settings.notifyWhenBroadcastDisabled ~= false) then
        local suffix = reason == 'personal-protected' and ' (Personal pin protected)' or ''
        DEFAULT_CHAT_FRAME:AddMessage(member.name .. ' shared a ' .. link .. suffix)
    end
end

function Pins:CaptureBinding(button)
    if MOUSE_BUTTONS[button] and not IsControlKeyDown() and not IsShiftKeyDown() then
        return (IsAltKeyDown() and 'ALT-' or '') .. button
    end
end

function Pins:BindingLabel(binding)
    if not ReadableString(binding) then return 'Unassigned' end
    local plain = MOUSE_BUTTONS[binding]
    local alt = MOUSE_BUTTONS[binding:match('^ALT%-(.+)$')]
    return plain or (alt and ('Alt + ' .. alt)) or 'Unassigned'
end

function Pins:WatchWaypointPins(map)
    for pin in map:EnumeratePinsByTemplate(WAYPOINT_PIN) do
        if pin.OnMouseClickAction and not self.nativePins[pin] then
            self.nativePins[pin] = true
            hooksecurefunc(pin, 'OnMouseClickAction', function()
                if not self.settings.enabled or not self.settings.quickShare or InCombat()
                    or not IsModifiedClick('CHATLINK') or not ChatFrameUtil or ChatFrameUtil.GetActiveWindow() then return end
                local ok, link = NativeCall('GetUserWaypointHyperlink')
                if ok and ValidLink(link) then ChatFrameUtil.OpenChat(link) end
            end)
        end
    end
end

function Pins:WatchPlacement(map)
    if self.placement or not (map.AddCanvasClickHandler and map.AddGlobalPinMouseActionHandler
        and map.ProcessCanvasClickHandlers and map.ProcessGlobalPinMouseActionHandlers) then return end
    local native = WaypointLocationDataProviderMixin
    if not native then return end
    for provider in pairs(map.dataProviders or {}) do
        if provider.HandleClick == native.HandleClick and provider.GetPinTemplate == native.GetPinTemplate then
            -- Bracket native mouse-click dispatch. A change from another path,
            -- including addon calls, chat links and receipt, cannot trigger this hook.
            local function Observe()
                if self.settings.enabled and self.settings.broadcast and GroupChannel() then
                    self.placementClick = {}
                end
                return false
            end
            self.placement = function(_, button)
                if button == 'LeftButton' or button == 'RightButton' then return Observe() end
                return false
            end
            self.pinPlacement = function(_, action, button)
                if action == MapCanvasMixin.MouseAction.Click and button == 'LeftButton' then return Observe() end
                return false
            end
            hooksecurefunc(map, 'ProcessCanvasClickHandlers', function() self.placementClick = nil end)
            hooksecurefunc(map, 'ProcessGlobalPinMouseActionHandlers', function() self.placementClick = nil end)
            hooksecurefunc(provider, 'CanPlacePin', function()
                if self.placementClick then
                    local known, previous = CurrentWaypoint()
                    self.placementClick = known and {previous = previous} or nil
                end
            end)
            hooksecurefunc(provider, 'HandleClick', function()
                local click = self.placementClick
                self.placementClick = nil
                if not click or not click.written or not self.settings.broadcast then return end
                local _, current = CurrentWaypoint()
                if current and not SameWaypoint(click.previous, current) then self:ShareWaypoint() end
            end)
            return
        end
    end
end

function Pins:WatchShareBinding(map)
    local scroll = map.ScrollContainer
    if not scroll then return end
    scroll:HookScript('OnMouseDown', function(_, button)
        self.press = nil
        local binding = self.settings.enabled and self:CaptureBinding(button)
        if binding and binding == self.settings.shareBinding then
            local x, y = GetCursorPosition()
            local mapID = map:GetMapID()
            if FiniteNumber(x) and FiniteNumber(y) and FiniteNumber(mapID) then
                self.press = {button = button, binding = binding, mapID = mapID, x = x, y = y}
            end
        end
    end)
    scroll:HookScript('OnMouseUp', function(_, button)
        local press = self.press
        self.press = nil
        if not self.settings.enabled or not press or press.button ~= button
            or press.binding ~= self:CaptureBinding(button) or press.binding ~= self.settings.shareBinding
            or not scroll:IsMouseOver() then return end
        local mapID = map:GetMapID()
        if not FiniteNumber(mapID) or press.mapID ~= mapID then return end
        local x, y = GetCursorPosition()
        if FiniteNumber(x) and FiniteNumber(y) and math.abs(x - press.x) <= 4 and math.abs(y - press.y) <= 4 then
            self:ShareWaypoint()
        end
    end)
end

function Pins:ShowTooltip(button)
    local enabled = self.settings.broadcast
    GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
    GameTooltip:SetText('Map Pin Sharing')
    GameTooltip:AddLine('Automatically share map pins with group members using zTweaks.', 1, 1, 1, true)
    GameTooltip:AddLine(enabled and 'Broadcasting enabled' or 'Broadcasting disabled')
    GameTooltip:AddLine(enabled and 'Left click to disable broadcasting' or 'Left click to enable broadcasting', 0, 1, 0)
    GameTooltip:Show()
end

function Pins:UpdateButton(button)
    button.Icon:SetAtlas(self.settings.broadcast and ENABLED_ATLAS or DISABLED_ATLAS)
    if GameTooltip:GetOwner() == button then self:ShowTooltip(button) end
end

function Pins:StyleButton(button, native)
    button:SetSize(native:GetSize())
    local strata, level = native:GetFrameStrata(), native:GetFrameLevel()
    button:SetFrameStrata(ReadableString(strata) and strata or 'HIGH')
    if FiniteNumber(level) then button:SetFrameLevel(level) end
    button:RegisterForClicks('LeftButtonUp')
    -- Match the standard map button artwork used in the neighboring button stack.
    local background = button:CreateTexture(nil, 'BACKGROUND')
    background:SetSize(25, 25)
    background:SetPoint('TOPLEFT', 2, -4)
    background:SetTexture('Interface\\Minimap\\UI-Minimap-Background')
    local border = button:CreateTexture(nil, 'OVERLAY')
    border:SetSize(54, 54)
    border:SetPoint('TOPLEFT')
    border:SetTexture('Interface\\Minimap\\MiniMap-TrackingBorder')
    button:SetHighlightTexture('Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight', 'ADD')
    local icon = button:CreateTexture(nil, 'ARTWORK')
    icon:SetSize(20, 20)
    button.Icon = icon
    local function PositionIcon(pressed)
        local offset = pressed and 1 or 0
        icon:SetPoint('CENTER', button, 'TOPLEFT', 16.9 + offset, -16.25 - offset)
    end
    PositionIcon(false)
    button.Refresh = function() self:RefreshMapButton() end
    button:SetScript('OnMouseDown', function() PositionIcon(true) end)
    button:SetScript('OnMouseUp', function() PositionIcon(false) end)
    button:SetScript('OnEnter', function() self:ShowTooltip(button) end)
    button:SetScript('OnLeave', GameTooltip_Hide)
    button:SetScript('OnHide', function()
        PositionIcon(false)
        if GameTooltip:GetOwner() == button then GameTooltip:Hide() end
    end)
    button:SetScript('OnClick', function()
        if self.settings.enabled then ns:SetSetting(KEY, 'broadcast', not self.settings.broadcast) end
    end)
    self:UpdateButton(button)
end

local function ScaledEdges(frame)
    if frame.IsForbidden and frame:IsForbidden() then return end
    local left, bottom, width, height = frame:GetRect()
    local scale = frame:GetEffectiveScale()
    if not (FiniteNumber(left) and FiniteNumber(bottom) and FiniteNumber(width) and FiniteNumber(height)
        and FiniteNumber(scale) and scale > 0) then return end
    return left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale, scale, height
end

function Pins:QueueFallbackLayout()
    if self.fallbackLayoutQueued or not self.settings.enabled or self.libraryButton
        or not self.fallbackButton or not WorldMapFrame:IsVisible() then return end
    self.fallbackLayoutQueued = true
    C_Timer.After(0, function()
        self.fallbackLayoutQueued = false
        if self.settings.enabled and not self.libraryButton then self:RefreshMapButton() end
    end)
end

function Pins:PlaceFallback(map, native)
    local button = self.fallbackButton
    local canvas = map:GetCanvasContainer()
    local left, _, _, top, nativeScale, nativeHeight = ScaledEdges(native)
    local _, canvasBottom = ScaledEdges(canvas)
    local width, height = button:GetSize()
    local scale = button:GetEffectiveScale()
    if not left or not canvasBottom or not FiniteNumber(scale) or scale <= 0 then return false end
    local step = math.max(BUTTON_SPACING, height, nativeHeight * nativeScale / scale)
    local right = left + width * scale
    local obstacles = {}
    local function CollectButtons(parent)
        for _, child in ipairs({parent:GetChildren()}) do
            if child ~= button and (not child.IsForbidden or not child:IsForbidden()) and child:IsObjectType('Button') then
                if not self.watchedMapButtons[child] then
                    self.watchedMapButtons[child] = true
                    local refresh = function() self:QueueFallbackLayout() end
                    child:HookScript('OnShow', refresh)
                    child:HookScript('OnHide', refresh)
                    child:HookScript('OnSizeChanged', refresh)
                    hooksecurefunc(child, 'SetPoint', refresh)
                end
                -- The first slot starts below the native button by construction.
                if child ~= native and child:IsVisible() then
                    local l, b, r, t = ScaledEdges(child)
                    if l and math.min(right, r) - math.max(left, l) > BUTTON_EDGE_TOLERANCE then
                        obstacles[#obstacles + 1] = {bottom = b, top = t}
                    end
                end
            end
        end
    end
    CollectButtons(map)
    -- Some add-ons attach controls to the viewport. The scrolling map art
    -- and its geographical pins are deeper in the frame tree.
    if canvas ~= map then CollectButtons(canvas) end

    for index = 1, 6 do
        local offset = step * index
        local candidateTop = top - offset * scale
        local candidateBottom = candidateTop - height * scale
        if candidateBottom < canvasBottom - BUTTON_EDGE_TOLERANCE then return false end
        local occupied
        for _, obstacle in ipairs(obstacles) do
            if math.min(candidateTop, obstacle.top) - math.max(candidateBottom, obstacle.bottom) > BUTTON_EDGE_TOLERANCE then
                occupied = true
                break
            end
        end
        if not occupied then
            button:ClearAllPoints()
            button:SetPoint('TOPLEFT', native, 'TOPLEFT', 0, -offset)
            return true
        end
    end
    return false
end

function Pins:RefreshMapButton()
    local map = WorldMapFrame
    local native = map and map.WorldMapTrackingPinButton
    local show = self.settings.enabled and native and native:IsShown()
    if self.libraryButton then
        self.libraryButton:SetShown(not not show)
        return
    end
    if not show or not C_Texture or not C_Texture.GetAtlasInfo
        or not C_Texture.GetAtlasInfo(ENABLED_ATLAS) or not C_Texture.GetAtlasInfo(DISABLED_ATLAS) then
        if self.fallbackButton then self.fallbackButton:Hide() end
        return
    end
    local lib = LibStub and LibStub('Krowi_WorldMapButtons-1.4', true)
    if lib and lib.IsForever and lib.AnchorPoint == 'TOPLEFT' and lib.Add and lib.SetPoints then
        if self.fallbackButton then self.fallbackButton:Hide() end
        local button = lib:Add(nil, 'BUTTON')
        self.library, self.libraryButton = lib, button
        self:StyleButton(button, native)
        lib.SetPoints()
        return
    end
    if not map:IsVisible() or not map.GetCanvasContainer then return end
    if not self.fallbackButton then
        self.fallbackButton = CreateFrame('Button', nil, map)
        self:StyleButton(self.fallbackButton, native)
    end
    self.fallbackButton:SetShown(self:PlaceFallback(map, native))
end

function Pins:SyncMap()
    local map = WorldMapFrame
    if not map or not self.settings.enabled then return end
    if not self.mapHooked then
        self.mapHooked = true
        map:HookScript('OnShow', function() self:SyncMap() end)
        map:HookScript('OnHide', function() self.press = nil end)
        map:HookScript('OnSizeChanged', function()
            if self.settings.enabled and self.fallbackButton and not self.libraryButton then self:RefreshMapButton() end
        end)
        hooksecurefunc(map, 'OnMapChanged', function()
            self.press = nil
            if self.settings.enabled and not self.libraryButton then
                self:RefreshMapButton()
                self:QueueFallbackLayout()
            end
        end)
        if map.AcquirePin and map.EnumeratePinsByTemplate then
            hooksecurefunc(map, 'AcquirePin', function(_, template)
                if self.settings.enabled and template == WAYPOINT_PIN then self:WatchWaypointPins(map) end
            end)
        end
        self:WatchShareBinding(map)
    end
    if map.EnumeratePinsByTemplate then self:WatchWaypointPins(map) end
    self:WatchPlacement(map)
    if self.placement and not self.observing then
        map:AddCanvasClickHandler(self.placement, OBSERVER_PRIORITY)
        map:AddGlobalPinMouseActionHandler(self.pinPlacement, OBSERVER_PRIORITY)
        self.observing = true
    end
    self:RefreshMapButton()
    self:QueueFallbackLayout()
    if self.library then self.library.SetPoints() end
end

function Pins:OnSettingsChanged(key)
    if key == 'enabled' then
        self.events:UnregisterAllEvents()
        if self.settings.enabled then
            if not self.prefixRegistered and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage then
                local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
                local results = Enum and Enum.RegisterAddonMessagePrefixResult
                self.prefixRegistered = ok and Accessible(result) and result ~= nil and (result == true
                    or (results and (result == results.Success or result == results.DuplicatePrefix)))
            end
            if self.prefixRegistered then self.events:RegisterEvent('CHAT_MSG_ADDON') end
            for _, event in ipairs({'GROUP_ROSTER_UPDATE', 'GROUP_LEFT', 'PLAYER_ENTERING_WORLD', 'USER_WAYPOINT_UPDATED', 'ADDON_LOADED'}) do
                self.events:RegisterEvent(event)
            end
            self:RefreshRoster()
            self:SyncMap()
        else
            self.autoWaypoint, self.press, self.placementClick = nil, nil, nil
            self.channel, self.roster, self.aliases, self.lastReceived = nil, {}, {}, {}
            if self.observing then
                WorldMapFrame:RemoveCanvasClickHandler(self.placement, OBSERVER_PRIORITY)
                WorldMapFrame:RemoveGlobalPinMouseActionHandler(self.pinPlacement, OBSERVER_PRIORITY)
                self.observing = false
            end
            self:RefreshMapButton()
            if self.library then self.library.SetPoints() end
        end
    elseif key == 'broadcast' then
        local button = self.libraryButton or self.fallbackButton
        if button then self:UpdateButton(button) end
    end
    if self.RefreshOptions then self.RefreshOptions() end
end

function Pins:Initialize()
    self.settings = ns:GetSettings(KEY)
    self.nativePins = setmetatable({}, {__mode = 'k'})
    self.watchedMapButtons = setmetatable({}, {__mode = 'k'})
    self.lastReceived, self.nextSend = {}, 0
    if C_Map and C_Map.SetUserWaypoint and C_Map.ClearUserWaypoint then
        hooksecurefunc(C_Map, 'SetUserWaypoint', function()
            if not self.settings.enabled then return end
            self.autoWaypoint = nil
            if self.placementClick then self.placementClick.written = true end
        end)
        hooksecurefunc(C_Map, 'ClearUserWaypoint', function()
            if self.settings.enabled then self.autoWaypoint = nil end
        end)
    end
    if SetItemRef then
        hooksecurefunc('SetItemRef', function(link, text, button)
            if not self.settings.enabled or not self.autoWaypoint or not Accessible(button) or button ~= 'LeftButton'
                or not ReadableString(link) or link:sub(1, 9) ~= 'worldmap:' or IsModifiedClick('CHATLINK')
                or not ValidLink(text) then return end
            -- A native chat click can accept the exact same pin, so the
            -- waypoint update alone may not reveal the player's intent.
            local ok, point = NativeCall('GetUserWaypointFromHyperlink', text)
            if ok and SameLocation(self.autoWaypoint, PointSnapshot(point)) then self.autoWaypoint = nil end
        end)
    end
    self.events = CreateFrame('Frame')
    self.events:SetScript('OnEvent', function(_, event, ...)
        if event == 'CHAT_MSG_ADDON' then
            self:Receive(...)
        elseif event == 'ADDON_LOADED' then
            if not self.libraryButton or not self.placement then self:SyncMap() end
        elseif event == 'USER_WAYPOINT_UPDATED' then
            if self.autoWaypoint then
                local _, current = CurrentWaypoint()
                if not SameWaypoint(self.autoWaypoint, current) then self.autoWaypoint = nil end
            end
        else
            self:RefreshRoster()
        end
    end)
    self:OnSettingsChanged('enabled')
    return true
end
