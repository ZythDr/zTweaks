local _, ns = ...
local unpack = unpack or table.unpack
local Satin = ns.StatusBarSatin

local StatusBars = {}
local function LargeNumber(value)
	value = tonumber(value) or 0
	if BreakUpLargeNumbers then return BreakUpLargeNumbers(value) end
	return tostring(math.floor(value + 0.5))
end

local DEFAULT_RING_THICKNESS = 4
local REFERENCE_MINIMAP_DIAMETER = 198
local MINIMAP_EDGE_OFFSET = 4
local DAY_CYCLE_BUTTON_WIDTH, DAY_CYCLE_BUTTON_HEIGHT = 26, 25
local DAY_CYCLE_ICON_SIZE = 15
local DAY_CYCLE_ICON_CROP = 0.12
local DAY_CYCLE_DAY_ATLAS = 'UI-HUD-Minimap-DayCycle'
local DAY_CYCLE_NIGHT_ATLAS = 'UI-HUD-Minimap-NightCycle'
local DAY_CYCLE_BORDER_TEXTURE = 'Interface\\AddOns\\zTweaks\\Media\\UI-HUD-MINIMAP-ADDON-INDICATOR-1'

local defaults = {
	enabled = true,
	radialEnabled = false,
	hideNativeBars = false,
	style = 'satin',
	dayCycleStyle = 'default',
	animateGains = true,
	showEndpoints = true,
	thickness = DEFAULT_RING_THICKNESS,
	strata = 'BACKGROUND',
}
ns:RegisterModule('statusBars', StatusBars, defaults)

local function Clamp(value, minimum, maximum)
	value = tonumber(value) or minimum
	return math.max(minimum, math.min(maximum, value))
end

local function NormalizeThickness(value)
	return Clamp(tonumber(value) or DEFAULT_RING_THICKNESS, 4, 20)
end

local TRACK_OPACITY = 0.88
local XP_TRACK_OPACITY = 0.96
local FOREGROUND_OPACITY = 1.00
local TRACK_DARKENING = 0.30
local TRACK_SATURATION = 0.35
local DEFAULT_TRACK_COLOR = {18 / 255, 10 / 255, 24 / 255, XP_TRACK_OPACITY}
local EMPTY_REPUTATION_TRACK = {fraction = 0, rangeKey = 'untracked', color = DEFAULT_TRACK_COLOR}
local CLASSIC_GLOW_HALO_ALPHA = .48
local CLASSIC_GLOW_RESERVE_HALO_ALPHA = .30
local CLASSIC_GLOW_RESERVE_COLOR = {32 / 255, 88 / 255, 151 / 255, .96}
local RESTED_RESERVE_COLOR = {20 / 255, 62 / 255, 120 / 255, 0.90}

local function GetMutedTrackColor(color)
	local red, green, blue = color[1], color[2], color[3]
	local gray = red * 0.2126 + green * 0.7152 + blue * 0.0722
	return {
		(gray + (red - gray) * TRACK_SATURATION) * TRACK_DARKENING,
		(gray + (green - gray) * TRACK_SATURATION) * TRACK_DARKENING,
		(gray + (blue - gray) * TRACK_SATURATION) * TRACK_DARKENING,
	}
end

function StatusBars:GetXPState()
	if not UnitXP or not UnitXPMax then return nil end
	local current, maximum = tonumber(UnitXP('player')), tonumber(UnitXPMax('player'))
	if not current or not maximum or maximum <= 0 then return nil end
	if current == maximum then return nil end
	local restedXP = math.max(0, tonumber(GetXPExhaustion and GetXPExhaustion()) or 0)
	local hasRestedXP = restedXP > 0
	local restedEndProgress = Clamp(math.min(current + restedXP, maximum) / maximum, 0, 1)
	local color = hasRestedXP and {0.23, 0.60, 0.90, 1} or {0.74, 0.39, 0.77, 1}
	local trackColor = hasRestedXP and {8 / 255, 12 / 255, 20 / 255, XP_TRACK_OPACITY}
		or {18 / 255, 10 / 255, 24 / 255, XP_TRACK_OPACITY}
	return {
		rangeKey = ('%s:%s'):format(UnitLevel and UnitLevel('player') or '?', maximum),
		current = current,
		maximum = maximum,
		fraction = Clamp(current / maximum, 0, 1),
		percent = math.floor(Clamp(current / maximum, 0, 1) * 100 + 0.5),
		restedXP = restedXP,
		restedEndProgress = restedEndProgress,
		color = color,
		trackColor = trackColor,
	}
end

local RADIAL_METHODS = {
	'SetRadialProgressBarPercent',
	'SetRadialProgressBarStartOffset',
	'SetRadialProgressBarEndOffset',
	'SetRadialProgressBarReverse',
	'SetRadialProgressBarFeather',
}
local SEGMENT_COUNT = 256
local MAX_TAPER_THICKNESS = 20
local RING_TEXTURE = 'Interface\\AddOns\\zTweaks\\Media\\RadialStatusRing.tga'
local TAPER_TEXTURE_TEMPLATE = 'Interface\\AddOns\\zTweaks\\Media\\RadialStatusTaper%02d.tga'
local TAPER_SIDE_TEXTURE_TEMPLATE = 'Interface\\AddOns\\zTweaks\\Media\\RadialStatusTaper%02d%s.tga'
local SPARK_TEXTURE = 'Interface\\AddOns\\zTweaks\\Media\\RadialStatusSpark.tga'
local GLOW_SPARK_TEXTURE = 'Interface\\AddOns\\zTweaks\\Media\\RadialStatusGlowSpark.tga'
local GLOW_SPARK_RADIAL_LENGTH = 15
local GLOW_SPARK_TANGENTIAL_WIDTH = 2
local GLOW_SPARK_INWARD_OVERLAP = 3
local GLOW_SPARK_OUTWARD_EXTENSION = 2
local GLOW_SPARK_TINT_LIGHTEN = .55
local GLOW_SPARK_OPACITY = 1
local GLOW_SPARK_RESTED_SCALE = .65
local GLOW_SPARK_RESTED_OPACITY = .65
local GLOW_SPARK_RESTED_INWARD_OVERLAP = .75
local REFERENCE_INNER_RADIUS = 73
local TAPER_OUTER_RADIUS_RATIO = 0.498
local RING_RADIUS_RATIO = 0.90
local TWO_PI = math.pi * 2
local FRAME_STRATA = {'BACKGROUND', 'LOW', 'MEDIUM', 'HIGH', 'DIALOG', 'FULLSCREEN', 'FULLSCREEN_DIALOG', 'TOOLTIP'}
local VALID_FRAME_STRATA, FRAME_STRATA_INDEX = {}, {}
for index, strata in ipairs(FRAME_STRATA) do
	VALID_FRAME_STRATA[strata] = true
	FRAME_STRATA_INDEX[strata] = index
end

local function NormalizeStrata(strata)
	return VALID_FRAME_STRATA[strata] and strata or defaults.strata
end

local function GetInteractionStrata(host)
	local hostStrata = host and host.GetFrameStrata and host:GetFrameStrata() or 'MEDIUM'
	local index = math.max(FRAME_STRATA_INDEX.MEDIUM,
		FRAME_STRATA_INDEX[hostStrata] or FRAME_STRATA_INDEX.MEDIUM)
	return FRAME_STRATA[index]
end

function StatusBars:HasRadialTextureAPI(texture)
	if not texture then return false end
	for _, method in ipairs(RADIAL_METHODS) do
		if type(texture[method]) ~= 'function' then return false end
	end
	return true
end

local function NormalizedStartOffset(angle)
	return ((0.5 + angle / TWO_PI) % 1)
end

local function SegmentThickness(thickness, tapered, angle)
	if not tapered then return thickness end
	local envelope = math.abs(math.sin(angle))
	local tip = math.min(thickness, math.max(1.4, thickness * .24))
	return tip + (thickness - tip) * envelope
end

