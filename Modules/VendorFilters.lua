local _, ns = ...
local Filters = {ruleCache = {}, classQueue = {}, queuedItems = {}, queueGeneration = 0}
ns.VendorFilters = Filters

local recipeSubclasses = {[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true}
local druidRestrictions = {
    [4] = {[3]=true,[4]=true,[6]=true}, -- mail, plate, shields
    [2] = {[0]=true,[1]=true,[2]=true,[3]=true,[7]=true,[8]=true,[16]=true,[18]=true,[19]=true},
}
local slotOptions = {
    {key='HEAD', label=INVTYPE_HEAD or 'Head'},
    {key='NECK', label=INVTYPE_NECK or 'Neck'},
    {key='SHOULDER', label=INVTYPE_SHOULDER or 'Shoulder'},
    {key='SHIRT', label=INVTYPE_BODY or 'Shirt'},
    {key='CHEST', label=INVTYPE_CHEST or 'Chest'},
    {key='WAIST', label=INVTYPE_WAIST or 'Waist'},
    {key='LEGS', label=INVTYPE_LEGS or 'Legs'},
    {key='FEET', label=INVTYPE_FEET or 'Feet'},
    {key='WRIST', label=INVTYPE_WRIST or 'Wrist'},
    {key='HAND', label=INVTYPE_HAND or 'Hands'},
    {key='FINGER', label=INVTYPE_FINGER or 'Finger'},
    {key='TRINKET', label=INVTYPE_TRINKET or 'Trinket'},
    {key='BACK', label=INVTYPE_CLOAK or 'Back'},
    {key='MAINHAND', label=INVTYPE_WEAPONMAINHAND or 'Main Hand'},
    {key='OFFHAND', label=INVTYPE_WEAPONOFFHAND or 'Off Hand'},
    {key='RANGED', label=INVTYPE_RANGED or 'Ranged'},
    {key='BAG', label=INVTYPE_BAG or 'Bag'},
    {key='TABARD', label=INVTYPE_TABARD or 'Tabard'},
    {key='OTHER', label=OTHER or 'Other'},
}
local slotForEquipLocation = {
    INVTYPE_HEAD='HEAD', INVTYPE_NECK='NECK', INVTYPE_SHOULDER='SHOULDER',
    INVTYPE_BODY='SHIRT', INVTYPE_CHEST='CHEST', INVTYPE_ROBE='CHEST',
    INVTYPE_WAIST='WAIST', INVTYPE_LEGS='LEGS', INVTYPE_FEET='FEET',
    INVTYPE_WRIST='WRIST', INVTYPE_HAND='HAND', INVTYPE_FINGER='FINGER',
    INVTYPE_TRINKET='TRINKET', INVTYPE_CLOAK='BACK', INVTYPE_WEAPON='MAINHAND',
    INVTYPE_2HWEAPON='MAINHAND', INVTYPE_WEAPONMAINHAND='MAINHAND',
    INVTYPE_WEAPONOFFHAND='OFFHAND', INVTYPE_HOLDABLE='OFFHAND', INVTYPE_SHIELD='OFFHAND',
    INVTYPE_RANGED='RANGED', INVTYPE_RANGEDRIGHT='RANGED', INVTYPE_AMMO='RANGED',
    INVTYPE_THROWN='RANGED', INVTYPE_QUIVER='RANGED', INVTYPE_RELIC='RANGED', INVTYPE_BAG='BAG',
    INVTYPE_TABARD='TABARD',
}
local scanner
Filters.slotOptions = slotOptions

local function HasSlotFilter(settings)
    for _, option in ipairs(slotOptions) do
        if settings.slots and settings.slots[option.key] == false then return true end
    end
    return false
end

function Filters:HasSlotFilter(settings)
    return HasSlotFilter(settings)
end

local function Clean(text)
    if type(text) ~= 'string' then return nil end
    return text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', ''):match('^%s*(.-)%s*$')
end

local function GetTooltipLines(link)
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, info = pcall(C_TooltipInfo.GetHyperlink, link)
        if ok and info and type(info.lines) == 'table' then
            local lines = {}
            for _, line in ipairs(info.lines) do lines[#lines + 1] = Clean(line.leftText) end
            return lines
        end
    end
    if not scanner then
        scanner = CreateFrame('GameTooltip', 'zTweaksVendorRuleScanner', UIParent, 'GameTooltipTemplate')
    end
    scanner:SetOwner(UIParent, 'ANCHOR_NONE')
    scanner:ClearLines()
    local ok = pcall(scanner.SetHyperlink, scanner, link)
    if not ok then scanner:Hide(); return nil end
    local lines = {}
    for index = 1, scanner:NumLines() do
        local text = _G['zTweaksVendorRuleScannerTextLeft' .. index]
        lines[#lines + 1] = Clean(text and text:GetText())
    end
    scanner:Hide()
    return lines
end

local function ParseAllowedClasses(lines)
    local format = ITEM_CLASSES_ALLOWED
    if type(format) ~= 'string' then return nil end
    local startAt, endAt = format:find('%%s')
    if not startAt then return nil end
    local prefix, suffix = format:sub(1, startAt - 1), format:sub(endAt + 1)
    local names, result = {}, {}
    for _, tableName in ipairs({'LOCALIZED_CLASS_NAMES_MALE', 'LOCALIZED_CLASS_NAMES_FEMALE'}) do
        for token, localized in pairs(_G[tableName] or {}) do
            if type(localized) == 'string' then names[localized] = token end
        end
    end
    for _, line in ipairs(lines) do
        local endsWithSuffix = suffix == '' or line and line:sub(-#suffix) == suffix
        if line and line:sub(1, #prefix) == prefix and endsWithSuffix then
            local stop = #line - #suffix
            local list = line:sub(#prefix + 1, stop)
            local found = false
            for part in list:gmatch('[^,]+') do
                local token = names[Clean(part)]
                if not token then return nil end -- Unknown names fail open.
                result[token], found = true, true
            end
            if found then return result end
        end
    end
end

local function GetItemID(link)
    return type(link) == 'string' and tonumber(link:match('item:(%d+)'))
end

local function GetRules(link)
    local itemID = GetItemID(link)
    if not itemID then return nil end
    if Filters.ruleCache[itemID] then return Filters.ruleCache[itemID] end
    local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not instant then return nil end
    local _, _, subName, equipLocation, _, classID, subclassID = instant(link)
    if not classID then return nil end
    local result = {classID = classID, subclassID = subclassID,
        slot = slotForEquipLocation[equipLocation] or (equipLocation == '' and 'OTHER' or nil)}
    if classID == 9 and recipeSubclasses[subclassID] then
        local getSubclass = C_Item and C_Item.GetItemSubClassInfo or GetItemSubClassInfo
        result.profession = getSubclass and getSubclass(9, subclassID) or subName
    end
    Filters.ruleCache[itemID] = result
    return result
end

function Filters:GetRules(link)
    return GetRules(link)
end

function Filters:CancelClassScans()
    self.queueGeneration = self.queueGeneration + 1
    self.queueScheduled = false
    self.classQueue, self.queueIndex, self.queuedItems = {}, nil, {}
end

function Filters:ProcessClassScans(generation)
    if generation ~= self.queueGeneration then return end
    local processed = 0
    while self.queueIndex and self.queueIndex <= #self.classQueue and processed < 6 do
        local entry = self.classQueue[self.queueIndex]
        self.queueIndex, processed = self.queueIndex + 1, processed + 1
        local rules = self.ruleCache[entry.id]
        local lines = GetTooltipLines(entry.link)
        if rules then
            rules.classes = lines and ParseAllowedClasses(lines) or nil
            rules.classScanComplete = true -- Missing tooltip data fails open.
        end
        self.queuedItems[entry.id] = nil
    end
    if self.queueIndex and self.queueIndex <= #self.classQueue then
        C_Timer.After(0, function() Filters:ProcessClassScans(generation) end)
    else
        self.classQueue, self.queueIndex, self.queuedItems, self.queueScheduled = {}, nil, {}, false
        local module = ns.modules.vendorList
        if module and module.active then module:ApplyFilters(false) end
    end
end

function Filters:QueueClassScan(link)
    local itemID = GetItemID(link)
    if not itemID then return end
    local rules = GetRules(link)
    if not rules or (rules.classID ~= 2 and rules.classID ~= 4)
        or rules.classScanComplete or self.queuedItems[itemID] then return end
    self.queuedItems[itemID] = true
    self.classQueue[#self.classQueue + 1] = {id = itemID, link = link}
    if self.queueScheduled then return end
    self.queueScheduled = true
    if not self.queueIndex then self.queueIndex = 1 end
    local generation = self.queueGeneration
    C_Timer.After(0, function() Filters:ProcessClassScans(generation) end)
end

function Filters:Prepare()
    local character = {class = select(2, UnitClass('player')), professions = {}}
    if GetProfessions and GetProfessionInfo then
        local professions = {GetProfessions()}
        for slot = 1, 6 do
            local index = professions[slot]
            if index then
                local name = GetProfessionInfo(index)
                if name then character.professions[name] = true end
            end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then
        for index = 1, GetNumSkillLines() do
            local name, isHeader = GetSkillLineInfo(index)
            if name and not isHeader then character.professions[name] = true end
        end
    end
    self.character = character
end

function Filters:ShouldHide(entry, settings)
    local info = entry.info or {}
    if settings.hideUnusable and (info.isUsable == false or info.isPurchasable == false) then return true, 'unusable' end
    if settings.hideSoldOut and info.numAvailable == 0 then return true, 'soldOut' end
    local hasSlotFilter = HasSlotFilter(settings)
    if settings.filterProfessions or settings.filterClasses or hasSlotFilter then
        if (settings.filterProfessions or settings.filterClasses) and not self.character then self:Prepare() end
        local rules = entry.rules or GetRules(entry.link)
        entry.rules = rules
        if not rules then return false end
        local character = self.character or {professions = {}}
        if hasSlotFilter and rules.slot and settings.slots and settings.slots[rules.slot] == false then
            return true, 'slot'
        end
        if settings.filterProfessions and rules.profession
            and not character.professions[rules.profession] then return true, 'profession' end
        if settings.filterClasses then
            if character.class == 'DRUID' then
                local subclasses = druidRestrictions[rules.classID]
                if subclasses and subclasses[rules.subclassID] then return true, 'class' end
            end
            if rules.classes and character.class and not rules.classes[character.class] then return true, 'class' end
            if (rules.classID == 2 or rules.classID == 4) and not rules.classScanComplete then
                self:QueueClassScan(entry.link)
            end
        end
    end
    return false
end
