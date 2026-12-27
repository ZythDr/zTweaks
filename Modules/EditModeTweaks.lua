local _, ns = ...

local EditModeTweaks = {}
local actionBarFrameNames = {
	'MainActionBar', 'MultiBarBottomLeft', 'MultiBarBottomRight', 'MultiBarLeft', 'MultiBarRight',
	'MultiBar5', 'MultiBar6', 'MultiBar7', 'PetActionBar', 'StanceBar', 'PossessActionBar',
	'TotemFrame', 'OverrideActionBar', 'ExtraAbilityContainer', 'ZoneAbilityFrame',
}
local legacyFadeGroups = {
	{setting = 'fadeActionBars', opacitySetting = 'fadeActionBarsOpacity', frameNames = actionBarFrameNames},
	{setting = 'fadeMicroMenu', opacitySetting = 'fadeMicroMenuOpacity', frameNames = {'MicroMenu', 'MicroMenuContainer'}},
	{setting = 'fadeBagBar', opacitySetting = 'fadeBagBarOpacity', frameNames = {'BagsBar'}},
}
local DEFAULT_FADE_OPACITY = 0.30
local DEFAULT_SHOW_IN_COMBAT = true
local DEFAULT_FADE_FRAME_OPTIONS = {
	enabled = false,
	opacity = DEFAULT_FADE_OPACITY,
	showInCombat = DEFAULT_SHOW_IN_COMBAT,
	clickThrough = false,
}
local FADE_TOOLTIP_NAMES = {'GameTooltip', 'SettingsTooltip'}
local FPS_HANDLE_WIDTH = 74
local FPS_HANDLE_VERTICAL_PADDING = 8
local fpsFrameWidth = FramerateFrame and FramerateFrame.GetWidth and FramerateFrame:GetWidth() or 100
local fpsFrameHeight = FramerateFrame and FramerateFrame.GetHeight and FramerateFrame:GetHeight() or 20
local defaults = {
	enabled = true,
	fpsInEditMode = true,
	snapFPSHandle = true,
	fpsHandleScale = 1,
	fpsHandleWidth = FPS_HANDLE_WIDTH,
	fpsHandleHeight = math.max(fpsFrameHeight, 1) + FPS_HANDLE_VERTICAL_PADDING,
	fadeFrames = {},
	stackNotifications = false,
	positions = {},
	notificationPositions = {},
	notificationOptions = {},
}
local FPS_HANDLE_SNAP_DISTANCE = 12
-- Blizzard offsets each selection edge by two pixels, leaving four pixels between selections.
local FPS_HANDLE_SNAP_GAP = 4
local NOTIFICATION_STACK_GAP = 5
local TOAST_KEY, SHARD_KEY = 'BNToastFrame', 'ShardTransferImminentFrame'
local notificationFrameSpecs = {
	{key = 'BNToastFrame', globalName = 'BNToastFrame', addon = 'Blizzard_BNet', name = 'Battle.net Toast', previewWidth = 250, previewHeight = 50, preview = 'bnet'},
	{key = 'ShardTransferImminentFrame', globalName = 'ShardTransferImminentFrame', addon = 'Blizzard_SocialToast', name = 'Shard Transfer Alert', previewWidth = 250, previewHeight = 63, preview = 'shard', auxiliaryFrameName = 'ShardTransferImminentMinimizeButton'},
}

local function copyPosition(position)
	if not position then return nil end
	return {point = position.point or 'CENTER', x = position.x or 0, y = position.y or 0}
end

local function getNotificationGrowthAnchor(point, growthDirection)
	if growthDirection == 'CENTER' then return point or 'CENTER' end
	local horizontal = ''
	if point and point:find('LEFT', 1, true) then
		horizontal = 'LEFT'
	elseif point and point:find('RIGHT', 1, true) then
		horizontal = 'RIGHT'
	end
	return (growthDirection == 'UP' and 'BOTTOM' or 'TOP') .. horizontal
end

local function createNotificationPreview(handle, previewType)
	local toastBackdrop = BACKDROP_TOAST_12_12 or {
		bgFile = 'Interface\\FriendsFrame\\UI-Toast-Background',
		edgeFile = 'Interface\\FriendsFrame\\UI-Toast-Border',
		tile = true, tileEdge = true, tileSize = 12, edgeSize = 12,
		insets = {left = 5, right = 5, top = 5, bottom = 5},
	}
	if handle.SetBackdrop then
		handle:SetBackdrop(toastBackdrop)
		if handle.SetBackdropColor then handle:SetBackdropColor(1, 1, 1, 1) end
	end

	local function createText(fontObject)
		return handle:CreateFontString(nil, 'ARTWORK', fontObject or 'GameFontHighlight')
	end

	if previewType == 'bnet' then
		local icon = handle:CreateTexture(nil, 'ARTWORK')
		icon:SetTexture('Interface\\FriendsFrame\\UI-Toast-ToastIcons')
		icon:SetTexCoord(0, 0.25, 0, 0.5)
		icon:SetSize(40, 40)
		icon:SetPoint('LEFT', handle, 'LEFT', 4, 0)

		local title = createText('FriendsFont_Normal')
		title:SetPoint('TOPLEFT', handle, 'TOPLEFT', 44, -10)
		title:SetPoint('RIGHT', handle, 'RIGHT', -20, 0)
		title:SetJustifyH('LEFT')
		title:SetJustifyV('MIDDLE')
		title:SetTextColor(0.510, 0.773, 1)
		title:SetText('Battle.net Friend')

		local message = createText('FriendsFont_Normal')
		message:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -4)
		message:SetPoint('BOTTOMRIGHT', handle, 'BOTTOMRIGHT', -20, 4)
		message:SetJustifyH('LEFT')
		message:SetJustifyV('MIDDLE')
		message:SetTextColor(0.486, 0.518, 0.541)
		message:SetText('Toast preview')
	else
		local message = createText('FriendsFont_Normal')
		message:SetPoint('TOPLEFT', handle, 'TOPLEFT', 10, -9)
		message:SetPoint('BOTTOMRIGHT', handle, 'BOTTOMRIGHT', -10, 9)
		message:SetJustifyH('LEFT')
		message:SetJustifyV('MIDDLE')
		message:SetTextColor(0.510, 0.773, 1)
		message:SetText('Shard transfer is imminent.\nTime remaining: 1 minute')
	end
end

local function createNotificationPreviewFrame(parent, spec)
	local preview = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	preview:SetSize(spec.previewWidth, spec.previewHeight)
	createNotificationPreview(preview, spec.preview)
	return preview
end

function EditModeTweaks:GetFramePosition(frame)
	if frame.GetPoint then
		local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
		if point and (not relativeTo or relativeTo == UIParent) and (not relativePoint or relativePoint == point) then
			return {point = point, x = x or 0, y = y or 0}
		end
	end

	if frame.GetCenter and UIParent.GetWidth and UIParent.GetHeight then
		local centerX, centerY = frame:GetCenter()
		local parentWidth, parentHeight = UIParent:GetWidth(), UIParent:GetHeight()
		if centerX and centerY and parentWidth and parentHeight then
			return {point = 'CENTER', x = centerX - parentWidth / 2, y = centerY - parentHeight / 2}
		end
	end

	return {point = 'CENTER', x = 0, y = 0}
end

function EditModeTweaks:SetFramePosition(frame, position)
	if not frame or not position then return end
	local point = position.point or 'CENTER'
	frame:ClearAllPoints()
	frame:SetPoint(point, UIParent, point, position.x or 0, position.y or 0)
end

function EditModeTweaks:GetNativeAnchors(frame)
	local anchors = {}
	local count = frame and frame.GetNumPoints and frame:GetNumPoints() or 0
	for index = 1, count do
		local point, relativeTo, relativePoint, x, y = frame:GetPoint(index)
		anchors[index] = {point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = x, y = y}
	end
	if #anchors == 0 then
		local position = self:GetFramePosition(frame)
		anchors[1] = {
			point = position.point,
			relativeTo = UIParent,
			relativePoint = position.point,
			x = position.x,
			y = position.y,
		}
	end
	return anchors
end

function EditModeTweaks:RestoreNotificationFramePosition(entry, offsetY)
	if not entry or not entry.frame then return end
	entry.applyingPosition = true
	entry.frame:ClearAllPoints()
	for _, anchor in ipairs(entry.nativeAnchors) do
		entry.frame:SetPoint(anchor.point, anchor.relativeTo, anchor.relativePoint, anchor.x,
			offsetY and (anchor.y or 0) + offsetY or anchor.y)
	end
	entry.applyingPosition = false
end