local function PositionSegmentBank(bank, frame, startAngle, sweepAngle, thickness, radiusOffset, width, height, tapered)
	local inner = math.max(0, math.min(width or frame:GetWidth(), height or frame:GetHeight()) / 2 + radiusOffset)
	local radius = inner + thickness / 2
	local segmentLength = math.max(1, radius * math.abs(sweepAngle) / #bank + 1)
	for index, segment in ipairs(bank) do
		local fraction = (index - 0.5) / #bank
		local angle = startAngle + sweepAngle * fraction
		segment:ClearAllPoints()
		local across = SegmentThickness(thickness, tapered, angle)
		local center = inner + across / 2
		segment:SetSize(segmentLength, across)
		segment:SetPoint('CENTER', frame, 'CENTER', math.sin(angle) * center, math.cos(angle) * center)
		if segment.SetRotation then segment:SetRotation(-angle) end
	end
end

local function ApplyRadialEdgeFade(texture)
	if not texture then return end
	if texture.SetGradient and CreateColor then
		local ok = pcall(texture.SetGradient, texture, 'VERTICAL',
			CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 0))
		if ok then return end
	end
	if texture.SetGradientAlpha then
		pcall(texture.SetGradientAlpha, texture, 'VERTICAL', 1, 1, 1, 1, 1, 1, 1, 0)
	end
end

local function MakeSegmentBank(frame, count, startAngle, sweepAngle, thickness, radiusOffset, isTrack, tapered)
	local bank = {}
	for index = 1, count do
		local segment = frame:CreateTexture(nil, 'OVERLAY')
		segment:SetColorTexture(1, 1, 1, 1)
		ApplyRadialEdgeFade(segment)
		if isTrack then segment:SetVertexColor(0.08, 0.07, 0.06, 0.62) else segment:Hide() end
		bank[index] = segment
	end
	PositionSegmentBank(bank, frame, startAngle, sweepAngle, thickness, radiusOffset, nil, nil, tapered)
	return bank
end

local function SetBankColor(bank, r, g, b, a)
	for _, segment in ipairs(bank or {}) do
		segment:SetVertexColor(r, g, b, a)
	end
end

local function SetBankProgress(bank, fraction)
	local scaled = Clamp(fraction, 0, 1) * #bank
	for index, segment in ipairs(bank) do
		segment:SetShown(index <= scaled)
	end
end

local function GetTaperTexture(thickness, side)
	local width = math.max(2, math.min(MAX_TAPER_THICKNESS, math.floor((tonumber(thickness) or 4) + 0.5)))
	local steps = math.max(1, math.min(MAX_TAPER_THICKNESS / 2, math.floor((width + 1) / 2)))
	local bandWidth = steps * 2
	local innerRadiusRatio = TAPER_OUTER_RADIUS_RATIO * REFERENCE_INNER_RADIUS / (REFERENCE_INNER_RADIUS + bandWidth)
	local path = side and TAPER_SIDE_TEXTURE_TEMPLATE:format(steps, side == 'left' and 'Left' or 'Right')
		or TAPER_TEXTURE_TEMPLATE:format(steps)
	return path, innerRadiusRatio, steps
end

local function SetNativeRadialRange(bar, startAngle, sweepAngle, value)
	local texture = bar:GetStatusBarTexture()
	if not StatusBars:HasRadialTextureAPI(texture) then return false end
	texture:SetRadialProgressBarStartOffset(NormalizedStartOffset(startAngle))
	texture:SetRadialProgressBarEndOffset(NormalizedStartOffset(startAngle + sweepAngle))
	texture:SetRadialProgressBarReverse(sweepAngle < 0)
	texture:SetRadialProgressBarFeather(0)
	bar:SetValue(value)
	return true
end

local function ConfigureNativeRadialStatusBar(bar, texturePath, startAngle, sweepAngle, value, color)
	local renderMode = Enum and Enum.StatusBarRenderMode and Enum.StatusBarRenderMode.Radial
	if renderMode == nil or not bar or type(bar.SetRenderMode) ~= 'function' then return false end
	bar:SetStatusBarTexture(texturePath)
	bar:SetMinMaxValues(0, 1)
	bar:SetRenderMode(renderMode)
	local texture = bar:GetStatusBarTexture()
	if not StatusBars:HasRadialTextureAPI(texture) then return false end
	texture:SetBlendMode('BLEND')
	if not SetNativeRadialRange(bar, startAngle, sweepAngle, value) then return false end
	bar:SetStatusBarColor(unpack(color))
	bar:EnableMouse(false)
	return true
end

local function PositionNativeStatusBar(bar, frame, diameter, level)
	bar:ClearAllPoints()
	bar:SetFrameStrata(frame:GetFrameStrata())
	bar:SetFrameLevel(level)
	bar:SetSize(diameter, diameter)
	bar:SetPoint('CENTER', frame, 'CENTER')
end

