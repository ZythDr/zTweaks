local _, ns = ...

local BagTweaks = {}
local KEY = 'bagTweaks'
local API_VERSION = 1
local integrations = {}
local nativeButtonHooks = setmetatable({}, {__mode = 'k'})
local nativeRootsHooked = setmetatable({}, {__mode = 'k'})
local markedItemButtons = setmetatable({}, {__mode = 'k'})
local baganatorFrameHooks = setmetatable({}, {__mode = 'k'})
local baganatorRegionRegistered = false
local baganatorWidgetRegistered = false
local baganatorJunkRegistered = false
local syndicatorSubscribed = false
local deletePopupName = 'ZTWEAKS_BAG_TWEAKS_DELETE_CHEAPEST'
local deleteMarkedPopupName = 'ZTWEAKS_BAG_TWEAKS_DELETE_MARKED'
local MAX_LOOT_PREVIEW = 5
local ruleListeners = {}
local requestedBagItemData, pendingBagItemData = {}, {}

local defaults = {
    enabled = true,
    integrationMode = 'automatic',
    dryRun = true,

    openLootablesEnabled = false,
    openLootablesShowCount = true,
    openLootablesHideUnavailable = false,

    deleteCheapestEnabled = false,
    deletePreferMarked = true,
    deleteOnlyWhenFull = true,
    deletePoorOnly = false,
    deleteProtectTradeGoods = false,
    deleteProtectReagents = false,
    deleteMarkedAtVendorEnabled = false,
    deleteMarkedAtVendorConfirm = true,

    autoSellEnabled = false,
    autoSellPoor = true,
    autoSellCommon = false,
    autoSellUncommon = false,
    autoSellRare = false,
    autoSellEpic = false,
    autoSellUnwantedEquipment = false,
    autoSellSoulboundOnly = false,
    autoSellManualMarking = true,
    autoSellShowIndicators = true,
    autoSellIndicatorStyle = 'native',
    autoSellIndicatorCorner = 'BOTTOMLEFT',
    autoSellIndicatorScale = 1,
    autoSellIndicatorXOffset = 1,
    autoSellIndicatorYOffset = 1,
    autoSellLimitBuyback = true,
    autoSellSummary = true,
    autoSellAllowCompeting = false,
    autoSellModifier = 'CTRL',

    genericParentFrame = '',
    genericAnchor = 'BOTTOMRIGHT',
    genericXOffset = 0,
    genericYOffset = 0,
    genericScale = 1,
}

ns:RegisterModule(KEY, BagTweaks, defaults)
ns.BagTweaks = BagTweaks

local function IsReadable(value)
    if type(issecretvalue) == 'function' then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then return false end
    end
    if type(issecrettable) == 'function' and type(value) == 'table' then
        local ok, secret = pcall(issecrettable, value)
        if ok and secret then return false end
    end
    return true
end

local function ReadableField(object, key)
    if not IsReadable(object) then return nil end
    local ok, value = pcall(function() return object[key] end)
    if not ok or not IsReadable(value) then return nil end
    return value
end

local function SafeCall(fn, ...)
    if type(fn) ~= 'function' then return false end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return false end
    return true, a, b, c, d
end

local function Settings()
    return ns:GetSettings(KEY)
end

local function InCombat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown() == true
end

local function AddMessage(message)
    if type(message) ~= 'string' then return end
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage('|cffd6b15fzTweaks Bag Tweaks:|r ' .. message)
    elseif print then
        print('zTweaks Bag Tweaks: ' .. message)
    end
end

