local _, ns = ...
local AddonCompartment = {
    records = {},
    sourceRecords = {},
    hiddenFrames = {},
    visibilityHooks = {},
    discoveryPasses = 0,
    active = false,
    nativeTriggerHidden = false,
    nativeEntries = {},
    nativeEntrySet = {},
    syntheticBySource = {},
    nativePresentation = false,
    nativeIconOverrides = {},
}
ns:RegisterModule('addonCompartment', AddonCompartment, {
    enabled = false,
    hideOriginalButtons = true,
    showSourceLabels = true,
})

local function IsInCombat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown() == true
end

local function EnsurePreferences(settings)
    for _, key in ipairs({'entryPrefs', 'order', 'manual', 'mergeOverrides'}) do
        if type(settings[key]) ~= 'table' then settings[key] = {} end
    end
end

local function GetOptionalLibrary(name)
    if not LibStub then return nil end
    local ok, library = pcall(function() return LibStub(name, true) end)
    if ok then return library end
end

local function StablePart(value)
    value = tostring(value or ''):lower():gsub('[^%w%-_]+', '-')
    return value:gsub('^%-+', ''):gsub('%-+$', '')
end

-- Resolve shortcut owners from installed addon folders. Avoid using dynamic LDB
-- 'text' values (gold/coordinates/etc.) as the menu's stable display name.
local function CleanAddonTitle(title)
    if type(title) ~= 'string' then return nil end
    title = title:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
    title = title:gsub('^%s+', ''):gsub('%s+$', '')
    return title ~= '' and title or nil
end

-- Leatrix Plus can wrap non-LibDBIcon minimap buttons in frames named
-- LeaPlusCustomIcon_<original frame name>.  That prefix describes the wrapper,
-- NOT the owning addon, and must never be used as a shortcut title.
local function UnwrapMinimapName(name)
    name = tostring(name or '')
    name = name:gsub('^LeaPlusCustomIcon_+', '')
    name = name:gsub('^LeaPlusCustomIcon', '')
    name = name:gsub('^LibDBIcon%d+_', '')
    return name
end

local function FriendlyButtonName(name)
    name = UnwrapMinimapName(name)
    name = name:gsub('MinimapButton$', ''):gsub('MiniMapButton$', '')
    name = name:gsub('ButtonMinimap$', ''):gsub('BoutonMinimap$', '')
    name = name:gsub('Minimap$', ''):gsub('MiniMap$', '')
    name = name:gsub('Button$', '')
    return name
end

-- Select the icon artwork, NOT the circular minimap decoration. A button may
-- expose several textures (tracking border, black background, hover highlight,
-- actual icon), and GetRegions() does not guarantee the icon is first.
-- GetTexture() returns numeric FileIDs in modern WoW, even when the source
-- was set with a readable path. Resolve known stock decorations to IDs once.
local decorativePaths = {
    'Interface/Minimap/UI-Minimap-Background',
    'Interface/Minimap/MiniMap-TrackingBorder',
    'Interface/Minimap/UI-Minimap-ZoomButton-Highlight',
    'Interface/Buttons/UI-Quickslot2',
    'Interface/Icons/INV_Misc_QuestionMark',
}
local decorativeIDs
local function IsDecorativeFileID(id)
    if type(GetFileIDFromPath) ~= 'function' then return false end
    if not decorativeIDs then
        decorativeIDs = {}
        for _, path in ipairs(decorativePaths) do
            local ok, value = pcall(GetFileIDFromPath, path)
            if ok and type(value) == 'number' and value > 0 then decorativeIDs[value] = true end
        end
    end
    return decorativeIDs[id] == true
end

local function IsUsefulIcon(value)
    -- Custom addon textures may use negative temporary FileIDs in CASC.
    if type(value) == 'number' then return value ~= 0 and not IsDecorativeFileID(value) end
    if type(value) ~= 'string' or value == '' or value == '?' then return false end
    local lower = value:lower():gsub('/', '\\')
    if lower:find('questionmark', 1, true) or lower:find('unknownicon', 1, true)
        or lower:find('ui%-whitetexture') or lower:find('white8x8', 1, true) then return false end
    -- These are the stock minimap BUTTON decoration textures, not addon art.
    -- In particular UI-Minimap-Background yields the black circles in the screenshot.
    if lower:find('interface\\minimap\\ui%-minimap') or lower:find('interface\\minimap\\minimap%-trackingborder')
        or lower:find('interface\\minimap\\minimap%-zoom') then return false end
    if lower:find('ui%-quickslot') or lower:find('ui%-panel%-button')
        or lower:find('ui%-dialogbox') then return false end
    return true
end

local function TextureArtwork(region)
    if region == nil then return nil, nil end
    if type(region) == 'string' or type(region) == 'number' then
        return IsUsefulIcon(region) and region or nil, nil
    end
    if type(region) ~= 'table' and type(region) ~= 'userdata' then return nil, nil end
    -- GetTexture on an atlas-backed region can return its entire atlas sheet.
    -- Hand the atlas name to Blizzard instead, so it can retain the crop.
    if type(region.GetAtlas) == 'function' then
        local ok, atlas = pcall(region.GetAtlas, region)
        if ok and type(atlas) == 'string' and atlas ~= '' then return nil, atlas end
    end
    if type(region.GetTexture) == 'function' then
        local ok, texture = pcall(region.GetTexture, region)
        if ok and IsUsefulIcon(texture) then return texture, nil end
    end
    return nil, nil
end

local function GetMinimapButtonIcon(button)
    if not button then return nil, nil end
    -- Standard LibDBIcon uses button.icon. Prefer explicit icon properties.
    for _, field in ipairs({'icon', 'Icon', 'IconTexture', 'iconTexture', 'texture', 'Texture'}) do
        local texture, atlas = TextureArtwork(button[field])
        if texture or atlas then return texture, atlas end
    end

    local bestTexture, bestAtlas, bestScore
    local visited = {}
    local examined = 0
    local function consider(region, depth)
        if not region or visited[region] or examined >= 80 then return end
        visited[region] = true
        examined = examined + 1
        local objectType = type(region.GetObjectType) == 'function' and region:GetObjectType()
        if objectType == 'Texture' then
            local texture, atlas = TextureArtwork(region)
            if texture or atlas then
                local score = 0
                local regionName = type(region.GetName) == 'function' and region:GetName()
                local lowerName = type(regionName) == 'string' and regionName:lower() or ''
                if lowerName:find('icon', 1, true) then score = score + 60 end
                if lowerName:find('border', 1, true) or lowerName:find('background', 1, true)
                    or lowerName:find('highlight', 1, true) then score = score - 100 end
                if type(region.GetDrawLayer) == 'function' then
                    local layer = region:GetDrawLayer()
                    if layer == 'ARTWORK' then score = score + 30
                    elseif layer == 'OVERLAY' then score = score + 12
                    elseif layer == 'BACKGROUND' then score = score - 30
                    elseif layer == 'HIGHLIGHT' then score = score - 100 end
                end
                if type(region.GetWidth) == 'function' and type(region.GetHeight) == 'function' then
                    local w, h = region:GetWidth(), region:GetHeight()
                    if type(w) == 'number' and type(h) == 'number' then
                        if w >= 12 and w <= 40 and h >= 12 and h <= 40 then score = score + 20 end
                        if w >= 46 or h >= 46 then score = score - 35 end
                    end
                end
                -- Prefer the original button's own icon to unrelated child decorations.
                score = score - depth * 4
                -- Never fall back to an unidentified, low-confidence region.
                -- Background and border textures can be numeric FileIDs too.
                if score >= 10 and (bestScore == nil or score > bestScore) then
                    bestTexture, bestAtlas, bestScore = texture, atlas, score
                end
            end
        end
        if depth < 2 and type(region.GetRegions) == 'function' then
            for _, part in ipairs({region:GetRegions()}) do consider(part, depth + 1) end
        end
        if depth < 2 and type(region.GetChildren) == 'function' then
            for _, child in ipairs({region:GetChildren()}) do consider(child, depth + 1) end
        end
    end
    consider(button, 0)
    -- A button normal texture is frequently a border. Only trust it if no
    -- actual artwork could be found and it passes the same decoration filter.
    if bestTexture or bestAtlas then return bestTexture, bestAtlas end
    local normal = type(button.GetNormalTexture) == 'function' and button:GetNormalTexture()
    if normal and type(normal.GetWidth) == 'function' and type(normal.GetHeight) == 'function' then
        local width, height = normal:GetWidth(), normal:GetHeight()
        if type(width) == 'number' and type(height) == 'number'
            and width >= 12 and width <= 40 and height >= 12 and height <= 40 then
            return TextureArtwork(normal)
        end
    end
    return nil, nil