function StatusBars:CreateArc(parent, kind, startAngle, sweepAngle, tapered, maskSide, glow)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetAllPoints(parent)
	frame:SetFrameStrata(parent:GetFrameStrata())
	frame:SetFrameLevel(parent:GetFrameLevel() + 1)
	frame:EnableMouse(false)
	local settings = self.settings or defaults
	local thickness = math.max(1, tonumber(settings.thickness) or 4)
	local radiusOffset = MINIMAP_EDGE_OFFSET
	if maskSide ~= 'left' and maskSide ~= 'right' then maskSide = nil end
	local arc = {frame = frame, kind = kind, startAngle = startAngle, sweepAngle = sweepAngle,
		tapered = tapered == true, maskSide = maskSide, mode = 'segments'}

	if arc.tapered then
		local texturePath = GetTaperTexture(thickness, maskSide)
		local reserveColor = glow and CLASSIC_GLOW_RESERVE_COLOR or RESTED_RESERVE_COLOR
		local track, reserve, fill, halo, reserveHalo
		local nativeOK = pcall(function()
			track = CreateFrame('StatusBar', nil, frame)
			if kind == 'xp' then reserve = CreateFrame('StatusBar', nil, frame) end
			fill = CreateFrame('StatusBar', nil, frame)
			if not ConfigureNativeRadialStatusBar(track, texturePath, startAngle, sweepAngle, 1, DEFAULT_TRACK_COLOR) then
				error('native radial StatusBar API unavailable')
			end
			if reserve and not ConfigureNativeRadialStatusBar(reserve, texturePath, startAngle, sweepAngle, 0, reserveColor) then
				error('native radial rested-reserve API unavailable')
			end
			if not ConfigureNativeRadialStatusBar(fill, texturePath, startAngle, sweepAngle, 0, {1, 1, 1, 1}) then
				error('native radial StatusBar texture API unavailable')
			end
			if glow then
				halo = CreateFrame('StatusBar', nil, frame)
				halo:SetAlpha(CLASSIC_GLOW_HALO_ALPHA)
				local haloPath = texturePath:gsub('StatusTaper', 'StatusHalo')
				assert(ConfigureNativeRadialStatusBar(halo, haloPath, startAngle, sweepAngle, 0, {1, 1, 1, 1}))
				if reserve then
					reserveHalo = CreateFrame('StatusBar', nil, frame)
					reserveHalo:SetAlpha(CLASSIC_GLOW_RESERVE_HALO_ALPHA)
					assert(ConfigureNativeRadialStatusBar(reserveHalo, haloPath, startAngle, sweepAngle, 0, reserveColor))
					reserveHalo:Hide()
				end
			end
			track:SetFrameLevel(frame:GetFrameLevel() + 1)
			if reserve then reserve:SetFrameLevel(frame:GetFrameLevel() + 2);reserve:Hide() end
			fill:SetFrameLevel(frame:GetFrameLevel() + (reserve and 3 or 2))
		end)
		if nativeOK then
			arc.mode, arc.track, arc.reserve, arc.fill = 'statusbar-radial', track, reserve, fill
			arc.trackColor = DEFAULT_TRACK_COLOR
			arc.reserveColor = reserveColor
			arc.reserveVisible = false
			arc.texturePath = texturePath
			arc.halo, arc.reserveHalo = halo, reserveHalo
		else
			if reserveHalo then reserveHalo:Hide() end
			if halo then halo:Hide() end
			if track and track.Hide then track:Hide() end
			if reserve and reserve.Hide then reserve:Hide() end
			if fill and fill.Hide then fill:Hide() end
		end
	end

	local function CreateSpark()
		local spark = CreateFrame('Frame', nil, frame)
		spark:SetFrameLevel(frame:GetFrameLevel() + 5)
		spark:EnableMouse(false)
		spark:Hide()
		local glowTexture
		local cap = spark:CreateTexture(nil, 'OVERLAY')
		cap:SetPoint('CENTER')
		if glow then
			cap:SetTexture(GLOW_SPARK_TEXTURE)
			cap:SetBlendMode('BLEND')
			if cap.SetSnapToPixelGrid then cap:SetSnapToPixelGrid(false) end
		else
			glowTexture = spark:CreateTexture(nil, 'ARTWORK')
			glowTexture:SetTexture(SPARK_TEXTURE)
			glowTexture:SetBlendMode('ADD')
			glowTexture:SetAllPoints(spark)
			cap:SetColorTexture(1, 1, 1, 1)
		end
		return spark, glowTexture, cap
	end
	arc.sparkFrame, arc.sparkTexture, arc.sparkCap = CreateSpark()
	if kind == 'xp' then
		arc.restedSpark, arc.restedGlow, arc.restedCap = CreateSpark()
	end
	arc.thickness, arc.radiusOffset = thickness, radiusOffset
	local function PlaceSpark(spark, glowTexture, cap, fraction, color, rested)
		local sweep = rested and arc.reserve and sweepAngle or arc.sweepAngle
		local angle = arc.startAngle + sweep * fraction
		local across = arc.thickness
		if arc.tapered then
			local band = arc.bandWidth or arc.thickness
			local tip = math.max(1.4, band * .24)
			across = arc.bandWidth and (tip + (band - tip) * math.abs(math.sin(angle))) * arc.inner / REFERENCE_INNER_RADIUS
				or SegmentThickness(band, true, angle)
		end
		local height = rested and across or math.max(4, across + 1.8)
		-- Center the endpoint cap on the rendered band. The glow artwork can
		-- extend beyond it, but should not move the apparent XP endpoint outward.
		local radius = arc.inner + across / 2
		local width = 2
		if glow then
			local scale = rested and GLOW_SPARK_RESTED_SCALE or 1
			height = math.max(GLOW_SPARK_RADIAL_LENGTH,
				GLOW_SPARK_INWARD_OVERLAP + across + arc.haloOutset + GLOW_SPARK_OUTWARD_EXTENSION) * scale
			width = GLOW_SPARK_TANGENTIAL_WIDTH * scale
		end
		if rested then
			-- Align the outer edge of the tick with the reserve's endpoint.
			local remaining = math.abs(arc.sweepAngle) * (arc.reserveEndFraction - (arc.progress or 0))
			width = math.min(glow and width or 1.5, remaining * radius)
			angle = angle - (arc.sweepAngle < 0 and -1 or 1) * width / (2 * radius)
		end
		spark:SetFrameStrata(frame:GetFrameStrata())
		spark:SetFrameLevel(frame:GetFrameLevel() + (rested and 6 or 7))
		spark:ClearAllPoints()
		spark:SetPoint('CENTER', frame, 'CENTER', math.sin(angle) * radius, math.cos(angle) * radius)
		local size = math.max(6, math.min(12, arc.thickness * 1.6))
		spark:SetSize(size, size)
		local r, g, b = unpack(color)
		if glowTexture then
			glowTexture:SetVertexColor(math.min(1, r * 1.2 + .08),
				math.min(1, g * 1.2 + .08), math.min(1, b * 1.2 + .08), rested and .12 or .55)
		end
		cap:SetSize(width, height)
		cap:SetRotation(-angle)
		local lighten = glow and GLOW_SPARK_TINT_LIGHTEN or .55
		local opacity = glow and GLOW_SPARK_OPACITY or .95
		if rested then opacity = glow and opacity * GLOW_SPARK_RESTED_OPACITY or .55 end
		cap:SetVertexColor(r + (1 - r) * lighten, g + (1 - g) * lighten, b + (1 - b) * lighten, opacity)
		spark:Show()
	end
	function arc:UpdateSpark()
		local progress = self.progress or 0
		local enabled = self.showEndpoints ~= false and self.inner and self.frame:IsShown()
		if enabled and self.color and progress > 0 then
			PlaceSpark(self.sparkFrame, self.sparkTexture, self.sparkCap, progress, self.color, false)
		else
			self.sparkFrame:Hide()
		end
		if self.restedSpark then
			if enabled and self.reserveVisible and self.reserveEndFraction > progress
				and self.reserveEndFraction < 1 then
				PlaceSpark(self.restedSpark, self.restedGlow, self.restedCap, self.reserveRenderFraction or self.reserveEndFraction, glow and self.reserveColor or {.43, .72, 1}, true)
			else
				self.restedSpark:Hide()
			end
		end
	end

	if arc.mode ~= 'statusbar-radial' and not arc.tapered then
		local radialOK, track, fill
		local ok, result = pcall(function()
			track = frame:CreateTexture(nil, 'ARTWORK', 'RadialProgressBar')
			fill = frame:CreateTexture(nil, 'ARTWORK', 'RadialProgressBar')
			return track and fill and self:HasRadialTextureAPI(track) and self:HasRadialTextureAPI(fill)
		end)
		radialOK = ok and result == true
		if radialOK then
			local textured = pcall(function()
				for _, texture in ipairs({track, fill}) do
					texture:SetTexture(RING_TEXTURE)
					texture:SetRadialProgressBarStartOffset(NormalizedStartOffset(startAngle))
					texture:SetRadialProgressBarEndOffset(NormalizedStartOffset(startAngle + sweepAngle))
					texture:SetRadialProgressBarReverse(sweepAngle < 0)
					texture:SetRadialProgressBarFeather(0)
				end
				track:SetRadialProgressBarPercent(1)
				track:SetVertexColor(unpack(DEFAULT_TRACK_COLOR))
				fill:SetRadialProgressBarPercent(0)
				fill:SetVertexColor(1, 1, 1, 1)
			end)
			radialOK = textured
		end
		if radialOK then arc.mode, arc.track, arc.fill = 'radial', track, fill end
	end

	if arc.mode == 'segments' then
		local count = SEGMENT_COUNT
		if arc.restedSpark then
			arc.reserveColor = glow and CLASSIC_GLOW_RESERVE_COLOR or RESTED_RESERVE_COLOR
		end
		arc.trackSegments = MakeSegmentBank(frame, count, startAngle, sweepAngle, thickness, radiusOffset, true, arc.tapered)
		if arc.reserveColor then
			arc.reserveSegments = MakeSegmentBank(frame, count, startAngle, sweepAngle, thickness, radiusOffset, false, arc.tapered)
			SetBankColor(arc.reserveSegments, unpack(arc.reserveColor))
			if glow then
				arc.reserveHaloSegments = MakeSegmentBank(frame, count, startAngle, sweepAngle, thickness, radiusOffset, false, arc.tapered)
				local r, g, b, a = unpack(arc.reserveColor)
				SetBankColor(arc.reserveHaloSegments, r, g, b, a * CLASSIC_GLOW_RESERVE_HALO_ALPHA)
			end
		end
		arc.fillSegments = MakeSegmentBank(frame, count, startAngle, sweepAngle, thickness, radiusOffset, false, arc.tapered)
		if glow then
			arc.haloSegments = MakeSegmentBank(frame, count, startAngle, sweepAngle, thickness, radiusOffset, false, arc.tapered)
		end
	end

	function arc:SetGeometry(width, height, newThickness, newRadiusOffset)
		thickness = math.max(1, tonumber(newThickness) or thickness)
		radiusOffset = tonumber(newRadiusOffset) or radiusOffset
		self.frame:SetSize(width, height)
		self.frame:SetFrameStrata(parent:GetFrameStrata())
		self.frame:SetFrameLevel(parent:GetFrameLevel() + 1)
		self.thickness, self.radiusOffset = thickness, radiusOffset
		self.inner = math.max(1, math.min(width, height) / 2 + radiusOffset)
		local previousSweep = self.sweepAngle
		if self.maskSide then
			-- The north arrow is wide at the rim and narrows as the tips extend outward.
			local thicknessFraction = (NormalizeThickness(thickness) - 4) / 16
			local inset = math.rad(4.5 - 3.75 * thicknessFraction)
			self.sweepAngle = (sweepAngle < 0 and -1 or 1) * (math.pi - inset)
		end
		if self.mode == 'statusbar-radial' then
			local texturePath, innerRatio, steps = GetTaperTexture(thickness, self.maskSide)
			self.bandWidth = steps * 2
			if texturePath ~= self.texturePath then
				self.texturePath = texturePath
				ConfigureNativeRadialStatusBar(self.track, texturePath, self.startAngle, self.sweepAngle,
					1, self.trackColor or DEFAULT_TRACK_COLOR)
				if self.reserve then
					ConfigureNativeRadialStatusBar(self.reserve, texturePath, self.startAngle, sweepAngle, 0, self.reserveColor)
					self:UpdateNativeReserve()
				end
				ConfigureNativeRadialStatusBar(self.fill, texturePath, self.startAngle, self.sweepAngle, self.progress, self.color or {1, 1, 1, 1})
				if self.halo then
					local haloPath = texturePath:gsub('StatusTaper', 'StatusHalo')
					ConfigureNativeRadialStatusBar(self.halo, haloPath, self.startAngle, self.sweepAngle,
						self.progress, self.color or {1, 1, 1, 1})
					if self.reserveHalo then
						ConfigureNativeRadialStatusBar(self.reserveHalo, haloPath, self.startAngle, sweepAngle, 0, self.reserveColor)
						self:UpdateNativeReserve()
					end
				end
			elseif previousSweep ~= self.sweepAngle then
				SetNativeRadialRange(self.track, self.startAngle, self.sweepAngle, 1)
				if self.reserve then self:UpdateNativeReserve() end
				SetNativeRadialRange(self.fill, self.startAngle, self.sweepAngle, self.progress)
				if self.halo then
					SetNativeRadialRange(self.halo, self.startAngle, self.sweepAngle, self.progress)
				end
			end
			local diameter = self.inner / innerRatio
			PositionNativeStatusBar(self.track, self.frame, diameter, self.frame:GetFrameLevel() + 1)
			if self.reserve then
				PositionNativeStatusBar(self.reserve, self.frame, diameter, self.frame:GetFrameLevel() + (self.reserveHalo and 3 or 2))
			end
			PositionNativeStatusBar(self.fill, self.frame, diameter, self.frame:GetFrameLevel() + (self.reserveHalo and 4 or self.reserve and 3 or 2))
			if self.halo then
				local band = steps * 2
				local haloWidth = 3 + band * .35
				local haloDiameter = diameter * (1 + haloWidth / (REFERENCE_INNER_RADIUS + band))
				self.haloOutset = (haloDiameter - diameter) * TAPER_OUTER_RADIUS_RATIO
				PositionNativeStatusBar(self.halo, self.frame, haloDiameter, self.frame:GetFrameLevel() + 5)
				if self.reserveHalo then
					PositionNativeStatusBar(self.reserveHalo, self.frame, haloDiameter, self.frame:GetFrameLevel() + 2)
				end
			end
		elseif self.mode == 'radial' then
			local radius = math.max(thickness / 2, math.min(width, height) / 2 + radiusOffset + thickness / 2)
			local diameter = radius * 2 / RING_RADIUS_RATIO
			self.track:SetSize(diameter, diameter);self.fill:SetSize(diameter, diameter)
		else
			PositionSegmentBank(self.trackSegments, self.frame, self.startAngle, self.sweepAngle, thickness, radiusOffset, width, height, self.tapered)
			PositionSegmentBank(self.fillSegments, self.frame, self.startAngle, self.sweepAngle, thickness, radiusOffset, width, height, self.tapered)
			if self.reserveSegments then
				PositionSegmentBank(self.reserveSegments, self.frame, self.startAngle, self.sweepAngle, thickness, radiusOffset, width, height, self.tapered)
			end
			if self.haloSegments then
				self.haloOutset = 3 + thickness * .35
				local haloWidth = thickness + self.haloOutset
				PositionSegmentBank(self.haloSegments, self.frame, self.startAngle, self.sweepAngle,
					haloWidth, radiusOffset, width, height, self.tapered)
				if self.reserveHaloSegments then
					PositionSegmentBank(self.reserveHaloSegments, self.frame, self.startAngle, self.sweepAngle,
						haloWidth, radiusOffset, width, height, self.tapered)
				end
			end
		end
		self:UpdateSpark()
	end
	function arc:SetProgress(fraction)
		self.progress = Clamp(fraction, 0, 1)
		if self.mode == 'statusbar-radial' then
			-- Native progress is relative to the configured start and end offsets.
			if self.halo then self.halo:SetValue(self.progress);self.halo:SetShown(self.progress > 0) end
			self.fill:SetValue(self.progress)
			self.fill:SetShown(self.progress > 0)
		elseif self.mode == 'radial' then
			local ok = pcall(self.fill.SetRadialProgressBarPercent, self.fill, self.progress)
			if not ok then self.fill:Hide() else self.fill:SetShown(self.progress > 0) end
		else
			SetBankProgress(self.fillSegments, self.progress)
			if self.haloSegments then SetBankProgress(self.haloSegments, self.progress) end
		end
		self:UpdateSpark()
	end
	function arc:UpdateNativeReserve()
		-- The native reserve uses the full mask sweep. Convert the shortened
		-- arc fraction to that sweep so the overlay ends at the same angle as the tick.
		local value = self.reserveVisible and self.reserveEndFraction * self.sweepAngle / sweepAngle or 0
		self.reserve:SetValue(value)
		self.reserveRenderFraction = value
		local shown = self.reserveVisible == true and self.frame:IsShown()
		self.reserve:SetShown(shown)
		if self.reserveHalo then
			self.reserveHalo:SetValue(value)
			self.reserveHalo:SetShown(shown)
		end
	end
	function arc:SetRestedReserve(startFraction, endFraction)
		startFraction = Clamp(startFraction, 0, 1)
		endFraction = Clamp(endFraction, 0, 1)
		self.reserveEndFraction = endFraction
		self.reserveVisible = endFraction > startFraction
		if self.reserve then
			self:UpdateNativeReserve()
		elseif self.reserveSegments then
			local count = #self.reserveSegments
			for index, segment in ipairs(self.reserveSegments) do
				local shown = self.reserveVisible and index > startFraction * count and index <= endFraction * count
				segment:SetShown(shown)
				if self.reserveHaloSegments then self.reserveHaloSegments[index]:SetShown(shown) end
			end
		end
		self:UpdateSpark()
	end
	function arc:SetColor(r, g, b, a)
		a = (a or 1) * FOREGROUND_OPACITY
		self.color = {r, g, b, a}
		if self.haloSegments then SetBankColor(self.haloSegments, r, g, b, a * .36) end
		if self.halo then self.halo:SetStatusBarColor(r, g, b, a) end
		if self.mode == 'statusbar-radial' then self.fill:SetStatusBarColor(r, g, b, a)
		elseif self.mode == 'radial' then self.fill:SetVertexColor(r, g, b, a)
		else SetBankColor(self.fillSegments, r, g, b, a) end
		self:UpdateSpark()
	end
	function arc:SetTrackColor(r, g, b, a)
		a = a or TRACK_OPACITY
		self.trackColor = {r, g, b, a}
		if self.mode == 'statusbar-radial' then self.track:SetStatusBarColor(r, g, b, a)
		elseif self.mode == 'radial' then self.track:SetVertexColor(r, g, b, a)
		else SetBankColor(self.trackSegments, r, g, b, a) end
	end
	function arc:Show()
		self.frame:Show()
		if self.mode == 'statusbar-radial' then
			self.track:Show()
			if self.reserve then self:UpdateNativeReserve() end
			self.fill:SetShown((self.progress or 0) > 0)
		elseif self.mode == 'radial' then self.track:Show();self.fill:SetShown((self.progress or 0) > 0) end
		self:UpdateSpark()
	end
	function arc:Hide()
		self.frame:Hide()
		self:UpdateSpark()
	end
	arc:SetProgress(0)
	return arc