function EditModeTweaks:RestoreFPSFramePosition()
	local frame = self.fpsFrame
	if not (frame and self.fpsNativeAnchors) then return end
	frame:ClearAllPoints()
	for _, anchor in ipairs(self.fpsNativeAnchors) do
		frame:SetPoint(anchor.point, anchor.relativeTo, anchor.relativePoint, anchor.x, anchor.y)
	end
	if frame.SetScale and self.fpsNativeScale then frame:SetScale(self.fpsNativeScale) end
end

function EditModeTweaks:GetNotificationOptions(entry, layoutName)
	local layouts = self.settings.notificationOptions[entry.key]
	local options = layouts and layouts[layoutName or self.activeLayout]
	local scale = tonumber(options and options.scale) or 1
	scale = math.max(0.50, math.min(scale, 2.00))
	local stackScale = tonumber(options and options.stackScale) or scale
	stackScale = math.max(0.50, math.min(stackScale, 2.00))
	local growthDirection = options and options.growthDirection
	if growthDirection ~= 'UP' and growthDirection ~= 'DOWN' then growthDirection = 'CENTER' end
	return {scale = scale, stackScale = stackScale, growthDirection = growthDirection,
		reverseOrder = options and options.reverseOrder == true}
end

function EditModeTweaks:ApplyNotificationScale(entry, scale)
	if entry.handle.SetScale then entry.handle:SetScale(scale) end
	if entry.frame.SetScale then entry.frame:SetScale(scale) end
	for _, auxiliaryFrame in ipairs(entry.auxiliaryFrames or {}) do
		if auxiliaryFrame and auxiliaryFrame.SetScale then auxiliaryFrame:SetScale(scale) end
	end
end

function EditModeTweaks:ApplyNotificationFramePosition(entry, position, layoutName, offsetY, scale)
	if not self.settings.enabled or not entry or not entry.frame or not position then return end
	self:SetFramePosition(entry.handle, position)
	local options = self:GetNotificationOptions(entry, layoutName)
	self:ApplyNotificationScale(entry, scale or options.scale)
	local anchor = getNotificationGrowthAnchor(position.point, options.growthDirection)
	entry.applyingPosition = true
	entry.frame:ClearAllPoints()
	entry.frame:SetPoint(anchor, entry.handle, anchor, 0, offsetY or 0)
	entry.applyingPosition = false
end

function EditModeTweaks:GetNotificationStack()
	local frames = self.notificationEditModeFrames
	if self.settings.enabled and self.settings.stackNotifications and frames and frames[TOAST_KEY] and frames[SHARD_KEY] then
		return frames[TOAST_KEY], frames[SHARD_KEY]
	end
end

function EditModeTweaks:UpdateNotificationStackPreview()
	local frames = self.notificationEditModeFrames
	local toast = frames and frames[TOAST_KEY]
	if not toast then return end
	local _, shard = self:GetNotificationStack()
	local reverse = shard and self:GetNotificationOptions(toast).reverseOrder == true
	local mode = shard and (reverse and 'REVERSED' or 'STACKED') or 'SEPARATE'
	if toast.previewMode == mode then return end

	local lib = self:GetLibEditMode()
	local selection = lib and lib.frameSelections and lib.frameSelections[toast.handle]
	toast.preview:ClearAllPoints()
	if shard then
		if not toast.shardPreview then
			toast.shardPreview = createNotificationPreviewFrame(toast.handle, shard.spec)
		end
		local bottom = reverse and toast.shardPreview or toast.preview
		local top = reverse and toast.preview or toast.shardPreview
		bottom:ClearAllPoints()
		bottom:SetPoint('BOTTOMLEFT', toast.handle, 'BOTTOMLEFT')
		top:ClearAllPoints()
		top:SetPoint('BOTTOMLEFT', bottom, 'TOPLEFT', 0, NOTIFICATION_STACK_GAP)
		toast.shardPreview:Show()
		-- Expand the selection without moving the anchor used by the live notifications.
		if selection then
			selection:ClearAllPoints()
			selection:SetPoint('BOTTOMLEFT', bottom, 'BOTTOMLEFT')
			selection:SetPoint('TOPRIGHT', top, 'TOPRIGHT')
		end
	else
		if toast.shardPreview then toast.shardPreview:Hide() end
		toast.preview:SetPoint('BOTTOMLEFT', toast.handle, 'BOTTOMLEFT')
		if selection then
			selection:ClearAllPoints()
			selection:SetAllPoints(toast.handle)
		end
	end
	toast.previewMode = mode
end

function EditModeTweaks:ApplyNotificationStack()
	if self.applyingNotificationStack then return end
	local toast, shard = self:GetNotificationStack()
	if not toast then return end
	self.applyingNotificationStack = true
	local options = self:GetNotificationOptions(toast)
	self:ApplyNotificationScale(toast, options.stackScale)
	self:ApplyNotificationScale(shard, options.stackScale)

	local positions = self.settings.notificationPositions[TOAST_KEY]
	local position = positions and positions[self.activeLayout]
	local offsetY = options.reverseOrder and shard.frame:IsVisible()
		and (shard.frame:GetHeight() + NOTIFICATION_STACK_GAP)
			* shard.frame:GetEffectiveScale() / toast.frame:GetEffectiveScale() or 0
	if position then
		self:ApplyNotificationFramePosition(toast, position, self.activeLayout, offsetY, options.stackScale)
	elseif offsetY > 0 or toast.stackOffsetApplied then
		self:RestoreNotificationFramePosition(toast, offsetY)
	end
	toast.stackOffsetApplied = offsetY > 0

	local point = position and position.point or toast.nativeAnchors[1].point
	local edge = point:find('RIGHT', 1, true) and 'RIGHT' or (point:find('LEFT', 1, true) and 'LEFT' or '')
	shard.applyingPosition = true
	shard.frame:ClearAllPoints()
	if options.reverseOrder and shard.frame:IsVisible() then
		shard.frame:SetPoint('TOP' .. edge, toast.frame, 'BOTTOM' .. edge, 0, -NOTIFICATION_STACK_GAP)
	elseif toast.frame:IsVisible() then
		shard.frame:SetPoint('BOTTOM' .. edge, toast.frame, 'TOP' .. edge, 0, NOTIFICATION_STACK_GAP)
	else
		shard.frame:SetPoint('BOTTOM' .. edge, toast.frame, 'BOTTOM' .. edge, 0, 0)
	end
	shard.applyingPosition = false
	self.applyingNotificationStack = false
end

function EditModeTweaks:ApplyNotificationLayout(layoutName)
	if not self.settings.enabled then return end
	self.activeLayout = layoutName
	local positions = self.settings.notificationPositions
	for _, entry in pairs(self.notificationEditModeFrames or {}) do
		entry.stackOffsetApplied = nil
		local position = positions[entry.key] and positions[entry.key][layoutName]
		if position then
			self:ApplyNotificationFramePosition(entry, position, layoutName)
		else
			self:RestoreNotificationFramePosition(entry)
			entry.defaultPosition = copyPosition(self:GetFramePosition(entry.frame))
			self:SetFramePosition(entry.handle, entry.defaultPosition)
			local options = self:GetNotificationOptions(entry, layoutName)
			self:ApplyNotificationScale(entry, options.scale)
		end
	end
	self:ApplyNotificationStack()
	self:UpdateNotificationStackPreview()
end

function EditModeTweaks:RefreshNotificationEditModeHandles()
	local lib = self:GetLibEditMode()
	local editing = false
	if lib then
		local ok, isEditing = pcall(lib.IsInEditMode, lib)
		editing = ok and isEditing == true
	end
	self:UpdateNotificationStackPreview()
	local _, stackedShard = self:GetNotificationStack()
	for _, entry in pairs(self.notificationEditModeFrames or {}) do
		local positions = self.settings.notificationPositions[entry.key]
		if entry ~= stackedShard and not entry.stackOffsetApplied and not (positions and positions[self.activeLayout]) then
			entry.defaultPosition = copyPosition(self:GetFramePosition(entry.frame))
			self:SetFramePosition(entry.handle, entry.defaultPosition)
		end
		entry.handle:SetShown(entry ~= stackedShard and self.settings.enabled and editing and
			(not ns.EditModeVisibility or ns.EditModeVisibility:IsVisible(entry.key)))
	end
end

function EditModeTweaks:SyncNotificationMoverRegistration()
	if not ns.EditModeVisibility or not self.notificationEditModeFrames then return end
	local _, stackedShard = self:GetNotificationStack()
	for _, spec in ipairs(notificationFrameSpecs) do
		local entry = self.notificationEditModeFrames[spec.key]
		if entry == stackedShard and entry then
			ns.EditModeVisibility:Unregister(spec.key)
		elseif entry then
			ns.EditModeVisibility:Register(spec.key, spec.name, entry.handle, function()
				self:RefreshNotificationEditModeHandles()
			end)
		end
	end
