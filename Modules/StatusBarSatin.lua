local _, ns = ...
local Satin = {}
ns.StatusBarSatin = Satin
local unpack = unpack or table.unpack

local SWEEP_DEGREES = 180
local MODERN_TEXTURE_OUTER_RATIO = .492
local MODERN_TEXTURE_REFERENCE_RADIUS = 100
local MODERN_TEXTURE_MAX_WIDTH = 32
local MODERN_TEXTURE_RIM_WIDTH_RATIO = .0045
local BRONZE = {.66, .49, .28, .90}
local SEPARATOR_SHADOW_MAX_OPACITY = .95
local SEPARATOR_SHADOW_OPACITY_MULTIPLIER = 1
local SEPARATOR_SHADOW_REFERENCE_OPACITY = .95
local TRACK_OPACITY = .98
local XP_COLOR = {.50, .19, .74, 1}
local RESTED_XP_COLOR = {.15, .48, .86, 1}
local CAP_WIDTH, CAP_INSET = 3, .38
local RESTED_CAP_WIDTH = 2
local CAP_LIGHTEN, CAP_GAIN_LIGHTEN, CAP_OPACITY = .42, .38, .86
local ADVANCE_SECONDS, HIGHLIGHT_SECONDS = .45, 1
local HIGHLIGHT_LIGHTEN, HIGHLIGHT_OPACITY = .36, .72
local SEGMENTS = 128
local ASSET = 'Interface\\AddOns\\zTweaks\\Media\\RadialSatin'
local STRIP = ASSET .. 'Strip.tga'
local START_ANGLE = math.pi
local SWEEP = math.rad(SWEEP_DEGREES)
local NATIVE_FRACTION = SWEEP / math.pi

local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

function Satin.GetOuterRadius(inner, thickness)
    local stride = Clamp(math.floor(thickness * MODERN_TEXTURE_REFERENCE_RADIUS / inner + .5),
        1, MODERN_TEXTURE_MAX_WIDTH)
    return inner * (1 + stride / MODERN_TEXTURE_REFERENCE_RADIUS), stride
end

local function EaseOut(t)
    return 1 - (1 - t)^3
end

local function Lighten(color, amount)
    return color[1] + (1 - color[1]) * amount,
        color[2] + (1 - color[2]) * amount,
        color[3] + (1 - color[3]) * amount
end

local function PlaceSlice(texture, parent, inner, outer, angleA, angleB)
    if texture.satinInner == inner and texture.satinOuter == outer
        and texture.satinStart == angleA and texture.satinEnd == angleB then return end
    texture.satinInner, texture.satinOuter = inner, outer
    texture.satinStart, texture.satinEnd = angleA, angleB
    local angle = (angleA + angleB) / 2
    local radius = (inner + outer) / 2
    texture:ClearAllPoints()
    texture:SetPoint('CENTER', parent, 'CENTER', math.sin(angle) * radius, math.cos(angle) * radius)
    texture:SetSize(math.max(.01, 2 * radius * math.tan(math.abs(angleB - angleA) / 2)), outer - inner)
    texture:SetRotation(-angle)
end

local function PlaceStrip(strip, parent, inner, outer, startAngle, sweep)
    local angle = startAngle + sweep / 2
    local radius = (inner + outer) / 2
    strip:ClearAllPoints()
    strip:SetPoint('CENTER', parent, 'CENTER', math.sin(angle) * radius, math.cos(angle) * radius)
    strip:SetSize(math.max(.01, radius * math.abs(sweep)), outer - inner)
    strip:SetRotation(-angle)
end

local function NewSlice(frame, layer, sublevel, textured)
    local slice = frame:CreateTexture(nil, layer, nil, sublevel)
    if slice.SetSnapToPixelGrid then slice:SetSnapToPixelGrid(false) end
    if textured then
        slice:SetTexture(STRIP)
        slice:SetBlendMode('BLEND')
    else
        slice:SetColorTexture(1, 1, 1, 1)
    end
    slice:Hide()
    return slice
end