end

local function IsReputationTrackingBarShown()
	local statusInfo = StatusTrackingBarInfo
	local bars = statusInfo and statusInfo.BarsEnum
	local reputationIndex = bars and bars.Reputation
	local containers = StatusTrackingBarManager and StatusTrackingBarManager.barContainers
	local function containerShowsReputation(container)
		if not container or container.shownBarIndex == nil then return false end
		if reputationIndex == nil or container.shownBarIndex ~= reputationIndex then return false end
		return not container.IsVisible or container:IsVisible()
	end
	if type(containers) == 'table' then
		for _, container in ipairs(containers) do
			if containerShowsReputation(container) then return true end
		end
	end
	if containerShowsReputation(MainStatusTrackingBarContainer)
		or containerShowsReputation(SecondaryStatusTrackingBarContainer) then
		return true
	end
	local reputationBar = ReputationWatchBar
	if reputationBar then
		if reputationBar.IsVisible then return reputationBar:IsVisible() end
		if reputationBar.IsShown then return reputationBar:IsShown() end
	end
	return false
end

local function GetWatchedFactionData()
	if GetWatchedFactionInfo then
		local name, standing, minimum, maximum, current, factionID = GetWatchedFactionInfo()
		if name then return name, standing, minimum, maximum, current, factionID end
	end
	local reputationAPI = C_Reputation
	if reputationAPI and reputationAPI.GetWatchedFactionData then
		local ok, data = pcall(reputationAPI.GetWatchedFactionData)
		if ok and data and data.name then
			return data.name, data.reaction, data.currentReactionThreshold,
				data.nextReactionThreshold, data.currentStanding, data.factionID
		end
	end
