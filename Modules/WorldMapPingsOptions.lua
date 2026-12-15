local _, ns = ...
local KEY = 'worldMapPings'

function ns:BuildWorldMapPinsOptions(panel, Check)
    local module = self.modules[KEY]
    local checks = {}
    local function Checkbox(label, setting, y, tooltip)
        local button = Check(panel, 'zTweaksWorldMapPins_' .. setting, label, KEY, setting, y, tooltip)
        checks[setting] = button
        return button
    end
    local function Heading(label, y)
        local text = panel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
        text:SetPoint('TOPLEFT', 18, y)
        text:SetText(label)
    end

    Checkbox('Enable WorldMap Pins', 'enabled', -76, 'Enable sharing and the native map pin enhancement.')
    Heading('Map Pin Sharing', -115)
    Checkbox('Broadcast map pins', 'broadcast', -134, 'Share new map pins with group members using zTweaks.')
    Checkbox('Automatically accept shared map pins', 'autoAccept', -162,
        'Place incoming pins automatically when the game allows it.')
    local protect = Checkbox('Protect manually placed map pins', 'protectPersonalWaypoint', -190,
        'Keep your current personal map pin and put incoming pins in chat.')
    protect:ClearAllPoints()
    protect:SetPoint('TOPLEFT', 32, -190)

    local label = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
    label:SetText('Share current map pin')
    label:SetPoint('TOPLEFT', 18, -229)
    local binding = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
    binding:SetSize(166, 24)
    binding:SetPoint('LEFT', label, 'RIGHT', 10, 0)
    binding:RegisterForClicks('AnyUp')
    local clear = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
    clear:SetSize(62, 24)
    clear:SetPoint('LEFT', binding, 'RIGHT', 5, 0)
    clear:SetText('Clear')
    local note = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    note:SetPoint('TOPLEFT', 18, -253)
    note:SetText('Use middle click, Mouse Button 4 or 5 on the map. Alt is optional.')

    Heading('Native Map Pin Enhancements', -289)
    Checkbox('Open chat when Shift-clicking a map pin', 'quickShare', -308,
        'Insert the link using your native chat-link modifier without changing the chat channel.')

    local capturing = false
    local function Refresh()
        local settings = ns:GetSettings(KEY)
        for setting, check in pairs(checks) do
            check:SetChecked(settings[setting])
            check:SetEnabled(setting == 'enabled' or (settings.enabled and (setting ~= 'protectPersonalWaypoint' or settings.autoAccept)))
        end
        binding:SetEnabled(settings.enabled)
        clear:SetEnabled(settings.enabled and settings.shareBinding ~= '')
        if not settings.enabled then capturing = false end
        binding:SetText(capturing and 'Click to bind' or module:BindingLabel(settings.shareBinding))
    end
    binding:SetScript('OnClick', function(_, button)
        local value = capturing and module:CaptureBinding(button)
        if value then
            capturing = false
            ns:SetSetting(KEY, 'shareBinding', value)
        else
            capturing = not capturing
            Refresh()
        end
    end)
    clear:SetScript('OnClick', function()
        capturing = false
        ns:SetSetting(KEY, 'shareBinding', '')
    end)
    panel:HookScript('OnShow', Refresh)
    panel:HookScript('OnHide', function() capturing = false end)
    module.RefreshOptions = Refresh
    Refresh()
end