end

function EditModeTweaks:SetupNotificationEditModeFrames()
	if not (self.settings and self.settings.enabled) then return false end
	local lib = self:GetLibEditMode()
	if not lib then return false end
	self.settings.notificationPositions = self.settings.notificationPositions or {}
	self.settings.notificationOptions = self.settings.notificationOptions or {}
	self.notificationEditModeFrames = self.notificationEditModeFrames or {}

	for _, spec in ipairs(notificationFrameSpecs) do
		local frame = _G[spec.globalName]
		if frame and not self.notificationEditModeFrames[spec.key] then
			local defaultPosition = self:GetFramePosition(frame)
			local auxiliaryFrames = {}
			if spec.auxiliaryFrameName and _G[spec.auxiliaryFrameName] then
				auxiliaryFrames[1] = _G[spec.auxiliaryFrameName]
			end
			local entry = {
				key = spec.key,
				spec = spec,
				frame = frame,
				nativeAnchors = self:GetNativeAnchors(frame),
				nativeScale = frame.GetScale and frame:GetScale() or 1,
				auxiliaryFrames = auxiliaryFrames,
				nativeAuxiliaryScales = {},
				defaultPosition = copyPosition(defaultPosition),
			}
			for index, auxiliaryFrame in ipairs(auxiliaryFrames) do
				entry.nativeAuxiliaryScales[index] = auxiliaryFrame.GetScale and auxiliaryFrame:GetScale() or 1
			end
			local handle = CreateFrame('Frame', 'zTweaks' .. spec.key .. 'EditModeHandle', UIParent, 'BackdropTemplate')
			handle:SetSize(spec.previewWidth, spec.previewHeight)
			if handle.SetClampedToScreen then handle:SetClampedToScreen(true) end
			entry.preview = createNotificationPreviewFrame(handle, spec)
			entry.preview:SetPoint('BOTTOMLEFT', handle, 'BOTTOMLEFT')
			handle:Hide()
			self:SetFramePosition(handle, defaultPosition)
			entry.handle = handle

			local registered = pcall(lib.AddFrame, lib, handle, function(_, layoutName, point, x, y)
				if not layoutName then return end
				local _, stackedShard = self:GetNotificationStack()
				if entry == stackedShard then return end
				self.activeLayout = layoutName
				local framePositions = self.settings.notificationPositions[entry.key]
				if type(framePositions) ~= 'table' then
					framePositions = {}
					self.settings.notificationPositions[entry.key] = framePositions
				end
				local position = {point = point or 'CENTER', x = x or 0, y = y or 0}
				framePositions[layoutName] = position
				self:ApplyNotificationFramePosition(entry, position)
				self:ApplyNotificationStack()
			end, copyPosition(defaultPosition), spec.name)
			if registered then
				self.notificationEditModeFrames[spec.key] = entry
				local function reapplyPosition()
					if not self.settings.enabled or entry.applyingPosition then return end
					if self:GetNotificationStack() then
						self:ApplyNotificationStack()
						return
					end
					local positions = self.settings.notificationPositions[entry.key]
					local position = positions and positions[self.activeLayout]
					if position then self:ApplyNotificationFramePosition(entry, position, self.activeLayout) end
				end
				if frame.HookScript then
					frame:HookScript('OnShow', reapplyPosition)
					frame:HookScript('OnHide', function() self:ApplyNotificationStack() end)
					if spec.key == SHARD_KEY then
						frame:HookScript('OnSizeChanged', function() self:ApplyNotificationStack() end)
					end
				end
				if type(hooksecurefunc) == 'function' then
					pcall(hooksecurefunc, frame, 'SetPoint', reapplyPosition)
				end
				if lib.AddFrameSettings and lib.SettingType then
					local settingsEntry = entry
					local frameSettings = {}
					if lib.SettingType.Dropdown then
						table.insert(frameSettings, {
							kind = lib.SettingType.Dropdown,
							name = 'Growth Direction',
							desc = 'Choose which edge stays anchored when the toast changes height.',
							default = 'CENTER',
							values = {
								{text = 'Grow Up', value = 'UP'},
								{text = 'Grow Down', value = 'DOWN'},
								{text = 'Keep Centered', value = 'CENTER'},
							},
							get = function(layoutName)
								return self:GetNotificationOptions(settingsEntry, layoutName).growthDirection
							end,
							set = function(layoutName, value)
								self:SetNotificationOption(settingsEntry, layoutName, 'growthDirection', value)
							end,
						})
					end
					if lib.SettingType.Slider then
						table.insert(frameSettings, {
							kind = lib.SettingType.Slider,
							name = 'Scale (%)',
							desc = 'Resize this notification, or both notifications when stacking is enabled.',
							default = 1,
							minValue = 0.50, maxValue = 2.00, valueStep = 0.05,
							formatter = function(value) return math.floor(value * 100 + 0.5) end,
							get = function(layoutName)
								local options = self:GetNotificationOptions(settingsEntry, layoutName)
								return settingsEntry == self:GetNotificationStack() and options.stackScale or options.scale
							end,
							set = function(layoutName, value)
								local option = settingsEntry == self:GetNotificationStack() and 'stackScale' or 'scale'
								self:SetNotificationOption(settingsEntry, layoutName, option, value)
							end,
						})
					end
					if spec.key == TOAST_KEY and lib.SettingType.Checkbox then
						table.insert(frameSettings, {
							kind = lib.SettingType.Checkbox,
							name = 'Reverse Order',
							desc = 'Put the shard warning below the Battle.net toast when both are visible.',
							default = false,
							hidden = function() return not self:GetNotificationStack() end,
							get = function(layoutName)
								return self:GetNotificationOptions(settingsEntry, layoutName).reverseOrder
							end,
							set = function(layoutName, value)
								self:SetNotificationOption(settingsEntry, layoutName, 'reverseOrder', value)
							end,
						})
					end
					if #frameSettings > 0 then pcall(lib.AddFrameSettings, lib, handle, frameSettings) end
				end
			end
		end
	end
	self:SyncNotificationMoverRegistration()

	if next(self.notificationEditModeFrames) and not self.notificationCallbacksRegistered then
		local callbacksRegistered = pcall(function()
			lib:RegisterCallback('layout', function(layoutName)
				self:ApplyNotificationLayout(layoutName)
			end)
			lib:RegisterCallback('enter', function()
				self:RefreshNotificationEditModeHandles()
			end)
			lib:RegisterCallback('exit', function()
				self:RefreshNotificationEditModeHandles()
			end)
		end)
		if callbacksRegistered then self.notificationCallbacksRegistered = true end
	end

	if not self.notificationFrameEventFrame then
		local eventFrame = CreateFrame('Frame')
		eventFrame:SetScript('OnEvent', function(_, _, addonName)
			if not self.settings.enabled then return end
			for _, spec in ipairs(notificationFrameSpecs) do
				if addonName == spec.addon then
					self:SetupNotificationEditModeFrames()
					break
				end
			end
		end)
		self.notificationFrameEventFrame = eventFrame
	end
	self.notificationFrameEventFrame:RegisterEvent('ADDON_LOADED')

	if self.activeLayout then
		self:ApplyNotificationLayout(self.activeLayout)
	elseif lib.GetActiveLayoutName then
		local layoutRead, layoutName = pcall(lib.GetActiveLayoutName, lib)
		if layoutRead then self:ApplyNotificationLayout(layoutName) end
	end
	self:RefreshNotificationEditModeHandles()
	return true
end

function EditModeTweaks:SetNotificationOption(entry, layoutName, optionName, value)
	layoutName = layoutName or self.activeLayout
	if not entry or not layoutName then return end
	local byLayout = self.settings.notificationOptions[entry.key]
	if type(byLayout) ~= 'table' then
		byLayout = {}
		self.settings.notificationOptions[entry.key] = byLayout
	end
	local options = byLayout[layoutName]
	if type(options) ~= 'table' then
		options = {growthDirection = 'CENTER', scale = 1}
		byLayout[layoutName] = options
	end
	options[optionName] = value
	if optionName == 'stackScale' or optionName == 'reverseOrder' then
		self:ApplyNotificationStack()
		self:UpdateNotificationStackPreview()
		return
	end
	local positions = self.settings.notificationPositions[entry.key]
	if type(positions) ~= 'table' then
		positions = {}
		self.settings.notificationPositions[entry.key] = positions
	end
	if not positions[layoutName] then
		positions[layoutName] = copyPosition(self:GetFramePosition(entry.handle))
	end
	self:ApplyNotificationFramePosition(entry, positions[layoutName], layoutName)
	self:ApplyNotificationStack()
