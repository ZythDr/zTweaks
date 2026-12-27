local root = arg[1] or '.'
local KEY, PREFIX = 'worldMapPings', 'zTweaksMapPin'
local SECRET = {}
local function Equal(actual, expected)
    assert(actual == expected, ('Expected %s. Got %s.'):format(tostring(expected), tostring(actual)))
end

local function Point(mapID, x, y)
    return {uiMapID = mapID, position = {x = x, y = y}}
end

local function Link(point)
    return ('|cffffff00|Hworldmap:%d:%d:%d|h[|A:Waypoint-MapPin-ChatIcon:13:13:0:0|a Map Pin Location]|h|r')
        :format(point.uiMapID, math.floor(point.position.x * 10000 + .5), math.floor(point.position.y * 10000 + .5))
end

local function Frame(kind, parent)
    local f = {kind = kind, parent = parent, shown = true, width = 32, height = 32,
        children = {}, events = {}, scripts = {}}
    if parent then parent.children[#parent.children + 1] = f end
    function f:Fire(script, ...) if self.scripts[script] then return self.scripts[script](self, ...) end end
    function f:SetScript(key, fn) self.scripts[key] = fn end
    function f:HookScript(key, fn)
        local original = self.scripts[key]
        self.scripts[key] = function(...)
            if original then original(...) end
            fn(...)
        end
    end
    function f:RegisterEvent(event) self.events[event] = true end
    function f:UnregisterAllEvents() self.events = {} end
    function f:GetChildren() return (table.unpack or unpack)(self.children) end
    function f:IsObjectType(objectType) return self.kind == objectType end
    function f:SetShown(shown)
        if self.shown == shown then return end
        self.shown = shown
        self:Fire(shown and 'OnShow' or 'OnHide')
    end
    function f:Show() self:SetShown(true) end
    function f:Hide() self:SetShown(false) end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:IsMouseOver() return self:IsVisible() end
    function f:SetSize(width, height) self.width, self.height = width, height end
    function f:GetSize() return self.width, self.height end
    function f:GetHeight() return self.height end
    function f:GetRect() return self.left, self.bottom, self.width, self.height end
    function f:GetEffectiveScale() return self.scale or (self.parent and self.parent:GetEffectiveScale()) or 1 end
    function f:SetFrameStrata(value) self.strata = value end
    function f:GetFrameStrata() return self.strata or 'HIGH' end
    function f:SetFrameLevel(value) self.level = value end
    function f:GetFrameLevel() return self.level or 5 end
    function f:SetPoint(...) self.anchor = {...} end
    function f:ClearAllPoints() self.anchor = nil end
    function f:RegisterForClicks(...) self.registeredClicks = {...} end
    function f:SetHighlightTexture(value) self.highlight = value end
    function f:SetTexture(value) self.texture = value end
    function f:SetAtlas(value) self.atlas = value end
    function f:SetAlpha(value) self.alpha = value end
    function f:SetText(value) self.text = value end
    function f:GetChecked() return self.checked end
    function f:SetChecked(value) self.checked = value end
    function f:SetEnabled(value) self.enabled = value end
    function f:CreateTexture() return Frame('Texture') end
    function f:CreateFontString() return Frame('FontString') end
    return f
end

local function Load(path, env, ns)
    local fn
    if setfenv then
        fn = assert(loadfile(root .. '/' .. path))
        setfenv(fn, env)
    else
        fn = assert(loadfile(root .. '/' .. path, 't', env))
    end
    fn('zTweaks', ns)
end

local function Client(name, surname, overrides, lateMap)
    local env = setmetatable({}, {__index = _G})
    local client = {env = env, time = 10, x = 20, y = 30, sent = {}, chat = {}, sounds = {},
        superTrackChanges = {}, frames = {},
        name = name .. ' ' .. surname, roster = {{'Billy', 'Bones'}}, group = 'PARTY'}
    local ns = {modules = {}, defaults = {}}
    function ns:RegisterModule(key, module, defaults) self.modules[key], self.defaults[key] = module, defaults end
    function ns:GetSettings() return client.settings end
    function ns:SetSetting(_, key, value)
        client.settings[key] = value
        client.module:OnSettingsChanged(key)
    end
    function client:Set(key, value) ns:SetSetting(KEY, key, value) end
    function client:Dispatch(event, ...)
        for _, frame in ipairs(self.frames) do
            if frame.events[event] then frame:Fire('OnEvent', event, ...) end
        end
    end
    function client:Tick() self.time = self.time + 1 end
    function client:Receive(link, from, channel, prefix, version)
        self:Dispatch('CHAT_MSG_ADDON', prefix or PREFIX, (version or '1:') .. link, channel or self.group,
            from or 'Billy Bones')
    end
    env.CreateFrame = function(kind, _, parent)
        local frame = Frame(kind, parent)
        client.frames[#client.frames + 1] = frame
        return frame
    end
    env.hooksecurefunc = function(object, method, hook)
        if type(object) == 'string' then object, method, hook = env, object, method end
        local original = assert(object[method], method)
        object[method] = function(...)
            local first, second = original(...)
            hook(...)
            return first, second
        end
    end
    env.GetTime = function() return client.time end
    local timers = {}
    env.C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
    function client:FlushTimers()
        local pending = timers
        timers = {}
        for _, callback in ipairs(pending) do callback() end
    end
    env.issecretvalue = function(value) return value == SECRET end
    env.InCombatLockdown = function() return client.combat end
    env.LE_PARTY_CATEGORY_INSTANCE, env.LE_PARTY_CATEGORY_HOME = 2, 1
    env.IsInGroup = function(category)
        return category == 2 and client.group == 'INSTANCE_CHAT'
            or category == 1 and (client.group == 'PARTY' or client.group == 'RAID')
    end
    env.IsInRaid = function(category) return category == 1 and client.group == 'RAID' end
    env.GetNumSubgroupMembers = function() return #client.roster end
    env.GetNumGroupMembers = env.GetNumSubgroupMembers
    env.GetNormalizedRealmName = function() return 'Europe' end
    local function Unit(unit)
        if unit == 'player' then return {name, surname} end
        return client.roster[tonumber(unit:match('%d+$'))]
    end
    env.UnitFullName = function(unit)
        local entry = Unit(unit)
        if entry then return entry[1], entry[2] end
    end
    env.GetUnitName = function(unit)
        local entry = Unit(unit)
        return entry and (entry[3] or (entry[1] .. ' ' .. entry[2]))
    end
    env.IsControlKeyDown = function() return client.ctrl end
    env.IsShiftKeyDown = function() return client.shift end
    env.IsAltKeyDown = function() return client.alt end
    env.IsModifiedClick = function(modifier)
        Equal(modifier, 'CHATLINK')
        return client.shift
    end
    env.GetCursorPosition = function() return client.x, client.y end
    env.Enum = {RegisterAddonMessagePrefixResult = {Success = 0, DuplicatePrefix = 1},
        SendAddonMessageResult = {Success = 0}}
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix = function(prefix)
            Equal(prefix, PREFIX)
            client.registrations = (client.registrations or 0) + 1
            return client.registrationResult or 0
        end,
        SendAddonMessage = function(prefix, payload, channel)
            assert(#prefix + #payload <= 254)
            local packets = client.sent
            packets[#packets + 1] = {prefix, payload, channel, client.name}
            if client.peer then client.peer:Dispatch('CHAT_MSG_ADDON', prefix, payload, channel, client.name) end
            return client.sendResult or 0
        end,
        SendChatMessage = function() error('Shared pins must not send chat messages') end,
    }
    env.DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, message) client.chat[#client.chat + 1] = message end,
    }
    env.C_Map = {
        GetUserWaypoint = function()
            if client.badRead == 'error' then error('Unavailable') end
            if client.badRead == 'secret' then return SECRET end
            return client.point
        end,
        GetUserWaypointHyperlink = function() return client.point and Link(client.point) end,
        GetUserWaypointFromHyperlink = function(link)
            client.decoded = link
            local mapID, x, y = link:match('|Hworldmap:(%d+):(%d+):(%d+)|h')
            if mapID and tonumber(mapID) ~= 99999 then
                return Point(tonumber(mapID), tonumber(x) / 10000, tonumber(y) / 10000)
            end
        end,
        CanSetUserWaypointOnMap = function(mapID) return mapID ~= 12 end,
        SetUserWaypoint = function(point)
            client.placementCalls = (client.placementCalls or 0) + 1
            if client.failedPlacement then return false end
            client.point = Point(point.uiMapID, point.position.x + (client.normalization or 0), point.position.y)
            client:Dispatch('USER_WAYPOINT_UPDATED')
            return true
        end,
        ClearUserWaypoint = function()
            client.point = nil
            client:Dispatch('USER_WAYPOINT_UPDATED')
        end,
    }
    env.C_SuperTrack = {
        SetSuperTrackedUserWaypoint = function(enabled)
            client.superTrackChanges[#client.superTrackChanges + 1] = enabled
        end,
    }
    env.SOUNDKIT = {UI_MAP_WAYPOINT_SUPER_TRACK_ON = 'UI_MAP_WAYPOINT_SUPER_TRACK_ON'}
    env.PlaySound = function(sound) client.sounds[#client.sounds + 1] = sound end
    env.SetItemRef = function(_, text)
        if client.nativeLinkUsesLua then
            env.C_Map.SetUserWaypoint(env.C_Map.GetUserWaypointFromHyperlink(text))
        end
    end
    env.ChatFrameUtil = {
        GetActiveWindow = function() return client.activeChat end,
        OpenChat = function(...)
            Equal(select('#', ...), 1)
            client.openedChat = ...
        end,
        InsertLink = function(link)
            if client.activeChat then client.inserted = link end
        end,
    }
    local tooltip = {lines = {}}
    function tooltip:GetOwner() return self.owner end
    function tooltip:SetOwner(owner) self.owner, self.lines = owner, {} end
    function tooltip:SetText(title) self.title = title end
    function tooltip:AddLine(line) self.lines[#self.lines + 1] = line end
    function tooltip:Show() end
    function tooltip:Hide() self.owner = nil end
    env.GameTooltip = tooltip
    env.GameTooltip_Hide = function() tooltip:Hide() end
    env.C_Texture = {GetAtlasInfo = function() return not client.noAtlas and {} or nil end}

    local map = Frame('Frame')
    map.left, map.bottom, map.width, map.height, map.mapID = 30, 40, 740, 530, 84
    local scroll = Frame('Frame', map)
    scroll.left, scroll.bottom, scroll.width, scroll.height = map:GetRect()
    map.ScrollContainer = scroll
    local native = Frame('Button', map)
    map.WorldMapTrackingPinButton = native
    native.left, native.bottom = 33, 538
    local neighbor = Frame('Button', map)
    neighbor.left, neighbor.bottom = 33, 506
    client.neighbor, client.map = neighbor, map
    if not lateMap then env.WorldMapFrame = map end
    function map:GetCanvasContainer() return self.ScrollContainer end
    function map:GetMapID() return self.mapID end
    function map:OnMapChanged() end
    function map:SetMapID() error('zTweaks must not navigate') end
    function map:AcquirePin(template)
        Equal(template, 'WaypointLocationPinTemplate')
        if not self.pin then
            self.pin = {OnMouseClickAction = function()
                if client.shift then env.ChatFrameUtil.InsertLink(env.C_Map.GetUserWaypointHyperlink()) end
            end}
        end
        return self.pin
    end
    function map:EnumeratePinsByTemplate(template)
        Equal(template, 'WaypointLocationPinTemplate')
        local pin = self.pin
        return function() local value = pin; pin = nil; return value end
    end
    local provider = {}
    function provider:GetPinTemplate() return 'WaypointLocationPinTemplate' end
    function provider:CanPlacePin() return client.ctrl or client.toggle end
    function provider:HandleClick()
        if client.removing then env.C_Map.ClearUserWaypoint()
        elseif client.destination and env.C_Map.CanSetUserWaypointOnMap(client.destination.uiMapID) then
            env.C_Map.SetUserWaypoint(client.destination)
        end
    end
    env.WaypointLocationDataProviderMixin = {
        GetPinTemplate = provider.GetPinTemplate, HandleClick = provider.HandleClick,
    }
    env.MapCanvasMixin = {MouseAction = {Click = 'CLICK', Down = 'DOWN'}}
    map.dataProviders = {[provider] = true}
    function map:AddCanvasClickHandler(handler, priority)
        Equal(priority, 91)
        assert(not self.canvasObserver)
        self.canvasObserver = handler
    end
    function map:RemoveCanvasClickHandler(handler)
        Equal(handler, self.canvasObserver)
        self.canvasObserver = nil
    end
    function map:AddGlobalPinMouseActionHandler(handler, priority)
        Equal(priority, 91)
        assert(not self.pinObserver)
        self.pinObserver = handler
    end
    function map:RemoveGlobalPinMouseActionHandler(handler)
        Equal(handler, self.pinObserver)
        self.pinObserver = nil
    end
    local function NativeClick()
        if provider:CanPlacePin() then provider:HandleClick(); return true end
    end
    function map:ProcessCanvasClickHandlers(button)
        if self.canvasObserver then Equal(self.canvasObserver(self, button), false) end
        return NativeClick()
    end
    function map:ProcessGlobalPinMouseActionHandlers(action, button)
        if self.pinObserver then Equal(self.pinObserver(self, action, button), false) end
        if action == 'CLICK' and button == 'LeftButton' then return NativeClick() end
    end
    function client:Manual(point, useButton)
        self.destination, self.ctrl, self.toggle = point, not useButton, useButton
        self.map:ProcessCanvasClickHandlers('LeftButton')
        self.ctrl, self.toggle = false, false
    end

    Load('Modules/WorldMapPings.lua', env, ns)
    Load('Modules/WorldMapPingsOptions.lua', env, ns)
    client.module, client.settings = ns.modules[KEY], ns.defaults[KEY]
    for key, value in pairs(overrides or {}) do client.settings[key] = value end
    client.module:Initialize()
    function client:Options()
        local panel, checks = Frame('Frame'), {}
        panel.layout = {Add = function() end, Heading = function() end, Text = function() end}
        ns:BuildWorldMapPinsOptions(panel, {
            Check = function(parent, _, _, key)
                local check = Frame('CheckButton', parent)
                check:SetScript('OnClick', function(self) client:Set(key, self:GetChecked()) end)
                checks[key] = check
                return check
            end,
            CreateButton = function(parent, _, label, width)
                local button = Frame('Button', parent)
                button:SetSize(width, 24)
                button:SetText(label)
                return button
            end,
        })
        return panel, checks
    end
    return client
end

local function Test(name, body)
    body()
    print('PASS ' .. name)
end

local a, b, c = Point(84, .25, .75), Point(84, .5, .2), Point(1453, .65, .35)
local linkA, linkB, linkC = Link(a), Link(b), Link(c)

Test('World Map button and settings share one broadcast preference', function()
    local client = Client('Lime', 'Wire', {directBinding = 'MiddleButton', live = true})
    local button = assert(client.module.fallbackButton)
    local _, checks = client:Options()
    Equal(client.settings.shareBinding, '')
    Equal(client.settings.broadcast, false)
    Equal(client.settings.autoAccept, false)
    Equal(client.settings.protectPersonalWaypoint, true)
    Equal(checks.protectPersonalWaypoint.enabled, false)
    Equal(button.anchor[4], 0)
    Equal(button.anchor[5], -64)
    Equal(button.Icon.atlas, 'crosshair_unablecrosshairs_64')
    client.env.C_Map.SetUserWaypoint(a)
    button:Fire('OnEnter')
    button:Fire('OnClick', 'LeftButton')
    Equal(checks.broadcast.checked, true)
    Equal(button.Icon.atlas, 'crosshair_crosshairs_64')
    Equal(client.env.GameTooltip.lines[2], 'Broadcasting enabled')
    Equal(#client.sent, 0)
    checks.broadcast:SetChecked(false)
    checks.broadcast:Fire('OnClick')
    Equal(button.Icon.atlas, 'crosshair_unablecrosshairs_64')
    Equal(client.env.GameTooltip.lines[3], 'Left click to enable broadcasting')
    client:Set('autoAccept', true)
    Equal(checks.protectPersonalWaypoint.enabled, true)
    client.group = nil
    client:Dispatch('GROUP_LEFT')
    button:Fire('OnClick', 'LeftButton')
    Equal(button:IsShown(), true)
    client:Manual(b)
    Equal(#client.sent, 0)
end)

Test('only the two native mouse placement workflows trigger automatic sharing', function()
    local client = Client('Lime', 'Wire')
    client:Manual(a)
    Equal(#client.sent, 0)
    client:Set('broadcast', true)
    client:Manual(b) -- Ctrl-click
    Equal(client.sent[1][2], '1:' .. linkB)
    client:Tick()
    client:Manual(c, true) -- Blizzard Map Pin button, then click
    Equal(client.sent[2][2], '1:' .. linkC)
    client:Tick()
    client:Manual(Point(12, .5, .5))
    client.combat = true
    client:Manual(a)
    client.combat = false
    client.map:Hide()
    client.map:Show()
    client.map:OnMapChanged()
    client.env.C_Map.SetUserWaypoint(a)
    client:Dispatch('USER_WAYPOINT_UPDATED')
    client.removing, client.ctrl = true, true
    client.map:ProcessGlobalPinMouseActionHandlers('CLICK', 'LeftButton')
    Equal(client.point, nil)
    Equal(#client.sent, 2)
end)

Test('an optional mouse binding shares the active pin without taking over map input', function()
    local client = Client('Lime', 'Wire', {shareBinding = 'MiddleButton'})
    local scroll = client.map.ScrollContainer
    local function Click(button)
        scroll:Fire('OnMouseDown', button)
        scroll:Fire('OnMouseUp', button)
    end
    Click('MiddleButton')
    Equal(#client.sent, 0)
    client.env.C_Map.SetUserWaypoint(a)
    Click('LeftButton')
    client.ctrl = true
    Click('MiddleButton')
    client.ctrl = false
    scroll:Fire('OnMouseDown', 'MiddleButton')
    client.x = 100
    scroll:Fire('OnMouseUp', 'MiddleButton')
    Equal(#client.sent, 0)
    Click('MiddleButton')
    Equal(#client.sent, 1)
    Equal(client.sent[1][2], '1:' .. linkA)
    Click('MiddleButton')
    Equal(#client.sent, 1)
    client:Tick()
    client.group = 'INSTANCE_CHAT'
    client:Dispatch('GROUP_ROSTER_UPDATE')
    Click('MiddleButton')
    Equal(client.sent[2][3], 'INSTANCE_CHAT')
    client:Tick()
    client.group = 'RAID'
    client:Dispatch('GROUP_ROSTER_UPDATE')
    Click('MiddleButton')
    Equal(client.sent[3][3], 'RAID')
end)

Test('receive validates link markup, group membership, protocol, length and rate', function()
    local client = Client('Lime', 'Wire')
    client.env.C_Map.SetUserWaypoint(a)
    client:Receive(linkB, 'Billy Bones', 'GUILD')
    client:Receive(linkB, 'Billy')
    client:Receive(linkB, 'Lime Wire')
    client:Receive(linkB, 'Billy Bones', 'PARTY', 'zTweaksMapPing')
    client:Receive(linkB, 'Billy Bones', 'PARTY', PREFIX, '2:')
    client:Receive(linkB .. '\n')
    client:Receive(linkB .. linkA)
    client:Receive(linkB:gsub('13:13:0:0', '13:13:0:0|r'))
    client:Receive(linkB:gsub('Map Pin Location', ('x'):rep(250)))
    client:Receive(Link(Point(99999, .5, .5)))
    client:Dispatch('CHAT_MSG_ADDON', PREFIX, SECRET, 'PARTY', 'Billy Bones')
    Equal(#client.chat, 0)
    client:Receive(linkB, 'Billy-Bones')
    Equal(client.decoded, linkB)
    Equal(client.chat[1], 'Billy Bones shared a ' .. linkB)
    Equal(client.point.position.x, .25)
    client:Receive(linkC)
    Equal(#client.chat, 1)
    client:Tick()
    client.roster = {}
    client:Dispatch('GROUP_ROSTER_UPDATE')
    client:Receive(linkC)
    Equal(#client.chat, 1)
    client.roster = {{'Billy', 'Bones'}, {'Billy', 'Bones', 'Billy-Bones'}}
    client:Dispatch('GROUP_ROSTER_UPDATE')
    client:Receive(linkC, 'Billy-Bones')
    Equal(#client.chat, 1)
end)

Test('auto-accept tracks readback and protects manual, unknown and reloaded pins', function()
    local client = Client('Lime', 'Wire', {autoAccept = true, broadcast = true})
    client.normalization = .00001
    client:Receive(linkA)
    Equal(client.point.position.x, .25001)
    client:Dispatch('USER_WAYPOINT_UPDATED') -- delayed notification
    client:Tick()
    client:Receive(linkB)
    Equal(client.point.position.x, .50001)
    Equal(#client.sent, 0)
    Equal(client.chat[1], 'Billy Bones shared a ' .. linkA)
    Equal(client.chat[2], 'Billy Bones shared a ' .. linkB)
    -- Accepting the same location through a native chat link makes it personal.
    client.env.SetItemRef('worldmap:84:5000:2000', linkB, 'LeftButton')
    client:Tick()
    client:Receive(linkC)
    Equal(client.chat[3], 'Billy Bones shared a ' .. linkC .. ' (Personal pin protected)')
    Equal(client.point.position.x, .50001)
    Equal(#client.sent, 0)
    client.env.C_Map.ClearUserWaypoint()
    client:Tick()
    client:Receive(linkC)
    Equal(client.point.uiMapID, 1453)
    Equal(client.chat[4], 'Billy Bones shared a ' .. linkC)
    client:Set('enabled', false)
    Equal(client.point.uiMapID, 1453)
    client:Set('enabled', true)
    client:Tick()
    client:Receive(linkA)
    Equal(client.point.uiMapID, 1453)
    Equal(client.chat[5], 'Billy Bones shared a ' .. linkA .. ' (Personal pin protected)')
    client:Set('protectPersonalWaypoint', false)
    client:Tick()
    client:Receive(linkA)
    Equal(client.point.uiMapID, 84)
    client:Tick()
    client:Receive(Link(Point(12, .5, .5)))
    client.failedPlacement = true
    client:Tick()
    client:Receive(linkB)
    client.failedPlacement, client.combat = false, true
    client:Tick()
    client:Receive(linkB)
    client.combat = false
    client:Set('protectPersonalWaypoint', true)
    client.badRead = 'secret'
    client:Tick()
    client:Receive(linkB)
    Equal(#client.chat, 10)
    Equal(client.point.position.x, .25001)
    client.badRead = nil
    client.point = c -- an external path that only raises the update event
    client:Dispatch('USER_WAYPOINT_UPDATED')
    client:Tick()
    client:Receive(linkA)
    Equal(client.point, c)
    Equal(client.chat[11], 'Billy Bones shared a ' .. linkA .. ' (Personal pin protected)')
    local reloaded = Client('Lime', 'Wire', {autoAccept = true})
    reloaded.point = a
    reloaded:Receive(linkB)
    Equal(reloaded.point, a)
    Equal(#reloaded.chat, 1)
end)

Test('accepted pins notify, supertrack and play one native sound after verified placement', function()
    local client = Client('Lime', 'Wire', {autoAccept = true})
    client.map:Hide()
    client:Receive(linkA)
    Equal(client.map:IsShown(), false)
    Equal(client.point.position.x, .25)
    Equal(client.chat[1], 'Billy Bones shared a ' .. linkA)
    Equal(client.superTrackChanges[1], true)
    Equal(client.sounds[1], 'UI_MAP_WAYPOINT_SUPER_TRACK_ON')
    Equal(#client.superTrackChanges, 1)
    Equal(#client.sounds, 1)

    -- The receive cooldown suppresses duplicate broadcast delivery in full.
    client:Receive(linkA)
    Equal(#client.chat, 1)
    Equal(#client.superTrackChanges, 1)
    Equal(#client.sounds, 1)

    client:Tick()
    client:Receive(Link(Point(12, .5, .5)))
    Equal(client.chat[2], 'Billy Bones shared a ' .. Link(Point(12, .5, .5)))
    Equal(#client.superTrackChanges, 1)
    Equal(#client.sounds, 1)

    client.failedPlacement = true
    client:Tick()
    client:Receive(linkB)
    Equal(client.chat[3], 'Billy Bones shared a ' .. linkB)
    Equal(#client.superTrackChanges, 1)
    Equal(#client.sounds, 1)

    -- A SetUserWaypoint success without a matching readback is not accepted.
    client.failedPlacement = false
    client:Set('protectPersonalWaypoint', false)
    client.badRead = 'secret'
    client:Tick()
    client:Receive(linkC)
    Equal(client.chat[4], 'Billy Bones shared a ' .. linkC)
    Equal(#client.superTrackChanges, 1)
    Equal(#client.sounds, 1)
end)

Test('failed auto replacement preserves ownership of the prior received pin', function()
    local client = Client('Lime', 'Wire', {autoAccept = true})
    client:Receive(linkA)
    client.failedPlacement = true
    client:Tick()
    client:Receive(linkB)
    Equal(client.chat[2], 'Billy Bones shared a ' .. linkB)
    Equal(client.point.position.x, .25)
    client.failedPlacement = false
    client:Tick()
    client:Receive(linkC)
    Equal(client.point.uiMapID, 1453)
    Equal(#client.chat, 3)
end)

Test('two group members can broadcast and auto-accept with no echo', function()
    local sender = Client('Lime', 'Wire', {autoAccept = true, broadcast = true})
    local receiver = Client('Billy', 'Bones', {autoAccept = true, broadcast = true})
    receiver.roster = {{'Lime', 'Wire'}}
    receiver:Dispatch('GROUP_ROSTER_UPDATE')
    sender.peer, receiver.peer = receiver, sender
    receiver.map:Hide()
    sender:Manual(a)
    Equal(#sender.sent, 1)
    Equal(#receiver.sent, 0)
    Equal(receiver.map:IsShown(), false)
    Equal(receiver.point.position.x, .25)
    receiver.map:Show()
    receiver.nativeLinkUsesLua = true
    receiver.env.SetItemRef('worldmap:84:2500:7500', linkA, 'LeftButton')
    Equal(#receiver.sent, 0)
    receiver:Manual(c, true)
    Equal(#receiver.sent, 1)
    Equal(#sender.sent, 1)
    Equal(sender.point.position.x, .25)
    Equal(sender.chat[1], 'Billy Bones shared a ' .. linkC .. ' (Personal pin protected)')
    receiver:Dispatch('USER_WAYPOINT_UPDATED')
    Equal(#receiver.sent, 1)
    Equal(receiver.map.width, 740)
    Equal(receiver.map.ScrollContainer.height, 530)
end)

Test('native Shift-click opens closed chat and leaves open chat to Blizzard', function()
    local client = Client('Lime', 'Wire')
    local pin = client.map:AcquirePin('WaypointLocationPinTemplate')
    client.env.C_Map.SetUserWaypoint(a)
    client.shift = true
    pin:OnMouseClickAction('LeftButton')
    Equal(client.openedChat, linkA)
    client.activeChat, client.openedChat = true, nil
    pin:OnMouseClickAction('LeftButton')
    Equal(client.inserted, linkA)
    Equal(client.openedChat, nil)
    client.activeChat = false
    client:Set('quickShare', false)
    pin:OnMouseClickAction('LeftButton')
    Equal(client.openedChat, nil)
    Equal(#client.sent, 0)
end)

Test('late map and optional Krowi integration use one visible toggle across reloads of settings', function()
    local client = Client('Lime', 'Wire', nil, true)
    Equal(client.module.fallbackButton, nil)
    client.env.WorldMapFrame = client.map
    client:Dispatch('ADDON_LOADED', 'Blizzard_WorldMap')
    local fallback = assert(client.module.fallbackButton)
    local addCount, repacks = 0, 0
    local lib = {
        IsForever = true, AnchorPoint = 'TOPLEFT',
        Add = function(_, template, kind)
            Equal(template, nil)
            Equal(kind, 'BUTTON')
            addCount = addCount + 1
            return Frame('Button', client.map)
        end,
        SetPoints = function() repacks = repacks + 1 end,
    }
    client.env.LibStub = function(key, silent)
        Equal(key, 'Krowi_WorldMapButtons-1.4')
        Equal(silent, true)
        return lib
    end
    client:Dispatch('ADDON_LOADED', 'Questie')
    local button = assert(client.module.libraryButton)
    Equal(addCount, 1)
    Equal(button:IsVisible(), true)
    Equal(fallback:IsShown(), false)
    button:Refresh()
    local originalAnchor = client.neighbor.anchor
    client:Set('enabled', false)
    Equal(button:IsShown(), false)
    Equal(client.map.canvasObserver, nil)
    client:Receive(linkB)
    Equal(#client.chat, 0)
    client:Set('enabled', true)
    Equal(client.registrations, 1)
    Equal(addCount, 1)
    Equal(button:IsShown(), true)
    Equal(client.neighbor.anchor, originalAnchor)
    assert(client.map.canvasObserver and repacks > 1)
end)

Test('the options toggle works when the map atlases or space are unavailable', function()
    local client = Client('Lime', 'Wire', nil, true)
    client.noAtlas = true
    client.env.WorldMapFrame = client.map
    client:Dispatch('ADDON_LOADED', 'Blizzard_WorldMap')
    Equal(client.module.fallbackButton, nil)
    local _, checks = client:Options()
    checks.broadcast:SetChecked(true)
    checks.broadcast:Fire('OnClick')
    Equal(client.settings.broadcast, true)
    client.noAtlas = false
    client.map.ScrollContainer.bottom = 500
    client.map:OnMapChanged()
    Equal(client.module.fallbackButton:IsShown(), false)
    client.map.ScrollContainer.bottom = 40
    client.map:Fire('OnSizeChanged')
    Equal(client.module.fallbackButton:IsShown(), true)
    Equal(client.module.fallbackButton.Icon.atlas, 'crosshair_crosshairs_64')
end)

Test('the fallback fits directly below the native button at fractional map scale', function()
    local client = Client('Lime', 'Wire')
    local map = client.map
    local button = client.module.fallbackButton
    local native = map.WorldMapTrackingPinButton
    client.neighbor:Hide()
    map.scale, native.bottom = 1.3, 364
    map:OnMapChanged()
    Equal(button.anchor[2], native)
    Equal(button.anchor[5], -32)
    client.neighbor.bottom = 300.1
    client.neighbor:Show()
    client:FlushTimers()
    Equal(button.anchor[5], -32)
end)

Test('the fallback follows standalone overlay visibility and movement', function()
    local client = Client('Lime', 'Wire')
    client.neighbor:Hide()
    local map = client.map
    local button = client.module.fallbackButton
    local overlay = Frame('Button', map.ScrollContainer)
    overlay.left, overlay.bottom = 33, 506
    local parent = overlay.parent
    map:OnMapChanged()
    Equal(button.anchor[5], -64)
    overlay:Hide()
    client:FlushTimers()
    Equal(button.anchor[5], -32)
    overlay:Show()
    client:FlushTimers()
    Equal(button.anchor[5], -64)
    overlay.left = 100
    overlay:SetPoint('TOPLEFT', parent, 'TOPLEFT', 70, -32)
    client:FlushTimers()
    Equal(button.anchor[5], -32)
    Equal(overlay.anchor[4], 70)
end)