end

function StatusBars:GetReputationState()
	if not IsReputationTrackingBarShown() then return nil end
	local name, standing, minimum, maximum, current, factionID = GetWatchedFactionData()
	minimum, maximum, current = tonumber(minimum), tonumber(maximum), tonumber(current)
	if not name or not standing or not minimum or not maximum or not current or maximum <= minimum then return nil end
	local standingColor = FACTION_BAR_COLORS and FACTION_BAR_COLORS[standing]
	if not standingColor then return nil end
	local range = maximum - minimum
	local color = {
		(standingColor.r or standingColor[1] or 1) * .80 + .14,
		(standingColor.g or standingColor[2] or 1) * .80 + .14,
		(standingColor.b or standingColor[3] or 1) * .80 + .14,
		standingColor.a or standingColor[4] or 1,
	}
	return {
		rangeKey = ('%s:%s:%s:%s'):format(factionID or name, standing, minimum, maximum),
		name = name,
		standing = standing,
		current = current - minimum,
		maximum = range,
		fraction = Clamp((current - minimum) / range, 0, 1),
		color = color,
		trackColor = GetMutedTrackColor(color),
	}
end

local function StandingName(standing)
	local labels = _G['FACTION_STANDING_LABEL' .. tostring(standing)]
	if type(labels) == 'string' then return labels end
	if FACTION_STANDING_LABELS and FACTION_STANDING_LABELS[standing] then return FACTION_STANDING_LABELS[standing] end
	return 'Standing ' .. tostring(standing or '?')
end

function StatusBars:ShowTooltip(kind, owner)
	local state
	if kind == 'xp' then state = self:GetXPState() else state = self:GetReputationState() end
	if not state or not GameTooltip then return end
	GameTooltip:SetOwner(owner, 'ANCHOR_TOP')
	if kind == 'xp' then
		GameTooltip:SetText('Experience')
		GameTooltip:AddLine(LargeNumber(state.current) .. ' / ' .. LargeNumber(state.maximum) .. ' - ' .. state.percent .. '%')
		GameTooltip:AddLine('Remaining: ' .. LargeNumber(math.max(0, state.maximum - state.current)))
		if state.restedXP > 0 then
			local restedPercent = math.floor(state.restedXP / state.maximum * 100 + 0.5)
			GameTooltip:AddLine('Rested XP: ' .. LargeNumber(state.restedXP) .. ' (' .. restedPercent .. '% of level)')
		end
	else
		GameTooltip:SetText(state.name)
		GameTooltip:AddLine(StandingName(state.standing))
		GameTooltip:AddLine(LargeNumber(state.current) .. ' / ' .. LargeNumber(state.maximum))
	end
	GameTooltip:Show()
end

local watchedHosts = setmetatable({}, {__mode = 'k'})
local function WatchHost(host)
	if not host then return end
	local watchTarget = host
	if host.IsObjectType and not host:IsObjectType('Frame') then
		watchTarget = host.GetParent and host:GetParent()
	end
	if not watchTarget or watchedHosts[watchTarget] then return end
	watchedHosts[watchTarget] = true
	if watchTarget.HookScript then
		for _, script in ipairs({'OnSizeChanged', 'OnShow', 'OnHide'}) do
			watchTarget:HookScript(script, function()
				if StatusBars.settings and StatusBars.settings.enabled then StatusBars:Refresh() end
			end)
		end
	end
end

local function GetHostFrameLevel(host)
	local frameLevel = host and host.GetFrameLevel and host:GetFrameLevel()
	if type(frameLevel) == 'number' then return frameLevel end
	local parent = host and host.GetParent and host:GetParent()
	frameLevel = parent and parent.GetFrameLevel and parent:GetFrameLevel()
	return type(frameLevel) == 'number' and frameLevel or 1
end

local function CreateLayoutFrame(host, strata)
	WatchHost(host)
	-- Parenting to the minimap lets its alpha (including Edit Mode fade and
	-- combat visibility changes inherited from MinimapCluster) apply naturally.
	local frame = CreateFrame('Frame', nil, host or UIParent)
	frame:EnableMouse(false)
	frame:SetFrameStrata(NormalizeStrata(strata))
	frame:SetSize(host and host:GetWidth() or 0, host and host:GetHeight() or 0)
	if host then
		frame:SetFrameLevel(math.max(1, GetHostFrameLevel(host) - 2))
		frame:SetPoint('CENTER', host, 'CENTER', 0, 0)
	end
	return frame
end

local function CreateArcHitRegions(layout, count, kind)
	local hits = {}
	for index = 1, count do
		local hit = CreateFrame('Button', nil, layout.frame)
		hit:SetFrameStrata(GetInteractionStrata(layout.host))
		hit:SetFrameLevel(GetHostFrameLevel(layout.host) + 1)
		hit:SetSize(8, 8)
		hit:EnableMouse(true)
		if hit.SetMouseClickEnabled then hit:SetMouseClickEnabled(false) end
		hit.kind = kind
		hit:SetScript('OnEnter', function(button) StatusBars:ShowTooltip(button.kind, button) end)
		hit:SetScript('OnLeave', function(button)
			if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
		end)
		hit:SetScript('OnHide', hit:GetScript('OnLeave'))
		local fraction = (index - 0.5) / count
		hit.fraction = fraction
		hits[index] = hit
	end
	return hits
end