end

function EditModeTweaks:GetLibEditMode()
	local lib = ns.LibEditMode
	if type(lib) ~= 'table' or type(lib.AddFrame) ~= 'function' or
		type(lib.RegisterCallback) ~= 'function' or type(lib.IsInEditMode) ~= 'function' or
		type(lib.GetActiveLayoutName) ~= 'function' then
		return nil
	end
	return lib
end

function EditModeTweaks:UpdateFPSFallback()
	if not (self.fpsFallbackInstalled and self.fpsFrame and self.fpsFallbackState) then return end
	local frame, state = self.fpsFrame, self.fpsFallbackState
	local active = self.settings.enabled == true and self.settings.fpsInEditMode == true
	frame:SetMovable(active or state.movable)
	frame:EnableMouse(active or state.mouse)
	frame:SetClampedToScreen(active or state.clamped)
end

function EditModeTweaks:RefreshFPSHandle()
	self:UpdateFPSFallback()
	local handle = self.fpsHandle
	if not handle then
		if not (self.settings.enabled and self.settings.fpsInEditMode) then self:RestoreFPSFramePosition() end
		return
	end

	local lib = self:GetLibEditMode()
	local editing = false
	if self.fpsEditModeAvailable and lib then
		local ok, isEditing = pcall(lib.IsInEditMode, lib)
		editing = ok and isEditing == true
	end

	local featureEnabled = self.settings.enabled == true and self.settings.fpsInEditMode == true
	if featureEnabled then self:AnchorFPSFrameToHandle() else self:RestoreFPSFramePosition() end
	local shown = featureEnabled and editing and
		(not ns.EditModeVisibility or ns.EditModeVisibility:IsVisible('fps'))
	handle:SetShown(shown == true)
end

function EditModeTweaks:AnchorFPSFrameToHandle()
	if not self.settings.enabled or not self.settings.fpsInEditMode or
		not self.fpsEditModeAvailable or not self.fpsFrame or not self.fpsHandle then return end
	self.fpsFrame:ClearAllPoints()
	self.fpsFrame:SetPoint('CENTER', self.fpsHandle, 'CENTER', 0, 0)
end

function EditModeTweaks:ApplyFPSHandleSize()
	local handle = self.fpsHandle
	if not handle then return end
	handle:SetSize(tonumber(self.settings.fpsHandleWidth) or defaults.fpsHandleWidth,
		tonumber(self.settings.fpsHandleHeight) or defaults.fpsHandleHeight)
	if handle.SetScale then
		handle:SetScale(tonumber(self.settings.fpsHandleScale) or defaults.fpsHandleScale)
	end
end

function EditModeTweaks:MigrateLegacySettings()
	local settings = self.settings
	if not settings then return end
	local previousDefaultWidth = math.max(fpsFrameWidth, 1) + FPS_HANDLE_WIDTH
	if tonumber(settings.fpsHandleWidth) == previousDefaultWidth then
		settings.fpsHandleWidth = FPS_HANDLE_WIDTH
	end
	if settings.fadeOpacity ~= nil then
		local legacyOpacity = tonumber(settings.fadeOpacity) or DEFAULT_FADE_OPACITY
		settings.fadeActionBarsOpacity = legacyOpacity
		settings.fadeMicroMenuOpacity = legacyOpacity
		settings.fadeBagBarOpacity = legacyOpacity
		settings.fadeOpacity = nil
	end

	settings.fadeFrames = type(settings.fadeFrames) == 'table' and settings.fadeFrames or {}
	for _, group in ipairs(legacyFadeGroups) do
		if settings[group.setting] == true then
			local opacity = tonumber(settings[group.opacitySetting]) or DEFAULT_FADE_OPACITY
			opacity = math.max(0, math.min(opacity, 1.00))
			for _, frameName in ipairs(group.frameNames) do
				local key = 'frame:' .. frameName
				if type(settings.fadeFrames[key]) ~= 'table' then
					settings.fadeFrames[key] = {
						enabled = true,
						opacity = opacity,
						showInCombat = DEFAULT_SHOW_IN_COMBAT,
						clickThrough = DEFAULT_FADE_FRAME_OPTIONS.clickThrough,
					}
				end
			end
		end
		settings[group.setting] = nil
		settings[group.opacitySetting] = nil
	end
end

local function getFrameRect(frame)
	if not frame or not frame.GetLeft or not frame.GetRight or not frame.GetBottom or not frame.GetTop then return end
	local left, right = frame:GetLeft(), frame:GetRight()
	local bottom, top = frame:GetBottom(), frame:GetTop()
	if not left or not right or not bottom or not top then return end
	return left, right, bottom, top
end

local function getNearestSnapOffset(bestOffset, bestDistance, offset, gapAdjustment)
	local distance = math.abs(offset)
	if distance <= FPS_HANDLE_SNAP_DISTANCE and (not bestDistance or distance < bestDistance) then
		return offset + gapAdjustment, distance
	end
	return bestOffset, bestDistance
end

function EditModeTweaks:SnapFPSHandleToFrames()
	local manager = EditModeManagerFrame
	if self.settings.snapFPSHandle ~= true or not manager or not manager.IsSnapEnabled or
		not manager:IsSnapEnabled() then return false end
	local handle = self.fpsHandle
	local left, right, bottom, top = getFrameRect(handle)
	local systems = manager.registeredSystemFrames
	if not left or type(systems) ~= 'table' then return false end

	local snapX, snapY
	local snapXDistance, snapYDistance
	for _, system in ipairs(systems) do
		local selection = system and (system.Selection or system.selection)
		if selection and (not selection.IsShown or selection:IsShown()) and
			(not system.IsVisible or system:IsVisible()) then
			local targetLeft, targetRight, targetBottom, targetTop = getFrameRect(selection)
			if targetLeft then
				local overlapsVertically = top >= targetBottom and bottom <= targetTop
				if overlapsVertically then
					snapX, snapXDistance = getNearestSnapOffset(snapX, snapXDistance,
						targetLeft - right, -FPS_HANDLE_SNAP_GAP)
					snapX, snapXDistance = getNearestSnapOffset(snapX, snapXDistance,
						targetRight - left, FPS_HANDLE_SNAP_GAP)
				end

				local overlapsHorizontally = right >= targetLeft and left <= targetRight
				if overlapsHorizontally then
					snapY, snapYDistance = getNearestSnapOffset(snapY, snapYDistance,
						targetBottom - top, -FPS_HANDLE_SNAP_GAP)
					snapY, snapYDistance = getNearestSnapOffset(snapY, snapYDistance,
						targetTop - bottom, FPS_HANDLE_SNAP_GAP)
				end
			end
		end
	end

	if not snapX and not snapY then return false end
	local position = self:GetFramePosition(handle)
	position.x = position.x + (snapX or 0)
	position.y = position.y + (snapY or 0)
	self:SetFramePosition(handle, position)
	if self.activeLayout then
		self.settings.positions[self.activeLayout] = self:GetFramePosition(handle)
	end
	return true
end

function EditModeTweaks:InstallShiftDragFallback(frame)
	self.fpsEditModeAvailable = false
	self.fpsHandle = nil
	if not frame or not frame.HookScript then return end
	if self.fpsFallbackInstalled then return false end
	self.fpsFallbackInstalled = true
	self.fpsFallbackState = {
		movable = frame.IsMovable and frame:IsMovable() or false,
		mouse = frame.IsMouseEnabled and frame:IsMouseEnabled() or false,
		clamped = frame.IsClampedToScreen and frame:IsClampedToScreen() or false,
	}

	local saved = self.settings.positions.__fallback
	if saved then self:SetFramePosition(frame, saved) end
	if frame.RegisterForDrag then frame:RegisterForDrag('LeftButton') end
	self:UpdateFPSFallback()

	frame:HookScript('OnDragStart', function(draggedFrame)
		if self.settings.enabled ~= true or self.settings.fpsInEditMode ~= true or
			not IsShiftKeyDown or not IsShiftKeyDown() or
			(InCombatLockdown and InCombatLockdown()) then return end
		draggedFrame._zTweaksShiftDragging = true
		draggedFrame:StartMoving()
	end)
	frame:HookScript('OnDragStop', function(draggedFrame)
		if not draggedFrame._zTweaksShiftDragging then return end
		draggedFrame:StopMovingOrSizing()
		draggedFrame._zTweaksShiftDragging = nil
		self.settings.positions.__fallback = self:GetFramePosition(draggedFrame)
	end)
	frame:HookScript('OnShow', function(shownFrame)
		if not (self.settings.enabled and self.settings.fpsInEditMode) then
			self:RestoreFPSFramePosition()
			return
		end
		local current = self.settings.positions.__fallback
		if current then self:SetFramePosition(shownFrame, current) end
	end)
