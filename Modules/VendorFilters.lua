local _, ns = ...
local Filters = {ruleCache = {}, classQueue = {}, queuedItems = {}, queueGeneration = 0}
ns.VendorFilters = Filters

local CLASS_SCAN_BATCH_SIZE = 6
local CLASS_SCAN_BUDGET_MS = 1.0
local CLASS_SCAN_YIELD_SECONDS = 0.01
local CLASS_SCAN_MAX_ATTEMPTS = 2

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

local function AddTooltipLine(lines, text)
    text = Clean(text)
    if text and text ~= '' then lines[#lines + 1] = text end
end

local function HasCachedItemData(link)
    local getItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not getItemInfo then return true end
    local ok, name = pcall(getItemInfo, link)
    return ok and type(name) == 'string' and name ~= ''
end

local function FlattenTooltipLines(info)
    if type(info) ~= 'table' or type(info.lines) ~= 'table' then return end
    local lines = {}
    for _, line in ipairs(info.lines) do
        if type(line) == 'table' then
            AddTooltipLine(lines, line.leftText)
            AddTooltipLine(lines, line.rightText)
        end
    end
    if #lines > 0 then return lines end
end

local function HasKnownItemMarker(info)
    local localizedMarker = Clean(ITEM_SPELL_KNOWN)
    if not localizedMarker or type(info) ~= 'table' or type(info.lines) ~= 'table' then return false end
    local lineTypes = Enum and Enum.TooltipDataLineType
    local usageRequirement = lineTypes and lineTypes.UsageRequirement
    for _, line in ipairs(info.lines) do
        if type(line) == 'table' and Clean(line.leftText) == localizedMarker
            and (usageRequirement == nil or line.type == nil or line.type == usageRequirement) then
            return true
        end
    end
    return false
end

local function GetTooltipLines(link, merchantIndex)
    local firstLines, firstInfo
    local function consider(info)
        local lines = FlattenTooltipLines(info)
        if not lines then return end
        if HasKnownItemMarker(info) then return lines, info, true, true end
        if not firstLines and HasCachedItemData(link) then firstLines, firstInfo = lines, info end
    end

    -- The merchant tooltip can contain a known-item requirement that the
    -- ordinary hyperlink tooltip omits, so inspect it first when available.
    if merchantIndex and C_TooltipInfo and C_TooltipInfo.GetMerchantItem then
        local ok, info = pcall(C_TooltipInfo.GetMerchantItem, merchantIndex)
        if ok then
            local lines, data, complete, known = consider(info)
            if known then return lines, data, complete, known end
        end
    end
    if link and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, info = pcall(C_TooltipInfo.GetHyperlink, link)
        if ok then
            local lines, data, complete, known = consider(info)
            if known then return lines, data, complete, known end
        end
    end
    if firstLines then return firstLines, firstInfo, true, false end

    if not scanner then
        local ok, result = pcall(CreateFrame, 'GameTooltip', 'zTweaksVendorRuleScanner', UIParent, 'GameTooltipTemplate')
        if not ok then return nil end
        scanner = result
    end
    local ok = pcall(function()
        scanner:SetOwner(UIParent, 'ANCHOR_NONE')
        scanner:ClearLines()
        if merchantIndex and scanner.SetMerchantItem then scanner:SetMerchantItem(merchantIndex)
        elseif link then scanner:SetHyperlink(link)
        else error('tooltip source unavailable') end
    end)
    if not ok then
        if scanner and scanner.Hide then pcall(scanner.Hide, scanner) end
        return nil
    end
    local lines = {}
    local lineCountOK, lineCount = pcall(scanner.NumLines, scanner)
    if lineCountOK and type(lineCount) == 'number' then
        for index = 1, lineCount do
            local left = _G['zTweaksVendorRuleScannerTextLeft' .. index]
            local right = _G['zTweaksVendorRuleScannerTextRight' .. index]
            if left and left.GetText then
                local textOK, text = pcall(left.GetText, left)
                if textOK then AddTooltipLine(lines, text) end
            end
            if right and right.GetText then
                local textOK, text = pcall(right.GetText, right)
                if textOK then AddTooltipLine(lines, text) end
            end
        end
    end
    if scanner and scanner.Hide then pcall(scanner.Hide, scanner) end
    if #lines > 0 and HasCachedItemData(link) then
        local known = false
        local localizedMarker = Clean(ITEM_SPELL_KNOWN)
        if localizedMarker then
            for _, line in ipairs(lines) do
                if line == localizedMarker then known = true; break end
            end
        end
        return lines, nil, true, known
    end
end

local function ParseAllowedClasses(lines)
    local format = ITEM_CLASSES_ALLOWED
    if type(format) ~= 'string' then return nil, false end
    local startAt, endAt = format:find('%%s')
    if not startAt then return nil, false end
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
                if not token then return nil, true, true end -- Unknown names fail open but the tooltip was complete.
                result[token], found = true, true
            end
            if found then return result, true end
            return nil, false
        end
    end
    return nil, true, false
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

function Filters:HasKnownRecipeEligibilityFailure(entry)
    local rules = entry.rules or GetRules(entry.link)
    entry.rules = rules
    if not rules then return false end
    if not self.character then self:Prepare() end
    local character = self.character or {professions = {}}
    if rules.profession and character.professionsComplete and not character.professions[rules.profession] then return true end
    local subclasses = character.class == 'DRUID' and druidRestrictions[rules.classID]
    if subclasses and subclasses[rules.subclassID] then return true end
    -- Only a successfully parsed, explicit class list is evidence of a real
    -- class restriction. Pending or unrecognized tooltip data must not hide a
    -- positive Already Known marker behind a generic usability warning.
    if rules.classes and character.class and not rules.classes[character.class] then return true end
    return false
end

function Filters:GetKnownItemState(itemID)
    local rules = self.ruleCache[tonumber(itemID)]
    if rules and rules.knownScanComplete then return rules.knownStatus end
end

function Filters:InvalidateKnownItems(itemID)
    local function invalidate(rules)
        if rules and rules.knownScanComplete then
            rules.knownStatus, rules.knownScanComplete, rules.knownScanAttempts = nil, nil, 0
        end
    end
    if type(itemID) == 'number' and itemID > 0 then
        invalidate(self.ruleCache[itemID])
    else
        for _, rules in pairs(self.ruleCache) do invalidate(rules) end
    end
end

function Filters:CancelClassScans()
    self.queueGeneration = self.queueGeneration + 1
    self.queueScheduled = false
    self.classQueue, self.queueIndex, self.queuedItems = {}, nil, {}
    self.queueNeedsVisibleRefresh, self.queueNeedsKnownVisibleRefresh = false, false
    self.queueFilterTransition = false
end

function Filters:MarkClassScansForFilterTransition()
    self.queueFilterTransition = true
end

function Filters:ClearClassScanFilterTransition()
    self.queueFilterTransition = false
end

local function ProfileMilliseconds()
    if debugprofilestop then
        local ok, value = pcall(debugprofilestop)
        if ok and type(value) == 'number' then return value end
    end
    if GetTimePreciseSec then
        local ok, value = pcall(GetTimePreciseSec)
        if ok and type(value) == 'number' then return value * 1000 end
    end
    return (GetTime and GetTime() or 0) * 1000
end

local function IsItemVisible(module, itemID)
    for _, entry in ipairs(module.visibleEntries or {}) do
        if not entry.buyback and (entry.itemID == itemID or GetItemID(entry.link) == itemID) then return true end
    end
    return false
end

function Filters:ProcessClassScans(generation)
    if generation ~= self.queueGeneration then return end
    local processed, startedAt = 0, ProfileMilliseconds()
    while self.queueIndex and self.queueIndex <= #self.classQueue and processed < CLASS_SCAN_BATCH_SIZE do
        local entry = self.classQueue[self.queueIndex]
        self.queueIndex, processed = self.queueIndex + 1, processed + 1
        local rules = self.ruleCache[entry.id]
        if rules then
            rules.classScanLink = entry.link
            if entry.needClass and not rules.classScanComplete then
                rules.classScanAttempts = (rules.classScanAttempts or 0) + 1
            end
            if entry.needKnown and not rules.knownScanComplete then
                rules.knownScanAttempts = (rules.knownScanAttempts or 0) + 1
            end
            local ok, lines, _, complete, known = pcall(GetTooltipLines, entry.link, entry.merchantIndex)
            if ok and complete and lines then
                if entry.needClass and not rules.classScanComplete then
                    local parseOK, classes, classDataComplete, unknown = pcall(ParseAllowedClasses, lines)
                    if parseOK and classDataComplete then
                        rules.classes = classes
                        rules.classScanComplete = true
                        rules.classScanUnknown = unknown == true
                        local module = ns.modules.vendorList
                        local character = self.character
                        if classes and character and character.class and not classes[character.class]
                            and module and IsItemVisible(module, entry.id) then
                            self.queueNeedsVisibleRefresh = true
                        end
                    end
                end
                if entry.needKnown and not rules.knownScanComplete then
                    local previous = rules.knownStatus
                    rules.knownStatus = known == true
                    rules.knownScanComplete = true
                    if previous ~= rules.knownStatus and IsItemVisible(ns.modules.vendorList, entry.id) then
                        self.queueNeedsKnownVisibleRefresh = true
                    end
                end
            end
        end
        self.queuedItems[entry.id] = nil
        if ProfileMilliseconds() - startedAt >= CLASS_SCAN_BUDGET_MS then break end
    end
    if self.queueIndex and self.queueIndex <= #self.classQueue then
        C_Timer.After(CLASS_SCAN_YIELD_SECONDS, function() Filters:ProcessClassScans(generation) end)
    else
        local refreshVisible = self.queueNeedsVisibleRefresh
        local refreshKnown = self.queueNeedsKnownVisibleRefresh
        local animateRefresh = self.queueFilterTransition == true
        self.classQueue, self.queueIndex, self.queuedItems, self.queueScheduled = {}, nil, {}, false
        self.queueNeedsVisibleRefresh, self.queueNeedsKnownVisibleRefresh, self.queueFilterTransition = false, false, false
        local module = ns.modules.vendorList
        local settings = ns:GetSettings('vendorList')
        if (refreshKnown or (refreshVisible and settings.filterClasses)) and module and module.active
            and MerchantFrame and MerchantFrame:IsShown() and MerchantFrame.selectedTab ~= 2 then
            if refreshKnown and module.RefreshKnownItemStates then module:RefreshKnownItemStates() end
            module:QueueRefresh(false, false)
        end
    end
end

local function QueueTooltipScan(link, merchantIndex, needClass, needKnown, allowRetry)
    local itemID = GetItemID(link)
    if not itemID then return end
    local rules = GetRules(link)
    if not rules then return end
    needKnown = needKnown == true
    local pending = Filters.queuedItems[itemID]
    if pending then
        pending.needClass = pending.needClass or needClass
        pending.needKnown = pending.needKnown or needKnown
        pending.merchantIndex = pending.merchantIndex or merchantIndex
        return
    end
    local needsClass = needClass and not rules.classScanComplete
    local needsKnown = needKnown and not rules.knownScanComplete
    if not needsClass and not needsKnown then return end
    local attempts = needsClass and (rules.classScanAttempts or 0) or 0
    local knownAttempts = needsKnown and (rules.knownScanAttempts or 0) or 0
    if (needsClass and (attempts >= CLASS_SCAN_MAX_ATTEMPTS or (attempts > 0 and not allowRetry)))
        and (not needsKnown or knownAttempts >= CLASS_SCAN_MAX_ATTEMPTS or (knownAttempts > 0 and not allowRetry)) then return end
    if needsKnown and (knownAttempts >= CLASS_SCAN_MAX_ATTEMPTS or (knownAttempts > 0 and not allowRetry)) then
        needsKnown = false
    end
    if needsClass and (attempts >= CLASS_SCAN_MAX_ATTEMPTS or (attempts > 0 and not allowRetry)) then
        needsClass = false
    end
    if not needsClass and not needsKnown then return end
    pending = {id = itemID, link = link, merchantIndex = merchantIndex,
        needClass = needsClass, needKnown = needsKnown}
    rules.classScanLink, rules.classScanMerchantIndex = link, merchantIndex or rules.classScanMerchantIndex
    Filters.queuedItems[itemID] = pending
    Filters.classQueue[#Filters.classQueue + 1] = pending
    if Filters.queueScheduled then return end
    Filters.queueScheduled = true
    Filters.queueNeedsVisibleRefresh, Filters.queueNeedsKnownVisibleRefresh = false, false
    if not Filters.queueIndex then Filters.queueIndex = 1 end
    local generation = Filters.queueGeneration
    C_Timer.After(CLASS_SCAN_YIELD_SECONDS, function() Filters:ProcessClassScans(generation) end)
end

function Filters:QueueClassScan(link, allowRetry, merchantIndex)
    QueueTooltipScan(link, merchantIndex, true, false, allowRetry)
end

function Filters:QueueKnownScans(entries)
    for _, entry in ipairs(entries or {}) do
        if not entry.buyback and entry.link then
            QueueTooltipScan(entry.link, entry.index, false, true, false)
        end
    end
end

function Filters:RetryClassScanForItem(itemID)
    local module = ns.modules.vendorList
    local settings = ns:GetSettings('vendorList')
    if not module or not module.active or not settings.filterClasses or not MerchantFrame
        or not MerchantFrame:IsShown() or MerchantFrame.selectedTab == 2 then return end
    local rules = self.ruleCache[tonumber(itemID)]
    if rules and not rules.classScanComplete and rules.classScanAttempts == 1 and rules.classScanLink then
        self:QueueClassScan(rules.classScanLink, true, rules.classScanMerchantIndex)
    end
end

function Filters:RetryKnownScanForItem(itemID, merchantIndex)
    local module = ns.modules.vendorList
    if not module or not module.active or not MerchantFrame or not MerchantFrame:IsShown()
        or MerchantFrame.selectedTab == 2 then return end
    local rules = self.ruleCache[tonumber(itemID)]
    if rules and not rules.knownScanComplete
        and rules.knownScanAttempts == 1 and rules.classScanLink then
        QueueTooltipScan(rules.classScanLink, merchantIndex or rules.classScanMerchantIndex,
            false, true, true)
    end
end

function Filters:RetryUnavailableClassScans()
    local module = ns.modules.vendorList
    local settings = ns:GetSettings('vendorList')
    if not module or not module.active or not settings.filterClasses or not MerchantFrame
        or not MerchantFrame:IsShown() or MerchantFrame.selectedTab == 2 then return end
    for _, rules in pairs(self.ruleCache) do
        if not rules.classScanComplete and rules.classScanAttempts == 1 and rules.classScanLink then
            self:QueueClassScan(rules.classScanLink, true, rules.classScanMerchantIndex)
        end
    end
end

function Filters:Prepare()
    local character = {class = select(2, UnitClass('player')), professions = {}, professionsComplete = false}
    if GetProfessions and GetProfessionInfo then
        local ok, p1, p2, p3, p4, p5, p6 = pcall(GetProfessions)
        if ok then
            character.professionsComplete = true
            local professions = {p1, p2, p3, p4, p5, p6}
            for slot = 1, 6 do
                local index = professions[slot]
                if index then
                    local professionOK, name = pcall(GetProfessionInfo, index)
                    if professionOK and name then character.professions[name] = true
                    else character.professionsComplete = false end
                end
            end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then
        local countOK, count = pcall(GetNumSkillLines)
        if countOK and type(count) == 'number' then
            character.professionsComplete = true
            for index = 1, count do
                local lineOK, name, isHeader = pcall(GetSkillLineInfo, index)
                if not lineOK then character.professionsComplete = false
                elseif name and not isHeader then character.professions[name] = true end
            end
        end
    end
    self.character = character
end

function Filters:ShouldHide(entry, settings)
    local info = entry.info or {}
    if settings.hideKnown and entry.alreadyKnown == true then return true, 'known' end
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
            if not rules.classScanComplete then
                self:QueueClassScan(entry.link, nil, entry.index)
            end
        end
    end
    return false
end
