local _, ns = ...
local Costs = {}
ns.WaylaidCosts = Costs

local contexts = setmetatable({}, {__mode = 'k'})
local englishClient = not GetLocale or GetLocale():sub(1, 2) == 'en'
local registered
local searchEvents
local warnedSearchUnavailable

local function Readable(value)
    return (not issecretvalue or not issecretvalue(value))
        and (type(value) ~= 'table' or not issecrettable or not issecrettable(value))
end

local function PlainText(text)
    return text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
        :gsub('|H.-|h(.-)|h', '%1'):gsub('|T.-|t', ''):match('^%s*(.-)%s*$')
end

function Costs:IsStandaloneLoaded()
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return isLoaded and isLoaded('WaylaidCosts')
end

function Costs:GetSource()
    local source = self.settings.priceSource
    if source == 'TSM' or source == 'AUCTIONATOR' then return source end
    return 'AUTO'
end

function Costs:GetSearchModifier()
    local modifier = self.settings.searchModifier
    if modifier == 'ALT' or modifier == 'CTRL' then return modifier end
    return 'SHIFT'
end

function Costs:GetPriceLookup(source)
    local tsmLookup = TSM_API and TSM_API.GetCustomPriceValue
    local auctionatorAPI = Auctionator and Auctionator.API and Auctionator.API.v1
    local auctionatorLookup = auctionatorAPI and auctionatorAPI.GetAuctionPriceByItemID
    if source == 'TSM' then
        if type(tsmLookup) == 'function' then return {{lookup = tsmLookup, argument = 'dbminbuyout'}} end
    elseif source == 'AUCTIONATOR' then
        if type(auctionatorLookup) == 'function' then return {{lookup = auctionatorLookup, argument = ns.name}} end
    else
        local lookups = {}
        if type(tsmLookup) == 'function' then lookups[#lookups + 1] = {lookup = tsmLookup, argument = 'dbminbuyout'} end
        if type(auctionatorLookup) == 'function' then lookups[#lookups + 1] = {lookup = auctionatorLookup, argument = ns.name} end
        return lookups
    end
end

local function CreatePriceContext()
    local lookups = Costs:GetPriceLookup(Costs:GetSource())
    if lookups and #lookups > 0 then
        return {lookups = lookups, prices = {}}
    end
end

local function BeginTooltip(tooltip, data)
    contexts[tooltip] = nil
    if not Costs.settings.enabled or Costs:IsStandaloneLoaded() then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    if not Readable(data) or type(data) ~= 'table' or not Readable(data.id) then return end

    local id = data.id
    local knownCrate = type(id) == 'number'
        and ((id >= 248682 and id <= 248699) or (id >= 248702 and id <= 248712))
    if not knownCrate then
        if not englishClient or not Readable(data.lines) or type(data.lines) ~= 'table' then return end
        local first = data.lines[1]
        if not Readable(first) or type(first) ~= 'table' then return end
        local title = first.leftText
        if not Readable(title) or type(title) ~= 'string' or not PlainText(title):match('^Waylaid Crate:') then return end
    end

    contexts[tooltip] = CreatePriceContext()
end

local function FindMaterial(name, text)
    local linkedID = tonumber(text:match('|Hitem:(%d+)'))
    if linkedID then return linkedID end
    if englishClient then
        local known = ns.waylaidMaterials[name]
        if known ~= nil then return known or nil end
    end
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not getInfo then return end
    local ok, actualName, link = pcall(getInfo, name)
    if ok and Readable(actualName) and actualName == name and Readable(link) and type(link) == 'string' then
        return tonumber(link:match('item:(%d+)'))
    end
end

local function FormatCost(copper, highlight)
    local parts = {}
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local coins = copper % 100
    local function Add(amount, icon)
        local value = tostring(amount)
        if highlight then value = '|cff80d080' .. value .. '|r' end
        parts[#parts + 1] = value .. '|TInterface\\MoneyFrame\\UI-' .. icon .. 'Icon:0|t'
    end
    if gold > 0 then Add(gold, 'Gold') end
    if silver > 0 or gold > 0 then Add(silver, 'Silver') end
    Add(coins, 'Copper')
    return table.concat(parts, ' ')
end

local function BundleCost(context, text, quantity, name)
    if quantity < 1 or quantity > 1000000 or name:find('/', 1, true) then return end
    local itemID = FindMaterial(name:gsub('^%[(.*)%]$', '%1'), text)
    if not itemID then return end

    local price = context.prices[itemID]
    if price == nil then
        for _, source in ipairs(context.lookups) do
            local item = source.argument == 'dbminbuyout' and ('i:' .. itemID) or itemID
            local ok, unitPrice = pcall(source.lookup, source.argument, item)
            if ok and Readable(unitPrice) and type(unitPrice) == 'number' and unitPrice > 0 and unitPrice < math.huge then
                price = unitPrice
                break
            end
        end
        if price == nil then price = false end
        context.prices[itemID] = price
    end
    if not price then return end
    local total = quantity * price
    if total < 0.5 or total > 9007199254740991 then return end
    return math.floor(total + 0.5)
end

local function AddBundleCosts(tooltip, line)
    local context = contexts[tooltip]
    if not context or not Readable(line) or type(line) ~= 'table' then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    local left, right = line.leftText, line.rightText
    if not Readable(left) or type(left) ~= 'string' or not Readable(right) or (right and right ~= '') then return end
    if not left:find('%-%s*%d') then return end

    -- A tooltip may contain the Use header and every requirement in one line.
    local rows, foundPrice, cheapestCost = {}, false, nil
    for text in (left .. '\n'):gmatch('(.-)\n') do
        local quantity, name = PlainText(text):match('^%-%s*(%d+)%s+(.+)$')
        local cost = quantity and BundleCost(context, text, tonumber(quantity), name)
        rows[#rows + 1] = {text = text, cost = cost, isMaterial = quantity ~= nil}
        foundPrice = foundPrice or cost ~= nil
        if cost and (not cheapestCost or cost < cheapestCost) then cheapestCost = cost end
    end
    if not foundPrice then return end

    local r, g, b = 1, 1, 1
    local color = line.leftColor
    if Readable(color) and color and color.GetRGB then r, g, b = color:GetRGB() end
    local wrap = Readable(line.wrapText) and line.wrapText == true
    for _, row in ipairs(rows) do
        if row.cost then
            tooltip:AddDoubleLine(row.text, FormatCost(row.cost, row.cost == cheapestCost), 1, 1, 1, 1, 1, 1)
            local tooltipName = tooltip.GetName and tooltip:GetName()
            local rightText = tooltipName and _G[tooltipName .. 'TextRight' .. tooltip:NumLines()]
            if rightText then
                rightText:SetJustifyH('RIGHT')
                rightText:SetWidth(140)
                context.priceRows = context.priceRows or {}
                context.priceRows[#context.priceRows + 1] = rightText
            end
        elseif row.isMaterial then
            tooltip:AddLine(row.text, 1, 1, 1, wrap)
        else
            tooltip:AddLine(row.text, r, g, b, wrap)
        end
    end
    return true
end

local function FinishTooltip(tooltip)
    local context = contexts[tooltip]
    local tooltipCenterY
    if tooltip.GetCenter then
        local _, centerY = tooltip:GetCenter()
        tooltipCenterY = centerY
    end
    if context and context.priceRows and tooltipCenterY and not (tooltip.IsForbidden and tooltip:IsForbidden()) then
        for _, rightText in ipairs(context.priceRows) do
            local textCenterY
            if rightText.GetCenter then
                local _, centerY = rightText:GetCenter()
                textCenterY = centerY
            end
            if textCenterY then
                local yOffset = textCenterY - tooltipCenterY
                rightText:ClearAllPoints()
                rightText:SetPoint('RIGHT', tooltip, 'RIGHT', -6, yOffset)
            end
        end
    end
    contexts[tooltip] = nil
end

local function IsAuctionHouseOpen()
    return (AuctionHouseFrame and AuctionHouseFrame.IsShown and AuctionHouseFrame:IsShown())
        or (AuctionFrame and AuctionFrame.IsShown and AuctionFrame:IsShown())
end

local function ExactModifierDown(modifier)
    local alt = IsAltKeyDown and IsAltKeyDown() or false
    local shift = IsShiftKeyDown and IsShiftKeyDown() or false
    local ctrl = IsControlKeyDown and IsControlKeyDown() or false
    if modifier == 'ALT' then return alt and not shift and not ctrl end
    if modifier == 'CTRL' then return ctrl and not alt and not shift end
    return shift and not alt and not ctrl
end

local function GetClickedItem(button)
    if not button then return end
    local bgr = button.BGR
    local itemID = bgr and Readable(bgr.itemID) and tonumber(bgr.itemID)
    local itemLink = bgr and Readable(bgr.itemLink) and bgr.itemLink
    local bag, slot
    if type(button.GetID) == 'function' then
        local ok, value = pcall(button.GetID, button)
        if ok and Readable(value) then slot = value end
    end
    if type(button.GetBagID) == 'function' then
        local ok, value = pcall(button.GetBagID, button)
        if ok and Readable(value) then bag = value end
    end
    if not bag and button.GetParent then
        local ok, parent = pcall(button.GetParent, button)
        if ok and parent and parent.GetID then
            local parentOK, value = pcall(parent.GetID, parent)
            if parentOK and Readable(value) then bag = value end
        end
    end
    if not itemID and bag ~= nil and slot ~= nil then
        local getID = C_Container and C_Container.GetContainerItemID or GetContainerItemID
        if getID then
            local ok, value = pcall(getID, bag, slot)
            if ok and Readable(value) then itemID = tonumber(value) end
        end
    end
    if not itemLink and bag ~= nil and slot ~= nil then
        local getInfo = C_Container and C_Container.GetContainerItemInfo or GetContainerItemInfo
        if getInfo then
            local ok, info = pcall(getInfo, bag, slot)
            if ok and Readable(info) and type(info) == 'table' and Readable(info.hyperlink) then
                itemLink = info.hyperlink
            end
        end
    end
    if not itemID and itemLink then itemID = tonumber(itemLink:match('item:(%d+)')) end
    if not itemID then return end
    return itemID, itemLink, bag, slot
end

local function GetItemTitle(itemID, itemLink, bag, slot)
    local name
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if getInfo then
        local ok, value = pcall(getInfo, itemLink or itemID)
        if ok and Readable(value) and type(value) == 'string' then name = value end
    end
    local data
    if C_TooltipInfo then
        local function ReadTooltip(getter, ...)
            if not getter then return end
            local ok, value = pcall(getter, ...)
            if ok and Readable(value) and type(value) == 'table'
                and Readable(value.lines) and type(value.lines) == 'table' and value.lines[1] then
                return value
            end
        end
        data = (bag ~= nil and slot ~= nil and ReadTooltip(C_TooltipInfo.GetBagItem, bag, slot))
            or (itemLink and ReadTooltip(C_TooltipInfo.GetHyperlink, itemLink))
            or ReadTooltip(C_TooltipInfo.GetItemByID, itemID)
    end
    if (not name or name == '') and data then
        local first = data.lines[1]
        if Readable(first) and type(first) == 'table' and Readable(first.leftText) and type(first.leftText) == 'string' then
            name = PlainText(first.leftText)
        end
    end
    return name, data
end

local function IsWaylaidCrate(itemID, itemName)
    local known = type(itemID) == 'number'
        and ((itemID >= 248682 and itemID <= 248699) or (itemID >= 248702 and itemID <= 248712))
    if known then return true end
    return englishClient and type(itemName) == 'string'
        and PlainText(itemName):match('^Waylaid Crate:') ~= nil
end

local function GetSearchTerms(itemName, tooltipData, isCrate, cheapestOnly)
    local terms, seen = {}, {}
    local function Add(term, quantity)
        term = term and PlainText(term)
        if not term or term == '' or seen[term] then return end
        seen[term] = true
        terms[#terms + 1] = {searchString = term, isExact = true, quantity = quantity}
    end

    if isCrate then
        if not tooltipData or not Readable(tooltipData.lines) or type(tooltipData.lines) ~= 'table' then return terms end
        local context = cheapestOnly and CreatePriceContext()
        local cheapestCost, cheapestMaterial, cheapestQuantity
        for _, line in ipairs(tooltipData.lines) do
            if Readable(line) and type(line) == 'table' and Readable(line.leftText) and type(line.leftText) == 'string' then
                for row in (line.leftText .. '\n'):gmatch('(.-)\r?\n') do
                    local quantity, material = PlainText(row):match('^%-%s*(%d+)%s+(.+)$')
                    if material then
                        quantity = tonumber(quantity)
                        if cheapestOnly then
                            local cost = context and BundleCost(context, row, quantity, material)
                            if cost and (not cheapestCost or cost < cheapestCost) then
                                cheapestCost, cheapestMaterial, cheapestQuantity = cost, material, quantity
                            end
                        else
                            Add(material:gsub('^%[(.*)%]$', '%1'), quantity)
                        end
                    end
                end
            end
        end
        if cheapestMaterial then Add(cheapestMaterial:gsub('^%[(.*)%]$', '%1'), cheapestQuantity) end
        return terms
    end

    if not englishClient or type(itemName) ~= 'string' then return terms end
    local writItem = PlainText(itemName):match("^[Cc]raftsman's Writ:%s*(.+)$")
        or PlainText(itemName):match('^[Cc]raftsman’s Writ:%s*(.+)$')
    if writItem then Add(writItem:gsub('^%[(.*)%]$', '%1')) end
    return terms
end

local function NotifySearchUnavailable()
    if warnedSearchUnavailable then return end
    warnedSearchUnavailable = true
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage('|cff33ff99zTweaks:|r Install or enable Auctionator to search multiple materials from Waylaid Crates and Craftsman’s Writs. TSM’s semicolon search is only available through its private UI.')
    end
end

function Costs:HandleBagClick(button, mouseButton)
    if not self.settings or not self.settings.enabled then return end
    if mouseButton ~= 'RightButton' or not ExactModifierDown(self:GetSearchModifier()) or not IsAuctionHouseOpen() then return end

    local itemID, itemLink, bag, slot = GetClickedItem(button)
    if not itemID then return end
    local itemName, tooltipData = GetItemTitle(itemID, itemLink, bag, slot)
    local isCrate = IsWaylaidCrate(itemID, itemName)
    if not isCrate
        and not (englishClient and type(itemName) == 'string'
            and (PlainText(itemName):match("^[Cc]raftsman's Writ:") or PlainText(itemName):match('^[Cc]raftsman’s Writ:'))) then
        return
    end

    local cheapestOnly = isCrate and self.settings.searchCheapestOnly
    local terms = GetSearchTerms(itemName, tooltipData, isCrate, cheapestOnly)
    if #terms == 0 then
        if DEFAULT_CHAT_FRAME then
            local message = cheapestOnly and 'No priced material bundle found for this crate.'
                or 'Could not read the material list for this crate.'
            DEFAULT_CHAT_FRAME:AddMessage('|cff33ff99zTweaks:|r ' .. message)
        end
        return
    end
    local auctionatorAPI = Auctionator and Auctionator.API and Auctionator.API.v1
    local multiSearch = auctionatorAPI and auctionatorAPI.MultiSearchAdvanced
    if type(multiSearch) ~= 'function' then
        multiSearch = auctionatorAPI and (auctionatorAPI.MultiSearchExact or auctionatorAPI.MultiSearch)
        if type(multiSearch) ~= 'function' then
            NotifySearchUnavailable()
            return
        end
        local names = {}
        for index, term in ipairs(terms) do
            names[index] = term.searchString
        end
        terms = names
    end
    local ok, err = pcall(multiSearch, 'zTweaks', terms)
    if not ok then
        if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
            DEFAULT_CHAT_FRAME:AddMessage('|cff33ff99zTweaks:|r Could not start the Auctionator material search: ' .. tostring(err))
        end
    end
end

local function GetBagButtonUnderMouse()
    local frame
    if GetMouseFoci then
        local foci = GetMouseFoci()
        frame = foci and foci[1]
    elseif GetMouseFocus then
        frame = GetMouseFocus()
    end
    while frame and frame ~= UIParent do
        if not Readable(frame) or (frame.IsForbidden and frame:IsForbidden()) then return end
        local name = frame.GetName and frame:GetName()
        if frame.GetID and (frame.GetBagID or (Readable(name) and name and
            (name:match('^ContainerFrame%d+Item%d+$') or name:match('^BGRLiveItemButton%d+$')))) then
            return frame
        end
        frame = frame.GetParent and frame:GetParent()
    end
end

local function HandleSearchEvent(frame, event, mouseButton)
    if event == 'AUCTION_HOUSE_SHOW' then
        frame:RegisterEvent('GLOBAL_MOUSE_UP')
    elseif event == 'AUCTION_HOUSE_CLOSED' then
        frame:UnregisterEvent('GLOBAL_MOUSE_UP')
    elseif mouseButton == 'RightButton' and ExactModifierDown(Costs:GetSearchModifier()) then
        local button = GetBagButtonUnderMouse()
        if button then Costs:HandleBagClick(button, mouseButton) end
    end
end

function Costs:OnSettingsChanged()
    if not self.settings.enabled then
        if searchEvents then searchEvents:UnregisterAllEvents() end
        return
    end
    if not searchEvents then
        searchEvents = CreateFrame('Frame')
        searchEvents:SetScript('OnEvent', HandleSearchEvent)
    end
    searchEvents:RegisterEvent('AUCTION_HOUSE_SHOW')
    searchEvents:RegisterEvent('AUCTION_HOUSE_CLOSED')
    if IsAuctionHouseOpen() then searchEvents:RegisterEvent('GLOBAL_MOUSE_UP') end
    if not registered then
        local processor = TooltipDataProcessor
        local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
        if not (processor and processor.AddTooltipPreCall and processor.AddLinePreCall
            and processor.AddTooltipPostCall and processor.AllTypes ~= nil and itemType) then return end
        processor.AddTooltipPreCall(itemType, BeginTooltip)
        processor.AddLinePreCall(processor.AllTypes, AddBundleCosts)
        processor.AddTooltipPostCall(itemType, FinishTooltip)
        registered = true
    end
end

function Costs:Initialize()
    self.settings = ns:GetSettings('waylaidCosts')
    self:OnSettingsChanged()
    return true
end

ns:RegisterModule('waylaidCosts', Costs, {
    enabled = true,
    priceSource = 'AUTO',
    searchModifier = 'SHIFT',
    searchCheapestOnly = false,
})