local function SampleMotion(arc, now)
    local motion = arc.motion
    if not motion then return arc.target, 0 end
    local elapsed = now - motion.started
    local displayed = motion.from + (arc.target - motion.from)
        * EaseOut(Clamp(elapsed / ADVANCE_SECONDS, 0, 1))
    local energy = 1 - Clamp((elapsed - ADVANCE_SECONDS) / HIGHLIGHT_SECONDS, 0, 1)
    if energy <= 0 then arc.motion = nil end
    return displayed, energy
end

-- The key identifies the actual XP level or reputation band, independently of refreshes.
function Satin.UpdateProgress(arc, state, now, animate)
    local target = Clamp(state.fraction, 0, 1)
    if not animate or arc.rangeKey ~= state.rangeKey or arc.target == nil or target < arc.target then
        arc.motion = nil
    elseif target > arc.target then
        local displayed = SampleMotion(arc, now)
        local gainFrom = arc.motion and arc.motion.gainFrom or displayed
        arc.motion = {from = displayed, gainFrom = gainFrom, started = now}
    end
    arc.target, arc.rangeKey = target, state.rangeKey
end

function Satin.CreateArc(parent, kind, side, configureNative, positionNative)
    local frame = CreateFrame('Frame', nil, parent)
    frame:SetAllPoints(parent)
    frame:EnableMouse(false)
    local direction = side == 'Left' and 1 or -1
    local arc = {frame = frame, kind = kind, startAngle = START_ANGLE, sweepAngle = direction * SWEEP,
        gainSlices = {}, side = side, direction = direction}

    local detail = CreateFrame('Frame', nil, frame)
    detail:SetAllPoints(frame)
    detail:EnableMouse(false)
    arc.detail = detail
    -- The full ring mask gives both halves one continuous top and bottom shadow.
    if side == 'Left' then
        arc.separatorShadow = detail:CreateTexture(nil, 'OVERLAY', nil, 0)
        if arc.separatorShadow.SetSnapToPixelGrid then
            arc.separatorShadow:SetSnapToPixelGrid(false)
        end
        arc.separatorShadow:SetBlendMode('BLEND')
        arc.separatorShadow:SetAlpha(Clamp(SEPARATOR_SHADOW_MAX_OPACITY / SEPARATOR_SHADOW_REFERENCE_OPACITY
            * SEPARATOR_SHADOW_OPACITY_MULTIPLIER, 0, 1))
    end
    arc.cap = NewSlice(detail, 'OVERLAY', 2, false)

    if kind == 'xp' then
        arc.restedCap = NewSlice(detail, 'OVERLAY', 1, false)
        arc.restedCap:SetVertexColor(.62, .84, 1, .90)
    end

    local function NativeLayer(name)
        local bar = CreateFrame('StatusBar', nil, frame)
        arc[name] = bar
        local path = name == 'border' and ASSET .. 'Border' .. side .. '.tga' or ASSET .. '04' .. side .. '.tga'
        return configureNative(bar, path, START_ANGLE, direction * math.pi, 0, BRONZE)
    end
    local ok, native = pcall(function()
        return NativeLayer('track') and (kind ~= 'xp' or NativeLayer('reserve'))
            and NativeLayer('fill') and NativeLayer('border')
    end)
    arc.native = ok and native
    if not arc.native then
        for _, name in ipairs({'track', 'reserve', 'fill', 'border'}) do
            if arc[name] then arc[name]:Hide(); arc[name] = nil end
        end
        arc.slices, arc.rimSlices = {}, {}
        for index = 1, SEGMENTS do
            arc.slices[index] = NewSlice(frame, 'ARTWORK', 0, true)
            arc.rimSlices[index] = NewSlice(detail, 'OVERLAY', 1, false)
            arc.rimSlices[index]:SetVertexColor(unpack(BRONZE))
        end
    end

    function arc:SetGeometry(width, height, thickness, offset)
        local inner = math.max(1, math.min(width, height) / 2 + offset)
        -- Select the nearest mask aspect ratio, then scale all layers to the same actual radius.
        local outer, stride = Satin.GetOuterRadius(inner, thickness)
        local strata, level = parent:GetFrameStrata(), parent:GetFrameLevel()
        if self.inner == inner and self.outer == outer and self.strata == strata and self.level == level then return end
        self.inner, self.outer, self.strata, self.level, self.thickness = inner, outer, strata, level, outer - inner
        frame:SetFrameStrata(strata)
        frame:SetFrameLevel(level + 1)
        detail:SetFrameStrata(strata)
        detail:SetFrameLevel(level + (self.native and 5 or 2))
        if self.native then
            local diameter = outer / MODERN_TEXTURE_OUTER_RATIO
            local path = ASSET .. ('%02d%s.tga'):format(stride, side)
            local function Place(bar, order)
                if not bar then return end
                if self.texturePath ~= path then
                    configureNative(bar, path, START_ANGLE, direction * math.pi, 0, BRONZE)
                end
                positionNative(bar, frame, diameter, level + order)
            end
            Place(self.track, 2)
            Place(self.reserve, 3)
            Place(self.fill, 4)
            positionNative(self.border, frame, diameter, level + 6)
            self.border:SetStatusBarColor(unpack(BRONZE))
            self.border:SetValue(NATIVE_FRACTION)
            self.texturePath = path
        else
            local rimThickness = outer * MODERN_TEXTURE_RIM_WIDTH_RATIO / MODERN_TEXTURE_OUTER_RATIO
            for index = 1, SEGMENTS do
                local first = START_ANGLE + self.sweepAngle * (index - 1) / SEGMENTS
                local last = START_ANGLE + self.sweepAngle * index / SEGMENTS
                PlaceSlice(self.slices[index], frame, inner, outer, first, last)
                PlaceSlice(self.rimSlices[index], detail, outer - rimThickness, outer, first, last)
                self.slices[index]:Show()
                self.rimSlices[index]:Show()
            end
            self.sliceRevision = nil
        end
        if self.separatorShadow then
            local shadowPath = ASSET .. ('Shadow%02d.tga'):format(stride)
            if self.shadowTexturePath ~= shadowPath then
                self.separatorShadow:SetTexture(shadowPath)
                self.shadowTexturePath = shadowPath
            end
            self.separatorShadow:ClearAllPoints()
            self.separatorShadow:SetPoint('CENTER', detail, 'CENTER')
            self.separatorShadow:SetSize(outer / MODERN_TEXTURE_OUTER_RATIO,
                outer / MODERN_TEXTURE_OUTER_RATIO)
            self.separatorShadow:Show()
        end
    end

    function arc:SetState(state, settings, now, fallbackTrack, reserveColor)
        Satin.UpdateProgress(self, state, now, settings.animateGains ~= false)
        local rested = (state.restedXP or 0) > 0
        self.color = kind == 'xp' and (rested and RESTED_XP_COLOR or XP_COLOR) or state.color
        self.trackColor = state.trackColor or fallbackTrack
        self.reserveColor = reserveColor
        self.reserveEnd = rested and state.restedEndProgress or 0
        self.showCap = settings.showEndpoints ~= false
        self.sliceRevision = nil
        if self.native then
            local track = self.trackColor
            self.track:SetStatusBarColor(track[1], track[2], track[3], TRACK_OPACITY)
            self.track:SetValue(NATIVE_FRACTION)
            self.fill:SetStatusBarColor(unpack(self.color))
            if self.reserve then self.reserve:SetStatusBarColor(unpack(self.reserveColor)) end
        end
        frame:Show()
        return self:Advance(now)
    end

    function arc:Advance(now)
        local progress, energy = SampleMotion(self, now)
        self.displayed = progress
        local reserve = self.reserveEnd or 0
        if self.native then
            self.fill:SetValue(progress * NATIVE_FRACTION)
            self.fill:SetShown(progress > 0)
            if self.reserve then
                self.reserve:SetValue(reserve * NATIVE_FRACTION)
                self.reserve:SetShown(reserve > progress)
            end
        else
            local earned = math.floor(progress * SEGMENTS)
            local rested = math.floor(reserve * SEGMENTS)
            local signature = earned * (SEGMENTS + 1) + rested
            if self.sliceRevision ~= signature then
                self.sliceRevision = signature
                for index, slice in ipairs(self.slices) do
                    local color = index <= earned and self.color or (index <= rested and self.reserveColor or self.trackColor)
                    slice:SetVertexColor(color[1], color[2], color[3], index > math.max(earned, rested) and TRACK_OPACITY or color[4] or 1)
                end
            end
        end

        local visible = 0
        -- Each highlight slice is limited to the gain interval, including its two partial end slices.
        local from = self.motion and self.motion.gainFrom or progress
        if energy > 0 and progress > from then
            local r, g, b = Lighten(self.color, HIGHLIGHT_LIGHTEN)
            local first, last = math.floor(from * SEGMENTS) + 1, math.ceil(progress * SEGMENTS)
            for index = first, last do
                local a = math.max(from, (index - 1) / SEGMENTS)
                local z = math.min(progress, index / SEGMENTS)
                visible = visible + 1
                local slice = self.gainSlices[visible]
                if not slice then
                    slice = NewSlice(detail, 'ARTWORK', 0, true)
                    self.gainSlices[visible] = slice
                end
                PlaceSlice(slice, detail, self.inner + .10, self.outer - .10,
                    START_ANGLE + self.sweepAngle * a, START_ANGLE + self.sweepAngle * z)
                slice:SetVertexColor(r, g, b, energy * HIGHLIGHT_OPACITY)
                slice:Show()
            end
        end
        for index = visible + 1, self.visibleGainSlices or 0 do self.gainSlices[index]:Hide() end
        self.visibleGainSlices = visible

        if self.restedCap then
            local showRested = self.showCap and reserve > self.target and reserve < 1
            self.restedCap:SetShown(showRested)
            if showRested then
                local radius = (self.inner + self.outer) / 2
                local band = math.min(RESTED_CAP_WIDTH / radius, SWEEP * (reserve - progress))
                local ending = START_ANGLE + self.sweepAngle * reserve
                local inset = math.min(CAP_INSET, self.thickness * .2)
                PlaceStrip(self.restedCap, detail, self.inner + inset, self.outer - inset,
                    ending - direction * band, direction * band)
            end
        end

        self.cap:SetShown(self.showCap and progress > 0)
        if self.showCap and progress > 0 then
            local radius = (self.inner + self.outer) / 2
            local band = math.min(CAP_WIDTH / radius, SWEEP * progress)
            local ending = START_ANGLE + self.sweepAngle * progress
            local inset = math.min(CAP_INSET, self.thickness * .2)
            PlaceStrip(self.cap, detail, self.inner + inset, self.outer - inset, ending - direction * band, direction * band)
            local r, g, b = Lighten(self.color, CAP_LIGHTEN + CAP_GAIN_LIGHTEN * energy)
            self.cap:SetVertexColor(r, g, b, CAP_OPACITY + (1 - CAP_OPACITY) * energy)
        end
        return self.motion ~= nil
    end

    function arc:Hide()
        frame:Hide()
        self.motion, self.rangeKey, self.target = nil, nil, nil
        for index = 1, self.visibleGainSlices or 0 do self.gainSlices[index]:Hide() end
        self.visibleGainSlices = 0
        self.cap:Hide()
        if self.restedCap then self.restedCap:Hide() end
    end
    frame:Hide()
    return arc
end

local function Tick(frame)
    local layout, now = frame.satinLayout, GetTime()
    local running = false
    for _, arc in ipairs(layout.arcs) do
        if arc.motion and arc:Advance(now) then running = true end
    end
    if not running then frame:SetScript('OnUpdate', nil) end
end

function Satin.SyncAnimation(layout, running)
    layout.frame.satinLayout = layout
    layout.frame:SetScript('OnUpdate', running and Tick or nil)
end

function Satin.ResetProgress(layout)
    if not layout then return end
    for _, arc in ipairs(layout.arcs) do
        arc.motion, arc.rangeKey, arc.target, arc.displayed = nil, nil, nil, nil
    end
    Satin.SyncAnimation(layout, false)
end
