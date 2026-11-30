local _, ns = ...

-- Only rearrange the real Blizzard Tracked Bars. Never read aura timers, change
-- the Cooldown Manager's data, or create replacement bars.
local CooldownBars = {}
local defaults = {
    enabled = false,
    growUp = true, -- true: bottom slot is first; false: top slot is first
}
ns:RegisterModule('cooldownBars', CooldownBars, defaults)

local function InCombat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

local function SafeValue(value)
    return type(issecretvalue) ~= 'function' or not issecretvalue(value)
end

-- Combat lockdown restricts *protected frames*, not every Blizzard frame.
-- Forever reports the tracked-bar viewer and its bars as unprotected, so
-- allow repositioning those frames during combat. Fail closed if an addon or
-- client update changes their protection status.
local function CanPosition(frame)
    if not InCombat() then return true end
    if not frame or type(frame.IsProtected) ~= 'function' then return false end
    local ok, protected = pcall(frame.IsProtected, frame)
    return ok and SafeValue(protected) and protected == false
end

function CooldownBars:GetViewer()
    return _G.BuffBarCooldownViewer
end

function CooldownBars:IsEditing(viewer)
    if not viewer then return false end
    if SafeValue(viewer.isEditing) and viewer.isEditing == true then return true end
    local manager = _G.EditModeManagerFrame
    if manager and type(manager.layoutApplyInProgress) == 'boolean' and manager.layoutApplyInProgress then
        return true
    end
    local settings = _G.CooldownViewerSettings
    return settings and settings.IsShown and settings:IsShown() or false
end

function CooldownBars:ObserveBars()
    local viewer = self:GetViewer()
    local pool = viewer and viewer.itemFramePool
    if not (pool and type(pool.EnumerateActive) == 'function') then return end
    for bar in pool:EnumerateActive() do
        if not self.watched[bar] and bar and type(bar.HookScript) == 'function' then
            if not CanPosition(bar) then
                self.needsObservation = true
                self.needsReflow = true
                return
            end
            -- Hook a frame's visible state, not its aura mixin or cooldown-data
            -- methods: hooking those would put addon code in Blizzard's secure
            -- aura-processing chain.
            local showOK = pcall(bar.HookScript, bar, 'OnShow', function()
                self:QueueReflow()
            end)
            local hideOK = pcall(bar.HookScript, bar, 'OnHide', function()
                self:QueueReflow()
            end)
            if showOK and hideOK then self.watched[bar] = true end
        end
    end
    self.needsObservation = false
end

function CooldownBars:Attach()
    local viewer = self:GetViewer()
    if not viewer then return false end
    if self.viewer ~= viewer then
        self.viewer = viewer
        self.viewerHooksInstalled = false
    end
    -- Installing hooks on protected frames can itself be restricted. Defer
    -- attaching if this client exposes a protected viewer in combat.
    if not self.viewerHooksInstalled and CanPosition(viewer) then
        -- Hook once. Blizzard can release/reacquire its pooled bar frames after
        -- spec, layout, or Edit Mode changes; re-observe after each refresh.
        if type(hooksecurefunc) == 'function' then
            local function AfterBlizzardLayout()
                self:ObserveBars()
                self:QueueReflow()
            end
            -- Some UI updates invoke GridLayoutFrame:Layout() directly without
            -- first calling RefreshLayout(). Retake the anchors after either
            -- native path, including during combat; bursts are coalesced.
            if type(viewer.RefreshLayout) == 'function' then
                hooksecurefunc(viewer, 'RefreshLayout', AfterBlizzardLayout)
            end
            if type(viewer.Layout) == 'function' then
                hooksecurefunc(viewer, 'Layout', AfterBlizzardLayout)
            end
        end
        if type(viewer.HookScript) == 'function' then
            viewer:HookScript('OnShow', function() self:ObserveBars(); self:QueueReflow() end)
        end
        self.viewerHooksInstalled = true
    elseif not CanPosition(viewer) then
        self.needsObservation = true
    end
    self:ObserveBars()
    return true
end