end

function EditModeTweaks:SetupFPSCounter()
	if not (self.settings and self.settings.enabled and self.settings.fpsInEditMode) then
		if self.fpsHandle then self.fpsHandle:Hide() end
		if ns.EditModeVisibility then ns.EditModeVisibility:Unregister('fps') end
		self:RestoreFPSFramePosition()
		self:UpdateFPSFallback()
		return false
	end
	local frame = FramerateFrame
	if not frame then return false end
	self.fpsFrame = frame
	self.fpsNativeAnchors = self.fpsNativeAnchors or self:GetNativeAnchors(frame)
	self.fpsNativeScale = self.fpsNativeScale or (frame.GetScale and frame:GetScale()) or 1
	if self.fpsFallbackInstalled then
		local saved = self.settings.positions.__fallback
		if saved then self:SetFramePosition(self.fpsFrame, saved) end
		self:UpdateFPSFallback()
		return false
	end
	if self.fpsHandle and self.fpsEditModeAvailable then
		self:ApplyFPSHandleSize()
		self:AnchorFPSFrameToHandle()
		if ns.EditModeVisibility then
			ns.EditModeVisibility:Register('fps', 'FPS Counter', self.fpsHandle, function() self:RefreshFPSHandle() end)
		end
		self:RefreshFPSHandle()
		return true
	end

	local defaultPosition = self:GetFramePosition(frame)
	local handle = CreateFrame('Frame', 'zTweaksFPSCounterEditModeHandle', UIParent)
	handle:SetSize(tonumber(self.settings and self.settings.fpsHandleWidth) or defaults.fpsHandleWidth,
		tonumber(self.settings and self.settings.fpsHandleHeight) or defaults.fpsHandleHeight)
	if handle.SetScale then
		handle:SetScale(tonumber(self.settings and self.settings.fpsHandleScale) or defaults.fpsHandleScale)
	end
	handle:Hide()
	if handle.SetClampedToScreen then handle:SetClampedToScreen(true) end
	self:SetFramePosition(handle, defaultPosition)
	self.fpsHandle = handle

	local lib = self:GetLibEditMode()
	if not lib or not frame.HookScript then
		self:InstallShiftDragFallback(frame)
		return false
	end

	local function onLayoutChanged(layoutName)
		if not self.fpsEditModeAvailable or not layoutName then return end
		self.activeLayout = layoutName
		self:SetFramePosition(handle, self.settings.positions[layoutName] or defaultPosition)
		self:RefreshFPSHandle()
	end

	local function onEnterEditMode()
		self:RefreshFPSHandle()
	end

	local function onExitEditMode()
		self:RefreshFPSHandle()
	end

	local registered = pcall(lib.AddFrame, lib, handle, function(_, layoutName, point, x, y)
		if not layoutName then return end
		self.activeLayout = layoutName
		self.settings.positions[layoutName] = {point = point or 'CENTER', x = x or 0, y = y or 0}
	end, copyPosition(defaultPosition), 'FPS Counter')
	if not registered then
		handle:Hide()
		self:InstallShiftDragFallback(frame)
		return false
	end
	if lib.AddFrameSettings and lib.SettingType and lib.SettingType.Checkbox then
		local frameSettings = {{
			kind = lib.SettingType.Checkbox,
			name = 'Snap to Blizzard frames',
			desc = 'Magnetically align this FPS counter with nearby Blizzard Edit Mode frames when snapping is enabled.',
			default = defaults.snapFPSHandle,
			get = function() return self.settings.snapFPSHandle == true end,
			set = function(_, value) self.settings.snapFPSHandle = value == true end,
		}}
		if lib.SettingType.Slider then
			table.insert(frameSettings, {
				kind = lib.SettingType.Slider,
				name = 'Handle Scale',
				desc = 'Adjust the size of the FPS counter drag handle.',
				default = defaults.fpsHandleScale,
				minValue = 0.50, maxValue = 2.00, valueStep = 0.05,
				formatter = function(value) return math.floor(value * 100 + 0.5) end,
				get = function() return tonumber(self.settings.fpsHandleScale) or defaults.fpsHandleScale end,
				set = function(_, value)
					self.settings.fpsHandleScale = value
					self:ApplyFPSHandleSize()
				end,
			})
			table.insert(frameSettings, {
				kind = lib.SettingType.Slider,
				name = 'Handle Width',
				desc = 'Set the FPS counter drag handle width in pixels.',
				default = defaults.fpsHandleWidth,
				minValue = 40, maxValue = 240, valueStep = 2,
				formatter = function(value) return math.floor(value + 0.5) end,
				get = function() return tonumber(self.settings.fpsHandleWidth) or defaults.fpsHandleWidth end,
				set = function(_, value)
					self.settings.fpsHandleWidth = value
					self:ApplyFPSHandleSize()
				end,
			})
			table.insert(frameSettings, {
				kind = lib.SettingType.Slider,
				name = 'Handle Height',
				desc = 'Set the FPS counter drag handle height in pixels.',
				default = defaults.fpsHandleHeight,
				minValue = 12, maxValue = 100, valueStep = 2,
				formatter = function(value) return math.floor(value + 0.5) end,
				get = function() return tonumber(self.settings.fpsHandleHeight) or defaults.fpsHandleHeight end,
				set = function(_, value)
					self.settings.fpsHandleHeight = value
					self:ApplyFPSHandleSize()
				end,
			})
		end
		pcall(lib.AddFrameSettings, lib, handle, frameSettings)
	end
	if lib.AddFrameSettingsButtons then
		pcall(lib.AddFrameSettingsButtons, lib, handle, {{
			text = 'Open zTweaks Settings',
			click = function()
				ns:OpenOptions('editModeTweaks')
			end,
		}})
	end
	local selection = lib.frameSelections and lib.frameSelections[handle]
	if selection and selection.HookScript then
		selection:HookScript('OnDragStop', function()
			self:SnapFPSHandleToFrames()
		end)
	end

	self.fpsEditModeAvailable = true
	local callbacksRegistered = pcall(function()
		lib:RegisterCallback('layout', onLayoutChanged)
		lib:RegisterCallback('enter', onEnterEditMode)
		lib:RegisterCallback('exit', onExitEditMode)
	end)
	if not callbacksRegistered then
		self.fpsEditModeAvailable = false
		handle:Hide()
		self:InstallShiftDragFallback(frame)
		return false
	end
	local layoutRead, activeLayout = pcall(lib.GetActiveLayoutName, lib)
	if layoutRead then onLayoutChanged(activeLayout) end

	frame:HookScript('OnShow', function()
		if self.settings.enabled and self.settings.fpsInEditMode then self:AnchorFPSFrameToHandle()
		else self:RestoreFPSFramePosition() end
		self:RefreshFPSHandle()
	end)
	frame:HookScript('OnHide', function()
		self:RefreshFPSHandle()
	end)
	self:AnchorFPSFrameToHandle()
	self:RefreshFPSHandle()
	if ns.EditModeVisibility then
		ns.EditModeVisibility:Register('fps', 'FPS Counter', handle, function() self:RefreshFPSHandle() end)
	end
	return true
end

local function IsFadeFrameWithin(frame, ancestor)
	while frame do
		if frame == ancestor then return true end
		-- GetMouseFoci() can return Blizzard-owned cursor objects which are
		-- forbidden to addon-tainted code. Treat those as outside the target.
		local ok, parent = pcall(function() return frame:GetParent() end)
		if not ok then return false end
		frame = parent
	end
	return false
end

local function ClampFadeOpacity(value)
	local opacity = tonumber(value) or DEFAULT_FADE_OPACITY
	return math.max(0, math.min(opacity, 1.00))
end

function EditModeTweaks:GetFadeFrameKey(frame)
	if not frame then return nil end
	local name = frame.GetName and frame:GetName()
	if name and name ~= '' then return 'frame:' .. name end
	if frame.system ~= nil then
		return 'system:' .. tostring(frame.system) .. ':' .. tostring(frame.systemIndex or 0)
	end
	return nil
end

function EditModeTweaks:GetFadeFrameOptions(key)
	local options = self.settings and self.settings.fadeFrames and self.settings.fadeFrames[key]
	return type(options) == 'table' and options or DEFAULT_FADE_FRAME_OPTIONS
end

