local _, ns = ...

local ComboPlates = {}

local DEFAULT_MAX_POINTS = 5
local TEST_POINT_INTERVAL = 1
local DEPLETION_DURATION = .22
local ICON_REVEAL_DURATION = .08
local POINT_SIZE = 22
local POINT_CONTENT_SIZE = 16
local NUMERIC_VALUE_TEXTURE_SCALE = 1.75
local NUMERIC_VALUE_TEXTURE_HEIGHT = 17 * NUMERIC_VALUE_TEXTURE_SCALE
local NUMERIC_VALUE_TEXTURE_WIDTH = NUMERIC_VALUE_TEXTURE_HEIGHT * 71 / 79
local POINT_GAP = 2
local ACTIVE_BACKGROUND_ATLAS = 'uf-roguecp-bg'
local EMPTY_BACKGROUND_ATLAS = 'uf-roguecp-bg-dis'
local NUMERAL_ATLAS_PREFIX = 'services-number-'
local VALID_ANCHORS = {
	TOPLEFT = true, TOP = true, TOPRIGHT = true,
	LEFT = true, CENTER = true, RIGHT = true,
	BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local CLASS_ART = {
	ROGUE = {
		icon = 'uf-roguecp-icon-red',
		slash = 'uf-roguecp-slash-red',
		slashSize = 43,
		slashRows = 3,
		slashColumns = 6,
		slashFrames = 17,
		slashDuration = .57,
	},
	ROGUE_BLUE = {
		icon = 'UF-RogueCP-Icon-Blue',
		slash = 'UF-RogueCP-Slash-Blue',
		slashSize = 43,
		slashRows = 3,
		slashColumns = 6,
		slashFrames = 17,
		slashDuration = .57,
	},
	DRUID = {
		icon = 'UF-DruidCP-Icon',
		slash = 'UF-DruidCP-Slash',
		deplete = 'UF-DruidCP-Deplete',
		revealStartFrame = 12,
		slashWidth = 26,
		slashHeight = 41,
		slashX = 1,
		slashY = 3,
		slashRows = 3,
		slashColumns = 8,
		slashFrames = 24,
		slashDuration = 1,
	},
}

local PRESETS = {
	topCenter = {
		scale = .8,
		point = 'BOTTOM', relativePoint = 'TOP', x = 0, y = -2,
		anchor = 'health',
	},
	topLeft = {
		scale = .8,
		point = 'BOTTOMLEFT', relativePoint = 'TOPLEFT', x = 0, y = -2,
		anchor = 'health',
	},
	topRight = {
		scale = .8,
		point = 'BOTTOMRIGHT', relativePoint = 'TOPRIGHT', x = 0, y = -2,
		anchor = 'health',
	},
	belowCastbar = {
		scale = 1,
		point = 'TOP', relativePoint = 'BOTTOM', x = 0, y = -4,
		anchor = 'castbar',
	},
}

local defaults = {
	enabled = true,
	animate = true,
	testMode = false,
	layout = 'topCenter',
	theme = 'class',
	customAnchor = 'TOP',
	customScale = 1,
	customX = 0,
	customY = 0,
}

ns:RegisterModule('comboPlates', ComboPlates, defaults)

local function PlayerClass()
	if UnitClassBase then return UnitClassBase('player') end
	local _, class = UnitClass('player')
	return class
end

local function ResolveThemeArt(class, theme)
	if theme == 'rogue' then return CLASS_ART.ROGUE end
	if theme == 'rogueBlue' then return CLASS_ART.ROGUE_BLUE end
	if theme == 'druid' then return CLASS_ART.DRUID end
	return CLASS_ART[class]
end

local function IsFrame(value)
	return value ~= nil and type(value.GetPoint) == 'function' and type(value.GetWidth) == 'function'
end

local function SetShown(region, shown)
	if not region then return end
	if region:IsShown() == shown then return end
	if shown then region:Show() else region:Hide() end
end

local function SetAtlas(texture, atlas)
	if not texture or type(texture.SetAtlas) ~= 'function' then return false end
	local ok = pcall(texture.SetAtlas, texture, atlas)
	return ok
end

local function GetComboMaximum()
	local powerType = Enum and Enum.PowerType and Enum.PowerType.ComboPoints
	local maximum = powerType and UnitPowerMax and tonumber(UnitPowerMax('player', powerType))
	if not maximum or maximum < 1 then return DEFAULT_MAX_POINTS end
	return math.max(1, math.floor(maximum))
end

local function GetComboCount()
	local count = tonumber(GetComboPoints and GetComboPoints('player', 'target')) or 0
	return math.max(0, math.floor(count))
end

local function IsDruidComboForm()
	local energyPower = Enum and Enum.PowerType and Enum.PowerType.Energy
	local powerType, powerToken = UnitPowerType('player')
	return (energyPower ~= nil and powerType == energyPower) or powerToken == 'ENERGY'
end

local function GetTargetPlate(unit)
	if not C_NamePlate or type(C_NamePlate.GetNamePlateForUnit) ~= 'function' then return nil end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if ok and plate then return plate end
	return nil
end

function ComboPlates:CreateDisplay()
	if self.container then return end
	local container = CreateFrame('Frame', nil, UIParent)
	container:SetSize(POINT_SIZE, POINT_SIZE)
	container:EnableMouse(false)
	container:Hide()
	self.container = container
	self.points = {}
	self.layoutCache = nil
end

function ComboPlates:EnsureAnimation(point)
	if not self.art or not self.art.slash then return end
	if not point.animation then
		if type(point.CreateAnimationGroup) ~= 'function' then return end
		local group = point:CreateAnimationGroup()
		if not group or type(group.CreateAnimation) ~= 'function' then return end
		local flipBook = group:CreateAnimation('FlipBook')
		if not flipBook or type(flipBook.SetTarget) ~= 'function' then return end
		local reveal = group:CreateAnimation('Alpha')
		point.animation = group
		point.flipBookAnimation = flipBook
		point.revealAnimation = reveal
		group:SetScript('OnFinished', function()
			point.slash:SetAlpha(0)
			point.slash:Hide()
			point.pendingAcquisition = false
			point.icon:SetAlpha(1)
			SetShown(point.icon, point.index <= (self.currentPoints or 0))
		end)
	end

	local flipBook = point.flipBookAnimation
	flipBook:SetTarget(point.slash)
	flipBook:SetOrder(1)
	flipBook:SetDuration(self.art.slashDuration)
	flipBook:SetFlipBookRows(self.art.slashRows)
	flipBook:SetFlipBookColumns(self.art.slashColumns)
	flipBook:SetFlipBookFrames(self.art.slashFrames)
	flipBook:SetFlipBookFrameWidth(0)
	flipBook:SetFlipBookFrameHeight(0)
	local reveal = point.revealAnimation
	if reveal and type(reveal.SetTarget) == 'function' then
		local revealStart = self.art.revealStartFrame
		local startFraction = revealStart and (revealStart - 1) / self.art.slashFrames or .8
		local duration = math.min(ICON_REVEAL_DURATION,
			self.art.slashDuration * (1 - startFraction))
		reveal:SetTarget(point.icon)
		reveal:SetOrder(1)
		reveal:SetFromAlpha(.5)
		reveal:SetToAlpha(1)
		reveal:SetStartDelay(self.art.slashDuration * startFraction)
		reveal:SetDuration(duration)
	end
end

function ComboPlates:EnsureDepletionAnimation(point)
	if point.depletionAnimation or type(point.CreateAnimationGroup) ~= 'function' then
		return point.depletionAnimation ~= nil
	end
	local group = point:CreateAnimationGroup()
	if not group or type(group.CreateAnimation) ~= 'function' then return false end
	local iconFade = group:CreateAnimation('Alpha')
	if not iconFade or type(iconFade.SetTarget) ~= 'function' then return false end
	iconFade:SetTarget(point.icon)
	iconFade:SetOrder(1)
	iconFade:SetFromAlpha(1)
	iconFade:SetToAlpha(0)
	iconFade:SetDuration(DEPLETION_DURATION)
	if point.deplete then
		local effectFade = group:CreateAnimation('Alpha')
		if effectFade and type(effectFade.SetTarget) == 'function' then
			effectFade:SetTarget(point.deplete)
			effectFade:SetOrder(1)
			effectFade:SetFromAlpha(1)
			effectFade:SetToAlpha(0)
			effectFade:SetDuration(DEPLETION_DURATION)
		end
	end
	group:SetScript('OnFinished', function()
		point.pendingDepletion = false
		point.icon:SetAlpha(1)
		if point.deplete then
			point.deplete:SetAlpha(1)
			point.deplete:Hide()
		end
		if self.runtimeActive then self:Refresh(false) end
	end)
	point.depletionAnimation = group
	return true
end

function ComboPlates:EnsurePoint(index)
	self:CreateDisplay()
	local point = self.points[index]
	if point then
		if self.settings.animate then self:EnsureAnimation(point) end
		return point
	end

	point = CreateFrame('Frame', nil, self.container)
	point:SetSize(POINT_SIZE, POINT_SIZE)
	point:EnableMouse(false)
	point.emptyBackground = point:CreateTexture(nil, 'BACKGROUND')
	point.emptyBackground:SetAllPoints(point)
	SetAtlas(point.emptyBackground, EMPTY_BACKGROUND_ATLAS)
	point.activeBackground = point:CreateTexture(nil, 'BACKGROUND', nil, 1)
	point.activeBackground:SetAllPoints(point)
	SetAtlas(point.activeBackground, ACTIVE_BACKGROUND_ATLAS)
	point.icon = point:CreateTexture(nil, 'ARTWORK', nil, 0)
	point.icon:SetSize(POINT_CONTENT_SIZE, POINT_CONTENT_SIZE)
	point.icon:SetPoint('CENTER')
	point.deplete = point:CreateTexture(nil, 'OVERLAY', nil, 2)
	point.deplete:SetSize(15, 15)
	point.deplete:SetPoint('CENTER', point, 'CENTER')
	point.deplete:SetAlpha(0)
	point.deplete:Hide()
	point.slash = point:CreateTexture(nil, 'OVERLAY', nil, 3)
	point.slash:SetAlpha(0)
	point.slash:Hide()
	point.index = index
	point:SetPoint('LEFT', self.container, 'LEFT', (index - 1) * (POINT_SIZE + POINT_GAP), 0)
	point.positioned = true
	self.points[index] = point
	self:ApplyPointArt(point)
	return point
end

function ComboPlates:ApplyPointArt(point)
	SetAtlas(point.icon, self.art.icon)
	if self.art.deplete then SetAtlas(point.deplete, self.art.deplete) end
	point.deplete:SetAlpha(1)
	point.deplete:Hide()
	SetAtlas(point.slash, self.art.slash)
	if self.art.slashWidth then
		point.slash:SetSize(self.art.slashWidth, self.art.slashHeight)
	else
		point.slash:SetSize(self.art.slashSize, self.art.slashSize)
	end
	point.slash:ClearAllPoints()
	point.slash:SetPoint('CENTER', point, 'CENTER', self.art.slashX or 0, self.art.slashY or 0)
	if self.settings.animate then self:EnsureAnimation(point) end
end

function ComboPlates:EnsureNumericOverlay(point)
	if point.numberTexture then return end
	point.numberTexture = point:CreateTexture(nil, 'OVERLAY', nil, 4)
	point.numberTexture:SetSize(NUMERIC_VALUE_TEXTURE_WIDTH, NUMERIC_VALUE_TEXTURE_HEIGHT)
	point.numberTexture:SetPoint('CENTER', point, 'CENTER', 0, 0)
	point.numberText = point:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
	point.numberText:SetDrawLayer('OVERLAY', 4)
	point.numberText:SetPoint('CENTER', point, 'CENTER', 0, 0)
	point.numberText:SetTextColor(1, .84, .2)
	point.numberText:SetShadowColor(0, 0, 0, 1)
	point.numberText:SetShadowOffset(1, -1)
	point.numberText:Hide()
end

function ComboPlates:StopAnimations()
	if not self.points then return end
	for index = 1, #self.points do
		local point = self.points[index]
		if point then
			if point.animation and point.animation:IsPlaying() then point.animation:Stop() end
			if point.depletionAnimation and point.depletionAnimation:IsPlaying() then
				point.depletionAnimation:Stop()
			end
			point.pendingAcquisition = false
			point.pendingDepletion = false
			point.icon:SetAlpha(1)
			point.slash:SetAlpha(0)
			point.slash:Hide()
			if point.deplete then
				point.deplete:SetAlpha(1)
				point.deplete:Hide()
			end
		end
	end
end

function ComboPlates:PlayAcquisition(firstPoint, lastPoint, style)
	if not self.settings.animate then return end
	local first, last = firstPoint, lastPoint
	if style == 'numeric' then
		first, last = 1, 1
	end
	for index = first, last do
		local point = self:EnsurePoint(index)
		if point.animation then
			if point.depletionAnimation and point.depletionAnimation:IsPlaying() then
				point.depletionAnimation:Stop()
			end
			point.pendingDepletion = false
			if point.deplete then
				point.deplete:SetAlpha(1)
				point.deplete:Hide()
			end
			point.pendingAcquisition = true
			point.icon:SetAlpha(.5)
			point.icon:Show()
			point.animation:Stop()
			point.slash:SetAlpha(1)
			point.slash:Show()
			point.animation:Restart()
		end
	end
end

function ComboPlates:PlayDepletion(firstPoint, lastPoint, style)
	if not self.settings.animate then return end
	local first, last = firstPoint, lastPoint
	if style == 'numeric' then first, last = 1, 1 end
	for index = first, last do
		local point = self:EnsurePoint(index)
		if self:EnsureDepletionAnimation(point) then
			if point.animation and point.animation:IsPlaying() then point.animation:Stop() end
			point.pendingAcquisition = false
			point.slash:SetAlpha(0)
			point.slash:Hide()
			point.pendingDepletion = true
			point.icon:SetAlpha(1)
			point.icon:Show()
			if point.deplete and self.art.deplete then
				point.deplete:SetAlpha(1)
				point.deplete:Show()
			elseif point.deplete then
				point.deplete:Hide()
			end
			point.depletionAnimation:Stop()
			point.depletionAnimation:Play()
		end
	end
end

local function GetLayout(settings)
	local style = settings.displayStyle == 'numeric' and 'numeric' or 'individual'
	local preset = PRESETS[settings.layout]
	if preset then
		preset.style = style
		return preset
	end
	if settings.layout ~= 'custom' then
		PRESETS.topCenter.style = style
		return PRESETS.topCenter
	end
	return {
		style = style,
		scale = math.max(.4, math.min(2, tonumber(settings.customScale) or 1)),
		point = VALID_ANCHORS[settings.customAnchor] and settings.customAnchor or 'TOP',
		relativePoint = VALID_ANCHORS[settings.customAnchor] and settings.customAnchor or 'TOP',
		x = tonumber(settings.customX) or 0,
		y = tonumber(settings.customY) or 0,
		anchor = 'health',
	}
end

function ComboPlates:ApplyLayout(healthBar, castBar, maximum)
	local layout = GetLayout(self.settings)
	local relative = layout.anchor == 'castbar' and IsFrame(castBar) and castBar or healthBar
	local signature = table.concat({
		layout.style, tostring(layout.scale), layout.point, layout.relativePoint,
		tostring(layout.x), tostring(layout.y), tostring(maximum),
	}, ':')
	local cache = self.layoutCache
	if not cache or cache.relative ~= relative or cache.signature ~= signature then
		self.container:ClearAllPoints()
		self.container:SetPoint(layout.point, relative, layout.relativePoint, layout.x, layout.y)
		self.container:SetScale(layout.scale)
		if type(relative.GetFrameStrata) == 'function' then
			self.container:SetFrameStrata(relative:GetFrameStrata())
		end
		if type(relative.GetFrameLevel) == 'function' then
			self.container:SetFrameLevel(relative:GetFrameLevel() + 2)
		end
		if layout.style == 'individual' then
			self.container:SetSize(maximum * POINT_SIZE + (maximum - 1) * POINT_GAP, POINT_SIZE)
		else
			self.container:SetSize(POINT_SIZE, POINT_SIZE)
		end
		self.layoutCache = {relative = relative, signature = signature, style = layout.style, maximum = maximum}
	end

	local visiblePoints = layout.style == 'individual' and maximum or 1
	for index = 1, math.max(maximum, #self.points) do
		local point = self.points[index]
		if index <= visiblePoints then
			point = self:EnsurePoint(index)
			if not point.positioned then
				point:ClearAllPoints()
				point:SetPoint('LEFT', self.container, 'LEFT', (index - 1) * (POINT_SIZE + POINT_GAP), 0)
				point.positioned = true
			end
			SetShown(point, true)
			if layout.style == 'numeric' then self:EnsureNumericOverlay(point) end
		elseif point then
			SetShown(point, false)
		end
	end
	return layout
end

function ComboPlates:RenderPoints(layout, count, maximum)
	local visiblePoints = layout.style == 'individual' and maximum or 1
	for index = 1, math.max(maximum, #self.points) do
		local point = self.points[index]
		if index <= visiblePoints then
			point = point or self:EnsurePoint(index)
			local active = index <= count
			SetShown(point.emptyBackground, not active)
			SetShown(point.activeBackground, active)
			-- A routine refresh can run while the acquisition flipbook is playing.
			-- The active point must stay visible at its dimmed alpha until its
			-- animation reveals it fully; pendingDepletion keeps consumed points
			-- visible only for their fade-out.
			SetShown(point.icon, active or point.pendingDepletion)
			if layout.style == 'numeric' and index == 1 then
				if count > 0 and point.numberValue ~= count then
					local ok, result = false, false
					if point.numberTexture.SetAtlas then
						ok, result = pcall(point.numberTexture.SetAtlas, point.numberTexture,
							NUMERAL_ATLAS_PREFIX .. count)
					end
					point.numberAtlasAvailable = ok and result ~= false
					point.numberValue = count
				end
				if count > 0 and point.numberAtlasAvailable then
					point.numberTexture:SetSize(NUMERIC_VALUE_TEXTURE_WIDTH, NUMERIC_VALUE_TEXTURE_HEIGHT)
					SetShown(point.numberTexture, true)
					SetShown(point.numberText, false)
				elseif count > 0 then
					SetShown(point.numberTexture, false)
					point.numberText:SetText(tostring(count))
					SetShown(point.numberText, true)
				else
					SetShown(point.numberTexture, false)
					SetShown(point.numberText, false)
				end
			elseif point.numberTexture then
				SetShown(point.numberTexture, false)
				SetShown(point.numberText, false)
			end
		elseif point then
			SetShown(point, false)
		end
	end
	local showDisplay = layout.style == 'individual' or layout.style == 'numeric'
	if not showDisplay then self:StopAnimations() end
	SetShown(self.container, showDisplay)
end

function ComboPlates:DetachDisplay()
	self:StopAnimations()
	if not self.container then return end
	self.container:Hide()
	self.container:ClearAllPoints()
	self.layoutCache = nil
	self.attachedPlate = nil
	self.attachedUnit = nil
end

function ComboPlates:ResolveTarget(unitHint)
	if not UnitExists('target') or not UnitCanAttack('player', 'target') then return nil end
	local count = GetComboCount()
	local inForm = self.class ~= 'DRUID' or IsDruidComboForm()
	local unit = 'target'
	if unitHint and UnitIsUnit(unitHint, 'target') then unit = unitHint end
	local plate = GetTargetPlate(unit)
	local unitFrame = plate and plate.UnitFrame
	local healthContainer = unitFrame and unitFrame.HealthBarsContainer
	local healthBar = unitFrame and (unitFrame.healthBar or unitFrame.HealthBar or unitFrame.healthbar
		or (healthContainer and healthContainer.healthBar))
	local castBar = unitFrame and (unitFrame.castBar
		or (unitFrame.CastBarsContainer and unitFrame.CastBarsContainer.castBar))
	if not IsFrame(healthBar) then healthBar = nil end
	if not IsFrame(castBar) then castBar = nil end
	if not IsFrame(unitFrame) then unitFrame = nil end
	return count, inForm, plate, unitFrame, healthBar, castBar, unit
end

function ComboPlates:Refresh(animateGains, unitHint, isTestStep, forceTargetChange)
	if not self.runtimeActive then return end
	local count, inForm, plate, unitFrame, healthBar, castBar, unit = self:ResolveTarget(unitHint)
	if count == nil then
		self.currentPlate = nil
		self.currentPoints = 0
		self:DetachDisplay()
		return
	end

	-- UnitGUID may be a secret string during combat in Forever. Nameplate
	-- frames are safe identities for ordinary refreshes; PLAYER_TARGET_CHANGED
	-- explicitly forces a reset in case a recycled plate frame is reused.
	local changedTarget = forceTargetChange == true or plate ~= self.currentPlate
	local previousCount = self.currentPoints or count
	local testMode = self.settings.testMode == true
	local maximum = testMode and DEFAULT_MAX_POINTS or GetComboMaximum()
	if testMode then count = self.testPoints or 0 end
	count = math.min(count, maximum)
	if changedTarget then
		self:StopAnimations()
		previousCount = count
	end
	self.currentPlate = plate
	self.currentPoints = count

	if not inForm or not plate or not unitFrame or not healthBar then
		self:DetachDisplay()
		return
	end

	self:CreateDisplay()
	self.attachedPlate = plate
	self.attachedUnit = unit ~= 'target' and unit or nil
	local layout = self:ApplyLayout(healthBar, castBar, maximum)
	local animateTransition = animateGains and (not testMode or isTestStep)
	if not changedTarget and animateTransition and count < previousCount then
		self:PlayDepletion(count + 1, previousCount, layout.style)
	end
	self:RenderPoints(layout, count, maximum)

	if not changedTarget and animateTransition and count > previousCount then
		self:PlayAcquisition(previousCount + 1, count, layout.style)
	end
end

function ComboPlates:StopTestMode()
	if self.testTicker then
		self.testTicker:Cancel()
		self.testTicker = nil
	end
	self.testPoints = nil
end

function ComboPlates:StartTestMode()
	self:StopTestMode()
	self.testPoints = 0
	if not C_Timer or type(C_Timer.NewTicker) ~= 'function' then return end
	self.testTicker = C_Timer.NewTicker(TEST_POINT_INTERVAL, function()
		if not self.runtimeActive or not self.settings.testMode then return end
		self.testPoints = ((self.testPoints or 0) + 1) % (DEFAULT_MAX_POINTS + 1)
		self:Refresh(true, nil, true)
	end)
end

function ComboPlates:OnNamePlateEvent(event, unit)
	if not self.runtimeActive then return end
	if event == 'NAME_PLATE_UNIT_ADDED' then
		if unit and UnitIsUnit(unit, 'target') then self:Refresh(false, unit) end
		return
	end
	if event ~= 'NAME_PLATE_UNIT_REMOVED' then return end
	local targetPlate = GetTargetPlate('target')
	local isAttachedRemoval = unit and (unit == self.attachedUnit or UnitIsUnit(unit, 'target'))
	if isAttachedRemoval or targetPlate ~= self.attachedPlate then self:Refresh(false) end
end

function ComboPlates:InstallNamePlateHook()
	if self.namePlateHookInstalled then return true end
	local driver = NamePlateDriverFrame
	if not driver or type(driver.HookScript) ~= 'function' then return false end
	local ok = pcall(driver.HookScript, driver, 'OnEvent', function(_, event, unit)
		if event == 'NAME_PLATE_UNIT_ADDED' or event == 'NAME_PLATE_UNIT_REMOVED' then
			self:OnNamePlateEvent(event, unit)
		end
	end)
	self.namePlateHookInstalled = ok
	return ok
end

function ComboPlates:Start()
	if self.runtimeActive or not self.supported or not self.settings.enabled then return end
	self.runtimeActive = true
	local eventFrame = self.eventFrame
	if not eventFrame then
		eventFrame = CreateFrame('Frame')
		self.eventFrame = eventFrame
		eventFrame:SetScript('OnEvent', function(_, event, unit, powerToken)
			if event == 'UNIT_POWER_FREQUENT' then
				if powerToken ~= 'COMBO_POINTS' then return end
				self:Refresh(true)
			elseif event == 'UNIT_MAXPOWER' then
				if powerToken and powerToken ~= 'COMBO_POINTS' then return end
				self:Refresh(false)
			elseif event == 'PLAYER_TARGET_CHANGED' then
				self:Refresh(false, nil, nil, true)
			elseif event == 'UNIT_DISPLAYPOWER' or event == 'UPDATE_SHAPESHIFT_FORM'
				or event == 'PLAYER_ENTERING_WORLD' then
				self:Refresh(false)
			elseif event == 'NAME_PLATE_UNIT_ADDED' or event == 'NAME_PLATE_UNIT_REMOVED' then
				self:OnNamePlateEvent(event, unit)
			end
		end)
	end
	eventFrame:RegisterUnitEvent('UNIT_POWER_FREQUENT', 'player')
	eventFrame:RegisterUnitEvent('UNIT_MAXPOWER', 'player')
	eventFrame:RegisterUnitEvent('UNIT_DISPLAYPOWER', 'player')
	eventFrame:RegisterEvent('PLAYER_ENTERING_WORLD')
	eventFrame:RegisterEvent('PLAYER_TARGET_CHANGED')
	if self.class == 'DRUID' then eventFrame:RegisterEvent('UPDATE_SHAPESHIFT_FORM') end
	if not self:InstallNamePlateHook() then
		eventFrame:RegisterEvent('NAME_PLATE_UNIT_ADDED')
		eventFrame:RegisterEvent('NAME_PLATE_UNIT_REMOVED')
	end
	if self.settings.testMode then self:StartTestMode() end
	self:Refresh(false)
end

function ComboPlates:Stop()
	self:StopTestMode()
	if self.eventFrame and self.runtimeActive then self.eventFrame:UnregisterAllEvents() end
	self.runtimeActive = false
	self.currentPlate = nil
	self.currentPoints = 0
	self:DetachDisplay()
end

function ComboPlates:OnSettingsChanged(setting)
	if not self.supported then return end
	if setting == 'enabled' then
		if self.settings.enabled then self:Start() else self:Stop() end
		return
	end
	if setting == 'theme' then
		self:StopAnimations()
		self.art = ResolveThemeArt(self.class, self.settings.theme)
		if self.points then
			for index = 1, #self.points do
				local point = self.points[index]
				if point then self:ApplyPointArt(point) end
			end
		end
		self.layoutCache = nil
		self:Refresh(false)
		return
	end
	if setting == 'testMode' then
		if self.runtimeActive then
			self:StopAnimations()
			if self.settings.testMode then self:StartTestMode() else self:StopTestMode() end
			self.currentPoints = nil
			self:Refresh(false)
		end
		return
	end
	if setting == 'animate' or setting == 'layout' or setting == 'displayStyle' then
		self:StopAnimations()
	end
	self.layoutCache = nil
	self:Refresh(false)
end

function ComboPlates:Initialize()
	self.settings = ns:GetSettings('comboPlates')
	if self.settings.displayStyle ~= 'numeric' and self.settings.displayStyle ~= 'individual' then
		self.settings.displayStyle = self.settings.customStyle == 'numeric' and 'numeric' or 'individual'
	end
	self.settings.customStyle = nil
	self.class = PlayerClass()
	self.supported = CLASS_ART[self.class] ~= nil
	self.art = ResolveThemeArt(self.class, self.settings.theme)
	if self.supported and self.settings.enabled then self:Start() end
	return true
end
