-- Small WoW boundary double; no EllesmereUI or third-party libraries are provided.
local root = arg[1] or '.'
local frames, hooks, timers = {}, {}, {}
local methods = {}
local radialTextureAPIAvailable, radialTextureCreationFails = false, false
local nativeStatusBarRadialAvailable = true
local function frame(name, parent)
    local f = setmetatable({name=name,parent=parent,children={},scripts={},events={},shown=true,width=288,height=280,points={}}, {__index=methods})
    frames[#frames+1]=f
    if parent and parent.children then parent.children[#parent.children+1]=f end
    if name then _G[name]=f end
    return f
end
function methods:GetName() return self.name end
function methods:GetParent() return self.parent end
function methods:IsProtected() return self.protected==true end
function methods:SetParent(parent) self.parent=parent;if parent and parent.children then parent.children[#parent.children+1]=self end end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:HookScript(k,v)
    if self.objectType=='Texture' then error("Cannot assign script handler for '"..string.lower(k).."' (script type not supported by this object)") end
    local old=self.scripts[k]; self.scripts[k]=function(...) if old then old(...) end; v(...) end
end
function methods:GetScript(k) return self.scripts[k] end
function methods:RegisterEvent(e) self.events[e]=true end
function methods:UnregisterEvent(e) self.events[e]=nil end
function methods:UnregisterAllEvents() self.events={} end
function methods:Show() local changed=not self.shown;self.shown=true;if changed and self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide() local changed=self.shown;self.shown=false;if changed and self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:IsShown() return self.shown end
methods.IsVisible=methods.IsShown
function methods:SetShown(v) self.shown=not not v end
function methods:SetSize(w,h) local changed=self.width~=w or self.height~=h;self.width=w;self.height=h;if changed and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self,w,h) end end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetEffectiveScale() return self.effectiveScale or 1 end
function methods:SetPoint(...) self.points[#self.points+1]={...} end
function methods:GetNumPoints() return #self.points end
function methods:GetPoint(i) local p=self.points[i or 1];if p then return table.unpack(p) end end
function methods:ClearAllPoints() self.points={} end
function methods:SetAllPoints(f) self.allPoints=f end
function methods:SetID(id) self.id=id end
function methods:GetID() return self.id end
function methods:SetText(t) self.text=t; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end end
function methods:SetTextInsets(...) self.insets={...} end
function methods:GetText() return self.text end
function methods:SetScale(v) self.scale=v end
function methods:GetFrameLevel() if self.objectType=='Texture' then return nil end;return self.frameLevel or 1 end
function methods:SetFrameLevel(v) self.frameLevel=v end
function methods:SetFrameStrata(v) self.frameStrata=v end
function methods:GetFrameStrata() return self.frameStrata or 'MEDIUM' end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:IsEnabled() return self.enabled~=false end
function methods:SetEnabled(v)
    local changed=self.enabled~=v;self.enabled=v
    if changed and self.scripts[v and 'OnEnable' or 'OnDisable'] then self.scripts[v and 'OnEnable' or 'OnDisable'](self) end
end
function methods:Enable() self:SetEnabled(true) end
function methods:Disable() self:SetEnabled(false) end
function methods:SetVerticalScroll(v) self.scroll=v end
function methods:GetVerticalScroll() return self.scroll or 0 end
function methods:SetScrollChild(f) self.child=f end
function methods:UpdateScrollChildRect() end
function methods:SetValue(v) self.value=v;if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v,false) end end
function methods:GetValue() return self.value end
function methods:SetMinMaxValues(minimum,maximum) self.minimum=minimum;self.maximum=maximum end
function methods:GetMinMaxValues() return self.minimum,self.maximum end
function methods:SetValueStep(step) self.valueStep=step end
function methods:GetValueStep() return self.valueStep end
function methods:SetObeyStepOnDrag(v) self.obeyStep=v end
function methods:CreateTexture(name,layer,template)
    if template=='RadialProgressBar' and radialTextureCreationFails then error('radial texture template unavailable') end
    local texture=frame(name,self)
    texture.textureTemplate=template
    if template=='RadialProgressBar' and radialTextureAPIAvailable then
        function texture:SetRadialProgressBarPercent(value) self.radialPercent=value end
        function texture:SetRadialProgressBarStartOffset(value) self.radialStart=value end
        function texture:SetRadialProgressBarEndOffset(value) self.radialEnd=value end
        function texture:SetRadialProgressBarReverse(value) self.radialReverse=value end
        function texture:SetRadialProgressBarFeather(value) self.radialFeather=value end
    end
    return texture
end
function methods:SetRotation(value) if self.isButton then error('SetRotation is not available on Button objects') end;self.rotation=value end
function methods:CreateFontString(name) return frame(name,self) end
function methods:GetObjectType() return self.objectType or (self.isButton and 'Button' or 'Frame') end
function methods:IsObjectType(kind) return kind=='Frame' and (self.objectType==nil or self.objectType=='Frame') or kind==(self.objectType or 'Frame') end
function methods:GetChildren() return table.unpack(self.children) end
function methods:GetCenter() return self.centerX or 930,self.centerY or 520 end
function methods:SetAlpha(v) self.alpha=v;self.alphaWrites=(self.alphaWrites or 0)+1 end
function methods:GetAlpha() return self.alpha or 1 end
function methods:SetMovable(v) self.movable=v end
function methods:StartMoving() self.moving=true end
function methods:StopMovingOrSizing() self.moving=false end
function methods:SetClampedToScreen(v) self.clamped=v end
function methods:SetColorTexture(...) self.color={...} end
function methods:SetGradient(...) self.gradient={...} end
function methods:SetBlendMode(value) self.blendMode=value end
function methods:SetStatusBarTexture(v) self.statusBarTexture=v;if self.statusBarTextureObject then self.statusBarTextureObject:SetTexture(v) end end
function methods:SetRenderMode(v) self.renderMode=v end
function methods:GetRenderMode() return self.renderMode end
function methods:SetStatusBarColor(...) self.statusBarColor={...} end
function methods:GetStatusBarColor() return table.unpack(self.statusBarColor or {1,1,1,1}) end
function methods:SetAnimatedTextureColors(...) self.animatedTextureColors={...} end
function methods:GetStatusBarTexture()
    if not self.statusBarTextureObject then self.statusBarTextureObject=frame(nil,self);self.statusBarTextureObject.objectType='Texture' end
    if self.statusBarTexture then self.statusBarTextureObject:SetTexture(self.statusBarTexture) end
    if nativeStatusBarRadialAvailable then
        self.statusBarTextureObject.SetRadialProgressBarPercent=function(texture,value) texture.radialPercent=value end
        self.statusBarTextureObject.SetRadialProgressBarStartOffset=function(texture,value) texture.radialStart=value end
        self.statusBarTextureObject.SetRadialProgressBarEndOffset=function(texture,value) texture.radialEnd=value end
        self.statusBarTextureObject.SetRadialProgressBarReverse=function(texture,value) texture.radialReverse=value end
        self.statusBarTextureObject.SetRadialProgressBarFeather=function(texture,value) texture.radialFeather=value end
    end
    return self.statusBarTextureObject
end
function methods:GetTexture() return self.texture end
function methods:GetAtlas() return self.atlas end
function methods:GetTexCoord() return table.unpack(self.texCoord or {}) end
function methods:GetVertexColor() return table.unpack(self.vertexColor or {}) end
function methods:GetFont() return self.font or 'Fonts\\FRIZQT__.TTF',self.fontSize or 12,self.fontFlags end
function methods:SetFont(font,size,flags) self.font=font;self.fontSize=size;self.fontFlags=flags end
function methods:SetMinMaxValues(minimum,maximum) self.minimum=minimum;self.maximum=maximum end
function methods:GetMinMaxValues() return self.minimum,self.maximum end
function methods:SetValue(v) self.value=v;if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v,false) end end
function methods:GetValue() return self.value end
function methods:SetTexture(v) self.texture=v end
function methods:SetVertexColor(...) self.vertexColor={...} end
function methods:SetAtlas(v) self.atlas=v end
function methods:SetTextureSliceMargins(...) self.sliceMargins={...} end
function methods:SetTextureSliceMode(v) self.sliceMode=v end
function methods:SetTexCoord(...) self.texCoord={...} end
function methods:SetTextColor(...) self.textColor={...} end
function methods:EnableMouse(v) self.mouseEnabled=v end
function methods:RegisterForClicks(...) self.clicks={...} end
function methods:SetHitRectInsets(...) self.hitRectInsets={...} end
function methods:SetNormalTexture(v) self.normalTexture=frame(nil,self);self.normalTexture.texture=v end
function methods:SetPushedTexture(v) self.pushedTexture=frame(nil,self);self.pushedTexture.texture=v end
function methods:SetHighlightTexture(v) self.highlightTexture=frame(nil,self);self.highlightTexture.texture=v end
function methods:GetNormalTexture() return self.normalTexture end
function methods:GetPushedTexture() return self.pushedTexture end
function methods:GetHighlightTexture() return self.highlightTexture end
function methods:SetupMenu(fn) self.menuGenerator=fn end
function methods:OverrideText(text) self.text=text end
function methods:CloseMenu() self.menuClosed=true end
function methods:GetElementData() return self.elementData end
function methods:SetLabelFontColors(color) self.labelFontColor=color end
function methods:IsMouseOver() return self.mouseOver==true end
for _,m in ipairs({'SetFontObject','SetAutoFocus','SetCursorPosition','SetMaxLines','SetWordWrap','SetJustifyH','SetDesaturated','EnableMouseWheel'}) do methods[m]=function() end end
function methods:RegisterForDrag(...) self.dragButtons={...} end
function CreateColor(r,g,b,a) return {r=r,g=g,b=b,a=a} end
Enum={StatusBarRenderMode={Linear=0,Radial=1}}
function CreateFrame(kind,name,parent,template)
    local f=frame(name,parent)
    f.isButton=kind=='Button'
    if kind=='DropdownButton' then f.Text=frame(nil,f) end
    if template=='UIPanelScrollFrameTemplate' then
        local bar=frame(name..'ScrollBar',f);bar:SetWidth(16)
        -- UIPanelScrollFrameTemplate anchors its 16 px scrollbar just outside
        -- the scroll frame's right edge. Styling should retain these points.
        bar:SetPoint('TOPLEFT',f,'TOPRIGHT',6,-16)
        bar:SetPoint('BOTTOMLEFT',f,'BOTTOMRIGHT',6,16)
        bar.Back=frame(name..'ScrollUpButton',bar);bar.Back:SetNormalTexture('native-up')
        bar.Back:SetScript('OnClick',function() bar.backClicked=true end)
        bar.Forward=frame(name..'ScrollDownButton',bar);bar.Forward:SetNormalTexture('native-down')
        bar.Forward:SetScript('OnClick',function() bar.forwardClicked=true end)
        bar.Track=frame(name..'ScrollTrack',bar)
        bar.Track:SetHeight(180)
        bar.Track.Thumb=bar.Track:CreateTexture(name..'ScrollThumb','ARTWORK');bar.Track.Thumb.objectType='Texture';bar.Track.Thumb:SetSize(16,16)
        f.ScrollBar=bar
    end
    if template=='MerchantItemTemplate' then
        f.Name=frame(name..'Name',f);f.Name:SetSize(100,16);f.Name:SetFont('Fonts\\FRIZQT__.TTF',12);f.SlotTexture=frame(name..'SlotTexture',f)
        f.ItemButton=frame(name..'ItemButton',f);f.ItemButton:SetSize(32,32);f.ItemButton.IconQuestTexture=frame(nil,f.ItemButton);f.ItemButton.Icon=frame(nil,f.ItemButton);f.ItemButton.Count=frame(nil,f.ItemButton);f.ItemButton.Stock=frame(nil,f.ItemButton)
        frame(name..'NameFrame',f);frame(name..'MoneyFrame',f)
        for _,coin in ipairs({'Gold','Silver','Copper'}) do
            local buttonName=name..'MoneyFrame'..coin..'Button'
            local button=frame(buttonName,f);button.Text=frame(buttonName..'Text',button);button.Text:SetFont('Fonts\\FRIZQT__.TTF',12)
            button:SetNormalTexture('coin-'..coin);button.normalTexture:SetSize(12,12)
            _G[buttonName..'Text']=button.Text
        end
        local alt=frame(name..'AltCurrencyFrame',f)
        for i=1,3 do
            local tokenName=alt:GetName()..'Item'..i
            local token=frame(tokenName,alt);token:SetWidth(22)
            token.Text=frame(tokenName..'Text',token);token.Text:SetFont('Fonts\\FRIZQT__.TTF',12)
            token.Texture=frame(tokenName..'Texture',token);token.Texture:SetSize(13,13)
            _G[tokenName..'Text']=token.Text;_G[tokenName..'Texture']=token.Texture
        end
    end
    if template=='InterfaceOptionsCheckButtonTemplate' then f.Text=frame(nil,f) end
    if template=='InputBoxTemplate' then f:SetSize(140,20) end
    return f
end
function hooksecurefunc(target,method,fn)
    if type(target)=='table' then
        local original=target[method]
        target[method]=function(...)
            if original then original(...) end
            return fn(...)
        end
    else
        fn=method
        hooks[target]=hooks[target] or {};table.insert(hooks[target],fn)
    end
end
local function runHooks(name) for _,fn in ipairs(hooks[name] or {}) do fn() end end
local instantItemIcons={}
C_Item={GetItemInfoInstant=function(link) local id=tonumber(tostring(link):match('item:(%d+)')) or tonumber(link);return id,'','','',instantItemIcons[id],id==40 and 9 or 4,id==40 and 1 or 3 end,GetItemSubClassInfo=function() return 'Alchemy' end}
C_TooltipInfo={GetHyperlink=function(link) _G.scanCount=(_G.scanCount or 0)+1;return {lines={{leftText=_G.tooltipText or 'Classes: Warrior'}}} end}
ITEM_CLASSES_ALLOWED='Classes: %s';UNIT_CLASS_NAMES_MALE={};LOCALIZED_CLASS_NAMES_MALE={WARRIOR='Warrior',DRUID='Druid'}
local knownProfessions={}
local playerClass='DRUID'
function UnitClass() return playerClass, playerClass end
function GetProfessions() return knownProfessions[1] end
function GetProfessionInfo(id) return knownProfessions[id] end
C_Timer={After=function(_,fn) timers[#timers+1]=fn end}
local function flush() local q=timers;timers={};for _,fn in ipairs(q) do fn() end end
UIParent=frame('UIParent');UIParent:SetSize(1920,1080)
Minimap=frame('Minimap',UIParent);Minimap:SetSize(150,150)
PlayerFrame=frame('PlayerFrame',UIParent);PlayerFrame:SetSize(120,80)
PlayerFrame.PlayerFrameContainer=frame('PlayerFrameContainer',PlayerFrame)
PlayerFrame.PlayerFrameContainer.PlayerPortrait=frame('PlayerPortrait',PlayerFrame.PlayerFrameContainer)
PlayerFrame.PlayerFrameContainer.PlayerPortrait.objectType='Texture'
PlayerFrame.PlayerFrameContainer.PlayerPortrait:SetSize(60,60)
AddonCompartmentFrame=CreateFrame('Frame','AddonCompartmentFrame',UIParent)
AddonCompartmentFrame.registeredAddons={}
AddonCompartmentFrame.RegisterAddon=function(self,data) self.registeredAddons[#self.registeredAddons+1]=data end
AddonCompartmentFrame.UpdateDisplay=function(self) self.displayUpdates=(self.displayUpdates or 0)+1 end
FramerateFrame=frame('FramerateFrame',UIParent);FramerateFrame:SetSize(120,20);FramerateFrame:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',-30,40);FramerateFrame:Hide()
MainStatusTrackingBarContainer=frame('MainStatusTrackingBarContainer',UIParent);MainStatusTrackingBarContainer:SetSize(571,16)
SecondaryStatusTrackingBarContainer=frame('SecondaryStatusTrackingBarContainer',UIParent);SecondaryStatusTrackingBarContainer:SetSize(571,16)
local function statusBar(name)
    local bar=frame(name,UIParent);bar.OverlayFrame=frame(name..'OverlayFrame',bar);bar.OverlayFrame.Text=frame(name..'Text',bar.OverlayFrame)
    bar.StatusBar=frame(name..'Progress',bar);bar.StatusBar:SetSize(571,8)
    bar.StatusBar.Background=frame(name..'Background',bar.StatusBar)
    bar.StatusBar.Background:SetTexture('native-status-background')
    bar.StatusBar:GetStatusBarTexture():SetTexture('native-status-fill')
    bar.OverlayFrame.Text:SetFont('native-font',12,'OUTLINE')
    bar:SetSize(571,16)
    bar.textLocked=false
    function bar:SetTextLocked(locked) self.textLocked=locked;self:UpdateTextVisibility() end
    function bar:ShowText() self:SetTextLocked(true) end
    function bar:HideText() self:SetTextLocked(false) end
    function bar:UpdateTextVisibility() self.OverlayFrame.Text:SetShown(self.textLocked==true) end
    function bar:UpdateAll() self.OverlayFrame.Text:SetText(self.nativeText or '') end
    return bar
end
MainMenuExpBar=statusBar('MainMenuExpBar');MainMenuExpBar:SetParent(MainStatusTrackingBarContainer)
ReputationWatchBar=statusBar('ReputationWatchBar');ReputationWatchBar:SetParent(SecondaryStatusTrackingBarContainer)
MainMenuExpBar.StatusBar:SetStatusBarColor(0,0.39,0.88,1)
MainMenuExpBar.StatusBar:SetMinMaxValues(0,2000);MainMenuExpBar.StatusBar:SetValue(1500)
MainMenuExpBar.StatusBar:GetStatusBarTexture():SetAlpha(.35)
MainStatusTrackingBarContainer.BarFrameTexture=frame('MainStatusTrackingBarFrameTexture',MainStatusTrackingBarContainer)
MainStatusTrackingBarContainer.BarFrameTexture:SetTexture('native-status-border')
StatusTrackingBarManager=frame('StatusTrackingBarManager',UIParent)
function StatusTrackingBarManager:UpdateBarsShown()
    MainStatusTrackingBarContainer:SetAlpha(1)
    SecondaryStatusTrackingBarContainer:SetAlpha(1)
end
local xpRestState=1
local watchedStanding=5
local availableRestedXP=500
function GetRestState() return xpRestState end
function UnitXP() return 1500 end
function UnitXPMax() return 2000 end
function GetXPExhaustion() return availableRestedXP end
function GetWatchedFactionInfo() return 'Test Faction',watchedStanding,0,3000,2250,42 end
FACTION_BAR_COLORS={
    [1]={r=.8,g=.1,b=.1},[2]={r=.9,g=.1,b=.1},[3]={r=.75,g=.27,b=0},[4]={r=.9,g=.7,b=0},
    [5]={r=0,g=.6,b=.1},[6]={r=0,g=.6,b=.1},[7]={r=0,g=.6,b=.1},[8]={r=0,g=.6,b=.1},
}
function BreakUpLargeNumbers(value) return tostring(value) end
function IsShiftKeyDown() return false end
local combatLocked=false
function InCombatLockdown() return combatLocked end
MainActionBar=frame('MainActionBar',UIParent);MainActionBar:SetAlpha(.85)
MultiBarBottomLeft=frame('MultiBarBottomLeft',UIParent);MultiBarBottomLeft:SetAlpha(.65)
local actionButtonOne=frame('ActionButtonOne',MainActionBar)
local actionButtonTwo=frame('ActionButtonTwo',MainActionBar)
local extraActionButton=frame('MultiBarActionButtonOne',MultiBarBottomLeft)
local clickCount=0
local originalActionClick=function() clickCount=clickCount+1 end
actionButtonOne:SetScript('OnClick',originalActionClick)
MicroMenu=frame('MicroMenu',UIParent);MicroMenu:SetAlpha(.9)
BagsBar=frame('BagsBar',UIParent);BagsBar:SetAlpha(.75)
MerchantFrame=frame('MerchantFrame',UIParent);MerchantFrame.selectedTab=1;MerchantFrame:Hide()
for i=1,12 do frame('MerchantItem'..i,MerchantFrame) end
for _,n in ipairs({'MerchantPrevPageButton','MerchantNextPageButton','MerchantPageText'}) do frame(n,MerchantFrame) end
function MerchantFrame_Update() MerchantPageText:Show();runHooks('MerchantFrame_Update') end
StackSplitFrame=frame('StackSplitFrame');StackSplitFrame:Hide()
GameTooltip=frame('GameTooltip');function GameTooltip:IsOwned(f) return self.owner==f end
function GameTooltip:SetOwner(owner,anchor) self.owner=owner;self.anchor=anchor;self.lines={} end
function GameTooltip:SetText(text) self.title=text end
function GameTooltip:AddLine(text) self.lines[#self.lines+1]=text end
function GameTooltip:Show() self.shown=true end
function GameTooltip:Hide() self.shown=false end
function GameTooltip_Hide() GameTooltip:Hide() end
function ResetCursor() end
MAX_ITEM_COST=3
local count, buyback=300,2
local buybackStock, merchantMaxStack=0,1
local costs={}
local itemReads=0
C_MerchantFrame={GetItemInfo=function(i) itemReads=itemReads+1;if i<=count then return {name='Item '..i,texture=i,price=costs[i] and 0 or 120,stackCount=1,numAvailable=-1,isPurchasable=true,isUsable=true,hasExtendedCost=costs[i]} end end,IsMerchantItemRefundable=function() return true end}
function GetMerchantNumItems() return count end
function GetMerchantItemMaxStack() return merchantMaxStack end
function GetMerchantItemLink(i) return 'item:'..i end
function GetNumBuybackItems() return buyback end
function GetBuybackItemInfo(i) return 'Buyback '..i,900+i,100,1,buybackStock,true,false end
function GetBuybackItemLink(i) return 'buyback:'..i end
function GetMoney() return 10000 end
function CanAffordMerchantItem() return true end
function GetMerchantItemCostInfo(i) return costs[i] and 1 or 0 end
function GetMerchantItemCostItem(i,j) if costs[i] and j==1 then return 'token',4,'currency:1' end end
function AltCurrencyFrame_Update() end
function MoneyFrame_SetMaxDisplayWidth(money,width) money.maxDisplayWidth=width end
function MoneyFrame_Update(name,value) _G[name].amount=value end
function SetMoneyFrameColor() end
function SetItemButtonTexture(b,t) b.texture=t end
function SetItemButtonCount(b,n) b.count=n end
function SetItemButtonStock(b,n) b.stock=n end
function MerchantFrameItem_UpdateQuality() end
local clicks={}
function IsModifiedClick() return false end
function MerchantItemButton_OnClick(b,mouse) clicks[#clicks+1]={b:GetID(),MerchantFrame.selectedTab,mouse} end
function MerchantItemButton_OnModifiedClick(b,mouse) MerchantItemButton_OnClick(b,mouse) end
function MerchantItemButton_OnEnter(b) GameTooltip.owner=b end
local settingsCategories={}
local function settingsCategory(frame,name,parent)
    local category={frame=frame,name=name,parent=parent,id=name}
    function category:GetID() return self.id end
    settingsCategories[#settingsCategories+1]=category
    return category
end
Settings={
    RegisterCanvasLayoutCategory=function(f,name) return settingsCategory(f,name) end,
    RegisterCanvasLayoutSubcategory=function(parent,f,name) return settingsCategory(f,name,parent) end,
    RegisterAddOnCategory=function(category) category.registered=true end,
    OpenToCategory=function(id) _G.openedCategory=id end
}
SlashCmdList={}
ProfessionsRecipeListRecipeMixin={}
function ProfessionsRecipeListRecipeMixin:Init(node, hideCount)
    self.node=node;self.hideCount=hideCount
    local info=node:GetData().recipeInfo
    if not info.canSkillUp or info.relativeDifficulty==Enum.TradeskillRelativeDifficulty.Trivial then
        self.SkillUps:Hide()
    else
        self.SkillUps:Show();self.SkillUps.Icon:Show();self.SkillUps.Text:Show()
    end
end
function ProfessionsRecipeListRecipeMixin:OnLeave() self.left=true end
local recipeRow=frame('TestRecipeRow')
recipeRow.SkillUps=frame('TestRecipeSkillUps',recipeRow)
recipeRow.SkillUps.Icon=frame('TestRecipeSkillIcon',recipeRow.SkillUps)
recipeRow.SkillUps.Text=frame('TestRecipeSkillText',recipeRow.SkillUps)
recipeRow.Label=frame('TestRecipeLabel',recipeRow)
recipeRow.Count=frame('TestRecipeCount',recipeRow)
recipeRow.elementData={data={recipeInfo={recipeID=501,learned=true,canSkillUp=true}}}
local recipeScrollBox={FindFrame=function(_,data) return data==recipeRow.elementData and recipeRow end,ForEachFrame=function(_,callback) callback(recipeRow) end}
ProfessionsFrame=frame('ProfessionsFrame');ProfessionsFrame.CraftingPage={RecipeList={ScrollBox=recipeScrollBox}}
Enum={StatusBarRenderMode={Linear=0,Radial=1},TradeskillRelativeDifficulty={Optimal=1,Medium=2,Easy=3,Trivial=4}}
recipeRow.elementData.data.recipeInfo.relativeDifficulty=Enum.TradeskillRelativeDifficulty.Optimal
DIFFICULT_DIFFICULTY_COLOR={GetRGB=function() return 1,.5,0 end}
FAIR_DIFFICULTY_COLOR={GetRGB=function() return 1,1,0 end}
EASY_DIFFICULTY_COLOR={GetRGB=function() return 0,1,0 end}
DISABLED_FONT_COLOR={GetRGB=function() return .5,.5,.5 end}
ITEM_QUALITY_COLORS={[3]={r=.2,g=.8,b=.4}}
local itemQualityReads=0
local recipeIDsToWarm
local recipeOutputReads={}
local itemLoadRequests={}
C_TradeSkillUI={GetAllRecipeIDs=function() return recipeIDsToWarm end,GetRecipeOutputItemData=function(recipeID)
    recipeOutputReads[recipeID]=(recipeOutputReads[recipeID] or 0)+1
    if recipeID==504 then return {itemID=881,hyperlink='item:881'} end
    if recipeID==505 then return {itemID=882,hyperlink='item:882'} end
    if recipeID==649 then
        if recipeOutputReads[recipeID]==1 then return nil end
        return {itemID=1649,icon=2649,hyperlink='item:1649'}
    end
    if recipeID==650 then return {itemID=1650,hyperlink='item:1650'} end
    if recipeID==651 then
        if recipeOutputReads[recipeID]==1 then return {} end
        return {itemID=1651,icon=2651,hyperlink='item:1651'}
    end
    if recipeID>=601 then return {itemID=recipeID+1000,icon=recipeID+2000,hyperlink='item:'..(recipeID+1000)} end
    return {itemID=123,icon=456,hyperlink='item:123'}
end}
C_Item.GetItemQualityByID=function() itemQualityReads=itemQualityReads+1;return 3 end
C_Item.GetItemIconByID=function(itemID) if itemID==881 or itemID==882 or itemID==1650 then return nil end return 456 end
C_Item.GetItemLinkByID=function() return 'item:123' end
C_Item.RequestLoadItemDataByID=function(itemID)
    C_Item.requestedItemID=itemID
    itemLoadRequests[itemID]=(itemLoadRequests[itemID] or 0)+1
end
local ns={}
local function load(file) local f=loadfile(root..'/'..file);assert(f,'Missing addon file: '..file);f('zTweaks',ns) end
local function loadOptional(file) local f=loadfile(root..'/'..file);if f then f('zTweaks',ns) end end
load('Core.lua');load('Libs/LibEditMode/namespaced.lua')
local editModeLib={callbacks={},editing=false,currentLayout='Modern'}
function editModeLib:AddFrame(f,callback,default,name)
    if self.throwOnAddFrame then error('simulated LibEditMode setup failure') end
    self.frame=f;self.positionCallback=callback;self.defaultPosition=default;self.frameName=name
    self.frameNames=self.frameNames or {};self.frameNames[f]=name
    self.positionCallbacks=self.positionCallbacks or {};self.positionCallbacks[f]=callback
    self.defaultPositions=self.defaultPositions or {};self.defaultPositions[f]=default
    self.frameSelections=self.frameSelections or {}
    self.frameSelections[f]=frame(nil,f)
end
function editModeLib:AddFrameSettings(f,settings)
    self.frameSettings=self.frameSettings or {}
    self.frameSettings[f]=settings
end
function editModeLib:AddFrameSettingsButtons(f,buttons)
    self.frameButtons=self.frameButtons or {}
    self.frameButtons[f]=buttons
end
editModeLib.SettingType={Checkbox='checkbox',Slider='slider'}
function editModeLib:RegisterCallback(name,callback)
    local previous=self.callbacks[name]
    if previous then self.callbacks[name]=function(...) previous(...);callback(...) end
    else self.callbacks[name]=callback end
end
function editModeLib:IsInEditMode() return self.editing end
function editModeLib:GetActiveLayoutName() return self.currentLayout end
ns.LibEditMode=editModeLib
load('CardArtwork.lua');load('Modules/VendorFilters.lua');load('Modules/VendorList.lua');load('Modules/Crafting.lua');loadOptional('Modules/EditModeTweaks.lua');loadOptional('Modules/StatusBars.lua');loadOptional('Modules/AddonCompartment.lua');loadOptional('Modules/AddonCompartmentOptions.lua');load('Options.lua')
local function event(e,...)
    for _,f in ipairs(frames) do if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e,...) end end
end
local function eq(a,b,msg) assert(a==b,(msg or 'values differ')..': '..tostring(a)..' ~= '..tostring(b)) end
local function near(a,b,msg) assert(math.abs(a-b)<0.002,(msg or 'values differ')..': '..tostring(a)..' ~= '..tostring(b)) end
local n=0
local requestedTest=arg[2]
local function test(name,fn)
    if requestedTest and requestedTest~=name then return end
    fn();n=n+1;print('PASS '..name)
end
test('libEditModeLoadsBeforeModulesAndRetainsLicense',function()
    local f=assert(io.open(root..'/zTweaks_Camelot.toc','r'))
    local toc=f:read('*a');f:close()
    local namespaced=toc:find('Libs\\LibEditMode\\namespaced.lua',1,true)
    local embed=toc:find('Libs\\LibEditMode\\embed.xml',1,true)
    local module=toc:find('Modules\\EditModeTweaks.lua',1,true)
    assert(namespaced and embed and module and namespaced<embed and embed<module,
        'LibEditMode namespaced setup and embedded library must load before Edit Mode Tweaks')
    f=assert(io.open(root..'/Libs/LibEditMode/LICENSE.txt','r'),
        'bundled LibEditMode license must be present')
    f:close()
end)
zTweaksDB={modules={statusBars={enabled=true,widthPercent=50,barHeight=6,xpFormat='current',showRestedXP=true,showQuestXP=true}}}
event('ADDON_LOADED','zTweaks');event('PLAYER_LOGIN')
local v=ns.modules.vendorList
assert(v,'Vendor List feature must be registered separately')
local crafting=ns.modules.crafting
assert(crafting,'Crafting recipe styling must be registered as its own module')
local statusBars=assert(ns.modules.statusBars,'native Status Bars controls must be registered')
test('addon compartment registers disabled and keeps native trigger untouched',function()
    local module=assert(ns.modules.addonCompartment,'addon compartment must be an isolated module')
    local f=assert(io.open(root..'/zTweaks_Camelot.toc','r'));local toc=f:read('*a');f:close()
    local status=toc:find('Modules\\AddonCompartment.lua',1,true)
    local options=toc:find('Options.lua',1,true)
    assert(status and status<options,'addon compartment must load before options')
    eq(module.initialized,true,'the module should initialize through Core.lua')
    eq(ns:GetSettings('addonCompartment').enabled,false,'the new module must default off')
    eq(module.discoveryPasses or 0,0,'disabled initialization must not discover sources')
    eq(AddonCompartmentFrame:IsShown(),true,'disabled initialization must keep Blizzard trigger visible')
    eq(ns:GetSettings('addonCompartment').hideOriginalButtons,true,'the hide-original toggle defaults on while the module remains disabled')
    local capability=module:GetCapabilityStatus()
    eq(capability.blizzard,true,'the fake runtime exposes the guarded compartment registry')
    local native=AddonCompartmentFrame
    AddonCompartmentFrame=nil
    capability=module:GetCapabilityStatus()
    eq(capability.blizzard,false,'missing native compartment must report degraded support')
    AddonCompartmentFrame=native
    ns:SetEnabled('addonCompartment',true)
    assert(module.discoveryPasses and module.discoveryPasses>0,'enabling should trigger one discovery pass')
    ns:SetEnabled('addonCompartment',false)
    eq(AddonCompartmentFrame:IsShown(),true,'disabling must leave Blizzard trigger visible')
    ns:SetEnabled('addonCompartment',true)
    eq(module.events.events.ADDON_LOADED,true,'re-enabling should restore event-driven discovery')
    ns:SetEnabled('addonCompartment',false)
end)
test('addon compartment discovers Blizzard, LDB and LibDBIcon sources conservatively',function()
    local module=ns.modules.addonCompartment
    local native=AddonCompartmentFrame.registeredAddons
    local oldLibStub=LibStub
    local clicked=0
    AddonCompartmentFrame.registeredAddons={{text='Native Tool',icon='native-icon',func=function() clicked=clicked+1 end,addonName='NativeTool'}}
    local objects={
        AtlasMenu={type='launcher',text='Atlas Menu',icon='atlas-icon',OnClick=function() clicked=clicked+1 end},
        StatusValue={type='data source',text='Status Value',icon='status-icon',value='12'},
        HiddenButton={type='launcher',text='Hidden Button',icon='button-icon',OnClick=function() clicked=clicked+1 end},
    }
    local ldb={callbacks={}}
    function ldb:DataObjectIterator() return pairs(objects) end
    function ldb:GetDataObjectByName(name) return objects[name] end
    function ldb:RegisterCallback(target,eventName,methodName) self.callbacks[eventName]={target=target,method=methodName} end
    function ldb:UnregisterCallback(target,eventName) self.callbacks[eventName]=nil end
    local dbButtons={HiddenButton=CreateFrame('Button','LibDBIcon10_HiddenButton',Minimap)}
    local customButton=CreateFrame('Button','CustomTrackerMinimapButton',Minimap)
    customButton:SetScript('OnClick',function() clicked=clicked+1 end)
    local nativeZoom=CreateFrame('Button','MinimapZoomIn',Minimap)
    nativeZoom:SetScript('OnClick',function() error('native controls must not be imported') end)
    local dbicon={objects=dbButtons}
    function dbicon:IsRegistered(name) return self.objects[name]~=nil end
    function dbicon:GetMinimapButton(name) return self.objects[name] end
    function dbicon:GetButtonList() local names={};for name in pairs(self.objects) do names[#names+1]=name end;return names end
    LibStub=setmetatable({}, {__call=function(_,name,silent)
        if name=='LibDataBroker-1.1' then return ldb end
        if name=='LibDBIcon-1.0' then return dbicon end
        return nil
    end})
    ns:SetEnabled('addonCompartment',true)
    local nativeRecord=module.sourceRecords['blizzard:NativeTool']
    assert(nativeRecord,'native compartment entries should be normalized')
    eq(nativeRecord.isActionUsable,false,'native callbacks remain unverified until checked in Forever')
    eq(nativeRecord.status,'native callback signature requires in-client verification')
    local atlas=module.sourceRecords['ldb:AtlasMenu']
    assert(atlas and atlas.isActionUsable,'callable LDB launcher should be retained as a usable source')
    eq(atlas.includedByDefault,false,'standalone LDB launchers should start Available')
    local value=module.sourceRecords['ldb:StatusValue']
    assert(value,'LDB data-only sources should be discoverable')
    eq(value.includedByDefault,false,'standalone LDB data sources should start Available')
    local button=module.sourceRecords['ldb:HiddenButton']
    assert(button and button.originalFrame==dbButtons.HiddenButton,'LibDBIcon and LDB must resolve to one source record')
    eq(button.sourceKind,'minimap');eq(button.includedByDefault,true)
    eq(button.isActionUsable,true,'the associated LDB click action should be usable')
    assert(module.sourceRecords['minimap:CustomTrackerMinimapButton'],'targeted minimap child inspection should discover identifiable custom buttons')
    eq(module.sourceRecords['minimap:MinimapZoomIn'],nil,'Blizzard zoom controls must be excluded')
    eq(dbButtons.HiddenButton:IsShown(),false,'included callable LibDBIcon sources may hide their safe original button')
    eq(clicked,0,'discovery must never invoke third-party click callbacks')
    local beforeNativeRegister=module.discoveryPasses
    AddonCompartmentFrame:RegisterAddon({text='Late Native',addonName='LateNative',func=function() end})
    eq(module.discoveryPasses,beforeNativeRegister,'unverified Blizzard RegisterAddon behavior must not be hooked')
    module.events.scripts.OnEvent(module.events,'ADDON_LOADED','LateNative')
    flush()
    eq(module.discoveryPasses,beforeNativeRegister+1,'ADDON_LOADED should queue discovery for late native registrations')
    assert(module.sourceRecords['blizzard:LateNative'],'late compartment entries should be discovered')
    local sourceCount=0;for _ in pairs(module.sourceRecords) do sourceCount=sourceCount+1 end
    module:RefreshDiscovery()
    local refreshedCount=0;for _ in pairs(module.sourceRecords) do refreshedCount=refreshedCount+1 end
    eq(refreshedCount,sourceCount,'refresh must not duplicate stable source records')
    objects.LateLauncher={type='launcher',text='Late Launcher',icon='late-icon',OnClick=function() clicked=clicked+1 end}
    local callback=ldb.callbacks.LibDataBroker_DataObjectCreated
    assert(callback,'active discovery should subscribe to late LDB objects')
    callback.target[callback.method](callback.target,'LibDataBroker_DataObjectCreated','LateLauncher',objects.LateLauncher)
    flush()
    assert(module.sourceRecords['ldb:LateLauncher'],'late LDB objects should reconcile once')
    ns:SetEnabled('addonCompartment',false)
    eq(ldb.callbacks.LibDataBroker_DataObjectCreated,nil,'disabling should unregister the LDB creation callback')
    local disabledPasses=module.discoveryPasses
    AddonCompartmentFrame:RegisterAddon({text='Disabled Native',addonName='DisabledNative',func=function() end})
    flush()
    eq(module.discoveryPasses,disabledPasses,'inert registration hooks must do no work while disabled')
    AddonCompartmentFrame.registeredAddons=native
    LibStub=oldLibStub
end)
test('addon compartment resolves exact manual sources and keeps preferences source-qualified',function()
    local module=ns.modules.addonCompartment
    local oldLibStub=LibStub
    local ldbObjects={First={type='launcher',text='First',OnClick=function() end},Second={type='launcher',text='Second',OnClick=function() end}}
    local ldb={DataObjectIterator=function() return pairs(ldbObjects) end,GetDataObjectByName=function(_,name) return ldbObjects[name] end}
    LibStub=setmetatable({}, {__call=function(_,name) if name=='LibDataBroker-1.1' then return ldb end end})
    local manualFrame=CreateFrame('Button','ManualLauncher',UIParent)
    manualFrame:SetScript('OnClick',function() end)
    ns:SetEnabled('addonCompartment',true)
    local pending=module:ResolveManual('frame','MissingLauncher')
    assert(pending and pending.pending,'unknown exact frame names should persist as pending')
    assert(module.sourceRecords['pending:frame:MissingLauncher'],'unresolved manual registrations should remain visible in settings discovery')
    local resolved=module:ResolveManual('frame','ManualLauncher')
    assert(resolved and resolved.isActionUsable,'manual frame registration should resolve exact globals')
    local ldbRecord=module:ResolveManual('ldb','First')
    assert(ldbRecord and ldbRecord.isActionUsable,'manual LDB registration should resolve an exact object name')
    module:ResolveManual('ldb','Second')
    eq(module.sourceRecords['ldb:First']~=module.sourceRecords['ldb:Second'],true,'multiple objects owned by one addon remain separate')
    local forbidden=module:ResolveManual('frame','Minimap')
    assert(forbidden==nil,'Blizzard minimap control frames must be rejected as manual shortcuts')
    module:SetEntryPreference('ldb:First','included',true)
    module:SetEntryPreference('ldb:First','customLabel','Pinned First')
    module:SetEntryPreference('ldb:Second','included',false)
    module:Reconcile()
    eq(module.settings.entryPrefs['ldb:First'].customLabel,'Pinned First')
    eq(module.settings.entryPrefs['ldb:First'].included,true)
    eq(module.settings.entryPrefs['ldb:Second'].included,false)
    module:MoveEntry('ldb:First',-1)
    eq(module.settings.order[1],'ldb:First','ordering should be stored by source ID')
    LibStub=oldLibStub
    ns:SetEnabled('addonCompartment',false)
end)
test('addon compartment hides only included safe replacements and restores owned visibility',function()
    local module=ns.modules.addonCompartment
    local oldLibStub=LibStub
    local object={type='launcher',text='Visible',OnClick=function() end}
    local ldb={DataObjectIterator=function() return next,{Visible=object},nil end,GetDataObjectByName=function() return object end}
    local button=CreateFrame('Button','LibDBIcon10_Visible',Minimap);button:SetScript('OnClick',function() end)
    local dbicon={objects={Visible=button},GetButtonList=function() return {'Visible'} end,GetMinimapButton=function() return button end}
    LibStub=setmetatable({}, {__call=function(_,name) if name=='LibDataBroker-1.1' then return ldb elseif name=='LibDBIcon-1.0' then return dbicon end end})
    button:Show()
    ns:SetEnabled('addonCompartment',true)
    eq(button:IsShown(),false,'an included, callable unprotected original button should be hidden')
    local id=module.sourceRecords['ldb:Visible'].sourceId
    module:SetEntryPreference(id,'keepMinimapButton',true)
    eq(button:IsShown(),true,'Keep visible should immediately restore the source')
    module:SetEntryPreference(id,'keepMinimapButton',false)
    eq(button:IsShown(),false)
    module:SetEntryPreference(id,'included',false)
    eq(button:IsShown(),true,'moving a source to Available must restore its original button')
    module:SetEntryPreference(id,'included',true)
    eq(button:IsShown(),false)
    ns:SetEnabled('addonCompartment',false)
    eq(button:IsShown(),true,'disable restores a button hidden by this module')
    button:Hide()
    ns:SetEnabled('addonCompartment',true)
    eq(button:IsShown(),false)
    ns:SetEnabled('addonCompartment',false)
    eq(button:IsShown(),false,'disable must preserve a button that was hidden before takeover')
    button:Show();ns:SetEnabled('addonCompartment',true);eq(button:IsShown(),false)
    button:Hide() -- owner's own later visibility request while zTweaks owns the hidden state
    ns:SetEnabled('addonCompartment',false)
    eq(button:IsShown(),false,'restoration must honor an owner hide issued during takeover')
    LibStub=oldLibStub
end)
test('addon compartment menu dispatches original LDB actions and retains Blizzard fallback',function()
    local module=ns.modules.addonCompartment
    local oldLibStub=LibStub
    local clicks,tooltips={},0
    local object={type='launcher',text='Test Launcher',OnClick=function(context,button) clicks[#clicks+1]={context,button} end,
        OnTooltipShow=function(tooltip) tooltips=tooltips+1;tooltip:SetText('Launcher details') end}
    local ldb={DataObjectIterator=function() return next,{Launcher=object},nil end,GetDataObjectByName=function(_,name) if name=='Launcher' then return object end end}
    LibStub=setmetatable({}, {__call=function(_,name) if name=='LibDataBroker-1.1' then return ldb end end})
    ns:SetEnabled('addonCompartment',true)
    module:SetEntryPreference('ldb:Launcher','included',true)
    eq(AddonCompartmentFrame:IsShown(),true,'unverified Blizzard registration callbacks must keep the original trigger')
    module:ToggleMenu()
    assert(module.menuFrame:IsShown(),'custom menu should open from its trigger')
    local row
    for _,candidate in ipairs(module.menuFrame.rows) do if candidate.record and candidate.record.sourceId=='ldb:Launcher' then row=candidate;break end end
    assert(row,'included LDB source should have a reusable menu row')
    row.scripts.OnEnter(row);eq(tooltips,1,'LDB tooltip callback should be invoked from hover')
    row.scripts.OnClick(row,'RightButton')
    eq(clicks[1][1],row,'LDB action receives the menu row context')
    eq(clicks[1][2],'RightButton','right-click semantics should be forwarded')
    local before=#module.menuFrame.rows
    module:ToggleMenu();module:ToggleMenu()
    eq(#module.menuFrame.rows,before,'menu row pool is reused across opens')
    assert(ns.settingsCategories.addonCompartment,'Addon Compartment must have a Settings category')
    assert(zTweaksAddonCompartmentToggle and zTweaksAddonCompartmentHideButtons,'global feature toggles should be exposed')
    module.searchBox:SetText('Test Launcher')
    eq(module.includedList.rows[1].record.sourceId,'ldb:Launcher','shared search should filter the Included list')
    eq(module.availableList.rows[1] and module.availableList.rows[1]:IsShown() or false,false,'search should also filter Available entries')
    module.searchBox:SetText('')
    ns:SetEnabled('addonCompartment',false)
    LibStub=oldLibStub
end)
test('addon compartment defers visibility changes during combat and rejects protected shortcuts',function()
    local module=ns.modules.addonCompartment
    local oldLibStub=LibStub
    local first={type='launcher',text='Safe',OnClick=function() end}
    local second={type='launcher',text='Protected',OnClick=function() end}
    local objects={Safe=first,Protected=second}
    local ldb={DataObjectIterator=function() return pairs(objects) end,GetDataObjectByName=function(_,name) return objects[name] end}
    local safe=CreateFrame('Button','LibDBIcon10_Safe',Minimap);safe:SetScript('OnClick',function() end)
    local protected=CreateFrame('Button','LibDBIcon10_Protected',Minimap);protected.protected=true;protected:SetScript('OnClick',function() end)
    local dbicon={objects={Safe=safe,Protected=protected},GetButtonList=function() return {'Safe','Protected'} end,
        GetMinimapButton=function(_,name) return name=='Safe' and safe or protected end}
    LibStub=setmetatable({}, {__call=function(_,name) if name=='LibDataBroker-1.1' then return ldb elseif name=='LibDBIcon-1.0' then return dbicon end end})
    combatLocked=true;ns:SetEnabled('addonCompartment',true)
    eq(safe:IsShown(),true,'combat activation must not mutate source visibility')
    eq(protected:IsShown(),true,'protected original must remain accessible')
    combatLocked=false;module.events.scripts.OnEvent(module.events,'PLAYER_REGEN_ENABLED');flush()
    eq(safe:IsShown(),false,'queued safe visibility change should apply after combat')
    eq(protected:IsShown(),true,'protected shortcuts must never be hidden')
    combatLocked=true;ns:SetEnabled('addonCompartment',false)
    eq(safe:IsShown(),false,'disabling in combat must defer restoration')
    combatLocked=false;module.events.scripts.OnEvent(module.events,'PLAYER_REGEN_ENABLED')
    eq(safe:IsShown(),true,'deferred restoration must run after disabling and leaving combat')
    eq(safe:IsShown(),true,'disable restores safe original after combat')
    LibStub=oldLibStub
end)
test('addon compartment merges only explicit source mappings and preserves alternate actions',function()
    local module=ns.modules.addonCompartment
    local oldLibStub=LibStub
    local calls={}
    local objects={One={type='launcher',text='One',OnClick=function(_,button) calls[#calls+1]='one:'..button end},
        Two={type='launcher',text='Two',OnClick=function(_,button) calls[#calls+1]='two:'..button end}}
    local ldb={DataObjectIterator=function() return pairs(objects) end,GetDataObjectByName=function(_,name) return objects[name] end}
    LibStub=setmetatable({}, {__call=function(_,name) if name=='LibDataBroker-1.1' then return ldb end end})
    ns:SetEnabled('addonCompartment',true)
    eq(#module.entries>=2,true,'separate LDB objects should remain separately discoverable')
    assert(module:SetMergeOverride('ldb:One','ldb:Two',true),'explicit source mapping should be accepted')
    module:SetEntryPreference('ldb:One','included',true)
    local merged
    for _,entry in ipairs(module.includedEntries) do if entry.sourceId=='ldb:One' then merged=entry;break end end
    assert(merged,'explicitly merged source should remain in the Included list')
    eq(merged.sourceId,'ldb:One')
    eq(merged.alternateActions['ldb:Two']~=nil,true,'merged record should retain the distinct alternate action')
    assert(module:SetPreferredAction('ldb:One','ldb:Two'))
    local currentMerged
    for _,entry in ipairs(module.includedEntries) do if entry.sourceId=='ldb:One' then currentMerged=entry;break end end
    module:DispatchAction(currentMerged,'RightButton')
    eq(calls[#calls],'two:RightButton','preferred alternate action should receive the original right click')
    module:ResetEntry('ldb:One')
    eq(module.sourceRecords['ldb:Two']~=nil,true,'resetting a merged entry should preserve underlying source discovery')
    eq(#module.entries>=2,true,'resetting preferences should unmerge the independent records')
    ns:SetEnabled('addonCompartment',false)
    LibStub=oldLibStub
end)
test('addon compartment degrades safely without optional libraries and never polls',function()
    local module=ns.modules.addonCompartment
    local oldLibStub=LibStub;LibStub=nil
    AddonCompartmentFrame.registeredAddons={{addonName='StaticNative',text='Static native',func=function() error('not dispatched') end}}
    local timerCount=#timers
    ns:SetEnabled('addonCompartment',true)
    local status=module:GetCapabilityStatus()
    eq(status.ldb,false);eq(status.libDBIcon,false)
    eq(AddonCompartmentFrame:IsShown(),true,'missing optional libraries must preserve Blizzard trigger')
    assert(module.sourceRecords['blizzard:StaticNative'],'Blizzard registry can still be listed in degraded mode')
    eq(module.events.scripts.OnUpdate,nil,'module lifecycle must not install an OnUpdate poll')
    eq(#timers,timerCount,'initialization must not schedule recurring timers')
    ns:SetEnabled('addonCompartment',false)
    LibStub=oldLibStub
end)
test('status bars normalize XP progress and rested color',function()
    local module=assert(ns.modules.statusBars)
    assert(type(module.GetXPState)=='function','XP radial state getter should exist')
    local oldXP,oldMax,oldRested=UnitXP,UnitXPMax,GetXPExhaustion
    UnitXP=function() return 1500 end;UnitXPMax=function() return 2000 end;GetXPExhaustion=function() return 500 end
    local state=module:GetXPState()
    eq(state.current,1500);eq(state.maximum,2000);eq(state.fraction,.75);eq(state.percent,75);eq(state.restedXP,500)
    eq(state.restedEndProgress,1,'the rested reserve should extend to the level cap')
    eq(table.concat(state.color,','),'0,0.39,0.88,1','rested XP should use Blizzard blue')
    near(state.trackColor[1],8/255,'rested track should be almost black with a blue tint')
    near(state.trackColor[2],12/255,'rested track should be almost black with a blue tint')
    near(state.trackColor[3],20/255,'rested track should be almost black with a blue tint')
    near(state.trackColor[4],.96,'the dark XP track should strongly cover busy map backgrounds')
    GetXPExhaustion=function() return 5000 end
    state=module:GetXPState()
    eq(state.restedXP,5000,'the tooltip data should preserve the full rested reserve')
    eq(state.restedEndProgress,1,'reserve visualization should cap at the current level maximum')
    GetXPExhaustion=function() return 0 end
    state=module:GetXPState()
    eq(table.concat(state.color,','),'0.58,0,0.55,1','unrested XP should use Blizzard purple')
    eq(state.restedEndProgress,state.fraction,'no rested XP should produce no reserve span')
    near(state.trackColor[1],18/255,'unrested track should be almost black with a purple tint')
    near(state.trackColor[2],10/255,'unrested track should be almost black with a purple tint')
    near(state.trackColor[3],24/255,'unrested track should be almost black with a purple tint')
    near(state.trackColor[4],.96,'the dark XP track should strongly cover busy map backgrounds')
    UnitXP=function() return -5 end
    state=module:GetXPState();eq(state.fraction,0,'negative XP must clamp to zero')
    UnitXP=function() return 2500 end
    state=module:GetXPState();eq(state.fraction,1,'XP beyond the level range must clamp to one')
    UnitXP=function() return 2000 end;UnitXPMax=function() return 2000 end
    eq(module:GetXPState(),nil,'XP at the level cap has no active progress arc')
    UnitXPMax=function() return 0 end
    eq(module:GetXPState(),nil,'XP without a positive maximum does not apply')
    UnitXP,UnitXPMax,GetXPExhaustion=oldXP,oldMax,oldRested
end)
test('rested XP reserve ends at earned plus available rested progress',function()
    local module=assert(ns.modules.statusBars)
    local oldXP,oldMax,oldRested=UnitXP,UnitXPMax,GetXPExhaustion
    UnitXP=function() return 5769 end
    UnitXPMax=function() return 36400 end
    GetXPExhaustion=function() return 2000 end
    local state=module:GetXPState()
    near(state.fraction,5769/36400,'earned XP should use the current-level fraction')
    near(state.restedEndProgress,7769/36400,'rested XP should end at earned plus reserve, not fill the remaining arc')
    near(state.restedEndProgress,.213434,'representative rested endpoint should be approximately 21.34%')
    GetXPExhaustion=function() return 29120 end
    state=module:GetXPState()
    near(state.restedEndProgress,34889/36400,'a large rested reserve should end at its actual sum below the cap')
    GetXPExhaustion=function() return 40000 end
    state=module:GetXPState()
    eq(state.restedEndProgress,1,'rested visualization should cap at the level maximum')
    UnitXP=function() return 27300 end
    GetXPExhaustion=function() return 18200 end
    state=module:GetXPState()
    eq(state.restedEndProgress,1,'a reserve extending beyond the level cap should fill only to 100%')
    GetXPExhaustion=function() return 0 end
    state=module:GetXPState()
    eq(state.restedEndProgress,state.fraction,'zero rested XP should not add a reserve interval')
    UnitXP,UnitXPMax,GetXPExhaustion=oldXP,oldMax,oldRested
end)
test('status bars normalize watched faction progress and standing color',function()
    local module=assert(ns.modules.statusBars)
    assert(type(module.GetReputationState)=='function','reputation radial state getter should exist')
    local oldFaction=GetWatchedFactionInfo
    GetWatchedFactionInfo=function() return 'Test Faction',5,3000,6000,4500,42 end
    local state=module:GetReputationState()
    eq(state.name,'Test Faction');eq(state.standing,5);eq(state.current,1500);eq(state.maximum,3000);eq(state.fraction,.5)
    eq(table.concat(state.color,','),'0,0.6,0.1,1','friendly reputation should use the Blizzard standing color')
    assert(state.trackColor and state.trackColor[2]<state.color[2],
        'the reputation track should derive a darker muted tint from its active standing color')
    local fillSpread=math.max(state.color[1],state.color[2],state.color[3])-math.min(state.color[1],state.color[2],state.color[3])
    local trackSpread=math.max(state.trackColor[1],state.trackColor[2],state.trackColor[3])-
        math.min(state.trackColor[1],state.trackColor[2],state.trackColor[3])
    assert(trackSpread<fillSpread and state.trackColor[2]>state.trackColor[1] and state.trackColor[2]>state.trackColor[3],
        'the reputation track should keep the faction hue while reducing saturation')
    GetWatchedFactionInfo=function() return 'Test Faction',3,3000,6000,1000,42 end
    state=module:GetReputationState();eq(state.fraction,0,'reputation below its band minimum must clamp to zero')
    GetWatchedFactionInfo=function() return 'Test Faction',4,3000,6000,7000,42 end
    state=module:GetReputationState();eq(state.fraction,1,'reputation beyond its band maximum must clamp to one')
    GetWatchedFactionInfo=function() return 'Test Faction',4,3000,3000,3000,42 end
    eq(module:GetReputationState(),nil,'a zero-width standing band has no progress')
    GetWatchedFactionInfo=function() return nil end
    eq(module:GetReputationState(),nil,'missing watched faction data must be ignored')
    GetWatchedFactionInfo=function() return 'Test Faction',5,3000,6000,4500,42 end
    ReputationWatchBar:Hide()
    eq(module:GetReputationState(),nil,'reputation progress should hide when Blizzard is not showing its native reputation bar')
    ReputationWatchBar:Show()
    assert(module:GetReputationState(),'visible native reputation bar should enable the radial reputation state')
    local oldCReputation=C_Reputation
    GetWatchedFactionInfo=nil
    C_Reputation={GetWatchedFactionData=function()
        return {name='Modern Faction',reaction=6,currentReactionThreshold=6000,
            nextReactionThreshold=12000,currentStanding=9000,factionID=42}
    end}
    state=module:GetReputationState()
    eq(state.name,'Modern Faction','newer clients should resolve the watched faction through C_Reputation')
    eq(state.standing,6);eq(state.fraction,.5)
    C_Reputation=oldCReputation
    GetWatchedFactionInfo=oldFaction
    local oldStatusInfo,oldBarIndex=StatusTrackingBarInfo,SecondaryStatusTrackingBarContainer.shownBarIndex
    StatusTrackingBarInfo={BarsEnum={Reputation=2}}
    SecondaryStatusTrackingBarContainer.shownBarIndex=2
    ReputationWatchBar:Hide()
    assert(module:GetReputationState(),'the active managed reputation bar should enable its radial mirror')
    SecondaryStatusTrackingBarContainer.shownBarIndex=4
    eq(module:GetReputationState(),nil,'the reputation mirror should hide while another managed bar is active')
    local oldMainBarIndex=MainStatusTrackingBarContainer.shownBarIndex
    MainStatusTrackingBarContainer.shownBarIndex=2
    eq(SecondaryStatusTrackingBarContainer.shownBarIndex,4)
    assert(module:GetReputationState(),'reputation should show when Blizzard assigns it to the main container')
    MainStatusTrackingBarContainer.shownBarIndex=oldMainBarIndex
    ReputationWatchBar:Show()
    StatusTrackingBarInfo,SecondaryStatusTrackingBarContainer.shownBarIndex=oldStatusInfo,oldBarIndex
end)
test('native radial statusbars use tapered masks and safely fall back when unavailable',function()
    local module=assert(ns.modules.statusBars)
    assert(type(module.CreateArc)=='function','arc creation should exist')
    local parent=CreateFrame('Frame');parent:SetSize(150,150);parent:SetFrameStrata('BACKGROUND');parent:SetFrameLevel(10)
    nativeStatusBarRadialAvailable=true
    local left=module:CreateArc(parent,'xp',math.pi,math.pi,true,'left')
    eq(left.mode,'statusbar-radial','native StatusBar radial rendering should be preferred; cause='..tostring(left.nativeError))
    eq(left.track:GetRenderMode(),Enum.StatusBarRenderMode.Radial)
    eq(left.fill:GetRenderMode(),Enum.StatusBarRenderMode.Radial)
    eq(left.glow,nil,'the bar should use only a track and a progress layer')
    eq(left.track.statusBarTexture,left.fill.statusBarTexture,'track and fill should share the same tapered alpha mask')
    eq(left.track:GetStatusBarTexture().blendMode,'BLEND','the track texture should preserve per-pixel alpha')
    assert(left.reserve,'the XP arc should create a separate rested reserve layer')
    eq(left.reserve:GetStatusBarTexture().blendMode,'BLEND','the rested texture should preserve per-pixel alpha')
    eq(left.reserve.statusBarTexture,left.fill.statusBarTexture,'rested reserve and XP fill should share the same tapered mask')
    near(left.reserve.statusBarColor[1],20/255,'the reserve should use a subdued dark blue, not the current-fill blue')
    near(left.reserve.statusBarColor[2],62/255)
    near(left.reserve.statusBarColor[3],120/255)
    near(left.reserve.statusBarColor[4],.90)
    assert(left.track.statusBarColor[3] < left.reserve.statusBarColor[3] and
        left.reserve.statusBarColor[3] < left.fill.statusBarColor[3],
        'the base, rested reserve, and current fill must read as three distinct brightness tiers')
    eq(left.fill:GetStatusBarTexture().blendMode,'BLEND','the fill texture should preserve per-pixel alpha')
    eq(left.track:GetStatusBarTexture().radialFeather,0,'radial feather must not be used to fake the outward alpha glow')
    eq(left.fill:GetStatusBarTexture().radialFeather,0,'the fill glow must come from its texture alpha channel')
    eq(left.reserve:GetStatusBarTexture().radialFeather,0,'the reserve glow must come from its texture alpha channel')
    eq(left.track:GetStatusBarTexture().radialStart,0,'left arc should begin at the bottom')
    eq(left.track:GetStatusBarTexture().radialEnd,.5,'left arc should end at the top')
    eq(left.track.value,1,'the native radial track should cover the whole half-circle')
    assert(left.fill.statusBarTexture:find('RadialStatusTaper02Left.tga',1,true),
        'the left XP arc should use the four-pixel mask constrained to its own half')
    assert(left.sparkFrame and left.sparkTexture,'each radial fill should have one persistent endpoint spark')
    eq(left.sparkTexture.texture,'Interface\\AddOns\\zTweaks\\Media\\RadialStatusSpark.tga',
        'endpoint spark should use its neutral RGBA glow asset')
    eq(left.sparkTexture.blendMode,'ADD','the endpoint spark should blend as a small luminous highlight')
    eq(left.sparkFrame.mouseEnabled,false,'the endpoint spark must not intercept mouse input')
    assert(left.sparkFrame:GetFrameLevel()>left.fill:GetFrameLevel(),
        'the endpoint spark should render above the radial fill')
    left:SetProgress(0)
    eq(left.track.value,1,'the inactive track remains full at zero progress')
    eq(left.fill:IsShown(),false,'the zero-progress fill should not cover its track')
    eq(left.sparkFrame:IsShown(),false,'zero progress must hide its endpoint spark')
    left:SetRestedReserve(0,.25)
    eq(left.reserve.value,.25,'the reserve layer value should end at the rested endpoint')
    eq(left.reserve:IsShown(),true,'a positive rested reserve should be visible')
    near(left.reserve:GetStatusBarTexture().radialStart,0,'reserve should share the XP fill angular start')
    near(left.reserve:GetStatusBarTexture().radialEnd,.5,'reserve should share the XP fill angular end')
    eq(left.reserve:GetStatusBarTexture().radialReverse,false,'reserve should share the XP fill direction')
    left:SetRestedReserve(.75,1)
    eq(left.reserve.value,1,'a capped rested reserve should reach the level cap')
    near(left.reserve:GetStatusBarTexture().radialStart,0,'reserve start remains fixed as progress changes')
    near(left.reserve:GetStatusBarTexture().radialEnd,.5,'reserve end remains fixed as progress changes')
    left:SetRestedReserve(.25,.5)
    eq(left.reserve.value,.5,'mid-arc reserve uses its capped end progress as the value')
    near(left.reserve:GetStatusBarTexture().radialStart,0,'mid-arc reserve keeps the fixed start')
    near(left.reserve:GetStatusBarTexture().radialEnd,.5,'mid-arc reserve keeps the fixed end')
    left:SetRestedReserve(.5,.75)
    eq(left.reserve.value,.75,'late reserve uses the same full-arc coordinates')
    near(left.reserve:GetStatusBarTexture().radialStart,0,'late reserve keeps the fixed start')
    near(left.reserve:GetStatusBarTexture().radialEnd,.5,'late reserve keeps the fixed end')
    left:SetRestedReserve(.75,.75)
    eq(left.reserve:IsShown(),false,'zero reserve span should hide the overlay')
    eq(left.reserve.value,0,'zero reserve should clear the overlay value')
    left:SetRestedReserve(5769/36400,7769/36400)
    left:SetProgress(5769/36400)
    near(left.fill.value,5769/36400,'earned fill should end at the current XP fraction')
    near(left.reserve.value,7769/36400,'rested reserve should end at current XP plus 2,000 rested XP')
    assert(left.reserve.value<1,'a 21.34% rested endpoint must not fill the unearned remainder of the semicircle')
    left:SetGeometry(150,150,8,-2)
    near(left.reserve.value,7769/36400,'geometry changes should preserve the actual rested endpoint value')
    near(left.reserve:GetStatusBarTexture().radialStart,0,'new reserve texture keeps the fixed start')
    near(left.reserve:GetStatusBarTexture().radialEnd,.5,'new reserve texture keeps the fixed end')
    near(left.fill:GetStatusBarTexture().radialStart,0,'the fill and reserve use the same radial start')
    near(left.fill:GetStatusBarTexture().radialEnd,.5,'the fill and reserve use the same radial end')
    eq(left.reserve.statusBarTexture,left.fill.statusBarTexture,'geometry changes keep layers on the same mask')
    left:SetGeometry(150,150,4,-2)
    left:SetColor(.1,.2,.3,1)
    left:SetProgress(.25)
    local _,relative,_,sparkX,sparkY=left.sparkFrame:GetPoint(1)
    eq(relative,left.frame);near(sparkX,-52.326,'quarter progress spark should follow the left arc')
    near(sparkY,-52.326,'quarter progress spark should follow the left arc')
    eq(left.sparkFrame:IsShown(),true,'positive progress should show its endpoint spark')
    left:SetProgress(.5)
    _,_,_,sparkX,sparkY=left.sparkFrame:GetPoint(1)
    near(sparkX,-74,'half progress spark should sit at the leftmost point')
    near(sparkY,0,'half progress spark should sit at the leftmost point')
    left:SetProgress(.75)
    _,_,_,sparkX,sparkY=left.sparkFrame:GetPoint(1)
    near(sparkX,-52.326,'three-quarter progress spark should follow the left arc')
    near(sparkY,52.326,'three-quarter progress spark should follow the left arc')
    left:SetProgress(1)
    _,_,_,sparkX,sparkY=left.sparkFrame:GetPoint(1)
    near(sparkX,0,'full progress spark should reach the top of the left arc')
    near(sparkY,74,'full progress spark should reach the top of the left arc')
    left:SetProgress(.5)
    left:SetColor(.1,.2,.3,1)
    near(left.sparkTexture.vertexColor[1],.20,'spark tint should be a brighter version of fill color')
    near(left.sparkTexture.vertexColor[2],.32)
    near(left.sparkTexture.vertexColor[3],.44)
    eq(left.sparkTexture.vertexColor[4],.7,'additive spark intensity should stay subtle')
    eq(left.fill.value,.5,'StatusBar:SetValue should drive true angular progress')
    eq(left.fill.statusBarColor[1],.1)
    left:SetTrackColor(8/255,12/255,20/255,.96)
    near(left.track.statusBarColor[1],8/255,'the XP track should retain its dark state tint')
    near(left.track.statusBarColor[2],12/255)
    near(left.track.statusBarColor[3],20/255)
    near(left.track.statusBarColor[4],.96,'the XP track should apply its own opacity')
    assert(left.track:GetFrameLevel()<left.fill:GetFrameLevel(),
        'the full background track should render behind the other XP layers')
    assert(left.track:GetFrameLevel()<left.reserve:GetFrameLevel() and left.reserve:GetFrameLevel()<left.fill:GetFrameLevel(),
        'the rested reserve should render between the base track and current XP fill')
    left:Hide();eq(left.sparkFrame:IsShown(),false,'hiding an arc explicitly hides its spark')
    left:Show();eq(left.sparkFrame:IsShown(),true,'showing a progressed arc restores its spark')
    left:SetGeometry(150,150,6,-2)
    assert(left.fill.statusBarTexture:find('RadialStatusTaper03Left.tga',1,true),
        'resizing should preserve the XP-only side mask')
    left:SetGeometry(150,150,20,-2)
    assert(left.fill.statusBarTexture:find('RadialStatusTaper10',1,true),'the radial thickness range should reach twenty pixels')
    near(left.track:GetWidth(),left.fill:GetWidth(),'track and fill must use identical dimensions')
    near(left.track:GetWidth(),left.reserve:GetWidth(),'track and reserve must use identical dimensions')
    eq(left.sparkFrame:GetWidth(),16,'the spark should stay compact at maximum bar thickness')
    _,_,_,sparkX,sparkY=left.sparkFrame:GetPoint(1)
    near(sparkX,-75,'spark position should follow bar geometry changes')
    near(sparkY,0,'spark position should follow bar geometry changes')
    local visibleOuterRadius=left.fill:GetWidth()*0.498
    assert(math.abs(visibleOuterRadius-(73+20))<0.1,'the maximum radial width should extend twenty pixels outward from the minimap')
    local right=module:CreateArc(parent,'rep',math.pi,-math.pi,true,'right')
    eq(right.reserve,nil,'reputation should not create an unnecessary rested layer')
    eq(right.track:GetStatusBarTexture().radialStart,0,'right arc should begin at the bottom')
    eq(right.track:GetStatusBarTexture().radialEnd,.5,'right arc should end at the top')
    eq(right.track:GetStatusBarTexture().radialReverse,true,'right arc should fill counterclockwise')
    assert(right.fill.statusBarTexture:find('RadialStatusTaper02Right.tga',1,true),
        'reputation should use the right-half alpha mask')
    right:SetGeometry(150,150,4,-2)
    right:SetColor(0,.6,.1,1)
    right:SetProgress(.25);eq(right.fill.value,.25,'reputation should progress independently')
    local _,relative,_,sparkX,sparkY=right.sparkFrame:GetPoint(1)
    eq(relative,right.frame);near(sparkX,52.326,'reputation spark should follow the right arc')
    near(sparkY,-52.326,'reputation spark should follow the right arc')
    local full=module:CreateArc(parent,'xp',0,math.pi*2,true)
    assert(full.fill.statusBarTexture:find('RadialStatusTaper02.tga',1,true),
        'full-ring layouts should continue to use the existing unmasked texture')
    assert(not full.fill.statusBarTexture:find('Left',1,true) and not full.fill.statusBarTexture:find('Right',1,true),
        'full-ring layouts must not use a half-specific mask')
    local mask=io.open('Media/RadialStatusTaper04.tga','rb')
    assert(mask,'the native tapered mask asset should be packaged')
    mask:close()
    for _,path in ipairs({'Media/RadialStatusTaper04Left.tga','Media/RadialStatusTaper04Right.tga',
        'Media/RadialStatusSpark.tga'}) do
        local asset=io.open(path,'rb')
        assert(asset,path..' should be packaged')
        asset:close()
    end

    local oldEnum=Enum
    Enum=nil
    nativeStatusBarRadialAvailable=false
    local fallback=module:CreateArc(parent,'xp',math.pi,math.pi,true)
    eq(fallback.mode,'segments','unsupported native rendering should use the compatibility fallback')
    eq(#fallback.fillSegments,256)
    Enum=oldEnum
    nativeStatusBarRadialAvailable=true
end)
test('radial host watcher hooks the parent Frame instead of a portrait Texture',function()
    local module=assert(ns.modules.statusBars)
    local portrait=PlayerFrame.PlayerFrameContainer.PlayerPortrait
    PlayerFrame.PlayerFrameContainer:SetFrameLevel(20)
    local layout=module:CreatePlayerFrameLayout()
    eq(portrait:GetObjectType(),'Texture')
    eq(portrait.scripts.OnSizeChanged,nil,'textures do not receive frame scripts')
    assert(PlayerFrame.PlayerFrameContainer.scripts.OnSizeChanged,'the parent Frame tracks portrait geometry changes')
    assert(layout.frame,'the radial layout can be created around a texture host safely')
    eq(layout.frame:GetFrameLevel(),18,'the overlay reads its drawing level from the Texture parent Frame')
end)
test('radial status layouts anchor to their hosts and constrain tooltip hit regions',function()
    local module=assert(ns.modules.statusBars)
    assert(type(module.CreateMinimapLayout)=='function' and type(module.CreatePlayerFrameLayout)=='function',
        'both host layouts should be available')
    local settings={radialEnabled=true,layout='minimap',playerFrameStat='xp',thickness=4,radiusOffset=-2}
    module.settings=settings
    Minimap:SetFrameLevel(20);Minimap:SetFrameStrata('MEDIUM')
    local minimap=module:CreateMinimapLayout()
    assert(minimap.xpArc and minimap.repArc,'minimap layout should own separate XP and reputation arcs')
    eq(minimap.xpArc.startAngle,math.pi);eq(minimap.xpArc.sweepAngle,math.pi,'XP should wrap along the left half')
    eq(minimap.repArc.startAngle,math.pi);eq(minimap.repArc.sweepAngle,-math.pi,'reputation should grow counterclockwise up the right half')
    eq(minimap.xpArc.mode,'statusbar-radial','XP should use the native radial StatusBar renderer')
    eq(minimap.repArc.mode,'statusbar-radial','reputation should use an independent native radial StatusBar')
    assert(minimap.xpArc.fill.statusBarTexture:find('RadialStatusTaper02Left.tga',1,true),
        'XP track and fill must use a texture constrained to the left half')
    assert(minimap.repArc.fill.statusBarTexture:find('RadialStatusTaper02Right.tga',1,true),
        'reputation track and fill must use a texture constrained to the right half')
    eq(minimap.xpArc.track.statusBarTexture,minimap.xpArc.fill.statusBarTexture,
        'every XP layer should use the same left-only alpha mask')
    eq(minimap.xpArc.reserve.statusBarTexture,minimap.xpArc.fill.statusBarTexture,
        'the rested reserve must not escape the left-only alpha mask')
    eq(minimap.repArc.track.statusBarTexture,minimap.repArc.fill.statusBarTexture,
        'both reputation layers should use the same right-only alpha mask')
    eq(minimap.xpArc.sparkFrame:IsShown(),false,'zero XP progress has no endpoint spark')
    eq(minimap.repArc.sparkFrame:IsShown(),false,'zero reputation progress has no endpoint spark')
    eq(minimap.xpArc.fill:GetStatusBarTexture().radialStart,0)
    eq(minimap.repArc.fill:GetStatusBarTexture().radialStart,0)
    eq(minimap.repArc.fill:GetStatusBarTexture().radialEnd,.5)
    eq(minimap.repArc.fill:GetStatusBarTexture().radialReverse,true)
    module:Refresh()
    eq(minimap.xpArc.sparkFrame:IsShown(),true,'available XP state places the spark at current progress')
    eq(minimap.repArc.sparkFrame:IsShown(),true,'the reputation spark appears at positive current progress')
    eq(minimap.frame:IsShown(),true)
    eq(minimap.frame.mouseEnabled,false,'the visual overlay itself must not intercept map clicks')
    eq(minimap.frame.frameStrata,'BACKGROUND','the ring should render behind the minimap border by default')
    assert(minimap.frame:GetFrameLevel()<Minimap:GetFrameLevel(),'the ring frame should sit behind the minimap')
    assert(minimap.xpArc.frame:GetFrameLevel()<Minimap:GetFrameLevel(),
        'the arc texture frame should also stay below the minimap')
    eq(#minimap.xpHits,48);eq(#minimap.repHits,48,'each half arc should have continuous hover coverage')
    for _,hit in ipairs(minimap.xpHits) do
        eq(hit:GetFrameStrata(),'MEDIUM','hover targets should be above the minimap even when the artwork is behind it')
        assert(hit:GetFrameLevel()>Minimap:GetFrameLevel(),'hover targets should win over the minimap mouse region')
    end
    for _,hit in ipairs(minimap.repHits) do
        eq(hit:GetFrameStrata(),'MEDIUM','reputation hover targets should use the interactive strata too')
    end
    for _,hit in ipairs(minimap.xpHits) do
        local _,_,_,x,y=hit:GetPoint(1)
        assert(math.sqrt(x*x+y*y)>=Minimap:GetWidth()/2-.01,'minimap hover targets should touch the minimap edge')
        assert(math.abs(math.sqrt(x*x+y*y)-(Minimap:GetWidth()/2+settings.radiusOffset+settings.thickness/2))<.01,
            'minimap hover targets should follow the centerline of the visible ring')
        assert(hit:GetWidth()>=8 and hit:GetHeight()>=8,'hover regions should cover adjacent points along the arc')
    end
    local xpHit=minimap.xpHits[1]
    xpHit.scripts.OnEnter(xpHit)
    eq(GameTooltip.shown,true);eq(GameTooltip.title,'Experience')
    assert(GameTooltip.lines[1]:find('1500 / 2000',1,true),'XP hover shows current and required XP')
    assert(GameTooltip.lines[2]:find('500',1,true),'XP hover shows rested XP')
    xpHit.scripts.OnLeave(xpHit);eq(GameTooltip.shown,false)
    local oldXP,oldMax,oldRested=UnitXP,UnitXPMax,GetXPExhaustion
    UnitXP=function() return 5769 end;UnitXPMax=function() return 36400 end;GetXPExhaustion=function() return 2000 end
    module:Refresh()
    eq(minimap.xpArc.sparkFrame:IsShown(),true,'the XP spark appears at positive current progress')
    eq(minimap.repArc.sparkFrame:IsShown(),true,'the reputation spark remains at positive current progress')
    near(minimap.xpArc.track.statusBarColor[1],8/255,'the rested track should be nearly black blue')
    near(minimap.xpArc.track.statusBarColor[2],12/255)
    near(minimap.xpArc.track.statusBarColor[3],20/255)
    near(minimap.xpArc.track.statusBarColor[4],.96,'the XP track should apply its own opacity')
    eq(minimap.xpArc.reserve:IsShown(),true,'the radial XP bar should show the rested amount ahead of current XP')
    near(minimap.xpArc.fill.value,5769/36400,'the earned layer should end at approximately 15.85%')
    near(minimap.xpArc.reserve.value,7769/36400,'the reserve layer should end at approximately 21.34%, not 100%')
    near(minimap.xpArc.reserve:GetStatusBarTexture().radialStart,0,'rested and earned layers share a fixed angular start')
    near(minimap.xpArc.reserve:GetStatusBarTexture().radialEnd,.5,'rested and earned layers share a fixed angular end')
    GetXPExhaustion=function() return 0 end
    module:Refresh()
    near(minimap.xpArc.track.statusBarColor[1],18/255,'the track should switch to nearly black purple when rested XP is gone')
    near(minimap.xpArc.track.statusBarColor[2],10/255)
    near(minimap.xpArc.track.statusBarColor[3],24/255)
    near(minimap.xpArc.track.statusBarColor[4],.96)
    eq(minimap.xpArc.reserve:IsShown(),false,'the rested overlay should disappear when rested XP is zero')
    UnitXP,UnitXPMax,GetXPExhaustion=oldXP,oldMax,oldRested
    local repHit=minimap.repHits[1]
    repHit.scripts.OnEnter(repHit)
    eq(GameTooltip.title,'Test Faction');assert(GameTooltip.lines[1]:find('Standing 5',1,true));assert(GameTooltip.lines[2]:find('2250 / 3000',1,true))

    Minimap:Hide();module:Refresh();eq(minimap.frame:IsShown(),false,'hidden host hides its arcs')
    eq(minimap.xpArc.sparkFrame:IsShown(),false,'hidden minimap layout explicitly hides the XP spark')
    eq(minimap.repArc.sparkFrame:IsShown(),false,'hidden minimap layout explicitly hides the reputation spark')
    Minimap:Show();module:Refresh();eq(minimap.frame:IsShown(),true,'shown host restores its arcs')
    local priorWidth=minimap.frame:GetWidth()
    local priorBarDiameter=minimap.xpArc.fill:GetWidth()
    Minimap:SetSize(180,180)
    eq(minimap.frame:GetWidth(),180,'overlay geometry follows live minimap dimensions');assert(priorWidth~=180)
    assert(priorBarDiameter~=minimap.xpArc.fill:GetWidth(),'native radial bars should recalculate with host size')
    local oldMinimap=Minimap;Minimap=nil;module:Refresh()
    eq(minimap.frame:IsShown(),false,'missing minimap hides the overlay instead of using a stale host')
    Minimap=oldMinimap;module:Refresh()

    settings.layout='playerFrame';settings.playerFrameStat='reputation'
    local portrait=module:CreatePlayerFrameLayout()
    eq(portrait.arc.startAngle,0);eq(portrait.arc.sweepAngle,math.pi*2,'portrait layout uses a full ring')
    module:Refresh();eq(portrait.frame:IsShown(),true);eq(portrait.arc.kind,'rep')
    eq(#portrait.hits,96,'the full portrait ring should have continuous hover coverage')
    eq(portrait.arc.trackSegments[1]:GetHeight(),portrait.arc.trackSegments[128]:GetHeight(),
        'the portrait ring should remain evenly thick all around')
    for _,hit in ipairs(portrait.hits) do
        local _,_,_,x,y=hit:GetPoint(1)
        assert(math.sqrt(x*x+y*y)>=PlayerFrame.PlayerFrameContainer.PlayerPortrait:GetWidth()/2-.01,'portrait hover targets should touch the portrait border')
    end
    PlayerFrame.PlayerFrameContainer.PlayerPortrait:Hide();module:Refresh();eq(portrait.frame:IsShown(),false,'hidden portrait hides its ring')
    PlayerFrame.PlayerFrameContainer.PlayerPortrait:Show();module:Refresh();eq(portrait.frame:IsShown(),true,'visible portrait restores its ring')
    PlayerFrame:Hide();eq(portrait.frame:IsShown(),false,'hiding the Blizzard PlayerFrame root immediately hides its ring')
    PlayerFrame:Show();eq(portrait.frame:IsShown(),true,'showing the Blizzard PlayerFrame root restores its ring')
    settings.radialEnabled=false;module:Refresh()
    eq(minimap.xpArc.sparkFrame:IsShown(),false,'disabling radial bars hides the XP spark')
    eq(minimap.repArc.sparkFrame:IsShown(),false,'disabling radial bars hides the reputation spark')
    eq(portrait.arc.sparkFrame:IsShown(),false,'disabling radial bars hides the portrait spark')
end)
test('radial status bars are opt-in and preserve Blizzard native bars',function()
    local settings=ns:GetSettings('statusBars')
    eq(settings.radialEnabled,false,'existing saved values must not opt in to the new feature')
    eq(settings.radiusOffset,-2,'the minimap arc default should be slightly inset against its border')
    eq(settings.strata,'BACKGROUND','the bars should default behind the minimap')
    eq(settings.enabled,true,'legacy settings may remain stored but are ignored')
    local module=assert(ns.modules.statusBars)
    eq(MainStatusTrackingBarContainer:GetWidth(),571)
    eq(MainStatusTrackingBarContainer:GetHeight(),16)
    eq(MainMenuExpBar:GetWidth(),571);eq(MainMenuExpBar:GetHeight(),16)
    eq(MainMenuExpBar.StatusBar:GetWidth(),571);eq(MainMenuExpBar.StatusBar:GetHeight(),8)
    eq(MainMenuExpBar:GetAlpha(),1);eq(ReputationWatchBar:GetAlpha(),1)
    eq(SecondaryStatusTrackingBarContainer:GetAlpha(),1)
    eq(MainMenuExpBar.OverlayFrame.Text:GetAlpha(),1,'native XP text alpha is untouched')
    eq(MainMenuExpBar:GetParent(),MainStatusTrackingBarContainer)
    eq(ReputationWatchBar:GetParent(),SecondaryStatusTrackingBarContainer)
    eq(table.concat(MainMenuExpBar.StatusBar.statusBarColor,','),'0,0.39,0.88,1')
    assert(not module.xpReplica and not module.replica and not module.xpOverlay,
        'radial overlays must not create horizontal replica/text layers')
    ns:SetSetting('statusBars','radialEnabled',true)
    eq(module.minimapLayout.frame:IsShown(),true)
    eq(MainMenuExpBar:GetWidth(),571);eq(MainMenuExpBar.StatusBar:GetWidth(),571)
    eq(MainMenuExpBar:GetAlpha(),1);eq(ReputationWatchBar:GetAlpha(),1)
    ns:SetSetting('statusBars','layout','playerFrame')
    eq(module.minimapLayout.frame:IsShown(),false)
    eq(module.playerFrameLayout.frame:IsShown(),true)
    ns:SetSetting('statusBars','playerFrameStat','reputation')
    eq(module.playerFrameLayout.arc.kind,'rep')
    local _,_,_,oldHitX,oldHitY=module.playerFrameLayout.hits[1]:GetPoint(1)
    ns:SetSetting('statusBars','thickness',8)
    ns:SetSetting('statusBars','radiusOffset',9)
    eq(module.playerFrameLayout.arc.fillSegments[1]:GetHeight(),8,'ring thickness remains consistent around the full arc')
    ns:SetSetting('statusBars','strata','HIGH')
    eq(module.playerFrameLayout.frame:GetFrameStrata(),'HIGH','strata changes should apply live to the selected layout')
    eq(module.playerFrameLayout.arc.frame:GetFrameStrata(),'HIGH','arc textures should inherit the selected strata')
    local _,_,_,newHitX,newHitY=module.playerFrameLayout.hits[1]:GetPoint(1)
    assert(math.sqrt(newHitX*newHitX+newHitY*newHitY)>math.sqrt(oldHitX*oldHitX+oldHitY*oldHitY),
        'positive radius offset moves hover targets outward live')
    ns:SetSetting('statusBars','radialEnabled',false)
    eq(module.playerFrameLayout.frame:IsShown(),false)
end)
test('native XP and reputation containers hide only while radial bars are enabled',function()
    local settings=ns:GetSettings('statusBars')
    local module=assert(ns.modules.statusBars)
    assert(type(module.UpdateNativeBarVisibility)=='function','the status bar module should manage native container visibility')
    eq(settings.hideNativeBars,false,'native bars should remain visible by default')
    ns:SetSetting('statusBars','radialEnabled',false)
    MainStatusTrackingBarContainer:SetAlpha(.72)
    SecondaryStatusTrackingBarContainer:SetAlpha(.55)
    ns:SetSetting('statusBars','hideNativeBars',true)
    eq(MainStatusTrackingBarContainer:GetAlpha(),.72,'the hide option alone must not hide bars when radial bars are disabled')
    eq(SecondaryStatusTrackingBarContainer:GetAlpha(),.55)
    ns:SetSetting('statusBars','radialEnabled',true)
    eq(MainStatusTrackingBarContainer:GetAlpha(),0,'enabling radial bars applies native XP container hiding')
    eq(SecondaryStatusTrackingBarContainer:GetAlpha(),0,'enabling radial bars applies native reputation container hiding')
    StatusTrackingBarManager:UpdateBarsShown()
    eq(MainStatusTrackingBarContainer:GetAlpha(),0,'Blizzard bar refreshes should not undo the hide option')
    eq(SecondaryStatusTrackingBarContainer:GetAlpha(),0)
    ns:SetSetting('statusBars','hideNativeBars',false)
    eq(MainStatusTrackingBarContainer:GetAlpha(),.72,'unchecking should restore the native XP container alpha')
    eq(SecondaryStatusTrackingBarContainer:GetAlpha(),.55,'unchecking should restore the native reputation container alpha')
    ns:SetSetting('statusBars','hideNativeBars',true)
    ns:SetSetting('statusBars','radialEnabled',false)
    eq(MainStatusTrackingBarContainer:GetAlpha(),.72,'disabling radial bars should restore native XP automatically')
    eq(SecondaryStatusTrackingBarContainer:GetAlpha(),.55,'disabling radial bars should restore native reputation automatically')
    ns:SetSetting('statusBars','hideNativeBars',false)
    MainStatusTrackingBarContainer:SetAlpha(1)
    SecondaryStatusTrackingBarContainer:SetAlpha(1)
end)
test('radial status updates coalesce bursts without polling',function()
    local module=assert(ns.modules.statusBars)
    local original=module.Refresh
    local refreshes=0
    module.Refresh=function(self) refreshes=refreshes+1;return original(self) end
    event('PLAYER_XP_UPDATE');event('UPDATE_EXHAUSTION');event('UPDATE_FACTION')
    eq(refreshes,0,'event bursts should defer to one scheduled update')
    flush()
    eq(refreshes,1,'related status events should coalesce into one refresh')
    module.Refresh=original
    assert(not module.events.scripts.OnUpdate,'status updates must not poll each frame')
end)
test('fpsCounterUsesLibEditModeAndPersistsPositionsByLayout',function()
    local edit=assert(ns.modules.editModeTweaks,'Edit Mode Tweaks must register its module')
    eq(ns:GetSettings('editModeTweaks').fpsInEditMode,true)
    assert(editModeLib.frameSelections[edit.fpsHandle],'register a transparent placement helper with LibEditMode')
    eq(editModeLib.frameNames[edit.fpsHandle],'FPS Counter')
    eq(edit.fpsHandle:GetWidth(),74,'the FPS drag selection should use the requested total width')
    eq(edit.fpsHandle:GetHeight(),FramerateFrame:GetHeight()+8,'the drag selection should include vertical padding')
    local fpsDefault=editModeLib.defaultPositions[edit.fpsHandle]
    assert(fpsDefault and fpsDefault.point and
        type(fpsDefault.x)=='number' and type(fpsDefault.y)=='number',
        'an unsaved layout needs a valid position')
    editModeLib.callbacks.layout('Modern',1)
    editModeLib.positionCallbacks[edit.fpsHandle](edit.fpsHandle,'Modern','TOP',42,-28)
    editModeLib.callbacks.layout('Classic',2)
    local classic={edit.fpsHandle:GetPoint(1)}
    eq(classic[1],fpsDefault.point,'new layouts should start at the default point')
    editModeLib.positionCallbacks[edit.fpsHandle](edit.fpsHandle,'Classic','BOTTOM',18,25)
    editModeLib.callbacks.layout('Modern',1)
    local modern={edit.fpsHandle:GetPoint(1)}
    eq(modern[1],'TOP');eq(modern[4],42);eq(modern[5],-28)
    eq(ns:GetSettings('editModeTweaks').positions.Modern.y,-28)
end)
test('fpsHandleMenuProvidesPerCounterSnappingToggle',function()
    local edit=assert(ns.modules.editModeTweaks)
    local settings=editModeLib.frameSettings and editModeLib.frameSettings[edit.fpsHandle]
    local setting
    for _,entry in ipairs(settings or {}) do if entry.name=='Snap to Blizzard frames' then setting=entry end end
    assert(setting,'the FPS handle menu should expose its snap preference')
    eq(setting.kind,'checkbox')
    eq(setting.name,'Snap to Blizzard frames')
    eq(setting.default,true)
    eq(setting.get('Modern'),true,'snapping should be enabled by default')
    setting.set('Modern',false,false)
    eq(ns:GetSettings('editModeTweaks').snapFPSHandle,false,'the handle menu should control this counter only')
    setting.set('Modern',true,false)
end)
test('fpsHandleMenuOpensTheRelatedZTweaksSettingsPage',function()
    local edit=assert(ns.modules.editModeTweaks)
    local buttons=editModeLib.frameButtons and editModeLib.frameButtons[edit.fpsHandle]
    assert(buttons and #buttons==1,'the FPS handle menu should provide a zTweaks settings shortcut')
    eq(buttons[1].text,'Open zTweaks Settings')
    openedCategory=nil
    buttons[1].click()
    eq(openedCategory,'Edit Mode Tweaks','the shortcut should open the FPS counter settings category')
end)
test('fpsHandleMenuExposesLiveSizeAndScaleControls',function()
    local edit=assert(ns.modules.editModeTweaks)
    local settings=editModeLib.frameSettings and editModeLib.frameSettings[edit.fpsHandle]
    local found={}
    for _,setting in ipairs(settings or {}) do found[setting.name]=setting end
    assert(found['Handle Scale'] and found['Handle Width'] and found['Handle Height'],
        'the FPS handle menu should expose scale, width, and height sliders')
    eq(found['Handle Scale'].kind,'slider')
    found['Handle Scale'].set('Modern',1.25,false)
    eq(edit.fpsHandle.scale,1.25,'scale changes should apply to the handle immediately')
    found['Handle Width'].set('Modern',210,false)
    eq(edit.fpsHandle:GetWidth(),210,'width changes should apply to the handle immediately')
    found['Handle Height'].set('Modern',36,false)
    eq(edit.fpsHandle:GetHeight(),36,'height changes should apply to the handle immediately')
    found['Handle Scale'].set('Modern',1,false)
    found['Handle Width'].set('Modern',74,false)
    found['Handle Height'].set('Modern',FramerateFrame:GetHeight()+8,false)
end)
test('legacyFpsWidthAndFadeOpacitySettingsAreMigrated',function()
    local edit=assert(ns.modules.editModeTweaks)
    local settings=edit.settings
    settings.fpsHandleWidth=FramerateFrame:GetWidth()+74
    settings.fadeOpacity=.62
    settings.fadeActionBarsOpacity=.30
    settings.fadeMicroMenuOpacity=.30
    settings.fadeBagBarOpacity=.30
    edit:MigrateLegacySettings()
    eq(settings.fpsHandleWidth,74,'the old extra-padding width should migrate to the requested total width')
    eq(settings.fadeActionBarsOpacity,.62)
    eq(settings.fadeMicroMenuOpacity,.62)
    eq(settings.fadeBagBarOpacity,.62)
    eq(settings.fadeOpacity,nil,'the obsolete shared opacity should be removed')
    settings.fpsHandleWidth=74
    settings.fadeActionBarsOpacity=.30
    settings.fadeMicroMenuOpacity=.30
    settings.fadeBagBarOpacity=.30
end)
test('fpsHandleSnapsItsPaddedEdgesToNearbyBlizzardFrames',function()
    local edit=assert(ns.modules.editModeTweaks)
    edit.activeLayout='Modern'
    edit.settings.positions.Modern={point='CENTER',x=0,y=0}
    edit:SetFramePosition(edit.fpsHandle,edit.settings.positions.Modern)
    local oldManager=EditModeManagerFrame
    local candidateSelection={
        IsShown=function() return true end,
        GetLeft=function() return 250 end,
        GetRight=function() return 350 end,
        GetBottom=function() return 190 end,
        GetTop=function() return 240 end,
    }
    local candidate={Selection=candidateSelection,IsVisible=function() return true end}
    EditModeManagerFrame={
        registeredSystemFrames={candidate},
        IsSnapEnabled=function() return true end,
    }
    edit.fpsHandle.GetLeft=function() return 100 end
    edit.fpsHandle.GetRight=function() return 244 end
    edit.fpsHandle.GetBottom=function() return 200 end
    edit.fpsHandle.GetTop=function() return 228 end
    local selection=editModeLib.frameSelections[edit.fpsHandle]
    assert(selection and selection.scripts.OnDragStop,'LibEditMode selection should snap on drag release')
    selection.scripts.OnDragStop(selection)
    local point,_,_,x=edit.fpsHandle:GetPoint(1)
    eq(point,'CENTER');eq(x,2,'horizontal snapping should preserve a four-pixel gap between selection edges')
    eq(ns:GetSettings('editModeTweaks').positions.Modern.x,2,'the spaced snap position should be saved to the active layout')

    edit.fpsHandle.GetLeft=function() return 300 end
    edit.fpsHandle.GetRight=function() return 400 end
    edit.fpsHandle.GetBottom=function() return 100 end
    edit.fpsHandle.GetTop=function() return 128 end
    candidateSelection.GetLeft=function() return 350 end
    candidateSelection.GetRight=function() return 450 end
    candidateSelection.GetBottom=function() return 50 end
    candidateSelection.GetTop=function() return 94 end
    edit:SetFramePosition(edit.fpsHandle,{point='CENTER',x=0,y=0})
    selection.scripts.OnDragStop(selection)
    local _,_,_,verticalX,verticalY=edit.fpsHandle:GetPoint(1)
    eq(verticalX,0)
    eq(verticalY,-2,'vertical snapping should preserve the same four-pixel gap')

    edit.settings.snapFPSHandle=false
    edit:SetFramePosition(edit.fpsHandle,{point='CENTER',x=80,y=-28})
    selection.scripts.OnDragStop(selection)
    local _,_,_,unsnappedCounterX=edit.fpsHandle:GetPoint(1)
    eq(unsnappedCounterX,80,'the FPS handle menu should disable snapping for this counter')

    edit.settings.snapFPSHandle=true
    EditModeManagerFrame.IsSnapEnabled=function() return false end
    editModeLib.callbacks.layout('Modern',1)
    edit.fpsHandle.ClearAllPoints(edit.fpsHandle)
    edit.fpsHandle.SetPoint(edit.fpsHandle,'TOP',UIParent,'TOP',80,-28)
    selection.scripts.OnDragStop(selection)
    local _,_,_,unsnappedX=edit.fpsHandle:GetPoint(1)
    eq(unsnappedX,80,'disabling Blizzard snapping should leave the dragged handle where it was released')
    EditModeManagerFrame=oldManager
end)
test('fpsHandleVisibilityFollowsSettingEditModeAndCounterVisibility',function()
    local edit=assert(ns.modules.editModeTweaks)
    FramerateFrame:Show()
    editModeLib.editing=true;editModeLib.callbacks.enter()
    eq(edit.fpsHandle:IsShown(),true)
    ns:SetSetting('editModeTweaks','fpsInEditMode',false)
    eq(edit.fpsHandle:IsShown(),false)
    ns:SetSetting('editModeTweaks','fpsInEditMode',true)
    eq(edit.fpsHandle:IsShown(),true)
    editModeLib.editing=false;editModeLib.callbacks.exit()
    eq(edit.fpsHandle:IsShown(),false)
    editModeLib.editing=true;editModeLib.callbacks.enter()
    FramerateFrame:Hide()
    eq(edit.fpsHandle:IsShown(),false)
end)
test('fpsCounterHandlesHiddenStartupAndLaterShow',function()
    local edit=assert(ns.modules.editModeTweaks)
    eq(edit.fpsHandle:IsShown(),false,'hidden counter at login should not show a handle')
    FramerateFrame:Show()
    eq(edit.fpsHandle:IsShown(),true,'counter shown later should gain its Edit Mode handle')
    FramerateFrame:Hide()
    eq(edit.fpsHandle:IsShown(),false)
    editModeLib.editing=false;editModeLib.callbacks.exit()
end)
test('fpsCounterFallsBackToShiftDragWhenLibEditModeIsUnavailable',function()
    local oldFrame,oldLibrary=FramerateFrame,ns.LibEditMode
    local oldRoots={}
    for _,name in ipairs({'MainActionBar','MultiBarBottomLeft','MultiBarBottomRight','MultiBarLeft','MultiBarRight','MultiBar5','MultiBar6','MultiBar7','PetActionBar','StanceBar','PossessActionBar','TotemFrame','OverrideActionBar','ExtraAbilityContainer','ZoneAbilityFrame','MicroMenu','MicroMenuContainer','BagsBar'}) do
        oldRoots[name]=_G[name];_G[name]=nil
    end
    local fallbackFrame=frame('FramerateFallbackFrame',UIParent)
    fallbackFrame:SetSize(110,18);fallbackFrame:SetPoint('CENTER',UIParent,'CENTER',70,36)
    FramerateFrame=fallbackFrame;_G.FramerateFrame=fallbackFrame
    local fallbackNS={LibEditMode=nil,settings={fpsInEditMode=true,fadeActionBars=false,fadeMicroMenu=false,fadeBagBar=false,fadeOpacity=.30,positions={}},modules={}}
    function fallbackNS:RegisterModule(key,module,defaults) self.modules[key]=module;self.defaults=defaults end
    function fallbackNS:GetSettings() return self.settings end
    local chunk=assert(loadfile(root..'/Modules/EditModeTweaks.lua'))
    chunk('zTweaks',fallbackNS)
    fallbackNS.modules.editModeTweaks:Initialize()
    eq(fallbackNS.modules.editModeTweaks.fpsEditModeAvailable,false)
    eq(fallbackFrame.dragButtons[1],'LeftButton')
    IsShiftKeyDown=function() return false end
    fallbackFrame.scripts.OnDragStart(fallbackFrame)
    eq(fallbackFrame.moving,nil,'the fallback must ignore ordinary drags')
    IsShiftKeyDown=function() return true end
    fallbackFrame.scripts.OnDragStart(fallbackFrame)
    eq(fallbackFrame.moving,true,'Shift-drag should move the native FPS frame')
    fallbackFrame.scripts.OnDragStop(fallbackFrame)
    eq(fallbackFrame.moving,false)
    fallbackNS.settings.fpsInEditMode=false
    fallbackFrame.moving=false
    fallbackFrame.scripts.OnDragStart(fallbackFrame)
    eq(fallbackFrame.moving,false,'disabling the FPS placement option should disable the fallback too')
    FramerateFrame=oldFrame;_G.FramerateFrame=oldFrame;ns.LibEditMode=oldLibrary
    for name,root in pairs(oldRoots) do _G[name]=root end
end)
test('fpsCounterFallsBackWithoutEditModeCallbacksWhenRegistrationErrors',function()
    local oldFrame=FramerateFrame
    local oldRoots={}
    for _,name in ipairs({'MainActionBar','MultiBarBottomLeft','MultiBarBottomRight','MultiBarLeft','MultiBarRight','MultiBar5','MultiBar6','MultiBar7','PetActionBar','StanceBar','PossessActionBar','TotemFrame','OverrideActionBar','ExtraAbilityContainer','ZoneAbilityFrame','MicroMenu','MicroMenuContainer','BagsBar'}) do
        oldRoots[name]=_G[name];_G[name]=nil
    end
    local registrationErrorLib={callbacks={}}
    function registrationErrorLib:RegisterCallback(name,callback) self.callbacks[name]=callback end
    function registrationErrorLib:AddFrame() error('simulated registration error') end
    function registrationErrorLib:IsInEditMode() return false end
    function registrationErrorLib:GetActiveLayoutName() return 'Modern' end
    local errorFrame=frame('FramerateRegistrationErrorFrame',UIParent)
    errorFrame:SetSize(100,18);errorFrame:SetPoint('CENTER',UIParent,'CENTER',0,0)
    FramerateFrame=errorFrame;_G.FramerateFrame=errorFrame
    local errorSettings={fpsInEditMode=true,fadeActionBars=false,fadeMicroMenu=false,fadeBagBar=false,fadeOpacity=.30,positions={}}
    local errorNS={LibEditMode=registrationErrorLib,settings=errorSettings,modules={}}
    function errorNS:RegisterModule(key,module,defaults) self.modules[key]=module;self.defaults=defaults end
    function errorNS:GetSettings() return self.settings end
    assert(loadfile(root..'/Modules/EditModeTweaks.lua'))('zTweaks',errorNS)
    errorNS.modules.editModeTweaks:Initialize()
    eq(errorNS.modules.editModeTweaks.fpsEditModeAvailable,false)
    eq(next(registrationErrorLib.callbacks),nil,'failed frame registration should leave no Edit Mode callbacks')
    eq(errorFrame.dragButtons[1],'LeftButton','a failed registration should enable the Shift-drag fallback')
    FramerateFrame=oldFrame;_G.FramerateFrame=oldFrame
    for name,root in pairs(oldRoots) do _G[name]=root end
end)
test('fadeGroupsDefaultOffAndRestoreOriginalAlpha',function()
    local edit=assert(ns.modules.editModeTweaks)
    eq(ns:GetSettings('editModeTweaks').fadeActionBars,false)
    eq(ns:GetSettings('editModeTweaks').fadeMicroMenu,false)
    eq(ns:GetSettings('editModeTweaks').fadeBagBar,false)
    eq(MainActionBar:GetAlpha(),.85);eq(MicroMenu:GetAlpha(),.9);eq(BagsBar:GetAlpha(),.75)
    local actionTarget=edit.fadeTargets['action:MainActionBar']
    assert(not actionTarget.hooked[actionButtonOne] and not actionButtonOne:GetScript('OnEnter'),
        'disabled action bars should not receive mouseover hooks')
    ns:SetSetting('editModeTweaks','fadeActionBarsOpacity',.6)
    ns:SetSetting('editModeTweaks','fadeMicroMenuOpacity',.45)
    ns:SetSetting('editModeTweaks','fadeBagBarOpacity',.2)
    ns:SetSetting('editModeTweaks','fadeActionBars',true)
    assert(actionTarget.hooked[actionButtonOne] and actionButtonOne:GetScript('OnEnter'),
        'enabling action bar fading should install its mouseover hooks')
    eq(MainActionBar:GetAlpha(),.6);eq(MultiBarBottomLeft:GetAlpha(),.6)
    ns:SetSetting('editModeTweaks','fadeMicroMenu',true)
    ns:SetSetting('editModeTweaks','fadeBagBar',true)
    eq(MainActionBar:GetAlpha(),.6);eq(MicroMenu:GetAlpha(),.45);eq(BagsBar:GetAlpha(),.2)
    ns:SetSetting('editModeTweaks','fadeActionBars',false)
    eq(MainActionBar:GetAlpha(),.85);eq(MultiBarBottomLeft:GetAlpha(),.65)
    local writesAfterDisable=MainActionBar.alphaWrites or 0
    actionButtonOne.mouseOver=true;actionButtonOne.scripts.OnEnter(actionButtonOne)
    actionButtonOne.mouseOver=false;actionButtonOne.scripts.OnLeave(actionButtonOne)
    flush()
    eq(MainActionBar:GetAlpha(),.85)
    eq(MainActionBar.alphaWrites or 0,writesAfterDisable,
        'stale hooks should not touch a disabled action bar during pointer movement')
    ns:SetSetting('editModeTweaks','fadeMicroMenu',false)
    ns:SetSetting('editModeTweaks','fadeBagBar',false)
    eq(MicroMenu:GetAlpha(),.9);eq(BagsBar:GetAlpha(),.75)
    ns:SetSetting('editModeTweaks','fadeActionBarsOpacity',.30)
    ns:SetSetting('editModeTweaks','fadeMicroMenuOpacity',.30)
    ns:SetSetting('editModeTweaks','fadeBagBarOpacity',.30)
end)
test('fadeTracksPointerAcrossDescendantButtonsWithoutFlicker',function()
    local edit=assert(ns.modules.editModeTweaks)
    ns:SetSetting('editModeTweaks','fadeActionBars',true)
    actionButtonOne.mouseOver=true;actionButtonOne.scripts.OnEnter(actionButtonOne)
    eq(MainActionBar:GetAlpha(),.85,'hover restores the root alpha')
    actionButtonOne.mouseOver=false;actionButtonOne.scripts.OnLeave(actionButtonOne)
    actionButtonTwo.mouseOver=true;actionButtonTwo.scripts.OnEnter(actionButtonTwo)
    flush()
    eq(MainActionBar:GetAlpha(),.85,'sibling transitions must remain hovered after deferred leave')
    combatLocked=true
    actionButtonTwo.mouseOver=false;actionButtonTwo.scripts.OnLeave(actionButtonTwo)
    flush()
    local target=edit.fadeTargets['action:MainActionBar']
    eq(target.enabled,true,'the action-bar fade setting remains enabled')
    eq(next(target.hovered),nil,'all completed leave events should clear hover state')
    eq(MainActionBar:GetAlpha(),.30,'combat pointer leave should still fade safely')
    combatLocked=false
    ns:SetSetting('editModeTweaks','fadeActionBars',false)
end)
test('fadeActionBarsFadeIndependently',function()
    ns:SetSetting('editModeTweaks','fadeActionBars',true)
    extraActionButton.mouseOver=true;extraActionButton.scripts.OnEnter(extraActionButton)
    eq(MultiBarBottomLeft:GetAlpha(),.65)
    eq(MainActionBar:GetAlpha(),.30,'hovering another bar should not restore this bar')
    extraActionButton.mouseOver=false;extraActionButton.scripts.OnLeave(extraActionButton);flush()
    eq(MultiBarBottomLeft:GetAlpha(),.30)
    ns:SetSetting('editModeTweaks','fadeActionBars',false)
end)
test('fadeSkipsMissingRootsAndPreservesClickScripts',function()
    local edit=assert(ns.modules.editModeTweaks)
    ns:SetSetting('editModeTweaks','fadeActionBars',true)
    actionButtonOne.mouseOver=true;actionButtonOne.scripts.OnEnter(actionButtonOne)
    actionButtonOne.mouseOver=false;actionButtonOne.scripts.OnLeave(actionButtonOne)
    local oldRoots={}
    for _,name in ipairs({'MainActionBar','MultiBarBottomLeft','MicroMenu','MicroMenuContainer','BagsBar'}) do
        oldRoots[name]=_G[name];_G[name]=nil
    end
    local ok=pcall(edit.RefreshFadeGroups,edit)
    for name,root in pairs(oldRoots) do _G[name]=root end
    assert(ok,'absent Blizzard roots should not stop the module refresh')
    flush()
    eq(MainActionBar:GetAlpha(),.85,'a queued leave must not re-fade a root after its target is removed')
    eq(actionButtonOne:GetScript('OnClick'),originalActionClick,'hover hooks must not replace click handlers')
    originalActionClick();eq(clickCount,1,'existing click handlers remain functional')
end)
test('editModeTweaksHasItsOwnSettingsSubcategory',function()
    local parent,category
    for _,entry in ipairs(settingsCategories) do
        if entry.name=='zTweaks' then parent=entry end
        if entry.name=='Edit Mode Tweaks' then category=entry end
    end
    assert(parent and category,'Edit Mode Tweaks should appear as its own settings entry')
    eq(category.parent,parent)
    assert(zTweaksEditModeFPSToggle and zTweaksFadeActionBarsToggle and
        zTweaksFadeMicroMenuToggle and zTweaksFadeBagBarToggle and zTweaksActionBarsOpacitySlider and
        zTweaksMicroMenuOpacitySlider and zTweaksBagBarOpacitySlider,
        'all Edit Mode Tweaks controls should exist')
    for _,slider in ipairs({zTweaksActionBarsOpacitySlider,zTweaksMicroMenuOpacitySlider,zTweaksBagBarOpacitySlider}) do
        local minimum,maximum=slider:GetMinMaxValues()
        eq(minimum,.10);eq(maximum,1.00);eq(slider:GetValueStep(),.05)
        eq(slider:GetValue(),.30)
    end
end)
test('editModeTweaksControlsUpdateTheirSettings',function()
    local settings=ns:GetSettings('editModeTweaks')
    zTweaksEditModeFPSToggle:SetChecked(false);zTweaksEditModeFPSToggle.scripts.OnClick(zTweaksEditModeFPSToggle)
    eq(settings.fpsInEditMode,false)
    zTweaksFadeActionBarsToggle:SetChecked(true);zTweaksFadeActionBarsToggle.scripts.OnClick(zTweaksFadeActionBarsToggle)
    zTweaksFadeMicroMenuToggle:SetChecked(true);zTweaksFadeMicroMenuToggle.scripts.OnClick(zTweaksFadeMicroMenuToggle)
    zTweaksFadeBagBarToggle:SetChecked(true);zTweaksFadeBagBarToggle.scripts.OnClick(zTweaksFadeBagBarToggle)
    eq(settings.fadeActionBars,true);eq(settings.fadeMicroMenu,true);eq(settings.fadeBagBar,true)
    zTweaksActionBarsOpacitySlider:SetValue(.55)
    zTweaksMicroMenuOpacitySlider:SetValue(.45)
    zTweaksBagBarOpacitySlider:SetValue(.25)
    eq(settings.fadeActionBarsOpacity,.55)
    eq(settings.fadeMicroMenuOpacity,.45)
    eq(settings.fadeBagBarOpacity,.25)
    eq(MainActionBar:GetAlpha(),.55,'action bar opacity should update its own fade targets')
    eq(MicroMenu:GetAlpha(),.45,'micro menu opacity should update independently')
    eq(BagsBar:GetAlpha(),.25,'bag bar opacity should update independently')
    eq(zTweaksActionBarsOpacitySliderValue:GetText(),'55%')
end)
test('crafting recipe style uses square uncropped output icons and difficulty colors',function()
    eq(ns:GetSettings('crafting').enabled,true,'crafting recipe styling should default on')
    local data={recipeInfo={recipeID=501,learned=true,canSkillUp=true,relativeDifficulty=Enum.TradeskillRelativeDifficulty.Optimal}}
    recipeRow.elementData={data=data}
    recipeRow.Init=function(self,node,hideCount) return ProfessionsRecipeListRecipeMixin.Init(self,node,hideCount) end
    local node={GetData=function() return data end}
    local qualityReadsBefore=itemQualityReads
    ProfessionsRecipeListRecipeMixin.Init(recipeRow,node,false)
    eq(itemQualityReads,qualityReadsBefore,'recycled recipe rows should reuse cached item quality')
    local host=recipeRow._ztCraftOutputHost
    assert(host,'output icon host should exist')
    eq(host:GetWidth(),18);eq(host:GetHeight(),18)
    eq(recipeRow._ztCraftOutputTexture.texture,456)
    eq(recipeRow._ztCraftOutputTexture.texCoord,nil,'standalone output texture must remain uncropped')
    eq(recipeRow.labelFontColor,DIFFICULT_DIFFICULTY_COLOR)
    eq(recipeRow.SkillUps.Icon:IsShown(),false)
    assert(recipeRow._ztCraftNativeQualityBorder,'output icon should use the native quality frame by default')
    eq(recipeRow._ztCraftNativeQualityBorder.texture,'Interface\\Common\\WhiteIconFrame')
    eq(recipeRow._ztCraftNativeQualityBorder.vertexColor[1],.2)
    eq(recipeRow._ztCraftQualityBorder.edgeTop:IsShown(),false,'solid square border should be opt-in')
end)
test('trivial recipes show the native SkillUps container as the output icon host',function()
    local data={recipeInfo={recipeID=502,learned=true,canSkillUp=false,relativeDifficulty=Enum.TradeskillRelativeDifficulty.Trivial}}
    recipeRow.elementData={data=data}
    local node={GetData=function() return data end}
    ProfessionsRecipeListRecipeMixin.Init(recipeRow,node,false)
    eq(recipeRow.SkillUps:IsShown(),true,'the output icon host parent must be shown')
    eq(recipeRow._ztCraftOutputHost.parent,recipeRow.SkillUps,'match the working EllesmereTweaks host hierarchy')
    eq(recipeRow._ztCraftOutputHost:IsShown(),true)
    eq(recipeRow._ztCraftOutputTexture.texture,456)
end)
test('output icons fall back to the instant item icon when item data is incomplete',function()
    instantItemIcons[881]=789
    local data={recipeInfo={recipeID=504,learned=true,canSkillUp=true,relativeDifficulty=Enum.TradeskillRelativeDifficulty.Easy}}
    recipeRow.elementData={data=data}
    local node={GetData=function() return data end}
    ProfessionsRecipeListRecipeMixin.Init(recipeRow,node,false)
    eq(recipeRow._ztCraftOutputHost:IsShown(),true,'an available instant icon should render before full item data loads')
    eq(recipeRow._ztCraftOutputTexture.texture,789)
end)
test('requested output data fills the icon when it becomes available',function()
    local data={recipeInfo={recipeID=505,learned=true,canSkillUp=true,relativeDifficulty=Enum.TradeskillRelativeDifficulty.Easy}}
    recipeRow.elementData={data=data}
    local node={GetData=function() return data end}
    ProfessionsRecipeListRecipeMixin.Init(recipeRow,node,false)
    eq(C_Item.requestedItemID,882,'missing item visuals should request one data load')
    eq(recipeRow._ztCraftOutputHost:IsShown(),false,'keep the native marker until an icon is available')
    instantItemIcons[882]=910
    event('ITEM_DATA_LOAD_RESULT',882,true)
    eq(recipeRow._ztCraftOutputHost:IsShown(),true)
    eq(recipeRow._ztCraftOutputTexture.texture,910)
end)
test('failed item data loads release the request so recipe warmup can retry',function()
    local before=itemLoadRequests[883] or 0
    crafting:RequestItemData(883)
    event('ITEM_DATA_LOAD_RESULT',883,false)
    flush()
    eq(itemLoadRequests[883],before+2,'a failed request should retry once on a deferred pass')
end)
test('profession recipe outputs warm in batches and stay cached across list updates',function()
    recipeIDsToWarm={}
    for recipeID=601,648 do recipeIDsToWarm[#recipeIDsToWarm+1]=recipeID end
    event('TRADE_SKILL_SHOW')
    local firstBatch=0
    for recipeID in pairs(recipeOutputReads) do
        if recipeID>=601 and recipeID<=648 then firstBatch=firstBatch+1 end
    end
    assert(firstBatch>0 and firstBatch<#recipeIDsToWarm,'first open should begin warming without processing the whole list in one frame')
    while #timers>0 do flush() end
    for recipeID=601,648 do eq(recipeOutputReads[recipeID],1,'each recipe output should be fetched once') end

    local data={recipeInfo={recipeID=601,learned=true,canSkillUp=true,relativeDifficulty=Enum.TradeskillRelativeDifficulty.Optimal}}
    recipeRow.elementData={data=data}
    local node={GetData=function() return data end}
    ProfessionsRecipeListRecipeMixin.Init(recipeRow,node,false)
    eq(recipeRow._ztCraftOutputTexture.texture,2601,'the visible row should render directly from its warmed recipe output')
    eq(recipeOutputReads[601],1,'row initialization must reuse the output cache')

    local totalReads=0
    for recipeID=601,648 do totalReads=totalReads+recipeOutputReads[recipeID] end
    event('TRADE_SKILL_LIST_UPDATE')
    while #timers>0 do flush() end
    local readsAfterUpdate=0
    for recipeID=601,648 do readsAfterUpdate=readsAfterUpdate+recipeOutputReads[recipeID] end
    eq(readsAfterUpdate,totalReads,'an unchanged profession list should not refetch cached recipe outputs')

    recipeIDsToWarm={700}
    event('TRADE_SKILL_SHOW')
    while #timers>0 do flush() end
    local beforeSwitchBack=recipeOutputReads[700]
    recipeIDsToWarm={}
    for recipeID=601,648 do recipeIDsToWarm[#recipeIDsToWarm+1]=recipeID end
    event('TRADE_SKILL_SHOW')
    while #timers>0 do flush() end
    eq(recipeOutputReads[700],beforeSwitchBack,'switching professions should preserve the other tab cache')
    eq(recipeOutputReads[601],1,'returning to a warm profession should not refetch its outputs')
    recipeIDsToWarm=nil
end)
test('list updates retry recipe outputs that were unavailable during initial warmup',function()
    recipeIDsToWarm={649}
    event('TRADE_SKILL_SHOW')
    eq(recipeOutputReads[649],1)
    eq(crafting.recipeOutputs[649],nil,'an unavailable first result is not cached as valid output')
    event('TRADE_SKILL_LIST_UPDATE')
    eq(recipeOutputReads[649],2,'the list update should retry missing output data')
    eq(crafting.recipeOutputs[649].icon,2649)
    recipeIDsToWarm=nil
end)
test('offscreen item load results populate the cache before a row is scrolled into view',function()
    recipeIDsToWarm={650}
    event('TRADE_SKILL_SHOW')
    eq(C_Item.requestedItemID,1650,'warmup should request uncached output icon data')
    eq(crafting.recipeOutputs[650],nil,'an output without a resolved icon must remain refreshable')
    instantItemIcons[1650]=2650
    event('ITEM_DATA_LOAD_RESULT',1650,true)
    eq(crafting.itemVisuals[1650].icon,2650,'asynchronous item results should be cached even before a row exists')

    local data={recipeInfo={recipeID=650,learned=true,canSkillUp=true,relativeDifficulty=Enum.TradeskillRelativeDifficulty.Optimal}}
    recipeRow.elementData={data=data}
    local node={GetData=function() return data end}
    ProfessionsRecipeListRecipeMixin.Init(recipeRow,node,false)
    eq(recipeRow._ztCraftOutputTexture.texture,2650,'a later visible row should render directly from the item cache')
    recipeIDsToWarm=nil
end)
test('incomplete recipe output responses are refreshed when the row initializes',function()
    recipeIDsToWarm={651}
    local data={recipeInfo={recipeID=651,learned=true,canSkillUp=true,relativeDifficulty=Enum.TradeskillRelativeDifficulty.Optimal}}
    recipeRow.elementData={data=data}
    event('TRADE_SKILL_SHOW')
    eq(recipeOutputReads[651],2,'prewarm should retry its incomplete result while refreshing visible rows')
    eq(crafting.recipeOutputs[651].itemID,1651,'only a usable output should be cached')
    eq(recipeRow._ztCraftOutputTexture.texture,2651,'the first open should refresh an output that became ready during warmup')
    local node={GetData=function() return data end}
    ProfessionsRecipeListRecipeMixin.Init(recipeRow,node,false)
    eq(recipeOutputReads[651],2,'the now-complete output should be reused from cache')
    recipeIDsToWarm=nil
end)
test('crafting settings live in their own subcategory beside Vendor List',function()
    local parent,vendor,craft
    for _,category in ipairs(settingsCategories) do
        if category.name=='zTweaks' then parent=category end
        if category.name=='Vendor List' then vendor=category end
        if category.name=='Crafting' then craft=category end
    end
    assert(parent and vendor and craft,'expected zTweaks parent and module subcategories')
    eq(vendor.parent,parent);eq(craft.parent,parent)
    assert(parent.registered,'the zTweaks parent category should be registered')
    assert(zTweaksCraftingSquareBorderToggle,'square border mode should have a crafting settings toggle')
    eq(ns:GetSettings('crafting').squareQualityBorder,false,'native quality border should be the default')
end)
test('Status Bars options expose radial layout controls without legacy fields',function()
    assert(zTweaksStatusBarsToggle and zTweaksStatusBarLayoutButton and zTweaksStatusBarPlayerStatButton and
        zTweaksStatusBarThicknessSlider and zTweaksStatusBarRadiusOffsetSlider,'radial Status Bars controls should be present')
    assert(zTweaksStatusBarHideNativeToggle,'the Status Bars panel should offer a native bar visibility toggle')
    assert(not zTweaksStatusBarWidthSlider and not zTweaksStatusBarHeightSlider and
        not zTweaksStatusBarXPFormat and not zTweaksStatusBarRepFormat and not zTweaksStatusBarQuestXPToggle,
        'old horizontal width, height, text, and quest-preview controls should be removed')
    assert(zTweaksStatusBarStrataButton,'the radial bars need an adjustable strata control')
    local settings=ns:GetSettings('statusBars')
    settings.radialEnabled=false;settings.layout='minimap';settings.playerFrameStat='xp';settings.strata='BACKGROUND'
    eq(settings.hideNativeBars,false,'hiding Blizzard bars should default off')
    eq(settings.radialEnabled,false);eq(settings.layout,'minimap');eq(settings.playerFrameStat,'xp')
    zTweaksStatusBarLayoutButton.scripts.OnClick(zTweaksStatusBarLayoutButton)
    eq(settings.layout,'playerFrame')
    zTweaksStatusBarPlayerStatButton.scripts.OnClick(zTweaksStatusBarPlayerStatButton)
    eq(settings.playerFrameStat,'reputation')
    local thicknessMinimum,thicknessMaximum=zTweaksStatusBarThicknessSlider:GetMinMaxValues()
    eq(thicknessMinimum,2);eq(thicknessMaximum,20)
    eq(zTweaksStatusBarThicknessSlider.valueStep,2)
    zTweaksStatusBarThicknessSlider:SetValue(14)
    eq(settings.thickness,14)
    zTweaksStatusBarRadiusOffsetSlider:SetValue(9)
    eq(settings.radiusOffset,9)
    zTweaksStatusBarStrataButton.scripts.OnClick(zTweaksStatusBarStrataButton)
    eq(settings.strata,'LOW')
    zTweaksStatusBarsToggle:SetChecked(true)
    zTweaksStatusBarsToggle.scripts.OnClick(zTweaksStatusBarsToggle)
    eq(settings.radialEnabled,true)
    zTweaksStatusBarsToggle:SetChecked(false)
    zTweaksStatusBarsToggle.scripts.OnClick(zTweaksStatusBarsToggle)
    eq(settings.radialEnabled,false)
    zTweaksStatusBarHideNativeToggle:SetChecked(true)
    zTweaksStatusBarHideNativeToggle.scripts.OnClick(zTweaksStatusBarHideNativeToggle)
    eq(settings.hideNativeBars,true,'the new GUI toggle should persist its checked state')
    zTweaksStatusBarHideNativeToggle:SetChecked(false)
    zTweaksStatusBarHideNativeToggle.scripts.OnClick(zTweaksStatusBarHideNativeToggle)
    eq(settings.hideNativeBars,false)
end)
test('standalone login creates no merchant rows until needed',function() eq(v.scroll,nil) end)
MerchantFrame:Show();event('MERCHANT_SHOW');MerchantFrame_Update();flush()
test('merchant list viewport uses the requested expanded offset',function()
    local point,relative,relativePoint,x,y=v.scroll:GetPoint(1)
    eq(point,'TOPLEFT');eq(relative,MerchantFrame);eq(relativePoint,'TOPLEFT');eq(x,11);eq(y,-70)
    point,relative,relativePoint,x,y=v.scroll:GetPoint(2)
    eq(point,'BOTTOMRIGHT');eq(relative,MerchantFrame);eq(relativePoint,'BOTTOMRIGHT');eq(x,-27);eq(y,86)
end)
test('compact list places the price beside a single-line item name',function()
    local row=v.rows[1];eq(row:GetHeight(),24);eq(row.Name.points[1][1],'LEFT');eq(row.Name.points[2][2],_G[row:GetName()..'MoneyFrame']);eq(row.ItemButton.Count:IsShown(),false)
end)
test('large vendors use a bounded row pool and retain native indices',function()
    assert(#v.rows<20,'300 items must not allocate 300 rows');eq(v.rows[1].ItemButton:GetID(),1);eq(MerchantItem1:IsShown(),false)
    v.scroll.scripts.OnVerticalScroll(v.scroll,240)
    eq(v.rows[1].ItemButton:GetID(),11)
    v.rows[1].BuyArea.scripts.OnClick(v.rows[1].BuyArea,'RightButton')
    eq(clicks[#clicks][1],11,'scrolling must purchase actual vendor entry');eq(clicks[#clicks][2],1)
end)
test('recycling cancels stack split on previous item',function()
    StackSplitFrame.owner=v.rows[1].ItemButton;StackSplitFrame:Show()
    v.scroll.scripts.OnVerticalScroll(v.scroll,264)
    eq(StackSplitFrame:IsShown(),false)
end)
test('buyback switches index space and resets scrolling',function()
    MerchantFrame.selectedTab=2;MerchantFrame_Update();flush()
    eq(v.scroll:GetVerticalScroll(),0);eq(v.rows[1].ItemButton.link,'buyback:1')
    v.rows[1].BuyArea.scripts.OnClick(v.rows[1].BuyArea,'RightButton');eq(clicks[#clicks][2],2);eq(clicks[#clicks][1],1)
end)
test('buyback rows omit zero stock prefixes and sold-out styling',function()
    buybackStock=0;MerchantFrame.selectedTab=2;MerchantFrame_Update();flush()
    eq(v.rows[1].Name:GetText(),'Buyback 1','buyback count is not a limited-stock value')
    eq(v:GetRowStyle(v.visibleEntries[1],1),'normal','buyback inventory is never marked sold out')
    buybackStock=-1
end)
test('buyback ignores merchant search and filter settings',function()
    local settings=ns:GetSettings('vendorList')
    settings.hideUnusable=true;settings.hideSoldOut=true;settings.filterClasses=true
    MerchantFrame.selectedTab=2;v:CollectEntries()
    v.entries[1].info.isUsable=false
    v.entries[2].info.isPurchasable=false
    v.searchBox.text='does not match a sold item'
    v:ApplyFilters(true)
    eq(v.count,buyback,'every sold item remains visible regardless of merchant search or filters')
    eq(v.rows[1].Name:GetText(),'Buyback 1')
    eq(v.rows[2].Name:GetText(),'Buyback 2')
    settings.hideUnusable=false;settings.hideSoldOut=false;settings.filterClasses=false
    v.searchBox.text='';MerchantFrame.selectedTab=1;v:Refresh(true);flush()
end)
test('currency-only rows show tokens and hide money',function()
    MerchantFrame.selectedTab=1;costs[1]=true;v:Refresh(true);flush()
    local row=v.rows[1];local prefix=row:GetName();local alt=_G[prefix..'AltCurrencyFrame']
    eq(_G[prefix..'MoneyFrame']:IsShown(),false);eq(alt:IsShown(),true)
    local point,relative,relativePoint,x=alt:GetPoint(1)
    eq(point,'RIGHT');eq(relative,row);eq(relativePoint,'RIGHT');eq(x,-17,'token prices should use the shared price edge')
    merchantMaxStack=5;v:Refresh(true);flush()
    point,relative,relativePoint,x=alt:GetPoint(1)
    eq(point,'RIGHT');eq(relative,row);eq(relativePoint,'RIGHT');eq(x,-17,'quantity rows should preserve the shared token edge')
    merchantMaxStack=1;costs[1]=nil;v:Refresh(true);flush()
end)
test('gold prices use the same fixed endpoint with or without quantity controls',function()
    MerchantFrame.selectedTab=1;costs[1]=nil;merchantMaxStack=1
    v:Refresh(true);flush()
    local row=v.rows[1];local money=_G[row:GetName()..'MoneyFrame']
    local point,relative,relativePoint,x=money:GetPoint(1)
    eq(point,'RIGHT');eq(relative,row);eq(relativePoint,'RIGHT');eq(x,-7,'gold should sit closer to the quantity button')
    merchantMaxStack=5;v:Refresh(true);flush()
    point,relative,relativePoint,x=money:GetPoint(1)
    eq(point,'RIGHT');eq(relative,row);eq(relativePoint,'RIGHT');eq(x,-7,'quantity rows should preserve the closer gold endpoint')
    eq(row.Quantity:GetWidth(),14,'quantity button should be narrower')
    local quantityPoint,quantityRelative,quantityRelativePoint,quantityX=row.Quantity:GetPoint(1)
    eq(quantityPoint,'RIGHT');eq(quantityRelative,row);eq(quantityRelativePoint,'RIGHT');eq(quantityX,0,'quantity button should end flush with the row')
    merchantMaxStack=1;v:Refresh(true);flush()
end)
test('fixed price column reserves the same width when sizing gold costs',function()
    MerchantFrame.selectedTab=1;merchantMaxStack=5;v.scroll:SetWidth(140)
    v:Refresh(true);flush()
    local money=_G[v.rows[1]:GetName()..'MoneyFrame']
    eq(v.rows[1]:GetWidth(),140,'the test row should use the narrowed scroll width')
    eq(money.maxDisplayWidth,113,'the icon and 7 px money-frame inset should be reserved')
    merchantMaxStack=1;v.scroll:SetWidth(288);v:Refresh(true);flush()
end)
test('vendor list skins the native scrollbar with Forever minimal atlases',function()
    local bar=v.scroll.ScrollBar
    eq(bar:GetWidth(),8,'the slim scrollbar should use an 8 px width')
    eq(bar.zTweaksTrack.Middle:GetAtlas(),'!minimal-scrollbar-track-middle')
    local trackTop,trackHost,_,_,trackTopOffset=bar.zTweaksTrack.Begin:GetPoint(1)
    eq(trackTop,'TOP');eq(trackHost,bar,'the track should use the full slider height, not the short legacy track region');eq(trackTopOffset,0)
    local trackBottom,trackBottomHost,_,_,trackBottomOffset=bar.zTweaksTrack.End:GetPoint(1)
    eq(trackBottom,'BOTTOM');eq(trackBottomHost,bar);eq(trackBottomOffset,0)
    eq(bar.zTweaksThumb.Begin:GetAtlas(),'minimal-scrollbar-small-thumb-top')
    eq(bar.zTweaksThumb.Middle:GetAtlas(),'minimal-scrollbar-small-thumb-middle')
    eq(bar.zTweaksThumb.End:GetAtlas(),'minimal-scrollbar-small-thumb-bottom')
    eq(bar.Track.Thumb:GetAlpha(),0,'native square thumb texture should be hidden behind rounded slices')
    eq(bar.Back.zTweaksArrow:GetAtlas(),'minimal-scrollbar-arrow-top')
    eq(bar.Forward.zTweaksArrow:GetAtlas(),'minimal-scrollbar-arrow-bottom')
    assert(bar.Back:GetScript('OnClick') and bar.Forward:GetScript('OnClick'),'native arrow click handlers must remain intact')
    assert(not bar.Back:IsEnabled() and bar.Forward:IsEnabled(),'scroll-end buttons should reflect the initial top position')
    local maximum=v.count*v.rowPitch-v.scroll:GetHeight()
    local nativeThumbHeight=bar.Track.Thumb:GetHeight()
    bar:SetValue(maximum)
    assert(bar.Back:IsEnabled() and not bar.Forward:IsEnabled(),'scroll-end buttons should update at the bottom position')
    local visual=bar.zTweaksThumbOverlay
    assert(visual and visual~=bar.Track.Thumb,'the proportional handle should be separate from the native slider thumb')
    local thumbPoint,thumbRelative,_,_,thumbY=visual:GetPoint(1)
    eq(thumbPoint,'TOPLEFT');eq(thumbRelative,bar);eq(thumbY,-(bar:GetHeight()-visual:GetHeight()),'at maximum scroll the visual handle should end flush with the track')
    eq(bar.Track.Thumb:GetHeight(),nativeThumbHeight,'resizing the visual handle must not change the slider drag thumb')
    bar:SetValue(0)
    _,thumbRelative,_,_,thumbY=visual:GetPoint(1)
    eq(thumbRelative,bar);eq(thumbY,0,'at the top position the visual handle should start flush with the track')
    v.scroll.scripts.OnVerticalScroll(v.scroll,maximum)
    assert(bar.Back:IsEnabled() and not bar.Forward:IsEnabled(),'scroll-frame updates should refresh end states')
    v.scroll.scripts.OnVerticalScroll(v.scroll,0)
    local point,relative,relativePoint,x,y=bar:GetPoint(1)
    eq(point,'TOPLEFT');eq(relative,v.scroll);eq(relativePoint,'TOPRIGHT');eq(x,5,'preserve the native anchor and move the scrollbar 1 px left');eq(y,-16)
    point,relative,relativePoint,x,y=bar:GetPoint(2)
    eq(point,'BOTTOMLEFT');eq(relative,v.scroll);eq(relativePoint,'BOTTOMRIGHT');eq(x,5);eq(y,16)
    local thumb=bar.Track.Thumb
    assert(thumb:IsShown(),'long lists should retain the native drag thumb')
    local visualThumb=bar.zTweaksThumbOverlay
    assert(visualThumb:IsShown(),'long lists should show a scrollbar handle')
    local longListThumbHeight=visualThumb:GetHeight()
    v.count=30;bar.zTweaksUpdateThumb()
    local mediumListThumbHeight=visualThumb:GetHeight()
    assert(mediumListThumbHeight>longListThumbHeight,'shorter scroll ranges should use a longer handle')
    v.count=4;bar.zTweaksUpdateThumb()
    bar.zTweaksUpdateEndStates(0)
    eq(visualThumb:IsShown(),false,'a list with no scroll range should hide the handle')
    assert(not bar.Back:IsEnabled() and not bar.Forward:IsEnabled(),'a list without scrolling should show inactive endcaps')
    v.count=300;bar.zTweaksUpdateThumb()
    eq(visualThumb:IsShown(),true)
    assert(visualThumb:GetHeight()<mediumListThumbHeight,'longer lists should use shorter handles')
    local track=bar.Track
    track.scripts.OnEnter(track);eq(bar.zTweaksThumb.Begin:GetAtlas(),'minimal-scrollbar-small-thumb-top-over')
    track.scripts.OnMouseDown(track);eq(bar.zTweaksThumb.End:GetAtlas(),'minimal-scrollbar-small-thumb-bottom-down')
    track.scripts.OnLeave(track);eq(bar.zTweaksThumb.Middle:GetAtlas(),'minimal-scrollbar-small-thumb-middle')
    point,relative,relativePoint,x=v.scroll:GetPoint(2)
    eq(point,'BOTTOMRIGHT');eq(relative,MerchantFrame);eq(relativePoint,'BOTTOMRIGHT');eq(x,-27,'scroll area should shift left while preserving its width')
end)
test('disabling restores native grid without reload',function()
    ns:SetEnabled('vendorList',false);eq(v.scroll:IsShown(),false);eq(MerchantItem1:IsShown(),true)
    ns:SetEnabled('vendorList',true);flush();eq(v.scroll:IsShown(),true)
end)
test('closing vendor cancels queued updates and removes feature events',function()
    event('MERCHANT_UPDATE');MerchantFrame:Hide();event('MERCHANT_CLOSED');flush()
    eq(v.active,false);assert(not v.events.events.PLAYER_MONEY);eq(v.events:GetScript('OnUpdate'),nil)
end)
test('event bursts merge into one vendor cache refresh',function()
    MerchantFrame:Show();event('MERCHANT_SHOW');flush()
    itemReads=0
    for i=1,100 do event('MERCHANT_UPDATE');event('PLAYER_MONEY') end
    eq(itemReads,0,'events should defer rendering');flush()
    eq(itemReads,count,'a burst should rebuild the item cache once, regardless of event count')
    local reads=itemReads
    v.scroll.scripts.OnVerticalScroll(v.scroll,1)
    v.scroll.scripts.OnVerticalScroll(v.scroll,2)
    eq(itemReads,reads,'sub-row scrolling should reuse the current row bindings')
end)
test('row-height slider controls list density and resizes rows live',function()
    local slider=zTweaksVendorRowHeightSlider
    assert(slider,'Vendor List should expose a row-height slider')
    local minimum,maximum=slider:GetMinMaxValues();eq(minimum,20);eq(maximum,40);eq(slider:GetValueStep(),2)
    eq(ns:GetSettings('vendorList').rowHeight,24);eq(v.rowHeight,24);eq(v.rowPitch,24)
    slider:SetValue(36)
    eq(ns:GetSettings('vendorList').rowHeight,36);eq(v.rowHeight,36);eq(v.rowPitch,38)
    eq(v.iconSize,30);eq(v.rows[1]:GetHeight(),36)
    slider:SetValue(24)
    eq(v.rowHeight,24);eq(v.rowPitch,24);eq(v.iconSize,20)
end)
test('vendor list exposes independent optional name and currency sizing',function()
    local settings=ns:GetSettings('vendorList')
    local toggle=zTweaksVendorSizeOverrideToggle
    local nameSlider=zTweaksVendorItemTextSizeSlider
    local currencySlider=zTweaksVendorCurrencySizeSlider
    assert(toggle and nameSlider and currencySlider,'Vendor List should expose custom sizing controls')
    eq(settings.sizeOverride,false,'custom sizing is off by default')
    eq(settings.itemTextSize,14);eq(settings.currencySize,14)
    local minimum,maximum=nameSlider:GetMinMaxValues();eq(minimum,10);eq(maximum,18);eq(nameSlider:GetValueStep(),1)
    minimum,maximum=currencySlider:GetMinMaxValues();eq(minimum,10);eq(maximum,18);eq(currencySlider:GetValueStep(),1)
    local row=v.rows[1];local prefix=row:GetName()
    eq(select(2,row.Name:GetFont()),12,'native row name size is preserved by default')
    nameSlider:SetValue(16);currencySlider:SetValue(16)
    eq(select(2,row.Name:GetFont()),12,'size controls do not apply while override is disabled')
    toggle:SetChecked(true);toggle.scripts.OnClick(toggle)
    eq(settings.sizeOverride,true)
    eq(select(2,row.Name:GetFont()),16,'item-name slider applies independently')
    local goldText=_G[prefix..'MoneyFrameGoldButtonText']
    local goldIcon=_G[prefix..'MoneyFrameGoldButton']:GetNormalTexture()
    eq(select(2,goldText:GetFont()),16,'currency slider updates coin text')
    eq(goldIcon:GetWidth(),16,'currency slider scales the coin icon with its text')
    local altText=_G[prefix..'AltCurrencyFrameItem1Text']
    local altIcon=_G[prefix..'AltCurrencyFrameItem1Texture']
    eq(select(2,altText:GetFont()),16,'currency slider updates alternate currency text')
    eq(altIcon:GetWidth(),16,'currency slider scales alternate currency icons')
    toggle:SetChecked(false);toggle.scripts.OnClick(toggle)
    eq(settings.sizeOverride,false)
    eq(select(2,row.Name:GetFont()),12,'turning off the override restores native item-name font')
    eq(select(2,goldText:GetFont()),12,'turning off the override restores native coin font')
    eq(goldIcon:GetWidth(),12,'turning off the override restores native coin icon size')
    settings.itemTextSize=14;settings.currencySize=14
end)
test('cached search is case-insensitive and filters only matching items',function()
    v.searchBox:SetText('ITEM 2');eq(v:BuildVisibleEntries(),111)
    v.searchBox:SetText('');eq(v:BuildVisibleEntries(),count)
end)
test('row status colors unusable items and sold-out stock',function()
    local style=v:GetRowStyle({info={isUsable=false,numAvailable=2}},1)
    eq(style,'unusable');eq(v:GetRowStyle({info={isUsable=true,numAvailable=0}},1),'soldOut')
end)
test('profession and explicit class rules are cached per item',function()
    local settings={filterProfessions=true,filterClasses=true}
    eq(ns.VendorFilters:ShouldHide({link='item:40',info={}},settings),true,'unknown profession recipe hidden')
    playerClass='MAGE';ns.VendorFilters:Prepare()
    local before=scanCount or 0
    eq(ns.VendorFilters:ShouldHide({link='item:41',info={}},settings),false,'pending rule data fails open briefly')
    eq(ns.VendorFilters:ShouldHide({link='item:41',info={}},settings),false)
    flush();eq(scanCount,before+1,'class tooltip is inspected once per item')
    eq(ns.VendorFilters:ShouldHide({link='item:41',info={}},settings),true,'foreign class limit hides after cached scan')
    playerClass='DRUID';ns.VendorFilters:Prepare()
    knownProfessions[1]=101;knownProfessions[101]='Alchemy';ns.VendorFilters:Prepare();eq(ns.VendorFilters:ShouldHide({link='item:40',info={}},settings),false,'known recipe profession remains visible')
end)
test('class scans are deferred in small batches and stop cleanly on close',function()
    playerClass='MAGE';ns.VendorFilters:Prepare()
    local settings={filterClasses=true};local entries={}
    for i=100,112 do entries[#entries+1]={link='item:'..i,info={}} end
    local before=scanCount or 0
    for _,entry in ipairs(entries) do eq(ns.VendorFilters:ShouldHide(entry,settings),false) end
    eq(scanCount,before,'tooltip parsing is deferred')
    flush();eq(scanCount,before+6,'one deferred pass examines at most six entries')
    ns.VendorFilters:CancelClassScans();flush()
    eq(scanCount,before+6,'cancelled scans do not continue after the vendor closes')
    playerClass='DRUID';ns.VendorFilters:Prepare()
end)
test('small vendors clamp stale scrolling and hide unused rows',function()
    MerchantFrame:Show();event('MERCHANT_SHOW');flush()
    v.scroll.scripts.OnVerticalScroll(v.scroll,240)
    count=1;event('MERCHANT_UPDATE');flush()
    eq(v.scroll:GetVerticalScroll(),0);eq(v.rows[1].ItemButton:GetID(),1);eq(v.rows[2]:IsShown(),false)
    count=0;event('MERCHANT_UPDATE');flush();eq(v.rows[1]:IsShown(),false)
end)
test('crafting options toggle recipe styling and restore original row art',function()
    zTweaksCraftingToggle:SetChecked(false)
    zTweaksCraftingToggle.scripts.OnClick(zTweaksCraftingToggle)
    eq(ns:GetSettings('crafting').enabled,false)
    eq(recipeRow._ztCraftOutputHost:IsShown(),false)
    eq(recipeRow.SkillUps.Icon:IsShown(),true)
    zTweaksCraftingToggle:SetChecked(true)
    zTweaksCraftingToggle.scripts.OnClick(zTweaksCraftingToggle)
    eq(ns:GetSettings('crafting').enabled,true)
end)
test('solid square quality border is an optional crafting style',function()
    local data={recipeInfo={recipeID=503,learned=true,canSkillUp=true,relativeDifficulty=Enum.TradeskillRelativeDifficulty.Optimal}}
    recipeRow.elementData={data=data}
    local node={GetData=function() return data end}
    ProfessionsRecipeListRecipeMixin.Init(recipeRow,node,false)
    eq(recipeRow._ztCraftQualityBorder.edgeTop:IsShown(),false)
    zTweaksCraftingSquareBorderToggle:SetChecked(true)
    zTweaksCraftingSquareBorderToggle.scripts.OnClick(zTweaksCraftingSquareBorderToggle)
    eq(ns:GetSettings('crafting').squareQualityBorder,true)
    eq(recipeRow._ztCraftQualityBorder.edgeTop:IsShown(),true)
    eq(recipeRow._ztCraftNativeQualityBorder:IsShown(),false)
    zTweaksCraftingSquareBorderToggle:SetChecked(false)
    zTweaksCraftingSquareBorderToggle.scripts.OnClick(zTweaksCraftingSquareBorderToggle)
    eq(recipeRow._ztCraftQualityBorder.edgeTop:IsShown(),false)
    eq(recipeRow._ztCraftNativeQualityBorder:IsShown(),true)
end)
print(n..' tests passed')