function EditModeTweaks:SetFadeFrameOption(key, setting, value)
	if not key or not self.settings then return end
	self.settings.fadeFrames = type(self.settings.fadeFrames) == 'table' and self.settings.fadeFrames or {}
	local options = self.settings.fadeFrames[key]
	if type(options) ~= 'table' then
		options = {
			enabled = DEFAULT_FADE_FRAME_OPTIONS.enabled,
			opacity = DEFAULT_FADE_FRAME_OPTIONS.opacity,
			showInCombat = DEFAULT_FADE_FRAME_OPTIONS.showInCombat,
			clickThrough = DEFAULT_FADE_FRAME_OPTIONS.clickThrough,
		}
		self.settings.fadeFrames[key] = options
	end
	if setting == 'opacity' then
		value = ClampFadeOpacity(value)
	elseif setting == 'enabled' or setting == 'showInCombat' or setting == 'clickThrough' then
		value = value == true
	else
		return
	end
	options[setting] = value
	self:RefreshFadeGroups()
end

function EditModeTweaks:GetFadeFrameDisplayName(frame)
	local name = frame and (frame.editModeName or frame.displayName)
	if type(name) ~= 'string' or name == '' then
		name = frame and frame.GetName and frame:GetName()
	end
	if type(name) ~= 'string' or name == '' then return 'Edit Mode frame' end
	name = name:gsub('(%l)(%u)', '%1 %2'):gsub('(%a)(%d)', '%1 %2'):gsub('_', ' ')
	return name
end

local FRAME_STRATA_ORDER = {
	BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
	FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8,
}

local function IsFramePartOfFadeTarget(frame, target)
	if not frame or not target then return false end
	return IsFadeFrameWithin(frame, target.root)
end

function EditModeTweaks:UpdateFadeTarget(target, combatOverride)
	if not target or not target.root or not target.root.SetAlpha then return end
	local canTrackHover = target.sensorActive == true or target.nativeHooksReady == true
	local hovered = canTrackHover and self:IsFadeTargetMouseOver(target) or false
	local inCombat = combatOverride
	if inCombat == nil then inCombat = self.fadeCombatActive end
	if inCombat == nil and type(InCombatLockdown) == 'function' then inCombat = InCombatLockdown() end
	inCombat = target.showInCombat and inCombat == true
	local alpha
	if target.enabled and canTrackHover and not hovered and not inCombat then
		alpha = target.opacity
	elseif target.enabled and inCombat then
		alpha = 1
	else
		alpha = target.originalAlpha
	end
	target.faded = target.enabled and canTrackHover and not hovered and not inCombat
	self:SetFadeTargetClickThrough(target, target.clickThrough == true and target.faded)
	if not target.root.GetAlpha or target.root:GetAlpha() ~= alpha then
		target.root:SetAlpha(alpha)
		target.controlled = true
	end
end

function EditModeTweaks:IsFadeTargetMouseOver(target)
	local root = target and target.root
	if not root or (root.IsVisible and not root:IsVisible()) then return false end
	if root.IsMouseOver and root:IsMouseOver() then return true end
	local sensor = target.sensor
	if sensor and sensor.IsMouseOver and sensor:IsMouseOver() then return true end
	for frame in pairs(target.nativeHooks or {}) do
		if frame.IsMouseOver and frame:IsMouseOver() then return true end
	end
	if type(GetMouseFoci) == 'function' then
		local ok, mouseFoci = pcall(GetMouseFoci)
		if ok and type(mouseFoci) == 'table' then
			for index = 1, #mouseFoci do
				if IsFramePartOfFadeTarget(mouseFoci[index], target) then return true end
			end
		end
	end
	for _, tooltipName in ipairs(FADE_TOOLTIP_NAMES) do
		local tooltip = _G[tooltipName]
		if tooltip and tooltip.IsShown and tooltip:IsShown() then
			local owner = tooltip.GetOwner and tooltip:GetOwner()
			if IsFramePartOfFadeTarget(owner, target) then return true end
		end
	end
	return false
end

local function GetFrameChildren(frame)
	if not frame or not frame.GetChildren then return {} end
	return {frame:GetChildren()}
end

local function ReadFadeMouseState(frame, allowCombined)
	if type(frame.IsMouseClickEnabled) == 'function' and type(frame.SetMouseClickEnabled) == 'function' then
		local ok, state = pcall(function()
			return {kind = 'click', click = frame:IsMouseClickEnabled() == true}
		end)
		if ok then return state end
	end
	if allowCombined and type(frame.IsMouseEnabled) == 'function' and type(frame.EnableMouse) == 'function' then
		local ok, state = pcall(function()
			return {kind = 'combined', enabled = frame:IsMouseEnabled() == true}
		end)
		if ok then return state end
	end
end

local function ApplyFadeMouseState(frame, state, disabled)
	return pcall(function()
		if state.kind == 'click' then
			if disabled then frame:SetMouseClickEnabled(false)
			else frame:SetMouseClickEnabled(state.click) end
		elseif disabled then
			frame:EnableMouse(false)
		else
			frame:EnableMouse(state.enabled)
		end
	end)
end

