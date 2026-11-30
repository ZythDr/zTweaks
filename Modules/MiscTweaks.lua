local _, ns = ...
local Misc = {}
ns:RegisterModule('miscTweaks', Misc, {enabled = true})

local button, currentForm
local minimized = false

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

function Misc:OnSettingsChanged()
    if not ns:GetSettings('miscTweaks').enabled then minimized = false end
    RefreshDetail()
end

function Misc:Initialize()
    local ui = CraftProfit and CraftProfit.UI
    if not ui or type(ui.UpdateDetail) ~= 'function' then return false end
    hooksecurefunc(ui, 'UpdateDetail', UpdateToggle)
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    if page and page.SchematicForm then UpdateToggle(ui, page.SchematicForm) end
    return true
end
