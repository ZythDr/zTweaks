-- Template only. Replace ExampleBags.API calls with the target addon's public API.
local registered

local function TryRegister()
    local zt = _G.ZTweaksBagTweaksAPI
    local bags = _G.ExampleBags and _G.ExampleBags.API
    if registered or not zt or not bags then return end

    local compatible = zt.CheckCompatibility(zt.version)
    if not compatible then return end

    local definition = {
        id = 'examplebags',
        label = 'Example Bags',
        apiVersion = zt.version,

        -- True only while this is the bag interface the player is using.
        isActive = function() return bags:IsOpen() end,

        -- Must describe the logged-in character's carried inventory only.
        -- Required item fields: bag, slot, itemID. Cached metadata is optional.
        getInventory = function()
            return {
                isLive = true,
                items = bags:GetCurrentCharacterCarriedItems(),
            }
        end,

        getBagFrame = function() return bags:GetBagFrame() end,
        getItemButtonLocation = function(button) return bags:GetItemButtonLocation(button) end,
        forEachItemButton = function(callback) bags:ForEachVisibleItemButton(callback) end,
        attachUtilityButtons = function(container)
            return bags:AttachUtilityButtons(container, 'bottom_left')
        end,
        requestItemButtonsRefresh = function() bags:RequestItemButtonsRefresh() end,
        subscribe = function(callback) bags:SubscribeCurrentCharacterBags(callback) end,
        unsubscribe = function(callback) bags:UnsubscribeCurrentCharacterBags(callback) end,

        -- Optional: return an array or set of names for each item.
        getCategories = function(item) return bags:GetItemCategories(item) end,
        getCategoryNames = function() return bags:GetCategoryNames() end,
    }

    local ok, reason = zt.RegisterIntegration(definition)
    if ok then
        registered = true
    elseif reason ~= 'integration id is already registered' then
        geterrorhandler()(('Bag Tweaks Example Adapter: %s'):format(tostring(reason)))
    end
end

local events = CreateFrame('Frame')
events:RegisterEvent('ADDON_LOADED')
events:SetScript('OnEvent', function(_, _, name)
    if name == 'zTweaks' or name == 'ExampleBags' then TryRegister() end
end)
TryRegister()