local function MoneyText(copper)
    copper = tonumber(copper) or 0
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local coins = copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. '|TInterface\\MoneyFrame\\UI-GoldIcon:0|t' end
    if silver > 0 or gold > 0 then parts[#parts + 1] = silver .. '|TInterface\\MoneyFrame\\UI-SilverIcon:0|t' end
    parts[#parts + 1] = coins .. '|TInterface\\MoneyFrame\\UI-CopperIcon:0|t'
    return table.concat(parts, ' ')
end

local function ItemIDFromLink(link)
    if not IsReadable(link) or type(link) ~= 'string' then return end
    local id = link:match('|Hitem:(%d+)') or link:match('item:(%d+)')
    id = tonumber(id)
    if IsReadable(id) then return id end
end

local function ItemIdentity(itemID, link)
    if IsReadable(link) and type(link) == 'string' then
        local itemString = link:match('|H(item:[^|]+)|h') or link:match('(item:[^|]+)')
        if itemString then return itemString end
    end
    if IsReadable(itemID) and type(itemID) == 'number' then return 'item:' .. tostring(itemID) end
end

local function GetItemInfo(itemID)
    if not IsReadable(itemID) or type(itemID) ~= 'number' then return end
    local getter = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    if type(getter) ~= 'function' then return end
    local ok, name, link, quality, itemLevel, requiredLevel, itemType, subType, stackSize, equipLocation,
        icon, sellPrice = pcall(getter, itemID)
    if not ok then return end
    return {
        name = IsReadable(name) and name or nil,
        link = IsReadable(link) and link or nil,
        quality = IsReadable(quality) and quality or nil,
        itemType = IsReadable(itemType) and itemType or nil,
        subType = IsReadable(subType) and subType or nil,
        equipLocation = IsReadable(equipLocation) and equipLocation or nil,
        icon = IsReadable(icon) and icon or nil,
        sellPrice = IsReadable(sellPrice) and sellPrice or nil,
        stackSize = IsReadable(stackSize) and stackSize or nil,
    }
end

local function RequestBagItemData(itemID)
    local events = BagTweaks.eventFrame
    local settings = Settings()
    local request = C_Item and C_Item.RequestLoadItemDataByID
    if not events or not settings.enabled or settings.integrationMode == 'generic'
        or requestedBagItemData[itemID] or type(request) ~= 'function' then return end

    -- GetItemInfo can succeed as a Lua call while returning no item data.
    -- Request each unresolved bag item once to avoid retry loops on failure.
    requestedBagItemData[itemID] = true
    if not next(pendingBagItemData) then events:RegisterEvent('ITEM_DATA_LOAD_RESULT') end
    pendingBagItemData[itemID] = true
    if not SafeCall(request, itemID) then
        pendingBagItemData[itemID] = nil
        if not next(pendingBagItemData) then events:UnregisterEvent('ITEM_DATA_LOAD_RESULT') end
    end
end

local function GetInstantInfo(itemID)
    if not (C_Item and type(C_Item.GetItemInfoInstant) == 'function') then return end
    local ok, _, _, _, equipLocation, icon, classID, subclassID = pcall(C_Item.GetItemInfoInstant, itemID)
    if not ok then return end
    return {
        equipLocation = IsReadable(equipLocation) and equipLocation or nil,
        icon = IsReadable(icon) and icon or nil,
        classID = IsReadable(classID) and classID or nil,
        subclassID = IsReadable(subclassID) and subclassID or nil,
    }
end

local function GetBagSlots(bagID)
    local api = C_Container
    local getter = api and api.GetContainerNumSlots or GetContainerNumSlots
    local ok, count = SafeCall(getter, bagID)
    if ok and IsReadable(count) and type(count) == 'number' and count >= 0 then return math.floor(count) end
    return nil
end

local function GetLiveEntry(bagID, slotID)
    if not IsReadable(bagID) or not IsReadable(slotID)
        or type(bagID) ~= 'number' or type(slotID) ~= 'number' or slotID < 1 then return end
    local api = C_Container
    local infoGetter = api and api.GetContainerItemInfo or GetContainerItemInfo
    local linkGetter = api and api.GetContainerItemLink or GetContainerItemLink
    local ok, itemInfo = SafeCall(infoGetter, bagID, slotID)
    if not ok or not IsReadable(itemInfo) or type(itemInfo) ~= 'table' then return end
    local itemID = ReadableField(itemInfo, 'itemID')
    local linkOK, link = SafeCall(linkGetter, bagID, slotID)
    if not IsReadable(itemID) or type(itemID) ~= 'number' then
        itemID = linkOK and ItemIDFromLink(link) or nil
    end
    if not IsReadable(itemID) or type(itemID) ~= 'number' then return end

    local count = ReadableField(itemInfo, 'stackCount')
    local countKnown = type(count) == 'number' and count >= 1
    if type(count) ~= 'number' then count = 1 end
    local item = GetItemInfo(itemID)
    local instant = GetInstantInfo(itemID)
    if item and item.name and type(item.sellPrice) == 'number' then
        requestedBagItemData[itemID] = nil
    else
        RequestBagItemData(itemID)
    end
    local quality = ReadableField(itemInfo, 'quality')
    if type(quality) ~= 'number' and item then quality = item.quality end
    local sellPrice = item and item.sellPrice or nil
    local bound
    if C_Item and type(C_Item.IsBound) == 'function' then
        local location = {bagID = bagID, slotIndex = slotID}
        local boundOK, result = pcall(C_Item.IsBound, location)
        if boundOK and IsReadable(result) and type(result) == 'boolean' then bound = result end
    end
    local questField = ReadableField(itemInfo, 'isQuestItem')
    local quest = questField == true
    local questKnown = type(questField) == 'boolean'
    -- Forever exposes quest-item state through this separate native container
    -- API on builds where GetContainerItemInfo has no isQuestItem field.
    if not questKnown then
        local questInfoGetter = api and api.GetContainerItemQuestInfo or _G.GetContainerItemQuestInfo
        if type(questInfoGetter) == 'function' then
            local questOK, questInfo = SafeCall(questInfoGetter, bagID, slotID)
            if questOK and IsReadable(questInfo) and type(questInfo) == 'table' then
                local isQuestItem = ReadableField(questInfo, 'isQuestItem')
                if type(isQuestItem) == 'boolean' then
                    quest, questKnown = isQuestItem, true
                end
            elseif questOK and type(questInfo) == 'boolean' then
                -- Older global APIs return the quest flag as their first value.
                quest, questKnown = questInfo, true
            end
        end
    end
    if not quest and C_Item and type(C_Item.IsQuestItem) == 'function' then
        local questOK, result = pcall(C_Item.IsQuestItem, {bagID = bagID, slotIndex = slotID})
        if questOK and IsReadable(result) and type(result) == 'boolean' then
            quest, questKnown = result, true
        end
    end
    local classID = instant and instant.classID or nil
    local enumClass = Enum and Enum.ItemClass
    local questClass = enumClass and enumClass.Quest
    if type(questClass) == 'number' and classID == questClass then quest, questKnown = true, true end
    return {
        bag = bagID,
        slot = slotID,
        itemID = itemID,
        link = linkOK and IsReadable(link) and link or (item and item.link),
        identity = ItemIdentity(itemID, linkOK and link or (item and item.link)),
        count = count,
        countKnown = countKnown,
        quality = quality,
        price = sellPrice,
        name = item and item.name or nil,
        icon = item and item.icon or (instant and instant.icon),
        itemType = item and item.itemType or nil,
        subType = item and item.subType or nil,
        equipLocation = item and item.equipLocation or (instant and instant.equipLocation),
        classID = classID,
        subclassID = instant and instant.subclassID or nil,
        hasLoot = ReadableField(itemInfo, 'hasLoot'),
        locked = ReadableField(itemInfo, 'isLocked') == true,
        lockedKnown = type(ReadableField(itemInfo, 'isLocked')) == 'boolean',
        bound = bound,
        quest = quest,
        questKnown = questKnown,
        itemInfo = itemInfo,
    }
end

local function IsEmptySlot(bagID, slotID)
    local api = C_Container
    local getter = api and api.GetContainerItemInfo or GetContainerItemInfo
    local ok, info = SafeCall(getter, bagID, slotID)
    if not ok then return nil end
    if info == nil then return true end
    if not IsReadable(info) or type(info) ~= 'table' then return nil end
    local fieldOK, itemID = pcall(function() return info.itemID end)
    if not fieldOK or not IsReadable(itemID) then return nil end
    if itemID ~= nil and type(itemID) ~= 'number' then return nil end
    return itemID == nil
end

local function GetCarriedBagIDs()
    local result = {}
    local maxBag = type(NUM_BAG_SLOTS) == 'number' and NUM_BAG_SLOTS or 4
    for bagID = 0, maxBag do result[#result + 1] = bagID end
    -- Some Forever builds expose the reagent bag as a separate carried container.
    local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    if type(reagent) == 'number' and reagent > maxBag then result[#result + 1] = reagent end
    return result
end

local function GetGeneralCarriedBagIDs()
    local result = {}
    local maxBag = type(NUM_BAG_SLOTS) == 'number' and NUM_BAG_SLOTS or 4
    for bagID = 0, maxBag do result[#result + 1] = bagID end
    return result
end

local function NativeInventoryScan()
    local api = C_Container
    local itemGetter = api and api.GetContainerItemInfo or _G.GetContainerItemInfo
    local slotGetter = api and api.GetContainerNumSlots or _G.GetContainerNumSlots
    if type(itemGetter) ~= 'function' or type(slotGetter) ~= 'function' then
        return {}, false, 'native live container APIs are unavailable'
    end
    local items = {}
    for _, bagID in ipairs(GetCarriedBagIDs()) do
        local slotCount = GetBagSlots(bagID)
        if slotCount == nil then return {}, false, 'native live container slot count could not be read' end
        for slotID = 1, slotCount do
            local entry = GetLiveEntry(bagID, slotID)
            if entry then items[#items + 1] = entry end
        end
    end
    return items, true, 'native live container APIs'
end

local function GetBaganatorFrame()
    local viewManagement = Baganator and Baganator.ViewManagement
    if viewManagement and type(viewManagement.GetBackpackFrame) == 'function' then
        local ok, frame = pcall(viewManagement.GetBackpackFrame)
        if ok and frame then return frame end
    end
    return _G.Baganator_BackpackViewFrame
end

function BagTweaks:HookBaganatorFrame()
    local frame = GetBaganatorFrame()
    if not frame or baganatorFrameHooks[frame] or type(frame.HookScript) ~= 'function' then return end
    if InCombat() then self.needsBaganatorHook = true; return end
    local showOK = pcall(frame.HookScript, frame, 'OnShow', function()
        BagTweaks.lastIntegration = 'baganator'
        BagTweaks:Refresh()
    end)
    local hideOK = pcall(frame.HookScript, frame, 'OnHide', function() BagTweaks:Refresh() end)
    if showOK and hideOK then baganatorFrameHooks[frame] = true end
end

local function IsShown(frame)
    if not frame or type(frame.IsShown) ~= 'function' then return false end
    local ok, shown = pcall(frame.IsShown, frame)
    return ok and shown == true
end

local function IsBaganatorViewLive(frame)
    local api = Syndicator and Syndicator.API
    if not frame or not api or type(api.GetCurrentCharacter) ~= 'function' then return false end
    local current = api.GetCurrentCharacter()
    return IsReadable(current) and type(current) == 'string'
        and frame.isLive == true and frame.lastCharacter == current
end

local function GetBaganatorInventory()
    local api = Syndicator and Syndicator.API
    if not api or type(api.GetCurrentCharacter) ~= 'function' or type(api.GetCharacter) ~= 'function'
        or not Syndicator.Constants or type(Syndicator.Constants.AllBagIndexes) ~= 'table' then
        return {}, false, 'Syndicator current-character cache unavailable'
    end
    local frame = GetBaganatorFrame()
    if IsShown(frame) and not IsBaganatorViewLive(frame) then
        return {}, false, 'Baganator is displaying another character inventory'
    end
    local characterName = api.GetCurrentCharacter()
    if not IsReadable(characterName) or type(characterName) ~= 'string' then
        return {}, false, 'Syndicator current character is not ready'
    end
    local character = api.GetCharacter(characterName)
    local bags = ReadableField(character, 'bags')
    if type(bags) ~= 'table' then return {}, false, 'Syndicator current-character bags are unavailable' end
    local result = {}
    for bagIndex, bagID in ipairs(Syndicator.Constants.AllBagIndexes) do
        if IsReadable(bagID) and type(bagID) == 'number' and bagID >= 0 then
            local bagItems = ReadableField(bags, bagIndex)
            if type(bagItems) == 'table' then
                for slotID, cached in pairs(bagItems) do
                    if IsReadable(slotID) and type(slotID) == 'number' and slotID >= 1 and IsReadable(cached) then
                        local itemID = ReadableField(cached, 'itemID')
                        if IsReadable(itemID) and type(itemID) == 'number' then
                            local link = ReadableField(cached, 'itemLink')
                            local live = GetLiveEntry(bagID, slotID)
                            if live and live.itemID == itemID then
                                -- Keep Syndicator's cached data as the provider. Live queries only
                                -- supplement fields needed for safe operation and classification.
                                live.count = ReadableField(cached, 'itemCount') or live.count
                                live.quality = ReadableField(cached, 'quality') or live.quality
                                local cachedHasLoot = ReadableField(cached, 'hasLoot')
                                if cachedHasLoot ~= nil then live.hasLoot = cachedHasLoot end
                                local cachedBound = ReadableField(cached, 'isBound')
                                if cachedBound ~= nil then live.bound = cachedBound end
                                live.link = link or live.link
                                live.identity = ItemIdentity(live.itemID, live.link)
                                result[#result + 1] = live
                            end
                        end
                    end
                end
            end
        end
    end
    return result, true, 'Syndicator current-character cache, live slots revalidated'
end

local function GetCurrentCharacterRules()
    if type(zTweaksCharDB) ~= 'table' then zTweaksCharDB = {} end
    if type(zTweaksCharDB.bagTweaks) ~= 'table' then zTweaksCharDB.bagTweaks = {} end
    local data = zTweaksCharDB.bagTweaks
    if type(data.manualItems) ~= 'table' then data.manualItems = {} end
    if type(data.blacklistedItems) ~= 'table' then data.blacklistedItems = {} end
    if type(data.protectedCategories) ~= 'table' then data.protectedCategories = {selling = {}, deletion = {}} end
    if type(data.protectedCategories.selling) ~= 'table' then data.protectedCategories.selling = {} end
    if type(data.protectedCategories.deletion) ~= 'table' then data.protectedCategories.deletion = {} end
    return data
end

local function IsItemBlacklisted(entry)
    return entry and IsReadable(entry.itemID) and type(entry.itemID) == 'number'
        and GetCurrentCharacterRules().blacklistedItems[entry.itemID] == true
end

local function EnumValue(enumName, key, fallback)
    local enum = Enum and Enum[enumName]
    local value = enum and enum[key]
    if IsReadable(value) and type(value) == 'number' then return value end
    return fallback
end

local armorMaximumByClass = {
    WARRIOR = 4, PALADIN = 4, HUNTER = 3, ROGUE = 2, PRIEST = 1,
    DEATHKNIGHT = 4, SHAMAN = 3, MAGE = 1, WARLOCK = 1, MONK = 2,
    DRUID = 2, DEMONHUNTER = 2, EVOKER = 3,
}

local function IsClassInappropriateEquipment(entry)
    if not entry or not IsReadable(entry.classID) or type(entry.classID) ~= 'number'
        or not IsReadable(entry.subclassID) or type(entry.subclassID) ~= 'number' then return false end
    local armorClass = EnumValue('ItemClass', 'Armor', 4)
    local weaponClass = EnumValue('ItemClass', 'Weapon', 2)
    local classToken
    if type(UnitClass) == 'function' then
        local ok, _, token = pcall(UnitClass, 'player')
        if ok and IsReadable(token) then classToken = token end
    end
    if not classToken then return false end
    if entry.classID == armorClass then
        local maximum = armorMaximumByClass[classToken]
        if not maximum then return false end
        local cloth = EnumValue('ItemArmorSubclass', 'Cloth', 1)
        local plate = EnumValue('ItemArmorSubclass', 'Plate', 4)
        local shield = EnumValue('ItemArmorSubclass', 'Shield', 6)
        return entry.subclassID >= cloth and entry.subclassID <= plate
            and entry.subclassID > maximum and entry.subclassID ~= shield
            and entry.equipLocation ~= 'INVTYPE_CLOAK'
    elseif entry.classID == weaponClass then
        -- Only apply this rule when the Forever enum exposes enough numeric data.
        local subclass = Enum and Enum.ItemWeaponSubclass
        if not subclass then return false end
        local allowed = {
            WARRIOR = {'Axe1H','Axe2H','Bow','Gun','Mace1H','Mace2H','Polearm','Sword1H','Sword2H','Staff','FistWeapon','Dagger','Crossbow'},
            PALADIN = {'Axe1H','Axe2H','Mace1H','Mace2H','Polearm','Sword1H','Sword2H'},
            HUNTER = {'Axe1H','Axe2H','Bow','Gun','Polearm','Sword1H','Sword2H','Staff','FistWeapon','Dagger','Crossbow'},
            ROGUE = {'Axe1H','Mace1H','Sword1H','FistWeapon','Dagger'},
            PRIEST = {'Mace1H','Staff','Dagger','Wand'},
            DEATHKNIGHT = {'Axe1H','Axe2H','Mace1H','Mace2H','Polearm','Sword1H','Sword2H'},
            SHAMAN = {'Axe1H','Axe2H','Mace1H','Mace2H','Dagger','FistWeapon','Staff'},
            MAGE = {'Sword1H','Staff','Dagger','Wand'},
            WARLOCK = {'Sword1H','Staff','Dagger','Wand'},
            MONK = {'Axe1H','Mace1H','Sword1H','Polearm','Staff','FistWeapon'},
            DRUID = {'Mace1H','Staff','Dagger','FistWeapon','Polearm'},
            DEMONHUNTER = {'Axe1H','Sword1H','Dagger','FistWeapon','Warglaive'},
            EVOKER = {'Axe1H','Mace1H','Sword1H','Staff','Dagger'},
        }
        local allowedNames = allowed[classToken]
        if not allowedNames then return false end
        for _, name in ipairs(allowedNames) do
            if type(subclass[name]) == 'number' and entry.subclassID == subclass[name] then return false end
        end
        return true
    end
    return false
end

local function IsRecipeOrSpellItem(entry)
    local recipeClass = EnumValue('ItemClass', 'Recipe', 9)
    if entry and entry.classID == recipeClass then return true end
    if entry and C_Item and type(C_Item.GetItemSpell) == 'function' then
        local ok, spell = pcall(C_Item.GetItemSpell, entry.itemID)
        return ok and IsReadable(spell) and spell ~= nil
    end
    return false
end

local function IsQuestItem(entry)
    return entry and entry.quest == true
end

local function GetCategoryProtection(entry, operation)
    local integration = BagTweaks:GetIntegration()
    local plugin = integration.kind == 'plugin' and integration.plugin
    if not (plugin and type(plugin.getCategories) == 'function') then return false, true end
    local ok, categories = pcall(plugin.getCategories, entry)
    if not ok or not IsReadable(categories) or type(categories) ~= 'table' then return false, false end
    local configured = GetCurrentCharacterRules().protectedCategories[operation]
    for key, value in pairs(categories) do
        local category = type(key) == 'number' and value or (value == true and key or nil)
        if IsReadable(category) and type(category) == 'string' and configured[category] == true then return true, true end
    end
    return false, true
end

local function GetAutoSellRule(entry)
    local settings = Settings()
    if entry.quality == 0 and settings.autoSellPoor then return 'Poor-quality item' end
    if entry.quality == 1 and settings.autoSellCommon then return 'Common-quality item' end
    if entry.quality == 2 and settings.autoSellUncommon then return 'Uncommon-quality item' end
    if entry.quality == 3 and settings.autoSellRare then return 'Rare-quality item' end
    if entry.quality == 4 and settings.autoSellEpic then return 'Epic-quality item' end
    if settings.autoSellUnwantedEquipment and IsClassInappropriateEquipment(entry) then
        return 'Class-inappropriate equipment'
    end
end

local function ClassifyForSale(entry)
    local settings = Settings()
    local data = GetCurrentCharacterRules()
    local manual = entry.identity and data.manualItems[entry.identity]
    if not IsReadable(entry.itemID) or type(entry.itemID) ~= 'number' or not entry.identity then
        return false, 'item identity is incomplete', 'unknown'
    end
    if IsItemBlacklisted(entry) then return false, 'item is blacklisted from selling and deletion', 'protected' end
    if entry.countKnown ~= true then return false, 'stack quantity is unavailable', 'unknown' end
    if entry.questKnown ~= true then return false, 'quest-item status is unavailable', 'unknown' end
    if entry.lockedKnown ~= true then return false, 'item lock state is unavailable', 'unknown' end
    if entry.locked then return false, 'item slot is locked', 'protected' end
    if IsQuestItem(entry) then return false, 'quest item', 'protected' end
    if manual == 'protect' then return false, 'manually protected', 'protected' end
    local categoryProtected, categoryKnown = GetCategoryProtection(entry, 'selling')
    if not categoryKnown then return false, 'bag category information is unavailable', 'unknown' end
    if categoryProtected then return false, 'protected by bag category', 'protected' end
    if manual == 'delete' then return false, 'marked for deletion at a vendor', 'delete' end
    if manual == 'exempt' then return false, 'manually exempted', 'exempt' end
    if not IsReadable(entry.quality) or type(entry.quality) ~= 'number'
        or not IsReadable(entry.price) or type(entry.price) ~= 'number' then
        return false, 'item metadata or vendor price is not loaded', 'unknown'
    end
    if entry.price <= 0 then return false, 'no positive vendor price', 'excluded' end
    -- A manual sell mark is an explicit choice and does not consult automatic
    -- quality rules. The safety checks above still apply to every sale.
    local rule = manual == 'sell' and 'Manually marked' or GetAutoSellRule(entry)
    if not rule then return false, 'no selling rule matched', 'normal' end
    if manual ~= 'sell' and settings.autoSellSoulboundOnly and entry.quality ~= 0 and entry.bound ~= true then
        if entry.bound == nil then return false, 'binding status is unavailable', 'unknown' end
        return false, 'not soulbound', 'excluded'
    end
    return true, rule, manual == 'sell' and 'manual' or 'automatic'
end

local function ClassifyForDeletion(entry, saleEligible)
    local settings = Settings()
    local data = GetCurrentCharacterRules()
    local manual = entry.identity and data.manualItems[entry.identity]
    if not entry.identity or not IsReadable(entry.itemID) then return false, 'item identity is incomplete' end
    if IsItemBlacklisted(entry) then return false, 'item is blacklisted from selling and deletion' end
    if entry.countKnown ~= true then return false, 'stack quantity is unavailable' end
    if entry.questKnown ~= true then return false, 'quest-item status is unavailable' end
    if entry.lockedKnown ~= true then return false, 'item lock state is unavailable' end
    if entry.locked then return false, 'item slot is locked' end
    if IsQuestItem(entry) then return false, 'quest item is protected' end
    if manual == 'protect' then return false, 'manually protected' end
    local categoryProtected, categoryKnown = GetCategoryProtection(entry, 'deletion')
    if not categoryKnown then return false, 'bag category information is unavailable' end
    if categoryProtected then return false, 'protected by bag category' end
    if manual == 'sell' and not saleEligible then return false, 'selling mark does not grant deletion permission' end
    if manual == 'delete' then return false, 'marked for vendor deletion' end
    if not IsReadable(entry.quality) or type(entry.quality) ~= 'number'
        or not IsReadable(entry.price) or type(entry.price) ~= 'number' then
        return false, 'item quality or vendor price is unknown'
    end
    if not IsReadable(entry.classID) or type(entry.classID) ~= 'number' then
        return false, 'item class data is unknown'
    end
    if entry.price <= 0 then return false, 'vendor price is not positive' end
    if entry.classID == EnumValue('ItemClass', 'Weapon', 2)
        or entry.classID == EnumValue('ItemClass', 'Armor', 4) then return false, 'equipment is protected' end
    if IsRecipeOrSpellItem(entry) then return false, 'learnable or spell-bearing item is protected' end
    -- Auto Sell already checked this stack against its own quality and item rules.
    -- The quality and material settings below govern the unprioritized fallback.
    if saleEligible then return true end
    if entry.quality > 0 and settings.deletePoorOnly then return false, 'fallback limited to Poor quality' end
    local isTradeGood = entry.classID == EnumValue('ItemClass', 'Tradegoods', 7)
    if settings.deleteProtectTradeGoods and isTradeGood then return false, 'trade goods are protected' end
    if settings.deleteProtectReagents then
        local ok, isReagent = SafeCall(C_Item and C_Item.IsCraftingReagent, entry.itemID)
        if ok and IsReadable(isReagent) and type(isReagent) == 'boolean' then
            if isReagent then return false, 'crafting reagents are protected' end
        elseif isTradeGood then
            return false, 'crafting reagent status is unknown'
        end
    end
    return true, 'lowest known positive vendor value'
end

local function ClassifyForMarkedDeletion(entry, allowUnmarked)
    local manual = entry and entry.identity and GetCurrentCharacterRules().manualItems[entry.identity]
    if not entry or not entry.identity or not IsReadable(entry.itemID) then
        return false, 'item identity is incomplete'
    end
    if not allowUnmarked and manual ~= 'delete' then return false, 'item is not marked for deletion' end
    if IsItemBlacklisted(entry) then return false, 'item is blacklisted from selling and deletion' end
    if entry.countKnown ~= true then return false, 'stack quantity is unavailable' end
    if entry.lockedKnown ~= true then return false, 'item lock state is unavailable' end
    if entry.locked then return false, 'item slot is locked' end
    if manual == 'protect' then return false, 'manually protected' end
    if not IsReadable(entry.price) or type(entry.price) ~= 'number' then
        return false, 'vendor-value status is unknown'
    end
    if entry.price > 0 then return false, 'item has a vendor value; use Auto Sell instead' end
    return true, 'manually marked for vendor deletion'
end

local deletionPriorityLabels = {
    'Marked for destruction',
    'Selected for Auto Sell',
    'Lowest eligible vendor value',
}

local function GetDeletionPriority(entry)
    local settings = Settings()
    local manual = entry.identity and GetCurrentCharacterRules().manualItems[entry.identity]
    if settings.deletePreferMarked and manual == 'delete' then
        local eligible, reason = ClassifyForMarkedDeletion(entry)
        if not eligible then return nil, reason end
        local protected, known = GetCategoryProtection(entry, 'deletion')
        if not known then return nil, 'bag category information is unavailable' end
        if protected then return nil, 'protected by bag category' end
        return 1
    end

    local saleEligible
    if settings.deletePreferMarked and settings.autoSellEnabled then
        local saleReason
        saleEligible, saleReason = ClassifyForSale(entry)
        if not saleEligible and manual == 'sell' then return nil, saleReason end
    end
    local eligible, reason = ClassifyForDeletion(entry, saleEligible)
    if not eligible then return nil, reason end
    return saleEligible and 2 or 3
end

function BagTweaks:ClassifyItem(bagID, slotID)
    local entry = GetLiveEntry(bagID, slotID)
    if not entry then return nil, 'slot is empty or item data is unavailable' end
    local sellable, sellReason, sellType = ClassifyForSale(entry)
    local priority, deleteReason = GetDeletionPriority(entry)
    local manual = entry.identity and GetCurrentCharacterRules().manualItems[entry.identity]
    return {
        entry = entry,
        sellable = sellable,
        sellReason = sellReason,
        sellType = sellType,
        deletable = priority ~= nil,
        deleteReason = priority and deletionPriorityLabels[priority] or deleteReason,
        protected = sellType == 'protected',
        blacklisted = IsItemBlacklisted(entry) == true,
        markedForDeletion = manual == 'delete',
        manual = manual,
    }
end

local function NativeButtonLocation(button)
    if not button then return end
    -- Baganator's category view can reparent live item buttons into temporary
    -- layout frames. Its BGR location remains the authoritative bag/slot.
    local bgr = ReadableField(button, 'BGR')
    local itemLocation = ReadableField(bgr, 'itemLocation')
    local locationBag = ReadableField(itemLocation, 'bagID')
    local locationSlot = ReadableField(itemLocation, 'slotIndex')
    if IsReadable(locationBag) and IsReadable(locationSlot)
        and type(locationBag) == 'number' and type(locationSlot) == 'number' then
        return locationBag, locationSlot
    end
    local bgrBag = ReadableField(bgr, 'bagID')
    local bgrSlot = ReadableField(bgr, 'slotID')
    if IsReadable(bgrBag) and IsReadable(bgrSlot)
        and type(bgrBag) == 'number' and type(bgrSlot) == 'number' then
        return bgrBag, bgrSlot
    end
    if type(button.GetBagAndSlot) == 'function' then
        local ok, bagID, slotID = pcall(button.GetBagAndSlot, button)
        if ok and IsReadable(bagID) and IsReadable(slotID) then return bagID, slotID end
    end
    if type(button.GetSlotAndBagID) == 'function' then
        local ok, slotID, bagID = pcall(button.GetSlotAndBagID, button)
        if ok and IsReadable(bagID) and IsReadable(slotID) then return bagID, slotID end
    end
    if type(button.GetBagID) == 'function' and type(button.GetID) == 'function' then
        local ok, bagID = pcall(button.GetBagID, button)
        local idOK, slotID = pcall(button.GetID, button)
        if ok and idOK and IsReadable(bagID) and IsReadable(slotID) then return bagID, slotID end
    end
    -- Classic-style Forever container buttons expose the bag on their parent
    -- and the slot as their button ID rather than implementing GetBagID().
    if type(button.GetID) == 'function' and type(button.GetParent) == 'function' then
        local idOK, slotID = pcall(button.GetID, button)
        local parentOK, parent = pcall(button.GetParent, button)
        if idOK and parentOK and parent and type(parent.GetID) == 'function' then
            local bagOK, bagID = pcall(parent.GetID, parent)
            if bagOK and IsReadable(bagID) and IsReadable(slotID)
                and type(bagID) == 'number' and type(slotID) == 'number' and slotID > 0 then
                return bagID, slotID
            end
        end
    end
end

local function ModifierDown(modifier)
    if modifier == 'ALT' then return type(IsAltKeyDown) == 'function' and IsAltKeyDown() end
    if modifier == 'SHIFT' then return type(IsShiftKeyDown) == 'function' and IsShiftKeyDown() end
    return type(IsControlKeyDown) == 'function' and IsControlKeyDown()
end

local function OtherModifierDown(modifier)
    if modifier == 'CTRL' then return type(IsShiftKeyDown) == 'function' and IsShiftKeyDown() end
    return type(IsControlKeyDown) == 'function' and IsControlKeyDown()
end

local function SetSellingMarkerTexture(texture, state)
    local scale = tonumber(Settings().autoSellIndicatorScale) or 1
    scale = math.max(.5, math.min(2, scale))
    local destroying = state == 'delete'
    local style = destroying and 'native' or Settings().autoSellIndicatorStyle
    if state == 'protected' then
        texture:SetSize(14 * scale, 14 * scale)
        texture:SetTexture('Interface\\Icons\\INV_Misc_Lock_01')
    elseif style == 'peddler' then
        -- Normalize the supplied full-canvas 16px art to the user's observed
        -- 0.9x preference; native atlas styles use a 1.25x baseline below.
        texture:SetSize(14.4 * scale, 14.4 * scale)
        texture:SetTexture('Interface\\AddOns\\zTweaks\\Media\\peddler-coins')
    elseif style == 'prominent' and type(texture.SetAtlas) == 'function' then
        texture:SetSize(22.5 * scale, 22.5 * scale)
        texture:SetAtlas('plunderstorm-icon-plunderCoins-big')
    elseif type(texture.SetAtlas) == 'function' then
        texture:SetSize(17.5 * scale, 17.5 * scale)
        texture:SetAtlas(destroying and 'lootroll-toast-icon-pass-up' or 'lootroll-toast-icon-greed-up')
    else
        texture:SetSize(17.5 * scale, 17.5 * scale)
        texture:SetTexture(destroying and 'Interface\\Buttons\\UI-GroupLoot-Pass-Up'
            or 'Interface\\Buttons\\UI-GroupLoot-Coin-Up')
    end
end

local VALID_MARKER_CORNERS = {
    TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true,
}

local function AnchorSellingMarker(button, texture)
    if type(texture.ClearAllPoints) ~= 'function' or type(texture.SetPoint) ~= 'function' then return end
    local point = Settings().autoSellIndicatorCorner
    if not VALID_MARKER_CORNERS[point] then point = 'BOTTOMLEFT' end
    local x = tonumber(Settings().autoSellIndicatorXOffset) or 1
    local y = tonumber(Settings().autoSellIndicatorYOffset) or 1
    texture:ClearAllPoints()
    texture:SetPoint(point, button, point, x, y)
end

local BAGANATOR_CORNER_POINTS = {
    top_left = {'TOPLEFT', 2, -2},
    top_right = {'TOPRIGHT', -2, -2},
    bottom_left = {'BOTTOMLEFT', 2, 2},
    bottom_right = {'BOTTOMRIGHT', -2, 2},
}

local function AnchorBaganatorSellingMarker(button, texture)
    local api = Baganator and Baganator.API
    if not button or not api or type(api.GetCurrentCornerForWidget) ~= 'function'
        or type(texture.ClearAllPoints) ~= 'function' or type(texture.SetPoint) ~= 'function' then return end
    local ok, corner = pcall(api.GetCurrentCornerForWidget, 'ztweaks_bag_mark')
    local anchor = ok and BAGANATOR_CORNER_POINTS[corner]
    if not anchor then return end
    local x = tonumber(Settings().autoSellIndicatorXOffset) or 1
    local y = tonumber(Settings().autoSellIndicatorYOffset) or 1
    texture:ClearAllPoints()
    texture:SetPoint(anchor[1], button, anchor[1], anchor[2] + x, anchor[3] + y)
end

local function CleanTooltipText(text)
    if not IsReadable(text) or type(text) ~= 'string' then return nil end
    return text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
        :gsub('|H.-|h(.-)|h', '%1'):gsub('|T.-|t', ''):match('^%s*(.-)%s*$')
end

local function MatchesLocalizedFormat(text, formatString)
    text, formatString = CleanTooltipText(text), CleanTooltipText(formatString)
    if not text or not formatString then return false end
    local pattern, index = {'^'}, 1
    while index <= #formatString do
        local pair = formatString:sub(index, index + 1)
        if pair == '%s' then
            pattern[#pattern + 1] = '.+'
            index = index + 2
        elseif pair == '%d' then
            pattern[#pattern + 1] = '%d+'
            index = index + 2
        else
            local character = formatString:sub(index, index)
            if character:match('[%^%$%(%)%%%.%[%]%*%+%-%?]') then
                pattern[#pattern + 1] = '%' .. character
            else
                pattern[#pattern + 1] = character
            end
            index = index + 1
        end
    end
    pattern[#pattern + 1] = '$'
    return text:match(table.concat(pattern)) ~= nil
end

local function GetOpenLootableSkillStatus(entry)
    local getter = C_TooltipInfo and C_TooltipInfo.GetBagItem
    if type(getter) ~= 'function' then return nil, 'required-skill tooltip data is unavailable' end
    local ok, info = SafeCall(getter, entry.bag, entry.slot)
    local lines = ok and ReadableField(info, 'lines')
    if type(lines) ~= 'table' then return nil, 'required-skill tooltip data is unavailable' end
    local requiredSkillFormats = {}
    if type(ITEM_MIN_SKILL) == 'string' then requiredSkillFormats[#requiredSkillFormats + 1] = ITEM_MIN_SKILL end
    if type(ITEM_REQ_SKILL) == 'string' then requiredSkillFormats[#requiredSkillFormats + 1] = ITEM_REQ_SKILL end
    local lineTypes = Enum and Enum.TooltipDataLineType
    local requiredSkillType = lineTypes and (lineTypes.RequiredSkill or lineTypes.ItemRequirement)
    for _, line in ipairs(lines) do
        if IsReadable(line) and type(line) == 'table' then
            local lineType = ReadableField(line, 'type')
            if requiredSkillType ~= nil and lineType == requiredSkillType then
                return true, 'requires a skill'
            end
            local left = ReadableField(line, 'leftText')
            for _, formatString in ipairs(requiredSkillFormats) do
                if MatchesLocalizedFormat(left, formatString) then return true, 'requires a skill' end
            end
        end
    end
    return false
end

local function CanOpenLootable(entry)
    if not entry or entry.hasLoot ~= true then return false, 'item has no loot' end
    if not entry.countKnown then return false, 'stack quantity is unavailable' end
    if entry.lockedKnown ~= true then return false, 'item lock state is unavailable' end
    if entry.locked then return false, 'locked container' end
    local requiresSkill, reason = GetOpenLootableSkillStatus(entry)
    if requiresSkill == nil then return false, reason end
    if requiresSkill then return false, reason end
    return true
end

function BagTweaks:ToggleManualItem(bagID, slotID, mode)
    local entry = GetLiveEntry(bagID, slotID)
    if not entry or not entry.identity then return false, nil, 'item identity is unavailable' end
    if entry.locked then return false, nil, 'locked items cannot be marked for selling or deletion' end
    local rules = GetCurrentCharacterRules().manualItems
    local state = rules[entry.identity]
    if IsItemBlacklisted(entry) then
        return false, state, 'item is blacklisted from selling and deletion; modifier + middle-click removes it from the blacklist'
    end
    if state == 'protect' and mode ~= 'protect' then
        return false, state, 'item is manually protected; use the second modifier + right-click to remove protection first'
    end
    if IsQuestItem(entry) and not Settings().deleteMarkedAtVendorEnabled then
        return false, state, 'quest items can only be manually marked for deletion when vendor deletion is enabled'
    end
    if mode == 'protect' then
        rules[entry.identity] = state == 'protect' and nil or 'protect'
    elseif mode == 'delete' then
        if not Settings().deleteMarkedAtVendorEnabled then return false, state, 'vendor deletion marks are disabled' end
        if state == 'delete' then
            rules[entry.identity] = nil
        else
            local eligible, reason = ClassifyForMarkedDeletion(entry, true)
            if not eligible then return false, state, reason end
            rules[entry.identity] = 'delete'
        end
    elseif state == 'delete' then
        rules[entry.identity] = nil
    elseif mode == 'exempt' then
        rules[entry.identity] = state == 'exempt' and nil or 'exempt'
    else
        local automatic = Settings().autoSellEnabled and GetAutoSellRule(entry) ~= nil
        if Settings().deleteMarkedAtVendorEnabled then
            local eligible, reason = ClassifyForMarkedDeletion(entry, true)
            if eligible then
                rules[entry.identity] = 'delete'
            elseif state == 'sell' or state == 'exempt' then
                rules[entry.identity] = nil
            elseif IsReadable(entry.price) and type(entry.price) == 'number' and entry.price <= 0 then
                return false, state, reason
            elseif not Settings().autoSellEnabled then
                return false, state, 'items with vendor value require Auto Sell to be enabled for a selling mark'
            elseif automatic then
                rules[entry.identity] = 'exempt'
            else
                rules[entry.identity] = 'sell'
            end
        elseif state == 'sell' or state == 'exempt' then
            rules[entry.identity] = nil
        elseif automatic then
            rules[entry.identity] = 'exempt'
        elseif IsReadable(entry.price) and type(entry.price) == 'number' and entry.price <= 0 then
            return false, state, 'item has no positive vendor value; enable Delete manually marked items when visiting a vendor to mark it for deletion'
        else
            rules[entry.identity] = 'sell'
        end
    end
    self:RequestItemRefresh()
    return true, rules[entry.identity]
end

function BagTweaks:ToggleItemBlacklist(bagID, slotID)
    local entry = GetLiveEntry(bagID, slotID)
    if not entry or not IsReadable(entry.itemID) or type(entry.itemID) ~= 'number' then
        return false, false, 'item identity is unavailable'
    end
    local data = GetCurrentCharacterRules()
    local isBlacklisted = data.blacklistedItems[entry.itemID] == true
    if isBlacklisted then
        data.blacklistedItems[entry.itemID] = nil
        local name = IsReadable(entry.name) and type(entry.name) == 'string' and entry.name or ('item #' .. entry.itemID)
        AddMessage('removed ' .. name .. ' from the item blacklist')
    else
        data.blacklistedItems[entry.itemID] = true
        local prefix = 'item:' .. entry.itemID
        for identity, state in pairs(data.manualItems) do
            if type(identity) == 'string' and (identity == prefix or identity:sub(1, #prefix + 1) == prefix .. ':')
                and state ~= 'protect' then
                data.manualItems[identity] = nil
            end
        end
        local name = IsReadable(entry.name) and type(entry.name) == 'string' and entry.name or ('item #' .. entry.itemID)
        AddMessage('blacklisted ' .. name
            .. ' (item ID ' .. entry.itemID .. '); Auto Sell and deletion will ignore it')
    end
    self:RequestItemRefresh()
    return true, not isBlacklisted
end

function BagTweaks:IsItemBlacklisted(bagID, slotID)
    local entry = GetLiveEntry(bagID, slotID)
    return entry ~= nil and IsItemBlacklisted(entry) == true
end

function BagTweaks:SetItemProtected(bagID, slotID, protected)
    if protected then return self:ToggleManualItem(bagID, slotID, 'protect') end
    local entry = GetLiveEntry(bagID, slotID)
    if not entry or not entry.identity then return false end
    local rules = GetCurrentCharacterRules().manualItems
    if rules[entry.identity] == 'protect' then rules[entry.identity] = nil end
    self:RequestItemRefresh()
    return true, rules[entry.identity]
end

function BagTweaks:SetCategoryProtected(category, operation, protected)
    if not IsReadable(category) or type(category) ~= 'string' or category == '' then return false end
    if operation ~= 'selling' and operation ~= 'deletion' then return false end
    local categories = GetCurrentCharacterRules().protectedCategories[operation]
    categories[category] = protected == true and true or nil
    self:RequestItemRefresh()
    return true
end

function BagTweaks:IsCategoryProtected(category, operation)
    if operation ~= 'selling' and operation ~= 'deletion' then return false end
    return GetCurrentCharacterRules().protectedCategories[operation][category] == true
end

function BagTweaks:GetAvailableCategories()
    local integration = self:GetIntegration()
    local plugin = integration.kind == 'plugin' and integration.plugin
    if not (plugin and type(plugin.getCategories) == 'function') then return {} end
    local names, seen = {}, {}
    local function Add(value)
        if IsReadable(value) and type(value) == 'string' and value ~= '' and not seen[value] then
            names[#names + 1] = value
            seen[value] = true
        end
    end
    if type(plugin.getCategoryNames) == 'function' then
        local ok, categories = pcall(plugin.getCategoryNames)
        if ok and IsReadable(categories) and type(categories) == 'table' then
            for key, value in pairs(categories) do Add(type(key) == 'number' and value or (value == true and key or nil)) end
        end
    else
        local items, live = self:GetInventory(integration)
        if live then
            for _, entry in ipairs(items) do
                local ok, categories = pcall(plugin.getCategories, entry)
                if ok and IsReadable(categories) and type(categories) == 'table' then
                    for key, value in pairs(categories) do Add(type(key) == 'number' and value or (value == true and key or nil)) end
                end
            end
        end
    end
    table.sort(names)
    return names
end

function BagTweaks:ShouldShowSellingIndicator(bagID, slotID)
    local entry = GetLiveEntry(bagID, slotID)
    if not entry then return false end
    local manual = GetCurrentCharacterRules().manualItems[entry.identity]
    local showSellingMarkers = Settings().autoSellEnabled and Settings().autoSellShowIndicators
    if manual == 'delete' then
        return Settings().deleteMarkedAtVendorEnabled == true or showSellingMarkers, 'delete', manual
    end
    if manual == 'protect' and (showSellingMarkers or Settings().deleteMarkedAtVendorEnabled) then
        return true, 'protected', manual
    end
    if manual == 'sell' and showSellingMarkers then return true, 'sell', manual end
    if manual == 'exempt' then return false, nil, manual end
    if not showSellingMarkers then return false end
    local sellable = ClassifyForSale(entry)
    if sellable then return true, 'sell', manual end
    return false, nil, manual
end

local function GetPluginIntegration()
    local mode = Settings().integrationMode
    if type(mode) == 'string' and mode:sub(1, 7) == 'plugin:' then return integrations[mode:sub(8)] end
    local ids = {}
    for id in pairs(integrations) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local integration = integrations[id]
        if type(integration.isActive) == 'function' then
            local ok, active = pcall(integration.isActive)
            if ok and active == true then return integration end
        end
    end
end

function BagTweaks:GetIntegration()
    local mode = Settings().integrationMode or 'automatic'
    if mode == 'generic' then return {id = 'generic', kind = 'generic', full = false, available = true} end
    if mode == 'blizzard' then return {id = 'blizzard', kind = 'blizzard', full = true, available = true} end
    if mode == 'baganator' then
        local available = Baganator ~= nil and Baganator.API ~= nil
            and Syndicator ~= nil and Syndicator.API ~= nil
        return {id = 'baganator', kind = 'baganator', full = true, available = available}
    end
    if type(mode) == 'string' and mode:sub(1, 7) == 'plugin:' then
        local plugin = integrations[mode:sub(8)]
        if plugin then
            local ok, active = pcall(plugin.isActive)
            return {id = plugin.id, kind = 'plugin', full = true,
                available = ok and active == true, plugin = plugin}
        end
        return {id = mode, kind = 'plugin', full = false, available = false}
    end

    local baganatorFrame = GetBaganatorFrame()
    if IsShown(baganatorFrame) then
        return {id = 'baganator', kind = 'baganator', full = true, available = Baganator and Syndicator and true or false}
    end
    local nativeVisible = IsShown(_G.ContainerFrameCombinedBags) or IsShown(_G.ContainerFrameContainer)
    if not nativeVisible then
        for index = 1, 6 do
            if IsShown(_G['ContainerFrame' .. index]) then nativeVisible = true; break end
        end
    end
    if nativeVisible then
        return {id = 'blizzard', kind = 'blizzard', full = true, available = true}
    end
    local plugin = GetPluginIntegration()
    if plugin then return {id = plugin.id, kind = 'plugin', full = true, available = true, plugin = plugin} end
    if self.lastIntegration == 'blizzard' then
        return {id = 'blizzard', kind = 'blizzard', full = true, available = true}
    end
    if Baganator and Baganator.API and Syndicator and Syndicator.API and self.lastIntegration == 'baganator' then
        return {id = 'baganator', kind = 'baganator', full = true, available = true}
    end
    return {id = 'blizzard', kind = 'blizzard', full = true, available = true}
end

function BagTweaks:GetInventory(integration, forceNative)
    integration = integration or self:GetIntegration()
    if not integration.available then return {}, false, 'selected integration is unavailable' end
    if integration.kind == 'plugin' and integration.plugin then
        local ok, result = pcall(integration.plugin.getInventory)
        if not ok or not IsReadable(result) or type(result) ~= 'table'
            or result.isLive ~= true or type(result.items) ~= 'table' then
            return {}, false, 'compatibility integration did not provide live current-character inventory'
        end
        return result.items, true, integration.plugin.id .. ' current-character inventory'
    end
    if integration.kind == 'baganator' and not forceNative then return GetBaganatorInventory() end
    return NativeInventoryScan()
end

local function GetIntegrationFrame(integration)
    if integration.kind == 'baganator' then return GetBaganatorFrame() end
    if integration.kind == 'plugin' and integration.plugin then
        local ok, frame = pcall(integration.plugin.getBagFrame)
        if ok then return frame end
    end
    local combined = _G.ContainerFrameCombinedBags
    if IsShown(combined) then return combined end
    local container = _G.ContainerFrameContainer
    if IsShown(container) then return container end
    return combined or container or _G.ContainerFrame1
end

local function RefreshIntegratedItemButtons(integration)
    local api = Baganator and Baganator.API
    if api and type(api.RequestItemButtonsRefresh) == 'function' then
        pcall(api.RequestItemButtonsRefresh)
    end
    local plugin = integration.kind == 'plugin' and integration.plugin
    if plugin and type(plugin.requestItemButtonsRefresh) == 'function' then
        pcall(plugin.requestItemButtonsRefresh)
    end
end

function BagTweaks:RequestItemRefresh()
    if self.utilityFrame then self:Refresh() end
    RefreshIntegratedItemButtons(self:GetIntegration())
    if self.eventFrame then self:UpdateNativeMarkers() end
    if type(self.OnRulesChanged) == 'function' then pcall(self.OnRulesChanged, self) end
end

local function Tooltip(button, title, lines)
    if not GameTooltip or not GameTooltip.SetOwner then return end
    GameTooltip:SetOwner(button, 'ANCHOR_TOP')
    GameTooltip:SetText(title)
    for _, line in ipairs(lines or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function ItemNameOrLink(entry)
    return ReadableField(entry.itemInfo, 'hyperlink') or entry.link or entry.name or ('Item #' .. entry.itemID)
end

function BagTweaks:CreateUtilityUI()
    if self.utilityFrame then return end
    local container = CreateFrame('Frame', 'zTweaksBagUtilityButtons', UIParent)
    container:SetSize(72, 24)
    self.utilityFrame = container
    local function CreateUtilityButton(name, atlas, fallback, label, callback)
        local button = CreateFrame('Button', name, container, 'UIPanelButtonTemplate')
        button:SetSize(32, 22)
        button:RegisterForClicks('AnyUp')
        button.icon = button:CreateTexture(nil, 'OVERLAY')
        button.icon:SetSize(17, 17)
        button.icon:SetPoint('CENTER')
        local getAtlasInfo = C_Texture and C_Texture.GetAtlasInfo
        local hasAtlas = getAtlasInfo and getAtlasInfo(atlas)
        if hasAtlas then
            button.icon:SetAtlas(atlas)
        else
            button.icon:SetTexture(fallback)
        end
        button:SetScript('OnClick', callback)
        button:SetScript('OnEnter', function(self)
            local lines = {}
            if Settings().dryRun then lines[#lines + 1] = '|cffffcc00Dry run:|r no item action will be performed.' end
            local integration = BagTweaks:GetIntegration()
            lines[#lines + 1] = 'Provided by zTweaks'
            if self == BagTweaks.openButton then
                if BagTweaks.lootRun then
                    lines[#lines + 1] = 'Opening lootables. Click again to stop.'
                elseif self.lootPreview then
                    lines[#lines + 1] = #self.lootPreview > 0 and 'Ready to open' or 'No eligible containers.'
                    for _, entry in ipairs(self.lootPreview) do
                        lines[#lines + 1] = ItemNameOrLink(entry) .. (entry.count > 1 and (' ×' .. entry.count) or '')
                    end
                    local more = self.count - #self.lootPreview
                    if more > 0 then lines[#lines + 1] = ('and %d more stack(s)'):format(more) end
                end
            end
            if integration.kind == 'generic' then lines[#lines + 1] = 'Scans carried bags only when clicked.' end
            Tooltip(self, label, lines)
        end)
        button:SetScript('OnLeave', function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        return button
    end
    self.openButton = CreateUtilityButton('zTweaksBagOpenLootablesButton', 'VignetteLoot', 'Interface\\Icons\\INV_Misc_Chest_01',
        'Open Lootables', function() BagTweaks:OpenLootables() end)
    self.openButton.countText = self.openButton:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalSmall')
    self.openButton.countText:SetPoint('BOTTOMRIGHT', self.openButton, 'BOTTOMRIGHT', -1, 1)
    self.openButton.countText:SetTextColor(1, .82, 0)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo('SpecDial_EdgeShine') then
        local spinner = self.openButton:CreateTexture(nil, 'OVERLAY', nil, 1)
        spinner:SetAtlas('SpecDial_EdgeShine')
        spinner:SetSize(21, 21)
        spinner:SetPoint('CENTER')
        spinner:Hide()
        local spin = spinner:CreateAnimationGroup()
        spin:SetLooping('REPEAT')
        local rotation = spin:CreateAnimation('Rotation')
        rotation:SetOrigin('CENTER', 0, 0)
        rotation:SetDegrees(-360)
        rotation:SetDuration(.8)
        self.openButton.spinner, self.openButton.spin = spinner, spin
    end
    self.deleteButton = CreateUtilityButton('zTweaksBagDeleteCheapestButton', 'SCRAP-deactivated',
        'Interface\\AddOns\\zTweaks\\Media\\RecycleBin',
        'Delete Cheapest Item', function() BagTweaks:DeleteCheapestItem() end)
    self.openButton:SetPoint('LEFT', container, 'LEFT', 0, 0)
    self.deleteButton:SetPoint('LEFT', self.openButton, 'RIGHT', 6, 0)
    container:SetWidth(70)
end

local function GenericFrame()
    local name = Settings().genericParentFrame
    if not IsReadable(name) or type(name) ~= 'string' or not name:match('^[%w_]+$') then return nil end
    local target = _G[name]
    if target and type(target.GetObjectType) == 'function' then return target end
end

function BagTweaks:AttachUtilityFrame(integration)
    if not self.utilityFrame or InCombat() then return false end
    integration = integration or self:GetIntegration()
    if integration.kind == 'baganator' then
        self:RegisterBaganator()
        return baganatorRegionRegistered
    end
    local parent, point, relativePoint, x, y = GetIntegrationFrame(integration), 'BOTTOMLEFT', 'BOTTOMLEFT', 10, 8
    if integration.kind == 'generic' then
        parent = GenericFrame()
        point = Settings().genericAnchor
        relativePoint = point
        x, y = tonumber(Settings().genericXOffset) or 0, tonumber(Settings().genericYOffset) or 0
    elseif integration.kind == 'plugin' and integration.plugin then
        if self.utilityPluginAttachment == integration.id then return true end
        if type(integration.plugin.attachUtilityButtons) == 'function' then
            local ok, attached = pcall(integration.plugin.attachUtilityButtons, self.utilityFrame, ns.BagTweaksAPI)
            if ok and attached ~= false then self.utilityPluginAttachment = integration.id; return true end
            return false
        end
    end
    if not parent then return false end
    if self.utilityParent ~= parent or self.utilityIntegration ~= integration.id then
        pcall(self.utilityFrame.SetParent, self.utilityFrame, parent)
        self.utilityFrame:ClearAllPoints()
        self.utilityFrame:SetPoint(point, parent, relativePoint, x, y)
        self.utilityParent, self.utilityIntegration = parent, integration.id
    else
        self.utilityFrame:ClearAllPoints()
        self.utilityFrame:SetPoint(point, parent, relativePoint, x, y)
    end
    self.utilityFrame:SetScale(integration.kind == 'generic' and (tonumber(Settings().genericScale) or 1) or 1)
    return true
end

local function ButtonBagSlot(button)
    local pluginIntegration = BagTweaks:GetIntegration()
    if pluginIntegration.kind == 'plugin' and pluginIntegration.plugin
        and type(pluginIntegration.plugin.getItemButtonLocation) == 'function' then
        local ok, bagID, slotID = pcall(pluginIntegration.plugin.getItemButtonLocation, button)
        if ok and IsReadable(bagID) and IsReadable(slotID) then return bagID, slotID end
    end
    return NativeButtonLocation(button)
end

local function ManualItemMarkingEnabled()
    local settings = Settings()
    return settings.enabled and settings.autoSellManualMarking
        and (settings.autoSellEnabled or settings.deleteMarkedAtVendorEnabled)
end

function BagTweaks:HookManualButton(button)
    if not button or not ManualItemMarkingEnabled() then return end
    if type(button.HookScript) ~= 'function' then return end
    if InCombat() then self.needsManualHooks = true; return end
    local hooks = nativeButtonHooks[button]
    if type(hooks) ~= 'table' then hooks = {}; nativeButtonHooks[button] = hooks end
    if not hooks.right then
        local ok = pcall(button.HookScript, button, 'PreClick', function(self, mouseButton)
            if not ManualItemMarkingEnabled() or mouseButton ~= 'RightButton'
                or not ModifierDown(Settings().autoSellModifier) then return end
            local bagID, slotID = ButtonBagSlot(self)
            if not bagID or not slotID then return end
            local changed, _, reason
            if OtherModifierDown(Settings().autoSellModifier) then
                changed, _, reason = BagTweaks:ToggleManualItem(bagID, slotID, 'protect')
            else
                changed, _, reason = BagTweaks:ToggleManualItem(bagID, slotID)
            end
            if not changed and reason then AddMessage(reason .. '.') end
        end)
        hooks.right = ok == true
    end
    if not hooks.middle then
        local ok = pcall(button.HookScript, button, 'OnMouseUp', function(self, mouseButton)
            if not ManualItemMarkingEnabled() or mouseButton ~= 'MiddleButton'
                or not ModifierDown(Settings().autoSellModifier) then return end
            local bagID, slotID = ButtonBagSlot(self)
            if not bagID or not slotID then return end
            local changed, _, reason = BagTweaks:ToggleItemBlacklist(bagID, slotID)
            if not changed and reason then AddMessage(reason .. '.') end
        end)
        hooks.middle = ok == true
    end
    if not hooks.right and not hooks.middle then nativeButtonHooks[button] = nil end
end

local function VisitBaganatorItemButtons(root, callback, seen)
    if not root or seen[root] then return end
    seen[root] = true
    if type(root.SetItemDetails) == 'function' then callback(root) end
    if type(root.GetChildren) ~= 'function' then return end
    local ok, children = pcall(function() return {root:GetChildren()} end)
    if not ok or type(children) ~= 'table' then return end
    for _, child in ipairs(children) do
        VisitBaganatorItemButtons(child, callback, seen)
    end
end

function BagTweaks:VisitBaganatorButtons(callback)
    local roots, seenRoots = {}, {}
    local viewManagement = Baganator and Baganator.ViewManagement
    if viewManagement and type(viewManagement.GetBackpackFrame) == 'function' then
        local ok, frame = pcall(viewManagement.GetBackpackFrame)
        if ok and frame then roots[#roots + 1] = frame end
    end
    local fallback = GetBaganatorFrame()
    if fallback then roots[#roots + 1] = fallback end
    local seenButtons = {}
    for _, root in ipairs(roots) do
        if not seenRoots[root] then
            seenRoots[root] = true
            VisitBaganatorItemButtons(root, function(button)
                if not seenButtons[button] then
                    seenButtons[button] = true
                    callback(button)
                end
            end, {})
        end
    end
end

function BagTweaks:UpdateNativeButton(button)
    if not button then return end
    self:HookManualButton(button)
    local settings = Settings()
    local showMarkers = (settings.autoSellEnabled and settings.autoSellShowIndicators)
        or settings.deleteMarkedAtVendorEnabled
    if not showMarkers then
        if button.ztBagTweaksMark then button.ztBagTweaksMark:Hide() end
        return
    end
    local bagID, slotID = NativeButtonLocation(button)
    if not bagID or not slotID then
        if button.ztBagTweaksMark then button.ztBagTweaksMark:Hide() end
        return
    end
    local shown, state = self:ShouldShowSellingIndicator(bagID, slotID)
    if not button.ztBagTweaksMark then
        button.ztBagTweaksMark = button:CreateTexture(nil, 'OVERLAY')
        markedItemButtons[button] = true
    end
    local junkIcon = state == 'sell' and button.JunkIcon and IsShown(button.JunkIcon) and button.JunkIcon
    if shown and junkIcon then
        -- Reuse a bag implementation's existing junk marker where possible,
        -- so the custom artwork does not draw a duplicate coin.
        AnchorSellingMarker(button, junkIcon)
        SetSellingMarkerTexture(junkIcon, state)
        button.ztBagTweaksMark:Hide()
    elseif shown then
        AnchorSellingMarker(button, button.ztBagTweaksMark)
        SetSellingMarkerTexture(button.ztBagTweaksMark, state)
        button.ztBagTweaksMark:Show()
    else
        button.ztBagTweaksMark:Hide()
    end
end

local function HideMarkedItemButtons()
    for button in pairs(markedItemButtons) do
        if button.ztBagTweaksMark then button.ztBagTweaksMark:Hide() end
    end
end

local function VisitButtons(frame, callback)
    if not frame then return end
    if type(frame.Items) == 'table' then
        for _, button in ipairs(frame.Items) do callback(button) end
    end
    if type(frame.EnumerateValidItems) == 'function' then
        local ok, iterator, state, initial = pcall(frame.EnumerateValidItems, frame)
        if ok and type(iterator) == 'function' then
            for first, second in iterator, state, initial do
                local button = second or first
                if button then callback(button) end
            end
        end
    end
end

function BagTweaks:UpdateNativeMarkers()
    if not self.utilityFrame then return end
    if InCombat() then self.needsMarkerRefresh = true; return end
    self.needsMarkerRefresh = false
    local settings = Settings()
    local showMarkers = (settings.autoSellEnabled and settings.autoSellShowIndicators)
        or settings.deleteMarkedAtVendorEnabled
    if not settings.enabled or not showMarkers then
        HideMarkedItemButtons()
        return
    end
    local integration = self:GetIntegration()
    if integration.kind == 'plugin' and integration.plugin then
        if type(integration.plugin.forEachItemButton) ~= 'function' then return end
        pcall(integration.plugin.forEachItemButton, function(button)
            self:UpdateNativeButton(button)
        end)
        return
    end
    if integration.kind == 'baganator' then
        local api = Baganator and Baganator.API
        local widgetActive = false
        if api and type(api.IsCornerWidgetActive) == 'function' then
            local ok, active = pcall(api.IsCornerWidgetActive, 'ztweaks_bag_mark')
            widgetActive = ok and active == true
        end
        self:VisitBaganatorButtons(function(button)
            self:HookManualButton(button)
            if widgetActive then
                if button.ztBagTweaksMark then button.ztBagTweaksMark:Hide() end
            else
                -- Baganator owns marker placement. If the user removed this
                -- marker from its Icon Corners list, do not draw a fallback
                -- marker at a zTweaks-controlled position.
                if button.ztBagTweaksMark then button.ztBagTweaksMark:Hide() end
            end
        end)
        return
    end
    if integration.kind ~= 'blizzard' then return end
    local roots, seen = {}, {}
    local combined = _G.ContainerFrameCombinedBags
    if combined then roots[#roots + 1] = combined end
    local group = _G.ContainerFrameContainer
    if group and type(group.ContainerFrames) == 'table' then
        for _, child in ipairs(group.ContainerFrames) do if child then roots[#roots + 1] = child end end
    end
    for index = 1, 6 do
        local child = _G['ContainerFrame' .. index]
        if child then roots[#roots + 1] = child end
    end
    for _, root in ipairs(roots) do
        if not seen[root] and IsShown(root) then
            seen[root] = true
            VisitButtons(root, function(button) self:UpdateNativeButton(button) end)
        end
    end
end

function BagTweaks:RegisterBaganator()
    local api = Baganator and Baganator.API
    if not api then return false end
    if InCombat() then self.needsBaganatorRegister = true; return false end
    if not baganatorRegionRegistered and type(api.RegisterRegion) == 'function' and self.utilityFrame then
        local ok = pcall(api.RegisterRegion, 'zTweaks', 'ztweaks_bag_tools', 'backpack', 'bottom_left', self.utilityFrame)
        if ok then baganatorRegionRegistered = true end
    end
    if (Settings().autoSellEnabled or Settings().deleteMarkedAtVendorEnabled) and not baganatorWidgetRegistered
        and type(api.RegisterCornerWidget) == 'function' then
        local ok = pcall(api.RegisterCornerWidget, 'zTweaks selling mark', 'ztweaks_bag_mark',
            function(widget, details)
                local button = widget and widget.itemButton
                if not button then return false end
                local bagID, slotID
                bagID, slotID = NativeButtonLocation(button)
                local alreadyJunk = ReadableField(details, 'isJunk') == true
                local show, state
                if bagID and slotID then show, state = BagTweaks:ShouldShowSellingIndicator(bagID, slotID) end
                -- Baganator may render cached/category item buttons that have
                -- no live ItemLocation. When its selected junk provider has
                -- already classified the item, use that result for the coin.
                local settings = Settings()
                if show ~= true and not bagID and alreadyJunk
                    and settings.autoSellEnabled and settings.autoSellShowIndicators then
                    show, state = true, 'sell'
                end
                local showMarkers = (settings.autoSellEnabled and settings.autoSellShowIndicators)
                    or settings.deleteMarkedAtVendorEnabled
                if not settings.enabled or not showMarkers
                    or show ~= true then return false end
                local api = Baganator and Baganator.API
                local junkWidgetActive = false
                if api and type(api.IsCornerWidgetActive) == 'function' then
                    local activeOK, active = pcall(api.IsCornerWidgetActive, 'junk')
                    junkWidgetActive = activeOK and active == true
                end
                if state == 'sell' and button.JunkIcon
                    and ((alreadyJunk and junkWidgetActive) or IsShown(button.JunkIcon)) then
                    -- Follow the corner assigned to zTweaks by Baganator even
                    -- when reusing its existing junk texture.
                    AnchorBaganatorSellingMarker(button, button.JunkIcon)
                    SetSellingMarkerTexture(button.JunkIcon, state)
                    return false
                end
                -- Baganator owns the corner choice; zTweaks adds the user's
                -- fine X/Y adjustment relative to that corner.
                AnchorBaganatorSellingMarker(button, widget)
                SetSellingMarkerTexture(widget, state)
                return true
            end,
            function(itemButton)
                local widget = itemButton:CreateTexture(nil, 'OVERLAY')
                widget.itemButton = itemButton
                BagTweaks:HookManualButton(itemButton)
                return widget
            end,
            {corner = 'bottom_left', priority = 4}, true)
        if ok then
            baganatorWidgetRegistered = true
            if type(api.RequestItemButtonsRefresh) == 'function' then pcall(api.RequestItemButtonsRefresh) end
        end
    end
    if Settings().autoSellEnabled and not baganatorJunkRegistered
        and type(api.RegisterJunkPlugin) == 'function' then
        local ok = pcall(api.RegisterJunkPlugin, 'zTweaks', 'ztweaks_bag_tweaks', function(bagID, slotID)
            if not Settings().enabled or not Settings().autoSellEnabled then return false end
            local entry = GetLiveEntry(bagID, slotID)
            if not entry then return false end
            local sellable = ClassifyForSale(entry)
            return sellable == true
        end)
        if ok then baganatorJunkRegistered = true end
    end
    return baganatorRegionRegistered
end

local function RefreshButtonVisibility(self, integration)
    local settings = Settings()
    local viewFrame = GetBaganatorFrame()
    local viewingOtherCharacter = integration.kind == 'baganator' and IsShown(viewFrame)
        and not IsBaganatorViewLive(viewFrame)
    local available = settings.enabled and integration.available and not viewingOtherCharacter
    local showOpen = available and settings.openLootablesEnabled
    local showDelete = available and settings.deleteCheapestEnabled
    local canUseInventory = integration.full and integration.kind ~= 'generic'
    local showCount = showOpen and canUseInventory and settings.openLootablesShowCount
    local hideEmpty = showOpen and canUseInventory and settings.openLootablesHideUnavailable
        and not settings.dryRun and not self.lootRun
    local count, preview = 0, nil
    if showCount or hideEmpty then
        local items, inventoryLive = self:GetInventory(integration, integration.kind ~= 'baganator')
        if inventoryLive then
            if showCount then preview = {} end
            for _, entry in ipairs(items) do
                if CanOpenLootable(entry) then
                    count = count + 1
                    if not preview then break end
                    if count <= MAX_LOOT_PREVIEW then preview[count] = entry end
                end
            end
        end
    end
    if hideEmpty and count == 0 then showOpen = false end
    self.openButton:SetShown(showOpen == true)
    self.deleteButton:SetShown(showDelete == true)
    self.openButton.lootPreview = showOpen and preview or nil
    if showOpen and showCount then
        self.openButton.count = count
        self.openButton.countText:SetText(tostring(count))
    else
        self.openButton.count = nil
        self.openButton.countText:SetText('')
    end
    if integration.kind == 'generic' then
        local target = GenericFrame()
        if target then
            local attached = self:AttachUtilityFrame(integration)
            self.utilityFrame:SetShown((showOpen or showDelete) and attached)
        else
            self.utilityFrame:Hide()
        end
    elseif integration.kind == 'baganator' then
        local showTools = showOpen or showDelete
        local oldWidth = self.utilityFrame:GetWidth()
        self.utilityFrame:SetWidth(showTools and 70 or 0)
        local attached = self:AttachUtilityFrame(integration)
        self.utilityFrame:SetShown(showTools and attached)
        if (oldWidth ~= self.utilityFrame:GetWidth() or not self.baganatorWasAttached) and attached then
            local api = Baganator and Baganator.API
            if api and type(api.RequestLayoutUpdate) == 'function' then pcall(api.RequestLayoutUpdate) end
            self.baganatorWasAttached = true
        end
    else
        local attached = self:AttachUtilityFrame(integration)
        self.utilityFrame:SetShown((showOpen or showDelete) and attached)
    end
    if self.deleteButton then self.deleteButton:SetEnabled(showDelete == true) end
    if self.openButton then self.openButton:SetEnabled(showOpen == true) end
end

function BagTweaks:Refresh()
    if not Settings() or not Settings().enabled then
        self:UpdatePluginSubscription(nil)
        self:UpdateSyndicatorSubscription()
        HideMarkedItemButtons()
        if self.utilityFrame then self.utilityFrame:Hide() end
        return
    end
    if (Settings().openLootablesEnabled or Settings().deleteCheapestEnabled or Settings().autoSellEnabled
        or Settings().deleteMarkedAtVendorEnabled)
        and not self.utilityFrame then
        self:CreateUtilityUI()
    end
    local integration = self:GetIntegration()
    self.activeIntegration = integration
    if integration.kind == 'baganator' and Baganator and Baganator.API then
        self:HookBaganatorFrame()
        self:RegisterBaganator()
    end
    self:UpdatePluginSubscription(integration)
    self:UpdateSyndicatorSubscription()
    if not self.utilityFrame then return end
    RefreshButtonVisibility(self, integration)
    self:UpdateNativeMarkers()
end

function BagTweaks:GetDiagnostics()
    local integration = self:GetIntegration()
    local live, provider
    if integration.kind == 'generic' then
        live, provider = false, 'native live APIs (on-demand only; not scanned)'
    else
        local _, available, source = self:GetInventory(integration)
        live, provider = available, source
    end
    local category = integration.kind == 'plugin' and integration.plugin and integration.plugin.getCategories ~= nil
        or false
    return {
        integration = integration.id,
        provider = provider,
        live = live == true,
        autoSellAvailable = integration.full == true and integration.kind ~= 'generic' and live == true,
        categoryInformationAvailable = category,
        dryRun = Settings().dryRun == true,
    }
end

local function HasEmptyCarriedSlot()
    -- A free specialized reagent-bag slot cannot hold an arbitrary deletion
    -- candidate, so only regular carried slots count for this conservative test.
    local api = C_Container
    local getSlots = api and api.GetContainerNumSlots or GetContainerNumSlots
    if type(getSlots) ~= 'function' then return nil end
    local unknown = false
    for _, bagID in ipairs(GetGeneralCarriedBagIDs()) do
        local ok, slotCount = SafeCall(getSlots, bagID)
        if not ok or not IsReadable(slotCount) or type(slotCount) ~= 'number' or slotCount < 0 then return nil end
        for slotID = 1, math.floor(slotCount) do
            local empty = IsEmptySlot(bagID, slotID)
            if empty == true then return true end
            if empty == nil then unknown = true end
        end
    end
    if unknown then return nil end
    return false
end

function BagTweaks:FindOpenLootables(integration)
    integration = integration or self:GetIntegration()
    local eligible, excluded = {}, {}
    local view = integration.kind == 'baganator' and GetBaganatorFrame()
    if IsShown(view) and not IsBaganatorViewLive(view) then
        return eligible, excluded, false, 'Baganator is displaying another character inventory'
    end
    local items, live, provider = self:GetInventory(integration, integration.kind == 'baganator')
    if not live then return eligible, excluded, false, provider end
    for _, entry in ipairs(items) do
        if entry.hasLoot == true and entry.lockedKnown == true and not entry.locked then
            local fresh = GetLiveEntry(entry.bag, entry.slot)
            if fresh and fresh.itemID == entry.itemID and fresh.hasLoot == true
                and fresh.lockedKnown == true and not fresh.locked then
                local canOpen, reason = CanOpenLootable(fresh)
                if canOpen then
                    eligible[#eligible + 1] = fresh
                else
                    excluded[#excluded + 1] = {entry = fresh, reason = reason}
                end
            elseif fresh and fresh.locked then
                excluded[#excluded + 1] = {entry = fresh, reason = 'locked container'}
            else
                excluded[#excluded + 1] = {entry = entry, reason = 'item changed or live loot state is unavailable'}
            end
        elseif entry.hasLoot == true and (entry.lockedKnown ~= true or entry.locked) then
            excluded[#excluded + 1] = {entry = entry, reason = entry.locked and 'locked container' or 'item lock state is unavailable'}
        elseif entry.hasLoot == nil then
            excluded[#excluded + 1] = {entry = entry, reason = 'lootable status is unavailable'}
        end
    end
    return eligible, excluded, true, provider
end

local function EntryDescription(entry)
    local title = entry.name or entry.link or ('Item #' .. tostring(entry.itemID))
    return string.format('%s [item %d], bag %d slot %d, x%d', title, entry.itemID, entry.bag, entry.slot, entry.count or 1)
end

local function CanOpenFromBags()
    if IsShown(MerchantFrame) or IsShown(TradeFrame) or IsShown(MailFrame)
        or IsShown(BankFrame) or IsShown(GuildBankFrame)
        or IsShown(AuctionHouseFrame) or IsShown(AuctionFrame) then
        return false, 'close the vendor, trade, bank, mail, or auction window before opening lootables.'
    end
    if IsShown(LootFrame) then return false, 'finish looting the current window first.' end
    return true
end

local function UpdateLootSpinner(self)
    local button = self.openButton
    if not button then return end
    if button.spinner then
        button.spinner:SetShown(self.lootRun ~= nil)
        if self.lootRun then button.spin:Play() else button.spin:Stop() end
    end
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then
        button:GetScript('OnEnter')(button)
    end
end

function BagTweaks:FinishOpenLootables(reason)
    local run = self.lootRun
    if not run then return end
    self.lootRun = nil
    if run.timer then run.timer:Cancel() end
    self.lootEvents:UnregisterAllEvents()
    UpdateLootSpinner(self)
    if reason then AddMessage(reason) end
    if run.opened > 0 then AddMessage('opened ' .. run.opened .. ' lootable container(s).') end
    if self.utilityFrame and not InCombat() then self:Refresh() end
end

local function WaitForLootResult(self, run, seconds)
    if run.timer then run.timer:Cancel() end
    run.timer = C_Timer.NewTimer(seconds, function()
        if self.lootRun == run then
            self:FinishOpenLootables('opening stopped because the game did not confirm the last container was looted.')
        end
    end)
end

function BagTweaks:OpenNextLootable()
    local run = self.lootRun
    if not run then return false end
    local allowed, reason = self:CanOperate('open')
    if allowed then allowed, reason = CanOpenFromBags() end
    if not allowed then self:FinishOpenLootables(reason); return false end
    local integration = self:GetIntegration()
    local view = integration.kind == 'baganator' and GetBaganatorFrame()
    if integration.id ~= run.integration or (IsShown(view) and not IsBaganatorViewLive(view)) then
        self:FinishOpenLootables('opening stopped because the bag view changed.')
        return false
    end

    while run.items[run.index] do
        local entry = run.items[run.index]
        local fresh = GetLiveEntry(entry.bag, entry.slot)
        if fresh and fresh.identity == entry.identity and fresh.count == entry.count and CanOpenLootable(fresh) then
            run.attempt = {entry = fresh}
            WaitForLootResult(self, run, 8)
            local useItem = C_Container and C_Container.UseContainerItem or UseContainerItem
            if SafeCall(useItem, fresh.bag, fresh.slot) then return true end
            self:FinishOpenLootables('the client refused to open that container.')
            return false
        end
        run.index = run.index + 1
    end
    self:FinishOpenLootables(run.opened == 0 and 'no queued containers were still eligible.' or nil)
    return false
end

function BagTweaks:OnOpenLootableEvent(event, bag, slot)
    local run = self.lootRun
    if not run then return end
    if event == 'PLAYER_REGEN_DISABLED' then
        self:FinishOpenLootables('opening stopped because combat began.')
        return
    elseif event == 'MERCHANT_SHOW' or event == 'PLAYER_LEAVING_WORLD' then
        self:FinishOpenLootables('opening stopped.')
        return
    end
    local attempt = run.attempt
    if not attempt then return end
    local entry = attempt.entry
    if event == 'LOOT_OPENED' then
        -- Leave time for manual looting and any native confirmation prompts.
        if not attempt.closed and run.timer then run.timer:Cancel(); run.timer = nil end
        return
    elseif event == 'LOOT_CLOSED' and not attempt.closed then
        attempt.closed = true
        WaitForLootResult(self, run, 3)
    elseif event == 'ITEM_LOCK_CHANGED'
        and (not IsReadable(bag) or not IsReadable(slot) or bag ~= entry.bag or slot ~= entry.slot) then
        return
    end
    if not attempt.closed or attempt.checkQueued then return end
    attempt.checkQueued = true
    C_Timer.After(0, function()
        if self.lootRun ~= run or run.attempt ~= attempt then return end
        attempt.checkQueued = false
        local fresh = GetLiveEntry(entry.bag, entry.slot)
        if fresh and fresh.identity == entry.identity then
            if not fresh.countKnown or fresh.count ~= entry.count - 1 or fresh.locked then return end
            run.items[run.index].count = fresh.count
        elseif entry.count == 1 and (fresh or IsEmptySlot(entry.bag, entry.slot)) then
            run.index = run.index + 1
        else
            return
        end
        run.opened = run.opened + 1
        run.attempt = nil
        self:OpenNextLootable()
    end)
end

function BagTweaks:OpenLootables()
    if self.lootRun then self:FinishOpenLootables('opening cancelled.'); return true end
    if not Settings().enabled or not Settings().openLootablesEnabled then return false end
    local integration = self:GetIntegration()
    local eligible, excluded, live, provider = self:FindOpenLootables(integration)
    if not live then AddMessage('cannot read live carried inventory: ' .. tostring(provider)); return false end
    if Settings().dryRun then
        AddMessage('dry run — found ' .. #eligible .. ' lootable stack(s) using ' .. tostring(provider) .. '.')
        for _, entry in ipairs(eligible) do AddMessage('would open ' .. EntryDescription(entry) .. '.') end
        local reasons = {}
        for _, skip in ipairs(excluded) do reasons[skip.reason] = (reasons[skip.reason] or 0) + 1 end
        for reason, count in pairs(reasons) do AddMessage('excluded ' .. count .. ' stack(s): ' .. reason .. '.') end
        if #eligible == 0 then AddMessage('no supported items with a live hasLoot state were found.') end
        return true, #eligible
    end
    if #eligible == 0 then AddMessage('no supported lootable container is available.'); return false end
    if not self.lootEvents then
        self.lootEvents = CreateFrame('Frame')
        self.lootEvents:SetScript('OnEvent', function(_, ...)
            self:OnOpenLootableEvent(...)
        end)
    end
    for _, event in ipairs({'LOOT_OPENED', 'LOOT_CLOSED', 'BAG_UPDATE_DELAYED', 'ITEM_LOCK_CHANGED',
        'PLAYER_REGEN_DISABLED', 'MERCHANT_SHOW', 'PLAYER_LEAVING_WORLD'}) do
        self.lootEvents:RegisterEvent(event)
    end
    self.lootRun = {items = eligible, index = 1, opened = 0, integration = integration.id}
    UpdateLootSpinner(self)
    return self:OpenNextLootable()
end

function BagTweaks:FindCheapestItem(integration)
    integration = integration or self:GetIntegration()
    if integration.kind == 'baganator' then
        local frame = GetBaganatorFrame()
        if IsShown(frame) and not IsBaganatorViewLive(frame) then
            return nil, 'Baganator is displaying another character inventory', {}, 'Baganator'
        end
    end
    -- This is a button click, so read the carried slots directly in Baganator.
    -- The cache can omit uncached items and items that just moved.
    local items, live, provider = self:GetInventory(integration, integration.kind == 'baganator')
    if not live then return nil, 'cannot read live carried inventory: ' .. tostring(provider), {}, provider end
    if Settings().deleteOnlyWhenFull then
        local hasEmpty = HasEmptyCarriedSlot()
        if hasEmpty == true then return nil, 'carried inventory still has an empty slot', {}, provider end
        if hasEmpty ~= false then return nil, 'carried inventory fullness could not be verified', {}, provider end
    end
    local candidates, excluded = {}, {}
    for _, entry in ipairs(items) do
        local fresh = GetLiveEntry(entry.bag, entry.slot)
        if fresh and fresh.itemID == entry.itemID then
            local priority, reason = GetDeletionPriority(fresh)
            if priority then
                fresh.deletePriority = priority
                fresh.totalValue = math.max(0, fresh.price) * fresh.count
                local best = candidates[priority]
                if not best or fresh.totalValue < best.totalValue
                    or (fresh.totalValue == best.totalValue
                        and (fresh.bag < best.bag or (fresh.bag == best.bag and fresh.slot < best.slot))) then
                    candidates[priority] = fresh
                end
            else
                excluded[#excluded + 1] = {entry = fresh, reason = reason}
            end
        else
            excluded[#excluded + 1] = {entry = entry, reason = 'slot changed or item data is unavailable'}
        end
    end
    local best = candidates[1] or candidates[2] or candidates[3]
    local reason
    if not best then
        reason = #items == 0 and 'no readable item stacks were found in carried bags'
            or 'no carried item passes the deletion rules'
    end
    return best, reason, excluded, provider
end

function BagTweaks:FindMarkedItemsForDeletion(integration)
    local items, live, provider = self:GetInventory(integration)
    if not live then return {}, {}, false, provider end
    local marked, excluded, seen = {}, {}, {}
    local rules = GetCurrentCharacterRules().manualItems
    for _, item in ipairs(items) do
        local key = tostring(item.bag) .. ':' .. tostring(item.slot)
        if not seen[key] then
            seen[key] = true
            local fresh = GetLiveEntry(item.bag, item.slot)
            if fresh and rules[fresh.identity] == 'delete' then
                local eligible, reason = ClassifyForMarkedDeletion(fresh)
                if eligible then
                    marked[#marked + 1] = fresh
                else
                    excluded[#excluded + 1] = {entry = fresh, reason = reason}
                end
            end
        end
    end
    table.sort(marked, function(a, b)
        if a.bag == b.bag then return a.slot < b.slot end
        return a.bag < b.bag
    end)
    return marked, excluded, true, provider
end

local function ReportMarkedDeletionDryRun(items, excluded, provider)
    AddMessage('dry run — ' .. #items .. ' marked item stack(s) are eligible for deletion using ' .. tostring(provider) .. '.')
    for _, entry in ipairs(items) do
        AddMessage('would delete ' .. EntryDescription(entry) .. ' (no vendor value).')
    end
    if #excluded > 0 then AddMessage(#excluded .. ' marked stack(s) were skipped by deletion safeguards.') end
end

local function InstallMarkedDeletePopup()
    if not StaticPopupDialogs or StaticPopupDialogs[deleteMarkedPopupName] then return end
    StaticPopupDialogs[deleteMarkedPopupName] = {
        text = 'Delete manually marked items?',
        button1 = DELETE or 'Delete',
        button2 = CANCEL or 'Cancel',
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
        OnShow = function(dialog)
            local pending = dialog and dialog.data
            if not pending or not dialog.text then return end
            local entries = pending.entries or {}
            local lines = {'Delete ' .. #entries .. ' manually marked item stack(s)?'}
            local shown = math.min(#entries, 6)
            for index = 1, shown do
                local entry = entries[index]
                lines[#lines + 1] = EntryDescription(entry)
            end
            if #entries > shown then lines[#lines + 1] = '...and ' .. (#entries - shown) .. ' more.' end
            dialog.text:SetText(table.concat(lines, '\n'))
        end,
        OnAccept = function(dialog)
            local pending = dialog and dialog.data
            if not pending then return end
            if BagTweaks.saleQueue then
                BagTweaks.pendingMarkedDeletion = pending
                return
            end
            BagTweaks:DeleteMarkedItems(pending)
        end,
    }
end

function BagTweaks:PromptMarkedDeletion(pending)
    if not pending or type(pending.entries) ~= 'table' or #pending.entries == 0 then return false end
    if not Settings().enabled or not Settings().deleteMarkedAtVendorEnabled then return false end
    if MerchantFrame and not IsShown(MerchantFrame) then return false end
    if Settings().dryRun then
        ReportMarkedDeletionDryRun(pending.entries, {}, pending.provider)
        return true
    end
    if self.saleQueue then
        self.pendingMarkedDeletion = pending
        return true
    end
    if not Settings().deleteMarkedAtVendorConfirm then return self:DeleteMarkedItems(pending) end
    InstallMarkedDeletePopup()
    if not StaticPopup_Show then
        AddMessage('the marked-item deletion confirmation dialog is unavailable; nothing was deleted.')
        return false
    end
    local popup = StaticPopup_Show(deleteMarkedPopupName, nil, nil, pending)
    if not popup then
        AddMessage('the marked-item deletion confirmation could not be opened; nothing was deleted.')
        return false
    end
    popup.data = pending
    return true
end

function BagTweaks:DeleteMarkedItems(pending)
    if not pending or type(pending.entries) ~= 'table' or #pending.entries == 0 then return false end
    if not Settings().enabled or not Settings().deleteMarkedAtVendorEnabled then return false end
    if MerchantFrame and not IsShown(MerchantFrame) then return false end
    local allowed, reason = self:CanOperate('delete')
    if not allowed then AddMessage(reason); return false end
    local pickup = C_Container and C_Container.PickupContainerItem or PickupContainerItem
    if type(pickup) ~= 'function' or type(DeleteCursorItem) ~= 'function' then
        AddMessage('the client does not expose safe item deletion functions; nothing was deleted.')
        return false
    end

    local deleted, skipped = 0, 0
    for _, snapshot in ipairs(pending.entries) do
        if InCombat() or not Settings().enabled or not Settings().deleteMarkedAtVendorEnabled
            or (MerchantFrame and not IsShown(MerchantFrame)) then break end
        local fresh = GetLiveEntry(snapshot.bag, snapshot.slot)
        local eligible = fresh and fresh.identity == snapshot.identity and ClassifyForMarkedDeletion(fresh)
        if eligible then
            local cursorType = GetCursorInfo()
            if cursorType ~= nil then
                AddMessage('deletion stopped because the cursor is no longer clear.')
                break
            end
            if not SafeCall(pickup, fresh.bag, fresh.slot) then
                AddMessage('the client refused to pick up ' .. EntryDescription(fresh) .. '; deletion stopped.')
                break
            end
            local heldType, heldItemID = GetCursorInfo()
            if heldType ~= 'item' or not IsReadable(heldItemID) or heldItemID ~= fresh.itemID then
                AddMessage('the selected item could not be verified on the cursor; deletion stopped.')
                break
            end
            if not SafeCall(DeleteCursorItem) then
                AddMessage('the client refused to delete ' .. EntryDescription(fresh) .. '; deletion stopped.')
                break
            end
            local afterType = GetCursorInfo()
            if afterType == 'item' then
                AddMessage('the game requested another confirmation for ' .. EntryDescription(fresh)
                    .. '; remaining marked items were left untouched.')
                break
            end
            local empty = IsEmptySlot(fresh.bag, fresh.slot)
            if empty == true then
                deleted = deleted + 1
            else
                AddMessage('deletion of ' .. EntryDescription(fresh) .. ' could not be verified; remaining items were left untouched.')
                break
            end
        else
            skipped = skipped + 1
        end
    end
    if deleted > 0 then AddMessage('deleted ' .. deleted .. ' marked item stack(s).') end
    if skipped > 0 then AddMessage('skipped ' .. skipped .. ' marked stack(s) that changed or no longer passed safeguards.') end
    self:RequestItemRefresh()
    return deleted > 0, deleted
end

function BagTweaks:StartMarkedItemDeletionAtVendor()
    if not Settings().enabled or not Settings().deleteMarkedAtVendorEnabled then return false end
    local integration = self:GetIntegration()
    if not integration.available or not integration.full or integration.kind == 'generic' then
        AddMessage('marked-item deletion requires a fully supported live bag integration.')
        return false
    end
    local items, excluded, live, provider = self:FindMarkedItemsForDeletion(integration)
    if not live then
        AddMessage('marked-item deletion is unavailable: ' .. tostring(provider))
        return false
    end
    if Settings().dryRun then
        if #items > 0 or #excluded > 0 then
            ReportMarkedDeletionDryRun(items, excluded, provider)
        else
            AddMessage('dry run — no manually marked items were found for vendor deletion.')
        end
        return true, #items
    end
    if #items == 0 then return true, 0 end
    self:PromptMarkedDeletion({entries = items, provider = provider})
    return true, #items
end

function BagTweaks:CanOperate(kind)
    local settings = Settings()
    if not settings.enabled then return false, 'Bag Tweaks is disabled.' end
    if settings.dryRun then return false, 'dry run is on; no item action was taken.' end
    if InCombat() then return false, 'item actions are paused during combat.' end
    if kind == 'delete' and self.lootRun then return false, 'stop opening lootables before deleting a stack.' end
    local integration = self:GetIntegration()
    if not integration.available then return false, 'the selected bag integration is unavailable.' end
    if kind == 'sell' and (not integration.full or integration.kind == 'generic') then
        return false, 'Auto Sell requires a live, fully supported bag integration.'
    end
    if kind == 'delete' or kind == 'open' or kind == 'sell' then
        if type(GetCursorInfo) ~= 'function' then return false, 'cursor state cannot be verified safely.' end
        local ok, cursorType = pcall(GetCursorInfo)
        if not ok then return false, 'cursor state cannot be verified safely.' end
        if cursorType ~= nil then return false, 'clear the cursor before using this item action.' end
    end
    return true
end

local function InstallDeletePopup()
    if not StaticPopupDialogs or StaticPopupDialogs[deletePopupName] then return end
    StaticPopupDialogs[deletePopupName] = {
        text = 'Delete this item stack?\n\n%s',
        button1 = DELETE or 'Delete',
        button2 = CANCEL or 'Cancel',
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
        OnHyperlinkClick = function(_, link, text, button)
            if button == 'LeftButton' and link:match('^item:') and SetItemRef then
                SetItemRef(link, text, button)
            end
        end,
        OnAccept = function(dialog)
            local pending = dialog and dialog.data
            if not pending or not Settings().deleteCheapestEnabled then return end
            local allowed, reason = BagTweaks:CanOperate('delete')
            if not allowed then AddMessage(reason); return end
            local fresh = GetLiveEntry(pending.bag, pending.slot)
            if not fresh or fresh.identity ~= pending.identity or fresh.count ~= pending.count
                or fresh.itemID ~= pending.itemID or fresh.price ~= pending.price
                or (Settings().deleteOnlyWhenFull and HasEmptyCarriedSlot() ~= false)
                or GetDeletionPriority(fresh) ~= pending.deletePriority then
                AddMessage('the item changed or is no longer eligible; nothing was deleted.')
                return
            end
            if type(DeleteCursorItem) ~= 'function' then AddMessage('the client has no item deletion API.'); return end
            local pickup = C_Container and C_Container.PickupContainerItem or PickupContainerItem
            if not SafeCall(pickup, fresh.bag, fresh.slot) then
                AddMessage('the client refused to pick up the item.')
                return
            end
            local cursorType, cursorItemID
            if GetCursorInfo then cursorType, cursorItemID = GetCursorInfo() end
            if cursorType ~= 'item' or not IsReadable(cursorItemID)
                or type(cursorItemID) ~= 'number' or cursorItemID ~= fresh.itemID then
                AddMessage('the item could not be moved to the cursor; nothing was deleted.')
                return
            end
            local ok = SafeCall(DeleteCursorItem)
            if not ok then
                SafeCall(pickup, fresh.bag, fresh.slot)
                AddMessage('the client refused to delete the item; the item was returned to its bag.')
            elseif GetCursorInfo() == 'item' then
                AddMessage('the game still has the item on the cursor. Check for a game confirmation.')
            elseif IsEmptySlot(fresh.bag, fresh.slot) == true then
                AddMessage('deleted ' .. EntryDescription(fresh) .. '.')
            else
                AddMessage('deletion could not be verified.')
            end
        end,
    }
end

function BagTweaks:DeleteCheapestItem()
    if not Settings().enabled or not Settings().deleteCheapestEnabled then return false end
    local integration = self:GetIntegration()
    local best, reason, excluded, provider = self:FindCheapestItem(integration)
    local dryRun = Settings().dryRun
    if dryRun then
        AddMessage('dry run — inventory provider: ' .. tostring(provider) .. '.')
        if best then
            AddMessage('would delete ' .. EntryDescription(best) .. ' (' .. deletionPriorityLabels[best.deletePriority]
                .. ', total vendor value ' .. MoneyText(best.totalValue) .. ').')
        else
            AddMessage('no deletion candidate: ' .. tostring(reason) .. '.')
        end
    elseif not best then
        AddMessage('no deletion candidate: ' .. tostring(reason) .. '.')
    end
    if dryRun or not best then
        local reasons = {}
        for _, skip in ipairs(excluded) do reasons[skip.reason] = (reasons[skip.reason] or 0) + 1 end
        for why, count in pairs(reasons) do AddMessage('excluded ' .. count .. ' stack(s): ' .. why .. '.') end
        return dryRun == true, best
    end
    local allowed, blocked = self:CanOperate('delete')
    if not allowed then AddMessage(blocked); return false end
    InstallDeletePopup()
    if not StaticPopup_Show then AddMessage('the confirmation dialog is unavailable.'); return false end
    local details = ItemNameOrLink(best) .. '\nStack: ' .. best.count
        .. '\nTotal vendor value: ' .. MoneyText(best.totalValue)
        .. '\n' .. deletionPriorityLabels[best.deletePriority]
    if StaticPopup_Show(deletePopupName, details, nil, best) then return true, best end
    return false
end

local function GetBuybackCapacity()
    local maxItems = MAX_BUYBACK_ITEMS or BUYBACK_ITEMS_PER_PAGE or 12
    if not IsReadable(maxItems) or type(maxItems) ~= 'number' then maxItems = 12 end
    local current
    if type(GetNumBuybackItems) == 'function' then
        local ok, value = pcall(GetNumBuybackItems)
        if ok and IsReadable(value) and type(value) == 'number' then current = value end
    elseif C_MerchantFrame and type(C_MerchantFrame.GetNumBuybackItems) == 'function' then
        local ok, value = pcall(C_MerchantFrame.GetNumBuybackItems)
        if ok and IsReadable(value) and type(value) == 'number' then current = value end
    end
    return math.max(0, maxItems - (current or 0))
end

local COMPETING_SELLERS = {'Peddler', 'SellJunk', 'Scrap', 'Dejunk'}
local function FindCompetingSeller()
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(isLoaded) ~= 'function' then return end
    for _, addon in ipairs(COMPETING_SELLERS) do
        local ok, loaded = pcall(isLoaded, addon)
        if ok and loaded then return addon end
    end
end

local function ReportAutoSellDryRun(items, skipped, provider)
    local total = 0
    for _, row in ipairs(items) do total = total + row.entry.price * row.entry.count end
    AddMessage('dry run — ' .. #items .. ' stack(s) would be sold, estimated ' .. MoneyText(total)
        .. '; inventory provider: ' .. tostring(provider) .. '.')
    for _, row in ipairs(items) do
        AddMessage('would sell ' .. EntryDescription(row.entry) .. ' — ' .. row.rule .. ', '
            .. MoneyText(row.entry.price * row.entry.count) .. '.')
    end
    local reasons = {}
    for _, row in ipairs(skipped) do reasons[row.reason] = (reasons[row.reason] or 0) + 1 end
    for reason, count in pairs(reasons) do AddMessage('excluded ' .. count .. ' stack(s): ' .. reason .. '.') end
end

function BagTweaks:FindItemsToSell(integration)
    local items, live, provider = self:GetInventory(integration)
    local eligible, skipped = {}, {}
    if not live then return eligible, skipped, false, provider end
    for _, entry in ipairs(items) do
        local fresh = GetLiveEntry(entry.bag, entry.slot)
        if fresh and fresh.itemID == entry.itemID then
            local sellable, rule = ClassifyForSale(fresh)
            if sellable then eligible[#eligible + 1] = {entry = fresh, rule = rule}
            else skipped[#skipped + 1] = {entry = fresh, reason = rule} end
        else
            skipped[#skipped + 1] = {entry = entry, reason = 'slot changed or item data is unavailable'}
        end
    end
    table.sort(eligible, function(a, b)
        if a.entry.bag == b.entry.bag then return a.entry.slot < b.entry.slot end
        return a.entry.bag < b.entry.bag
    end)
    return eligible, skipped, true, provider
end

function BagTweaks:CancelSaleRun(reason)
    self.saleQueue = nil
    self.saleAttempt = nil
    self.pendingMarkedDeletion = nil
    if self.saleTimer and self.saleTimer.Cancel then pcall(self.saleTimer.Cancel, self.saleTimer) end
    self.saleTimer = nil
    if self.saleEventFrame then self.saleEventFrame:UnregisterAllEvents(); self.saleEventFrame = nil end
    if self.saleTotals and self.saleTotals.stacks > 0 and Settings().autoSellSummary then
        AddMessage('sold ' .. self.saleTotals.stacks .. ' stack(s) for ' .. MoneyText(self.saleTotals.copper) .. '.')
    end
    self.saleTotals = nil
    if reason then AddMessage(reason) end
end

function BagTweaks:FinishSaleRun()
    local pending = self.pendingMarkedDeletion
    self:CancelSaleRun()
    if pending then self:PromptMarkedDeletion(pending) end
end

local function IsSameEntry(current, expected)
    return current and expected and current.itemID == expected.itemID and current.identity == expected.identity
end

function BagTweaks:FinishSaleAttempt()
    local attempt = self.saleAttempt
    if not attempt then return end
    local current = GetLiveEntry(attempt.entry.bag, attempt.entry.slot)
    local slotEmpty = IsEmptySlot(attempt.entry.bag, attempt.entry.slot)
    if (current and IsSameEntry(current, attempt.entry) and current.count == attempt.entry.count)
        or (not current and slotEmpty == nil) then
        -- Wait for either a verified slot change or the existing bounded timeout.
        return
    end
    self.saleAttempt = nil
    if self.saleTimer and self.saleTimer.Cancel then pcall(self.saleTimer.Cancel, self.saleTimer) end
    self.saleTimer = nil
    local soldCount = 0
    if slotEmpty == true then
        soldCount = attempt.entry.count
    elseif IsSameEntry(current, attempt.entry) and current.count < attempt.entry.count then
        soldCount = attempt.entry.count - current.count
    end
    if soldCount > 0 then
        self.saleTotals.stacks = self.saleTotals.stacks + 1
        self.saleTotals.copper = self.saleTotals.copper + soldCount * attempt.entry.price
    else
        -- A different occupied item is not proof this sale succeeded.
    end
    self:RunNextSale()
end

function BagTweaks:RunNextSale()
    if not self.saleQueue then return end
    if not Settings().enabled or not Settings().autoSellEnabled or Settings().dryRun then
        self:CancelSaleRun('Auto Sell stopped because its settings changed.')
        return
    end
    local allowed, blocked = self:CanOperate('sell')
    if not allowed then self:CancelSaleRun(blocked); return end
    if InCombat() then self:CancelSaleRun('Auto Sell stopped because combat began.'); return end
    if MerchantFrame and not IsShown(MerchantFrame) then self:CancelSaleRun('Auto Sell stopped because the merchant closed.'); return end
    if Settings().autoSellLimitBuyback and GetBuybackCapacity() <= 0 then
        self:CancelSaleRun('Auto Sell stopped at the merchant buyback limit.')
        return
    end
    local row = table.remove(self.saleQueue, 1)
    if not row then self:FinishSaleRun(); return end
    local fresh = GetLiveEntry(row.entry.bag, row.entry.slot)
    local eligible = fresh and fresh.identity == row.entry.identity and ClassifyForSale(fresh)
    if not eligible then self:RunNextSale(); return end
    row.entry = fresh
    self.saleAttempt = row
    local useItem = C_Container and C_Container.UseContainerItem or UseContainerItem
    local ok = SafeCall(useItem, fresh.bag, fresh.slot)
    if not ok then self:CancelSaleRun('Auto Sell stopped because the client refused an item sale.'); return end
    if C_Timer and type(C_Timer.NewTimer) == 'function' then
        self.saleTimer = C_Timer.NewTimer(1, function()
            if BagTweaks.saleAttempt == row then
                BagTweaks:CancelSaleRun('Auto Sell stopped because the item sale was not confirmed.')
            end
        end)
    elseif C_Timer and type(C_Timer.After) == 'function' then
        C_Timer.After(1, function()
            if BagTweaks.saleAttempt == row then BagTweaks:CancelSaleRun('Auto Sell stopped because the item sale was not confirmed.') end
        end)
    end
end

function BagTweaks:StartAutoSell()
    if not Settings().enabled or not Settings().autoSellEnabled then return false end
    local integration = self:GetIntegration()
    if integration.kind == 'generic' or not integration.full then
        AddMessage('Auto Sell requires a fully supported Blizzard, Baganator, or compatibility integration.')
        return false
    end
    local items, skipped, live, provider = self:FindItemsToSell(integration)
    if not live then AddMessage('Auto Sell is unavailable: ' .. tostring(provider)); return false end
    if Settings().dryRun then ReportAutoSellDryRun(items, skipped, provider); return true end
    local allowed, reason = self:CanOperate('sell')
    if not allowed then AddMessage(reason); return false end
    local competing = FindCompetingSeller()
    if competing and not Settings().autoSellAllowCompeting then
        AddMessage(competing .. ' is also loaded. Auto Sell did not start; allow competing sellers in /zt only if you intend to run both.')
        return false
    end
    local capacity = Settings().autoSellLimitBuyback and GetBuybackCapacity() or #items
    while #items > capacity do table.remove(items) end
    self.saleTotals = {stacks = 0, copper = 0}
    self.saleQueue = items
    self.saleEventFrame = self.saleEventFrame or CreateFrame('Frame')
    self.saleEventFrame:RegisterEvent('BAG_UPDATE_DELAYED')
    self.saleEventFrame:RegisterEvent('MERCHANT_CLOSED')
    self.saleEventFrame:RegisterEvent('PLAYER_REGEN_DISABLED')
    self.saleEventFrame:SetScript('OnEvent', function(_, event)
        if event == 'BAG_UPDATE_DELAYED' then BagTweaks:FinishSaleAttempt()
        elseif event == 'MERCHANT_CLOSED' then BagTweaks:CancelSaleRun('Auto Sell stopped because the merchant closed.')
        elseif event == 'PLAYER_REGEN_DISABLED' then BagTweaks:CancelSaleRun('Auto Sell stopped because combat began.') end
    end)
    if #items == 0 then self:CancelSaleRun('Auto Sell found no eligible items.'); return true end
    if competing then AddMessage('Running alongside ' .. competing .. ' because the setting allows it.') end
    self:RunNextSale()
    return true
end

local function OnSyndicatorBagCacheUpdate(_, characterName)
    if not Settings().enabled then return end
    local current = Syndicator and Syndicator.API and Syndicator.API.GetCurrentCharacter
        and Syndicator.API.GetCurrentCharacter()
    if characterName ~= current then return end
    BagTweaks:Refresh()
end

function BagTweaks:UpdateSyndicatorSubscription()
    local integration = self:GetIntegration()
    local shouldListen = Settings().enabled and integration.kind == 'baganator'
        and (Settings().openLootablesEnabled or Settings().deleteCheapestEnabled or Settings().autoSellEnabled
            or Settings().deleteMarkedAtVendorEnabled)
    local registry = Syndicator and Syndicator.CallbackRegistry
    if shouldListen and not syndicatorSubscribed and registry and type(registry.RegisterCallback) == 'function' then
        local ok = pcall(registry.RegisterCallback, registry, 'BagCacheUpdate', OnSyndicatorBagCacheUpdate, self)
        syndicatorSubscribed = ok
    elseif not shouldListen and syndicatorSubscribed and registry and type(registry.UnregisterCallback) == 'function' then
        pcall(registry.UnregisterCallback, registry, 'BagCacheUpdate', self)
        syndicatorSubscribed = false
    end
end

local function OnPluginInventoryChanged()
    if not Settings().enabled then return end
    BagTweaks:Refresh()
end

function BagTweaks:OnBagItemDataLoaded(itemID, success)
    if not IsReadable(itemID) or not pendingBagItemData[itemID] then return end
    pendingBagItemData[itemID] = nil
    if not next(pendingBagItemData) then self.eventFrame:UnregisterEvent('ITEM_DATA_LOAD_RESULT') end
    if not success or self.bagItemDataRefreshQueued then return end

    self.bagItemDataRefreshQueued = true
    C_Timer.After(0, function()
        self.bagItemDataRefreshQueued = false
        if not Settings().enabled or Settings().integrationMode == 'generic' then return end
        self:Refresh()
        local integration = self.activeIntegration
        if integration and integration.kind ~= 'blizzard' then RefreshIntegratedItemButtons(integration) end
    end)
end

function BagTweaks:UpdatePluginSubscription(integration)
    integration = integration or self:GetIntegration()
    local shouldListen = Settings().enabled and integration.kind == 'plugin'
        and (Settings().openLootablesEnabled or Settings().deleteCheapestEnabled or Settings().autoSellEnabled
            or Settings().deleteMarkedAtVendorEnabled)
    local nextPlugin = shouldListen and integration.plugin or nil
    local current = self.pluginSubscription
    if current and current.plugin == nextPlugin then return end
    if current then
        pcall(current.plugin.unsubscribe, current.callback)
        self.pluginSubscription = nil
    end
    if not nextPlugin then return end
    local record = {plugin = nextPlugin, callback = OnPluginInventoryChanged}
    self.pluginSubscription = record
    local ok, subscribed = pcall(nextPlugin.subscribe, record.callback)
    if not ok or subscribed == false then
        self.pluginSubscription = nil
    end
end

function BagTweaks:UpdateEventSubscriptions()
    if not self.eventFrame then return end
    self.eventFrame:UnregisterAllEvents()
    local settings = Settings()
    if settings.enabled and (settings.openLootablesEnabled or settings.deleteCheapestEnabled or settings.autoSellEnabled
        or settings.deleteMarkedAtVendorEnabled) then
        self.eventFrame:RegisterEvent('ADDON_LOADED')
        self.eventFrame:RegisterEvent('PLAYER_REGEN_ENABLED')
        local mode = settings.integrationMode
        if mode ~= 'generic' then
            self.eventFrame:RegisterEvent('BAG_UPDATE_DELAYED')
            self.eventFrame:RegisterEvent('BAG_OPEN')
            self.eventFrame:RegisterEvent('BAG_CLOSED')
            if next(pendingBagItemData) then self.eventFrame:RegisterEvent('ITEM_DATA_LOAD_RESULT') end
        end
        if (settings.autoSellEnabled or settings.deleteMarkedAtVendorEnabled) and mode ~= 'generic' then
            self.eventFrame:RegisterEvent('MERCHANT_SHOW')
            self.eventFrame:RegisterEvent('MERCHANT_CLOSED')
            self.eventFrame:RegisterEvent('PLAYER_REGEN_DISABLED')
        end
    end
    if not self.eventFrame:IsEventRegistered('ITEM_DATA_LOAD_RESULT') then
        for itemID in pairs(pendingBagItemData) do
            pendingBagItemData[itemID] = nil
            requestedBagItemData[itemID] = nil
        end
    end
    self:UpdateSyndicatorSubscription()
end

function BagTweaks:OnSettingsChanged(setting)
    if self.lootRun and (not Settings().enabled or not Settings().openLootablesEnabled
        or Settings().dryRun or setting == 'integrationMode') then
        self:FinishOpenLootables('opening stopped because Bag Tweaks settings changed.')
    end
    if setting == 'dryRun' and Settings().dryRun then self:CancelSaleRun('Dry run was enabled; active selling stopped.') end
    if setting == 'enabled' and not Settings().enabled then self:CancelSaleRun() end
    if setting == 'autoSellEnabled' and not Settings().autoSellEnabled then
        local pending = self.pendingMarkedDeletion
        self:CancelSaleRun()
        if pending and Settings().enabled and Settings().deleteMarkedAtVendorEnabled and not Settings().dryRun then
            self:PromptMarkedDeletion(pending)
        end
    elseif setting and setting:match('^autoSell') and not Settings().autoSellEnabled then
        self:CancelSaleRun()
    end
    if setting == 'deleteMarkedAtVendorEnabled' and not Settings().deleteMarkedAtVendorEnabled then
        self.pendingMarkedDeletion = nil
        if StaticPopup_Hide then pcall(StaticPopup_Hide, deleteMarkedPopupName) end
    end
    if ((setting == 'enabled' and not Settings().enabled) or (setting == 'dryRun' and Settings().dryRun))
        and StaticPopup_Hide then
        pcall(StaticPopup_Hide, deleteMarkedPopupName)
    end
    if setting == 'integrationMode' and self.saleQueue then
        self:CancelSaleRun('Auto Sell stopped because the bag integration changed.')
    end
    if setting and setting:match('^generic') and InCombat() then self.needsAttach = true end
    self:UpdateEventSubscriptions()
    self:Refresh()
    self:RequestItemRefresh()
    if self.RefreshOptionsStatus then self:RefreshOptionsStatus() end
end

function BagTweaks:Initialize()
    self.eventFrame = CreateFrame('Frame')
    self.eventFrame:SetScript('OnEvent', function(_, event, argument, success)
        if event == 'ADDON_LOADED' then
            if argument == 'Baganator' then
                BagTweaks:HookBaganatorFrame()
                BagTweaks:RegisterBaganator()
            end
            BagTweaks:UpdateSyndicatorSubscription()
            BagTweaks:Refresh()
            if BagTweaks.RefreshOptionsStatus then BagTweaks:RefreshOptionsStatus() end
        elseif event == 'MERCHANT_SHOW' then
            BagTweaks:StartAutoSell()
            BagTweaks:StartMarkedItemDeletionAtVendor()
        elseif event == 'MERCHANT_CLOSED' then
            BagTweaks:CancelSaleRun('Auto Sell stopped because the merchant closed.')
        elseif event == 'PLAYER_REGEN_DISABLED' then
            if BagTweaks.saleQueue then BagTweaks:CancelSaleRun('Auto Sell stopped because combat began.') end
        elseif event == 'PLAYER_REGEN_ENABLED' then
            if BagTweaks.needsBaganatorHook then BagTweaks.needsBaganatorHook = false; BagTweaks:HookBaganatorFrame() end
            if BagTweaks.needsBaganatorRegister then BagTweaks.needsBaganatorRegister = false; BagTweaks:Refresh() end
            if BagTweaks.needsAttach then BagTweaks.needsAttach = false; BagTweaks:Refresh() end
            if BagTweaks.needsManualHooks then BagTweaks.needsManualHooks = false; BagTweaks:UpdateNativeMarkers() end
            if BagTweaks.needsMarkerRefresh then BagTweaks:UpdateNativeMarkers() end
        elseif event == 'ITEM_DATA_LOAD_RESULT' then
            BagTweaks:OnBagItemDataLoaded(argument, success)
        elseif event == 'BAG_UPDATE_DELAYED' or event == 'BAG_OPEN' or event == 'BAG_CLOSED' then
            if event == 'BAG_OPEN' then
                local integration = BagTweaks:GetIntegration()
                BagTweaks.lastIntegration = integration.id
                if integration.kind == 'blizzard' then
                    local roots = {_G.ContainerFrameCombinedBags, _G.ContainerFrameContainer}
                    for index = 1, 6 do roots[#roots + 1] = _G['ContainerFrame' .. index] end
                    for _, root in ipairs(roots) do
                        if root and not nativeRootsHooked[root] and root.HookScript then
                            local ok = pcall(root.HookScript, root, 'OnShow', function()
                                BagTweaks.lastIntegration = 'blizzard'
                                BagTweaks:Refresh()
                            end)
                            if ok then nativeRootsHooked[root] = true end
                        end
                    end
                end
            end
            local integration = BagTweaks:GetIntegration()
            if event ~= 'BAG_UPDATE_DELAYED' or integration.kind == 'blizzard' then
                BagTweaks:Refresh()
            end
        end
    end)
    self:HookBaganatorFrame()
    self:UpdateEventSubscriptions()
    self:Refresh()
    return true
end

local function RegisterIntegration(definition)
    if type(definition) ~= 'table' then return false, 'integration must be a table' end
    local id = definition.id
    if type(id) ~= 'string' or not id:match('^[%w_%-]+$') then return false, 'integration id is invalid' end
    if type(definition.label) ~= 'string' or definition.label == '' then return false, 'integration label is required' end
    if definition.apiVersion ~= API_VERSION then return false, 'unsupported Bag Tweaks API version' end
    local required = {'isActive', 'getInventory', 'getBagFrame', 'getItemButtonLocation',
        'forEachItemButton', 'attachUtilityButtons', 'requestItemButtonsRefresh', 'subscribe', 'unsubscribe'}
    for _, field in ipairs(required) do
        if type(definition[field]) ~= 'function' then return false, 'missing required capability: ' .. field end
    end
    if integrations[id] then return false, 'integration id is already registered' end
    local copy = {}
    for key, value in pairs(definition) do copy[key] = value end
    copy.id = id
    integrations[id] = copy
    if BagTweaks.initialized then
        BagTweaks:Refresh()
        if BagTweaks.RefreshIntegrationOptions then BagTweaks:RefreshIntegrationOptions() end
        if BagTweaks.RefreshOptionsStatus then BagTweaks:RefreshOptionsStatus() end
    end
    return true
end

local function GetRegisteredIntegrations()
    local result = {}
    for id, integration in pairs(integrations) do
        result[#result + 1] = {id = id, label = integration.label}
    end
    table.sort(result, function(left, right) return left.label < right.label end)
    return result
end

local publicAPI = {
    version = API_VERSION,
    CheckCompatibility = function(version) return version == API_VERSION, API_VERSION end,
    RegisterIntegration = RegisterIntegration,
    GetRegisteredIntegrations = GetRegisteredIntegrations,
    IntegrationChanged = function()
        BagTweaks:Refresh()
        BagTweaks:UpdateNativeMarkers()
    end,
    GetIntegration = function() return BagTweaks:GetIntegration() end,
    GetDiagnostics = function() return BagTweaks:GetDiagnostics() end,
    ClassifyItem = function(bagID, slotID) return BagTweaks:ClassifyItem(bagID, slotID) end,
    ToggleManualItem = function(bagID, slotID, mode) return BagTweaks:ToggleManualItem(bagID, slotID, mode) end,
    ToggleItemBlacklist = function(bagID, slotID) return BagTweaks:ToggleItemBlacklist(bagID, slotID) end,
    IsItemBlacklisted = function(bagID, slotID) return BagTweaks:IsItemBlacklisted(bagID, slotID) end,
    SetItemProtected = function(bagID, slotID, protected) return BagTweaks:SetItemProtected(bagID, slotID, protected) end,
    SetCategoryProtected = function(category, operation, protected)
        return BagTweaks:SetCategoryProtected(category, operation, protected)
    end,
    IsCategoryProtected = function(category, operation) return BagTweaks:IsCategoryProtected(category, operation) end,
    GetAvailableCategories = function() return BagTweaks:GetAvailableCategories() end,
    ShouldShowSellingIndicator = function(bagID, slotID) return BagTweaks:ShouldShowSellingIndicator(bagID, slotID) end,
    RequestItemRefresh = function() return BagTweaks:RequestItemRefresh() end,
    GetUtilityButtonContainer = function() return BagTweaks.utilityFrame end,
    AttachUtilityButtons = function(parent, point, relativePoint, x, y)
        if not parent or not BagTweaks.utilityFrame or InCombat() then return false end
        BagTweaks.utilityFrame:SetParent(parent)
        BagTweaks.utilityFrame:ClearAllPoints()
        BagTweaks.utilityFrame:SetPoint(point or 'BOTTOMLEFT', parent, relativePoint or point or 'BOTTOMLEFT', x or 0, y or 0)
        return true
    end,
    OnRulesChanged = function(callback)
        if type(callback) ~= 'function' then return false end
        local token = {}
        ruleListeners[token] = callback
        return function() ruleListeners[token] = nil end
    end,
}
ns.BagTweaksAPI = publicAPI
_G.ZTweaksBagTweaksAPI = publicAPI

local originalRequestItemRefresh = BagTweaks.RequestItemRefresh
function BagTweaks:RequestItemRefresh()
    originalRequestItemRefresh(self)
    for _, callback in pairs(ruleListeners) do pcall(callback, publicAPI) end
end
