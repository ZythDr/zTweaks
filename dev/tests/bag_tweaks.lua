return function(ns, test, eq)
    local module = assert(ns.modules.bagTweaks, 'Bag Tweaks module should be registered')
    local api = assert(ns.BagTweaksAPI, 'Bag Tweaks public API should be registered')

    local settingKeys = {
        'enabled', 'integrationMode', 'dryRun', 'openLootablesEnabled', 'deleteCheapestEnabled',
        'deleteOnlyWhenFull', 'autoSellEnabled', 'autoSellPoor', 'autoSellShowIndicators',
        'autoSellManualMarking', 'autoSellUnwantedEquipment', 'autoSellIndicatorStyle',
    }
    local settings = ns:GetSettings('bagTweaks')
    local savedSettings = {}
    for _, key in ipairs(settingKeys) do savedSettings[key] = settings[key] end

    local oldContainer, oldItem, oldTooltip, oldSkillFormat, oldBags, oldNumBags, oldBaganator, oldSyndicator =
        C_Container, C_Item, C_TooltipInfo, ITEM_MIN_SKILL, GetContainerItemInfo, NUM_BAG_SLOTS, Baganator, Syndicator
    local oldUse, oldDelete, oldPickup, oldCursor = UseContainerItem, DeleteCursorItem, PickupContainerItem, GetCursorInfo
    local uses, deletes, pickups = 0, 0, 0
    local itemSlots = {
        [1] = {itemID = 101, stackCount = 2, quality = 0, isQuestItem = false, isLocked = false, hasLoot = false},
        [2] = {itemID = 102, stackCount = 1, quality = 0, isQuestItem = true, isLocked = false, hasLoot = true},
    }
    local links = {
        [101] = '|cff9d9d9d|Hitem:101:0:0:0|h[Cheap Widget]|h|r',
        [102] = '|cff9d9d9d|Hitem:102:0:0:0|h[Quest Clam]|h|r',
    }
    C_Container = {
        GetContainerNumSlots = function(bagID) return bagID == 0 and 2 or 0 end,
        GetContainerItemInfo = function(bagID, slotID)
            if bagID ~= 0 then return nil end
            return itemSlots[slotID]
        end,
        GetContainerItemLink = function(bagID, slotID)
            local slot = bagID == 0 and itemSlots[slotID]
            return slot and links[slot.itemID]
        end,
        GetContainerItemQuestInfo = function(bagID, slotID)
            local slot = bagID == 0 and itemSlots[slotID]
            return {isQuestItem = slot and slot.isQuestItem == true or false}
        end,
        UseContainerItem = function() uses = uses + 1 end,
        PickupContainerItem = function() pickups = pickups + 1 end,
    }
    C_Item = {
        GetItemInfo = function(itemID)
            return itemID == 101 and 'Cheap Widget' or 'Quest Clam', links[itemID], 0, 1, 1,
                'Miscellaneous', 'Other', 20, '', 'Interface\\Icons\\INV_Misc_QuestionMark', 15
        end,
        GetItemInfoInstant = function(itemID)
            return itemID, 'Miscellaneous', 'Other', '', 'Interface\\Icons\\INV_Misc_QuestionMark', 15, 0
        end,
        GetItemSpell = function() return nil end,
        IsQuestItem = function(location)
            local slot = itemSlots[location.slotIndex]
            return slot and slot.isQuestItem == true or false
        end,
        IsBound = function() return false end,
    }
    GetContainerItemInfo = nil
    ITEM_MIN_SKILL = 'Requires %s (%d)'
    C_TooltipInfo = {GetBagItem = function(bagID, slotID)
        local slot = bagID == 0 and itemSlots[slotID]
        if slot and slot.requiresSkill then
            return {lines = {{leftText = 'Requires Pick Lock (125)'}}}
        end
        return {lines = {}}
    end}
    NUM_BAG_SLOTS = 0
    Baganator, Syndicator = nil, nil
    UseContainerItem = function() uses = uses + 1 end
    DeleteCursorItem = function() deletes = deletes + 1 end
    PickupContainerItem = function() pickups = pickups + 1 end
    GetCursorInfo = function() return nil end

    test('Bag Tweaks dry run reports candidates without item actions', function()
        settings.enabled, settings.integrationMode, settings.dryRun = true, 'blizzard', true
        settings.openLootablesEnabled, settings.deleteCheapestEnabled = true, true
        settings.deleteOnlyWhenFull = false
        settings.autoSellEnabled, settings.autoSellPoor = true, true

        local opened, count = module:OpenLootables()
        eq(opened, true)
        eq(count, 1, 'only a live hasLoot item is an eligible lootable')
        local checked, candidate = module:DeleteCheapestItem()
        eq(checked, true)
        eq(candidate and candidate.itemID, 101, 'deletion uses the lowest eligible positive vendor value')
        eq(module:StartAutoSell(), true, 'Auto Sell dry run should report candidates')
        eq(uses, 0, 'dry run must never use an item')
        eq(pickups, 0, 'dry run must never pick up an item')
        eq(deletes, 0, 'dry run must never delete an item')
    end)

    test('Bag Tweaks reads Forever quest status and displays the native sell marker', function()
        settings.enabled, settings.integrationMode = true, 'blizzard'
        settings.autoSellEnabled, settings.autoSellPoor = true, true
        settings.autoSellShowIndicators, settings.autoSellIndicatorStyle = true, 'native'
        local savedQuestDetector = C_Item.IsQuestItem
        C_Item.IsQuestItem = nil
        itemSlots[1].isQuestItem = nil
        local shown = api.ShouldShowSellingIndicator(0, 1)
        eq(shown, true, 'separate C_Container quest metadata should allow the quality rule to classify')

        local marker
        local parent = {GetID = function() return 0 end}
        local button = {
            GetID = function() return 1 end,
            GetParent = function() return parent end,
            CreateTexture = function()
                marker = {
                    SetSize = function(self, width, height) self.width, self.height = width, height end,
                    SetPoint = function() end,
                    SetAtlas = function(self, atlas) self.atlas = atlas end,
                    SetTexture = function(self, texture) self.texture = texture end,
                    Show = function(self) self.shown = true end,
                    Hide = function(self) self.shown = false end,
                    IsShown = function(self) return self.shown == true end,
                }
                return marker
            end,
        }
        module:UpdateNativeButton(button)
        eq(marker and marker.atlas, 'bags-junkcoin', 'default marker uses Forever native junk coin atlas')
        eq(marker and marker.shown, true, 'classic button parent bag ID fallback should resolve the item slot')
        settings.autoSellIndicatorStyle = 'prominent'
        module:UpdateNativeButton(button)
        eq(marker and marker.atlas, 'plunderstorm-icon-plunderCoins-big', 'prominent mode uses the native gold coin artwork')
        eq(marker and marker.width, 18, 'prominent marker receives a larger footprint')
        settings.autoSellIndicatorStyle = 'native'
        C_Item.IsQuestItem = savedQuestDetector
        itemSlots[1].isQuestItem = false
    end)

    test('Bag Tweaks manual sell marks bypass automatic quality rules', function()
        settings.integrationMode, settings.autoSellEnabled = 'blizzard', true
        settings.autoSellPoor, settings.autoSellCommon = true, false
        settings.autoSellSoulboundOnly = false
        local oldQuality = itemSlots[1].quality
        itemSlots[1].quality = 1
        local identity = api.ClassifyItem(0, 1).entry.identity
        local savedManual = zTweaksCharDB.bagTweaks and zTweaksCharDB.bagTweaks.manualItems
            and zTweaksCharDB.bagTweaks.manualItems[identity]
        zTweaksCharDB.bagTweaks.manualItems[identity] = nil
        local before = api.ClassifyItem(0, 1)
        eq(before.sellable, false, 'common quality is not selected by the automatic rules')

        api.ToggleManualItem(0, 1)
        local marked = api.ClassifyItem(0, 1)
        eq(marked.sellable, true, 'a manual sell mark bypasses quality selection')
        eq(marked.sellType, 'manual')
        eq(marked.sellReason, 'Manually marked')
        eq(api.ShouldShowSellingIndicator(0, 1), true, 'the manual mark has a selling indicator')

        zTweaksCharDB.bagTweaks.manualItems[identity] = savedManual
        itemSlots[1].quality = oldQuality
    end)

    test('Bag Tweaks excludes skill-required lootables', function()
        settings.integrationMode, settings.dryRun = 'blizzard', true
        itemSlots[1].hasLoot, itemSlots[1].requiresSkill = true, true
        itemSlots[2].hasLoot, itemSlots[2].isQuestItem = false, false
        local eligible, excluded = module:FindOpenLootables(module:GetIntegration())
        eq(#eligible, 0, 'a localized minimum-skill tooltip line prevents opening')
        eq(excluded[1] and excluded[1].reason, 'requires a skill')
        itemSlots[1].requiresSkill = false
        eligible = module:FindOpenLootables(module:GetIntegration())
        eq(#eligible, 1, 'a lootable with no skill requirement remains available')
        itemSlots[1].hasLoot = false
    end)

    test('Bag Tweaks unknown quest status blocks deletion', function()
        settings.enabled, settings.integrationMode, settings.dryRun = true, 'blizzard', true
        settings.deleteOnlyWhenFull = false
        local savedQuestDetector = C_Item.IsQuestItem
        local savedQuestInfo = C_Container.GetContainerItemQuestInfo
        C_Item.IsQuestItem = nil
        C_Container.GetContainerItemQuestInfo = nil
        itemSlots[1].isQuestItem = nil
        local candidate, reason = module:FindCheapestItem(module:GetIntegration())
        eq(candidate, nil, 'unknown quest status must not make an item deletable')
        assert(reason and reason:find('known positive value', 1, true))
        itemSlots[1].isQuestItem = false
        C_Item.IsQuestItem = savedQuestDetector
        C_Container.GetContainerItemQuestInfo = savedQuestInfo
    end)

    test('Bag Tweaks Open Lootables excludes locked and unknown loot state', function()
        settings.integrationMode = 'blizzard'
        itemSlots[1].hasLoot = nil
        itemSlots[2].isLocked = true
        local eligible, excluded = module:FindOpenLootables(module:GetIntegration())
        eq(#eligible, 0)
        eq(#excluded, 2)
        itemSlots[1].hasLoot = false
        itemSlots[2].isLocked = false
    end)

    test('Bag Tweaks class equipment rules preserve usable lower armor and exclude shields', function()
        local oldInstant = C_Item.GetItemInfoInstant
        local oldUnitClass = UnitClass
        local subclassID = 1
        UnitClass = function() return 'Mage', 'MAGE' end
        C_Item.GetItemInfoInstant = function(itemID)
            return itemID, 'Armor', 'Armor', '', 'Interface\\Icons\\INV_Misc_QuestionMark', 4, subclassID
        end
        settings.integrationMode = 'blizzard'
        settings.autoSellPoor = false
        settings.autoSellUnwantedEquipment = true
        local cloth = api.ClassifyItem(0, 1)
        eq(cloth.sellable, false, 'a Mage can use cloth armor')
        subclassID = 2
        local leather = api.ClassifyItem(0, 1)
        eq(leather.sellable, true, 'leather exceeds the Mage armor maximum')
        eq(leather.sellReason, 'Class-inappropriate equipment')
        subclassID = 6
        local shield = api.ClassifyItem(0, 1)
        eq(shield.sellable, false, 'shield subclass data must not be mistaken for armor tier')
        C_Item.GetItemInfoInstant = oldInstant
        UnitClass = oldUnitClass
    end)

    test('Bag Tweaks only registers one versioned plugin subscription and removes it', function()
        local subscribed, subscribeCount, unsubscribeCount = nil, 0, 0
        local plugin = {
            id = 'bag_tweaks_test', label = 'Bag Tweaks Test', apiVersion = api.version,
            isActive = function() return true end,
            getInventory = function()
                return {isLive = true, items = {{bag = 0, slot = 1, itemID = 101}}}
            end,
            getBagFrame = function() return nil end,
            getItemButtonLocation = function() return nil end,
            forEachItemButton = function() end,
            attachUtilityButtons = function() return true end,
            requestItemButtonsRefresh = function() end,
            subscribe = function(callback) subscribed = callback; subscribeCount = subscribeCount + 1 end,
            unsubscribe = function(callback)
                if subscribed == callback then subscribed = nil end
                unsubscribeCount = unsubscribeCount + 1
            end,
            getCategories = function() return {'Keep'} end,
            getCategoryNames = function() return {'Keep'} end,
        }
        local ok = api.RegisterIntegration(plugin)
        eq(ok, true, 'valid versioned integration should register')
        local compatible = api.CheckCompatibility(plugin.apiVersion)
        eq(compatible, true)
        settings.enabled, settings.integrationMode = true, 'plugin:bag_tweaks_test'
        settings.openLootablesEnabled, settings.deleteCheapestEnabled, settings.autoSellEnabled = true, false, false
        module:UpdatePluginSubscription(module:GetIntegration())
        eq(subscribeCount, 1)
        assert(type(subscribed) == 'function')
        local categories = api.GetAvailableCategories()
        eq(categories[1], 'Keep')
        api.SetCategoryProtected('Keep', 'selling', true)
        local classification = api.ClassifyItem(0, 1)
        eq(classification.sellable, false)
        eq(classification.sellReason, 'protected by bag category')
        module:UpdatePluginSubscription({kind = 'blizzard'})
        eq(unsubscribeCount, 1)
        eq(subscribed, nil)
    end)

    test('Bag Tweaks API rule listeners can unsubscribe cleanly', function()
        local count = 0
        local unsubscribe = api.OnRulesChanged(function() count = count + 1 end)
        assert(type(unsubscribe) == 'function')
        module:RequestItemRefresh()
        eq(count, 1)
        unsubscribe()
        module:RequestItemRefresh()
        eq(count, 1, 'unsubscribed compatibility callbacks must stop receiving changes')
    end)

    test('Bag Tweaks explicit Baganator mode recognizes the loaded APIs', function()
        Baganator, Syndicator = {API = {}}, {API = {}}
        settings.integrationMode = 'baganator'
        eq(module:GetIntegration().available, true)
    end)

    test('Bag Tweaks Baganator provider uses current-character Syndicator cache', function()
        Baganator = {API = {}}
        Syndicator = {
            API = {
                GetCurrentCharacter = function() return 'Tester-TestRealm' end,
                GetCharacter = function(name)
                    eq(name, 'Tester-TestRealm')
                    return {bags = {{
                        [1] = {itemID = 101, itemCount = 2, quality = 0, itemLink = links[101]},
                    }}}
                end,
            },
            Constants = {AllBagIndexes = {0}},
        }
        settings.integrationMode = 'baganator'
        local items, live, provider = module:GetInventory(module:GetIntegration())
        eq(live, true)
        eq(items[1].itemID, 101)
        assert(provider:find('Syndicator current%-character cache'))
    end)

    test('Bag Tweaks Generic diagnostics do not scan bags', function()
        settings.integrationMode = 'generic'
        local queries = 0
        local oldGetSlots = C_Container.GetContainerNumSlots
        C_Container.GetContainerNumSlots = function(bagID)
            queries = queries + 1
            return bagID == 0 and 2 or 0
        end
        local diagnostics = module:GetDiagnostics()
        eq(diagnostics.autoSellAvailable, false)
        eq(diagnostics.live, false)
        eq(queries, 0, 'Generic status inspection must not query inventory')
        C_Container.GetContainerNumSlots = oldGetSlots
    end)

    test('Bag Tweaks registers no runtime events when every feature is disabled', function()
        settings.enabled = true
        settings.openLootablesEnabled, settings.deleteCheapestEnabled, settings.autoSellEnabled = false, false, false
        module:UpdateEventSubscriptions()
        eq(next(module.eventFrame.events), nil)
    end)

    for _, key in ipairs(settingKeys) do settings[key] = savedSettings[key] end
    module:UpdatePluginSubscription(module:GetIntegration())
    module:UpdateSyndicatorSubscription()
    C_Container, C_Item, C_TooltipInfo, ITEM_MIN_SKILL, GetContainerItemInfo, NUM_BAG_SLOTS =
        oldContainer, oldItem, oldTooltip, oldSkillFormat, oldBags, oldNumBags
    Baganator, Syndicator = oldBaganator, oldSyndicator
    UseContainerItem, DeleteCursorItem, PickupContainerItem, GetCursorInfo = oldUse, oldDelete, oldPickup, oldCursor
end