function CooldownBars:Reflow()
    if not ns:GetSettings('cooldownBars').enabled then return end
    local viewer = self:GetViewer()
    if not viewer or self:IsEditing(viewer) or self.blocked then return end
    if not CanPosition(viewer) then
        self.needsReflow = true
        return
    end
    local pool = viewer.itemFramePool
    if not (pool and type(pool.EnumerateActive) == 'function') then return end

    -- Only use visibility, not cooldown duration or isActive (which may be a
    -- secret in Forever). Sorted by Blizzard's existing Cooldown Manager order.
    local visible = {}
    for bar in pool:EnumerateActive() do
        if bar and type(bar.IsShown) == 'function' then
            local shown = bar:IsShown()
            local index = bar.layoutIndex
            if SafeValue(shown) and shown == true and type(index) == 'number' and SafeValue(index) then
                visible[#visible + 1] = {frame = bar, index = index}
            end
        end
    end
    table.sort(visible, function(a, b) return a.index < b.index end)

    local growUp = ns:GetSettings('cooldownBars').growUp ~= false
    local anchor = growUp and 'BOTTOMLEFT' or 'TOPLEFT'
    local sign = growUp and 1 or -1
    local gap = viewer.childYPadding
    if type(gap) ~= 'number' or not SafeValue(gap) then gap = 1 end
    gap = math.max(0, gap)
    -- Preflight protection and geometry BEFORE moving anything. One
    -- protected/secret/unsupported bar must not leave the stack half arranged.
    for _, entry in ipairs(visible) do
        local bar = entry.frame
        if not CanPosition(bar) then
            self.needsReflow = true
            return
        end
        local height = bar:GetHeight() or 30
        if not SafeValue(height) or type(height) ~= 'number' then return end
        local scale = bar.GetScale and bar:GetScale() or 1
        if not SafeValue(scale) or type(scale) ~= 'number' then return end
        entry.pitch = height * scale + gap
    end
    local offset = 0
    for _, entry in ipairs(visible) do
        local bar = entry.frame
        local y = sign * offset
        -- Skip identical anchor assignments. This matters when Blizzard
        -- refreshes the same layout repeatedly in rapid combat events.
        local unchanged = false
        if type(bar.GetNumPoints) == 'function' and type(bar.GetPoint) == 'function' then
            local countOK, count = pcall(bar.GetNumPoints, bar)
            if countOK and SafeValue(count) and count == 1 then
                local pointOK, point, relative, relativePoint, x, oldY = pcall(bar.GetPoint, bar, 1)
                if pointOK then
                    unchanged = SafeValue(point) and SafeValue(relative)
                        and SafeValue(relativePoint) and SafeValue(x) and SafeValue(oldY)
                        and point == anchor and relative == viewer
                        and relativePoint == anchor and x == 0 and oldY == y
                end
            end
        end
        if not unchanged then
            -- Never mutate Blizzard aura state, layoutIndex, or frame parent.
            local ok = pcall(function()
                bar:ClearAllPoints()
                bar:SetPoint(anchor, viewer, anchor, 0, y)
            end)
            if not ok then
                self.blocked = true
                self:RestoreNativeLayout()
                if type(print) == 'function' then
                    print('|cffff9944zTweaks: Tracked Bars positioning was blocked by this client; native layout restored after combat if needed.|r')
                end
                return
            end
        end
        self.hasPositioned = true
        offset = offset + entry.pitch
    end
    self.needsReflow = false
end

function CooldownBars:QueueReflow()
    if not ns:GetSettings('cooldownBars').enabled then return end
    if self.queued then return end
    self.queued = true
    -- Defer out of the Blizzard visibility/layout stack to avoid tainting
    -- secure aura processing. Coalesce bursts into one pass, never poll.
    if C_Timer and type(C_Timer.After) == 'function' then
        C_Timer.After(0, function()
            self.queued = false
            if ns:GetSettings('cooldownBars').enabled then
                self:Attach()
                self:Reflow()
            end
        end)
    else
        self.queued = false
        self:Reflow()
    end
end

function CooldownBars:RestoreNativeLayout()
    local viewer = self:GetViewer()
    if not viewer then return end
    if InCombat() then self.needsRestore = self.hasPositioned == true; return end
    self.needsRestore = false
    if not self.hasPositioned then return end
    self.hasPositioned = false
    -- Blizzard's own grid layout is the canonical restoration. We do not
    -- cache anchors across a reconfiguration because pooled frames are reused.
    if type(viewer.Layout) == 'function' then
        pcall(viewer.Layout, viewer) -- never turn a failed restoration into a Lua error
    end
end

function CooldownBars:Refresh()
    if not ns:GetSettings('cooldownBars').enabled then
        self:RestoreNativeLayout()
        self.events:UnregisterEvent('COOLDOWN_VIEWER_DATA_LOADED')
        self.events:UnregisterEvent('PLAYER_ENTERING_WORLD')
        self.events:UnregisterEvent('ADDON_LOADED')
        return
    end
    self.events:RegisterEvent('COOLDOWN_VIEWER_DATA_LOADED')
    self.events:RegisterEvent('PLAYER_ENTERING_WORLD')
    if self:Attach() then
        self.events:UnregisterEvent('ADDON_LOADED')
        self:QueueReflow()
    else
        -- Only listen for addon loads until Blizzard's viewer exists.
        self.events:RegisterEvent('ADDON_LOADED')
    end
end

function CooldownBars:OnSettingsChanged()
    self:Refresh()
end

function CooldownBars:Initialize()
    self.watched = setmetatable({}, {__mode = 'k'})
    self.events = CreateFrame('Frame')
    self.events:SetScript('OnEvent', function(_, event, addon)
        if event == 'PLAYER_REGEN_ENABLED' then
            if self.needsRestore then self:RestoreNativeLayout() end
            -- Normally nothing needs doing after combat: unprotected bars
            -- reflow live. Only retry work deferred for protected frames.
            if ns:GetSettings('cooldownBars').enabled
                and (self.needsReflow or self.needsObservation) then
                self:Attach()
                self:QueueReflow()
            end
        elseif ns:GetSettings('cooldownBars').enabled then
            if event ~= 'ADDON_LOADED' or addon == 'Blizzard_CooldownViewer' then
                if self:Attach() then
                    self.events:UnregisterEvent('ADDON_LOADED')
                    self:QueueReflow()
                end
            end
        end
    end)
    self.events:RegisterEvent('PLAYER_REGEN_ENABLED')
    self:Refresh()
    return true
end
