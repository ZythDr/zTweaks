local _, ns = ...
local KEY = 'worldMapPings'

function ns:BuildWorldMapPinsOptions(panel, UI)
    local module, layout = self.modules[KEY], panel.layout
    local checks = {}
    local function Checkbox(label, setting, tooltip, dependsOn)
        checks[setting] = UI.Check(panel, 'zTweaksWorldMapPins_' .. setting, label, setting, tooltip, dependsOn, true)
    end

    Checkbox('Enable WorldMap Pins', 'enabled', 'Enable sharing and the native map pin enhancement.')
    layout:Heading('Map pin sharing')
    Checkbox('Broadcast map pins', 'broadcast', 'Share new map pins with group members using zTweaks.')
    Checkbox('Show incoming pin notices when broadcasts are off', 'notifyWhenBroadcastDisabled',
        'Keep local chat notices for valid incoming pins while your World Map broadcast button is off.')
    Checkbox('Automatically accept shared map pins', 'autoAccept',
        'Place incoming pins automatically when the game allows it. Automatic placement only runs while broadcasting is on.')
    Checkbox('Protect manually placed map pins', 'protectPersonalWaypoint',
        'Keep your current personal map pin and put incoming pins in chat.', 'autoAccept')

    layout:Text('Share current map pin', UI.labelFont)
    local controls = CreateFrame('Frame', nil, panel)
    layout:Add(controls, 24)
    local binding = UI.CreateButton(controls, nil, '', 166)
    binding:SetPoint('LEFT')
    binding:RegisterForClicks('AnyUp')
    local clear = UI.CreateButton(controls, nil, 'Clear', 62)
    clear:SetPoint('LEFT', binding, 'RIGHT', 8, 0)
    layout:Text('Use middle click, Mouse Button 4 or 5 on the map. Alt is optional.')

    layout:Heading('Native map pin enhancements')
    Checkbox('Open chat when Shift-clicking a map pin', 'quickShare',
        'Insert the link using your native chat-link modifier without changing the chat channel.')

    local capturing = false
    local function Refresh()
        local settings = ns:GetSettings(KEY)
        for setting, check in pairs(checks) do
            check:SetChecked(settings[setting])
            local enabled = setting == 'enabled' or (settings.enabled and (setting ~= 'protectPersonalWaypoint' or settings.autoAccept))
            check:SetEnabled(enabled)
            check:SetAlpha(enabled and 1 or .5)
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
