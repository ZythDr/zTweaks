local _, ns = ...
local Misc = {}
ns:RegisterModule('miscTweaks', Misc, {
    enabled = true,
    auctionSaleSoundEnabled = false,
    auctionSaleSound = 'random',
    auctionSaleSoundVolume = 1,
    auctionatorAutoscanEnabled = false,
    auctionatorScanInterval = 10,
    auctionatorCountdownDuration = 5,
    auctionatorBackgroundSkip = true,
    auctionatorSkipPostponesNextScan = false,
})

local button, currentForm
local minimized = false
local craftProfitUI
local saleEvents
local SALE_NOTIFICATION_EVENT = 'AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION'
local SALE_SOUNDS = {
    coin1 = {fileID = 567483, soundKit = 891},
    coin2 = {fileID = 567501, soundKit = 866},
}

function Misc:PlayAuctionSaleSound()
    local settings = ns:GetSettings('miscTweaks')
    local sound = SALE_SOUNDS[settings.auctionSaleSound]
    if not sound then
        sound = math.random(2) == 1 and SALE_SOUNDS.coin1 or SALE_SOUNDS.coin2
    end
    local volume = tonumber(settings.auctionSaleSoundVolume) or 1
    volume = math.max(0, math.min(1, volume))
    if volume <= 0 then return false end
    if C_Sound and type(C_Sound.PlaySound) == 'function' and sound.soundKit then
        local ok, played = pcall(C_Sound.PlaySound, sound.soundKit, 'Master', false, false, nil, volume)
        if ok then return played ~= false end
    end
    if type(PlaySoundFile) ~= 'function' then return false end
    local ok, played = pcall(PlaySoundFile, sound.fileID, 'Master')
    return ok and played ~= false
end

function Misc:UpdateAuctionSaleListener()
    local enabled = ns:GetSettings('miscTweaks').auctionSaleSoundEnabled == true
    if enabled and not saleEvents then
        local events = CreateFrame('Frame')
        events:SetScript('OnEvent', function(_, event, notification)
            local auctionNotifications = Enum and Enum.AuctionHouseNotification
            local auctionSold = auctionNotifications and auctionNotifications.AuctionSold
            if event == SALE_NOTIFICATION_EVENT and auctionSold ~= nil and notification == auctionSold then
                Misc:PlayAuctionSaleSound()
            end
        end)
        events:RegisterEvent(SALE_NOTIFICATION_EVENT)
        saleEvents = events
    elseif not enabled and saleEvents then
        saleEvents:UnregisterEvent(SALE_NOTIFICATION_EVENT)
        saleEvents:SetScript('OnEvent', nil)
        saleEvents = nil
    end
    self.saleEventFrame = saleEvents
end

local function ShowTooltip(self)
    GameTooltip:SetOwner(self, 'ANCHOR_TOP')
    GameTooltip:SetText(minimized and 'Show CraftProfit summary' or 'Hide CraftProfit summary')
    GameTooltip:Show()
end

local function SetArrow()
    local atlas = minimized and '128-RedButton-ArrowDown' or '128-RedButton-ArrowUpGlow'
    button:SetNormalAtlas(atlas)
    button:SetPushedAtlas(atlas .. '-Pressed')
    if GameTooltip:IsOwned(button) then ShowTooltip(button) end
end

local function RefreshDetail()
    if currentForm then
        CraftProfit.UI:UpdateDetail(currentForm, currentForm:GetRecipeInfo())
    end
end

local function UpdateToggle(_, form)
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    if not page or page.SchematicForm ~= form then return end
    local craft = page.CreateButton or page.CraftButton
    if not craft or not form.cpPanel then return end
    currentForm = form
    if not button then
        button = CreateFrame('Button', 'zTweaksCraftProfitToggle', page)
        button:SetSize(20, 20)
        button:SetPoint('RIGHT', craft, 'LEFT', -3, 0)
        button:SetScript('OnClick', function()
            minimized = not minimized
            RefreshDetail()
        end)
        button:SetScript('OnEnter', ShowTooltip)
        button:SetScript('OnLeave', GameTooltip_Hide)
    end

    -- Read CraftProfit's decision after it lays out the current recipe.
    local panel = form.cpPanel
    local available = ns:GetSettings('miscTweaks').enabled and panel:IsShown()
    button:SetShown(available)
    if available then
        SetArrow()
        if minimized then
            panel:Hide()
            if panel.cpDock then panel.cpDock:Hide() end
        end
    end
end

local function AttachCraftProfit()
    local ui = CraftProfit and CraftProfit.UI
    if not ui or type(ui.UpdateDetail) ~= 'function' then return false end
    if ui == craftProfitUI then return true end
    hooksecurefunc(ui, 'UpdateDetail', UpdateToggle)
    craftProfitUI = ui
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    if page and page.SchematicForm then UpdateToggle(ui, page.SchematicForm) end
    return true
end

function Misc:OnSettingsChanged(setting)
    if setting and setting:match('^auctionator') then
        if setting == 'auctionatorAutoscanEnabled' or setting == 'auctionatorBackgroundSkip'
            or setting == 'auctionatorSkipPostponesNextScan' then
            ns.AuctionatorAutoscan:Refresh(setting)
        end
        return
    end
    if setting == 'enabled' and not ns:GetSettings('miscTweaks').enabled then minimized = false end
    self:UpdateAuctionSaleListener()
    RefreshDetail()
end

function Misc:Initialize()
    ns.AuctionatorAutoscan:Refresh()
    self:UpdateAuctionSaleListener()
    AttachCraftProfit()
    if not craftProfitUI then
        self.addonWatcher = CreateFrame('Frame')
        self.addonWatcher:RegisterEvent('ADDON_LOADED')
        self.addonWatcher:SetScript('OnEvent', function(_, event, addonName)
            if event == 'ADDON_LOADED' and AttachCraftProfit() then
                self.addonWatcher:UnregisterEvent('ADDON_LOADED')
            end
        end)
    end
    return true
end