local watchedControls = setmetatable({}, {__mode = 'k'})
local function GetMinimapControlBounds(host)
	local cluster = MinimapCluster
	local backdrop = MinimapBackdrop
	local bounds, seen = {}, {}
	local function Add(control)
		if not (control and control.GetRect and control.IsVisible and control.GetEffectiveScale) or seen[control] then return end
		seen[control] = true
		if not watchedControls[control] and control.HookScript then
			watchedControls[control] = true
			local function RefreshControls() StatusBars:QueueRefresh() end
			control:HookScript('OnShow', RefreshControls)
			control:HookScript('OnHide', RefreshControls)
			control:HookScript('OnSizeChanged', RefreshControls)
		end
		if not control:IsVisible() then return end
		local left, bottom, width, height = control:GetRect()
		if not left or not bottom or not width or not height then return end
		local scale = control:GetEffectiveScale()
		bounds[#bounds + 1] = {left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale}
	end
	Add(QueueStatusButton)
	Add(MiniMapLFGFrame)
	Add(host.ZoomIn or MinimapZoomIn)
	Add(host.ZoomOut or MinimapZoomOut)
	-- The native zoom buttons appear on hover, so reserve their activation area too.
	Add(host.ZoomHitArea)
	Add(cluster and cluster.DielFrame)
	Add(cluster and cluster.ZoneTextButton)
	Add(cluster and cluster.Tracking and cluster.Tracking.Button)
	Add(cluster and cluster.InstanceDifficulty)
	Add(GameTimeFrame)
	Add(ExpansionLandingPageMinimapButton)
	Add(backdrop and backdrop.ExternalEventURLButton)
	return bounds
end

local function PlaceArcHitRegions(layout, hits, host, arc, exclusions)
	local thickness = arc.thickness
	local radius = arc.inner + thickness / 2
	local width, height = math.max(8, radius * math.abs(arc.sweepAngle) / #hits + 2), math.max(8, thickness + 4)
	local centerX, centerY = layout.frame:GetCenter()
	local scale = layout.frame.GetEffectiveScale and layout.frame:GetEffectiveScale() or 1
	for _, hit in ipairs(hits) do
		hit:ClearAllPoints()
		hit:SetFrameStrata(GetInteractionStrata(host))
		hit:SetFrameLevel(GetHostFrameLevel(host) + 1)
		local angle = arc.startAngle + arc.sweepAngle * hit.fraction
		local x, y = math.sin(angle) * radius, math.cos(angle) * radius
		hit:SetSize(width, height)
		hit:SetPoint('CENTER', layout.frame, 'CENTER', x, y)
		local blocked = false
		if centerX and centerY then
			local left, right = (centerX + x - width / 2) * scale, (centerX + x + width / 2) * scale
			local bottom, top = (centerY + y - height / 2) * scale, (centerY + y + height / 2) * scale
			for _, rect in ipairs(exclusions) do
				if left < rect[3] and right > rect[1] and bottom < rect[4] and top > rect[2] then
					blocked = true
					break
				end
			end
		end
		hit:SetShown(not blocked)
	end
end

function StatusBars:CreateMinimapLayout(style)
	local layout = {host = Minimap, style = style or 'satin'}
	layout.frame = CreateLayoutFrame(Minimap, (self.settings or defaults).strata)
	if layout.style == 'satin' then
		layout.xpArc = Satin.CreateArc(layout.frame, 'xp', 'Left', ConfigureNativeRadialStatusBar, PositionNativeStatusBar)
		layout.repArc = Satin.CreateArc(layout.frame, 'rep', 'Right', ConfigureNativeRadialStatusBar, PositionNativeStatusBar)
		layout.arcs = {layout.xpArc, layout.repArc}
	else
		layout.xpArc = self:CreateArc(layout.frame, 'xp', math.pi, math.pi, true, 'left', layout.style == 'classic')
		layout.repArc = self:CreateArc(layout.frame, 'rep', math.pi, -math.pi, true, 'right', layout.style == 'classic')
	end
	layout.xpHits = CreateArcHitRegions(layout, 48, 'xp')
	layout.repHits = CreateArcHitRegions(layout, 48, 'rep')
	self.minimapLayout = layout
	self.minimapLayouts = self.minimapLayouts or {}
	self.minimapLayouts[layout.style] = layout
	return layout
end

local function PositionLayout(layout, host, settings)
	if not layout or not layout.frame then return false end
	if not host or not host.IsVisible or not host:IsVisible() then
		layout.frame:Hide()
		layout.xpArc:Hide()
		layout.repArc:Hide()
		if layout.style == 'satin' then
			Satin.SyncAnimation(layout, false)
		end
		return false
	end
	WatchHost(host)
	layout.host = host
	layout.frame:ClearAllPoints()
	layout.frame:SetFrameStrata(NormalizeStrata(settings.strata))
	layout.frame:SetFrameLevel(math.max(1, GetHostFrameLevel(host) - 2))
	layout.frame:SetPoint('CENTER', host, 'CENTER', 0, 0)
	-- The layout frame is a child of the host, so it already inherits its scale.
	layout.frame:SetScale(1)
	layout.frame:SetSize(host:GetWidth(), host:GetHeight())
	layout.frame:Show()
	return true
end

local MINIMAP_COORDS_DEFAULT_DROP = 4

local function GetMinimapCoordsDrop(style, arc)
	local change = 0
	if style == 'satin' then
		local defaultOuter = Satin.GetOuterRadius(arc.inner, DEFAULT_RING_THICKNESS)
		change = arc.outer - defaultOuter
	elseif arc.mode == 'statusbar-radial' then
		-- Classic's mask tapers to a much narrower band at six o'clock.
		local _, _, steps = GetTaperTexture(arc.thickness)
		local _, _, defaultSteps = GetTaperTexture(DEFAULT_RING_THICKNESS)
		change = (math.max(1.4, steps * .48) - math.max(1.4, defaultSteps * .48)) * arc.inner / REFERENCE_INNER_RADIUS
	end
	return math.max(0, MINIMAP_COORDS_DEFAULT_DROP + change)
end

local function ReadCoordsAnchors(frame)
	local anchors = {}
	for index = 1, frame:GetNumPoints() do
		local point, relative, relativePoint, x, y = frame:GetPoint(index)
		anchors[index] = {point, relative, relativePoint, x or 0, y or 0}
	end
	return anchors
end

function StatusBars:UpdateMinimapCoords(drop)
	local container = MinimapCluster and MinimapCluster.MinimapContainer
	local coords = container and container.PlayerCoords
	local saved = self.minimapCoordsOffset
	if drop and coords and coords.GetEffectiveScale and Minimap and Minimap.GetEffectiveScale then
		drop = drop * Minimap:GetEffectiveScale() / coords:GetEffectiveScale()
	end
	-- When thickness changes, compute from the original anchors instead of shifting again.
	if saved and drop and coords == saved.frame and drop == saved.drop then return end
	local function stillOffset(record)
		if record.frame:GetNumPoints() ~= #record.applied then return false end
		for index, anchor in ipairs(record.applied) do
			local point, relative, relativePoint, x, y = record.frame:GetPoint(index)
			if point ~= anchor[1] or relative ~= anchor[2] or relativePoint ~= anchor[3]
				or math.abs((x or 0) - anchor[4]) > .01 or math.abs((y or 0) - anchor[5]) > .01 then return false end
		end
		return true
	end
	local points
	if saved then
		if stillOffset(saved) then
			if drop and coords == saved.frame then
				points = saved.points
			else
				saved.frame:ClearAllPoints()
				for _, anchor in ipairs(saved.points) do saved.frame:SetPoint(unpack(anchor, 1, 5)) end
			end
		end
		self.minimapCoordsOffset = nil
	end
	if not drop or not coords or coords:GetNumPoints() == 0 then return end
	points = points or ReadCoordsAnchors(coords)
	coords:ClearAllPoints()
	for _, anchor in ipairs(points) do
		coords:SetPoint(anchor[1], anchor[2], anchor[3], anchor[4], anchor[5] - drop)
	end
	self.minimapCoordsOffset = {frame = coords, points = points, applied = ReadCoordsAnchors(coords), drop = drop}
end

function StatusBars:Refresh()
	local settings = self.settings or defaults
	self:UpdateDayCycleStyle()
	local host = Minimap
	local enabled = settings.enabled and settings.radialEnabled
	local layout = self.minimapLayout
	local xpState, repState
	if enabled and host and host:IsVisible() then
		xpState, repState = self:GetXPState(), self:GetReputationState()
	end
	local active = xpState ~= nil or repState ~= nil
	self:UpdateNativeBarVisibility()
	if not active then
		self:UpdateMinimapCoords()
		if layout then PositionLayout(layout, nil, settings) end
		return
	end
	-- Modern Satin is the only supported minimap status-bar style.
	local style = 'satin'
	local previousStyle = layout and layout.style
	if layout and layout.style ~= style then
		PositionLayout(layout, nil, settings)
		layout = nil
	end
	layout = layout or (self.minimapLayouts and self.minimapLayouts[style]) or self:CreateMinimapLayout(style)
	if style == 'satin' and previousStyle and previousStyle ~= 'satin' then
		Satin.ResetProgress(layout)
	end
	self.minimapLayout = layout
	if not PositionLayout(layout, host, settings) then return end
	local exclusions = GetMinimapControlBounds(host)
	local now, animating = style == 'satin' and GetTime(), false
	local width, height = host:GetWidth(), host:GetHeight()
	local thickness = NormalizeThickness(settings.thickness)
	local radiusOffset = MINIMAP_EDGE_OFFSET * math.min(width, height) / REFERENCE_MINIMAP_DIAMETER
	local function updateArc(arc, state, hits)
		if not state then
			arc:Hide()
			for _, hit in ipairs(hits) do hit:Hide() end
			return
		end
		arc.showEndpoints = settings.showEndpoints ~= false
		arc:SetGeometry(width, height, thickness, radiusOffset)
		if style == 'satin' then
			animating = arc:SetState(state, settings, now, DEFAULT_TRACK_COLOR, RESTED_RESERVE_COLOR) or animating
		else
			arc:SetProgress(state.fraction)
			if arc.kind == 'xp' then arc:SetRestedReserve(state.fraction, state.restedEndProgress or state.fraction) end
			arc:SetTrackColor(unpack(state.trackColor or DEFAULT_TRACK_COLOR))
			arc:SetColor(unpack(state.color))
			arc:Show()
		end
		if state == EMPTY_REPUTATION_TRACK then
			for _, hit in ipairs(hits) do hit:Hide() end
		else
			PlaceArcHitRegions(layout, hits, host, arc, exclusions)
		end
	end
	updateArc(layout.xpArc, xpState, layout.xpHits)
	updateArc(layout.repArc, repState or EMPTY_REPUTATION_TRACK, layout.repHits)
	self:UpdateMinimapCoords(GetMinimapCoordsDrop(style, xpState and layout.xpArc or layout.repArc))
	if style == 'satin' then
		Satin.SyncAnimation(layout, animating)
	end
end

local function SetDayCycleIcon(self, atlas)
	local icon = self.dayCycleIcon
	if not icon then return end
	if atlas ~= DAY_CYCLE_DAY_ATLAS and atlas ~= DAY_CYCLE_NIGHT_ATLAS then
		atlas = DAY_CYCLE_DAY_ATLAS
	end
	icon:SetAtlas(atlas)
	icon:SetTexCoord(DAY_CYCLE_ICON_CROP, 1 - DAY_CYCLE_ICON_CROP,
		DAY_CYCLE_ICON_CROP, 1 - DAY_CYCLE_ICON_CROP)
	self.dayCyclePhase = atlas == DAY_CYCLE_NIGHT_ATLAS and 'Night' or 'Day'
end

local function WatchDayCycleAnchorFrames(self, frame, root)
	if not hooksecurefunc then return end
	self.dayCycleAnchorFrames = self.dayCycleAnchorFrames or setmetatable({}, {__mode = 'k'})
	while frame do
		if not self.dayCycleAnchorFrames[frame] then
			self.dayCycleAnchorFrames[frame] = true
			local function queuePositionRefresh() self:QueueRefresh() end
			if type(frame.SetPoint) == 'function' then
				pcall(hooksecurefunc, frame, 'SetPoint', queuePositionRefresh)
			end
			if type(frame.SetAllPoints) == 'function' then
				pcall(hooksecurefunc, frame, 'SetAllPoints', queuePositionRefresh)
			end
		end
		if frame == root or not frame.GetParent then break end
		frame = frame:GetParent()
	end
end

local function WatchDayCycleHeaderLayout(self, cluster)
	if self.dayCycleHeaderLayoutHooked or not hooksecurefunc then return end
	local refresh = function() self:QueueRefresh() end
	if type(cluster.SetHeaderUnderneath) == 'function' then
		local ok = pcall(hooksecurefunc, cluster, 'SetHeaderUnderneath', refresh)
		if ok then self.dayCycleHeaderLayoutHooked = true end
	elseif EditModeManagerFrame and type(EditModeManagerFrame.OnSystemSettingChange) == 'function' then
		local ok = pcall(hooksecurefunc, EditModeManagerFrame, 'OnSystemSettingChange', function(_, systemFrame)
			if systemFrame == cluster then refresh() end
		end)
		if ok then self.dayCycleHeaderLayoutHooked = true end
	end
end

local function WatchDayCycleTextures(self, frame, visited)
	if not frame or frame == self.dayCycleButton or visited[frame] then return end
	visited[frame] = true
	if frame.GetRegions then
		for _, region in ipairs({frame:GetRegions()}) do
			if region.GetObjectType and region:GetObjectType() == 'Texture' then
				local atlas = region.GetAtlas and region:GetAtlas()
				if atlas == DAY_CYCLE_DAY_ATLAS or atlas == DAY_CYCLE_NIGHT_ATLAS then
					SetDayCycleIcon(self, atlas)
					self.dayCycleWatchedTextures = self.dayCycleWatchedTextures or setmetatable({}, {__mode = 'k'})
					if not self.dayCycleWatchedTextures[region] and hooksecurefunc and region.SetAtlas then
						self.dayCycleWatchedTextures[region] = true
						hooksecurefunc(region, 'SetAtlas', function(_, updatedAtlas)
							if updatedAtlas == DAY_CYCLE_DAY_ATLAS or updatedAtlas == DAY_CYCLE_NIGHT_ATLAS then
								SetDayCycleIcon(self, updatedAtlas)
							end
						end)
					end
				end
			end
		end
	end
	if frame.GetChildren then
		for _, child in ipairs({frame:GetChildren()}) do
			WatchDayCycleTextures(self, child, visited)
		end
	end
end

function StatusBars:UpdateDayCycleStyle()
	local cluster = MinimapCluster
	local indicator = cluster and cluster.DielFrame
	if not indicator then return end
	local compact = self.settings and self.settings.enabled == true
		and self.settings.dayCycleStyle == 'compact'
	if compact then
		if not self.dayCycleOriginal then
			self.dayCycleOriginal = {
				alpha = indicator:GetAlpha(),
				mouseEnabled = indicator.IsMouseEnabled and indicator:IsMouseEnabled(),
				shown = indicator:IsShown(),
			}
		end
		local button = self.dayCycleButton
		if not button then
			button = CreateFrame('Button', 'zTweaksMinimapDayCycleButton', cluster)
			button:SetSize(DAY_CYCLE_BUTTON_WIDTH, DAY_CYCLE_BUTTON_HEIGHT)
			button:SetFrameStrata(indicator:GetFrameStrata())
			button:SetFrameLevel(math.max(1, indicator:GetFrameLevel() - 1))
			local border = button:CreateTexture(nil, 'ARTWORK')
			border:SetAllPoints(button)
			border:SetTexture(DAY_CYCLE_BORDER_TEXTURE)
			self.dayCycleBorder = border
			local icon = button:CreateTexture(nil, 'BACKGROUND')
			icon:SetSize(DAY_CYCLE_ICON_SIZE, DAY_CYCLE_ICON_SIZE)
			icon:SetPoint('CENTER', 0, 0)
			self.dayCycleIcon = icon
			SetDayCycleIcon(self, DAY_CYCLE_DAY_ATLAS)
			button:SetScript('OnEnter', function(frame)
				GameTooltip:SetOwner(frame, 'ANCHOR_BOTTOMRIGHT')
				GameTooltip:SetText(self.dayCyclePhase or 'Day/Night Cycle')
				GameTooltip:Show()
			end)
			button:SetScript('OnLeave', GameTooltip_Hide)
			self.dayCycleButton = button
		end
		local trackingButton = cluster.Tracking and cluster.Tracking.Button
		if trackingButton then
			WatchDayCycleHeaderLayout(self, cluster)
			WatchDayCycleAnchorFrames(self, trackingButton, cluster)
			local trackingX, trackingY = trackingButton:GetCenter()
			local minimapX, minimapY
			if Minimap then minimapX, minimapY = Minimap:GetCenter() end
			local headerUnderneath = trackingY and minimapY and trackingY < minimapY or false
			if self.dayCycleHeaderUnderneath ~= headerUnderneath
				or self.dayCycleTrackingButton ~= trackingButton then
				button:ClearAllPoints()
				if headerUnderneath then
					button:SetPoint('BOTTOM', trackingButton, 'TOP', 0, -1)
				else
					button:SetPoint('TOP', trackingButton, 'BOTTOM', 0, 2)
				end
				self.dayCycleHeaderUnderneath = headerUnderneath
				self.dayCycleTrackingButton = trackingButton
			end
		elseif not self.dayCycleTrackingButton then
			button:ClearAllPoints()
			button:SetPoint('TOP', Minimap, 'TOP', 0, -4)
		end
		button:SetShown(self.dayCycleOriginal.shown)
		if not self.dayCycleTexturesScanned then
			WatchDayCycleTextures(self, cluster, {})
			self.dayCycleTexturesScanned = true
		end
		if indicator:GetAlpha() ~= 0 then indicator:SetAlpha(0) end
		if indicator.IsMouseEnabled and indicator:IsMouseEnabled() and indicator.EnableMouse then
			indicator:EnableMouse(false)
		end
	elseif self.dayCycleOriginal then
		indicator:SetAlpha(self.dayCycleOriginal.alpha)
		if self.dayCycleOriginal.mouseEnabled ~= nil and indicator.EnableMouse then
			indicator:EnableMouse(self.dayCycleOriginal.mouseEnabled)
		end
		if self.dayCycleOriginal.shown then indicator:Show() else indicator:Hide() end
		self.dayCycleOriginal = nil
		if self.dayCycleButton then self.dayCycleButton:Hide() end
	elseif self.dayCycleButton then
		self.dayCycleButton:Hide()
	end
end

function StatusBars:QueueRefresh()
	if not (self.settings and self.settings.enabled) then return end
	if self.refreshQueued then return end
	self.refreshQueued = true
	local function refresh()
		self.refreshQueued = false
		self:Refresh()
	end
	if C_Timer and C_Timer.After then C_Timer.After(0, refresh) else refresh() end
end

function StatusBars:Start()
	if not self.events then return end
	WatchHost(Minimap)
	WatchHost(ReputationWatchBar)
	WatchHost(SecondaryStatusTrackingBarContainer)
	for _, eventName in ipairs(self.eventNames or {}) do
		pcall(self.events.RegisterEvent, self.events, eventName)
	end
	self:Refresh()
end

function StatusBars:Stop()
	if self.events then self.events:UnregisterAllEvents() end
	self:Refresh()
end

function StatusBars:OnSettingsChanged(setting)
	self.settings = ns:GetSettings('statusBars')
	if setting == 'thickness' then self.settings.thickness = NormalizeThickness(self.settings.thickness) end
	self:UpdateDayCycleStyle()
	if setting == 'enabled' then
		if self.settings.enabled then self:Start() else self:Stop() end
	elseif self.settings.enabled then
		self:Refresh()
	else
		self:UpdateNativeBarVisibility()
	end
	if (setting == 'enabled' or setting == 'radialEnabled') and ns.RefreshMinimapStatusBarOptions then
		ns.RefreshMinimapStatusBarOptions(setting)
	end
end

local function SetNativeTrackingContainerHidden(self, container, hidden)
	if not container or type(container.SetAlpha) ~= 'function' then return end
	self.nativeTrackingAlphas = self.nativeTrackingAlphas or {}
	if hidden then
		if self.nativeTrackingAlphas[container] == nil then
			self.nativeTrackingAlphas[container] = container.GetAlpha and container:GetAlpha() or 1
		end
		container:SetAlpha(0)
	elseif self.nativeTrackingAlphas[container] ~= nil then
		container:SetAlpha(self.nativeTrackingAlphas[container])
		self.nativeTrackingAlphas[container] = nil
	end
end

local function SetNativeTrackingMouseHidden(self, container, hidden)
	if not container then return end
	self.nativeTrackingMouseStates = self.nativeTrackingMouseStates or {}
	local states = self.nativeTrackingMouseStates[container]
	if hidden and not states then
		states = {}
		self.nativeTrackingMouseStates[container] = states
	elseif not hidden and not states then
		return
	end

	local function update(frame)
		if not frame then return end
		if type(frame.EnableMouse) == 'function' then
			local original = states[frame]
			if hidden then
				if original == nil and type(frame.IsMouseEnabled) == 'function' then
					local ok, enabled = pcall(function()
						return frame:IsMouseEnabled() == true
					end)
					if ok then
						original = enabled
						states[frame] = original
					end
				end
				if original ~= nil then pcall(frame.EnableMouse, frame, false) end
			elseif original ~= nil then
				pcall(frame.EnableMouse, frame, original)
				states[frame] = nil
			end
		end

		if type(frame.GetChildren) == 'function' then
			local ok, children = pcall(function() return {frame:GetChildren()} end)
			if ok then
				for index = 1, #children do update(children[index]) end
			end
		end
	end

	update(container)
	if not hidden then self.nativeTrackingMouseStates[container] = nil end
end

local function SetNativeTrackingMoverHidden(self, container, hidden)
	local selection = container and container.Selection
	if not (selection and selection.HookScript and selection.IsShown and selection.Hide and selection.Show) then return end
	self.nativeTrackingMovers = self.nativeTrackingMovers or {}
	local mover = self.nativeTrackingMovers[selection]
	if hidden then
		if not mover then
			mover = {}
			self.nativeTrackingMovers[selection] = mover
			selection:HookScript('OnShow', function(frame)
				if mover.hidden then
					mover.wasShown = true
					frame:Hide()
				end
			end)
		end
		mover.hidden = true
		if selection:IsShown() then
			mover.wasShown = true
			selection:Hide()
		end
	elseif mover and mover.hidden then
		mover.hidden = false
		local manager = EditModeManagerFrame
		if mover.wasShown and manager and manager:IsShown()
			and (container.isHighlighted ~= false or container.isSelected) then
			selection:Show()
		end
		mover.wasShown = nil
	end
end

function StatusBars:UpdateNativeBarVisibility()
	local settings = self.settings or defaults
	local hidden = settings.enabled == true and settings.radialEnabled == true and settings.hideNativeBars == true
	SetNativeTrackingContainerHidden(self, MainStatusTrackingBarContainer, hidden)
	SetNativeTrackingContainerHidden(self, SecondaryStatusTrackingBarContainer, hidden)
	SetNativeTrackingMouseHidden(self, MainStatusTrackingBarContainer, hidden)
	SetNativeTrackingMouseHidden(self, SecondaryStatusTrackingBarContainer, hidden)
	SetNativeTrackingMoverHidden(self, MainStatusTrackingBarContainer, hidden)
	SetNativeTrackingMoverHidden(self, SecondaryStatusTrackingBarContainer, hidden)
end

-- Report actual draw bounds in minimap units so two clients can be compared.
function StatusBars:PrintRingGeometry()
	local layout = self.minimapLayout
	if not layout or not layout.frame:IsVisible() then
		print('zTweaks: No visible minimap ring.')
		return
	end
	local arc = layout.xpArc.frame:IsVisible() and layout.xpArc or layout.repArc
	local host = layout.host
	local x, y = host:GetCenter()
	local function report(label, region)
		if not region then return end
		local rx, ry = region:GetCenter()
		if not rx or not ry then return end
		local owner = region.GetEffectiveScale and region or region:GetParent()
		local scale = owner:GetEffectiveScale() / host:GetEffectiveScale()
		print(('%s: %.1fx%.1f, center offset %.1f, %.1f'):format(label,
			region:GetWidth() * scale, region:GetHeight() * scale, rx * scale - x, ry * scale - y))
	end
	print(('zTweaks %s / %s: inner radius %.1f, thickness %.1f'):format(
		layout.style, layout.frame:GetFrameStrata(), arc.inner, arc.thickness))
	report('Ring frame', arc.frame)
	report('Fill frame', arc.fill)
	if arc.fill and arc.fill.GetStatusBarTexture then report('Fill texture', arc.fill:GetStatusBarTexture()) end
	report('Compass', MinimapCompassTexture)
	if MinimapCompassTexture then
		print('Compass art:', MinimapCompassTexture:GetAtlas() or MinimapCompassTexture:GetTexture())
	end
end

function StatusBars:Initialize()
	self.settings = ns:GetSettings('statusBars')
	-- Migrate saved Classic Glow and Borderless preferences to the supported renderer.
	self.settings.style = 'satin'
	self.settings.thickness = NormalizeThickness(self.settings.thickness)
	-- Old portrait preferences now fall back to the minimap.
	self.settings.layout, self.settings.playerFrameStat = nil, nil
	self.settings.radiusOffset = nil
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback('Minimap.OnScaleUpdated', function() self:QueueRefresh() end, self)
	end
	if not self.nativeTrackingBarHooked and StatusTrackingBarManager
		and type(StatusTrackingBarManager.UpdateBarsShown) == 'function' and hooksecurefunc then
		local hooked = pcall(hooksecurefunc, StatusTrackingBarManager, 'UpdateBarsShown', function()
			if self.settings and self.settings.enabled then self:UpdateNativeBarVisibility() end
		end)
		self.nativeTrackingBarHooked = hooked
	end
	self.events = CreateFrame('Frame')
	self.eventNames = {
		'PLAYER_XP_UPDATE', 'PLAYER_LEVEL_UP', 'UPDATE_EXHAUSTION', 'PLAYER_UPDATE_RESTING',
		'UPDATE_FACTION', 'PLAYER_FACTION_UPDATE', 'PLAYER_ENTERING_WORLD',
		'DISPLAY_SIZE_CHANGED', 'UI_SCALE_CHANGED', 'EDIT_MODE_LAYOUTS_UPDATED',
	}
	self.events:SetScript('OnEvent', function() self:QueueRefresh() end)
	if self.settings.enabled then self:Start() else self:Stop() end
	return true
end
