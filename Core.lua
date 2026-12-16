local addonName, ns = ...
ns.name = addonName
ns.modules = {}
ns.defaults = {}

local function CopyTable(source)
    if type(source) ~= 'table' then return source end
    local target = {}
    for key, value in pairs(source) do target[CopyTable(key)] = CopyTable(value) end
    return target
end

local function ActiveDatabase()
    if type(zTweaksCharDB) == 'table' and zTweaksCharDB.useCharacterSettings == true then return zTweaksCharDB end
    return zTweaksDB
end

function ns:IsCharacterSettings()
    return type(zTweaksCharDB) == 'table' and zTweaksCharDB.useCharacterSettings == true
end

-- Switching profiles needs a reload: individual modules cache settings tables
-- and own frames/hooks that cannot safely be rebound mid-session.
function ns:SetCharacterSettings(enabled)
    enabled = enabled == true
    if self:IsCharacterSettings() == enabled then return true end
    if (type(InCombatLockdown) == 'function' and InCombatLockdown()) or type(ReloadUI) ~= 'function' then return false end
    if enabled and type(zTweaksCharDB.modules) ~= 'table' then
        zTweaksCharDB.modules = CopyTable(zTweaksDB.modules or {})
    end
    zTweaksCharDB.useCharacterSettings = enabled
    ReloadUI()
    return true
end

function ns:RegisterModule(key, module, defaults)
    self.modules[key] = module
    self.defaults[key] = defaults
end

function ns:GetSettings(key)
    return ActiveDatabase().modules[key]
end

function ns:SetSetting(key, setting, value)
    self:GetSettings(key)[setting] = value
    local module = self.modules[key]
    if module and module.initialized then module:OnSettingsChanged(setting) end
    if self.RefreshOptionsState then self:RefreshOptionsState(key, setting) end
end

function ns:SetEnabled(key, enabled)
    self:GetSettings(key).enabled = enabled == true
    local module = self.modules[key]
    if module and module.initialized then
        if module.OnSettingsChanged then module:OnSettingsChanged('enabled')
        else module:Refresh() end
    end
    if self.RefreshOptionsState then self:RefreshOptionsState(key, 'enabled') end
end

local function InitializeModules()
    for key, module in pairs(ns.modules) do
        local db = ActiveDatabase()
        local settings = db.modules[key]
        if type(settings) ~= 'table' then settings = {}; db.modules[key] = settings end
        for field, value in pairs(ns.defaults[key]) do
            if settings[field] == nil then
                settings[field] = CopyTable(value)
            end
        end
        if not module.initialized then module.initialized = module:Initialize() == true end
    end
end

local events = CreateFrame('Frame')
events:RegisterEvent('ADDON_LOADED')
events:RegisterEvent('PLAYER_LOGIN')
events:SetScript('OnEvent', function(self, event, name)
    if event == 'ADDON_LOADED' and name == addonName then
        if type(zTweaksDB) ~= 'table' then zTweaksDB = {} end
        if type(zTweaksDB.modules) ~= 'table' then zTweaksDB.modules = {} end
        if type(zTweaksCharDB) ~= 'table' then zTweaksCharDB = {} end
        if type(zTweaksDB.modules) == 'table' then zTweaksDB.modules.auctionResolver = nil end
        if type(zTweaksCharDB.modules) == 'table' then zTweaksCharDB.modules.auctionResolver = nil end
        if zTweaksCharDB.useCharacterSettings and type(zTweaksCharDB.modules) ~= 'table' then
            zTweaksCharDB.modules = CopyTable(zTweaksDB.modules)
        end
    end
    if event == 'PLAYER_LOGIN' then
        ns.loggedIn = true
        InitializeModules()
        ns:InitializeOptions()
        self:UnregisterEvent('PLAYER_LOGIN')
    elseif ns.loggedIn then
        InitializeModules()
    end
end)