end

function AddonCompartment:GetTocArtwork(folder)
    if type(folder) ~= 'string' or folder == '' then return nil, nil end
    local api = _G.C_AddOns
    local metadata = api and api.GetAddOnMetadata or _G.GetAddOnMetadata
    if type(metadata) ~= 'function' then return nil, nil end
    local ok, value = pcall(metadata, folder, 'IconTexture')
    if ok and IsUsefulIcon(value) then
        -- File IDs can also be represented as text in TOC metadata.
        if type(value) == 'string' and value:match('^%d+$') then value = tonumber(value) end
        return value, nil
    end
    ok, value = pcall(metadata, folder, 'IconAtlas')
    if ok and type(value) == 'string' and value ~= '' then return nil, value end
    return nil, nil
end

function AddonCompartment:GetInstalledAddonTitles()
    if self.installedTitles then return self.installedTitles end
    local api = _G.C_AddOns
    local getCount = api and api.GetNumAddOns or _G.GetNumAddOns
    local getInfo = api and api.GetAddOnInfo or _G.GetAddOnInfo
    local titles = {}
    if type(getCount) == 'function' and type(getInfo) == 'function' then
        local ok, count = pcall(getCount)
        if ok and type(count) == 'number' then
            for index = 1, count do
                local success, folder, title = pcall(getInfo, index)
                if success and type(folder) == 'string' and folder ~= '' then
                    titles[#titles+1] = {folder = folder, normalized = folder:lower():gsub('[^%w]', ''), title = CleanAddonTitle(title) or folder}
                end
            end
        end
    end
    -- Prefer the longest folder match, e.g. MyLayerTracker before MyLayer.
    table.sort(titles, function(a,b) return #a.normalized > #b.normalized end)
    self.installedTitles = titles
    return titles
end

function AddonCompartment:GetFriendlyName(rawName, object)
    local raw = tostring(rawName or '')
    local cleaned = FriendlyButtonName(raw)
    local key = cleaned:lower():gsub('[^%w]', '')
    local owner
    for _, entry in ipairs(self:GetInstalledAddonTitles()) do
        if key ~= '' and entry.normalized ~= '' and key:sub(1, #entry.normalized) == entry.normalized then
            owner = entry.folder
            return entry.title, owner
        end
    end
    -- Named LDB launchers frequently carry a stable label but variable text.
    local label = object and CleanAddonTitle(object.label)
    return label or cleaned, owner
end

-- Do not import or hide stock clock/time controls, even if an unusual
-- Blizzard frame is parented to the minimap. Apply to all discovery paths.
local function IsStockClockButton(button, name)
    name = UnwrapMinimapName(name):lower()
    if name:find('^timemanagerclock') or name:find('^gametime')
        or name:find('^minimapclock') then return true end
    local parent = button and button.GetParent and button:GetParent()
    for _ = 1, 4 do
        if not parent then break end
        local parentName = parent.GetName and parent:GetName()
        parentName = UnwrapMinimapName(parentName):lower()
        if parentName:find('^timemanagerclock') or parentName:find('^gametime')
            or parentName:find('^minimapclock') then return true end
        parent = parent.GetParent and parent:GetParent()
    end
    return false
end

function AddonCompartment:GetCapabilityStatus()
    local frame = _G.AddonCompartmentFrame
    local registry = frame and frame.registeredAddons
    local canReadBlizzard = type(registry) == 'table'
        and type(frame.RegisterAddon) == 'function'
        and type(frame.UpdateDisplay) == 'function'
    return {
        blizzard = canReadBlizzard == true,
        reason = canReadBlizzard and nil or 'Blizzard compartment registry is unavailable or unrecognized.',
        runtimeCallbacksVerified = canReadBlizzard,
        registrationHookVerified = canReadBlizzard,
        ldb = GetOptionalLibrary('LibDataBroker-1.1') ~= nil,
        libDBIcon = GetOptionalLibrary('LibDBIcon-1.0') ~= nil,
    }
end

function AddonCompartment:OnDataObjectCreated(_, name, object)
    if self.active and type(name) == 'string' and type(object) == 'table' then
        self:QueueDiscovery()
    end
end

function AddonCompartment:RegisterLDBCallback(ldb)
    if self.ldbCallbackLibrary == ldb then return end
    self:UnregisterLDBCallback()
    if not ldb or type(ldb.RegisterCallback) ~= 'function' then return end
    local ok = pcall(ldb.RegisterCallback, ldb, self, 'LibDataBroker_DataObjectCreated', 'OnDataObjectCreated')
    if ok then self.ldbCallbackLibrary = ldb end
end

function AddonCompartment:InstallBlizzardRegistrationHook()
    local frame = _G.AddonCompartmentFrame
    if not frame or not self.capability or not self.capability.blizzard
        or self.capability.registrationHookVerified ~= true
        or type(frame.RegisterAddon) ~= 'function' or type(hooksecurefunc) ~= 'function' then return end
    self.hookedRegistrationFrames = self.hookedRegistrationFrames or {}
    if self.hookedRegistrationFrames[frame] then return end
    local ok = pcall(hooksecurefunc, frame, 'RegisterAddon', function()
        if self.active then self:QueueDiscovery() end
    end)
    if ok then self.hookedRegistrationFrames[frame] = true end
end

function AddonCompartment:UnregisterLDBCallback()
    local ldb = self.ldbCallbackLibrary
    if ldb and type(ldb.UnregisterCallback) == 'function' then
        pcall(ldb.UnregisterCallback, ldb, self, 'LibDataBroker_DataObjectCreated')
    end
    self.ldbCallbackLibrary = nil
end

function AddonCompartment:AddBlizzardSources()
    local frame = _G.AddonCompartmentFrame
    local capability = self.capability or self:GetCapabilityStatus()
    if not capability.blizzard then return end
    local duplicates = {}
    for index, entry in ipairs(self.nativeEntries or frame.registeredAddons) do
        if type(entry) == 'table' then
            local name = entry.text or entry.label or entry.name or entry.addonName or ('Compartment entry ' .. index)
            local owner = entry.addonName or entry.addon or entry.owner or entry.id
            local baseID = type(owner) == 'string' and owner or ('label:' .. StablePart(name))
            if baseID == '' then baseID = 'entry-' .. index end
            duplicates[baseID] = (duplicates[baseID] or 0) + 1
            local id = 'blizzard:' .. baseID
            if duplicates[baseID] > 1 then id = id .. '#' .. duplicates[baseID] end
            local ownerHint = type(owner) == 'string' and owner or nil
            self.sourceRecords[id] = {
                sourceKind = 'blizzard', sourceId = id, sourceIds = {id},
                displayName = tostring(name), icon = entry.icon or entry.iconTexture, iconAtlas = entry.iconAtlas,
                ownerHint = ownerHint, actionDescriptor = {kind = 'blizzard', entry = entry},
                originalFrame = nil, isActionUsable = type(entry.func) == 'function' or type(entry.addonName) == 'string',
                status = 'native Blizzard action handled by original menu',
                includedByDefault = true,
            }
        end
    end
end

function AddonCompartment:AddLDBSources(ldb)
    if not ldb or type(ldb.DataObjectIterator) ~= 'function' then return end
    local ok, iterationError = pcall(function()
        for name, object in ldb:DataObjectIterator() do
            if type(name) == 'string' and type(object) == 'table' then
                local onClick = type(object.OnClick) == 'function'
                local id = 'ldb:' .. name
                self.sourceRecords[id] = {
                    sourceKind = 'ldb', sourceId = id, sourceIds = {id},
                    displayName = tostring(object.label or (object.type == 'launcher' and object.text) or name), icon = object.icon,
                    ownerHint = nil, actionDescriptor = onClick and {kind = 'ldb', object = object, name = name} or nil,
                    originalFrame = nil, isActionUsable = onClick,
                    status = onClick and 'ready' or 'informational LDB object; no OnClick action',
                    ldbType = object.type,
                    includedByDefault = false,
                }
            end
        end
    end)
    if not ok then self.libraryWarning = 'LibDataBroker discovery failed: ' .. tostring(iterationError) end
end

function AddonCompartment:AddLibDBIconSources(dbicon, ldb)
    if not dbicon then return end
    local names
    if type(dbicon.GetButtonList) == 'function' then
        local ok, result = pcall(dbicon.GetButtonList, dbicon)
        if ok and type(result) == 'table' then names = result end
    end
    if not names and type(dbicon.objects) == 'table' then
        names = {}
        for name in pairs(dbicon.objects) do names[#names + 1] = name end
    end
    if not names then return end
    for _, name in ipairs(names) do
        local button
        if type(dbicon.GetMinimapButton) == 'function' then
            local ok, result = pcall(dbicon.GetMinimapButton, dbicon, name)
            if ok then button = result end
        end
        local object
        if ldb and type(ldb.GetDataObjectByName) == 'function' then
            local ok, result = pcall(ldb.GetDataObjectByName, ldb, name)
            if ok then object = result end
        end
        object = object or (button and (button.dataObject or button.dataobj))
        if button and not IsStockClockButton(button, button.GetName and button:GetName()) then
            local frameName = button.GetName and button:GetName()
            local id = 'minimap:' .. StablePart(frameName or name)
            local friendlyTitle, owner = self:GetFriendlyName(name, object)
            local action = object and type(object.OnClick) == 'function'
                and {kind = 'ldb', object = object, name = name}
                or (not (button.IsProtected and button:IsProtected()) and button.GetScript
                    and type(button:GetScript('OnClick')) == 'function'
                    and {kind = 'minimap', frame = button} or nil)
            -- Retain LDB separately, even when it has a LibDBIcon button.  The
            -- broker itself defaults to Available, and the associated minimap
            -- shortcut is included by default. The two merge by exact name.
            local buttonIcon, buttonAtlas = GetMinimapButtonIcon(button)
            self.sourceRecords[id] = {
                sourceKind = 'minimap', sourceId = id, sourceIds = {id},
                displayName = friendlyTitle,
                icon = buttonIcon or (not buttonAtlas and object and object.icon), iconAtlas = buttonAtlas,
                ownerHint = owner or tostring(name), ownerFolder = owner,
                linkedLDBSourceID = self.sourceRecords['ldb:' .. tostring(name)] and ('ldb:' .. tostring(name)) or nil,
                includedByDefault = true, hideEligible = true,
                originalFrame = button, actionDescriptor = action,
                isActionUsable = action ~= nil,
                status = action and 'ready' or 'source action is unavailable or protected',
            }
            -- Preserve legacy preferences written when this button had an ldb:
            -- ID. Do not change a newer minimap: preference already present.
            local old = self.settings and self.settings.entryPrefs and self.settings.entryPrefs['ldb:' .. tostring(name)]
            local prefs = self.settings and self.settings.entryPrefs
            if old and prefs and not prefs[id] then
                prefs[id] = {}
                for _, key in ipairs({'included','minimapButtonVisible','keepMinimapButton','keepVisible','customLabel'}) do
                    if old[key] ~= nil then prefs[id][key] = old[key] end
                end
            end
        end
    end
end

-- Non-LibDBIcon buttons are not required to be parented to Minimap.
-- Some create a button on UIParent and merely anchor it to the map.
local function IsMinimapRelatedFrame(button)
    local parent = button
    for _ = 1, 6 do
        if parent == _G.Minimap or parent == _G.MinimapCluster then return true end
        parent = parent and parent.GetParent and parent:GetParent()
        if not parent then break end
    end
    -- Cross-parent minimap buttons can be anchored to the minimap.
    if type(button.GetNumPoints) == 'function' and type(button.GetPoint) == 'function' then
        local count = math.min(button:GetNumPoints() or 0, 8)
        for i = 1, count do
            local _, relative = button:GetPoint(i)
            if relative == _G.Minimap or relative == _G.MinimapCluster then return true end
        end
    end
    -- Last resort: a plausible minimap control physically near the map.
    -- Requiring both an addon-like frame name and map proximity prevents us
    -- from importing similarly named controls elsewhere in the UI.
    if button.GetCenter and _G.Minimap and _G.Minimap.GetCenter then
        local x, y = button:GetCenter()
        local mx, my = _G.Minimap:GetCenter()
        if type(x) == 'number' and type(y) == 'number'
            and type(mx) == 'number' and type(my) == 'number' then
            local radius = math.max(_G.Minimap.GetWidth and _G.Minimap:GetWidth() or 160,
                _G.Minimap.GetHeight and _G.Minimap:GetHeight() or 160) * 1.6
            local dx, dy = x - mx, y - my
            return dx * dx + dy * dy <= radius * radius
        end
    end
    return false
end

local excludedCustom = {
    minimap=true,minimapclust=true,minimapcluster=true,minimapzoomout=true,minimapzoomin=true,
    minimaptracking=true,minimaptrackingbutton=true,minimapmailframe=true,minimapzonetextbutton=true,
    minimaptogglebutton=true,minimapworldmapbutton=true,minimapvoicechatbutton=true,minimapqueuebutton=true,
    minimapdifficulty=true,minimapbattlefieldframe=true,minimapcompasstexture=true,gametimeframe=true,addoncompartmentframe=true,
    timemanagerclockbutton=true,timemanagerclockframe=true,minimapclockbutton=true,minimapclockframe=true,gameclockframe=true,
    timemanagerclock=true,timemanagerclocktime=true,
    minimapclustertrackingbutton=true,minimapindicatorframe=true,expansionlandingpageminimapbutton=true,
}

function AddonCompartment:ConsiderCustomMinimapButton(button)
    if not button or not button.GetName then return false end
    local name = button:GetName()
    if type(name) ~= 'string' or name == '' then return false end
    local raw = name:lower()
    local normalized = raw:gsub('[^%w]', '')
    local buttonType = button.GetObjectType and button:GetObjectType()
    local addonNamed = raw:find('minimap', 1, true) or raw:find('libdbicon', 1, true)
        or raw:find('^leapluscustomicon_')
    if not addonNamed or excludedCustom[normalized] or IsStockClockButton(button, name)
        or (buttonType ~= 'Button' and buttonType ~= 'CheckButton')
        or (button.IsProtected and button:IsProtected())
        or not button.GetScript or type(button:GetScript('OnClick')) ~= 'function'
        or not IsMinimapRelatedFrame(button) then return false end

    -- Use actual frame identity to avoid importing twice when LibDBIcon has
    -- already registered the original button (or Leatrix has wrapped it).
    for _, record in pairs(self.sourceRecords) do
        if record.originalFrame == button then return false end
    end
    local id = 'minimap:' .. name
    local title, owner = self:GetFriendlyName(name)
    local icon, iconAtlas = GetMinimapButtonIcon(button)
    self.sourceRecords[id] = {
        sourceKind='minimap',sourceId=id,sourceIds={id},displayName=title,
        icon=icon,iconAtlas=iconAtlas,ownerHint=owner or FriendlyButtonName(name),ownerFolder=owner,
        actionDescriptor={kind='minimap',frame=button},originalFrame=button,
        isActionUsable=true,status='ready: identified custom minimap button',
        hideEligible=true,includedByDefault=true,
    }
    return true
end

-- Detached minimap buttons may have any parent. Keep the fallback scan,
-- but yield between batches instead of enumerating an entire UI in one frame.
function AddonCompartment:ScanDetachedButtons()
    if self.enumerationJob or type(EnumerateFrames) ~= 'function' then return end
    if IsInCombat() then
        self.forceFullEnumeration = true
        self.pendingCombatRefresh = true
        return
    end
    self.forceFullEnumeration = false
    local job = {}
    self.enumerationJob = job
    local candidate = EnumerateFrames()
    local scanned, yielded = 0, false
    local function Step()
        if self.enumerationJob ~= job then return end
        -- EnumerateFrames includes protected Blizzard frames. A batch can start
        -- out of combat and resume from its timer after combat has begun.
        if IsInCombat() then
            self.enumerationJob = nil
            self.forceFullEnumeration = true
            self.pendingCombatRefresh = true
            return
        end
        local limit = math.min(scanned + 200, 20000)
        while candidate and scanned < limit do
            scanned = scanned + 1
            local name = candidate.GetName and candidate:GetName()
            if type(name) == 'string' then
                local raw = name:lower()
                if raw:find('minimap', 1, true) or raw:find('libdbicon', 1, true)
                    or raw:find('^leapluscustomicon_') then
                    self.enumeratedButtons[candidate] = true
                end
            end
            candidate = EnumerateFrames(candidate)
        end
        if candidate and scanned < 20000 then
            yielded = true
            C_Timer.After(0, Step)
        else
            self.enumerationJob = nil
            self.lastFullEnumeration = type(GetTime) == 'function' and GetTime() or math.huge
            self.lastEnumerationCount = scanned
            if yielded then self:QueueDiscovery() end
        end
    end
    Step()
end

function AddonCompartment:AddCustomMinimapSources()
    local parents = {_G.Minimap, _G.MinimapCluster}
    local queue, seen = {}, {}
    for _, parent in pairs(parents) do
        if parent and not seen[parent] then
            seen[parent] = true
            queue[#queue + 1] = {frame = parent, depth = 0}
        end
    end
    local processed, index = 0, 1
    while index <= #queue and processed < 400 do
        local nextItem = queue[index]
        index = index + 1
        local parent = nextItem.frame
        if type(parent.GetChildren) == 'function' then
            local children = {parent:GetChildren()}
            for _, button in ipairs(children) do
                if not seen[button] and processed < 400 then
                    processed = processed + 1
                    seen[button] = true
                    self:ConsiderCustomMinimapButton(button)
                    local name = button.GetName and button:GetName()
                    local raw = type(name) == 'string' and name:lower() or ''
                    local normalized = raw:gsub('[^%w]', '')
                    local buttonType = button.GetObjectType and button:GetObjectType()
                    if nextItem.depth < 3 and type(button.GetChildren) == 'function'
                        and buttonType ~= 'Button' and buttonType ~= 'CheckButton'
                        and (raw:find('minimap',1,true) or raw:find('leaplus',1,true)
                            or raw:find('icon',1,true) or raw:find('button',1,true))
                        and not excludedCustom[normalized] and not IsStockClockButton(button,name) then
                        queue[#queue + 1] = {frame=button, depth=nextItem.depth + 1}
                    end
                end
            end
        end
    end

    -- Fallback for UIParent / other addon-owned parented frames. WoW's
    -- EnumerateFrames enumerates frames regardless of parent or anchor.
    -- Run ONLY when doing an explicit discovery pass, never in OnUpdate.
    -- Cache candidate references between passes to avoid rescanning all UI
    -- frames on every hover of the native compartment trigger.
    self.enumeratedButtons = self.enumeratedButtons or setmetatable({}, {__mode = 'k'})
    local shouldEnumerate = not self.lastFullEnumeration or self.forceFullEnumeration
    if shouldEnumerate then self:ScanDetachedButtons() end
    for button in pairs(self.enumeratedButtons) do
        self:ConsiderCustomMinimapButton(button)
    end
end

-- Read newly registered Blizzard entries without replacing Blizzard's frame or scripts.
-- The native registry is an internal API. Keep original entry table identities and
-- restore them in their original order whenever zTweaks is disabled.
function AddonCompartment:CaptureNativeEntries()
    local native = _G.AddonCompartmentFrame
    if not native or type(native.registeredAddons) ~= 'table' then return false end
    for _, entry in ipairs(native.registeredAddons) do
        if type(entry) == 'table' and not entry.__zTweaksSynthetic and not self.nativeEntrySet[entry] then
            self.nativeEntrySet[entry] = true
            self.nativeEntries[#self.nativeEntries + 1] = entry
        end
    end
    return true
end

local function MatchName(text)
    text = UnwrapMinimapName(text):lower()
    text = text:gsub('minimapbutton', ''):gsub('minimap', '')
    text = text:gsub('button$', ''):gsub('launcher$', ''):gsub('bouton$', '')
    return text:gsub('[^%w]', '')
end

-- A duplicate must match an existing Blizzard entry unequivocally.
-- Multiple unrelated entries belonging to one add-on are kept distinct.
function AddonCompartment:FindAutomaticMatches()
    local official = {}
    for id, record in pairs(self.sourceRecords) do
        if record.sourceKind == 'blizzard' then
            for _, token in ipairs({record.displayName, record.ownerHint}) do
                local key = MatchName(token)
                if key ~= '' then
                    official[key] = official[key] or {}
                    -- A native entry whose name and owner match is still ONE
                    -- candidate; never count it twice.
                    local seen = false
                    for _, old in ipairs(official[key]) do if old == id then seen = true end end
                    if not seen then official[key][#official[key] + 1] = id end
                end
            end
        end
    end
    local matches = {}
    for id, record in pairs(self.sourceRecords) do
        if record.sourceKind == 'minimap' or record.sourceKind == 'ldb' then
            local candidates, matched = {}, {}
            for _, token in ipairs({record.displayName, record.ownerHint}) do
                local key = MatchName(token)
                for _, nativeID in ipairs(official[key] or {}) do
                    if not matched[nativeID] then candidates[#candidates + 1] = nativeID; matched[nativeID] = true end
                end
            end
            if #candidates == 1 then matches[id] = candidates[1] end
        end
    end
    -- A LibDBIcon button is explicitly registered under an LDB object name.
    -- This is stronger evidence than a similar display label. Prefer the
    -- Blizzard entry if present; otherwise keep the minimap as the primary.
    for id, record in pairs(self.sourceRecords) do
        if record.sourceKind == 'minimap' and record.linkedLDBSourceID then
            local ldbID = record.linkedLDBSourceID
            matches[ldbID] = matches[id] or id
        end
    end
    -- Custom minimap buttons can also correspond to a broker whose registry
    -- name exactly matches the cleaned frame name. Require uniqueness so that
    -- multiple broker actions from one addon are never silently collapsed.
    local byName = {}
    for id, record in pairs(self.sourceRecords) do
        if record.sourceKind == 'ldb' then
            local key = MatchName(id:sub(5))
            if key ~= '' then
                byName[key] = byName[key] or {}
                byName[key][#byName[key] + 1] = id
            end
        end
    end
    for id, record in pairs(self.sourceRecords) do
        if record.sourceKind == 'minimap' and not record.linkedLDBSourceID then
            local frameName = record.originalFrame and record.originalFrame.GetName and record.originalFrame:GetName()
            local key = MatchName(frameName)
            local sources = byName[key]
            if sources and #sources == 1 and sources[1] ~= id and not matches[sources[1]] then
                matches[sources[1]] = matches[id] or id
            end
        end
    end
    return matches
end

function AddonCompartment:ResolvePresentation(record, sources)
    -- One action, independently resolved name and artwork. Prefer a real
    -- minimap icon, then the existing Blizzard artwork, then the owning
    -- addon's TOC icon (shown in the AddOn List), then broker artwork.
    local native, namedMinimap, icon, iconAtlas, iconSource
    local iconRank
    local ownerFolders = {}
    for _, source in ipairs(sources) do
        if source.sourceKind == 'blizzard' then native = native or source end
        if source.sourceKind == 'minimap' and source.ownerFolder then namedMinimap = namedMinimap or source end
        if source.ownerFolder then ownerFolders[source.ownerFolder] = true end
        local rank = source.sourceKind == 'minimap' and 1
            or source.sourceKind == 'blizzard' and 2 or 4
        local sourceIcon = IsUsefulIcon(source.icon) and source.icon or nil
        local sourceAtlas = type(source.iconAtlas) == 'string' and source.iconAtlas ~= '' and source.iconAtlas or nil
        if (sourceIcon or sourceAtlas) and (not iconRank or rank < iconRank) then
            icon, iconAtlas, iconRank, iconSource = sourceIcon, sourceAtlas, rank, source.sourceId
        end
    end
    if native then
        record.displayName = native.displayName
    elseif namedMinimap then
        record.displayName = namedMinimap.displayName
    end
    -- A placeholder or broker data-source artwork should never outrank an
    -- identifiable addon's IconTexture/IconAtlas metadata.
    if not iconRank or iconRank >= 4 then
        for folder in pairs(ownerFolders) do
            local tocIcon, tocAtlas = self:GetTocArtwork(folder)
            if tocIcon or tocAtlas then
                icon, iconAtlas, iconSource = tocIcon, tocAtlas, 'toc:' .. folder
                break
            end
        end
    end
    record.icon, record.iconAtlas, record.iconSource = icon, iconAtlas, iconSource
end

-- Generate native compartment descriptors for imported sources. Blizzard's
-- renderer handles visuals, hover, layout, tooltips and all native entries.
function AddonCompartment:GetNativeDescriptor(record)
    local id = record.sourceId
    local descriptor = self.syntheticBySource[id]
    if not descriptor then
        descriptor = {notCheckable = true, registerForAnyClick = true, __zTweaksSynthetic = true}
        descriptor.func = function(menuRow, inputData)
            local mouse = type(inputData) == 'table' and inputData.buttonName or inputData
            local source = descriptor.source
            self:DispatchAction(source, mouse or 'LeftButton', (source and source.originalFrame) or menuRow)
        end
        descriptor.funcOnEnter = function(button)
            local source = descriptor.source
            local object = source and source.actionDescriptor and source.actionDescriptor.object
            if object and type(object.OnEnter) == 'function' then
                pcall(object.OnEnter, button)
            elseif object and type(object.OnTooltipShow) == 'function' then
                GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
                pcall(object.OnTooltipShow, GameTooltip)
                GameTooltip:Show()
            elseif GameTooltip then
                GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
                GameTooltip:SetText(source and source.displayLabel or 'Addon shortcut')
                GameTooltip:Show()
            end
        end
        descriptor.funcOnLeave = function(button)
            local source = descriptor.source
            local object = source and source.actionDescriptor and source.actionDescriptor.object
            if object and type(object.OnLeave) == 'function' then pcall(object.OnLeave, button) end
            if GameTooltip then GameTooltip:Hide() end
        end
        self.syntheticBySource[id] = descriptor
    end
    descriptor.source = record
    local previousArtwork = descriptor._ztArtworkKey
    descriptor.text = record.displayLabel
    descriptor.icon = record.icon
    descriptor.iconAtlas = record.iconAtlas
    if not descriptor.icon and not descriptor.iconAtlas then
        descriptor.icon = 'Interface\\Icons\\INV_Misc_QuestionMark'
    end
    descriptor._ztArtworkKey = tostring(descriptor.text) .. '|' .. tostring(descriptor.icon) .. '|' .. tostring(descriptor.iconAtlas)
    if previousArtwork ~= descriptor._ztArtworkKey then self.syntheticArtworkChanged = true end
    return descriptor
end

function AddonCompartment:RestoreNativeIcons()
    for native, original in pairs(self.nativeIconOverrides) do
        native.icon = original.value
        native.iconAtlas = original.atlasValue
        self.nativeIconOverrides[native] = nil
    end
end

local function NativeArtworkKey(native)
    return tostring(native.icon) .. '|' .. tostring(native.iconAtlas)
end

function AddonCompartment:ApplyNativeRegistry()
    if not self.active or self.nativeApplying then return false end
    if IsInCombat() then self.pendingCombatRefresh = true; return false end
    local frame = _G.AddonCompartmentFrame
    if not self.capability or not self.capability.blizzard or not frame then return false end
    if type(frame.registeredAddons) ~= 'table' or type(frame.UpdateDisplay) ~= 'function' then return false end
    self:CaptureNativeEntries()
    -- Track visual changes independently of the list of entry tables: a
    -- replacement icon may arrive after the compartment was already built.
    local previouslyAppliedIcons = self.preDiscoveryIconSnapshot or {}
    self.preDiscoveryIconSnapshot = nil
    for native in pairs(self.nativeIconOverrides) do previouslyAppliedIcons[native] = NativeArtworkKey(native) end
    self:RestoreNativeIcons()
    local iconAppearanceChanged = false
    self.syntheticArtworkChanged = false
    local entries = {}
    for _, record in ipairs(self.includedEntries or {}) do
        local native
        -- Keep the ORIGINAL Blizzard entry table, including all its callbacks.
        for _, original in ipairs(record.mergedRecords or {record}) do
            if original.sourceKind == 'blizzard' then native = original.actionDescriptor and original.actionDescriptor.entry; break end
        end
        if native then
            if not IsUsefulIcon(native.icon or native.iconTexture) and not native.iconAtlas
                and (IsUsefulIcon(record.icon) or record.iconAtlas) then
                self.nativeIconOverrides[native] = {value = native.icon, atlasValue = native.iconAtlas}
                native.icon = record.icon
                native.iconAtlas = record.iconAtlas
            end
            if previouslyAppliedIcons[native] ~= NativeArtworkKey(native) then iconAppearanceChanged = true end
            entries[#entries + 1] = native
        elseif record.isActionUsable then
            entries[#entries + 1] = self:GetNativeDescriptor(record)
        end
    end
    for native in pairs(previouslyAppliedIcons) do
        if not self.nativeIconOverrides[native] then iconAppearanceChanged = true end
    end
    self.nativeApplying = true
    local original = frame.registeredAddons
    if #original == #entries then
        local unchanged = true
        for i, entry in ipairs(entries) do if original[i] ~= entry then unchanged = false; break end end
        if unchanged and not iconAppearanceChanged and not self.syntheticArtworkChanged then
            self.nativeApplying = false; self.nativePresentation = true; return true
        end
    end
    for i = 1, #entries do original[i] = entries[i] end
    for i = #original, #entries + 1, -1 do original[i] = nil end
    local ok, err = pcall(frame.UpdateDisplay, frame)
    if not ok then
        -- Never leave a filtered list installed when its renderer failed.
        -- Restore every original entry, not just the last filtered view.
        for i = 1, #self.nativeEntries do original[i] = self.nativeEntries[i] end
        for i = #original, #self.nativeEntries + 1, -1 do original[i] = nil end
        pcall(frame.UpdateDisplay, frame)
        self:RestoreNativeIcons()
        self.libraryWarning = 'Native compartment update failed: ' .. tostring(err)
    end
    self.nativeApplying = false
    self.nativePresentation = ok
    return ok
end

function AddonCompartment:RestoreNativeRegistry()
    if IsInCombat() then self.restoreQueued = true; return false end
    local frame = _G.AddonCompartmentFrame
    if not frame or type(frame.registeredAddons) ~= 'table' then return false end
    self:CaptureNativeEntries()
    if not self.nativePresentation then
        self:RestoreNativeIcons()
        return false
    end
    self:RestoreNativeIcons()
    local registry = frame.registeredAddons
    for i = 1, #self.nativeEntries do registry[i] = self.nativeEntries[i] end
    for i = #registry, #self.nativeEntries + 1, -1 do registry[i] = nil end
    self.nativePresentation = false
    self.nativeEntries = {}
    self.nativeEntrySet = {}
    if type(frame.UpdateDisplay) == 'function' then pcall(frame.UpdateDisplay, frame) end
    return true
end

function AddonCompartment:DiscoverSources()
    self.discovering = true
    -- Discover against Blizzard's ORIGINAL artwork, not the icon fallback we
    -- might have borrowed during the previous presentation pass.
    self.preDiscoveryIconSnapshot = {}
    for native in pairs(self.nativeIconOverrides) do
        self.preDiscoveryIconSnapshot[native] = NativeArtworkKey(native)
    end
    self:RestoreNativeIcons()
    self.sourceRecords = {}
    local ldb = GetOptionalLibrary('LibDataBroker-1.1')
    local dbicon = GetOptionalLibrary('LibDBIcon-1.0')
    self:RegisterLDBCallback(ldb)
    self:CaptureNativeEntries()
    self:InstallBlizzardRegistrationHook()
    self:HookNativeButtonHover()
    self:AddBlizzardSources()
    self:AddLDBSources(ldb)
    self:AddLibDBIconSources(dbicon, ldb)
    self:AddCustomMinimapSources()
    self.ldbLibrary = ldb
    self:ResolvePendingManualEntries()
    self.records = self.sourceRecords
    self.autoMatches = self:FindAutomaticMatches()
    self.discovering = false
    self:Reconcile()
    return self.records
end

local allowedPreferences = {included=true,keepMinimapButton=true,keepVisible=true,minimapButtonVisible=true,customLabel=true,showSourceLabel=true,preferredAction=true}
function AddonCompartment:SetEntryPreference(sourceId,key,value)
    if type(sourceId)~='string' or not allowedPreferences[key] then return false end
    local settings=self.settings or ns:GetSettings('addonCompartment');EnsurePreferences(settings)
    settings.entryPrefs[sourceId]=settings.entryPrefs[sourceId] or {}
    if key=='minimapButtonVisible' then
        -- Tri-state: true forces the button visible, false forces it hidden,
        -- nil follows the global 'hide original buttons' preference.
        if value~=nil and type(value)~='boolean' then return false end
    elseif key=='included' or key=='keepMinimapButton' or key=='keepVisible' or key=='showSourceLabel' then value=value==true
    elseif key=='customLabel' and value~=nil then value=tostring(value):sub(1,48)
    elseif key=='preferredAction' and value~=nil and type(value)~='string' then return false end
    settings.entryPrefs[sourceId][key]=value
    if key=='minimapButtonVisible' then
        -- An explicitly reset override must not revive old keep-visible flags.
        -- The new setting supersedes those older preference names.
        settings.entryPrefs[sourceId].keepMinimapButton=nil
        settings.entryPrefs[sourceId].keepVisible=nil
    end
    if self.active then self:Reconcile();self:ApplyVisibility() end
    return true
end

function AddonCompartment:ResolveManual(kind,identifier)
    if kind~='frame' and kind~='ldb' and kind~='auto' then return nil end
    if type(identifier)~='string' or identifier=='' then return nil end
    local settings=self.settings or ns:GetSettings('addonCompartment');EnsurePreferences(settings)
    local manualID=kind..':'..identifier
    local found
    if kind=='ldb' or kind=='auto' then
        local object
        if self.ldbLibrary and type(self.ldbLibrary.GetDataObjectByName)=='function' then
            local ok,result=pcall(self.ldbLibrary.GetDataObjectByName,self.ldbLibrary,identifier)
            if ok then object=result end
        end
        if object then
            local id='ldb:'..identifier
            found=self.sourceRecords[id] or {sourceKind='ldb',sourceId=id,sourceIds={id},displayName=tostring(object.text or identifier),
                icon=object.icon,actionDescriptor=type(object.OnClick)=='function' and {kind='ldb',object=object,name=identifier} or nil,
                isActionUsable=type(object.OnClick)=='function',status=type(object.OnClick)=='function' and 'ready' or 'informational LDB object; no OnClick action',includedByDefault=false,ldbType=object.type}
            self.sourceRecords[id]=found
        end
    end
    if not found and (kind=='frame' or kind=='auto') then
        local frame=_G[identifier]
        local forbidden=frame==_G.Minimap or frame==_G.AddonCompartmentFrame or frame==self.menuButton or frame==self.menuFrame
        if frame and forbidden then return nil,'Blizzard minimap and compartment controls cannot be registered as shortcuts' end
        if frame and frame.IsProtected and frame:IsProtected() then return nil,'protected frames cannot be registered as shortcuts' end
        if frame and (type(frame.GetScript)~='function' or type(frame:GetScript('OnClick'))~='function') then
            return nil,'frame has no directly callable OnClick script'
        end
        local iconName=identifier:match('^LibDBIcon%d+_(.+)$')
        if frame and iconName then
            for _,record in pairs(self.sourceRecords) do
                if record.originalFrame==frame then found=record;break end
            end
            if not found then
                local dbicon=GetOptionalLibrary('LibDBIcon-1.0')
                if dbicon and type(dbicon.GetMinimapButton)=='function' then
                    local ok,button=pcall(dbicon.GetMinimapButton,dbicon,iconName)
                    if ok and button==frame then
                        local ldb=self.ldbLibrary or GetOptionalLibrary('LibDataBroker-1.1')
                        local object=ldb and ldb.GetDataObjectByName and ldb:GetDataObjectByName(iconName)
                        found={sourceKind='minimap',sourceId='minimap:'..identifier,sourceIds={'minimap:'..identifier},
                            displayName=(self:GetFriendlyName(iconName, object)),icon=object and object.icon,
                            ownerHint=iconName,originalFrame=frame,
                            actionDescriptor=object and type(object.OnClick)=='function' and {kind='ldb',object=object,name=iconName}
                                or {kind='minimap',frame=frame},isActionUsable=true,status='ready',includedByDefault=true}
                        self.sourceRecords[found.sourceId]=found
                    end
                end
            end
        end
        if frame and not forbidden and type(frame.GetScript)=='function' and type(frame:GetScript('OnClick'))=='function'
            and not (frame.IsProtected and frame:IsProtected()) then
            -- A manually selected frame is user-approved. Reuse an existing
            -- discovered record instead of creating a duplicate shortcut.
            if not found then
                for _, existing in pairs(self.sourceRecords) do
                    if existing.originalFrame == frame then found = existing; break end
                end
            end
            local id='manual-frame:'..identifier
            if not found then
                found=self.sourceRecords[id] or {sourceKind='manual-frame',sourceId=id,sourceIds={id},displayName=(self:GetFriendlyName(identifier)),
                    originalFrame=frame,actionDescriptor={kind='minimap',frame=frame},isActionUsable=true,status='ready',
                    hideEligible=true,includedByDefault=false}
                self.sourceRecords[id]=found
            elseif found.sourceIds then
                found.hideEligible = true
                local has=false;for _,id0 in ipairs(found.sourceIds) do if id0==('minimap:'..identifier) then has=true end end
                if not has then found.sourceIds[#found.sourceIds+1]='minimap:'..identifier end
            end
        end
    end
    local entry
    for _,item in ipairs(settings.manual) do if item.id==manualID then entry=item;break end end
    if not entry then entry={id=manualID,kind=kind,identifier=identifier};settings.manual[#settings.manual+1]=entry end
    entry.resolved=found~=nil;entry.status=found and 'ready' or 'pending: exact source not currently available'
    if found then
        self.sourceRecords['pending:'..manualID]=nil
        entry.sourceId=found.sourceId
        settings.entryPrefs[found.sourceId]=settings.entryPrefs[found.sourceId] or {}
        settings.entryPrefs[found.sourceId].included=true
    else
        local pendingID='pending:'..manualID
        self.sourceRecords[pendingID]={sourceKind='pending',sourceId=pendingID,sourceIds={manualID},displayName=identifier,
            ownerHint=kind,actionDescriptor=nil,originalFrame=nil,isActionUsable=false,status=entry.status,includedByDefault=false,pending=true}
    end
    if self.active and not self.discovering then self:Reconcile();self:ApplyVisibility() end
    return found or {sourceKind='pending',sourceId=manualID,displayName=identifier,pending=true,isActionUsable=false,status=entry.status}
end

function AddonCompartment:ResolvePendingManualEntries()
    local settings=self.settings or ns:GetSettings('addonCompartment');EnsurePreferences(settings)
    local pending={}
    for _,item in ipairs(settings.manual) do if item and item.kind and item.identifier then pending[#pending+1]={kind=item.kind,identifier=item.identifier} end end
    for _,item in ipairs(pending) do self:ResolveManual(item.kind,item.identifier) end
end

function AddonCompartment:Reconcile()
    local settings=self.settings or ns:GetSettings('addonCompartment');EnsurePreferences(settings)
    local entries,included,available={}, {}, {}
    local function canonical(id)
        local visited={};local target=id
        while type(settings.mergeOverrides[target])=='string' and not visited[target] do
            visited[target]=true;target=settings.mergeOverrides[target]
        end
        -- Explicit user merges override the conservative automatic match.
        if target == id and not settings.mergeOverrides[id] then target = (self.autoMatches and self.autoMatches[id]) or id end
        return target
    end
    local groups={}
    for id,record in pairs(self.sourceRecords) do
        local target=canonical(id)
        groups[target]=groups[target] or {primary=self.sourceRecords[target] or record,sourceIds={},records={}}
        local group=groups[target];group.sourceIds[#group.sourceIds+1]=id;group.records[#group.records+1]=record
    end
    for target,group in pairs(groups) do
        table.sort(group.records,function(a,b) return a.sourceId<b.sourceId end)
        local primary=group.primary;local prefs=settings.entryPrefs[target] or {}
        local record={}
        for key,value in pairs(primary) do record[key]=value end
        record.sourceId=target;record.sourceIds=group.sourceIds;record.originalFrames={};record.alternateActions={};record.mergedRecords=group.records
        local hasDefault=false;local anyIncluded=false;local anyKeep=false;local anyExplicitShow=false;local anyExplicitHide=false;local candidates={}
        for _,source in ipairs(group.records) do
            local sourceID=source.sourceId;local sourcePrefs=settings.entryPrefs[sourceID] or {}
            if source.includedByDefault then hasDefault=true end
            if sourcePrefs.included==true then anyIncluded=true end
            if sourcePrefs.keepMinimapButton==true or sourcePrefs.keepVisible==true then anyKeep=true end
            if sourcePrefs.minimapButtonVisible == true then anyExplicitShow = true
            elseif sourcePrefs.minimapButtonVisible == false then anyExplicitHide = true end
            if source.originalFrame then record.originalFrames[#record.originalFrames+1]=source.originalFrame end
            if source.actionDescriptor and source.isActionUsable then candidates[#candidates+1]={id=sourceID,descriptor=source.actionDescriptor,record=source} end
        end
        record.included=prefs.included==nil and (anyIncluded or hasDefault) or prefs.included==true
        -- Compartment inclusion and original button visibility are independent.
        -- The target (merged entry) preference wins over inherited source prefs.
        -- Legacy keepMinimapButton=true still means 'show', until explicitly
        -- overridden with minimapButtonVisible=false.
        local visibility = prefs.minimapButtonVisible
        if visibility == nil then
            if anyExplicitShow then visibility = true
            elseif anyExplicitHide then visibility = false
            elseif anyKeep or prefs.keepMinimapButton == true or prefs.keepVisible == true then visibility = true end
        end
        record.minimapButtonOverride = visibility
        record.minimapButtonVisible = visibility == nil and settings.hideOriginalButtons ~= true or visibility == true
        record.keepMinimapButton = record.minimapButtonVisible -- backwards-compatible derived field
        record.customLabel=prefs.customLabel;record.showSourceLabel=prefs.showSourceLabel
        record.displayLabel=record.customLabel or record.displayName
        local preferred=prefs.preferredAction
        local chosen
        for _,candidate in ipairs(candidates) do
            record.alternateActions[candidate.id]=candidate.descriptor
            if candidate.id==preferred or (not chosen and candidate.id==target) then chosen=candidate end
        end
        chosen=chosen or candidates[1]
        if chosen then record.actionDescriptor=chosen.descriptor;record.isActionUsable=true;record.status=#group.records>1 and ('merged sources; action '..chosen.id) or chosen.record.status
        else record.actionDescriptor=nil;record.isActionUsable=false end
        self:ResolvePresentation(record, group.records)
        record.displayLabel=record.customLabel or record.displayName
        record.originalFrame=record.originalFrames[1]
        entries[#entries+1]=record
        if record.included then included[#included+1]=record else available[#available+1]=record end
    end
    local function rank(record) for i,id in ipairs(settings.order) do if id==record.sourceId then return i end end return math.huge end
    table.sort(entries,function(a,b) local ar,br=rank(a),rank(b);if ar~=br then return ar<br end return a.displayLabel:lower()<b.displayLabel:lower() end)
    table.sort(included,function(a,b) local ar,br=rank(a),rank(b);if ar~=br then return ar<br end return a.displayLabel:lower()<b.displayLabel:lower() end)
    table.sort(available,function(a,b) return a.displayLabel:lower()<b.displayLabel:lower() end)
    self.entries,self.includedEntries,self.availableEntries=entries,included,available
    if self.active and self.capability and self.capability.blizzard then self:ApplyNativeRegistry() end
    return entries
end

function AddonCompartment:MoveEntry(sourceId,delta)
    if type(sourceId)~='string' or type(delta)~='number' or delta==0 then return false end
    local settings=self.settings or ns:GetSettings('addonCompartment');EnsurePreferences(settings)
    local order=settings.order;local index
    for i,id in ipairs(order) do if id==sourceId then index=i;break end end
    if not index then order[#order+1]=sourceId;index=#order end
    local target=math.max(1,math.min(#order,index+(delta>0 and 1 or -1)))
    if target==index then return false end
    table.remove(order,index);table.insert(order,target,sourceId);self:Reconcile();return true
end
function AddonCompartment:SetCustomLabel(sourceId,label)
    if label=='' then label=nil end
    return self:SetEntryPreference(sourceId,'customLabel',label)
end
function AddonCompartment:SetMergeOverride(sourceId,otherSourceId,merge)
    if type(sourceId)~='string' or type(otherSourceId)~='string' then return false end
    local settings=self.settings or ns:GetSettings('addonCompartment');EnsurePreferences(settings)
    if not self.sourceRecords[sourceId] or not self.sourceRecords[otherSourceId] or sourceId==otherSourceId then return false end
    if merge then
        local cursor=sourceId;local seen={}
        while type(settings.mergeOverrides[cursor])=='string' and not seen[cursor] do
            seen[cursor]=true;cursor=settings.mergeOverrides[cursor]
        end
        if cursor==otherSourceId then return false end
    end
    if merge then settings.mergeOverrides[otherSourceId]=sourceId else settings.mergeOverrides[otherSourceId]=nil end
    if self.active then self:Reconcile();self:ApplyVisibility() end
    return true
end
function AddonCompartment:SetPreferredAction(sourceId,actionID)
    local record
    for _,entry in ipairs(self.entries or {}) do if entry.sourceId==sourceId then record=entry;break end end
    if not record or not record.alternateActions or not record.alternateActions[actionID] then return false end
    return self:SetEntryPreference(sourceId,'preferredAction',actionID)
end
function AddonCompartment:RemoveManual(kind,identifier)
    local settings=self.settings or ns:GetSettings('addonCompartment');EnsurePreferences(settings)
    local manualID=kind..':'..identifier;local removed=false
    for i=#settings.manual,1,-1 do if settings.manual[i].id==manualID then table.remove(settings.manual,i);removed=true end end
    local sourceId=kind=='frame' and 'manual-frame:' or kind=='ldb' and 'ldb:' or nil
    local autoSourceId
    if kind=='auto' then
        for _,item in ipairs(settings.manual) do if item.id==manualID then autoSourceId=item.sourceId end end
    end
    sourceId=sourceId and sourceId..identifier or autoSourceId
    if sourceId then
        local record=self.sourceRecords[sourceId]
        if record and record.sourceKind=='manual-frame' then self.sourceRecords[sourceId]=nil end
        if kind=='ldb' or (kind=='auto' and record and record.sourceKind=='ldb') then
            settings.entryPrefs[sourceId]=settings.entryPrefs[sourceId] or {};settings.entryPrefs[sourceId].included=false
        else settings.entryPrefs[sourceId]=nil end
    end
    local pendingID='pending:'..manualID
    self.sourceRecords[pendingID]=nil;settings.entryPrefs[pendingID]=nil
    if self.active then self:Reconcile();self:ApplyVisibility() end
    return removed
end
function AddonCompartment:ResetEntry(sourceId)
    local settings=self.settings or ns:GetSettings('addonCompartment');EnsurePreferences(settings)
    local grouped
    for _,entry in ipairs(self.entries or {}) do if entry.sourceId==sourceId then grouped=entry.sourceIds;break end end
    settings.entryPrefs[sourceId]=nil
    for _,id in ipairs(grouped or {sourceId}) do
        settings.entryPrefs[id]=nil;settings.mergeOverrides[id]=nil
        for key,target in pairs(settings.mergeOverrides) do if target==id then settings.mergeOverrides[key]=nil end end
    end
    for i=#settings.order,1,-1 do
        local remove=settings.order[i]==sourceId
        for _,id in ipairs(grouped or {}) do if settings.order[i]==id then remove=true end end
        if remove then table.remove(settings.order,i) end
    end
    self:Reconcile()
    if self.active then self:ApplyVisibility() end
    return true
end

function AddonCompartment:CreateEventFrame()
    self.events = self.events or CreateFrame('Frame')
    self.events:RegisterEvent('ADDON_LOADED')
    self.events:RegisterEvent('PLAYER_ENTERING_WORLD')
    self.events:RegisterEvent('PLAYER_REGEN_ENABLED')
    self.events:SetScript('OnEvent', function(_, event)
        if event == 'PLAYER_REGEN_ENABLED' then
            if not self.active then
                self:RestoreOwnedVisibility()
                self:RestoreNativeRegistry()
                if self.events then self.events:UnregisterEvent('PLAYER_REGEN_ENABLED') end
                return
            end
            if self.pendingCombatRefresh then
                self.pendingCombatRefresh = false
                self:RefreshDiscovery()
            end
        elseif self.active then
            -- Invalidate metadata only if another addon was loaded.
            if event == 'ADDON_LOADED' then
                self.installedTitles = nil
                self.forceFullEnumeration = true
            end
            -- Allow addon files to finish registering their minimap buttons.
            self:QueueDiscovery()
            if event == 'PLAYER_ENTERING_WORLD' then self:ScheduleSettlingPasses() end
        end
    end)
end

-- Only a few one-shot startup refreshes, never a repeating polling loop.
function AddonCompartment:ScheduleSettlingPasses()
    if not C_Timer or type(C_Timer.After) ~= 'function' then return end
    self.settlingGeneration = (self.settlingGeneration or 0) + 1
    local generation = self.settlingGeneration
    for _, delay in ipairs({0.5, 2.0}) do
        C_Timer.After(delay, function()
            if self.active and self.settlingGeneration == generation then
                if delay == 2.0 then self.forceFullEnumeration = true end
                self:QueueDiscovery()
            end
        end)
    end
end

function AddonCompartment:HookNativeButtonHover()
    local frame = _G.AddonCompartmentFrame
    if not frame or self.hoverHooked == frame or not frame.HookScript then return end
    local ok = pcall(frame.HookScript, frame, 'OnEnter', function()
        if not self.active then return end
        local now = type(GetTime) == 'function' and GetTime() or nil
        if now and self.lastHoverDiscovery and now - self.lastHoverDiscovery < 2 then return end
        self.lastHoverDiscovery = now
        self:QueueDiscovery()
    end)
    if ok then self.hoverHooked = frame end
end

function AddonCompartment:QueueDiscovery()
    if not self.active or self.discoveryQueued then return end
    self.discoveryQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            self.discoveryQueued = false
            if self.active then self:RefreshDiscovery() end
        end)
    else
        self.discoveryQueued = false
        self:RefreshDiscovery()
    end
end

function AddonCompartment:RefreshDiscovery(forceFullScan)
    if forceFullScan then self.forceFullEnumeration = true end
    if not self.active then return false end
    if IsInCombat() then
        self.pendingCombatRefresh = true
        return false
    end
    self.discoveryPasses = self.discoveryPasses + 1
    self.capability = self:GetCapabilityStatus()
    self:DiscoverSources()
    self:ApplyVisibility()
    if self.optionsBuilt and self.optionsViewport and self.optionsViewport:IsShown() then self:RefreshOptions() end
    return self.capability.blizzard
end

-- Hide once on takeover, then only react when the source is explicitly
-- shown again. This is necessary when Leatrix Plus re-shows managed wrappers.
-- Hooks persist harmlessly after disabling; no frame polling is installed.
function AddonCompartment:InstallVisibilityHook(frame)
    if self.visibilityHooks[frame] then return end
    if type(frame.HookScript) ~= 'function' then return end
    local ok = pcall(frame.HookScript, frame, 'OnShow', function()
        local owned = self.hiddenFrames[frame]
        if not self.active or not owned or owned.applying then return end
        if IsInCombat() then
            self.pendingCombatRefresh = true
            return
        end
        if frame.IsShown and frame:IsShown() and frame.Hide then
            owned.applying = true
            frame:Hide()
            owned.applying = false
        end
    end)
    if not ok then return end
    -- Preserve the old restoration semantics: an explicit owner Hide()
    -- while zTweaks has hidden the frame cancels automatic restoration.
    if type(hooksecurefunc) == 'function' then
        pcall(hooksecurefunc, frame, 'Hide', function()
            local owned = self.hiddenFrames[frame]
            if owned and not owned.applying then owned.ownerTouched = true end
        end)
    end
    self.visibilityHooks[frame] = true
end

function AddonCompartment:ApplyVisibility()
    if not self.active then return false end
    if IsInCombat() then self.pendingCombatRefresh = true; return false end
    local settings=self.settings or ns:GetSettings('addonCompartment')
    local eligible={}
    for _,record in ipairs(self.entries or {}) do
        for _,frame in ipairs(record.originalFrames or (record.originalFrame and {record.originalFrame} or {})) do
            local sourceSafe = false
            for _, part in ipairs(record.mergedRecords or {record}) do
                if part.originalFrame == frame and part.hideEligible then sourceSafe = true; break end
            end
            -- Do NOT depend on record.included: hiding the compartment entry
            -- must never re-enable the minimap button (or vice versa).
            if self.nativePresentation and frame and sourceSafe and not record.minimapButtonVisible
                and not (frame.IsProtected and frame:IsProtected()) then
                eligible[frame]=true
            end
        end
    end
    for frame,ownership in pairs(self.hiddenFrames) do
        if not eligible[frame] then
            self.hiddenFrames[frame] = nil -- release ownership BEFORE Show's hooks execute
            if ownership.wasShown and not ownership.ownerTouched and frame.Show and not frame:IsShown() then frame:Show() end
        end
    end
    for frame in pairs(eligible) do
        self:InstallVisibilityHook(frame)
        -- Track an initially hidden button too: another addon might later
        -- Show() it after zTweaks has completed its discovery.
        local owned = self.hiddenFrames[frame]
        if not owned then
            owned = {wasShown=frame.IsShown and frame:IsShown() or false,
                ownerTouched=false,applying=false}
            self.hiddenFrames[frame] = owned
        end
        if frame.IsShown and frame:IsShown() and frame.Hide then
            owned.applying = true
            frame:Hide()
            owned.applying = false
        end
    end
    return true
end

function AddonCompartment:DispatchAction(record,buttonName,context)
    local descriptor=record and record.actionDescriptor
    if not descriptor or not record.isActionUsable then return false,'action unavailable' end
    if descriptor.kind=='ldb' then
        local callback=descriptor.object and descriptor.object.OnClick
        if type(callback)~='function' then return false,'LDB callback unavailable' end
        local ok,result=pcall(callback,context or self.menuButton,buttonName or 'LeftButton')
        return ok,result
    elseif descriptor.kind=='minimap' then
        local frame=descriptor.frame
        if not frame or (frame.IsProtected and frame:IsProtected()) then return false,'protected source frame' end
        local callback=frame.GetScript and frame:GetScript('OnClick')
        if type(callback)~='function' then return false,'source click callback unavailable' end
        local ok,result=pcall(callback,frame,buttonName or 'LeftButton')
        return ok,result
    end
    return false,'Blizzard callback dispatch is not verified for this client build'
end

-- No replacement button or menu. Blizzard's existing numbered minimap button
-- and original menu remain responsible for all UI rendering and interactions.
function AddonCompartment:ToggleMenu()
    local native = _G.AddonCompartmentFrame
    if not self.active or not native or not native.Click then return false end
    native:Click('LeftButton')
    return true
end

function AddonCompartment:CreateTrigger()
    self.menuButton = nil
    return _G.AddonCompartmentFrame
end

function AddonCompartment:RestoreOwnedVisibility()
    if IsInCombat() then
        self.restoreQueued = true
        return false
    end
    for frame, ownership in pairs(self.hiddenFrames) do
        self.hiddenFrames[frame] = nil -- release ownership BEFORE Show's hooks execute
        if frame and frame.Show and frame.Hide then
            if ownership.wasShown and not ownership.ownerTouched and not frame:IsShown() then frame:Show() end
        end
    end
    if self.nativeTriggerHidden and _G.AddonCompartmentFrame then
        _G.AddonCompartmentFrame:Show()
        self.nativeTriggerHidden = false
    end
    return true
end

function AddonCompartment:Start()
    if self.active then return end
    self.active = true
    -- Use the native Blizzard button; never create a second launcher.
    self.settings = ns:GetSettings('addonCompartment')
    EnsurePreferences(self.settings)
    self.forceFullEnumeration = true
    self:CreateEventFrame()
    self:RefreshDiscovery()
    self:ScheduleSettlingPasses()
end

function AddonCompartment:Stop()
    if self.events then
        if IsInCombat() and (next(self.hiddenFrames) or self.nativePresentation) then
            self.events:UnregisterEvent('ADDON_LOADED')
            self.events:UnregisterEvent('PLAYER_ENTERING_WORLD')
            self.events:RegisterEvent('PLAYER_REGEN_ENABLED')
        else
            self.events:UnregisterAllEvents()
            self.events:SetScript('OnEvent', nil)
        end
    end
    self.active = false
    self.pendingCombatRefresh = false
    self.discoveryQueued = false
    self.settlingGeneration = (self.settlingGeneration or 0) + 1
    self.enumerationJob = nil
    self.enumeratedButtons = nil
    self.lastFullEnumeration = nil
    self.forceFullEnumeration = nil
    self:UnregisterLDBCallback()
    self:RestoreOwnedVisibility()
    self:RestoreNativeRegistry()
end

function AddonCompartment:OnSettingsChanged(setting)
    local settings = ns:GetSettings('addonCompartment')
    self.settings = settings
    EnsurePreferences(settings)
    if setting == 'enabled' then
        if settings.enabled then self:Start() else self:Stop() end
    elseif setting=='hideOriginalButtons' and self.active then
        self:Reconcile()
        self:ApplyVisibility()
    elseif setting=='showSourceLabels' then
        -- Presentation-only setting; no source rescan is needed.
    elseif self.active then
        self:RefreshDiscovery()
        self:ApplyVisibility()
    end
    if self.optionsBuilt then self:RefreshOptions() end
end

function AddonCompartment:Initialize()
    local settings = ns:GetSettings('addonCompartment')
    EnsurePreferences(settings)
    self.settings = settings
    if settings.enabled then self:Start() end
    return true
end

ns.AddonCompartment = AddonCompartment