function EditModeTweaks:SetFadeTargetClickThrough(target, enabled)
	if not target or not target.root then return true end
	if enabled then
		target.mouseStates = target.mouseStates or {}
		local complete = true
		local pending, index = {target.root}, 1
		while pending[index] do
			local frame = pending[index]
			index = index + 1
			if frame ~= target.sensor then
				local state = target.mouseStates[frame]
				if state and state.kind == 'combined' and target.sensorActive ~= true then
					if ApplyFadeMouseState(frame, state, false) then
						target.mouseStates[frame] = nil
					else
						complete = false
					end
				elseif type(frame.SetMouseClickEnabled) == 'function'
					or (target.sensorActive == true and type(frame.EnableMouse) == 'function') then
					state = state or ReadFadeMouseState(frame, target.sensorActive == true)
					if state then
						target.mouseStates[frame] = state
						if not ApplyFadeMouseState(frame, state, true) then complete = false end
					end
				end
				for _, child in ipairs(GetFrameChildren(frame)) do pending[#pending + 1] = child end
			end
		end
		if not complete then
			self.fadeMouseStatePending = true
			self:RefreshFadeCombatEvents()
		end
		return complete
	end

	local states = target.mouseStates
	if not states then return true end
	local complete = true
	for frame, state in pairs(states) do
		if ApplyFadeMouseState(frame, state, false) then
			states[frame] = nil
		else
			complete = false
		end
	end
	if complete then
		target.mouseStates = nil
	else
		self.fadeMouseStatePending = true
		self:RefreshFadeCombatEvents()
	end
	return complete
end

local function GetFadeSensorFrameLevel(root, selection)
	local maximum = root and root.GetFrameLevel and root:GetFrameLevel() or 0
	local pending, index = {root}, 1
	if selection and selection ~= root then pending[#pending + 1] = selection end
	while pending[index] do
		local frame = pending[index]
		index = index + 1
		if frame and frame.GetFrameLevel then
			maximum = math.max(maximum, frame:GetFrameLevel() or 0)
		end
		for _, child in ipairs(GetFrameChildren(frame)) do pending[#pending + 1] = child end
	end
	return maximum + 1
end

local function GetFadeSensorStrata(root, selection)
	local rootStrata = root and root.GetFrameStrata and root:GetFrameStrata() or 'MEDIUM'
	local selectionStrata = selection and selection.GetFrameStrata and selection:GetFrameStrata()
	if selectionStrata and (FRAME_STRATA_ORDER[selectionStrata] or 0) > (FRAME_STRATA_ORDER[rootStrata] or 0) then
		return selectionStrata
	end
	return rootStrata
end

function EditModeTweaks:PositionFadeSensor(target)
	local sensor, root = target and target.sensor, target and target.root
	if not sensor or not root or not sensor.SetAllPoints then return end
	sensor:ClearAllPoints()
	-- Keep the sensor inside the actual Edit Mode element. Expanding it to the
	-- union of child bounds can inflate grid movers when Blizzard has hidden or
	-- recycled buttons positioned outside the visible bar.
	sensor:SetAllPoints(root)
end

local function FrameExtendsBeyondFadeRoot(root, frame)
	if not root or not frame or frame == root then return false end
	local ok, rootLeft, rootRight, rootBottom, rootTop, left, right, bottom, top = pcall(function()
		local rootLeft = root.GetLeft and root:GetLeft()
		local rootRight = root.GetRight and root:GetRight()
		local rootBottom = root.GetBottom and root:GetBottom()
		local rootTop = root.GetTop and root:GetTop()
		local left = frame.GetLeft and frame:GetLeft()
		local right = frame.GetRight and frame:GetRight()
		local bottom = frame.GetBottom and frame:GetBottom()
		local top = frame.GetTop and frame:GetTop()
		return rootLeft, rootRight, rootBottom, rootTop, left, right, bottom, top
	end)
	if not ok then return false end
	local function IsReadableCoordinate(value)
		if type(issecretvalue) == 'function' then
			local secretOK, secret = pcall(issecretvalue, value)
			if not secretOK or secret then return false end
		end
		return type(value) == 'number'
	end
	if not IsReadableCoordinate(rootLeft) or not IsReadableCoordinate(rootRight) or
		not IsReadableCoordinate(rootBottom) or not IsReadableCoordinate(rootTop) or
		not IsReadableCoordinate(left) or not IsReadableCoordinate(right) or
		not IsReadableCoordinate(bottom) or not IsReadableCoordinate(top) then return false end
	local compareOK, extends = pcall(function()
		return left < rootLeft or right > rootRight or bottom < rootBottom or top > rootTop
	end)
	if not compareOK then return false end
	if type(issecretvalue) == 'function' then
		local secretOK, secret = pcall(issecretvalue, extends)
		if not secretOK or secret then return false end
	end
	return extends == true
end

function EditModeTweaks:SetFadeSensorShown(target, shown)
	local sensor = target and target.sensor
	if not sensor then return false end
	target.sensorShouldShow = shown
	if type(InCombatLockdown) == 'function' and InCombatLockdown() then
		self.fadeSensorSetupPending = true
		local isShown = sensor.IsShown and sensor:IsShown() == true
		if isShown == shown then target.sensorActive = shown; return true end
		return false
	end
	if sensor.IsShown and sensor:IsShown() == shown then
		target.sensorActive = shown
		return true
	end
	if sensor.SetShown then sensor:SetShown(shown)
	elseif shown and sensor.Show then sensor:Show()
	elseif not shown and sensor.Hide then sensor:Hide() end
	target.sensorActive = shown
	return true
end

function EditModeTweaks:AttachFadeFallbackHooks(target, overflowOnly)
	target.nativeHooks = target.nativeHooks or setmetatable({}, {__mode = 'k'})
	local pending, index = {target.root}, 1
	while pending[index] do
		local frame = pending[index]
		index = index + 1
		local alreadyInteractive = frame and frame.IsMouseMotionEnabled and frame:IsMouseMotionEnabled()
		local neededForHover = not overflowOnly or FrameExtendsBeyondFadeRoot(target.root, frame)
		if alreadyInteractive and neededForHover and frame.HookScript and not target.nativeHooks[frame] then
			target.nativeHooks[frame] = true
			frame:HookScript('OnEnter', function()
				if not target.enabled then return end
				self:UpdateFadeTarget(target)
			end)
			frame:HookScript('OnLeave', function()
				if target.enabled then self:UpdateFadeTarget(target) end
			end)
		end
		for _, child in ipairs(GetFrameChildren(frame)) do pending[#pending + 1] = child end
	end
	target.nativeHooksReady = next(target.nativeHooks) ~= nil
	return target.nativeHooksReady
end

function EditModeTweaks:EnsureFadeSensor(target)
	if target.sensor then
		if target.sensorReady then self:PositionFadeSensor(target) end
		return target.sensorReady == true
	end
	if type(InCombatLockdown) == 'function' and InCombatLockdown() then
		self.fadeSensorSetupPending = true
		return false
	end
	local root = target.root
	local sensor = CreateFrame('Frame', nil, root)
	sensor.zTweaksFadeSensor = true
	target.sensor = sensor
	local lib = self:GetLibEditMode()
	target.selection = (lib and lib.frameSelections and lib.frameSelections[root]) or root.Selection or root.selection
	if sensor.Hide then sensor:Hide() end
	self:PositionFadeSensor(target)
	if sensor.SetFrameStrata and sensor.SetFrameLevel then
		sensor:SetFrameStrata(GetFadeSensorStrata(root, target.selection))
		sensor:SetFrameLevel(GetFadeSensorFrameLevel(root, target.selection))
	end

	-- Script assignment may enable motion implicitly. Configure every sensor
	-- input property after the handlers so the sensor's final state is explicit.
	sensor:SetScript('OnEnter', function() self:UpdateFadeTarget(target) end)
	sensor:SetScript('OnLeave', function() self:UpdateFadeTarget(target) end)
	local configured = pcall(function()
		assert(sensor.SetMouseMotionEnabled and sensor.SetMouseClickEnabled and
			sensor.SetPropagateMouseMotion and sensor.SetPropagateMouseClicks,
			'Forever mouse propagation APIs are unavailable')
		sensor:SetMouseMotionEnabled(true)
		sensor:SetMouseClickEnabled(false)
		sensor:SetPropagateMouseMotion(true)
		sensor:SetPropagateMouseClicks(true)
	end)
	target.sensorReady = configured == true
	if not target.sensorReady then
		if sensor.Hide then sensor:Hide() end
		return false
	end
	return true
end

function EditModeTweaks:RestoreFadeTarget(target)
	if not target then return end
	self:SetFadeTargetClickThrough(target, false)
	target.enabled = false
	if target.controlled and target.root and target.root.SetAlpha and target.originalAlpha ~= nil and
		(not target.root.GetAlpha or target.root:GetAlpha() ~= target.originalAlpha) then
		target.root:SetAlpha(target.originalAlpha)
	end
	target.controlled = false
	self:SetFadeSensorShown(target, false)
end

function EditModeTweaks:AttachFadeTarget(key, root)
	if not key or not root then return nil end
	self.fadeTargets = self.fadeTargets or {}
	self.fadeTargetCache = self.fadeTargetCache or {}
	local target = self.fadeTargetCache[key]
	if target and target.root ~= root then
		self:RestoreFadeTarget(target)
		target = nil
	end
	if not target then
		target = {root = root}
		self.fadeTargetCache[key] = target
	end
	local options = self:GetFadeFrameOptions(key)
	if self.settings.enabled ~= true or options.enabled ~= true then
		self:RestoreFadeTarget(target)
		self.fadeTargets[key] = nil
		return nil
	end
	if not target.enabled then
		target.originalAlpha = root.GetAlpha and root:GetAlpha() or 1
		target.controlled = false
	end
	target.enabled = true
	target.opacity = ClampFadeOpacity(options.opacity)
	target.showInCombat = options.showInCombat ~= false
	target.clickThrough = options.clickThrough == true
	local sensorReady = self:EnsureFadeSensor(target)
	if sensorReady then
		self:SetFadeSensorShown(target, true)
		self:AttachFadeFallbackHooks(target, true)
	elseif not self.fadeSensorSetupPending then
		self:AttachFadeFallbackHooks(target)
	end
	self.fadeTargets[key] = target
	self:UpdateFadeTarget(target)
	return target
end

function EditModeTweaks:InstallFadeTooltipRefreshHooks()
	self.fadeTooltipHooksInstalled = self.fadeTooltipHooksInstalled or setmetatable({}, {__mode = 'k'})
	for _, tooltipName in ipairs(FADE_TOOLTIP_NAMES) do
		local tooltip = _G[tooltipName]
		if tooltip and tooltip.HookScript and not self.fadeTooltipHooksInstalled[tooltip] then
			self.fadeTooltipHooksInstalled[tooltip] = true
			tooltip:HookScript('OnHide', function()
				for _, target in pairs(self.fadeTargets or {}) do self:UpdateFadeTarget(target) end
			end)
		end
	end
end

function EditModeTweaks:RegisterFadeSystemSettingsForFrame(frame)
	local lib = self:GetLibEditMode()
	local types = lib and lib.SettingType
	if not (lib and lib.AddSystemSettings and types and types.Checkbox and frame and frame.system ~= nil) then return false end
	local systemID, systemIndex = frame.system, frame.systemIndex
	local registrationKey = tostring(systemID) .. ':' .. tostring(systemIndex or '')
	self.fadeSystemSettingsRegistered = self.fadeSystemSettingsRegistered or {}
	if self.fadeSystemSettingsRegistered[registrationKey] then return true end

	local key = self:GetFadeFrameKey(frame)
	if not key then return false end
	local displayName = self:GetFadeFrameDisplayName(frame)
	local settings = {
		{
			kind = types.Checkbox,
			name = 'Fade on mouseover',
			desc = 'Fade ' .. displayName .. ' while the pointer is away.',
			default = DEFAULT_FADE_FRAME_OPTIONS.enabled,
			disabled = function() return self.settings.enabled ~= true end,
			get = function() return self:GetFadeFrameOptions(key).enabled == true end,
			set = function(_, value) self:SetFadeFrameOption(key, 'enabled', value == true) end,
		},
	}
	if types.Slider then
		settings[#settings + 1] = {
			kind = types.Slider,
			name = 'Faded opacity',
			desc = 'Set the opacity used while this frame is not hovered.',
			default = DEFAULT_FADE_FRAME_OPTIONS.opacity,
			minValue = 0,
			maxValue = 1.00,
			valueStep = 0.05,
			formatter = function(value) return math.floor(value * 100 + 0.5) .. '%' end,
			disabled = function()
				return self.settings.enabled ~= true or self:GetFadeFrameOptions(key).enabled ~= true
			end,
			get = function() return ClampFadeOpacity(self:GetFadeFrameOptions(key).opacity) end,
			set = function(_, value) self:SetFadeFrameOption(key, 'opacity', value) end,
		}
	end
	settings[#settings + 1] = {
		kind = types.Checkbox,
		name = 'Show fully in combat',
		desc = 'Restore this frame to full opacity while in combat.',
		default = DEFAULT_FADE_FRAME_OPTIONS.showInCombat,
		disabled = function()
			return self.settings.enabled ~= true or self:GetFadeFrameOptions(key).enabled ~= true
		end,
		get = function() return self:GetFadeFrameOptions(key).showInCombat ~= false end,
		set = function(_, value) self:SetFadeFrameOption(key, 'showInCombat', value == true) end,
	}
	settings[#settings + 1] = {
		kind = types.Checkbox,
		name = 'Click-through while faded',
		desc = 'Let mouse input pass through this frame while it is faded.',
		default = DEFAULT_FADE_FRAME_OPTIONS.clickThrough,
		disabled = function()
			return self.settings.enabled ~= true or self:GetFadeFrameOptions(key).enabled ~= true
		end,
		get = function() return self:GetFadeFrameOptions(key).clickThrough == true end,
		set = function(_, value) self:SetFadeFrameOption(key, 'clickThrough', value == true) end,
	}

	local registered = pcall(lib.AddSystemSettings, lib, systemID, settings, systemIndex)
	if registered then
		self.fadeSystemSettingsRegistered[registrationKey] = true
		local extension = lib.internal and lib.internal.extension
		if extension and ns.EditModeChildPanels then
			ns.EditModeChildPanels:Register('lib-editmode-settings', extension, EditModeSystemSettingsDialog, 20)
		end
	end
	return registered
end

function EditModeTweaks:RefreshFadeCombatEvents()
	local needsCombatRefresh = false
	for _, target in pairs(self.fadeTargets or {}) do
		if target.enabled and target.showInCombat then
			needsCombatRefresh = true
			break
		end
	end
	local needsRegenRefresh = self.fadeSensorSetupPending == true or self.fadeMouseStatePending == true
	if needsCombatRefresh or needsRegenRefresh then
		if not self.fadeCombatEventFrame then
			self.fadeCombatEventFrame = CreateFrame('Frame')
			self.fadeCombatEventFrame:SetScript('OnEvent', function(_, event)
				self.fadeCombatActive = event == 'PLAYER_REGEN_DISABLED'
				if event == 'PLAYER_REGEN_ENABLED'
					and (self.fadeSensorSetupPending or self.fadeMouseStatePending) then
					self.fadeSensorSetupPending = false
					self.fadeMouseStatePending = false
					self:RefreshFadeGroups()
					return
				end
				for _, target in pairs(self.fadeTargets or {}) do self:UpdateFadeTarget(target) end
			end)
		end
		if not self.fadeCombatEventsRegistered then
			self.fadeCombatActive = type(InCombatLockdown) == 'function' and InCombatLockdown() == true or false
			self.fadeCombatEventFrame:RegisterEvent('PLAYER_REGEN_DISABLED')
			self.fadeCombatEventFrame:RegisterEvent('PLAYER_REGEN_ENABLED')
			self.fadeCombatEventsRegistered = true
		end
	elseif self.fadeCombatEventsRegistered then
		self.fadeCombatEventFrame:UnregisterAllEvents()
		self.fadeCombatEventsRegistered = false
		self.fadeCombatActive = nil
	end
end

function EditModeTweaks:RefreshFadeGroups()
	self.fadeTargets = self.fadeTargets or {}
	self.fadeTargetCache = self.fadeTargetCache or {}
	local manager = EditModeManagerFrame
	local systemFrames = manager and manager.registeredSystemFrames
	local nativeRoots = {}
	local wanted = {}
	if type(systemFrames) == 'table' then
		for _, frame in ipairs(systemFrames) do
			local key = self:GetFadeFrameKey(frame)
			if key then
				nativeRoots[#nativeRoots + 1] = frame
				self:RegisterFadeSystemSettingsForFrame(frame)
				local options = self:GetFadeFrameOptions(key)
				if self.settings.enabled == true and options.enabled == true then
					if self:AttachFadeTarget(key, frame) then wanted[key] = true end
				end
			end
		end
	end

	-- Preserve old configurations for any legacy Blizzard frames that were not
	-- registered as Edit Mode systems, while avoiding a second target for a frame
	-- already covered by one of the native systems above.
	for _, group in ipairs(legacyFadeGroups) do
		for _, frameName in ipairs(group.frameNames) do
			local frame = _G[frameName]
			local key = frame and self:GetFadeFrameKey(frame)
			local options = key and self:GetFadeFrameOptions(key)
			if frame and options and self.settings.enabled == true and options.enabled == true then
				local covered = false
				for _, root in ipairs(nativeRoots) do
					if IsFadeFrameWithin(frame, root) then covered = true; break end
				end
				if not covered and self:AttachFadeTarget(key, frame) then wanted[key] = true end
			end
		end
	end

	for key, target in pairs(self.fadeTargets) do
		if not wanted[key] then
			self:RestoreFadeTarget(target)
			self.fadeTargets[key] = nil
		end
	end
	for key, target in pairs(self.fadeTargetCache) do
		if not wanted[key] then
			if target.enabled then
				self:RestoreFadeTarget(target)
			elseif target.mouseStates then
				self:SetFadeTargetClickThrough(target, false)
			elseif target.sensor and target.sensorShouldShow == false then
				self:SetFadeSensorShown(target, false)
			end
		end
	end
	if next(wanted) then self:InstallFadeTooltipRefreshHooks() end
	if not (type(InCombatLockdown) == 'function' and InCombatLockdown()) then
		self.fadeSensorSetupPending = false
	end
	self:RefreshFadeCombatEvents()
end

function EditModeTweaks:Initialize()
	self.settings = ns:GetSettings('editModeTweaks')
	self:MigrateLegacySettings()
	if self.settings.enabled then self:Start() else self:Stop() end
	return true
end

function EditModeTweaks:Start()
	if self.settings.fpsInEditMode then self:SetupFPSCounter() end
	self:SetupNotificationEditModeFrames()
	self:RefreshFadeGroups()
	self:UpdateFPSFallback()
end

function EditModeTweaks:Stop()
	if self.fpsHandle then
		self.fpsHandle:Hide()
		if ns.EditModeVisibility then ns.EditModeVisibility:Unregister('fps') end
	end
	self:RestoreFPSFramePosition()
	self:UpdateFPSFallback()
	for key, entry in pairs(self.notificationEditModeFrames or {}) do
		entry.handle:Hide()
		self:RestoreNotificationFramePosition(entry)
		if entry.frame.SetScale then entry.frame:SetScale(entry.nativeScale or 1) end
		for index, auxiliaryFrame in ipairs(entry.auxiliaryFrames or {}) do
			if auxiliaryFrame and auxiliaryFrame.SetScale then
				auxiliaryFrame:SetScale(entry.nativeAuxiliaryScales[index] or 1)
			end
		end
		if ns.EditModeVisibility then ns.EditModeVisibility:Unregister(key) end
	end
	if self.notificationFrameEventFrame then self.notificationFrameEventFrame:UnregisterAllEvents() end
	self:RefreshFadeGroups()
end

function EditModeTweaks:OnSettingsChanged(setting)
	if setting == 'enabled' then
		if self.settings.enabled then self:Start() else self:Stop() end
		return
	end
	if not self.settings.enabled then return end
	if setting == 'stackNotifications' then
		self:ApplyNotificationLayout(self.activeLayout)
		self:SyncNotificationMoverRegistration()
		self:RefreshNotificationEditModeHandles()
	elseif setting == 'fpsInEditMode' then
		if self.settings.fpsInEditMode then self:SetupFPSCounter()
		else
			if self.fpsHandle then self.fpsHandle:Hide() end
			if ns.EditModeVisibility then ns.EditModeVisibility:Unregister('fps') end
			self:RestoreFPSFramePosition()
			self:UpdateFPSFallback()
		end
	elseif setting == 'fadeFrames' then
		self:RefreshFadeGroups()
	end
end

ns:RegisterModule('editModeTweaks', EditModeTweaks, defaults)
