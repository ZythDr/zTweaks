-- Small WoW boundary double; no EllesmereUI or third-party libraries are provided.
local root = arg[1] or '.'
local frames, hooks, timers = {}, {}, {}
local methods = {}
unpack = unpack or table.unpack
UISpecialFrames = {}
function GetTime() return 100 end
EventRegistry={callbacks={}}
function EventRegistry:RegisterCallback(name,callback,owner)
    self.callbacks[name]=self.callbacks[name] or {}
    self.callbacks[name][owner]=callback
end
function EventRegistry:TriggerEvent(name,...)
    for owner,callback in pairs(self.callbacks[name] or {}) do callback(owner,...) end
end
function wipe(t) for k in pairs(t) do t[k] = nil end; return t end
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
function methods:RegisterUnitEvent(e,...)
    self.events[e]=true
    self.unitEventUnits=self.unitEventUnits or {}
    self.unitEventUnits[e]={...}
end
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
function methods:GetSize() return self.width,self.height end
function methods:GetStringHeight() return 14 end
function methods:GetContentHeight() return 28 end
function methods:SetShadowColor(...) end
function methods:SetShadowOffset(...) end
function methods:SetHyperlinksEnabled(value) self.hyperlinksEnabled=value end
function methods:SetHyperlinkFormat(value) self.hyperlinkFormat=value end
function methods:SetHorizTile(v) self.horizTile=v end
function methods:SetVertTile(v) self.vertTile=v end
function methods:SetClipsChildren(v) self.clipsChildren=v end
function methods:SetToplevel(v) self.topLevel=v end
function methods:SetResizable(v) self.resizable=v end
function methods:SetResizeBounds(...) self.resizeBounds={...} end
function methods:Raise() self.raised=true end
function methods:StartSizing(edge) self.sizing=edge end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetLeft() return self.left end
function methods:GetTop() return self.top end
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
function methods:GetVerticalScrollRange() return math.max(0,(self.child and self.child:GetHeight() or 0)-self:GetHeight()) end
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
function methods:CreateTexture(name,layer,template,subLevel)
    if template=='RadialProgressBar' and radialTextureCreationFails then error('radial texture template unavailable') end
    local texture=frame(name,self)
    texture.textureTemplate=template
    texture.drawLayer=layer;texture.drawSubLevel=subLevel
    if template=='RadialProgressBar' and radialTextureAPIAvailable then
        function texture:SetRadialProgressBarPercent(value) self.radialPercent=value end
        function texture:SetRadialProgressBarStartOffset(value) self.radialStart=value end
        function texture:SetRadialProgressBarEndOffset(value) self.radialEnd=value end
        function texture:SetRadialProgressBarReverse(value) self.radialReverse=value end
        function texture:SetRadialProgressBarFeather(value) self.radialFeather=value end
    end
    return texture
end
function methods:CreateAnimationGroup()
    local group=frame(nil,self);group.animations={}
    function group:CreateAnimation(kind)
        local animation=frame(nil,self);animation.animationType=kind
        table.insert(self.animations,animation);return animation
    end
    function group:SetLooping(value) self.looping=value end
    function group:SetToFinalAlpha(value) self.toFinalAlpha=value end
    function group:Play()
        self.playing=true
        self.playCount=(self.playCount or 0)+1
        local owner=self:GetParent()
        for _,animation in ipairs(self.animations) do
            if animation.animationType=='Translation' then
                owner.transientTranslationOffset={animation.offsetX or 0,animation.offsetY or 0}
            end
        end
    end
    function group:Restart() self.restartCount=(self.restartCount or 0)+1;self.playing=true end
    function group:Stop()
        self.playing=false
        self.stopCount=(self.stopCount or 0)+1
        local owner=self:GetParent()
        if owner then owner.transientTranslationOffset=nil end
    end
    function group:IsPlaying() return self.playing==true end
    function group:Finish()
        if not self.playing then return end
        self.playing=false
        local owner=self:GetParent()
        if owner then owner.transientTranslationOffset=nil end
        for _,animation in ipairs(self.animations) do
            if animation.animationType=='Alpha' and animation.toAlpha~=nil then
                local target=animation.target or owner
                if target and target.SetAlpha then target:SetAlpha(animation.toAlpha) end
            end
        end
        if self.scripts.OnFinished then self.scripts.OnFinished(self) end
    end
    return group
end
function methods:SetTarget(target) self.target=target end
function methods:SetOrder(value) self.order=value end
function methods:SetDuration(value) self.duration=value end
function methods:SetStartDelay(value) self.startDelay=value end
function methods:SetOffset(x,y) self.offsetX,self.offsetY=x,y end
function methods:SetSmoothing(value) self.smoothing=value end
function methods:SetDegrees(value) self.degrees=value end
function methods:SetOrigin(point,x,y) self.origin,self.originX,self.originY=point,x,y end
function methods:SetFromAlpha(value) self.fromAlpha=value end
function methods:SetToAlpha(value) self.toAlpha=value end
function methods:SetFlipBookRows(value) self.flipBookRows=value end
function methods:SetFlipBookColumns(value) self.flipBookColumns=value end
function methods:SetFlipBookFrames(value) self.flipBookFrames=value end
function methods:SetFlipBookFrameWidth(value) self.flipBookFrameWidth=value end
function methods:SetFlipBookFrameHeight(value) self.flipBookFrameHeight=value end
function methods:CreateMaskTexture(name,layer)
    local mask=frame(name,self);mask.objectType='MaskTexture';mask.layer=layer;return mask
end
function methods:AddMaskTexture(mask)
    self.masks=self.masks or {};self.masks[#self.masks+1]=mask
end
function methods:SetRotation(value) if self.isButton then error('SetRotation is not available on Button objects') end;self.rotation=value end
function methods:CreateFontString(name,layer,template)
    local fs=frame(name,self);fs.drawLayer=layer;fs.fontObject=template;return fs
end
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
function methods:SetGradient(orientation,bottom,top)
    self.gradient={orientation,{r=bottom.r,g=bottom.g,b=bottom.b,a=bottom.a},
        {r=top.r,g=top.g,b=top.b,a=top.a}}
end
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
function methods:SetAtlas(v,useAtlasSize) self.atlas=v;self.atlasUseSize=useAtlasSize end
function methods:SetTextureSliceMargins(...) self.sliceMargins={...} end
function methods:SetTextureSliceMode(v) self.sliceMode=v end
function methods:SetDrawLayer(layer,subLevel) self.drawLayer=layer;self.drawSubLevel=subLevel end
function methods:SetHWrapMode(v) self.hWrapMode=v end
function methods:SetVWrapMode(v) self.vWrapMode=v end
function methods:SetTexelSnappingBias(v) self.texelSnappingBias=v end
function methods:SetTexCoord(...) self.texCoord={...} end
function methods:SetTextColor(...) self.textColor={...} end
function methods:EnableMouse(v) self.mouseEnabled=v end
function methods:SetMouseMotionEnabled(v)
    self.mouseMotionEnabled=v
    self.mouseConfigOrder=self.mouseConfigOrder or {}
    self.mouseConfigOrder[#self.mouseConfigOrder+1]='motion:'..tostring(v)
    if self.zTweaksFadeSensor then
        assert(self.scripts.OnEnter and self.scripts.OnLeave,'motion must be configured after sensor handlers')
    end
end
function methods:SetMouseClickEnabled(v)
    self.mouseClickEnabled=v
    self.mouseConfigOrder=self.mouseConfigOrder or {}
    self.mouseConfigOrder[#self.mouseConfigOrder+1]='click:'..tostring(v)
    if self.zTweaksFadeSensor then
        assert(self.scripts.OnEnter and self.scripts.OnLeave,'click input must be configured after sensor handlers')
    end
end
function methods:SetPropagateMouseMotion(v)
    self.propagateMouseMotion=v
    self.mouseConfigOrder=self.mouseConfigOrder or {}
    self.mouseConfigOrder[#self.mouseConfigOrder+1]='motion-propagation:'..tostring(v)
end
function methods:SetPropagateMouseClicks(v)
    self.propagateMouseClicks=v
    self.mouseConfigOrder=self.mouseConfigOrder or {}
    self.mouseConfigOrder[#self.mouseConfigOrder+1]='click-propagation:'..tostring(v)
end
function methods:IsMouseMotionEnabled() return self.mouseMotionEnabled==true end
function methods:IsMouseClickEnabled() return self.mouseClickEnabled==true end
function methods:EnableKeyboard(v) self.keyboardEnabled=v end
function methods:HighlightText() end
function methods:SetFocus()
    self.focused=true
    if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
end
function methods:ClearFocus()
    if not self.focused then return end
    self.focused=false
    if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
function methods:IsMouseEnabled() return self.mouseEnabled == true end
function methods:IsEventRegistered(event) return self.events[event] == true end
function methods:SetMotionScriptsWhileDisabled(value) self.motionWhileDisabled = value end
function methods:SetBackdrop(value) self.backdrop = value end
function methods:SetBackdropColor(...) self.backdropColor = {...} end
function methods:SetBackdropBorderColor(...) self.backdropBorderColor = {...} end
function methods:RegisterForClicks(...) self.clicks={...} end
function methods:SetHitRectInsets(...) self.hitRectInsets={...} end
function methods:SetNormalTexture(v) self.normalTexture=frame(nil,self);self.normalTexture.texture=v end
function methods:SetPushedTexture(v) self.pushedTexture=frame(nil,self);self.pushedTexture.texture=v end
function methods:SetDisabledTexture(v) self.disabledTexture=frame(nil,self);self.disabledTexture.texture=v end
function methods:SetHighlightTexture(v) self.highlightTexture=frame(nil,self);self.highlightTexture.texture=v end
function methods:GetNormalTexture() return self.normalTexture end
function methods:GetPushedTexture() return self.pushedTexture end
function methods:GetDisabledTexture() return self.disabledTexture end
function methods:GetHighlightTexture() return self.highlightTexture end
function methods:SetHighlightAtlas(atlas,blend) self:SetHighlightTexture(atlas);self.highlightTexture:SetAtlas(atlas);self.highlightBlend=blend end
function methods:GetButtonState() return self.buttonState or 'NORMAL' end
function methods:SetupMenu(fn) self.menuGenerator=fn end
function methods:OverrideText(text) self.text=text end
function methods:CloseMenu() self.menuClosed=true end
function methods:GetElementData() return self.elementData end
function methods:SetDataProvider(provider, retain)
    self.provider=provider;self.retainScrollPosition=retain
    if self.view and provider then
        for _,child in ipairs(self.children) do child:Hide() end
        for _,data in ipairs(provider.data or {}) do
            self.view.factory(function(template,initialize)
                local child=CreateFrame('Frame',nil,self,template)
                if initialize then initialize(child,data) end
            end,data)
        end
    end
end
function methods:SetLabelFontColors(color) self.labelFontColor=color end
function methods:IsMouseOver(offsetTop,offsetBottom,offsetLeft,offsetRight)
    assert(offsetTop==nil or type(offsetTop)=='number','IsMouseOver offsets must be numeric')
    assert(offsetBottom==nil or type(offsetBottom)=='number','IsMouseOver offsets must be numeric')
    assert(offsetLeft==nil or type(offsetLeft)=='number','IsMouseOver offsets must be numeric')
    assert(offsetRight==nil or type(offsetRight)=='number','IsMouseOver offsets must be numeric')
    return self.mouseOver==true
end
for _,m in ipairs({'SetFontObject','SetAutoFocus','SetCursorPosition','SetMaxLines','SetWordWrap','SetJustifyH','SetJustifyV','SetDesaturated','EnableMouseWheel'}) do methods[m]=function() end end
function methods:RegisterForDrag(...) self.dragButtons={...} end
local function SetColorRGBA(color,r,g,b,a) color.r,color.g,color.b,color.a=r,g,b,a end
function CreateColor(r,g,b,a) return {r=r,g=g,b=b,a=a,SetRGBA=SetColorRGBA} end
Enum={StatusBarRenderMode={Linear=0,Radial=1}}
function CreateFrame(kind,name,parent,template)
    local f=frame(name,parent)
    f.isButton=kind=='Button'
    f.template=template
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
        f.ItemButton=frame(name..'ItemButton',f);f.ItemButton:SetSize(32,32)
        f.ItemButton:SetScript('OnEnter',MerchantItemButton_OnEnter)
        f.ItemButton.UpdateTooltip=MerchantItemButton_OnEnter
        f.ItemButton.IconQuestTexture=frame(nil,f.ItemButton);f.ItemButton.IconQuestTexture.objectType='Texture';f.ItemButton.IconQuestTexture:SetSize(32,32);f.ItemButton.IconQuestTexture:SetPoint('TOPLEFT',f.ItemButton,'TOPLEFT',0,0)
        f.ItemButton.Icon=frame(nil,f.ItemButton);f.ItemButton.Icon.objectType='Texture';f.ItemButton.Icon:SetSize(30,30);f.ItemButton.Icon:SetPoint('TOPLEFT',f.ItemButton,'TOPLEFT',1,-1);f.ItemButton.Icon:SetPoint('BOTTOMRIGHT',f.ItemButton,'BOTTOMRIGHT',-1,1)
        f.ItemButton.icon=f.ItemButton.Icon
        f.ItemButton.Mask=frame(nil,f.ItemButton);f.ItemButton.Mask.objectType='MaskTexture'
        f.ItemButton.Mask:SetAllPoints(f.ItemButton.Icon)
        f.ItemButton.Icon:AddMaskTexture(f.ItemButton.Mask)
        local createMaskTexture=f.ItemButton.CreateMaskTexture
        f.ItemButton.maskTextureCreateCount=0
        f.ItemButton.CreateMaskTexture=function(self,...)
            self.maskTextureCreateCount=self.maskTextureCreateCount+1
            return createMaskTexture(self,...)
        end
        f.ItemButton.IconBorder=frame(nil,f.ItemButton);f.ItemButton.IconBorder.objectType='Texture';f.ItemButton.IconBorder:SetSize(36,36);f.ItemButton.IconBorder:SetPoint('CENTER',f.ItemButton,'CENTER')
        f.ItemButton.Count=frame(nil,f.ItemButton);f.ItemButton.Stock=frame(nil,f.ItemButton)
        f.ItemButton:SetNormalTexture('merchant-normal');f.ItemButton.normalTexture:SetSize(64,64);f.ItemButton.normalTexture:SetPoint('CENTER',f.ItemButton,'CENTER')
        f.ItemButton:SetPushedTexture('merchant-pushed');f.ItemButton.pushedTexture:SetSize(64,64);f.ItemButton.pushedTexture:SetPoint('CENTER',f.ItemButton,'CENTER')
        f.ItemButton:SetHighlightTexture('merchant-highlight');f.ItemButton.highlightTexture:SetSize(64,64);f.ItemButton.highlightTexture:SetPoint('CENTER',f.ItemButton,'CENTER')
        for _,texture in ipairs({f.ItemButton.normalTexture,f.ItemButton.pushedTexture,f.ItemButton.highlightTexture}) do texture.objectType='Texture' end
        f.ItemButton.UnclassifiedBorder=frame(nil,f.ItemButton);f.ItemButton.UnclassifiedBorder.objectType='Texture'
        f.ItemButton.regions={f.ItemButton.IconQuestTexture,f.ItemButton.Icon,f.ItemButton.Mask,f.ItemButton.IconBorder,
            f.ItemButton.normalTexture,f.ItemButton.pushedTexture,f.ItemButton.highlightTexture,
            f.ItemButton.UnclassifiedBorder}
        function f.ItemButton:GetRegions() return table.unpack(self.regions) end
        f.ItemButton.Cooldown=frame(nil,f.ItemButton);f.ItemButton.Cooldown:SetSize(32,32);f.ItemButton.Cooldown:SetPoint('CENTER',f.ItemButton,'CENTER')
        f.ItemButton.Cooldown.Overlay=frame(nil,f.ItemButton.Cooldown);f.ItemButton.Cooldown.Overlay:SetSize(12,10);f.ItemButton.Cooldown.Overlay:SetPoint('BOTTOMRIGHT',f.ItemButton.Cooldown,'BOTTOMRIGHT',0,0)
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
    if template=='ColorSwatchTemplate' then
        function f:SetColorRGB(r,g,b) self.swatchColor={r,g,b} end
    end
    if template=='EditModeSettingCheckboxTemplate' then
        f.Label, f.Button = frame(nil,f), frame(nil,f)
    end
    if template=='MinimalSliderWithSteppersTemplate' then
        f.Back=frame(nil,f);f.Forward=frame(nil,f)
        f.Back:SetScript('OnClick',function() if f:IsEnabled() then f:SetValue(f:GetValue()-f:GetValueStep()) end end)
        f.Forward:SetScript('OnClick',function() if f:IsEnabled() then f:SetValue(f:GetValue()+f:GetValueStep()) end end)
        function f:RegisterCallback(_, callback, owner) self.callback,self.owner=callback,owner end
        function f:Init(value, minimum, maximum, steps)
            self:SetMinMaxValues(minimum, maximum)
            self:SetValueStep((maximum - minimum) / steps)
            self:SetValue(value)
        end
        function f:SetValue(value)
            self.value=value
            if self.callback then self.callback(self.owner,value) end
        end
    end
    if template=='BasicFrameTemplate' or template=='BasicFrameTemplateWithInset' or template=='PortraitFrameTemplate' then
        f.TitleText=frame(nil,f);f.CloseButton=frame(nil,f)
    end
    if template=='LargeSideTabButtonTemplate' then
        f.Icon=f:CreateTexture(nil,'ARTWORK')
        function f:SetFillToInterior(value) self.fillToInterior=value end
        function f:SetCustomOnMouseUpHandler(callback) self:SetScript('OnMouseUp',callback) end
    end
    if template=='FauxScrollFrameTemplate' then f.ScrollBar=frame(name..'ScrollBar',f) end
    if template=='InputBoxTemplate' then f:SetSize(140,20) end
    if template=='LootHistoryElementTemplate' then
        f.Item=frame(nil,f);f.Item.icon=frame(nil,f);f.Item.IconBorder=frame(nil,f);f.Item.Count=frame(nil,f)
        f.ItemName=f:CreateFontString(nil,'ARTWORK','GameFontNormal')
        f.BackgroundArtFrame=frame(nil,f);f.BackgroundArtFrame.NameFrame=frame(nil,f);f.BackgroundArtFrame.BorderFrame=frame(nil,f)
        f.WinningRollInfo=frame(nil,f);f.WinningRollInfo.WinningRoll=f:CreateFontString(nil,'ARTWORK','GameFontNormal')
        f.AllPassedInfo=frame(nil,f)
        f.PendingRollInfo=frame(nil,f);f.PendingRollInfo.CurrentWinnerText=f:CreateFontString(nil,'ARTWORK','GameFontNormal')
        f.PendingRollInfo.WaitDot1=frame(nil,f);f.PendingRollInfo.WaitDot2=frame(nil,f)
        f.PendingRollInfo.WaitAnim={Stop=function() end}
        f.PlayerRoll=frame(nil,f);f.PlayerRoll.PlayerRollIcon=frame(nil,f)
    end
    return f
end
ScrollBoxConstants={RetainScrollPosition=true,DiscardScrollPosition=false}
StaticPopupDialogs={}
StaticPopup_Show=function(name) StaticPopupDialogs.lastShown=name end
function CreateScrollBoxListLinearView(...)
    local view={padding={...}}
    function view:SetElementFactory(factory) self.factory=factory end
    function view:SetElementExtentCalculator(calculator) self.extentCalculator=calculator end
    return view
end
ScrollUtil={InitScrollBoxWithScrollBar=function(scrollBox,scrollBar,view)
    scrollBox.view=view;scrollBox.scrollBar=scrollBar
end}
function CreateDataProvider(data)
    local provider={data=data or {}}
    function provider:Flush() self.data={} end
    function provider:Insert(value) self.data[#self.data+1]=value end
    function provider:GetSize() return #self.data end
    return provider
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
local instantItemIcons, instantItemRules, tooltipResponses = {}, {}, {}
local profileClockMS = 0
function debugprofilestop() return profileClockMS end
local function testItemID(link) return tonumber(tostring(link):match('item:(%d+)')) or tonumber(link) end
C_Item={GetItemInfoInstant=function(link)
    local id=testItemID(link);local rule=instantItemRules[id]
    if rule then return id,rule.itemType or '',rule.subName or '',rule.equipLocation or '',instantItemIcons[id],rule.classID,rule.subclassID end
    return id,'','','',instantItemIcons[id],id==40 and 9 or 4,id==40 and 1 or 3
end,GetItemSubClassInfo=function() return 'Alchemy' end}
C_TooltipInfo={GetHyperlink=function(link)
    _G.scanCount=(_G.scanCount or 0)+1
    profileClockMS=profileClockMS+(_G.tooltipProfileCostMS or 0)
    local response=tooltipResponses[testItemID(link)]
    if type(response)=='function' then return response(link) end
    if response~=nil then return response end
    return {lines={{leftText=_G.tooltipText or 'Classes: Warrior'}}}
end}
ITEM_CLASSES_ALLOWED='Classes: %s';UNIT_CLASS_NAMES_MALE={};LOCALIZED_CLASS_NAMES_MALE={WARRIOR='Warrior',DRUID='Druid',ROGUE='Rogue',MAGE='Mage'}
local knownProfessions={}
local playerClass='DRUID'
function UnitClass() return playerClass, playerClass end
function GetProfessions() return knownProfessions[1] end
function GetProfessionInfo(id) return knownProfessions[id] end
C_Timer={After=function(_,fn) timers[#timers+1]=fn end}
local function flush() local q=timers;timers={};for _,fn in ipairs(q) do fn() end end
UIParent=frame('UIParent');UIParent:SetSize(1920,1080)
GroupLootHistoryFrame=frame('GroupLootHistoryFrame',UIParent);GroupLootHistoryFrame:Hide()
GroupLootHistoryFrame.TitleContainer=frame('GroupLootHistoryTitleContainer',GroupLootHistoryFrame)
GroupLootHistoryFrame.TitleContainer.TitleText=frame('GroupLootHistoryTitleText',GroupLootHistoryFrame.TitleContainer)
GroupLootHistoryFrame.ScrollBox=CreateFrame('Frame',nil,GroupLootHistoryFrame,'WowScrollBoxList')
GroupLootHistoryFrame.ScrollBar=CreateFrame('EventFrame',nil,GroupLootHistoryFrame,'MinimalScrollBar')
GroupLootHistoryFrame.EncounterDropdown=CreateFrame('DropdownButton',nil,GroupLootHistoryFrame,'WowStyle1DropdownTemplate')
GroupLootHistoryFrame.Timer=frame(nil,GroupLootHistoryFrame)
GroupLootHistoryFrame.NoInfoString=GroupLootHistoryFrame:CreateFontString(nil,'OVERLAY','GameFontDisable')
GroupLootHistoryFrame.nativeProvider={native=true}
GroupLootHistoryFrame.ScrollBox:SetDataProvider(GroupLootHistoryFrame.nativeProvider)
function GroupLootHistoryFrame:GetSelectedEncounterID() return self.selectedEncounterID end
function GroupLootHistoryFrame:SetInfoShown(shown)
    self.ScrollBox:SetShown(shown);self.ScrollBar:SetShown(shown)
    self.EncounterDropdown:SetShown(shown);self.Timer:SetShown(shown)
    self.NoInfoString:SetShown(not shown)
end
function GroupLootHistoryFrame:Raise() self.raised=true end
GroupLootHistoryFrame:SetScript('OnShow',function(self) self:SetInfoShown(self.selectedEncounterID~=nil) end)
Minimap=frame('Minimap',UIParent);Minimap:SetSize(150,150)
MinimapCluster=frame('MinimapCluster',UIParent)
EditModeSystemSettingsDialog=frame('EditModeSystemSettingsDialog',UIParent)
function EditModeSystemSettingsDialog:UpdateDialog(system) self.attachedToSystem=system end
MinimalSliderWithSteppersMixin={Label={Right='Right'},Event={OnValueChanged='OnValueChanged'}}
function CreateMinimalSliderFormatter(_, formatter) return formatter end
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
function GameTooltip:GetOwner() return self.owner end
function GameTooltip:SetOwner(owner,anchor)
    self.owner=owner;self.anchor=anchor;self.lines={};self.title=nil;self:ClearAllPoints()
    if anchor=='ANCHOR_RIGHT' then self:SetPoint('LEFT',owner,'RIGHT',0,0) end
end
function GameTooltip:SetText(text) self.title=text end
function GameTooltip:AddLine(text) self.lines[#self.lines+1]=text end
function GameTooltip:SetMerchantItem(id) self.merchantItem=id;self:SetText('Merchant item '..id);self:AddLine('Native merchant details '..id) end
function GameTooltip:SetBuybackItem(id) self.buybackItem=id;self:SetText('Buyback item '..id);self:AddLine('Native buyback details '..id) end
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
function SetItemButtonTexture(b,t)
    b.texture=t
    local icon=b.icon or b.Icon
    if icon then icon:SetTexture(t) end
end
function SetItemButtonCount(b,n) b.count=n end
function SetItemButtonStock(b,n) b.stock=n end
function MerchantFrameItem_UpdateQuality(row)
    local border=row and row.ItemButton and row.ItemButton.IconBorder
    if border then
        border:SetSize(36,36);border:ClearAllPoints();border:SetPoint('CENTER',row.ItemButton,'CENTER')
    end
end
local clicks={}
function IsModifiedClick() return false end
function MerchantItemButton_OnClick(b,mouse) clicks[#clicks+1]={b:GetID(),MerchantFrame.selectedTab,mouse} end
function MerchantItemButton_OnModifiedClick(b,mouse) MerchantItemButton_OnClick(b,mouse) end
function GameTooltip_ShowCompareItem(tooltip) tooltip.compareCount=(tooltip.compareCount or 0)+1 end
function MerchantItemButton_OnEnter(b)
    GameTooltip:SetOwner(b,'ANCHOR_RIGHT')
    if MerchantFrame.selectedTab==1 then
        GameTooltip:SetMerchantItem(b:GetID())
        GameTooltip_ShowCompareItem(GameTooltip)
        MerchantFrame.itemHover=b:GetID()
    else
        GameTooltip:SetBuybackItem(b:GetID())
    end
    GameTooltip:Show()
    if MerchantFrame.footer and MerchantFrame.footer.Refresh then MerchantFrame.footer:Refresh() end
end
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
time = os.time
date = os.date
local ns={}
local function load(file) local f=loadfile(root..'/'..file);assert(f,'Missing addon file: '..file);f('zTweaks',ns) end
local function loadOptional(file) local f=loadfile(root..'/'..file);if f then f('zTweaks',ns) end end
load('Core.lua');load('Modules/QuestItems.lua');load('Libs/LibEditMode/namespaced.lua');loadOptional('Modules/EditModeVisibility.lua')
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
function editModeLib:AddSystemSettings(systemID,settings,systemIndex)
    self.systemSettings=self.systemSettings or {}
    self.systemSettings[tostring(systemID)..':'..tostring(systemIndex or '')]=settings
    return true
end
editModeLib.SettingType={Checkbox='checkbox',Slider='slider',Dropdown='dropdown'}
function editModeLib:RegisterCallback(name,callback)
    local previous=self.callbacks[name]
    if previous then self.callbacks[name]=function(...) previous(...);callback(...) end
    else self.callbacks[name]=callback end
end
function editModeLib:IsInEditMode() return self.editing end
function editModeLib:GetActiveLayoutName() return self.currentLayout end
ns.LibEditMode=editModeLib
load('CardArtwork.lua');load('Modules/VendorFilters.lua');load('Modules/VendorList.lua');load('Modules/Crafting.lua');loadOptional('Modules/EditModeTweaks.lua');load('Modules/StatusBarSatin.lua');loadOptional('Modules/StatusBars.lua');loadOptional('Modules/CooldownBars.lua');load('Modules/LootRollStyles.lua');loadOptional('Modules/LootRolls.lua');loadOptional('Modules/AddonCompartment.lua');loadOptional('Modules/AddonCompartmentOptions.lua')
load('Modules/LootFeedStyles.lua');load('Modules/LootFeed.lua');load('Modules/LootHistory.lua');load('Modules/LootHistoryWindow.lua')
function IsInGroup() return false end
function IsInRaid() return false end
function GetNormalizedRealmName() return 'TestRealm' end
function UnitFullName() return 'Tester', 'TestRealm' end
if not UnitClass then function UnitClass() return 'Mage', 'MAGE' end end
load('Modules/AuctionatorAutoscan.lua');loadOptional('Modules/MiscTweaks.lua');loadOptional('Modules/BagTweaks.lua');loadOptional('Modules/WaylaidMaterials.lua');loadOptional('Modules/WaylaidCosts.lua')
load('Modules/WorldMapPings.lua');load('Modules/WorldMapPingsOptions.lua');load('OptionsWindow.lua');load('OptionsControls.lua');load('Modules/VendorListOptions.lua');loadOptional('Modules/BagTweaksOptions.lua');load('Options.lua')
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
test('combo points stay dim until the existing acquisition reveal point',function()
    local testNS={RegisterModule=function(self,key,module) self.module=module end}
    assert(loadfile(root..'/Modules/ComboPlates.lua'))('zTweaks',testNS)
    local combo=assert(testNS.module)
    local oldSettings,oldArt,oldContainer,oldPoints,oldCurrentPoints=
        combo.settings,combo.art,combo.container,combo.points,combo.currentPoints
    combo.settings={animate=true}
    combo.art={icon='test-filled',slash='test-flipbook',slashSize=43,slashRows=3,
        slashColumns=8,slashFrames=24,slashDuration=1,revealStartFrame=12}
    combo.container=frame(nil,UIParent)
    combo.points={}
    combo.currentPoints=1

    combo:PlayAcquisition(1,1,'individual')
    local point=assert(combo.points[1])
    near(point.icon:GetAlpha(),.5,'the filled point is visible at half opacity from animation start')
    assert(point.icon:IsShown())
    near(point.revealAnimation.fromAlpha,.5,'the reveal begins at the same half-opacity level')
    eq(point.revealAnimation.toAlpha,1,'the filled point still reaches full opacity')
    near(point.revealAnimation.startDelay,11/24,'the reveal stays at its existing flipbook frame')
    point.animation:Finish()
    eq(point.icon:GetAlpha(),1,'the filled point is fully visible when the flipbook finishes')
    eq(point.icon:IsShown(),true)

    combo.settings,combo.art,combo.container,combo.points,combo.currentPoints=
        oldSettings,oldArt,oldContainer,oldPoints,oldCurrentPoints
end)
test('combo target changes avoid secret GUID comparisons',function()
    local testNS={RegisterModule=function(self,key,module) self.module=module end}
    assert(loadfile(root..'/Modules/ComboPlates.lua'))('zTweaks',testNS)
    local combo=assert(testNS.module)
    local plate=frame(nil,UIParent)
    local unitFrame=frame(nil,plate)
    plate.UnitFrame=unitFrame
    unitFrame.healthBar=frame(nil,unitFrame)
    local points=2
    local oldUnitExists,oldUnitCanAttack,oldGetComboPoints,oldUnitGUID,oldNamePlates=
        UnitExists,UnitCanAttack,GetComboPoints,UnitGUID,C_NamePlate
    local oldNamePlateDriver=NamePlateDriverFrame
    UnitExists=function(unit) return unit=='target' end
    UnitCanAttack=function() return true end
    GetComboPoints=function() return points end
    UnitGUID=function() error('Combo Plates must not read or compare target GUIDs') end
    C_NamePlate={GetNamePlateForUnit=function() return plate end}
    NamePlateDriverFrame=nil

    combo.class='ROGUE';combo.supported=true;combo.runtimeActive=false
    combo.settings={enabled=true,testMode=false}
    combo.currentPlate=plate;combo.currentPoints=2
    combo.CreateDisplay=function(self) self.container=self.container or frame(nil,UIParent) end
    combo.ApplyLayout=function() return {style='individual'} end
    combo.RenderPoints=function() end
    combo.StopAnimations=function(self) self.stopCount=(self.stopCount or 0)+1 end
    combo:Start()
    points=4
    combo.eventFrame.scripts.OnEvent(combo.eventFrame,'PLAYER_TARGET_CHANGED')
    eq(combo.stopCount,1,'target change resets animations even if Forever recycles the same plate frame')
    eq(combo.currentPoints,4)
    combo:Stop()
    UnitExists,UnitCanAttack,GetComboPoints,UnitGUID,C_NamePlate=
        oldUnitExists,oldUnitCanAttack,oldGetComboPoints,oldUnitGUID,oldNamePlates
    NamePlateDriverFrame=oldNamePlateDriver
end)
test('Camelot TOC loads each file once in dependency order',function()
    local toc=assert(io.open(root..'/zTweaks_Camelot.toc','r'))
    local order,last,index={},nil,0
    for line in toc:lines() do
        local path=line:match('^%s*(.-)%s*$')
        if path~='' and path:sub(1,1)~='#' then
            path=path:gsub('\\','/')
            assert(not order[path],'duplicate TOC entry: '..path)
            local file=assert(io.open(root..'/'..path,'r'),'missing TOC file: '..path)
            file:close()
            index=index+1
            order[path]=index
            last=path
        end
    end
    toc:close()
    local function before(first,second)
        assert(order[first] and order[second] and order[first]<order[second],first..' must load before '..second)
    end
    before('Modules/AddonCompartment.lua','Modules/AddonCompartmentOptions.lua')
    before('Modules/BagTweaks.lua','Modules/BagTweaksOptions.lua')
    before('Modules/BagTweaks.lua','OptionsControls.lua')
    before('Modules/BagTweaksOptions.lua','Options.lua')
    before('Modules/QuestItems.lua','Modules/VendorList.lua')
    before('Modules/AddonCompartmentOptions.lua','Options.lua')
    before('Modules/WaylaidMaterials.lua','Modules/WaylaidCosts.lua')
    before('Modules/WaylaidCosts.lua','Options.lua')
    assert(not order['Modules/WorldMapPingStore.lua'] and not order['Modules/WorldMapPings.xml'])
    before('Modules/WorldMapPings.lua','Modules/WorldMapPingsOptions.lua')
    before('Modules/WorldMapPingsOptions.lua','Options.lua')
    eq(last,'Options.lua')
end)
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
zTweaksDB={modules={auctionResolver={enabled=true},statusBars={enabled=true,widthPercent=50,barHeight=6,xpFormat='current',showRestedXP=true,showQuestXP=true}}}
zTweaksCharDB={}
event('ADDON_LOADED','zTweaks');event('PLAYER_LOGIN')
local optionsAtLogin, vendorOptionsAtLogin=zTweaksOptionsWindow,zTweaksVendorRowHeightSlider
test('WorldMap Pins uses the existing profile and settings category',function()
    local settings=ns:GetSettings('worldMapPings')
    eq(settings.enabled,true)
    eq(settings.broadcast,false)
    eq(settings.autoAccept,false)
    eq(settings.protectPersonalWaypoint,true)
    eq(settings.shareBinding,'')
    SlashCmdList.ZTWEAKS('pins')
    eq(zTweaksOptionsWindow.activeKey,'worldMapPings')
    SlashCmdList.ZTWEAKS('pings')
    eq(zTweaksOptionsWindow.activeKey,'worldMapPings')
end)
local v=ns.modules.vendorList
assert(v,'Vendor List feature must be registered separately')
local vendorReorderDefault=ns:GetSettings('vendorList').reorderAnimation
ns:GetSettings('vendorList').reorderAnimation='off'
local crafting=ns.modules.crafting
assert(crafting,'Crafting recipe styling must be registered as its own module')
local statusBars=assert(ns.modules.statusBars,'native Status Bars controls must be registered')
test('lootHistoryWorksWithFeedOffAndOpensFromBothCommands',function()
    local history=ns.LootHistory
    local link='|cff1eff00|Hitem:77|h[Test Blade]|h|r'
    local oldInfo=C_Item.GetItemInfo
    C_Item.GetItemInfo=function(itemLink)
        if itemLink and itemLink:find('item:88',1,true) then
            return 'White Token',itemLink,1,nil,nil,nil,nil,nil,nil,456
        end
        return 'Test Blade',link,2,nil,nil,nil,nil,nil,nil,123
    end
    LOOT_ITEM_SELF='You receive loot: %s.'
    LOOT_ITEM_SELF_MULTIPLE='You receive loot: %sx%d.'
    assert(not ns.LootFeed.active)
    event('CHAT_MSG_LOOT','OtherPlayer receives loot: '..link..'.')
    eq(#history.records,0)
    event('CHAT_MSG_LOOT','You receive loot: '..link..'.')
    event('LOOT_ITEM_ROLL_WON',link,1)
    event('CHAT_MSG_LOOT','You receive loot: '..link..'x2.')
    eq(#history.records,2)
    eq(history.records[2].quantity,2)
    eq(#zTweaksCharDB.lootHistory,2)
    local oldProvider=GroupLootHistoryFrame.nativeProvider
    ns:SetEnabled('lootHistory',false)
    event('CHAT_MSG_LOOT','You receive loot: '..link..'.')
    eq(#history.records,2)
    ns:SetEnabled('lootHistory',true)
    StaticPopupDialogs={}
    GroupLootHistoryFrame.ScrollBox:SetDataProvider(oldProvider)
    GroupLootHistoryFrame:Hide()
    SlashCmdList.ZTWEAKS('history')
    assert(GroupLootHistoryFrame:IsShown())
    eq(GroupLootHistoryFrame.ztView,'history')
    assert(not GroupLootHistoryFrame.ScrollBox:IsShown())
    eq(GroupLootHistoryFrame.ScrollBox.provider,oldProvider,'custom view must not replace Blizzard provider')
    local addonScroll
    for _,child in ipairs(GroupLootHistoryFrame.children) do
        if child~=GroupLootHistoryFrame.ScrollBox and child.view then addonScroll=child end
    end
    assert(addonScroll and addonScroll.provider~=oldProvider,'History owns a separate ScrollBox provider')
    GroupLootHistoryFrame:Hide()
    SlashCmdList.ZTWEAKSHISTORY()
    assert(GroupLootHistoryFrame:IsShown())
    eq(GroupLootHistoryFrame.ztView,'history')
    eq(history:GetVisibleRecords('personal',-1,'test')[1].name,'Test Blade')
    local historyTab,rollsTab,sourceMenu,qualityMenu
    for _,child in ipairs(GroupLootHistoryFrame.children) do
        if child.tooltipText=='Loot Log - zTweaks' then historyTab=child end
        if child.tooltipText=='Loot Rolls - Blizzard' then rollsTab=child end
        if child.menuGenerator then
            if child.width==110 and not sourceMenu then sourceMenu=child else qualityMenu=child end
        end
    end
    assert(historyTab and rollsTab)
    history:Open('personal')
    eq(sourceMenu.text,'Personal loot')
    eq(addonScroll.provider:GetSize(),2,'Loot Feed entry points open the personal history filter')
    history:Open('all')
    eq(sourceMenu.text,'All entries')
    local oldHistory=C_LootHistory
    C_LootHistory={GetSortedInfoForDrop=function()
        return {lootListKey=2,itemHyperlink='|cffffffff|Hitem:88|h[White Token]|h|r',allPassed=true,
            rollInfos={{playerName='Vera',state=5,playerClass='MAGE',roll=87,isWinner=false}}}
    end}
    event('LOOT_HISTORY_UPDATE_DROP',12,2)
    local visible=history:GetVisibleRecords('all',-1,'white token')
    eq(#visible,1)
    eq(visible[1].allPassed,true)
    local whiteRow
    for _,wrapper in ipairs(addonScroll.children) do
        if wrapper:IsShown() and wrapper.entry and wrapper.entry.name=='White Token' then whiteRow=wrapper end
    end
    assert(whiteRow and whiteRow.row.ItemName:GetText()=='White Token',
        'custom rows should use the native item row template')
    whiteRow.row.scripts.OnMouseUp(whiteRow.row,'LeftButton')
    local expandedRow
    for _,wrapper in ipairs(addonScroll.children) do
        if wrapper:IsShown() and wrapper.entry and wrapper.entry.name=='White Token' then expandedRow=wrapper end
    end
    assert(expandedRow and expandedRow.height>58,'expanded details should increase the list extent')
    local sawRoll=false
    for _,region in ipairs(expandedRow.children) do
        if region.text and region.text:find('Vera',1,true) and region.text:find('87',1,true) then sawRoll=true end
    end
    assert(sawRoll,'expanded group rows should display recorded player choices and roll values')
    assert(sourceMenu and qualityMenu)
    local sourceChoices={}
    sourceMenu.menuGenerator(nil,{CreateRadio=function(_,label,_,selectChoice) sourceChoices[label]=selectChoice end})
    sourceChoices['Group rolls']()
    eq(addonScroll.provider:GetSize(),1,'the type filter should restrict the mixed history')
    sourceChoices['All entries']()
    eq(addonScroll.provider:GetSize(),3,'the all filter should restore personal and group records')
    GroupLootHistoryFrame.selectedEncounterID=1
    rollsTab.scripts.OnClick()
    eq(GroupLootHistoryFrame.ztView,'native')
    assert(GroupLootHistoryFrame.ScrollBox:IsShown())
    eq(GroupLootHistoryFrame.ScrollBox.provider,oldProvider)
    historyTab.scripts.OnClick()
    eq(GroupLootHistoryFrame.ztView,'history')
    assert(not GroupLootHistoryFrame.ScrollBox:IsShown())
    GroupLootHistoryFrame:SetInfoShown(false)
    assert(not GroupLootHistoryFrame.ScrollBox:IsShown(),'Blizzard refresh must not expose native rows in History view')
    local oldModified=IsModifiedClick
    IsModifiedClick=function() return false end
    C_LootHistory=oldHistory
    ns:SetEnabled('lootHistory',false)
    GroupLootHistoryFrame:Hide();GroupLootHistoryFrame:Show()
    eq(GroupLootHistoryFrame.ztView,'native','/loot default should remain native when history tracking is disabled')
    ns:SetEnabled('lootHistory',true)
    GroupLootHistoryFrame:Hide();GroupLootHistoryFrame:Show()
    eq(GroupLootHistoryFrame.ztView,'history','/loot opens the History view by default when tracking is enabled')
    GroupLootHistoryFrame:Hide()
    SlashCmdList.ZTWEAKSHISTORY()
    eq(GroupLootHistoryFrame.ztView,'history','/lh explicitly opens History')
    IsModifiedClick=oldModified
    GroupLootHistoryFrame:Hide()
    history:Clear()
    C_Item.GetItemInfo=oldInfo
end)
test('obsolete auction resolver module and saved settings are removed',function()
    eq(ns.modules.auctionResolver,nil,'the obsolete resolver must not register')
    eq(ns.settingsCategories.auctionResolver,nil,'the resolver Settings category must be removed')
    eq(zTweaksAuctionResolverEnabled,nil,'the resolver toggle must be removed')
    eq(zTweaksDB.modules.auctionResolver,nil,'old account settings must be cleaned up')
    zTweaksCharDB.modules={auctionResolver={enabled=true}}
    event('ADDON_LOADED','zTweaks')
    eq(zTweaksCharDB.modules.auctionResolver,nil,'old character settings must be cleaned up')
    zTweaksCharDB.modules=nil
    local f=assert(io.open(root..'/zTweaks_Camelot.toc','r'));local toc=f:read('*a');f:close()
    assert(not toc:find('AuctionResolver',1,true),'the addon manifest must no longer load the resolver')
end)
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
    eq(nativeRecord.isActionUsable,true,'native entries retain Blizzard-owned click dispatch')
    eq(nativeRecord.status,'native Blizzard action handled by original menu')
    local atlas=module.sourceRecords['ldb:AtlasMenu']
    assert(atlas and atlas.isActionUsable,'callable LDB launcher should be retained as a usable source')
    eq(atlas.includedByDefault,false,'standalone LDB launchers should start Available')
    local value=module.sourceRecords['ldb:StatusValue']
    assert(value,'LDB data-only sources should be discoverable')
    eq(value.includedByDefault,false,'standalone LDB data sources should start Available')
    local button=module.sourceRecords['minimap:libdbicon10_hiddenbutton']
    assert(button and button.originalFrame==dbButtons.HiddenButton,'LibDBIcon should retain its own minimap source record')
    eq(button.sourceKind,'minimap');eq(button.includedByDefault,true)
    eq(module.sourceRecords['ldb:HiddenButton'].includedByDefault,false,'LDB source remains Available by default')
    eq(module.autoMatches['ldb:HiddenButton'],button.sourceId,'explicit LibDBIcon/LDB pair must merge into one shortcut')
    eq(button.isActionUsable,true,'the associated LDB click action should be usable')
    assert(module.sourceRecords['minimap:CustomTrackerMinimapButton'],'targeted minimap child inspection should discover identifiable custom buttons')
    eq(module.sourceRecords['minimap:MinimapZoomIn'],nil,'Blizzard zoom controls must be excluded')
    eq(dbButtons.HiddenButton:IsShown(),false,'included callable LibDBIcon sources may hide their safe original button')
    eq(clicked,0,'discovery must never invoke third-party click callbacks')
    local beforeNativeRegister=module.discoveryPasses
    AddonCompartmentFrame:RegisterAddon({text='Late Native',addonName='LateNative',func=function() end})
    flush()
    eq(module.discoveryPasses,beforeNativeRegister+1,'native RegisterAddon hook should queue one discovery pass')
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
test('addon compartment independently controls native menu inclusion and minimap button visibility',function()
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
    local id=module.sourceRecords['minimap:libdbicon10_visible'].sourceId
    module:SetEntryPreference(id,'keepMinimapButton',true)
    eq(button:IsShown(),true,'Keep visible should immediately restore the source')
    module:SetEntryPreference(id,'keepMinimapButton',false)
    eq(button:IsShown(),false)
    module:SetEntryPreference(id,'included',false)
    eq(button:IsShown(),false,'moving a source to Available must NOT restore its original button')
    eq(module.includedEntries[1] and module.includedEntries[1].sourceId==id, false, 'hidden shortcut is excluded from native menu')
    module:SetEntryPreference(id,'minimapButtonVisible',true)
    eq(button:IsShown(),true,'an excluded entry can independently show its minimap button')
    module:SetEntryPreference(id,'included',true)
    eq(button:IsShown(),true,'an included entry can also show its minimap button')
    module:SetEntryPreference(id,'minimapButtonVisible',false)
    eq(button:IsShown(),false,'per-entry Hide must override previous legacy Keep preference')
    module:SetEntryPreference(id,'included',false)
    eq(button:IsShown(),false,'both shortcut surfaces can be hidden simultaneously')
    module:SetEntryPreference(id,'minimapButtonVisible',nil)
    eq(button:IsShown(),false,'global Hide default applies regardless of menu inclusion')
    module:SetEntryPreference(id,'keepMinimapButton',true) -- pre-update SavedVariables
    eq(button:IsShown(),true,'legacy keep-visible preferences remain supported')
    module:SetEntryPreference(id,'minimapButtonVisible',false)
    eq(button:IsShown(),false,'explicit modern preference supersedes legacy visibility setting')
    module:SetEntryPreference(id,'minimapButtonVisible',nil)
    eq(button:IsShown(),false,'reset must not resurrect a legacy keep-visible override')
    module.settings.hideOriginalButtons=false
    module:OnSettingsChanged('hideOriginalButtons')
    eq(button:IsShown(),true,'global Show default applies even when excluded from menu')
    module:SetEntryPreference(id,'minimapButtonVisible',false)
    eq(button:IsShown(),false,'per-entry Hide overrides global Show')
    module:SetEntryPreference(id,'minimapButtonVisible',nil)
    eq(button:IsShown(),true,'clearing an override returns to global default')
    module.settings.hideOriginalButtons=true
    module:OnSettingsChanged('hideOriginalButtons')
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
test('addon compartment uses Blizzard native renderer and dispatches imported LDB actions',function()
    local module=ns.modules.addonCompartment
    local oldLibStub=LibStub
    local clicks,tooltips={},0
    local object={type='launcher',text='Test Launcher',OnClick=function(context,button) clicks[#clicks+1]={context,button} end,
        OnTooltipShow=function(tooltip) tooltips=tooltips+1;tooltip:SetText('Launcher details') end}
    local ldb={DataObjectIterator=function() return next,{Launcher=object},nil end,GetDataObjectByName=function(_,name) if name=='Launcher' then return object end end}
    LibStub=setmetatable({}, {__call=function(_,name) if name=='LibDataBroker-1.1' then return ldb end end})
    ns:SetEnabled('addonCompartment',true)
    module:SetEntryPreference('ldb:Launcher','included',true)
    eq(AddonCompartmentFrame:IsShown(),true,'the original Blizzard counter button remains')
    eq(module.menuButton,nil,'zTweaks must not create its own minimap launcher')
    eq(module.menuFrame,nil,'zTweaks must not render its own competing popup')
    local data
    for _, item in ipairs(AddonCompartmentFrame.registeredAddons) do
        if item.text=='Test Launcher' then data=item;break end
    end
    assert(data and type(data.func)=='function','LDB launcher must be added to the original Blizzard registry')
    local context=CreateFrame('Button',nil,UIParent)
    data.func(context,{buttonName='RightButton'})
    eq(clicks[1][2],'RightButton','right-click is forwarded from Blizzard callback data')
    data.funcOnEnter(context)
    eq(tooltips,1,'LDB tooltip callback remains available')
    local nativeCount=#AddonCompartmentFrame.registeredAddons
    module:Reconcile()
    eq(#AddonCompartmentFrame.registeredAddons,nativeCount,'rebuild must not duplicate native menu entries')
    ns:OpenOptions('addonCompartment')
    eq(zTweaksOptionsWindow.activeKey,'addonCompartment')
    assert(zTweaksAddonCompartmentToggle and zTweaksAddonCompartmentHideButtons,'global feature toggles should be exposed')
    module.searchBox:SetText('Test Launcher')
    eq(module.includedList.rows[1].record.sourceId,'ldb:Launcher','shared search should filter the Included list')
    eq(module.availableList.rows[1] and module.availableList.rows[1]:IsShown() or false,false,'search should also filter Available entries')
    module.searchBox:SetText('')
    ns:SetEnabled('addonCompartment',false)
    for _,item in ipairs(AddonCompartmentFrame.registeredAddons) do
        assert(item~=data,'native registry must discard synthetic sources on disable')
    end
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
test('addon compartment merges broker, minimap, and Blizzard data without duplicate shortcuts',function()
    local module=ns.modules.addonCompartment
    local previousLibStub,previousApi=LibStub,C_AddOns
    local previousNative=AddonCompartmentFrame.registeredAddons
    local question='Interface\\Icons\\INV_Misc_QuestionMark'
    local native={text='My Layer Tracker',addonName='MyLayerTracker',icon=question,func=function() end}
    AddonCompartmentFrame.registeredAddons={native}
    C_AddOns={GetNumAddOns=function() return 1 end,
        GetAddOnInfo=function() return 'MyLayerTracker','My Layer Tracker' end,
        GetAddOnMetadata=function(_,key) if key=='IconTexture' then return 'toc-fallback-icon' end end}
    local object={type='launcher',label='Stats (different label)',icon=question,OnClick=function() end}
    local objects={MyLayerTracker=object,Unrelated={type='launcher',label='Extra stats',icon='stats-icon',OnClick=function() end}}
    local ldb={DataObjectIterator=function() return next,objects,nil end,GetDataObjectByName=function(_,name) return objects[name] end}
    local button=CreateFrame('Button','LibDBIcon10_MyLayerTracker',Minimap)
    button.icon=button:CreateTexture(nil,'ARTWORK');button.icon:SetTexture('real-minimap-art')
    local dbicon={objects={MyLayerTracker=button},GetButtonList=function() return {'MyLayerTracker'} end,
        GetMinimapButton=function() return button end}
    LibStub=setmetatable({}, {__call=function(_,name)
        if name=='LibDataBroker-1.1' then return ldb end
        if name=='LibDBIcon-1.0' then return dbicon end
    end})
    module.installedTitles=nil
    ns:SetEnabled('addonCompartment',true)
    local ldbRecord=assert(module.sourceRecords['ldb:MyLayerTracker'])
    eq(ldbRecord.includedByDefault,false,'broker objects are optional even when they expose an icon')
    local minimap=assert(module.sourceRecords['minimap:libdbicon10_mylayertracker'])
    eq(minimap.icon,'real-minimap-art','minimap artwork has priority over broker question-mark placeholders')
    eq(module.autoMatches[ldbRecord.sourceId],'blizzard:MyLayerTracker','broker and LibDBIcon match the native entry by explicit identity')
    local merged
    local count=0
    for _, record in ipairs(module.includedEntries) do
        if record.sourceId=='blizzard:MyLayerTracker' then merged=record;count=count+1 end
    end
    eq(count,1,'Blizzard + broker + minimap expose one menu entry')
    eq(merged.displayLabel,'My Layer Tracker','native display title is preserved')
    eq(merged.icon,'real-minimap-art','merged presentation reuses the minimap icon')
    eq(native.icon,'real-minimap-art','native placeholder is temporarily replaced with resolved icon')
    local beforeRefresh=AddonCompartmentFrame.displayUpdates or 0
    button.icon:SetTexture('updated-minimap-art')
    module:RefreshDiscovery()
    eq(native.icon,'updated-minimap-art','native icon follows changes from the original minimap artwork')
    assert((AddonCompartmentFrame.displayUpdates or 0)>beforeRefresh,'renderer must update when icons change but menu entry identities do not')
    eq(module.sourceRecords['ldb:Unrelated'].includedByDefault,false,'unrelated broker-only objects start Available')
    local unrelatedIncluded=false
    for _, record in ipairs(module.includedEntries) do
        if record.sourceId=='ldb:Unrelated' then unrelatedIncluded=true end
    end
    eq(unrelatedIncluded,false,'broker-only objects are not added to the compartment until opted in')
    -- All attributes borrowed from native entries must be restored on disable.
    ns:SetEnabled('addonCompartment',false)
    eq(native.icon,question,'native Blizzard icon is restored without changing callbacks')
    AddonCompartmentFrame.registeredAddons=previousNative
    C_AddOns=previousApi;LibStub=previousLibStub;module.installedTitles=nil
end)
test('addon compartment finds artwork in a custom frame and uses TOC title',function()
    local module=ns.modules.addonCompartment
    local oldApi,oldLibStub=C_AddOns,LibStub
    C_AddOns={GetNumAddOns=function() return 1 end,
        GetAddOnInfo=function() return 'MyLayerTracker','My Layer Tracker' end}
    LibStub=nil
    local button=CreateFrame('Button','MyLayerTrackerMinimapButton',Minimap)
    local texture=button:CreateTexture(nil,'ARTWORK');texture.objectType='Texture';texture:SetTexture('custom-frame-art');texture:SetSize(20,20)
    button.GetRegions=function() return texture end
    button:SetScript('OnClick',function() end)
    module.installedTitles=nil
    ns:SetEnabled('addonCompartment',true)
    local source=assert(module.sourceRecords['minimap:MyLayerTrackerMinimapButton'])
    eq(source.displayName,'My Layer Tracker','TOC title is used instead of raw frame name')
    eq(source.icon,'custom-frame-art','custom minimap frame artwork is reused')
    ns:SetEnabled('addonCompartment',false)
    C_AddOns=oldApi;LibStub=oldLibStub;module.installedTitles=nil
end)
test('addon compartment prefers actual minimap artwork over border and black background',function()
    local module=ns.modules.addonCompartment
    local oldApi,oldLibStub=C_AddOns,LibStub
    C_AddOns={GetNumAddOns=function() return 1 end,
        GetAddOnInfo=function() return 'MyLayerTracker','My Layer Tracker' end,
        GetAddOnMetadata=function(_,key) return key=='IconTexture' and 'toc-icon' or nil end}
    LibStub=nil
    local button=CreateFrame('Button','MyLayerTrackerMinimapButton',Minimap)
    local background=button:CreateTexture(nil,'BACKGROUND')
    background.objectType='Texture';background:SetTexture('Interface\\Minimap\\UI-Minimap-Background')
    background.GetDrawLayer=function() return 'BACKGROUND' end
    background:SetSize(25,25)
    local border=button:CreateTexture(nil,'OVERLAY')
    border.objectType='Texture';border:SetTexture('Interface\\Minimap\\MiniMap-TrackingBorder')
    border.GetDrawLayer=function() return 'OVERLAY' end
    border:SetSize(53,53)
    local artwork=button:CreateTexture(nil,'ARTWORK')
    artwork.objectType='Texture';artwork:SetTexture('the-real-minimap-icon')
    artwork.GetDrawLayer=function() return 'ARTWORK' end
    artwork:SetSize(20,20)
    button.GetRegions=function() return background,border,artwork end
    button:SetScript('OnClick',function() end)
    module.installedTitles=nil
    ns:SetEnabled('addonCompartment',true)
    local source=assert(module.sourceRecords['minimap:MyLayerTrackerMinimapButton'])
    eq(source.icon,'the-real-minimap-icon','skip stock round frame and black backdrop')
    local descriptor=module.syntheticBySource[source.sourceId]
    assert(descriptor,'the native compartment should receive this source')
    eq(descriptor.icon,'the-real-minimap-icon','actual minimap icon passed to Blizzard')
    local before=AddonCompartmentFrame.displayUpdates or 0
    artwork:SetTexture('the-icon-after-refresh')
    module:RefreshDiscovery()
    eq(descriptor.icon,'the-icon-after-refresh','synthetic native descriptor follows the minimap source texture')
    assert((AddonCompartmentFrame.displayUpdates or 0)>before,'refreshes the native dropdown even when only a synthetic icon changed')
    ns:SetEnabled('addonCompartment',false)
    C_AddOns=oldApi;LibStub=oldLibStub;module.installedTitles=nil
end)
test('addon compartment uses AddOn List icon if minimap contains only decoration',function()
    local module=ns.modules.addonCompartment
    local oldApi,oldLibStub=C_AddOns,LibStub
    C_AddOns={GetNumAddOns=function() return 1 end,
        GetAddOnInfo=function() return 'MyLayerTracker','My Layer Tracker' end,
        GetAddOnMetadata=function(_,key) return key=='IconTexture' and 'toc-actual-icon' or nil end}
    LibStub=nil
    local button=CreateFrame('Button','MyLayerTrackerMinimapButton',Minimap)
    local black=button:CreateTexture(nil,'BACKGROUND')
    black.objectType='Texture';black:SetTexture('Interface\\Minimap\\UI-Minimap-Background')
    button.GetRegions=function() return black end
    button:SetNormalTexture('Interface\\Minimap\\MiniMap-TrackingBorder')
    button:SetScript('OnClick',function() end)
    module.installedTitles=nil
    ns:SetEnabled('addonCompartment',true)
    local source=assert(module.sourceRecords['minimap:MyLayerTrackerMinimapButton'])
    eq(source.icon,nil,'a black minimap background is not a valid addon icon')
    local entry
    for _, item in ipairs(module.includedEntries) do
        if item.sourceId==source.sourceId then entry=item end
    end
    eq(entry.icon,'toc-actual-icon','recover the actual AddOn List artwork from TOC metadata')
    eq(module.syntheticBySource[entry.sourceId].icon,'toc-actual-icon','native compartment gets the recovered icon')
    ns:SetEnabled('addonCompartment',false)
    C_AddOns=oldApi;LibStub=oldLibStub;module.installedTitles=nil
end)
test('addon compartment sends a minimap atlas name instead of uncropped sprite sheet',function()
    local module=ns.modules.addonCompartment
    local oldApi,oldLibStub=C_AddOns,LibStub
    C_AddOns={GetNumAddOns=function() return 1 end,
        GetAddOnInfo=function() return 'MyLayerTracker','My Layer Tracker' end}
    LibStub=nil
    local button=CreateFrame('Button','MyLayerTrackerMinimapButton',Minimap)
    local region=button:CreateTexture(nil,'ARTWORK')
    region.objectType='Texture';region:SetTexture('a-full-sprite-sheet');region:SetAtlas('a-specific-icon-atlas');region:SetSize(20,20)
    region.GetDrawLayer=function() return 'ARTWORK' end
    button.GetRegions=function() return region end
    button:SetScript('OnClick',function() end)
    module.installedTitles=nil
    ns:SetEnabled('addonCompartment',true)
    local source=assert(module.sourceRecords['minimap:MyLayerTrackerMinimapButton'])
    eq(source.icon,nil,'never send an uncropped sprite sheet as icon')
    eq(source.iconAtlas,'a-specific-icon-atlas')
    local descriptor=assert(module.syntheticBySource[source.sourceId])
    eq(descriptor.iconAtlas,'a-specific-icon-atlas','preserve atlas name for native renderer')
    eq(descriptor.icon,nil,'do not override atlas with a placeholder or full sprite sheet')
    ns:SetEnabled('addonCompartment',false)
    C_AddOns=oldApi;LibStub=oldLibStub;module.installedTitles=nil
end)
test('addon compartment ignores numeric FileIDs of stock minimap decoration',function()
    local module=ns.modules.addonCompartment
    local oldApi,oldLibStub,oldFileID=C_AddOns,LibStub,GetFileIDFromPath
    C_AddOns={GetNumAddOns=function() return 1 end,
        GetAddOnInfo=function() return 'MyLayerTracker','My Layer Tracker' end,
        GetAddOnMetadata=function(_,key) return key=='IconTexture' and 'toc-numeric-recovery' or nil end}
    LibStub=nil
    GetFileIDFromPath=function(path)
        local lower=path:lower()
        if lower:find('background',1,true) then return 900001 end
        if lower:find('trackingborder',1,true) then return 900002 end
        return 900003
    end
    local button=CreateFrame('Button','MyLayerTrackerMinimapButton',Minimap)
    local background=button:CreateTexture(nil,'BACKGROUND')
    background.objectType='Texture';background:SetTexture(900001)
    background.GetDrawLayer=function() return 'BACKGROUND' end
    background:SetSize(20,20)
    local border=button:CreateTexture(nil,'OVERLAY')
    border.objectType='Texture';border:SetTexture(900002)
    border.GetDrawLayer=function() return 'OVERLAY' end
    border:SetSize(53,53)
    button.GetRegions=function() return background,border end
    button:SetScript('OnClick',function() end)
    module.installedTitles=nil
    ns:SetEnabled('addonCompartment',true)
    local record=assert(module.sourceRecords['minimap:MyLayerTrackerMinimapButton'])
    eq(record.icon,nil,'do not misidentify numeric fileID of background as the addon icon')
    local descriptor=assert(module.syntheticBySource[record.sourceId])
    eq(descriptor.icon,'toc-numeric-recovery','when the only textures are decoration, use the TOC icon')
    ns:SetEnabled('addonCompartment',false)
    GetFileIDFromPath=oldFileID;C_AddOns=oldApi;LibStub=oldLibStub;module.installedTitles=nil
end)
test('addon compartment configuration is scrollable and native controls are retained',function()
    local module=ns.modules.addonCompartment
    ns:OpenOptions('addonCompartment')
    local viewport=zTweaksOptionsWindow.content
    eq(viewport.child,module.optionsPage,'the shared viewport hosts Addon Compartment')
    eq(module.optionsContent:GetParent(),module.optionsPage)
    assert(module.optionsContent:GetHeight()>0,
        'content must expose its height for outer scrolling')
    zTweaksOptionsWindow:SetSize(560,380)
    local _,_,includedY=module.includedList:GetPoint()
    local _,_,availableY=module.availableList:GetPoint()
    assert(availableY<includedY,'entry lists should stack in a narrow window')
    assert(module.optionsStatus:GetWidth()<module.optionsContent:GetWidth(),
        'status text should be width-limited and never write across adjacent controls')
    eq(module.includedList:GetHeight(),184,'both entry lists should have bounded scroll viewports')
    assert(module.minimapVisibilityDefaultButton, 'entry button visibility override must have a restore-default control')
    assert(module.keepButtonCheck.Text:GetText():find('Show original minimap button'), 'button toggle wording must be independent of list inclusion')
    eq(module.availableList:GetHeight(),184)
    assert(module.includedList.insetBackground and module.includedList.insetBackground.color,
        'included entries need a bounded dark background')
    assert(module.availableList.insetBackground and module.availableList.insetBackground.color,
        'available entries need a bounded dark background')
    ns:SetEnabled('addonCompartment',true)
    eq(module.menuButton,nil,'native layout must not add a second visible cogwheel')
    eq(module.menuFrame,nil,'native layout must not create its own dropdown')
    eq(AddonCompartmentFrame:IsShown(),true,'Blizzard original counter button must remain')
    local manualName='CustomTrackerMinimapButton'
    if not _G[manualName] then
        local button=CreateFrame('Button',manualName,Minimap)
        button:SetScript('OnClick',function() end)
    end
    local custom=module:ResolveManual('frame',manualName)
    assert(custom and custom.isActionUsable,
        'explicit manual registration must accept custom frames with Minimap in the name')
    module:RemoveManual('frame',manualName)
    ns:SetEnabled('addonCompartment',false)
end)
test('addon compartment filters official entries and restores them on disable',function()
    local module=ns.modules.addonCompartment
    local registry=AddonCompartmentFrame.registeredAddons
    AddonCompartmentFrame.registeredAddons={
        {text='AtlasLoot',addonName='AtlasLoot',func=function() end},
        {text='Memento',addonName='Memento',func=function() end},
    }
    ns:SetEnabled('addonCompartment',true)
    assert(#AddonCompartmentFrame.registeredAddons>=2,'default native items must stay included')
    module:SetEntryPreference('blizzard:AtlasLoot','included',false)
    for _,entry in ipairs(AddonCompartmentFrame.registeredAddons) do
        assert(entry.text~='AtlasLoot','excluded Blizzard entry must be omitted by the native menu')
    end
    module:SetEntryPreference('blizzard:AtlasLoot','included',true)
    assert(#AddonCompartmentFrame.registeredAddons>=2,'reinclude must restore the Blizzard entry')
    ns:SetEnabled('addonCompartment',false)
    eq(#AddonCompartmentFrame.registeredAddons,2,'disabling restores both original registrations')
    eq(AddonCompartmentFrame.registeredAddons[1].text,'AtlasLoot','original native registration order is preserved')
    AddonCompartmentFrame.registeredAddons=registry
end)
test('addon compartment preserves Blizzard clock and hides usable custom addon shortcuts',function()
    local module=ns.modules.addonCompartment
    local clock=CreateFrame('Button','TimeManagerClockButton',Minimap)
    clock:SetScript('OnClick',function() end)
    local custom=CreateFrame('Button','MyUtilityMinimapButton',Minimap)
    custom:SetScript('OnClick',function() end)
    ns:SetEnabled('addonCompartment',true)
    eq(clock:IsShown(),true,'Blizzard clock must remain visible')
    eq(module.sourceRecords['minimap:TimeManagerClockButton'],nil,'clock must not be imported as an addon')
    eq(custom:IsShown(),false,'included unprotected custom addon shortcuts should be hidden')
    ns:SetEnabled('addonCompartment',false)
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
    assert(#timers>=timerCount,'finite startup rescan timers are allowed; OnUpdate polling is forbidden')
    ns:SetEnabled('addonCompartment',false)
    LibStub=oldLibStub
end)
test('addon titles are resolved from Forever addon metadata for custom minimap shortcuts',function()
    local module=ns.modules.addonCompartment
    local savedAPI=C_AddOns
    C_AddOns={
        GetNumAddOns=function() return 1 end,
        GetAddOnInfo=function(index) if index==1 then return 'FancyTracker','Fancy Tracker' end end,
    }
    local tracker=CreateFrame('Button','FancyTrackerMinimapButton',Minimap)
    tracker:SetScript('OnClick',function() end)
    local clockAddon=CreateFrame('Button','FancyClockMinimapButton',Minimap)
    clockAddon:SetScript('OnClick',function() end)
    local wowClock=CreateFrame('Button','TimeManagerClockButton2',Minimap)
    wowClock:SetScript('OnClick',function() end)
    module.installedTitles=nil -- simulates the runtime addon-list cache after loading an addon
    ns:SetEnabled('addonCompartment',true)
    local record=module.sourceRecords['minimap:FancyTrackerMinimapButton']
    assert(record,'recognizable custom minimap button is imported')
    eq(record.displayName,'Fancy Tracker','use .toc Title for an identified addon')
    eq(record.ownerHint,'FancyTracker','record the owning addon folder')
    eq(tracker:IsShown(),false,'included custom button should be hidden once imported')
    eq(clockAddon:IsShown(),false,'an unrelated clock addon should not be confused with Blizzard clock')
    eq(wowClock:IsShown(),true,'Blizzard game clock must remain visible')
    ns:SetEnabled('addonCompartment',false)
    eq(tracker:IsShown(),true,'disabling restores imported custom buttons')
    C_AddOns=savedAPI
end)
test('addon compartment recognizes Leatrix Plus wrapper names and rehides reshowed icons',function()
    local module=ns.modules.addonCompartment
    local savedAPI=C_AddOns
    C_AddOns={
        GetNumAddOns=function() return 2 end,
        GetAddOnInfo=function(index)
            if index==1 then return 'MyLayerTracker','MyLayerTracker' end
            if index==2 then return 'ForeverPulse','Forever Pulse' end
        end,
    }
    module.installedTitles=nil
    local layer=CreateFrame('Button','LeaPlusCustomIcon_MyLayerTrackerMinimapButton',Minimap)
    layer:SetScript('OnClick',function() end)
    local wrappedClock=CreateFrame('Button','LeaPlusCustomIcon_TimeManagerClockButton',Minimap)
    wrappedClock:SetScript('OnClick',function() end)
    local pulse=CreateFrame('Button','LeaPlusCustomIcon_ForeverPulseBoutonMinimap',Minimap)
    pulse:SetScript('OnClick',function() end)
    ns:SetEnabled('addonCompartment',true)
    local layerRec=assert(module.sourceRecords['minimap:LeaPlusCustomIcon_MyLayerTrackerMinimapButton'])
    eq(layerRec.displayName,'MyLayerTracker','wrapper display must identify original addon')
    local pulseRec=assert(module.sourceRecords['minimap:LeaPlusCustomIcon_ForeverPulseBoutonMinimap'])
    eq(pulseRec.displayName,'Forever Pulse','TOC metadata title should be used for wrapper')
    eq(layer:IsShown(),false,'Leatrix managed button should be hidden on takeover')
    eq(wrappedClock:IsShown(),true,'wrapped Blizzard clock must also remain visible')
    eq(module.sourceRecords['minimap:LeaPlusCustomIcon_TimeManagerClockButton'],nil,
        'wrapped clock is not an addon shortcut')
    layer:Show() -- Leatrix may reshow buttons during minimap reflow
    eq(layer:IsShown(),false,'later Leatrix Show() must not leave imported button visible')
    ns:SetEnabled('addonCompartment',false)
    eq(layer:IsShown(),true,'stop must restore the formerly visible wrapper')
    layer:Hide()
    ns:SetEnabled('addonCompartment',true)
    layer:Show()
    eq(layer:IsShown(),false,'initially hidden icon must also be kept hidden while module enabled')
    ns:SetEnabled('addonCompartment',false)
    eq(layer:IsShown(),false,'stop must not show wrapper that was initially hidden')
    C_AddOns=savedAPI
end)
test('addon compartment imports nested minimap icons without Leatrix Plus',function()
    local module=ns.modules.addonCompartment
    local host=CreateFrame('Frame','LeaPlusAbsentMinimapIconContainer',Minimap)
    local nested=CreateFrame('Button','InnerTrackerMinimapButton',host)
    nested:SetScript('OnClick',function() end)
    ns:SetEnabled('addonCompartment',true)
    local record=assert(module.sourceRecords['minimap:InnerTrackerMinimapButton'],
        'detect addon shortcut in a nested minimap icon container')
    eq(record.displayName,'InnerTracker','strip standard suffixes without depending on Leatrix Plus')
    eq(nested:IsShown(),false,'nested imported icon should be hidden')
    ns:SetEnabled('addonCompartment',false)
    eq(nested:IsShown(),true,'nested icon is restored on stop')
end)
test('addon compartment finds UIParent-anchored minimap buttons without Leatrix or LibStub',function()
    local module=ns.modules.addonCompartment
    local oldEnumerate=EnumerateFrames
    local oldLibStub=LibStub
    local tracker=CreateFrame('Button','DetachedTrackerMinimapButton',UIParent)
    tracker:SetScript('OnClick',function() end)
    tracker:SetPoint('CENTER',Minimap,'CENTER',55,0)
    local distant=CreateFrame('Button','DistantExampleMinimapButton',UIParent)
    distant:SetScript('OnClick',function() end)
    distant.centerX,distant.centerY=120,200
    local clock=CreateFrame('Button','TimeManagerClockButton',UIParent)
    clock:SetScript('OnClick',function() end)
    local found={tracker,distant,clock}
    EnumerateFrames=function(prev)
        if prev==nil then return found[1] end
        for i,item in ipairs(found) do if prev==item then return found[i+1] end end
    end
    LibStub=nil
    ns:SetEnabled('addonCompartment',true)
    assert(module.sourceRecords['minimap:DetachedTrackerMinimapButton'],
        'UIParent-anchored shortcut must be discovered even without Leatrix or LibDBIcon')
    eq(tracker:IsShown(),false,'imported UIParent-anchored button must be hidden')
    eq(distant:IsShown(),true,'unrelated distant button must not be imported or hidden')
    eq(clock:IsShown(),true,'stock clock must not be hidden by global frame scan')
    ns:SetEnabled('addonCompartment',false)
    eq(tracker:IsShown(),true,'globally discovered button is restored when disabled')
    EnumerateFrames=oldEnumerate
    LibStub=oldLibStub
end)
test('addon compartment refreshes discoveries when hovering the native counter',function()
    local module=ns.modules.addonCompartment
    ns:SetEnabled('addonCompartment',true)
    local name='zTweaksLateRegisteredMinimapButton'
    local late=CreateFrame('Button',name,Minimap)
    late:SetScript('OnClick',function() end)
    local handler=AddonCompartmentFrame:GetScript('OnEnter')
    assert(type(handler)=='function','native compartment hover should have a lazy refresh hook')
    handler(AddonCompartmentFrame)
    flush()
    assert(module.sourceRecords['minimap:'..name], 'late minimap shortcut should be imported without opening the options page')
    eq(late:IsShown(),false,'late import automatically hides its original button')
    ns:SetEnabled('addonCompartment',false)
end)
test('zTweaks standalone options build lazily and preserve settings scope',function()
    eq(optionsAtLogin,nil,'slash commands must not construct the window at login')
    eq(vendorOptionsAtLogin,nil,'Vendor controls must be built lazily')
    local home=assert(zTweaksOptions)
    local launcher=home.children[#home.children]
    launcher.scripts.OnClick(launcher)
    local window=assert(zTweaksOptionsWindow)
    eq(window:GetParent(),UIParent)
    local drag,resize
    for _,child in ipairs(window.children) do
        if child.scripts.OnDragStart then drag=child end
        if child.scripts.OnMouseDown then resize=child end
    end
    drag.scripts.OnDragStart(drag)
    eq(window.moving,true)
    window.centerX,window.centerY=1000,550
    drag.scripts.OnDragStop(drag)
    eq(zTweaksDB.optionsWindow.x,70)
    eq(zTweaksDB.optionsWindow.y,30)
    resize.scripts.OnMouseDown(resize,'LeftButton')
    eq(window.sizing,'BOTTOMRIGHT')
    window:SetSize(940,690)
    resize.scripts.OnMouseUp(resize)
    eq(zTweaksDB.optionsWindow.width,940)
    eq(zTweaksDB.optionsWindow.height,690)
    window:Hide()
    SlashCmdList.ZTWEAKS('')
    local point,_,_,x,y=window:GetPoint()
    eq(point,'CENTER');eq(x,70);eq(y,30)
    eq(window:GetWidth(),940);eq(window:GetHeight(),690)
    window:Hide()
    zTweaksDB.optionsWindow.width,zTweaksDB.optionsWindow.height='invalid',-1
    zTweaksDB.optionsWindow.x=9999
    SlashCmdList.ZTWEAKS('')
    point,_,_,x,y=window:GetPoint()
    eq(point,'CENTER');eq(x,0);eq(y,0)
    eq(window.activeKey,'overview')
    eq(zTweaksVendorRowHeightSlider,nil,'Overview must not construct Vendor controls')
    eq(window:GetWidth(),780)
    eq(window:GetHeight(),600)
    assert(window.sidebar~=window.content)
    assert(window.pages.overview:GetHeight()>0, 'Welcome should use the scroll layout')
    eq(UISpecialFrames[#UISpecialFrames],window:GetName())

    SlashCmdList.ZTWEAKS('vendor list')
    eq(window.activeKey,'vendorList')
    local slider=assert(zTweaksVendorRowHeightSlider)
    local settings=ns:GetSettings('vendorList')
    local oldHeight=settings.rowHeight
    slider:SetValue(34)
    eq(settings.rowHeight,34)
    eq(ns.modules.vendorList.rowHeight,34)
    slider:SetValue(oldHeight)
    local function Pick(dropdown,value)
        dropdown.menuGenerator(dropdown,{
            CreateRadio=function(_,_,selected,choose,key)
                if key==value then choose(key);assert(selected(key)) end
            end,
        })
    end
    Pick(zTweaksVendorReorderAnimation,'slow')
    Pick(zTweaksVendorTooltipAnchorPoint,'BOTTOMLEFT')
    Pick(zTweaksVendorTooltipRowPoint,'TOP')
    eq(settings.reorderAnimation,'slow')
    eq(settings.tooltipAnchorPoint,'BOTTOMLEFT')
    eq(settings.tooltipRelativePoint,'TOP')
    Pick(zTweaksVendorReorderAnimation,'fast')
    Pick(zTweaksVendorTooltipAnchorPoint,'TOPLEFT')
    Pick(zTweaksVendorTooltipRowPoint,'TOPRIGHT')
    local page=window.pages.vendorList
    local wideHeight=page:GetHeight()
    window:SetSize(560,380)
    assert(page:GetHeight()>wideHeight,'settings columns should stack at minimum width')
    window.content:SetVerticalScroll(80)
    SlashCmdList.ZTWEAKS('overview')
    SlashCmdList.ZTWEAKS('vendorlist')
    eq(window.content:GetVerticalScroll(),80,'returning to a page restores its scroll offset')
    SlashCmdList.ZTWEAKS('')
    eq(window:IsShown(),false)
    SlashCmdList.ZTWEAKS('')
    eq(window.activeKey,'vendorList')
    eq(zTweaksVendorRowHeightSlider,slider,'reopening must reuse the controls')
    eq(zTweaksOptionsWindow,window)

    SlashCmdList.ZTWEAKS('crafting')
    eq(window.activeKey,'crafting')
    SlashCmdList.ZTWEAKS('loot')
    eq(window.activeKey,'lootRolls')
    SlashCmdList.ZTWEAKS('feed')
    eq(window.activeKey,'lootFeed')
    local pages={}
    for _, width in ipairs({560,780,940}) do
        window:SetSize(width,width==560 and 380 or 600)
        for _, key in ipairs({'overview','vendorList','crafting','editModeTweaks','statusBars','cooldownBars',
            'lootRolls','lootFeed','lootHistory','addonCompartment','worldMapPings','miscTweaks','waylaidCosts'}) do
            assert(ns:OpenOptions(key))
            eq(window.activeKey,key)
            eq(window.content.child,window.pages[key])
            if pages[key] then eq(window.pages[key],pages[key],'resize and navigation must reuse each page') end
            pages[key]=window.pages[key]
            assert(window.pages[key]:GetWidth()<width)
        end
    end
    local vendorNav=window.navigation.vendorList
    local oldEnabled=ns:GetSettings('vendorList').enabled
    ns:SetEnabled('vendorList',true)
    eq(vendorNav.enabledGlow:IsShown(),true)
    near(vendorNav.label:GetAlpha(),1,'enabled module names remain fully bright')
    eq(window.navigation.overview.enabledGlow,nil)
    eq(vendorNav:GetHighlightTexture(),nil)
    eq(vendorNav.hover.atlas,'common-button-list-small-selected')
    near(vendorNav.hover:GetAlpha(),.38,'sidebar hover uses the translucent selected-state artwork')
    eq(vendorNav.selected.atlas,'common-button-list-small-selected')
    vendorNav.scripts.OnEnter(vendorNav)
    eq(vendorNav.hover:IsShown(),true)
    ns:SetEnabled('vendorList',false)
    ns:OpenOptions('vendorList')
    eq(vendorNav.selected:IsShown(),true)
    eq(vendorNav.enabledGlow:IsShown(),false)
    near(vendorNav.label:GetAlpha(),.68,'disabled module names dim with the status glow')
    eq(vendorNav.hover:IsShown(),false)
    vendorNav.scripts.OnLeave(vendorNav)
    ns:SetEnabled('vendorList',oldEnabled)
    eq(#settingsCategories,1,'Blizzard Settings should contain only the launcher')
    eq(openedCategory,nil,'module shortcuts must stay inside the standalone window')
    local scope=assert(zTweaksSettingsScopeButton)
    eq(scope:GetParent(),window,'scope control must stay outside the scrolling pages')
    local savedReload=ReloadUI
    local called=0
    ReloadUI=function() called=called+1 end
    local account=ns:GetSettings('addonCompartment')
    eq(ns:IsCharacterSettings(),false,'existing installations must default to account-wide settings')
    local oldCombat=InCombatLockdown
    InCombatLockdown=function() return true end
    scope.scripts.OnClick(scope)
    eq(called,0)
    eq(ns:IsCharacterSettings(),false)
    InCombatLockdown=oldCombat
    scope.scripts.OnClick(scope)
    eq(called,1,'switching scope must request a UI reload')
    eq(ns:IsCharacterSettings(),true)
    local personal=ns:GetSettings('addonCompartment')
    assert(personal~=account,'personal profile must be a distinct table')
    assert(personal.entryPrefs~=account.entryPrefs,'nested SavedVariables must be deep-copied')
    personal.entryPrefs.__scopeTest={included=false}
    eq(account.entryPrefs.__scopeTest,nil,'character settings must not alter account settings')
    scope.scripts.OnClick(scope)
    eq(called,2)
    eq(ns:GetSettings('addonCompartment'),account,'returning to account scope restores the original account settings')
    ReloadUI=savedReload
end)
test('misc auction sale sound is scoped, selective, and live-toggleable',function()
    local misc=assert(ns.modules.miscTweaks)
    eq(ns.defaults.miscTweaks.auctionSaleSoundEnabled,false,'the sale sound defaults disabled')
    eq(ns.defaults.miscTweaks.auctionSaleSound,'random','Random is the default selection')
    local settings=ns:GetSettings('miscTweaks')
    local oldEnabled,oldSound,oldMiscEnabled=settings.auctionSaleSoundEnabled,
        settings.auctionSaleSound,settings.enabled
    local oldPlay,oldRandom=PlaySoundFile,math.random
    local oldAuctionNotifications=Enum.AuctionHouseNotification
    local window=zTweaksOptionsWindow
    local oldPage=window and window.activeKey
    local oldShown=window and window:IsShown()
    local played={}
    Enum.AuctionHouseNotification={BidPlaced=0,AuctionRemoved=1,AuctionWon=2,
        AuctionOutbid=3,AuctionSold=4,AuctionExpired=5}
    PlaySoundFile=function(fileID,channel)
        played[#played+1]={fileID=fileID,channel=channel}
        return true
    end

    settings.auctionSaleSoundEnabled=false
    settings.auctionSaleSound='random'
    misc:UpdateAuctionSaleListener()
    eq(misc.saleEventFrame,nil,'sale events remain unregistered while disabled')
    ns:OpenOptions('miscTweaks')
    local dropdown=assert(zTweaksAuctionSaleSoundChoice)
    local preview=assert(zTweaksAuctionSaleSoundPreview)
    eq(dropdown:IsEnabled(),false)
    eq(preview:IsEnabled(),false)
    eq(preview:GetParent(),dropdown:GetParent(),'preview sits beside the sound dropdown')

    ns:SetEnabled('miscTweaks',false)
    eq(zTweaksOptionsWindow.navigation.miscTweaks.enabledGlow:IsShown(),false)
    ns:SetSetting('miscTweaks','auctionSaleSoundEnabled',true)
    local eventFrame=assert(misc.saleEventFrame)
    eq(eventFrame.events.AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION,true)
    eq(eventFrame.events.CHAT_MSG_SYSTEM,nil,'system chat is not also watched')
    eq(zTweaksOptionsWindow.navigation.miscTweaks.enabledGlow:IsShown(),true,
        'the Misc Tweaks sidebar glows when its sound feature is enabled')
    eq(dropdown:IsEnabled(),true)
    eq(preview:IsEnabled(),true)

    ns:SetSetting('miscTweaks','auctionSaleSound','coin1')
    preview.scripts.OnClick(preview)
    eq(played[#played].fileID,567483);eq(played[#played].channel,'Master')
    ns:SetSetting('miscTweaks','auctionSaleSound','coin2')
    event('AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION',Enum.AuctionHouseNotification.AuctionSold,
        'Your auction sold',123)
    eq(played[#played].fileID,567501,'AuctionSold plays the selected sound')
    local saleCount=#played
    for _,notification in ipairs({Enum.AuctionHouseNotification.BidPlaced,
        Enum.AuctionHouseNotification.AuctionRemoved,Enum.AuctionHouseNotification.AuctionWon,
        Enum.AuctionHouseNotification.AuctionOutbid,Enum.AuctionHouseNotification.AuctionExpired}) do
        event('AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION',notification,'unrelated auction event',123)
    end
    eq(#played,saleCount,'bids, purchases, removals, outbids, and expirations do not play a sale sound')
    event('CHAT_MSG_SYSTEM','Your auction has been sold')
    eq(#played,saleCount,'a paired system-message delivery does not cause a second sound')

    local randomCalls=0
    math.random=function(limit)
        eq(limit,2)
        randomCalls=randomCalls+1
        return randomCalls % 2 == 1 and 1 or 2
    end
    ns:SetSetting('miscTweaks','auctionSaleSound','random')
    preview.scripts.OnClick(preview)
    eq(played[#played].fileID,567483)
    event('AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION',Enum.AuctionHouseNotification.AuctionSold,
        'Another auction sold',124)
    eq(played[#played].fileID,567501)
    eq(randomCalls,2,'Random independently selects on every playback')

    ns:SetSetting('miscTweaks','auctionSaleSoundEnabled',false)
    eq(misc.saleEventFrame,nil,'disabling the feature unregisters and releases its event frame')
    eq(dropdown:IsEnabled(),false);eq(preview:IsEnabled(),false)
    eq(zTweaksOptionsWindow.navigation.miscTweaks.enabledGlow:IsShown(),false,
        'the Misc Tweaks edge glow turns off when all features are disabled')
    saleCount=#played
    event('AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION',Enum.AuctionHouseNotification.AuctionSold,
        'Disabled feature',125)
    eq(#played,saleCount,'disabled sale notifications do not play')

    ns:SetSetting('miscTweaks','auctionSaleSoundEnabled',oldEnabled)
    ns:SetSetting('miscTweaks','auctionSaleSound',oldSound)
    ns:SetEnabled('miscTweaks',oldMiscEnabled)
    PlaySoundFile,math.random=oldPlay,oldRandom
    Enum.AuctionHouseNotification=oldAuctionNotifications
    if oldPage then ns:OpenOptions(oldPage) end
    if oldShown == false then zTweaksOptionsWindow:Hide() end
end)
test('Auctionator autoscan follows visit, readiness and completion',function()
    local oldAuctionator, oldHouse, oldAddons = Auctionator, AuctionHouseFrame, C_AddOns
    local oldTime, oldClock, oldChat = time, GetTime, DEFAULT_CHAT_FRAME
    local oldSaved = zTweaksDB.auctionatorLastSuccessfulScan
    local settings = ns:GetSettings('miscTweaks')
    local old = {}
    for key, value in pairs(settings) do old[key] = value end
    local now, loaded, builtIn, ready, replicate, canReplicate = 100, true, false, true, false, true
    local requests, notices, listeners = 0, {}, {}
    GetTime = function() return now end
    time = function() return 10000 + math.floor(now) end
    DEFAULT_CHAT_FRAME = {AddMessage=function(_, text) notices[#notices+1]=text end}
    C_AddOns = {IsAddOnLoaded=function(name) return name == 'Auctionator' and loaded end}
    AuctionHouseFrame = frame(nil, UIParent)
    AuctionHouseFrame:Hide()
    zTweaksDB.auctionatorLastSuccessfulScan = nil
    local summary = {ScanStart='start', ScanProgress='progress', ScanComplete='complete', ScanFailed='failed'}
    local full = {ScanStart='repStart', ScanProgress='repProgress', ScanComplete='repComplete', ScanFailed='repFailed'}
    local function Signal(name, eventData)
        if listeners[name] then listeners[name]:ReceiveEvent(name, eventData) end
    end
    local summaryFrame = {InitiateScan=function()
        requests=requests+1;Signal(summary.ScanStart);Signal(summary.ScanProgress,.1)
    end}
    local fullFrame = {InitiateScan=function()
        requests=requests+1;Signal(full.ScanStart);Signal(full.ScanProgress,.1)
    end,
        CanInitiate=function() return canReplicate end}
    Auctionator = {
        Config={Options={AUTOSCAN='auto', REPLICATE_SCAN='replicate'}, Get=function(key)
            if key=='auto' then return builtIn end
            return replicate
        end},
        AH={IsNotThrottled=function() return ready end, Queue={queue={}}},
        Variables={GetConnectedRealmRoot=function() return 'PvE Alliance' end},
        State={IncrementalScanFrameRef=summaryFrame, FullScanFrameRef=fullFrame},
        IncrementalScan={Events=summary}, FullScan={Events=full},
        EventBus={
            Register=function(_, owner, names) for _, name in ipairs(names) do listeners[name]=owner end end,
            Unregister=function(_, _, names) for _, name in ipairs(names) do listeners[name]=nil end end,
        },
    }
    local function Open() AuctionHouseFrame:Show();event('AUCTION_HOUSE_SHOW') end
    local function Close() AuctionHouseFrame:Hide();event('AUCTION_HOUSE_CLOSED') end
    local function Tick(seconds, update)
        now=now+seconds
        if update then update() end
    end
    local function Set(key, value) ns:SetSetting('miscTweaks',key,value) end
    eq(settings.auctionatorScanInterval,10)
    eq(settings.auctionatorCountdownDuration,5)
    eq(settings.auctionatorBackgroundSkip,true)
    eq(settings.auctionatorAutoscanEnabled,false)
    ns:OpenOptions('miscTweaks')
    eq(zTweaksAuctionatorScanInterval:IsEnabled(),false)
    Set('auctionatorAutoscanEnabled',true)
    eq(zTweaksAuctionatorScanInterval:IsEnabled(),true)
    Open()
    local panel = assert(AuctionHouseFrame.children[1])
    local update = assert(panel.scripts.OnUpdate)
    local background = panel.children[1]
    eq(background.allPoints,panel)
    eq(panel.allPoints,AuctionHouseFrame)
    eq(panel:IsShown(),true)
    eq(panel.panel.template,'PortraitFrameTemplate','the countdown uses the native metal NineSlice frame')
    eq(panel.panel.CloseButton:IsShown(),false,'the compact panel has no close button')
    eq(panel.panel.TitleText:GetText(),'Auction House Scan')
    eq(panel.interior.color[4],1,'the panel interior is opaque over the Auction House')
    eq(panel.progressBackground.atlas,'housing-dashboard-fillbar-bar-bg')
    eq(panel.fillTexture.atlas,'housing-dashboard-fillbar-fill')
    eq(panel.fillClip.clipsChildren,true,'the countdown artwork is clipped instead of compressed')
    near(panel.fillClip:GetWidth(),panel.fillTexture:GetWidth(),'the initial visible fill uses its full fixed-size texture')
    eq(panel.progressText:IsShown(),false,'the scan percentage is hidden during countdown')
    eq(panel.scanNow:IsEnabled(),false)
    panel.scanNow.scripts.OnClick()
    eq(requests,0,'click cannot bypass the lockout')
    Tick(2.5,update)
    eq(panel.scanNow:IsEnabled(),true,'Scan Now unlocks 1.5 seconds after the Auction House opens')
    near(panel.bar:GetValue(),2.5)
    near(panel.fillClip:GetWidth(),panel.fillTexture:GetWidth()*.5,'the fill clips at half-width')
    near(panel.fillTexture:GetWidth(),panel.progressBackground:GetWidth()*721/736,
        'the fill texture keeps its fixed atlas aspect while the viewport changes')
    Tick(.55,update)
    near(panel.fillClip:GetWidth(),panel.fillTexture:GetWidth()*(1.95/5),
        'the visible fill width follows countdown progress without changing the texture size')
    eq(panel.scanNow:IsEnabled(),true)
    panel.scanNow.scripts.OnClick()
    eq(requests,1)
    eq(panel:IsShown(),true,'a zTweaks-initiated scan keeps the overlay open')
    eq(panel.state,'scanning')
    eq(panel.message:GetText(),'Auctionator is performing a full scan.')
    eq(panel.progressText:GetText(),'10%','the percentage follows Auctionator progress events')
    near(panel.fillClip:GetWidth(),panel.fillTexture:GetWidth()*.1)
    eq(panel.scanNow:IsShown(),false)
    eq(panel.skipScan:GetText(),'Hide Progress')
    eq(panel.scripts.OnUpdate,nil)
    update()
    eq(requests,1)
    Signal(summary.ScanProgress,.68)
    eq(panel.progressText:GetText(),'68%')
    near(panel.fillClip:GetWidth(),panel.fillTexture:GetWidth()*.68)
    panel.skipScan.scripts.OnClick()
    eq(panel:IsShown(),false,'Hide Progress dismisses without cancelling the scan')
    Signal(summary.ScanProgress,.9)
    eq(panel:IsShown(),false,'progress events do not reopen a dismissed overlay')
    Signal(summary.ScanComplete)
    eq(zTweaksDB.auctionatorLastSuccessfulScan['PvE Alliance'],time())
    Close();Open()
    eq(panel:IsShown(),false,'a successful hidden scan satisfies the interval')
    Tick(5,update)
    eq(requests,1,'the saved successful scan suppresses a redundant prompt')
    Close();Open()
    local saved = zTweaksDB.auctionatorLastSuccessfulScan
    now=now+601
    Signal(summary.ScanStart);Signal(summary.ScanComplete)
    Close();Open()
    eq(panel:IsShown(),false,'a successful manual scan also satisfies the interval')
    eq(saved['PvE Alliance'],time())

    Set('auctionatorScanInterval',0)
    ready=false
    Close();Open()
    Tick(5,update)
    eq(panel.message:GetText(),'Waiting for Auction House…')
    eq(panel.scanNow:IsEnabled(),true,'the manual button unlocks even while Auctionator is throttled')
    eq(requests,1)
    ready=true
    event('AUCTION_HOUSE_THROTTLED_SYSTEM_READY')
    eq(requests,2)
    eq(panel.state,'scanning','automatic starts transition into scan progress')
    Signal(summary.ScanProgress,.73)
    eq(panel.progressText:GetText(),'73%')
    Signal(summary.ScanComplete)
    eq(panel.message:GetText(),'Scan complete.')
    eq(panel.progressText:GetText(),'100%')
    eq(panel:IsShown(),true,'successful completion stays visible briefly')
    flush()
    eq(panel:IsShown(),false,'successful completion dismisses after the hold')
    Close();Open()
    background.scripts.OnClick()
    eq(panel:IsShown(),false)
    Open()
    eq(panel:IsShown(),false,'skipping suppresses further prompts during the visit')
    Set('auctionatorBackgroundSkip',false)
    Close();Open()
    background.scripts.OnClick()
    eq(panel:IsShown(),true)
    eq(panel.instruction:IsShown(),false)
    for _, child in ipairs(panel.scanNow:GetParent().children) do
        if child:GetText()=='Skip Scan' then child.scripts.OnClick() end
    end
    eq(panel:IsShown(),false)
    Set('auctionatorBackgroundSkip',true)
    Close();Open()
    Tick(5,update)
    eq(requests,3,'a later visit can start another scan after a failed scan')
    eq(panel.state,'scanning')
    Signal(summary.ScanFailed)
    eq(panel:IsShown(),false,'a failed scan dismisses the active progress overlay')
    Close();Open()
    Tick(5,update)
    eq(requests,4)
    eq(panel.state,'scanning')
    eq(panel.instruction:GetText(),'Click outside this panel to hide progress.')
    background.scripts.OnClick()
    eq(panel:IsShown(),false,'background dismissal hides progress during a scan')
    Signal(summary.ScanProgress,.8)
    eq(panel:IsShown(),false,'a hidden scan does not reopen on later progress updates')
    Signal(summary.ScanFailed)
    eq(panel:IsShown(),false,'an interrupted hidden scan remains dismissed')
    Close();Open()
    eq(panel:IsShown(),true)
    Set('auctionatorAutoscanEnabled',false)
    eq(panel:IsShown(),false)
    eq(next(listeners),nil)
    for _, f in ipairs(frames) do
        eq(f.events.AUCTION_HOUSE_THROTTLED_SYSTEM_READY,nil,'disabling removes the readiness listener')
    end
    Tick(10,update)
    eq(requests,4)

    Close()
    builtIn=true
    Set('auctionatorAutoscanEnabled',true)
    Open()
    eq(panel:IsShown(),false)
    assert(notices[#notices]:find('built%-in autoscan'))
    Close()
    builtIn=false
    loaded=false
    Open()
    eq(panel:IsShown(),false)
    assert(ns.AuctionatorAutoscan:GetCompatibilityNotice())
    Close()
    loaded=true
    Open()
    builtIn=true
    Tick(5,update)
    eq(requests,4,'rechecks compatibility before starting a pending scan')
    eq(panel:IsShown(),false)
    builtIn=false
    replicate=true
    canReplicate=false
    Close();Open()
    Tick(5,update)
    eq(requests,4,'replicate cooldown cannot be bypassed by automatic scans')
    Tick(13,update)
    eq(panel:IsShown(),false,'readiness waiting is bounded')
    eq(requests,4)
    canReplicate=true
    Close()
    Auctionator.State.FullScanFrameRef=nil
    Open();Close();Open()
    Auctionator.State.FullScanFrameRef=fullFrame
    flush()
    eq(panel:IsShown(),true,'deferred frame initialization only schedules the current visit')
    eq(#AuctionHouseFrame.children,1,'reuse the overlay')
    Tick(5,update)
    eq(requests,5)
    Signal(full.ScanFailed)
    Close();Open()
    Signal(full.ScanStart)
    eq(panel:IsShown(),false,'a scan started elsewhere dismisses the pending countdown')
    Tick(5,update)
    eq(requests,5)
    Signal(full.ScanFailed)

    Close()
    Set('auctionatorAutoscanEnabled',false)
    for key, value in pairs(old) do settings[key]=value end
    zTweaksDB.auctionatorLastSuccessfulScan=oldSaved
    Auctionator, AuctionHouseFrame, C_AddOns=oldAuctionator, oldHouse, oldAddons
    time, GetTime, DEFAULT_CHAT_FRAME=oldTime, oldClock, oldChat
end)
test('Welcome credits reuse the URL copy dialog',function()
    ns:OpenOptions('overview')
    local window=zTweaksOptionsWindow
    local descriptions={}
    for _, child in ipairs(window.pages.overview.children) do
        if child.hyperlinksEnabled then descriptions[#descriptions+1]=child end
    end
    eq(#descriptions,4)
    eq(window.urlDialog,nil)
    window.content.mouseOver=true
    for _, index in ipairs({2,3}) do
        local description=descriptions[index]
        assert(description.text:find('zTweaksCredit:LootPop',1,true))
        description.scripts.OnHyperlinkClick(description,'zTweaksCredit:LootPop')
        local dialog=assert(window.urlDialog)
        eq(dialog.title:GetText(),'LootPop')
        eq(dialog.input:GetText(),'https://www.curseforge.com/wow/addons/lootpop')
        eq(dialog.input.focused,true)
        dialog.input.scripts.OnEscapePressed(dialog.input)
        eq(dialog:IsShown(),false)
        eq(dialog.input.focused,false)
        eq(window:IsShown(),true)
    end
    local dialog=window.urlDialog
    local links={
        {1,'GnomishVendorShrinker','https://www.curseforge.com/wow/addons/gnomishvendorshrinker'},
        {1,'FriendGroups','https://www.curseforge.com/wow/addons/friendgroups'},
        {2,'XLoot','https://www.curseforge.com/wow/addons/xloot'},
        {2,'ElvUI','https://tukui.org/elvui'},
        {2,'BetterGroupLoot','https://www.curseforge.com/wow/addons/bettergrouploot'},
        {3,'RPGLootFeed','https://www.curseforge.com/wow/addons/rpglootfeed'},
        {4,'Waylaid_Costs','https://www.curseforge.com/wow/addons/waylaid-costs'},
    }
    for _, link in ipairs(links) do
        local description=descriptions[link[1]]
        local payload='zTweaksCredit:'..link[2]
        assert(description.text:find(payload,1,true))
        description.scripts.OnHyperlinkClick(description,payload)
        eq(window.urlDialog,dialog)
        eq(dialog.input:GetText(),link[3])
    end
    window:Hide()
    eq(dialog:IsShown(),false)
    window.content.mouseOver=false
end)
test('standalone sliders and numeric fields commit once, normalize and cancel',function()
    ns:OpenOptions('vendorList')
    local settings=ns:GetSettings('vendorList')
    local window=zTweaksOptionsWindow
    local slider, edit=zTweaksVendorRowHeightSlider,zTweaksVendorRowHeightSliderValue
    local oldHeight=settings.rowHeight
    local originalChanged=v.OnSettingsChanged
    local changes=0
    v.OnSettingsChanged=function(self,setting)
        if setting=='rowHeight' then changes=changes+1 end
        originalChanged(self,setting)
    end
    window.pages.vendorList:Refresh()
    eq(changes,0,'programmatic refresh must not write settings')
    edit:SetFocus()
    eq(UISpecialFrames[#UISpecialFrames],nil,'Escape should go to the focused EditBox')
    edit:SetText('31.1')
    eq(settings.rowHeight,oldHeight,'typing must not write settings')
    edit.scripts.OnEnterPressed(edit)
    eq(settings.rowHeight,32);eq(slider:GetValue(),32);eq(edit:GetText(),'32');eq(changes,1)
    eq(UISpecialFrames[#UISpecialFrames],window:GetName())
    slider.Forward.scripts.OnClick(slider.Forward)
    eq(settings.rowHeight,34);eq(edit:GetText(),'34');eq(changes,2)
    edit:SetFocus();edit:SetText('40');edit.scripts.OnEscapePressed(edit)
    eq(window:IsShown(),true);eq(edit:GetText(),'34');eq(changes,2)
    edit:SetFocus();edit:SetText('invalid');edit:ClearFocus()
    eq(edit:GetText(),'34');eq(changes,2)
    edit:SetFocus();edit:SetText('');edit:ClearFocus()
    eq(edit:GetText(),'34');eq(changes,2)
    edit:SetFocus();edit:SetText('90');edit:ClearFocus()
    eq(settings.rowHeight,40);eq(slider:GetValue(),40);eq(edit:GetText(),'40');eq(changes,3)
    v.OnSettingsChanged=originalChanged
    ns:SetSetting('vendorList','rowHeight',oldHeight)

    local colorInput=zTweaksVendorFavoriteHighlightOpacityValue
    local oldOpacity=settings.favoriteHighlightOpacity
    colorInput:SetFocus();colorInput:SetText('27.6');colorInput:ClearFocus()
    eq(settings.favoriteHighlightOpacity,.28)
    eq(colorInput:GetText(),'28')
    ns:SetSetting('vendorList','favoriteHighlightOpacity',oldOpacity)

    ns:OpenOptions('lootHistory')
    local opacity, opacityEdit=zTweaksLootHistoryIdleOpacity,zTweaksLootHistoryIdleOpacityValue
    local oldFade=ns:GetSettings('lootHistory').fadeWhenIdle
    ns:SetSetting('lootHistory','fadeWhenIdle',false)
    eq(opacity:IsEnabled(),false);eq(opacityEdit.keyboardEnabled,false)
    ns:SetSetting('lootHistory','fadeWhenIdle',true)
    eq(opacity:IsEnabled(),true);eq(opacityEdit.keyboardEnabled,true)
    ns:SetSetting('lootHistory','fadeWhenIdle',oldFade)
end)
test('status bars normalize XP progress and rested color',function()
    local module=assert(ns.modules.statusBars)
    assert(type(module.GetXPState)=='function','XP radial state getter should exist')
    local oldXP,oldMax,oldRested=UnitXP,UnitXPMax,GetXPExhaustion
    UnitXP=function() return 1500 end;UnitXPMax=function() return 2000 end;GetXPExhaustion=function() return 500 end
    local state=module:GetXPState()
    eq(state.current,1500);eq(state.maximum,2000);eq(state.fraction,.75);eq(state.percent,75);eq(state.restedXP,500)
    eq(state.restedEndProgress,1,'the rested reserve should extend to the level cap')
    eq(table.concat(state.color,','),'0.23,0.6,0.9,1','rested XP should use the blue ring palette')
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
    eq(table.concat(state.color,','),'0.74,0.39,0.77,1','unrested XP should use the purple ring palette')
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
    near(state.color[1],.14);near(state.color[2],.62);near(state.color[3],.22)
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
    local function checkReserve(arc, fraction)
        local value = fraction * arc.sweepAngle / math.pi
        near(arc.reserve:GetStatusBarTexture().radialStart,0)
        near(arc.reserve:GetStatusBarTexture().radialEnd,.5)
        eq(arc.reserve:GetStatusBarTexture().radialReverse,false)
        near(arc.reserve.value,value,'the reserve should fill only to its rested fraction')
        eq(arc.reserve:IsShown(),true)
    end
    for _, fraction in ipairs({.25,.5,.75,1}) do
        left:SetRestedReserve(fraction - .25,fraction)
        checkReserve(left,fraction)
    end
    left:SetRestedReserve(.75,.75)
    eq(left.reserve:IsShown(),false,'zero reserve span should hide the overlay')
    eq(left.reserve.value,0,'zero reserve should clear the overlay value')
    left:SetRestedReserve(5769/36400,7769/36400)
    left:SetProgress(5769/36400)
    near(left.fill.value,5769/36400,'earned fill should end at the current XP fraction')
    checkReserve(left,7769/36400)
    left:SetGeometry(150,150,8,-2)
    checkReserve(left,7769/36400)
    near(left.fill:GetStatusBarTexture().radialStart,0)
    near(left.fill:GetStatusBarTexture().radialEnd,left.sweepAngle / (2 * math.pi))
    eq(left.reserve.statusBarTexture,left.fill.statusBarTexture,'geometry changes keep layers on the same mask')
    left:SetGeometry(150,150,4,-2)
    left:SetColor(.1,.2,.3,1)
    left:SetProgress(.25)
    local function checkSpark(arc, fraction)
        local _, relative, _, x, y = arc.sparkFrame:GetPoint(1)
        local angle = arc.startAngle + arc.sweepAngle * fraction
        local across = math.max(1.4, arc.bandWidth * .24)
        across = (across + (arc.bandWidth - across) * math.abs(math.sin(angle))) * arc.inner / 73
        local radius = arc.inner + math.max(4, across + 1.8) / 2 - .4
        assert(arc.sparkCap:GetHeight()>=4 and arc.sparkCap:GetHeight()>across)
        eq(relative,arc.frame)
        near(x,math.sin(angle)*radius);near(y,math.cos(angle)*radius)
        eq(arc.sparkFrame:IsShown(),true)
    end
    for _, fraction in ipairs({.25,.5,.75,1}) do
        left:SetProgress(fraction)
        checkSpark(left,fraction)
    end
    near(left.restedCap:GetWidth(),1.5)
    left:SetProgress(.5)
    left:SetColor(.1,.2,.3,1)
    near(left.sparkTexture.vertexColor[1],.20,'spark tint should be a brighter version of fill color')
    near(left.sparkTexture.vertexColor[2],.32)
    near(left.sparkTexture.vertexColor[3],.44)
    eq(left.sparkTexture.vertexColor[4],.55,'additive spark intensity should stay subtle')
    near(left.fill.value,.5,'StatusBar:SetValue should drive true angular progress')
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
    eq(left.sparkFrame:GetWidth(),12,'the spark should stay compact at maximum bar thickness')
    checkSpark(left,.5)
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
    right:SetProgress(.25);near(right.fill.value,.25)
    checkSpark(right,.25)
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
    local glowFallback=module:CreateMinimapLayout('classic')
    assert(glowFallback.xpArc.haloSegments and glowFallback.repArc.haloSegments)
    Enum=oldEnum
    nativeStatusBarRadialAvailable=true
    local savedBackdrop=MinimapBackdrop
    MinimapBackdrop=CreateFrame('Frame')
    MinimapBackdrop:SetFrameStrata('LOW')
    local glow=module:CreateMinimapLayout('classic')
    local flat=module:CreateMinimapLayout('borderless')
    assert(not flat.xpArc.halo and not flat.repArc.halo)
    flat.xpArc:SetGeometry(198,198,4,4)
    flat.xpArc:SetColor(.23,.60,.90,1)
    flat.xpArc:SetProgress(.4)
    flat.xpArc:SetRestedReserve(.4,.6)
    assert(flat.xpArc.sparkCap:IsShown() and flat.xpArc.restedSpark:IsShown())
    local _, _, _, restedX, restedY = flat.xpArc.restedSpark:GetPoint(1)
    local radius = math.sqrt(restedX^2 + restedY^2)
    local endpoint = flat.xpArc.startAngle + flat.xpArc.sweepAngle * .6
    local centerAngle = endpoint - flat.xpArc.restedCap:GetWidth() / (2 * radius)
    local across = (1.4 + (flat.xpArc.bandWidth - 1.4) * math.abs(math.sin(endpoint))) * flat.xpArc.inner / 73
    near(flat.xpArc.restedCap:GetHeight(),across)
    near(restedX,math.sin(centerAngle)*radius);near(restedY,math.cos(centerAngle)*radius)
    glowFallback.xpArc:SetGeometry(198,198,4,4)
    glowFallback.xpArc:SetColor(.23,.60,.90,1)
    glowFallback.xpArc:SetProgress(.4)
    glowFallback.xpArc:SetRestedReserve(.4,.6)
    assert(glowFallback.xpArc.restedSpark:IsShown() and glowFallback.xpArc.reserveSegments[128]:IsShown())
    for _,arc in ipairs({glow.xpArc,glow.repArc}) do
        arc:SetGeometry(198,198,4,4)
        local thinSweep=math.abs(arc.sweepAngle)
        arc:SetGeometry(198,198,20,4)
        assert(math.abs(arc.sweepAngle)>thinSweep and math.abs(arc.sweepAngle)<math.pi)
        assert(arc.halo:GetWidth()>arc.fill:GetWidth())
        eq(arc.halo:GetStatusBarTexture().blendMode,'BLEND')
        arc:SetColor(.23,.60,.90,1)
        for _, fraction in ipairs({.4, .98, 1}) do
            arc:SetProgress(fraction)
            near(arc.fill.value,fraction);near(arc.halo.value,fraction)
            local angle = arc.startAngle + arc.sweepAngle * fraction
            near(arc.sparkCap.rotation,-angle)
            near(arc.sparkCap:GetWidth(),2)
            assert(arc.sparkCap:GetHeight()>=15)
            local _, _, _, x, y = arc.sparkFrame:GetPoint(1)
            local radius = arc.inner - 3 + arc.sparkCap:GetHeight()/2
            near(x,math.sin(angle)*radius);near(y,math.cos(angle)*radius)
        end
        assert(not arc.sparkTexture)
        assert(arc.sparkCap.texture:find('RadialStatusGlowSpark.tga',1,true))
        eq(arc.sparkCap.blendMode,'BLEND')
        eq(arc.sparkFrame:GetFrameStrata(),glow.frame:GetFrameStrata())
        assert(arc.sparkFrame:GetFrameLevel()>arc.halo:GetFrameLevel())
        arc:SetProgress(0);eq(arc.halo:IsShown(),false)
    end
    glow.xpArc:SetGeometry(198,198,4,4)
    glow.xpArc:SetProgress(.4)
    glow.xpArc:SetRestedReserve(.4,.6)
    assert(glow.xpArc.restedSpark:IsShown() and not glow.xpArc.restedGlow)
    near(glow.xpArc.restedCap:GetWidth(),2*.65)
    local reserveHalo=assert(glow.xpArc.reserveHalo)
    eq(reserveHalo:GetStatusBarTexture().blendMode,'BLEND')
    eq(reserveHalo:IsShown(),true)
    near(reserveHalo.value,glow.xpArc.reserve.value)
    assert(reserveHalo:GetWidth()>glow.xpArc.reserve:GetWidth())
    near(glow.xpArc.restedCap.vertexColor[4],.65)
    local _, _, _, sparkX, sparkY = glow.xpArc.restedSpark:GetPoint(1)
    near(math.sqrt(sparkX^2 + sparkY^2) - glow.xpArc.restedCap:GetHeight()/2, glow.xpArc.inner - .75)
    eq(glow.xpArc.restedSpark:GetFrameStrata(),glow.frame:GetFrameStrata())
    glow.xpArc:SetRestedReserve(.4,.4)
    eq(reserveHalo:IsShown(),false)
    MinimapBackdrop=savedBackdrop
end)
test('minimap status rings anchor to the map and preserve native control hover',function()
    local module=assert(ns.modules.statusBars)
    assert(type(module.CreateMinimapLayout)=='function' and not module.CreatePlayerFrameLayout)
    local previousSettings = module.settings
    local settings={enabled=true,radialEnabled=true,thickness=4}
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
        assert(math.abs(math.sqrt(x*x+y*y)-(minimap.xpArc.inner+settings.thickness/2))<.01,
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
    near(minimap.xpArc.reserve.value,(7769/36400) * minimap.xpArc.sweepAngle / math.pi)
    near(minimap.xpArc.reserve:GetStatusBarTexture().radialStart,0,'rested and earned layers share a fixed angular start')
    near(minimap.xpArc.reserve:GetStatusBarTexture().radialEnd,.5)
    assert(minimap.xpArc.restedSpark:IsShown())
    assert(minimap.xpArc.restedCap.vertexColor[4]<minimap.xpArc.sparkCap.vertexColor[4])
    settings.showEndpoints=false;module:Refresh()
    assert(not minimap.xpArc.restedSpark:IsShown() and not minimap.repArc.sparkFrame:IsShown())
    settings.showEndpoints=true
    GetXPExhaustion=function() return 0 end
    module:Refresh()
    assert(not minimap.xpArc.restedSpark:IsShown())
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

    local oldCluster, oldQueue = MinimapCluster, QueueStatusButton
    local coords = CreateFrame('Frame', nil, Minimap)
    coords:SetPoint('TOP', Minimap, 'BOTTOM', 0, -2)
    MinimapCluster = {MinimapContainer={PlayerCoords=coords}}
    local control = CreateFrame('Button', nil, Minimap)
    local _,_,_,hitX,hitY=minimap.xpHits[1]:GetPoint(1)
    local centerX,centerY=minimap.frame:GetCenter()
    function control:GetRect() return centerX+hitX-4,centerY+hitY-4,8,8 end
    QueueStatusButton = control
    module:Refresh()
    eq(select(5, coords:GetPoint(1)),-6,'coords gain four pixels of space')
    eq(minimap.xpHits[1]:IsShown(),false,'queue button takes precedence in the overlap')
    eq(minimap.xpHits[24]:IsShown(),true,'other points on the arc keep their tooltips')
    local getPoint = coords.GetPoint
    function coords:GetPoint(index)
        local point, relative, relativePoint, x, y = getPoint(self, index)
        return point, relative, relativePoint, x, y + .005
    end
    control:Hide();flush()
    module:Refresh()
    eq(select(5, getPoint(coords, 1)),-6,'reported coordinate rounding must not accumulate the offset')
    eq(minimap.xpHits[1]:IsShown(),true,'hiding the queue button restores the ring hit region')
    settings.thickness=20;module:Refresh()
    assert(select(5, getPoint(coords, 1)) < -6,'the thicker Classic Glow taper needs more room')
    settings.thickness=2;module:Refresh()
    eq(select(5, getPoint(coords, 1)),-6,'old 2 px values render at the new minimum')
    settings.thickness=4;module:Refresh()
    eq(select(5, getPoint(coords, 1)),-6,'changing thickness repeatedly retains the original baseline')
    local oldScale = Minimap.effectiveScale
    Minimap.effectiveScale=1.25;module:Refresh()
    near(minimap.frame.scale,1.25,'ring art follows minimap scale')
    near(select(5, getPoint(coords, 1)),-7,'coordinate clearance follows the ring scale')
    Minimap.effectiveScale=oldScale;module:Refresh()
    settings.radialEnabled=false;module:Refresh()
    eq(minimap.xpArc.sparkFrame:IsShown(),false,'disabling radial bars hides the XP spark')
    eq(minimap.repArc.sparkFrame:IsShown(),false,'disabling radial bars hides the reputation spark')
    eq(select(5, getPoint(coords, 1)),-2,'disabling the rings restores the coordinate anchor')
    MinimapCluster, QueueStatusButton = oldCluster, oldQueue
    module.settings = previousSettings
end)
test('radial status bars are opt-in and preserve Blizzard native bars',function()
    local settings=ns:GetSettings('statusBars')
    eq(settings.radialEnabled,false,'existing saved values must not opt in to the new feature')
    eq(settings.radiusOffset,nil,'ring fit no longer uses a saved radius offset')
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
    local _,_,_,oldHitX,oldHitY=module.minimapLayout.xpHits[1]:GetPoint(1)
    ns:SetSetting('statusBars','thickness',8)
    eq(module.minimapLayout.xpArc.thickness,8,'ring thickness applies to the minimap')
    ns:SetSetting('statusBars','strata','HIGH')
    eq(module.minimapLayout.frame:GetFrameStrata(),'HIGH','artwork strata changes should apply live')
    eq(module.minimapLayout.xpArc.frame:GetFrameStrata(),'HIGH','arc textures should inherit the selected strata')
    local _,_,_,newHitX,newHitY=module.minimapLayout.xpHits[1]:GetPoint(1)
    assert(math.sqrt(newHitX*newHitX+newHitY*newHitY)>math.sqrt(oldHitX*oldHitX+oldHitY*oldHitY),
        'thickening the ring moves the hover targets outward while keeping its inner edge fixed')
    ns:SetSetting('statusBars','radialEnabled',false)
    eq(module.minimapLayout.frame:IsShown(),false)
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
test('Modern Satin animates only gains and resets cleanly',function()
    local module = assert(ns.modules.statusBars)
    local settings = ns:GetSettings('statusBars')
    local oldTime, oldXP, oldMax, oldRested, oldLevel = GetTime, UnitXP, UnitXPMax, GetXPExhaustion, UnitLevel
    local oldFaction = GetWatchedFactionInfo
    local now, xp, level, factionID, rep = 100, 480, 20, 42, 4500
    GetTime = function() return now end
    UnitXP = function() return xp end
    UnitXPMax = function() return 1000 end
    GetXPExhaustion = function() return 100 end
    UnitLevel = function() return level end
    GetWatchedFactionInfo = function() return 'Watched', 5, 3000, 6000, rep, factionID end
    ns:SetSetting('statusBars','style','satin')
    ns:SetSetting('statusBars','radialEnabled',true)
    local layout = module.minimapLayout
    local left, right = layout.xpArc, layout.repArc
    assert(left.native and right.native, 'prefer native bars for Modern Satin')
    local oldCluster, oldThickness = MinimapCluster, settings.thickness
    local coords = CreateFrame('Frame', nil, Minimap)
    coords:SetPoint('TOP', Minimap, 'BOTTOM', 0, -2)
    MinimapCluster = {MinimapContainer={PlayerCoords=coords}}
    ns:SetSetting('statusBars','thickness',4)
    local baseOuter, baseInner = left.outer, left.inner
    ns:SetSetting('statusBars','thickness',20)
    near(select(5, coords:GetPoint(1)), -6 - (left.outer - baseOuter))
    eq(left.inner,baseInner,'the ring grows outward from the same edge')
    ns:SetSetting('statusBars','thickness',2)
    eq(settings.thickness,4,'legacy 2 px thickness clamps to the visible minimum')
    near(select(5, coords:GetPoint(1)), -6)
    ns:SetSetting('statusBars','thickness',oldThickness)
    MinimapCluster = oldCluster
    module:Refresh()
    near(select(5, coords:GetPoint(1)), -2)
    near(left.sweepAngle, math.pi);near(right.sweepAngle, -math.pi)
    eq(left.startAngle, math.pi);eq(right.startAngle, math.pi)
    eq(left.inner,right.inner);eq(left.outer,right.outer)
    near(left.displayed,.48)
    assert(left.cap:IsShown())
    eq(left.startFade.gradient[3].a,1);eq(right.startFade.gradient[2].a,1)
    eq(left.startFade.gradient[2].a,0);eq(right.startFade.gradient[3].a,0)
    for _, arc in ipairs({left, right}) do
        near(arc.startFade:GetWidth(),3);near(arc.startFade:GetHeight(),arc.thickness)
        near(arc.startBorder:GetWidth(),1);near(arc.startBorder:GetHeight(),arc.thickness)
        local opaque = arc.startFade.gradient[arc == left and 3 or 2]
        for i, channel in ipairs({'r','g','b','a'}) do near(arc.startBorder.color[i],opaque[channel]) end
    end
    near(left.startFade.gradient[3].b,left.color[3]*.20)
    near(right.startFade.gradient[2].g,right.color[2]*.20)
    eq(layout.frame.scripts.OnUpdate,nil,'initial progress and idle state do not animate')
    near(left.fill.value,.48)
    near(left.reserve.value,.58)
    assert(left.restedCap:IsShown() and not right.restedCap)
    near(left.restedCap:GetWidth(),2)
    GetXPExhaustion = function() return 0 end
    module:Refresh();eq(left.restedCap:IsShown(),false)
    GetXPExhaustion = function() return 100 end
    module:Refresh();eq(left.restedCap:IsShown(),true)
    near(left.border.value,1)
    eq(right.fill:GetStatusBarTexture().radialReverse,true)
    xp = 600;module:Refresh()
    local motion = left.motion
    near(motion.gainFrom,.48)
    near(left.displayed,.48)
    assert(layout.frame.scripts.OnUpdate)
    now = 100.15;layout.frame.scripts.OnUpdate(layout.frame)
    assert(left.displayed > .48 and left.displayed < .60 and left.visibleGainSlices > 0)
    eq(right.motion,nil,'XP gains leave reputation alone')
    local phase = left.displayed
    module:Refresh();eq(left.motion,motion,'routine refresh must not restart the gain')
    xp = 650;module:Refresh();near(left.displayed,phase);near(left.motion.gainFrom,.48)
    now = 100.9;layout.frame.scripts.OnUpdate(layout.frame)
    near(left.displayed,.65);assert(left.visibleGainSlices > 0,'afterglow remains after the bar arrives')
    now = 102;layout.frame.scripts.OnUpdate(layout.frame)
    eq(layout.frame.scripts.OnUpdate,nil);eq(left.visibleGainSlices,0)
    xp = 880;module:Refresh();assert(left.motion)
    xp = 200;level = 21;module:Refresh()
    near(left.displayed,.20);eq(left.motion,nil)
    rep = 5100;module:Refresh();assert(right.motion)
    factionID = 44;rep = 4900;module:Refresh()
    eq(right.motion,nil);near(right.displayed,1900/3000)
    xp = 300;module:Refresh();assert(left.motion)
    ns:SetSetting('statusBars','style','classic')
    assert(not layout.frame:IsShown() and not left.motion and not layout.frame.scripts.OnUpdate)
    assert(module.minimapLayout.xpArc.tapered)
    ns:SetSetting('statusBars','style','satin')
    eq(module.minimapLayout,layout);near(left.displayed,.30);eq(left.motion,nil)
    ns:SetSetting('statusBars','showEndpoints',false);eq(left.cap:IsShown(),false)
    eq(left.restedCap:IsShown(),false)
    ns:SetSetting('statusBars','animateGains',false)
    xp = 340;module:Refresh();near(left.displayed,.34);eq(left.motion,nil)
    rep = 5850;module:Refresh()
    local nearFull = right.fill.value
    rep = 6000;module:Refresh()
    near(nearFull,.95);near(right.fill.value,1)
    assert(right.fill.value > nearFull,'95% and 100% map to distinct visible positions')
    ReputationWatchBar:Hide();module:Refresh()
    assert(right.frame:IsShown(), 'keep the empty reputation track visible')
    Minimap:Hide();module:Refresh()
    assert(not layout.frame:IsShown() and not layout.frame.scripts.OnUpdate)
    ns:SetSetting('statusBars','radialEnabled',false)
    ns:SetSetting('statusBars','style','classic')
    nativeStatusBarRadialAvailable = false
    local fallback = ns.StatusBarSatin.CreateArc(layout.frame, 'xp', 'Left', function() return false end)
    fallback:SetGeometry(198, 198, 4, 4)
    fallback:SetState({fraction=.50, rangeKey='fallback', color={.2,.5,.9,1}}, settings, now,
        {.1,.1,.1,1}, {.1,.2,.4,1})
    assert(not fallback.native and fallback.slices[1].texture:find('RadialSatinStrip',1,true))
    near(fallback.slices[1]:GetHeight(), fallback.slices[64]:GetHeight(), 'fallback remains constant width')
    near(fallback.slices[1].vertexColor[1],.50);near(fallback.slices[1].vertexColor[3],.74)
    eq(fallback.slices[128].vertexColor[1],.1)
    fallback:Hide()
    nativeStatusBarRadialAvailable = true
    settings.showEndpoints, settings.animateGains = true, true
    GetTime, UnitXP, UnitXPMax, GetXPExhaustion, UnitLevel = oldTime, oldXP, oldMax, oldRested, oldLevel
    GetWatchedFactionInfo = oldFaction
    ReputationWatchBar:Show();Minimap:Show()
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
    settings.fadeFrames={}
    settings.fadeOpacity=.62
    settings.fadeActionBars=true
    settings.fadeMicroMenu=true
    settings.fadeBagBar=true
    settings.fadeActionBarsOpacity=.30
    settings.fadeMicroMenuOpacity=.30
    settings.fadeBagBarOpacity=.30
    edit:MigrateLegacySettings()
    eq(settings.fpsHandleWidth,74,'the old extra-padding width should migrate to the requested total width')
    eq(settings.fadeOpacity,nil,'the obsolete shared opacity should be removed')
    eq(settings.fadeActionBars,nil,'legacy group toggles should be removed after per-frame migration')
    eq(settings.fadeMicroMenu,nil)
    eq(settings.fadeBagBar,nil)
    eq(settings.fadeFrames['frame:MainActionBar'].enabled,true)
    eq(settings.fadeFrames['frame:MainActionBar'].opacity,.62)
    eq(settings.fadeFrames['frame:MicroMenu'].opacity,.62)
    eq(settings.fadeFrames['frame:BagsBar'].opacity,.62)
    settings.fpsHandleWidth=74
    settings.fadeFrames={}
    edit:RefreshFadeGroups()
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
test('fadeSensorPassesMouseAndClickInputWithoutTouchingNativeButtons',function()
    local edit=assert(ns.modules.editModeTweaks)
    local key=edit:GetFadeFrameKey(MainActionBar)
    local settings=edit.settings
    settings.fadeFrames[key]=nil
    edit:RefreshFadeGroups()
    eq(MainActionBar:GetAlpha(),.85)
    eq(edit.fadeTargets[key],nil,'disabled roots are omitted from active fade tracking')

    edit:SetFadeFrameOption(key,'opacity',.6)
    edit:SetFadeFrameOption(key,'enabled',true)
    local target=assert(edit.fadeTargets[key])
    local sensor=assert(target.sensor,'enabled roots get one reusable sensor')
    eq(target.sensorReady,true)
    eq(sensor.mouseMotionEnabled,true)
    eq(sensor.mouseClickEnabled,false)
    eq(sensor.propagateMouseMotion,true)
    eq(sensor.propagateMouseClicks,true)
    eq(sensor.mouseConfigOrder[1],'motion:true')
    eq(sensor.mouseConfigOrder[2],'click:false')
    eq(sensor.mouseConfigOrder[3],'motion-propagation:true')
    eq(sensor.mouseConfigOrder[4],'click-propagation:true')
    assert(not actionButtonOne:GetScript('OnEnter') and not actionButtonOne:GetScript('OnLeave'),
        'the normal sensor path must not hook native button hover scripts')
    eq(actionButtonOne.mouseMotionEnabled,nil,'the sensor never changes native mouse-motion state')
    eq(actionButtonOne.mouseClickEnabled,nil,'the sensor never changes native click state')
    eq(MainActionBar:GetAlpha(),.6,'the root fades while the pointer is away')

    local oldGetMouseFoci=GetMouseFoci
    GetMouseFoci=function() return {actionButtonOne} end
    sensor.mouseOver=false;sensor.scripts.OnEnter(sensor)
    eq(MainActionBar:GetAlpha(),.85,'current propagated mouse foci keep native descendants hovered')
    GetMouseFoci=function() return {} end
    sensor.scripts.OnLeave(sensor)
    eq(MainActionBar:GetAlpha(),.6,'focus is derived from the current mouse stack without stale records')
    GetMouseFoci=function()
        return {{GetParent=function() error('forbidden Blizzard cursor object') end}}
    end
    assert(not edit:IsFadeTargetMouseOver(target),
        'forbidden focus objects are safely ignored during parent-chain checks')
    GetMouseFoci=oldGetMouseFoci

    sensor.mouseOver=true;sensor.scripts.OnEnter(sensor)
    eq(MainActionBar:GetAlpha(),.85,'sensor hover restores the original root alpha')
    sensor.mouseOver=false;sensor.scripts.OnLeave(sensor)
    eq(MainActionBar:GetAlpha(),.6,'leaving the sensor fades the root again')

    local writes=MainActionBar.alphaWrites or 0
    originalActionClick()
    eq(clickCount,1,'native action click callbacks remain callable')
    eq(MainActionBar.alphaWrites or 0,writes,'clicking does not cause fade state changes')
    edit:SetFadeFrameOption(key,'enabled',false)
    eq(MainActionBar:GetAlpha(),.85,'disabling restores the original alpha')
    eq(edit.fadeTargets[key],nil,'disabled roots leave active fade tracking')
    eq(sensor:IsShown(),false,'the pooled sensor hides when its fade option is disabled')
    local rootWidth,rootHeight=MainActionBar:GetSize()
    MainActionBar.GetLeft=function() return 100 end
    MainActionBar.GetRight=function() return 200 end
    MainActionBar.GetBottom=function() return 100 end
    MainActionBar.GetTop=function() return 150 end
    actionButtonOne.GetLeft=function() return 90 end
    actionButtonOne.GetRight=function() return 210 end
    actionButtonOne.GetBottom=function() return 90 end
    actionButtonOne.GetTop=function() return 160 end
    actionButtonOne:SetMouseMotionEnabled(true)
    edit:SetFadeFrameOption(key,'enabled',true)
    eq(edit.fadeTargets[key].sensor,sensor,'re-enabling reuses the same sensor')
    eq(sensor:IsShown(),true)
    eq(sensor.allPoints,MainActionBar,'the sensor stays within the actual Edit Mode mover bounds')
    eq(sensor:GetNumPoints(),0,'child bounds do not expand the sensor or mover rectangle')
    eq(MainActionBar:GetWidth(),rootWidth,'sensor setup does not resize the root width')
    eq(MainActionBar:GetHeight(),rootHeight,'sensor setup does not resize the root height')
    assert(actionButtonOne:GetScript('OnEnter') and actionButtonOne:GetScript('OnLeave'),
        'only an already-interactive child outside the root gets supplementary hover hooks')
    eq(actionButtonOne.mouseMotionEnabled,true,'overflow support leaves native input settings alone')
    MainActionBar.GetLeft=nil;MainActionBar.GetRight=nil;MainActionBar.GetBottom=nil;MainActionBar.GetTop=nil
    actionButtonOne.GetLeft=nil;actionButtonOne.GetRight=nil;actionButtonOne.GetBottom=nil;actionButtonOne.GetTop=nil
    actionButtonOne.mouseMotionEnabled=nil
    combatLocked=true
    edit:SetFadeFrameOption(key,'enabled',false)
    eq(sensor:IsShown(),true,'a sensor stays in its safe passthrough state until combat ends')
    eq(MainActionBar:GetAlpha(),.85)
    combatLocked=false;event('PLAYER_REGEN_ENABLED')
    eq(sensor:IsShown(),false,'the deferred disable hides the sensor as combat ends')
    eq(edit.fadeTargets[key],nil)
    edit:SetFadeFrameOption(key,'opacity',.30)
end)
test('fade overflow checks ignore secret frame geometry',function()
    local edit=assert(ns.modules.editModeTweaks)
    local root=frame(nil,UIParent)
    root.GetLeft=function() return 0 end;root.GetRight=function() return 100 end
    root.GetBottom=function() return 0 end;root.GetTop=function() return 100 end
    local child=frame(nil,root)
    child:SetMouseMotionEnabled(true)
    child.GetLeft=function() error('secret frame coordinate') end
    local target={root=root,nativeHooks={}}
    local ok=pcall(function() edit:AttachFadeFallbackHooks(target,true) end)
    assert(ok,'secret geometry must not escape the protected overflow check')
    eq(target.nativeHooks[child],nil,'unreadable geometry is not treated as an overflow control')
    local secretChild=frame(nil,root)
    secretChild:SetMouseMotionEnabled(true)
    secretChild.GetLeft=function() return 'secret-number' end
    local oldIsSecret=issecretvalue
    issecretvalue=function(value) return value=='secret-number' end
    ok=pcall(function() edit:AttachFadeFallbackHooks(target,true) end)
    issecretvalue=oldIsSecret
    assert(ok,'secret coordinates must be detected before they reach a comparison')
    eq(target.nativeHooks[secretChild],nil)
end)
test('fadeSensorsTrackRootsIndependentlyAndRestoreOnCombatEvents',function()
    local edit=assert(ns.modules.editModeTweaks)
    local mainKey=edit:GetFadeFrameKey(MainActionBar)
    local secondaryKey=edit:GetFadeFrameKey(MultiBarBottomLeft)
    edit:SetFadeFrameOption(mainKey,'enabled',false)
    edit:SetFadeFrameOption(secondaryKey,'enabled',false)
    edit:SetFadeFrameOption(mainKey,'opacity',.4)
    edit:SetFadeFrameOption(secondaryKey,'opacity',.2)
    edit:SetFadeFrameOption(mainKey,'enabled',true)
    edit:SetFadeFrameOption(secondaryKey,'enabled',true)
    local mainSensor=edit.fadeTargets[mainKey].sensor
    local secondarySensor=edit.fadeTargets[secondaryKey].sensor
    eq(mainSensor.allPoints,MainActionBar)
    eq(secondarySensor.allPoints,MultiBarBottomLeft,'each bar gets an independent sensor matching its own mover')
    mainSensor.mouseOver=true;mainSensor.scripts.OnEnter(mainSensor)
    eq(MainActionBar:GetAlpha(),.85)
    eq(MultiBarBottomLeft:GetAlpha(),.2,'hover in one root does not restore another root')
    secondarySensor.mouseOver=true;secondarySensor.scripts.OnEnter(secondarySensor)
    eq(MultiBarBottomLeft:GetAlpha(),.65)
    mainSensor.mouseOver=false;mainSensor.scripts.OnLeave(mainSensor)
    eq(MainActionBar:GetAlpha(),.4)
    eq(MultiBarBottomLeft:GetAlpha(),.65)

    combatLocked=true;event('PLAYER_REGEN_DISABLED')
    eq(MainActionBar:GetAlpha(),1,'show fully in combat applies without a hover event')
    eq(MultiBarBottomLeft:GetAlpha(),1)
    combatLocked=false;event('PLAYER_REGEN_ENABLED')
    eq(MainActionBar:GetAlpha(),.4,'leaving combat restores the faded state immediately')
    eq(MultiBarBottomLeft:GetAlpha(),.65,'the hovered root stays at its original opacity')

    edit:SetFadeFrameOption(mainKey,'enabled',false)
    edit:SetFadeFrameOption(secondaryKey,'enabled',false)
    eq(MainActionBar:GetAlpha(),.85)
    eq(MultiBarBottomLeft:GetAlpha(),.65)
    edit:SetFadeFrameOption(mainKey,'opacity',.30)
    edit:SetFadeFrameOption(secondaryKey,'opacity',.30)
    secondarySensor.mouseOver=false
end)
test('fadeRestoresOnlyRootsItPreviouslyControlled',function()
    local edit=assert(ns.modules.editModeTweaks)
    local key=edit:GetFadeFrameKey(MicroMenu)
    local beforeWrites=MicroMenu.alphaWrites or 0
    local beforeAlpha=MicroMenu:GetAlpha()
    MicroMenu.mouseOver=true
    edit:SetFadeFrameOption(key,'enabled',true)
    local target=edit.fadeTargets[key]
    assert(target and not target.controlled,'a hovered root already at native alpha is not claimed')
    edit:SetFadeFrameOption(key,'enabled',false)
    eq(MicroMenu:GetAlpha(),beforeAlpha)
    eq(MicroMenu.alphaWrites or 0,beforeWrites,'disable does not touch alpha the module never changed')
    MicroMenu.mouseOver=false

    local actionKey=edit:GetFadeFrameKey(MainActionBar)
    edit:SetFadeFrameOption(actionKey,'enabled',true)
    eq(MainActionBar:GetAlpha(),.30)
    edit:SetFadeFrameOption(actionKey,'enabled',false)
    eq(MainActionBar:GetAlpha(),.85,'a root faded by zTweaks restores its captured alpha')
    edit:SetFadeFrameOption(actionKey,'opacity',.30)
end)
test('fadeSensorSetupWaitsForCombatToEnd',function()
    local edit=assert(ns.modules.editModeTweaks)
    local root=BagsBar
    local key=edit:GetFadeFrameKey(root)
    edit:SetFadeFrameOption(key,'enabled',false)
    edit:SetFadeFrameOption(key,'showInCombat',false)
    local oldTarget=edit.fadeTargetCache[key]
    if oldTarget and oldTarget.sensor then oldTarget.sensor:Hide() end
    edit.fadeTargetCache[key]=nil
    edit.fadeTargets[key]=nil
    combatLocked=true
    edit:SetFadeFrameOption(key,'enabled',true)
    local target=assert(edit.fadeTargets[key])
    eq(target.sensor,nil,'protected mouse propagation setup is deferred during combat')
    eq(root:GetAlpha(),.75,'a root stays usable at native alpha until its sensor is ready')
    assert(edit.fadeSensorSetupPending)
    combatLocked=false;event('PLAYER_REGEN_ENABLED')
    assert(target.sensor and target.sensorReady,'the deferred refresh creates the sensor out of combat')
    eq(target.sensor:IsShown(),true)
    eq(root:GetAlpha(),.30)
    edit:SetFadeFrameOption(key,'enabled',false)
    edit:SetFadeFrameOption(key,'showInCombat',true)
    edit:SetFadeFrameOption(key,'opacity',.30)
end)
test('fadeFallbackHooksOnlyAlreadyInteractiveNativeFrames',function()
    local edit=assert(ns.modules.editModeTweaks)
    local root=MicroMenu
    local key=edit:GetFadeFrameKey(root)
    local fallbackButton=frame('FadeFallbackButton',root)
    local fallbackClicks=0
    local originalFallbackClick=function() fallbackClicks=fallbackClicks+1 end
    fallbackButton:SetScript('OnClick',originalFallbackClick)
    fallbackButton:SetMouseMotionEnabled(true)
    edit:SetFadeFrameOption(key,'enabled',false)
    local oldPropagateMotion=methods.SetPropagateMouseMotion
    methods.SetPropagateMouseMotion=nil
    local oldTarget=edit.fadeTargetCache[key]
    if oldTarget and oldTarget.sensor then oldTarget.sensor:Hide() end
    edit.fadeTargetCache[key]=nil
    edit.fadeTargets[key]=nil
    edit:SetFadeFrameOption(key,'enabled',true)
    local target=assert(edit.fadeTargets[key])
    assert(not target.sensorReady and target.nativeHooksReady,'unsupported sensors use the native-button fallback')
    assert(fallbackButton:GetScript('OnEnter') and fallbackButton:GetScript('OnLeave'))
    assert(not root:GetScript('OnEnter') and not root:GetScript('OnLeave'),
        'mouse-transparent descendants receive no hooks')
    eq(fallbackButton.mouseMotionEnabled,true,'fallback hooks never change native mouse state')
    eq(fallbackButton.mouseClickEnabled,nil,'fallback hooks never change native click state')
    eq(root:GetAlpha(),.30)
    fallbackButton.mouseOver=true;fallbackButton.scripts.OnEnter(fallbackButton)
    eq(root:GetAlpha(),.9)
    fallbackButton.mouseOver=false;edit:UpdateFadeTarget(target)
    eq(root:GetAlpha(),.30,'fallback hover state is derived from the current cursor position')
    fallbackButton.mouseOver=true;edit:UpdateFadeTarget(target)
    eq(root:GetAlpha(),.9)
    fallbackButton.mouseOver=false;fallbackButton.scripts.OnLeave(fallbackButton)
    eq(root:GetAlpha(),.30)
    assert(target.nativeHovered==nil,'fallback tracking does not retain stale hover records')
    eq(fallbackButton:GetScript('OnClick'),originalFallbackClick,'fallback preserves native click handlers')
    fallbackButton.scripts.OnClick(fallbackButton)
    eq(fallbackClicks,1)
    edit:SetFadeFrameOption(key,'enabled',false)
    eq(root:GetAlpha(),.9)
    edit:SetFadeFrameOption(key,'opacity',.30)
    methods.SetPropagateMouseMotion=oldPropagateMotion
    actionButtonOne.mouseMotionEnabled=nil
end)
test('editModeTweaksHasItsOwnSettingsSubcategory',function()
    ns:OpenOptions('editModeTweaks')
    eq(zTweaksOptionsWindow.activeKey,'editModeTweaks')
    assert(zTweaksEditModeFPSToggle,'the FPS counter remains available in the module options page')
    assert(not zTweaksFadeActionBarsToggle and not zTweaksFadeMicroMenuToggle and not zTweaksFadeBagBarToggle,
        'fade options belong to their individual Edit Mode frames')
end)
test('editModeTweaksControlsUpdateTheirSettings',function()
    ns:OpenOptions('editModeTweaks')
    local edit=assert(ns.modules.editModeTweaks)
    local settings=edit.settings
    zTweaksEditModeFPSToggle:SetChecked(false);zTweaksEditModeFPSToggle.scripts.OnClick(zTweaksEditModeFPSToggle)
    eq(settings.fpsInEditMode,false)

    local oldManager=EditModeManagerFrame
    local fadeRoot=frame('FadeSettingsActionBar',UIParent)
    fadeRoot.system=9901;fadeRoot.systemIndex=2
    EditModeManagerFrame={registeredSystemFrames={fadeRoot}}
    edit:RegisterFadeSystemSettingsForFrame(fadeRoot)
    local fadeSettings=editModeLib.systemSettings['9901:2']
    local found={}
    for _,entry in ipairs(fadeSettings or {}) do found[entry.name]=entry end
    assert(found['Fade on mouseover'] and found['Faded opacity'] and found['Show fully in combat'],
        'all per-frame fade options should be registered in Edit Mode')
    found['Fade on mouseover'].set(nil,true)
    eq(settings.fadeFrames['frame:FadeSettingsActionBar'].enabled,true)
    eq(fadeRoot:GetAlpha(),.30)
    found['Faded opacity'].set(nil,.55)
    eq(settings.fadeFrames['frame:FadeSettingsActionBar'].opacity,.55)
    eq(fadeRoot:GetAlpha(),.55)
    found['Show fully in combat'].set(nil,false)
    eq(settings.fadeFrames['frame:FadeSettingsActionBar'].showInCombat,false)
    found['Fade on mouseover'].set(nil,false)
    eq(fadeRoot:GetAlpha(),1,'turning off a per-frame option restores that frame')
    found['Faded opacity'].set(nil,.30)
    found['Show fully in combat'].set(nil,true)
    EditModeManagerFrame=oldManager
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
    ns:OpenOptions('crafting')
    eq(zTweaksOptionsWindow.activeKey,'crafting')
    assert(ns.settingsCategories.root.registered,'the zTweaks launcher should be registered')
    assert(zTweaksCraftingSquareBorderToggle,'square border mode should have a crafting settings toggle')
    eq(ns:GetSettings('crafting').squareQualityBorder,false,'native quality border should be the default')
end)
test('Status Bars options expose radial layout controls without legacy fields',function()
    ns:OpenOptions('statusBars')
    assert(zTweaksStatusBarsToggle and zTweaksStatusBarThicknessSlider,
        'radial Status Bars controls should be present')
    assert(not zTweaksStatusBarLayoutButton and not zTweaksStatusBarPlayerStatButton, 'the minimap is the only layout')
    assert(zTweaksStatusBarStyleButton and zTweaksStatusBarAnimateGains and zTweaksStatusBarShowEndpoints)
    assert(zTweaksStatusBarHideNativeToggle,'the Status Bars panel should offer a native bar visibility toggle')
    assert(not zTweaksStatusBarWidthSlider and not zTweaksStatusBarHeightSlider and
        not zTweaksStatusBarXPFormat and not zTweaksStatusBarRepFormat and not zTweaksStatusBarQuestXPToggle,
        'old horizontal width, height, text, and quest-preview controls should be removed')
    assert(zTweaksStatusBarStrataButton,'the radial bars need an adjustable strata control')
    local settings=ns:GetSettings('statusBars')
    settings.radialEnabled=false;settings.strata='BACKGROUND'
    eq(settings.hideNativeBars,false,'hiding Blizzard bars should default off')
    eq(settings.radialEnabled,false)
    eq(settings.style,'classic','existing profiles retain the Classic Glow renderer')
    local function Choose(dropdown, target)
        dropdown.menuGenerator(dropdown, {CreateRadio=function(_, _, _, selectChoice, value)
            if value == target then selectChoice(value) end
        end})
    end
    Choose(zTweaksStatusBarStyleButton, 'satin')
    eq(settings.style,'satin');eq(zTweaksStatusBarStyleButton.text,'Modern Satin')
    Choose(zTweaksStatusBarStyleButton, 'classic')
    eq(settings.style,'classic')
    local dialog = EditModeSystemSettingsDialog
    dialog.left,dialog.top=500,850
    function dialog:GetRight() return self.left+self:GetWidth() end
    function dialog:GetBottom() return self.top-self:GetHeight() end
    dialog:UpdateDialog(MinimapCluster)
    local popup = assert(zTweaksMinimapStatusBarOptions)
    assert(popup:IsShown() and dialog:IsShown())
    local point, anchor, edge = popup:GetPoint(1)
    eq(point,'TOPLEFT');eq(anchor,dialog);eq(edge,'BOTTOMLEFT')
    assert(not zTweaksStatusBarsMasterToggleEditMode and not zTweaksStatusBarShowEndpointsEditMode)
    local toggle = zTweaksStatusBarsToggleEditMode
    eq(zTweaksStatusBarStyleButtonEditMode:IsShown(),false,'only the enable toggle is available when the rings are off')
    toggle:OnCheckButtonClick();eq(settings.radialEnabled,true)
    eq(zTweaksStatusBarStyleButtonEditMode:IsShown(),true)
    toggle:OnCheckButtonClick();eq(settings.radialEnabled,false)
    assert(popup:IsShown(),'the minimap toggle can re-enable the rings without leaving the panel')
    toggle:OnCheckButtonClick();eq(settings.radialEnabled,true)
    Choose(zTweaksStatusBarStyleButtonEditMode, 'satin')
    eq(settings.style,'satin','the child panel writes the same settings')
    Choose(zTweaksStatusBarStrataButtonEditMode, 'LOW');eq(settings.strata,'LOW')
    local slider = zTweaksStatusBarThicknessSliderEditMode
    local thicknessMinimum,thicknessMaximum=slider:GetMinMaxValues()
    eq(thicknessMinimum,4);eq(thicknessMaximum,20);eq(slider.valueStep,2)
    slider:SetValue(14);eq(settings.thickness,14)
    ns:SetEnabled('statusBars',false);eq(popup:IsShown(),false)
    ns:SetEnabled('statusBars',true);eq(popup:IsShown(),true)
    dialog:UpdateDialog(frame(nil, UIParent))
    eq(popup:IsShown(),false,'selecting another mover closes the child panel')
    Choose(zTweaksStatusBarStyleButton, 'classic')
    assert(not zTweaksStatusBarRadiusOffsetSlider,'the rings follow the minimap automatically')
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
    eq(point,'TOPLEFT');eq(relative,MerchantFrame);eq(relativePoint,'TOPLEFT');eq(x,9);eq(y,-70)
    point,relative,relativePoint,x,y=v.scroll:GetPoint(2)
    eq(point,'BOTTOMRIGHT');eq(relative,MerchantFrame);eq(relativePoint,'BOTTOMRIGHT');eq(x,-27);eq(y,86)
end)
test('compact list places the price beside a single-line item name',function()
    local row=v.rows[1];eq(row:GetHeight(),24);eq(row.Name.points[1][1],'LEFT');eq(row.Name.points[2][2],_G[row:GetName()..'MoneyFrame']);eq(row.ItemButton.Count:IsShown(),false)
    local displayedIconSize=math.max(15,v.iconSize-7)
    eq(row.ItemButton:GetWidth(),displayedIconSize,'the icon has a small inset within its reserved row space')
    eq(row.ItemButton:GetHeight(),displayedIconSize,'the icon height leaves subtle top and bottom padding')
    eq(row.ItemButton.scale or 1,1,'the item button does not add a child scale transform')
    near(row.ItemButton.icon:GetWidth(),displayedIconSize * 42 / 32 - 4,
        'the icon texture viewport fills the native frame interior')
    local left,right,top,bottom=row.ItemButton.icon:GetTexCoord()
    near(left,.08,'cropping trims the baked icon edge')
    near(right,.92,'cropping keeps the icon centered horizontally')
    near(top,.08,'cropping trims the baked icon edge')
    near(bottom,.92,'cropping keeps the icon centered vertically')
    eq(row.NativeIconBorder:GetAtlas(),'UI-Character-Info-StatTab')
    near(row.NativeIconBorder:GetWidth(),displayedIconSize * 42 / 32,'native frame scales from its 42px atlas size')
    eq(row.ItemButton.IconBorder:IsShown(),false,'the redundant inherited quality border is suppressed')
    eq(row.ItemButton.UnclassifiedBorder:IsShown(),false,'unclassified inherited border artwork is suppressed')
    near(row.ItemButton.IconQuestTexture:GetAlpha(),1,'the functional quest-start overlay is not suppressed')
    eq(row.ItemButton:GetNormalTexture():IsShown(),false,'the inherited button frame is suppressed')
    eq(row.ItemButton:GetHighlightTexture().allPoints,row.ItemButton,'native hover state is retained as a flat overlay')
    eq(row.ItemButton:GetPushedTexture().allPoints,row.ItemButton,'native press state is retained as a flat overlay')
    eq(row.ItemButton.maskTextureCreateCount,0,'icon setup does not create another mask')
    eq(#row.ItemButton.icon.masks,1,'the inherited icon mask is the only attached mask')
    eq(row.ItemButton.icon.masks[1],row.ItemButton.Mask,'the inherited Blizzard mask remains attached')
    eq(row.ItemButton.Mask.allPoints,row.ItemButton.icon,'the inherited mask follows the enlarged viewport')
    near(row.ItemButton.IconQuestTexture:GetWidth(),displayedIconSize,'quest overlay follows the resized icon')
    near(row.ItemButton.Cooldown:GetWidth(),displayedIconSize,'nested button frames follow the resized icon')
    near(row.ItemButton.Cooldown.Overlay:GetWidth(),12 * displayedIconSize / 32,'nested button artwork keeps its scale')
end)
test('vendor item tooltips retain configured row anchors during native refreshes',function()
    local settings=ns:GetSettings('vendorList')
    local oldTooltipPoint,oldRowPoint=settings.tooltipAnchorPoint,settings.tooltipRelativePoint
    local oldTab=MerchantFrame.selectedTab
    local row=v.rows[1]
    local button=row.ItemButton
    local function CheckAnchor(tooltipPoint,rowPoint,x,y,label)
        local actualPoint,relative,actualRowPoint,actualX,actualY=GameTooltip:GetPoint(1)
        eq(actualPoint,tooltipPoint,label..' tooltip point')
        eq(relative,row,label..' uses the complete vendor row')
        eq(actualRowPoint,rowPoint,label..' row point')
        near(actualX,x,label..' horizontal gap')
        near(actualY,y,label..' vertical gap')
        eq(GameTooltip:GetOwner(),button,label..' retains the native item button as tooltip owner')
    end

    settings.tooltipAnchorPoint='TOPLEFT'
    settings.tooltipRelativePoint='TOPRIGHT'
    button.scripts.OnEnter(button)
    CheckAnchor('TOPLEFT','TOPRIGHT',5,0,'icon hover')
    local itemID=button:GetID()
    eq(GameTooltip.merchantItem,itemID,'native merchant tooltip contents are populated')
    local nativeContent=GameTooltip.lines[1]
    local compareCount=GameTooltip.compareCount
    button:UpdateTooltip()
    CheckAnchor('TOPLEFT','TOPRIGHT',5,0,'first native refresh')
    eq(GameTooltip.lines[1],nativeContent,'native tooltip content survives reanchoring')
    eq(GameTooltip.compareCount,compareCount+1,'native item comparisons are refreshed')
    button:UpdateTooltip()
    CheckAnchor('TOPLEFT','TOPRIGHT',5,0,'repeated native refresh')

    row.BuyArea.scripts.OnEnter(row.BuyArea)
    CheckAnchor('TOPLEFT','TOPRIGHT',5,0,'name and price hover')

    settings.tooltipAnchorPoint='TOPRIGHT'
    settings.tooltipRelativePoint='TOPLEFT'
    button:UpdateTooltip()
    CheckAnchor('TOPRIGHT','TOPLEFT',-5,0,'opposite horizontal anchors')

    settings.tooltipAnchorPoint='BOTTOMRIGHT'
    settings.tooltipRelativePoint='TOPRIGHT'
    button:UpdateTooltip()
    CheckAnchor('BOTTOMRIGHT','TOPRIGHT',0,5,'above-row vertical anchors')

    settings.tooltipAnchorPoint='TOPLEFT'
    settings.tooltipRelativePoint='BOTTOMLEFT'
    button:UpdateTooltip()
    CheckAnchor('TOPLEFT','BOTTOMLEFT',0,-5,'below-row vertical anchors')

    local anchors={'TOPLEFT','TOP','TOPRIGHT','LEFT','CENTER','RIGHT','BOTTOMLEFT','BOTTOM','BOTTOMRIGHT'}
    local function AxisEdge(point, first, second)
        if point == first or point:find(first,1,true) then return first end
        if point == second or point:find(second,1,true) then return second end
    end
    local function ExpectedGap(tooltipPoint,rowPoint,first,second,positive,negative)
        local tooltipEdge=AxisEdge(tooltipPoint,first,second)
        local rowEdge=AxisEdge(rowPoint,first,second)
        if tooltipEdge==first and rowEdge==second then return positive end
        if tooltipEdge==second and rowEdge==first then return negative end
        return 0
    end
    for _,tooltipPoint in ipairs(anchors) do
        for _,rowPoint in ipairs(anchors) do
            settings.tooltipAnchorPoint,settings.tooltipRelativePoint=tooltipPoint,rowPoint
            button:UpdateTooltip()
            CheckAnchor(tooltipPoint,rowPoint,
                ExpectedGap(tooltipPoint,rowPoint,'LEFT','RIGHT',5,-5),
                ExpectedGap(tooltipPoint,rowPoint,'BOTTOM','TOP',5,-5),
                'all anchor combinations '..tooltipPoint..' to '..rowPoint)
        end
    end

    settings.tooltipAnchorPoint='TOPLEFT'
    settings.tooltipRelativePoint='TOPRIGHT'
    MerchantFrame.selectedTab=2
    button:UpdateTooltip()
    CheckAnchor('TOPLEFT','TOPRIGHT',5,0,'Buyback item hover')
    eq(GameTooltip.buybackItem,button:GetID(),'native Buyback details remain populated')
    MerchantFrame.selectedTab=oldTab

    row.FavoriteStar.scripts.OnEnter(row.FavoriteStar)
    eq(GameTooltip:GetOwner(),row.FavoriteStar,'favorite tooltip keeps its own owner')
    eq(GameTooltip.anchor,'ANCHOR_RIGHT','favorite tooltip keeps its native anchor mode')
    row.Quantity:SetEnabled(true)
    row.Quantity.scripts.OnEnter(row.Quantity)
    eq(GameTooltip:GetOwner(),row.Quantity,'quantity tooltip keeps its own owner')
    eq(GameTooltip.anchor,'ANCHOR_RIGHT','quantity tooltip keeps its native anchor mode')

    row:Show()
    button.scripts.OnEnter(button)
    row:Hide()
    button:UpdateTooltip()
    eq(GameTooltip:IsShown(),false,'a hidden pooled row cannot reopen a stale item tooltip')

    row:Show()
    button.scripts.OnEnter(button)
    local oldIdentity=row.identity
    row.identity='stale-item-identity'
    button:UpdateTooltip()
    eq(GameTooltip:IsShown(),false,'a rebound row cannot refresh the previous item tooltip')
    row.identity=oldIdentity

    local oldActive=v.active
    v.active=false
    button:UpdateTooltip()
    eq(GameTooltip:IsShown(),false,'a stopped Vendor List cannot refresh a pooled row tooltip')
    v.active=oldActive

    local oldTooltipBounds={GetLeft=GameTooltip.GetLeft,GetRight=GameTooltip.GetRight,
        GetTop=GameTooltip.GetTop,GetBottom=GameTooltip.GetBottom}
    local oldGeometry={rowLeft=row.left,rowTop=row.top,rowWidth=row.width,rowHeight=row.height,
        tooltipWidth=GameTooltip.width,tooltipHeight=GameTooltip.height,
        uiLeft=UIParent.left,uiTop=UIParent.top}
    local pointX={LEFT=0,CENTER=.5,RIGHT=1}
    local pointY={TOP=0,CENTER=.5,BOTTOM=1}
    local function MockTooltipBounds(self)
        local point,relative,rowPoint,x,y=self:GetPoint(1)
        local pointXFactor=pointX[point:find('LEFT') and 'LEFT' or point:find('RIGHT') and 'RIGHT' or 'CENTER']
        local pointYFactor=pointY[point:find('TOP') and 'TOP' or point:find('BOTTOM') and 'BOTTOM' or 'CENTER']
        local rowXFactor=pointX[rowPoint:find('LEFT') and 'LEFT' or rowPoint:find('RIGHT') and 'RIGHT' or 'CENTER']
        local rowYFactor=pointY[rowPoint:find('TOP') and 'TOP' or rowPoint:find('BOTTOM') and 'BOTTOM' or 'CENTER']
        local left=(relative.left or 0)+(relative.width or 0)*rowXFactor+(x or 0)-self.width*pointXFactor
        local top=(relative.top or 0)-(relative.height or 0)*rowYFactor+(y or 0)+self.height*pointYFactor
        return left,top
    end
    GameTooltip.GetLeft=function(self) local left=MockTooltipBounds(self);return left end
    GameTooltip.GetRight=function(self) local left=MockTooltipBounds(self);return left+self.width end
    GameTooltip.GetTop=function(self) local _,top=MockTooltipBounds(self);return top end
    GameTooltip.GetBottom=function(self) local _,top=MockTooltipBounds(self);return top-self.height end
    row.left,row.top,row.width,row.height=1700,500,200,24
    GameTooltip.width,GameTooltip.height=280,120
    UIParent.left,UIParent.top=0,1080
    settings.tooltipAnchorPoint,settings.tooltipRelativePoint='TOPLEFT','TOPRIGHT'
    button:UpdateTooltip()
    local left,right=GameTooltip:GetLeft(),GameTooltip:GetRight()
    assert(left>=4 and right<=1916,'screen-edge adjustment keeps the item tooltip accessible')
    local screenPoint,screenRelative,screenRowPoint=GameTooltip:GetPoint(1)
    eq(screenPoint,'TOPLEFT','screen-edge adjustment retains the configured tooltip corner')
    eq(screenRelative,row,'screen-edge adjustment stays relative to the complete row')
    eq(screenRowPoint,'TOPRIGHT','screen-edge adjustment retains the configured row corner')
    eq(GameTooltip:GetOwner(),button,'screen-edge adjustment retains the native tooltip owner')
    GameTooltip.GetLeft,GameTooltip.GetRight=oldTooltipBounds.GetLeft,oldTooltipBounds.GetRight
    GameTooltip.GetTop,GameTooltip.GetBottom=oldTooltipBounds.GetTop,oldTooltipBounds.GetBottom
    row.left,row.top,row.width,row.height=oldGeometry.rowLeft,oldGeometry.rowTop,oldGeometry.rowWidth,oldGeometry.rowHeight
    GameTooltip.width,GameTooltip.height=oldGeometry.tooltipWidth,oldGeometry.tooltipHeight
    UIParent.left,UIParent.top=oldGeometry.uiLeft,oldGeometry.uiTop

    local proxy=v:CreateRow(#v.rows+1,v.child,true)
    eq(proxy.ItemButton.zTweaksVendorTooltipWrapped,nil,'animation proxies do not install tooltip customization')
    proxy:Hide()
    row:Show()
    settings.tooltipAnchorPoint,settings.tooltipRelativePoint=oldTooltipPoint,oldRowPoint
    v:Refresh(true)
end)
test('vendor hover ownership follows the viewport and clears stale rows',function()
    local first,second=v.rows[1],v.rows[2]
    local oldScrollMouseOver=v.scroll.mouseOver
    local oldFirstMouseOver,oldSecondMouseOver=first.mouseOver,second.mouseOver
    v.scroll.mouseOver=true
    first.mouseOver=true;second.mouseOver=false
    first.scripts.OnEnter(first)
    eq(first.BuyAreaHighlight:IsShown(),true,'the first row is highlighted while hovered inside the viewport')
    second.mouseOver=true;first.mouseOver=false
    second.scripts.OnEnter(second)
    eq(first.BuyAreaHighlight:IsShown(),false,'entering another row clears the previous highlight')
    eq(second.BuyAreaHighlight:IsShown(),true,'the newly hovered row owns the highlight')

    v.scroll.mouseOver=false
    second.mouseOver=true
    v.scroll.scripts.OnLeave(v.scroll)
    eq(second.BuyAreaHighlight:IsShown(),false,'leaving the viewport clears a clipped row highlight')
    eq(v.hoveredRow,nil,'the stale partial-row hover owner is released')

    v.scroll.mouseOver=true
    first.mouseOver=true
    first.scripts.OnEnter(first)
    first:Hide()
    eq(v.hoveredRow,nil,'hiding a hovered pooled row releases ownership')
    eq(first.BuyAreaHighlight:IsShown(),false,'a hidden row loses its hover artwork')
    first:Show()

    first.mouseOver=true
    first.scripts.OnEnter(first)
    v:RenderEntry(first,v.visibleEntries[2],first.displayIndex)
    eq(v.hoveredRow,nil,'rebinding a hovered row releases ownership')
    eq(first.BuyAreaHighlight:IsShown(),false,'a rebound row loses its old hover artwork')
    v:Refresh(true)

    first=v.rows[1]
    first.mouseOver=true
    first.scripts.OnEnter(first)
    v:ApplyFilters(false)
    eq(v.hoveredRow,nil,'filter/layout refresh releases hover ownership')
    eq(first.BuyAreaHighlight:IsShown(),false,'filter/layout refresh clears stale artwork')
    v:Refresh(true)
    first.mouseOver,second.mouseOver,v.scroll.mouseOver=oldFirstMouseOver,oldSecondMouseOver,oldScrollMouseOver
end)
test('shared list artwork selects native variants and slices corners consistently',function()
    local artwork=ns.CardArtwork
    for _,mapping in ipairs({
        {33,'small'},{36,'small'},{37,'mid'},{39,'mid'},{44,'mid'},
        {45,'mid2'},{49,'mid2'},{59,'mid2'},{60,'large'},{69,'large'},
    }) do
        eq(artwork.GetVariant(mapping[1]),mapping[2],mapping[1]..'px artwork height')
    end
    local host=frame(nil,UIParent);host:SetSize(400,38)
    local card,mask=artwork.CreateCard(host,0,1,38)
    local hover=artwork.CreateHover(host,card,.35)
    local selected=artwork.CreateSelected(host,card)
    eq(card:GetAtlas(),'common-button-list-mid')
    eq(mask:GetAtlas(),'common-button-list-mid')
    eq(hover:GetAtlas(),'common-button-list-mid-hover')
    eq(selected:GetAtlas(),'common-button-list-mid-selected')
    for _,region in ipairs({card,mask,hover,selected}) do
        eq(region.sliceMargins[1],28,'left corner slice stays fixed')
        eq(region.sliceMargins[3],28,'right corner slice stays fixed')
        eq(region.sliceMargins[2],0,'horizontal-only slicing leaves top edge unsliced')
        eq(region.sliceMargins[4],0,'horizontal-only slicing leaves bottom edge unsliced')
        eq(region.sliceMode,0,'native slices stretch between the corners')
    end
    eq(artwork.UpdateVariant(card,mask,hover,selected,45),true)
    eq(card:GetAtlas(),'common-button-list-mid2')
    eq(mask:GetAtlas(),'common-button-list-mid2')
    eq(hover:GetAtlas(),'common-button-list-mid2-hover')
    eq(selected:GetAtlas(),'common-button-list-mid2-selected')
    eq(artwork.UpdateVariant(card,mask,hover,selected,49),false,'same size family avoids redundant atlas writes')
    eq(artwork.UpdateVariant(card,mask,hover,selected,60),true)
    eq(card:GetAtlas(),'common-button-list-large')
    local selectedHover=artwork.CreateHover(host,card,.48,true)
    eq(selectedHover:GetAtlas(),'common-button-list-large-selected')
    eq(artwork.UpdateVariant(card,mask,selectedHover,selected,45),true)
    eq(selectedHover:GetAtlas(),'common-button-list-mid2-selected',
        'a selected-state hover overlay follows the resized artwork variant')
end)

test('vendor hover highlight covers the row background and resets when rows are reused',function()
    local row=v.rows[1]
    local oldHeight=v.rowHeight
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents
    local oldScrollMouseOver=v.scroll.mouseOver
    local oldUsability={}
    for _,entry in ipairs(v.entries) do oldUsability[entry]=entry.info.isUsable end
    local highlight=row.BuyAreaHighlight
    local card=row.StatusArtwork
    eq(card:GetParent(),row,'native idle artwork is reused on the real row')
    eq(card:GetAtlas(),'common-button-list-small')
    eq(card.atlasUseSize,false,'native atlas dimensions do not override configurable row sizing')
    eq(card.blendMode,'BLEND')
    near(card:GetAlpha(),1.0,'the dark native card artwork uses full texture opacity')
    eq(card.rotation,0,'the native card art remains horizontal')
    local mask=row.StatusMask
    eq(mask:GetAtlas(),'common-button-list-small','the mask uses the matching native list atlas')
    eq(mask.allPoints,card,'the mask follows the inset card bounds')
    eq(card.masks,nil,'the idle atlas supplies its own corner alpha')
    for _,layer in ipairs({row.StatusBackground,row.ItemTint}) do
        eq(layer:GetAtlas(),nil,'semantic colors are independent of the dark idle RGB')
        eq(layer.blendMode,'BLEND')
        eq(layer.allPoints,card)
        eq(#layer.masks,1)
        eq(layer.masks[1],mask,'semantic layers share one mask per row')
    end
    eq(card:GetNumPoints(),2,'card artwork uses row-relative bounds rather than a fixed size')
    local point,relative,relativePoint,x,y=card:GetPoint(1)
    eq(point,'TOPLEFT');eq(relative,row);eq(relativePoint,'TOPLEFT');eq(x,0);eq(y,-1)
    point,relative,relativePoint,x,y=card:GetPoint(2)
    eq(point,'BOTTOMRIGHT');eq(relative,row);eq(relativePoint,'BOTTOMRIGHT');eq(x,0);eq(y,1)
    eq(highlight:GetParent(),row,'hover highlight is layered with the full row background')
    eq(highlight.drawLayer,'BACKGROUND')
    eq(highlight.drawSubLevel,2,'hover overlay draws above static and animated item tints')
    eq(highlight:GetAtlas(),'common-button-list-small-selected')
    eq(highlight.atlasUseSize,false,'hover art follows row bounds instead of native dimensions')
    eq(highlight.blendMode,'BLEND')
    near(highlight:GetAlpha(),0.48,'the selected artwork is translucent enough to preserve semantic colors')
    eq(highlight.allPoints,card,'idle and hover artwork share identical inset bounds')
    eq(highlight.color,nil,'the obsolete uniform white overlay is removed')
    eq(highlight:IsShown(),false,'pooled rows begin without a stale hover overlay')
    eq(row.Separator:IsShown(),false,'native card borders replace the old row separator')

    local settings=ns:GetSettings('vendorList')
    v.scroll.mouseOver=true
    local function CheckState(entry,favorite,reagent,unusable,label,tracked)
        assert(entry and entry.itemID,label..' should have a test item ID')
        entry.info.isUsable=not unusable
        zTweaksCharDB.vendorFavorites=favorite and {[entry.itemID]=true} or {}
        v.selectedRecipeReagents=reagent and {[entry.itemID]=true} or {}
        v.trackedRecipeReagents=tracked and {[entry.itemID]=true} or {}
        row.mouseOver=true
        v:RenderEntry(row,entry,1)
        row.scripts.OnEnter(row)
        eq(highlight:IsShown(),true,label..' uses the same full-row hover overlay')
        eq(row.StatusArtwork,card,label..' reuses its native idle card')
        eq(highlight:GetAtlas(),'common-button-list-small-selected',label..' uses the native selected card')
        local function CheckGradient(texture,multiplier,opacity)
            local direction,bottom,top=table.unpack(texture.gradient)
            eq(direction,'VERTICAL')
            for _,channel in ipairs({'r','g','b'}) do
                near(bottom[channel],top[channel]*multiplier)
            end
            eq(bottom.a,opacity);eq(top.a,opacity)
            eq(texture:GetAlpha(),1)
        end
        if unusable then CheckGradient(row.StatusBackground,0.65,0.24)
        else near(row.StatusBackground:GetAlpha(),0.05) end
        if unusable then eq(row.statusStyle,'unusable',label..' retains the red status background') end
        if not unusable and (favorite or reagent or tracked) then
            CheckGradient(row.ItemTint,0.65,(reagent or tracked) and settings.reagentHighlightOpacity or settings.favoriteHighlightOpacity)
        else eq(row.ItemTint:IsShown(),false) end
        near(highlight:GetAlpha(),0.48,label..' retains the selected-art hover opacity')
        if unusable then
            eq(row.ItemTint:IsShown(),false,'the unusable tint takes priority')
            if favorite then eq(row.FavoriteStar.Icon:GetAtlas(),'tradeskills-star') end
        elseif reagent or tracked then
            eq(row.ItemTint:IsShown(),true)
            near(row.ItemTint.gradient[3].r,settings.reagentHighlightColor[1],label..' keeps the reagent tint')
        elseif favorite then
            eq(row.ItemTint:IsShown(),true)
            near(row.ItemTint.gradient[3].r,settings.favoriteHighlightColor[1],label..' keeps the favorite tint')
        end
        row.mouseOver=false
        row.scripts.OnLeave(row)
        eq(highlight:IsShown(),false,label..' clears hover after leaving')
    end
    CheckState(v.visibleEntries[1],false,false,false,'ordinary item')
    CheckState(v.visibleEntries[2],true,false,false,'favorite item')
    CheckState(v.visibleEntries[3],false,true,false,'recipe reagent')
    CheckState(v.visibleEntries[4],false,false,true,'unusable item')
    CheckState(v.visibleEntries[4],true,false,true,'unusable favorite')
    CheckState(v.visibleEntries[5],true,true,true,'unusable favorite recipe reagent')
    CheckState(v.visibleEntries[6],false,false,false,'tracked recipe reagent',true)
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    v.scroll.mouseOver=oldScrollMouseOver
    for entry,usable in pairs(oldUsability) do entry.info.isUsable=usable end
    row.mouseOver=false
    v:Refresh(true)
    eq(highlight:IsShown(),false,'refreshing a rebound row clears hover')

    local statusColor=row.StatusBackground.vertexColor
    local statusOpacity=row.StatusBackground:GetAlpha()
    local oldWidth=row:GetWidth()
    row:SetWidth(math.max(200,oldWidth-80))
    v:StyleRow(row)
    eq(highlight.allPoints,card,'native hover artwork follows width changes')
    eq(select(2,card:GetPoint(1)),row,'idle art remains anchored to the row after width changes')
    row:SetWidth(oldWidth)
    v:StyleRow(row)
    for _,height in ipairs({20,24,40}) do
        v:SetRowHeight(height)
        eq(row:GetHeight(),height,'native card supports each end of the row-height range')
        eq(row.ItemButton:GetHeight(),v.iconSize-2,'icon size follows configured row height with a small inset')
        eq(highlight.allPoints,card,'hover art remains aligned to the idle art after row resizing')
        eq(card:GetNumPoints(),2,'row resizing does not replace sliced artwork anchors')
        for i=1,3 do near(row.StatusBackground.vertexColor[i],statusColor[i],
            'hover styling preserves the row state color') end
        near(row.StatusBackground:GetAlpha(),statusOpacity,
            'hover styling preserves the row state opacity')
    end

    row.mouseOver=false
    row.scripts.OnLeave(row)
    eq(highlight:IsShown(),false,'leaving the row clears the overlay')
    row.mouseOver=true
    row.scripts.OnEnter(row)
    row.mouseOver=false
    row:Hide()
    v:RenderEntry(row,v.visibleEntries[1],1)
    eq(highlight:IsShown(),false,'rebinding a pooled row clears its old hover state')

    local proxy=v:CreateRow(#v.rows+1,v.child,true)
    eq(proxy.StatusArtwork:GetAtlas(),row.StatusArtwork:GetAtlas(),'animation proxies share the row card artwork')
    eq(proxy.StatusMask:GetAtlas(),mask:GetAtlas(),'proxies use an equivalent mask')
    eq(proxy.StatusMask.allPoints,proxy.StatusArtwork)
    eq(proxy.StatusArtwork.masks,nil,'proxy idle artwork uses its own corner alpha')
    eq(proxy.ItemTint.masks[1],proxy.StatusMask,'proxy tints follow their own card')
    eq(proxy.BuyAreaHighlight:GetAtlas(),row.BuyAreaHighlight:GetAtlas(),'animation proxies share the hover artwork')
    proxy.mouseOver=true
    v:RenderEntry(proxy,v.visibleEntries[1],1)
    eq(proxy.BuyAreaHighlight:IsShown(),false,'non-interactive animation proxies do not show hover overlays')
    proxy:Hide()

    v:SetRowHeight(oldHeight)
    v:Refresh(true)
end)
test('vendor favorites use pooled stars and character item IDs',function()
    local row=v.rows[1]
    local star=row.FavoriteStar
    local previousClicks=#clicks
    local oldScrollMouseOver=v.scroll.mouseOver
    v.scroll.mouseOver=true
    eq(star:GetWidth(),15);eq(star:GetHeight(),14.25)
    eq(star:IsShown(),false);eq(row.ItemTint:IsShown(),false)
    row.mouseOver=true
    row.BuyArea.scripts.OnEnter(row.BuyArea)
    eq(star:IsShown(),true);eq(star.Icon:GetAtlas(),'tradeskills-star-off')
    row.BuyArea.scripts.OnLeave(row.BuyArea)
    eq(star:IsShown(),true,'moving from the row to the star keeps it visible')
    star.scripts.OnEnter(star)
    eq(GameTooltip.title,'Add to favorites')
    star.scripts.OnClick(star,'RightButton')
    eq(zTweaksCharDB.vendorFavorites,nil)
    star.scripts.OnClick(star,'LeftButton')
    eq(GameTooltip.title,'Remove from favorites')
    eq(zTweaksCharDB.vendorFavorites[1],true)
    eq(star.Icon:GetAtlas(),'tradeskills-star')
    row.mouseOver=false
    star.scripts.OnLeave(star)
    eq(star:IsShown(),true);eq(row.ItemTint:IsShown(),true)
    eq(#clicks,previousClicks,'favorite clicks cannot purchase or link an item')
    row.mouseOver=true
    star.scripts.OnEnter(star)
    row.mouseOver=false
    v.scroll.scripts.OnVerticalScroll(v.scroll,240)
    eq(row.FavoriteStar,star);eq(row.favoriteItemID,11)
    eq(star:IsShown(),false);eq(row.ItemTint:IsShown(),false)
    eq(GameTooltip:IsShown(),false,'recycling dismisses the star tooltip')
    v.scroll.scripts.OnVerticalScroll(v.scroll,0)
    eq(star:IsShown(),true)

    local originalLink=GetMerchantItemLink
    GetMerchantItemLink=function(i)
        if i==1 then return '|cff1eff00|Hitem:991|h[Same name]|h|r' end
        if i==2 then return '|cffffffff|Hitem:1:0:0|h[Different name]|h|r' end
        return originalLink(i)
    end
    event('MERCHANT_CLOSED')
    eq(row.favoriteItemID,nil);eq(star:IsShown(),false);eq(row.ItemTint:IsShown(),false)
    event('MERCHANT_SHOW')
    eq(v.rows[1].ItemButton:GetID(),2,'favorite moves to the top at the next vendor')
    eq(v.rows[1].FavoriteStar:IsShown(),true,'favorites follow the item across vendor slots')

    local character=zTweaksCharDB
    zTweaksCharDB={}
    v:Refresh(true)
    eq(v.rows[2].FavoriteStar:IsShown(),false,'another character has separate favorites')
    zTweaksCharDB={vendorFavorites={[1]=true}}
    v:Refresh(true)
    eq(v.rows[1].FavoriteStar:IsShown(),true,'restoring saved IDs restores the favorite')
    character.useCharacterSettings=true
    character.modules={vendorList=ns:GetSettings('vendorList')}
    zTweaksCharDB=character
    v:Refresh(true)
    eq(v.rows[1].FavoriteStar:IsShown(),true,'character settings mode uses the same favorite IDs')
    character.useCharacterSettings,character.modules,character.vendorFavorites=nil,nil,nil
    v.scroll.mouseOver=oldScrollMouseOver
    GetMerchantItemLink=originalLink
    v:Refresh(true)
end)
test('vendor favorites filter combines with search and stock and resets',function()
    local star2=v.rows[2].FavoriteStar
    star2.scripts.OnClick(star2,'LeftButton')
    v.rows[2].FavoriteStar.scripts.OnClick(v.rows[2].FavoriteStar,'LeftButton')
    local favoriteOption
    local menu={}
    function menu:CreateCheckbox(label,checked,toggle)
        if label=='Show favorites only' then favoriteOption={checked=checked,toggle=toggle} end
    end
    function menu:CreateDivider() end
    function menu:CreateTitle() end
    function menu:CreateButton() return self end
    function menu:SetSelectionIgnored() end
    v.filterDropdown.menuGenerator(v.filterDropdown,menu)
    eq(favoriteOption.checked(),false)
    favoriteOption.toggle()
    eq(favoriteOption.checked(),true);eq(v.filterResetButton:IsShown(),true)
    eq(v.count,2);eq(v.visibleEntries[1].itemID,1);eq(v.visibleEntries[2].itemID,2)
    v.entries[1].info.numAvailable=0
    ns:SetSetting('vendorList','hideSoldOut',true)
    eq(v.count,1);eq(v.visibleEntries[1].itemID,2)
    ns:SetSetting('vendorList','hideSoldOut',false)
    v.searchBox:SetText('item 1')
    eq(v.count,1);eq(v.visibleEntries[1].itemID,1)
    v.rows[1].FavoriteStar.scripts.OnClick(v.rows[1].FavoriteStar,'LeftButton')
    eq(v.count,0)
    v.searchBox:SetText('')
    eq(v.count,1)
    MerchantFrame.selectedTab=2;MerchantFrame_Update();flush()
    eq(v.count,buyback);eq(v.rows[1].FavoriteStar:IsShown(),false)
    MerchantFrame.selectedTab=1;MerchantFrame_Update();flush()
    v.filterResetButton.scripts.OnClick()
    eq(favoriteOption.checked(),false);eq(v.count,count)
    eq(zTweaksCharDB.vendorFavorites[2],true,'reset leaves saved favorites intact')
    v.rows[1].FavoriteStar.scripts.OnClick(v.rows[1].FavoriteStar,'LeftButton')
    eq(zTweaksCharDB.vendorFavorites[2],nil)
    zTweaksCharDB.vendorFavorites=nil
end)
test('vendor favorites resolve late item links and skip currency rows',function()
    local originalLink=GetMerchantItemLink
    GetMerchantItemLink=function(i)
        if i==1 then return nil end
        if i==2 then return '|Hcurrency:99|h[Currency]|h' end
        return originalLink(i)
    end
    v:Refresh(true)
    eq(v.rows[1].favoriteItemID,nil);eq(v.rows[2].favoriteItemID,nil)
    v.rows[2].mouseOver=true
    v.rows[2].BuyArea.scripts.OnEnter(v.rows[2].BuyArea)
    eq(v.rows[2].FavoriteStar:IsShown(),false)
    v.rows[2].mouseOver=false
    v.rows[2].BuyArea.scripts.OnLeave(v.rows[2].BuyArea)
    GetMerchantItemLink=originalLink
    event('GET_ITEM_INFO_RECEIVED',1,true);flush()
    eq(v.rows[1].favoriteItemID,1)
end)
test('shared quest consumers register Questie callbacks once and stop listening when unused',function()
    local oldQuestie=Questie
    local service=ns.QuestItems
    local readyCallback, questCallback, readyRegistrations, updateRegistrations
    readyRegistrations, updateRegistrations=0,0
    Questie={API={isReady=false,
        RegisterOnReady=function(callback) readyRegistrations=readyRegistrations+1;readyCallback=callback end,
        RegisterForQuestUpdates=function(callback) updateRegistrations=updateRegistrations+1;questCallback=callback end}}
    local consumer='questItemsCallbackTest'
    service:RegisterConsumer(consumer,function() end)
    service:SetConsumerActive('vendorList',false)
    service:SetConsumerActive('lootFeed',false)
    local function hasQuestListener()
        for _,candidate in ipairs(frames) do
            if candidate.scripts.OnEvent and candidate.events.QUEST_LOG_UPDATE then return true end
        end
        return false
    end
    eq(hasQuestListener(),false,'no quest event work runs when both feature consumers are inactive')
    service:SetConsumerActive('vendorList',true)
    eq(hasQuestListener(),true,'Vendor List can activate the shared quest service by itself')
    service:SetConsumerActive('vendorList',false)
    service:SetConsumerActive('lootFeed',true)
    eq(hasQuestListener(),true,'Loot Feed can activate the shared quest service by itself')
    service:SetConsumerActive('lootFeed',false)
    eq(hasQuestListener(),false,'the shared quest listener stops after both feature consumers deactivate')
    service:SetConsumerActive(consumer,true)
    service:SetConsumerActive(consumer,false)
    service:SetConsumerActive(consumer,true)
    eq(readyRegistrations,1,'Questie readiness is subscribed only once')
    eq(updateRegistrations,1,'Questie quest updates are subscribed only once')
    assert(type(readyCallback)=='function' and type(questCallback)=='function')
    service:SetConsumerActive(consumer,false)
    eq(hasQuestListener(),false,'the shared quest listener unregisters when neither consumer needs quest updates')
    Questie=oldQuestie
    service:SetConsumerActive('vendorList',v and v.active or false)
    service:SetConsumerActive('lootFeed',ns.LootFeed and ns.LootFeed.active or false)
end)

test('shared quest refresh reuses a snapshot requested before its queued callback',function()
    local oldQuestLog=C_QuestLog
    local scans=0
    C_QuestLog={
        GetNumQuestLogEntries=function() return 1 end,
        GetInfo=function() return {questID=89002,isHeader=false} end,
        GetQuestObjectives=function()
            scans=scans+1
            return {{type='item',itemID=90103,text='Final Candle: 1/2',finished=false,numFulfilled=1,numRequired=2}}
        end,
    }
    local service=ns.QuestItems
    service:SetConsumerActive('vendorList',false)
    service:SetConsumerActive('lootFeed',false)
    local consumer='questItemsCoalescingTest'
    service:RegisterConsumer(consumer,function() end)
    service.cache=nil
    service:SetConsumerActive(consumer,true)
    service:GetSnapshot()
    scans=0
    event('QUEST_LOG_UPDATE')
    eq(scans,0,'the invalidation queues the shared rescan')
    service:GetSnapshot()
    eq(scans,1,'an immediate consumer read builds the fresh snapshot once')
    flush()
    eq(scans,1,'the queued refresh reuses that snapshot instead of rescanning objectives')
    service:SetConsumerActive(consumer,false)
    C_QuestLog=oldQuestLog
    service.cache=nil
end)

test('shared quest index distinguishes vendor needs from recently fulfilled loot items',function()
    local oldQuestLog, oldQuestie = C_QuestLog, Questie
    local service = assert(ns.QuestItems, 'shared quest item service must be loaded')
    Questie = nil
    C_QuestLog = {
        GetNumQuestLogEntries=function() return 1 end,
        GetInfo=function() return {questID=89001,isHeader=false,isComplete=false} end,
        GetQuestObjectives=function()
            return {
                {type='item',itemID=90101,text='Silverleaf: 2/5',finished=false,numFulfilled=2,numRequired=5},
                {type='item',itemID=90102,text='Holy Candle: 5/5',finished=true,numFulfilled=5,numRequired=5},
            }
        end,
        GetQuestRequiredItems=function()
            return {{itemID=90101},{itemID=90102}}
        end,
    }
    service:Invalidate('test')
    flush()
    local first = service:GetSnapshot()
    local second = service:GetSnapshot()
    eq(first,second,'both modules should reuse one lazily built quest snapshot')
    local vendorIDs = service:GetOutstandingItemIDs()
    eq(vendorIDs[90101],true,'outstanding collection objectives are vendor candidates')
    eq(vendorIDs[90102],nil,'fulfilled objectives are not vendor candidates')
    eq(service:IsLootQuestItem(90102,'Holy Candle',false),true,
        'Loot Feed retains the final fulfilled objective item while its quest remains active')
    eq(service:IsLootQuestItem(77777,'Ordinary Item',false),false)
    C_QuestLog, Questie = oldQuestLog, oldQuestie
    service:Invalidate('test-restore')
end)

test('shared quest index uses per-quest Blizzard fallback when Questie data is partial or not ready',function()
    local oldQuestLog, oldQuestie, oldLoader = C_QuestLog, Questie, QuestieLoader
    local service = ns.QuestItems
    Questie = {API={isReady=true}}
    QuestieLoader = {ImportModule=function(_, name)
        if name=='ActiveQuests' then return {GetAll=function() return {
            [88001]={quest={ObjectiveData={[1]={Type='item',Id=99201,Text='Questie Candle'}}}},
        } end} end
        if name=='QuestLogCache' then return {TryGetQuest=function(id)
            if id==88001 then return {isComplete=0,objectives={[1]={type='item',finished=false,numFulfilled=0,numRequired=1}}} end
        end} end
        if name=='QuestieDB' then return {IsComplete=function() return 0 end} end
    end}
    C_QuestLog = {
        GetNumQuestLogEntries=function() return 2 end,
        GetInfo=function(index) return {questID=index==1 and 88001 or 88002,isHeader=false} end,
        GetQuestObjectives=function(questID)
            if questID==88001 then return nil end
            return {{type='item',itemID=99202,text='Blizzard Candle: 0/2',finished=false,numFulfilled=0,numRequired=2}}
        end,
    }
    service.cache=nil
    local vendorIDs=service:GetOutstandingItemIDs()
    eq(vendorIDs[99201],true,'Questie resolves one quest whose native objectives are not loaded')
    eq(vendorIDs[99202],true,'a second quest still uses native data when missing from Questie')

    local importCount=0
    Questie.API.isReady=false
    QuestieLoader={ImportModule=function() importCount=importCount+1;error('Questie must wait for API readiness') end}
    C_QuestLog={
        GetNumQuestLogEntries=function() return 1 end,
        GetInfo=function() return {questID=88003,isHeader=false} end,
        GetQuestObjectives=function() return {{type='item',itemID=99203,text='Ready Fallback: 0/1',finished=false,numFulfilled=0,numRequired=1}} end,
    }
    service.cache=nil
    eq(service:GetOutstandingItemIDs()[99203],true,'native objectives work while Questie is still initializing')
    eq(importCount,0,'Questie internals are not read before API readiness')
    C_QuestLog, Questie, QuestieLoader = oldQuestLog, oldQuestie, oldLoader
    service.cache=nil
end)

test('shared loot classification retains Kerzo active-quest matching and recent turn-ins',function()
    local oldQuestLog, oldKerzo = C_QuestLog, KerzosQuestLog
    local service = ns.QuestItems
    local questID, itemID = 88004, 99204
    C_QuestLog={
        GetNumQuestLogEntries=function() return 1 end,
        GetInfo=function() return {questID=questID,isHeader=false} end,
        GetQuestObjectives=function() return {{type='item',itemID=itemID,text='Candle: 1/1',finished=true,numFulfilled=1,numRequired=1}} end,
    }
    KerzosQuestLog={Questie={ObtenerMisionesDeObjeto=function(_, id)
        if id==99205 then return {questID} end
        if id==99206 then return {questID+1} end
    end}}
    service.cache=nil
    eq(service:IsLootQuestItem(99205,'Related Quest Item',false),true,'Kerzo related-quest data is limited to active quests')
    eq(service:IsLootQuestItem(99206,'Unrelated Item',false),false,'inactive Kerzo quest associations do not classify loot')
    eq(service:IsLootQuestItem(itemID,'Candle',false),true,'fulfilled objectives remain Loot Feed candidates')

    local testConsumer='questItemsRecentTurnInTest'
    service:RegisterConsumer(testConsumer,function() end)
    service:SetConsumerActive(testConsumer,true)
    service.cache=nil
    service:GetSnapshot()
    C_QuestLog.GetNumQuestLogEntries=function() return 0 end
    C_QuestLog.GetInfo=function() return nil end
    event('QUEST_TURNED_IN',questID)
    flush()
    eq(service:IsLootQuestItem(itemID,'Candle',false),true,'recently fulfilled items survive a turn-in refresh briefly')
    service:SetConsumerActive(testConsumer,false)
    C_QuestLog, KerzosQuestLog = oldQuestLog, oldKerzo
    service.cache=nil
end)

test('shared quest data requests have bounded retries and recover after data arrives',function()
    local oldQuestLog = C_QuestLog
    local requests, loaded = 0, false
    C_QuestLog={
        GetNumQuestLogEntries=function() return 1 end,
        GetInfo=function() return {questID=88007,isHeader=false} end,
        GetQuestObjectives=function()
            if loaded then return {{type='item',itemID=99207,text='Loaded Candle: 0/1',finished=false,numFulfilled=0,numRequired=1}} end
        end,
        RequestLoadQuestByID=function() requests=requests+1 end,
    }
    local service=ns.QuestItems
    local consumer='questItemsBoundedRetryTest'
    service:RegisterConsumer(consumer,function() end)
    service:SetConsumerActive(consumer,true)
    service.cache=nil
    service:GetSnapshot()
    service.cache=nil;service:GetSnapshot()
    service.cache=nil;service:GetSnapshot()
    eq(requests,2,'failed quest data requests stop after the configured retry limit')
    event('QUEST_DATA_LOAD_RESULT',88007,true)
    flush()
    eq(requests,2,'a successful callback without objective data cannot restart an endless request loop')
    loaded=true
    service.cache=nil
    eq(service:GetOutstandingItemIDs()[99207],true,'a later successful read recovers without a separate quest database')
    service:SetConsumerActive(consumer,false)
    C_QuestLog=oldQuestLog
    service.cache=nil
end)

test('unrelated quest progress does not notify Vendor List or Loot Feed consumers',function()
    local oldQuestLog=C_QuestLog
    local service=ns.QuestItems
    local monsterProgress=0
    C_QuestLog={
        GetNumQuestLogEntries=function() return 1 end,
        GetInfo=function() return {questID=88008,isHeader=false} end,
        GetQuestObjectives=function() return {
            {type='item',itemID=99208,text='Shared Candle: 1/4',finished=false,numFulfilled=1,numRequired=4},
            {type='monster',text='Wolf slain: '..monsterProgress..'/3',finished=false,numFulfilled=monsterProgress,numRequired=3},
        } end,
    }
    local callbacks,consumer=0,'questItemsUnrelatedProgressTest'
    service:RegisterConsumer(consumer,function() callbacks=callbacks+1 end)
    service.cache=nil
    service:SetConsumerActive(consumer,true)
    service:GetSnapshot()
    monsterProgress=1
    event('QUEST_LOG_CRITERIA_UPDATE',88008,2)
    flush()
    eq(callbacks,0,'monster-only progress leaves shared item classifications unchanged')
    service:SetConsumerActive(consumer,false)
    C_QuestLog=oldQuestLog
    service.cache=nil
end)

test('vendor quest lookup prefers Questie item IDs and falls back to Blizzard objective names',function()
    local oldLoader, oldQuestLog, oldQuestie = QuestieLoader, C_QuestLog, Questie
    local oldQuestIDs, oldObjectiveIDs, oldNames = v.questItemIDs, v.questObjectiveItemIDs, v.questObjectiveNames
    local cache = {
        [7001] = {objectives = {
            [1] = {type='item', finished=false, numFulfilled=1, numRequired=5},
            [2] = {type='item', finished=true, numFulfilled=3, numRequired=3},
            [3] = {type='item', finished=false, numFulfilled=0, numRequired=0},
        }},
    }
    local active = {
        [7001] = {quest={ObjectiveData={
            [1]={Type='item',Id=17}, [2]={Type='item',Id=18}, [3]={Type='item',Id=20},
        }}}
    }
    local completion=0
    QuestieLoader = {ImportModule=function(_, name)
        if name=='ActiveQuests' then return {GetAll=function() return active end} end
        if name=='QuestLogCache' then return {TryGetQuest=function(id) return cache[id] end} end
        if name=='QuestieDB' then return {IsComplete=function() return completion end} end
    end}
    Questie = {API={isReady=true}}
    C_QuestLog = nil
    ns.QuestItems:Invalidate('test-questie')
    v:UpdateQuestItemLookup(true)
    eq(v.questItemIDs[17],true,'Questie objective data maps the exact outstanding item ID')
    eq(v.questItemIDs[18],nil,'completed item objectives are excluded')
    eq(v.questItemIDs[20],nil,'zero-count objectives are not treated as outstanding')
    completion=1
    ns.QuestItems:Invalidate('test-questie-complete')
    v:UpdateQuestItemLookup(true)
    eq(v.questItemIDs[17],nil,'items from completed quests awaiting turn-in are excluded')

    QuestieLoader = nil
    C_QuestLog = {
        GetNumQuestLogEntries=function() return 1 end,
        GetInfo=function() return {questID=7002,isHeader=false,isComplete=false} end,
        IsComplete=function() return false end,
        GetQuestObjectives=function()
            return {
                {type='item',finished=false,numFulfilled=1,numRequired=5,text='Item 19: 1/5'},
                {type='item',finished=false,numFulfilled=0,numRequired=1,text='Shared Name: 0/1'},
            }
        end,
    }
    Questie = nil
    ns.QuestItems:Invalidate('test-blizzard-fallback')
    v:UpdateQuestItemLookup(true)
    eq(v.questItemIDs[19],true,'the Blizzard fallback uses an exact, unambiguous objective item name')
    eq(v.questItemIDs[17],nil,'fallback results replace stale Questie results')

    local oldMerchantInfo=C_MerchantFrame.GetItemInfo
    C_MerchantFrame.GetItemInfo=function(index)
        local info=oldMerchantInfo(index)
        if index==20 or index==21 then info.name='Shared Name' end
        return info
    end
    v.questRequirementsReady=false
    v:CollectEntries(true)
    eq(v.questItemIDs[20],nil,'ambiguous item names are ignored by the fallback')
    eq(v.questItemIDs[21],nil,'both ambiguous merchant rows stay unmarked')
    C_MerchantFrame.GetItemInfo=oldMerchantInfo

    QuestieLoader, C_QuestLog, Questie = oldLoader, oldQuestLog, oldQuestie
    ns.QuestItems:Invalidate('test-restore')
    v.questRequirementsReady = false
    v:CollectEntries(true)
    v.questItemIDs, v.questObjectiveItemIDs, v.questObjectiveNames = oldQuestIDs, oldObjectiveIDs, oldNames
end)
test('vendor quest tint and sorting stay independent and quest state wins color precedence',function()
    local settings=ns:GetSettings('vendorList')
    local oldValues={prioritizeQuestItems=settings.prioritizeQuestItems,
        prioritizeFavorites=settings.prioritizeFavorites,
        prioritizeSelectedReagents=settings.prioritizeSelectedReagents,
        prioritizeTrackedReagents=settings.prioritizeTrackedReagents,
        favoritesOnly=settings.favoritesOnly,hideUnusable=settings.hideUnusable,
        hideSoldOut=settings.hideSoldOut,filterProfessions=settings.filterProfessions,
        filterClasses=settings.filterClasses,questHighlightOpacity=settings.questHighlightOpacity}
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldQuestIDs,oldSelected,oldTracked=v.questItemIDs,v.selectedRecipeReagents,v.trackedRecipeReagents
    local oldSearch=v.searchBox:GetText()

    settings.prioritizeQuestItems=true;settings.prioritizeFavorites=false
    settings.prioritizeSelectedReagents=true;settings.prioritizeTrackedReagents=false
    settings.favoritesOnly=false;settings.hideUnusable=false;settings.hideSoldOut=false
    settings.filterProfessions=false;settings.filterClasses=false
    zTweaksCharDB.vendorFavorites={[17]=true}
    v.questItemIDs={[17]=true}
    v.selectedRecipeReagents={[16]=true,[17]=true};v.trackedRecipeReagents={}
    v.searchBox:SetText('')
    v:BuildVisibleEntries()
    eq(v.visibleEntries[1].itemID,17,'quest items lead selected reagents and favorites')
    v:RenderEntry(v.rows[1],v.visibleEntries[1],1)
    near(v.rows[1].ItemTint.gradient[3].r,settings.questHighlightColor[1],
        'quest coloring takes precedence over reagent and favorite coloring')
    near(v.rows[1].ItemTint.gradient[3].a,settings.questHighlightOpacity)

    local ordered=v.visibleEntries
    settings.questHighlightOpacity=0
    v:RenderEntry(v.rows[1],v.visibleEntries[1],1)
    eq(v.questItemIDs[17],true,'zero visual opacity does not disable quest detection')
    eq(v.rows[1].ItemTint:IsShown(),false,'zero quest opacity removes only the tint')
    eq(v.visibleEntries,ordered,'opacity changes do not alter sorting')

    settings.prioritizeQuestItems=false
    v:BuildVisibleEntries()
    eq(v.visibleEntries[1].itemID,16,'disabling quest priority restores existing reagent order')
    assert(v.questItemIDs[17],'quest coloring remains enabled with sorting disabled')

    settings.prioritizeQuestItems=oldValues.prioritizeQuestItems
    settings.prioritizeFavorites=oldValues.prioritizeFavorites
    settings.prioritizeSelectedReagents=oldValues.prioritizeSelectedReagents
    settings.prioritizeTrackedReagents=oldValues.prioritizeTrackedReagents
    settings.favoritesOnly=oldValues.favoritesOnly;settings.hideUnusable=oldValues.hideUnusable
    settings.hideSoldOut=oldValues.hideSoldOut;settings.filterProfessions=oldValues.filterProfessions
    settings.filterClasses=oldValues.filterClasses;settings.questHighlightOpacity=oldValues.questHighlightOpacity
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.questItemIDs,v.selectedRecipeReagents,v.trackedRecipeReagents=oldQuestIDs,oldSelected,oldTracked
    v.searchBox:SetText(oldSearch or '')
    v:Refresh(true);flush()
end)
test('vendor already-known state uses localized merchant tooltip data without profession APIs',function()
    local oldCount, oldItemInfo, oldItemLink = GetMerchantNumItems, C_MerchantFrame.GetItemInfo, GetMerchantItemLink
    local oldMerchantTooltip, oldHyperlink = C_TooltipInfo.GetMerchantItem, C_TooltipInfo.GetHyperlink
    local oldInstant, oldSpell = C_Item.GetItemInfoInstant, C_Item.GetItemSpell
    local oldRecipeInfo, oldKnownText = C_TradeSkillUI.GetRecipeInfo, ITEM_SPELL_KNOWN
    local oldUsageType = Enum.TooltipDataLineType and Enum.TooltipDataLineType.UsageRequirement
    local settings = ns:GetSettings('vendorList')
    local oldFilterClasses, oldFilterProfessions = settings.filterClasses, settings.filterProfessions
    local oldProfessions = knownProfessions[1]
    knownProfessions[1], knownProfessions[101] = 101, 'Alchemy'
    settings.filterClasses, settings.filterProfessions = false, false
    GetMerchantNumItems = function() return 2 end
    C_MerchantFrame.GetItemInfo = function(index)
        return {name='Recipe '..index, texture=index, price=1, stackCount=1, numAvailable=-1,
            isPurchasable=true, isUsable=index ~= 1}
    end
    GetMerchantItemLink = function(index) return 'item:'..(97000 + index) end
    C_Item.GetItemInfoInstant = function(itemID)
        return itemID, 'Recipe', 'Alchemy', '', 456, 9, 1
    end
    C_Item.GetItemSpell = nil
    C_TradeSkillUI.GetRecipeInfo = nil
    ITEM_SPELL_KNOWN = 'Bereits erlernt'
    Enum.TooltipDataLineType = Enum.TooltipDataLineType or {}
    Enum.TooltipDataLineType.UsageRequirement = 44
    local merchantScans = 0
    C_TooltipInfo.GetMerchantItem = function(index)
        merchantScans = merchantScans + 1
        if index == 1 then
            return {lines={{type=44, leftText=ITEM_SPELL_KNOWN}}}
        end
        return {lines={{type=44, leftText='Requires Alchemy'}}}
    end
    C_TooltipInfo.GetHyperlink = function(link)
        return {lines={{leftText='Recipe tooltip without merchant known status '..link}}}
    end

    v:CollectEntries(true)
    flush();flush()
    v:RefreshKnownItemStates()
    eq(merchantScans, 2, 'merchant tooltip data is scanned once per recipe item')
    eq(v:IsKnownRecipeItem(97001), true, 'localized structured known marker is detected without profession recipe APIs')
    eq(v:IsKnownRecipeItem(97002), false, 'a complete tooltip without the marker is classified as not known')
    eq(v.entries[1].alreadyKnown, true, 'known status is copied to merchant entries with filtering disabled')
    eq(v:GetRowStyle({alreadyKnown=true, info={isUsable=false, isPurchasable=true}}, 1), 'normal',
        'known items are not given the generic unusable style')

    C_Item.GetItemInfoInstant, C_Item.GetItemSpell = oldInstant, oldSpell
    C_TradeSkillUI.GetRecipeInfo, ITEM_SPELL_KNOWN = oldRecipeInfo, oldKnownText
    if oldUsageType == nil then Enum.TooltipDataLineType.UsageRequirement = nil
    else Enum.TooltipDataLineType.UsageRequirement = oldUsageType end
    C_TooltipInfo.GetMerchantItem, C_TooltipInfo.GetHyperlink = oldMerchantTooltip, oldHyperlink
    GetMerchantNumItems, C_MerchantFrame.GetItemInfo, GetMerchantItemLink = oldCount, oldItemInfo, oldItemLink
    settings.filterClasses, settings.filterProfessions = oldFilterClasses, oldFilterProfessions
    knownProfessions[1], knownProfessions[101] = oldProfessions, nil
    v:CollectEntries(true);flush()
end)
test('vendor known-item scans retry incomplete tooltip data and invalidate while closed',function()
    local oldCount,oldInfo,oldLink=GetMerchantNumItems,C_MerchantFrame.GetItemInfo,GetMerchantItemLink
    local oldInstant,oldGetItemInfo=C_Item.GetItemInfoInstant,C_Item.GetItemInfo
    local oldMerchantTooltip,oldHyperlink=C_TooltipInfo.GetMerchantItem,C_TooltipInfo.GetHyperlink
    local oldKnownText=ITEM_SPELL_KNOWN
    local oldActive,oldMerchantShown=v.active,MerchantFrame:IsShown()
    local itemID=97011
    GetMerchantNumItems=function() return 1 end
    C_MerchantFrame.GetItemInfo=function() return {name='Recipe Retry',texture=1,price=1,stackCount=1,
        numAvailable=-1,isPurchasable=true,isUsable=false} end
    GetMerchantItemLink=function() return 'item:'..itemID end
    C_Item.GetItemInfoInstant=function() return itemID,'Recipe','Alchemy','',456,9,1 end
    C_Item.GetItemInfo=function() return 'Recipe Retry' end
    ITEM_SPELL_KNOWN='Already Known'
    C_TooltipInfo.GetMerchantItem=function() return nil end
    C_TooltipInfo.GetHyperlink=function() return nil end
    ns.VendorFilters.ruleCache[itemID]=nil
    ns.VendorFilters:QueueKnownScans({{itemID=itemID,link='item:'..itemID,index=1}})
    flush()
    local rules=ns.VendorFilters.ruleCache[itemID]
    eq(rules.knownScanComplete,nil,'an unavailable tooltip remains unknown rather than being cached false')
    eq(rules.knownScanAttempts,1,'the first incomplete tooltip is attempted once')

    MerchantFrame:Show();v.active=true
    local merchantTooltipCalls=0
    C_TooltipInfo.GetMerchantItem=function()
        merchantTooltipCalls=merchantTooltipCalls+1
        return {lines={{leftText=ITEM_SPELL_KNOWN}}}
    end
    ns.VendorFilters:RetryKnownScanForItem(itemID,1)
    flush()
    eq(merchantTooltipCalls,1,'the retry inspects the merchant tooltip once')
    eq(ns.VendorFilters:GetKnownItemState(itemID),true,'a later merchant tooltip retry detects the known marker')

    rules.knownStatus,rules.knownScanComplete=true,true
    v.active=false;MerchantFrame:Hide()
    event('NEW_RECIPE_LEARNED')
    eq(rules.knownScanComplete,nil,'learning events invalidate known cache even while the merchant is closed')

    v.active=oldActive
    MerchantFrame:SetShown(oldMerchantShown)
    GetMerchantNumItems,C_MerchantFrame.GetItemInfo,GetMerchantItemLink=oldCount,oldInfo,oldLink
    C_Item.GetItemInfoInstant,C_Item.GetItemInfo=oldInstant,oldGetItemInfo
    C_TooltipInfo.GetMerchantItem,C_TooltipInfo.GetHyperlink=oldMerchantTooltip,oldHyperlink
    ITEM_SPELL_KNOWN=oldKnownText
    v:CollectEntries(true);flush()
end)
test('vendor knowledge tracks unfiltered stock and survives character changes',function()
    local originalInfo, originalLink = C_MerchantFrame.GetItemInfo, GetMerchantItemLink
    local character, account = zTweaksCharDB, zTweaksDB
    local registry, updates = EventRegistry, 0
    EventRegistry = {TriggerEvent=function(_, name)
        eq(name, 'zTweaks.VendorList.Updated')
        updates = updates + 1
    end}
    local stock, cached = 3, false
    C_MerchantFrame.GetItemInfo = function(index)
        local info = originalInfo(index)
        if index == 1 then info.numAvailable = 0 end
        if index == 2 then info.name, info.numAvailable = 'Item 1', stock end
        if index == 3 then info.name = cached and 'Loaded item' or nil end
        if index == 4 then info.currencyID = 5 end
        if index == 6 then info.numAvailable = 0 end
        return info
    end
    GetMerchantItemLink = function(index)
        return ({'item:94001', 'item:94001', 'item:94002', 'currency:5', 'spell:94004', 'item:94006'})[index]
            or originalLink(index)
    end
    event('MERCHANT_CLOSED')
    local beforeOpen = updates
    event('MERCHANT_SHOW')
    eq(updates, beforeOpen + 1)
    local item = v:GetCurrentVendorItem(94001)
    eq(item.name, 'Item 1'); eq(item.inStock, true)
    eq(item.merchantIndex, 2); eq(item.entryCount, 2)
    item.inStock = false
    eq(v:GetCurrentVendorItem(94001).inStock, true)
    eq(v:GetCurrentVendorItem(94002).name, nil)
    eq(v:IsKnownVendorItem(94002), true)
    eq(v:IsKnownVendorItem(94004), false)
    eq(v:GetCurrentVendorItem(94006).inStock, false)
    eq(v:IsKnownVendorItem(94006), true, 'an item exclusively sold out is still learned')
    eq(zTweaksDB.knownVendorItems[94001], true)
    local originalClicks = #clicks
    v.searchBox:SetText('no match')
    ns:SetSetting('vendorList', 'favoritesOnly', true)
    local beforeSearch = updates
    local ok, reason = v:SearchForItem(94001)
    eq(ok, false); eq(reason, 'filtered')
    eq(v.searchBox:GetText(), 'Item 1')
    eq(v:GetCurrentVendorItem(94001).entryCount, 2)
    eq(updates, beforeSearch)
    ns:SetSetting('vendorList', 'favoritesOnly', false)
    eq(v:SearchForItem(94001), true); eq(#clicks, originalClicks)
    ok, reason = v:SearchForItem(94002)
    eq(ok, false); eq(reason, 'item-data-pending')

    cached = true
    event('GET_ITEM_INFO_RECEIVED', 94002, true); flush()
    eq(v:GetCurrentVendorItem(94002).name, 'Loaded item')
    eq(v:SearchForItem(94002), true)
    MerchantFrame.selectedTab = 2; MerchantFrame_Update(); flush()
    eq(v:IsMerchantListAvailable(), false)
    eq(v:GetCurrentVendorItem(94001).inStock, true)
    stock = 0
    event('MERCHANT_UPDATE'); flush()
    eq(v:GetCurrentVendorItem(94001).inStock, false)
    ns:SetEnabled('vendorList', false)
    eq(v:GetCurrentVendorItem(94001), nil)
    eq(v:IsKnownVendorItem(94001), true)
    MerchantFrame.selectedTab = 1
    ns:SetEnabled('vendorList', true); flush()
    eq(v:GetCurrentVendorItem(94001).inStock, false)
    event('MERCHANT_CLOSED')
    eq(v:GetCurrentVendorItem(94001), nil)

    zTweaksDB = {modules=account.modules, knownVendorItems={[94001]=account.knownVendorItems[94001]}}
    zTweaksCharDB = {useCharacterSettings=true, modules={vendorList=account.modules.vendorList}}
    eq(v:IsKnownVendorItem(94001), true, 'restored account knowledge is accessible on another character')
    eq(zTweaksCharDB.vendorFavorites, nil)
    zTweaksCharDB, zTweaksDB, EventRegistry = character, account, registry
    C_MerchantFrame.GetItemInfo, GetMerchantItemLink = originalInfo, originalLink
    event('MERCHANT_SHOW'); flush()
end)
test('vendor knowledge reads optional purchase price APIs on demand',function()
    local oldCP, oldAuctionator, registry = CraftProfit, Auctionator, EventRegistry
    local updates, listener = 0, nil
    EventRegistry = {TriggerEvent=function(_, name, reason)
        eq(name, 'zTweaks.VendorList.Updated')
        eq(reason, 'knowledge')
        updates = updates + 1
    end}
    local vendor = {seed={[94101]=10}}
    local learned = {[94102]=4}
    local providerReads = 0
    vendor.GetPrice = function(self, itemID)
        providerReads = providerReads + 1
        if itemID == 94104 then error('unavailable database') end
        return learned[itemID] or self.seed[itemID]
    end
    CraftProfit, Auctionator = nil, nil
    eq(v:IsKnownVendorItem(94101), false)
    CraftProfit = {Vendor=vendor, db={vendor=learned}, On=function(_, name, callback)
        eq(name, 'VENDOR_UPDATED')
        listener = callback
    end}
    event('ADDON_LOADED', 'CraftProfit'); flush()
    eq(updates, 1)
    eq(v:IsKnownVendorItem(1), true)
    eq(providerReads, 0, 'merchant knowledge takes priority over external prices')
    eq(v:IsKnownVendorItem(94101), true); eq(v:IsKnownVendorItem(94102), true)
    eq(v:IsKnownVendorItem(94104), false)
    listener(); listener(); flush()
    eq(updates, 2, 'external updates are coalesced')
    Auctionator = {API={v1={GetVendorPriceByItemID=function(caller, itemID)
        eq(caller, 'zTweaks')
        if itemID == 94103 then return 99 end
    end}}}
    event('ADDON_LOADED', 'Auctionator'); flush()
    eq(updates, 3)
    eq(v:IsKnownVendorItem(94103), true)
    eq(v:GetCurrentVendorItem(94103), nil)
    eq(v:IsKnownVendorItem(0), false); eq(v:IsKnownVendorItem(1.5), false)
    eq(zTweaksDB.knownVendorItems[94101], nil); eq(zTweaksDB.knownVendorItems[94103], nil)
    eq(vendor.seed[94101], 10); eq(learned[94102], 4)
    CraftProfit, Auctionator, EventRegistry = oldCP, oldAuctionator, registry
end)
test('vendor selected reagent priority follows the profession selection and preserves filters',function()
    local oldPage, oldKnown = ProfessionsFrame.CraftingPage, zTweaksDB.knownVendorItems
    local page = frame(nil,ProfessionsFrame)
    local form = frame(nil,page)
    ProfessionsFrame.CraftingPage, page.SchematicForm = page, form
    local recipeID
    function form:GetRecipeInfo() return recipeID and {recipeID=recipeID, learned=false} end
    function form:GetSlotsByReagentType() return {} end
    function form:Init(id, reagentID)
        recipeID=id
        self.recipeSchematic=id and {recipeID=id, outputItemID=3, reagentSlotSchematics={
            {required=true, reagents={{itemID=reagentID},{currencyID=1}}},
            {required=false, reagents={{itemID=12}}},
        }}
    end
    function page:SelectRecipe(id, reagentID) form:Init(id,reagentID) end
    ns:SetEnabled('crafting',false)
    event('TRADE_SKILL_SHOW');flush()
    local settings=ns:GetSettings('vendorList')
    eq(settings.prioritizeSelectedReagents,true)
    eq(v.visibleEntries[1].itemID,1)
    page:SelectRecipe(1,2);flush()
    zTweaksDB.knownVendorItems={}
    eq(v.count,count);eq(v.visibleEntries[1].itemID,2)
    eq(v.filterResetButton:IsShown(),false)
    eq(v:GetCurrentVendorItem(12).inStock,true)
    eq(v:SearchForItem(12),true)
    eq(v.visibleEntries[1].itemID,12)
    ns:SetSetting('vendorList','favoritesOnly',true)
    eq(v.count,0)
    eq(v:SearchForItem(12),false)
    eq(settings.favoritesOnly,true)
    eq(recipeID,1)
    v:ResetFilters()
    v.searchBox:SetText('')
    eq(settings.prioritizeSelectedReagents,true)
    page:SelectRecipe(2,3);flush()
    eq(v.count,count);eq(v.visibleEntries[1].itemID,3)
    page:SelectRecipe(3,9999);flush()
    eq(v.count,count);eq(v.visibleEntries[1].itemID,1)
    page:SelectRecipe(4,4);flush()
    eq(v.visibleEntries[1].itemID,4)
    form:Hide();flush()
    eq(v.visibleEntries[1].itemID,1);eq(v.count,count)
    eq(settings.prioritizeSelectedReagents,true)
    ns:SetSetting('vendorList','prioritizeSelectedReagents',false)
    local originalOrder=v.visibleEntries
    form:Show()
    page:SelectRecipe(2,3);flush()
    eq(v.visibleEntries,originalOrder,'changing recipes with sorting off keeps the vendor order')
    eq(v.rows[3].ItemTint:IsShown(),true)
    eq(v.rows[4].ItemTint:IsShown(),false)
    form:Hide();flush()
    eq(v.rows[3].ItemTint:IsShown(),false,'closing the profession clears the selected reagent tint')
    eq(v.visibleEntries,originalOrder)
    ns:SetSetting('vendorList','prioritizeSelectedReagents',true)
    crafting.recipeForm, crafting.recipePage = nil,nil
    ProfessionsFrame.CraftingPage, zTweaksDB.knownVendorItems = oldPage,oldKnown
    ns:SetEnabled('crafting',true)
end)
test('vendor tracked reagent priority uses cached direct reagents and tolerates missing data',function()
    local oldTracked, oldSchematic = C_TradeSkillUI.GetRecipesTracked,C_TradeSkillUI.GetRecipeSchematic
    local normal, recrafts, learnedOther, reads = {100,200},{100},false,0
    C_TradeSkillUI.GetRecipesTracked=function(isRecraft) return isRecraft and recrafts or normal end
    C_TradeSkillUI.GetRecipeSchematic=function(id,isRecraft)
        reads=reads+1
        if id==200 and not learnedOther then error('schematic unavailable') end
        if id==201 then return nil end
        return {recipeID=id, outputItemID=12, reagentSlotSchematics={
            {required=true,reagents={{itemID=1},{itemID=isRecraft and 4 or (id==100 and 2 or 3)}}},
        }}
    end
    ns:SetEnabled('crafting',false)
    event('TRACKED_RECIPE_UPDATE',100,true);flush()
    local trackedOption, priorityHeader
    local menu={CreateDivider=function() end}
    function menu:CreateTitle(label) if label=='Prioritize items' then priorityHeader=true end end
    function menu:CreateCheckbox(label,checked,toggle)
        if label=='Tracked recipe reagents first' then
            trackedOption={checked=checked,toggle=toggle,SetTooltip=function(self,callback) self.tooltip=callback end}
            return trackedOption
        end
    end
    function menu:CreateButton() return self end
    function menu:SetSelectionIgnored() end
    v.filterDropdown.menuGenerator(v.filterDropdown,menu)
    assert(priorityHeader and trackedOption)
    eq(trackedOption.checked(),true)
    local tooltip={SetText=function() end,AddLine=function(self,line) self.line=line end}
    trackedOption.tooltip(tooltip)
    assert(tooltip.line:find('unavailable',1,true))
    eq(v.count,count)
    eq(v.visibleEntries[3].itemID,4)
    trackedOption.toggle()
    eq(v.visibleEntries[3].itemID,3)
    trackedOption.toggle()
    eq(v.visibleEntries[3].itemID,4)
    local previousReads=reads
    v.searchBox:SetText('item 4')
    v.scroll.scripts.OnVerticalScroll(v.scroll,0)
    assert(v.count>1);eq(v.visibleEntries[1].itemID,4)
    eq(reads,previousReads)
    v.searchBox:SetText('')
    learnedOther=true
    event('TRADE_SKILL_LIST_UPDATE');flush()
    eq(v.count,count);eq(v.visibleEntries[3].itemID,3)
    eq(v.rows[4].ItemTint:IsShown(),true)
    eq(reads,previousReads+1,'only the unavailable schematic is retried')
    event('MERCHANT_CLOSED')
    learnedOther=false
    event('MERCHANT_SHOW');flush()
    eq(v.rows[4].ItemTint:IsShown(),true,'valid schematics remain usable across merchant visits')
    normal,recrafts={201},{}
    event('TRACKED_RECIPE_UPDATE',201,true);flush()
    eq(v.count,count);eq(v.visibleEntries[1].itemID,1)
    eq(v.rows[1].ItemTint:IsShown(),false)
    normal,recrafts={},{}
    event('TRACKED_RECIPE_UPDATE',200,false);flush()
    eq(v.count,count);eq(ns:GetSettings('vendorList').prioritizeTrackedReagents,true)
    trackedOption.toggle()
    local originalOrder=v.visibleEntries
    normal={100}
    event('TRACKED_RECIPE_UPDATE',100,true);flush()
    eq(v.visibleEntries,originalOrder,'tracking with sorting off keeps the vendor order')
    eq(v.rows[2].ItemTint:IsShown(),true)
    normal={}
    event('TRACKED_RECIPE_UPDATE',100,false);flush()
    eq(v.rows[2].ItemTint:IsShown(),false)
    eq(v.visibleEntries,originalOrder)
    trackedOption.toggle()
    C_TradeSkillUI.GetRecipesTracked,C_TradeSkillUI.GetRecipeSchematic=oldTracked,oldSchematic
    ns:SetEnabled('crafting',true)
end)
test('vendor priorities are stable across each preference combination and pooled rows',function()
    local oldCount, originalLink = count, GetMerchantItemLink
    local oldFavorites = zTweaksCharDB.vendorFavorites
    local oldTracked, oldSelected = v.trackedRecipeReagents, v.selectedRecipeReagents
    local settings = ns:GetSettings('vendorList')
    local keys = {'prioritizeFavorites','prioritizeTrackedReagents','prioritizeSelectedReagents'}
    local previous = {}
    for _, key in ipairs(keys) do
        previous[key] = settings[key]
        eq(settings[key],true,'priorities default to enabled')
    end
    count=8
    GetMerchantItemLink=function(i) return i==8 and 'item:4' or originalLink(i) end
    zTweaksCharDB.vendorFavorites={[4]=true,[6]=true}
    v:Refresh(true)
    v.trackedRecipeReagents={[2]=true,[4]=true,[7]=true}
    v.selectedRecipeReagents={[3]=true,[4]=true,[5]=true,[7]=true}
    local inventory=v.entries
    local function expectOrder(expected)
        eq(v.count,#expected)
        for i,index in ipairs(expected) do
            eq(v.visibleEntries[i].index,index)
            eq(v.entries[i],inventory[i])
            eq(v.entries[i].index,i,'source inventory order remains unchanged')
        end
    end
    local expectedOrders={
        {1,2,3,4,5,6,7,8}, {3,4,5,7,8,1,2,6},
        {2,4,7,8,1,3,5,6}, {3,4,5,7,8,2,1,6},
        {4,6,8,1,2,3,5,7}, {3,4,5,7,8,6,1,2},
        {2,4,7,8,6,1,3,5}, {3,4,5,7,8,2,6,1},
    }
    for mask=0,7 do
        for i,key in ipairs(keys) do ns:SetSetting('vendorList',key,math.floor(mask/2^(#keys-i))%2==1) end
        expectOrder(expectedOrders[mask+1])
        for i,entry in ipairs(v.visibleEntries) do
            local matched=v.trackedRecipeReagents[entry.itemID] or v.selectedRecipeReagents[entry.itemID]
            local expected=matched and 0.267 or (zTweaksCharDB.vendorFavorites[entry.itemID] and 0.84)
            eq(v.rows[i].ItemTint:IsShown(),expected~=nil)
            if expected then eq(v.rows[i].ItemTint.gradient[3].r,expected) end
        end
        eq(v.filterResetButton:IsShown(),false)
    end
    local visible=v.visibleEntries
    event('PLAYER_MONEY');flush()
    eq(v.visibleEntries,visible,'money updates reuse the priority order')
    eq(v.rows[2].ItemTint.gradient[3].r,0.267,'a favorite uses the selected reagent tint')
    eq(v.rows[2].ItemTint.gradient[3].a,0.20)
    eq(v.rows[2].FavoriteStar.Icon:GetAtlas(),'tradeskills-star')
    eq(v.rows[7].ItemTint.gradient[3].r,0.84)
    eq(v.rows[8].ItemTint:IsShown(),false)
    local purchases=#clicks
    v.rows[2].FavoriteStar.scripts.OnClick(v.rows[2].FavoriteStar,'LeftButton')
    expectOrder(expectedOrders[8])
    eq(#clicks,purchases,'star click cannot purchase the row that moves underneath it')
    eq(v.rows[2].ItemTint.gradient[3].r,0.267,'unfavoriting does not change the reagent tint')
    v.rows[2].BuyArea.scripts.OnClick(v.rows[2].BuyArea,'RightButton')
    eq(clicks[#clicks][1],4,'a prioritized row still purchases by native merchant slot')
    v.rows[2].FavoriteStar.scripts.OnClick(v.rows[2].FavoriteStar,'LeftButton')
    expectOrder(expectedOrders[8])
    ns:SetSetting('vendorList','prioritizeFavorites',false)
    expectOrder(expectedOrders[4])
    eq(v.rows[2].ItemTint.gradient[3].r,0.267,'a favorited reagent keeps its reagent tint with Favorites first off')
    ns:SetSetting('vendorList','prioritizeSelectedReagents',false)
    eq(v.rows[2].ItemTint.gradient[3].r,0.267,'a favorited tracked reagent still uses its reagent tint')
    ns:SetSetting('vendorList','prioritizeTrackedReagents',false)
    eq(v.rows[4].ItemTint.gradient[3].r,0.267,'a favorited reagent keeps its tint with both recipe priorities off')
    ns:SetSetting('vendorList','prioritizeTrackedReagents',true)
    ns:SetSetting('vendorList','prioritizeSelectedReagents',true)
    local originalHeight=v.scroll:GetHeight()
    v.scroll:SetHeight(v.rowPitch)
    v.scroll.scripts.OnVerticalScroll(v.scroll,6*v.rowPitch)
    eq(v.rows[1].ItemButton:GetID(),1);eq(v.rows[1].ItemTint:IsShown(),false)
    eq(v.rows[2].ItemButton:GetID(),6);eq(v.rows[2].ItemTint.gradient[3].r,0.84)
    v.scroll:SetHeight(originalHeight)

    MerchantFrame.selectedTab=2;MerchantFrame_Update();flush()
    eq(v.count,buyback);eq(v.rows[1].ItemTint:IsShown(),false)
    eq(v.rows[1].ItemButton:GetID(),1)
    v:ResetFilters()
    eq(settings.prioritizeFavorites,false);eq(settings.prioritizeSelectedReagents,true)
    MerchantFrame.selectedTab=1
    count,GetMerchantItemLink=oldCount,originalLink
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.trackedRecipeReagents,v.selectedRecipeReagents=oldTracked,oldSelected
    for _,key in ipairs(keys) do settings[key]=previous[key] end
    v:Refresh(true)
end)
test('vendor reorder animation coordinates simultaneous and mixed-direction priority changes',function()
    local settings=ns:GetSettings('vendorList')
    eq(vendorReorderDefault,'fast','reordering animation should default to Fast')
    local reorderDropdown=assert(zTweaksVendorReorderAnimation,'reordering preset should be available in /zt')
    eq(reorderDropdown.text,'Fast')
    eq(zTweaksVendorReorderAnimationLabel.text,'List animations')
    local radioEntries={}
    reorderDropdown.menuGenerator(reorderDropdown,{CreateRadio=function(_,label,isSelected,select,key)
        radioEntries[#radioEntries+1]={label=label,isSelected=isSelected,select=select,key=key}
    end})
    eq(#radioEntries,4,'preset menu offers Off, Fast, Medium and Slow')
    radioEntries[4].select()
    eq(settings.reorderAnimation,'slow');eq(reorderDropdown.text,'Slow')
    radioEntries[2].select()
    eq(settings.reorderAnimation,'fast');eq(reorderDropdown.text,'Fast')
    local oldCount=count
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents
    local oldPriorities={settings.prioritizeFavorites,settings.prioritizeTrackedReagents,settings.prioritizeSelectedReagents}
    local oldScrollHeight=v.scroll:GetHeight()
    local oldRowHeight,oldScrollWidth=v.rowHeight,v.scroll:GetWidth()
    count=8
    zTweaksCharDB.vendorFavorites={}
    settings.prioritizeFavorites=false
    settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=true
    settings.reorderAnimation='fast'
    v.selectedRecipeReagents={}
    v.trackedRecipeReagents={}
    v:Refresh(true);flush()
    local initial={}
    for i,entry in ipairs(v.visibleEntries) do initial[i]=entry.key;eq(entry.index,i) end

    v.selectedRecipeReagents={[4]=true,[6]=true}
    v:ApplyFilters(false,true)
    local transition=assert(v.transition,'priority change should start one coordinated transition')
    local expected={4,6,1,2,3,5,7,8}
    for i,itemIndex in ipairs(expected) do eq(v.visibleEntries[i].index,itemIndex) end
    eq(v.rows[1].reorderRole,'arrival')
    near(v.rows[1].ztReorderTranslation.duration,.185,'arrival lasts through the remaining preset timeline')
    near(v.rows[1].ztReorderTranslation.startDelay,.065,'arrival overlaps departure by half its duration')
    near(v.rows[1].ztReorderTranslation.offsetY,7.2,'promoted item enters from below')
    eq(v.rows[2].reorderRole,'arrival')
    eq(v.rows[3].reorderRole,'displaced')
    near(v.rows[3].ztReorderTranslation.duration,.235,'displaced rows settle before the full transition ends')
    near(v.rows[3].ztReorderTranslation.offsetY,-48,'ordinary rows move by their actual two-row displacement')
    eq(v.rows[7].reorderRole,nil,'unchanged entries stay stationary')
    eq(v.rows[7]:IsMouseEnabled(),true,'stationary rows remain interactive')
    eq(v.rows[1]:IsMouseEnabled(),false,'moving destination controls are suspended')
    eq(#transition.proxies,2,'each visible promoted reagent gets an old-position visual')
    for _,proxy in ipairs(transition.proxies) do
        eq(proxy:IsMouseEnabled(),false,'departing visuals never accept input')
        eq(proxy.ztReorderAlpha.toAlpha,0)
        near(proxy.ztReorderTranslation.duration,.13)
        eq(proxy.BuyArea:GetScript('OnClick'),nil,'proxy buy areas have no click behavior')
        eq(proxy.BuyArea:GetScript('OnDragStart'),nil,'proxy buy areas have no drag behavior')
        eq(proxy.Quantity:GetScript('OnClick'),nil,'proxy quantity buttons have no click behavior')
        eq(proxy.Quantity:GetScript('OnEnter'),nil,'proxy quantity buttons have no tooltip behavior')
        eq(proxy.FavoriteStar:GetScript('OnClick'),nil,'proxy stars have no favorite behavior')
        eq(proxy.FavoriteStar:GetScript('OnEnter'),nil,'proxy stars have no tooltip behavior')
        eq(proxy.ItemButton:GetScript('OnClick'),nil,'proxy item buttons do not wrap native purchasing')
    end

    local firstTransitionGroups=transition.groups
    for _,group in ipairs(firstTransitionGroups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil,'all parts finish as one transition')
    for slot=1,8 do eq(v.rows[slot]:GetAlpha(),1);eq(v.rows[slot]:IsMouseEnabled(),true) end
    for _,proxy in ipairs(transition.proxies) do eq(proxy:IsShown(),false) end

    -- Proxies stay in the shared row pool and must follow later layout changes.
    local originalStyleRow=v.StyleRow
    local unchangedLayoutStyleCalls=0
    v.StyleRow=function(self,row)
        unchangedLayoutStyleCalls=unchangedLayoutStyleCalls+1
        return originalStyleRow(self,row)
    end
    v:GetReorderProxy()
    eq(unchangedLayoutStyleCalls,0,'reusing a proxy with the same layout avoids restyling')
    v.StyleRow=originalStyleRow
    v:SetRowHeight(32)
    for _,proxy in ipairs(v.reorderProxies) do
        local displayedIconSize=v.iconSize-2
        eq(proxy:GetHeight(),32,'row-height changes restyle pooled proxies')
        eq(proxy.ItemButton:GetWidth(),displayedIconSize,'pooled proxy button width follows the inset icon size')
        eq(proxy.ItemButton:GetHeight(),displayedIconSize,'pooled proxy button height follows the inset icon size')
        eq(proxy.ItemButton.scale or 1,1,'pooled proxy buttons avoid independent scaling')
        eq(proxy.ItemButton.maskTextureCreateCount,0,'pooled proxies do not create an extra icon mask')
        eq(#proxy.ItemButton.icon.masks,1,'pooled proxies retain only the inherited icon mask')
        near(proxy.ItemButton.IconQuestTexture:GetWidth(),displayedIconSize,'pooled proxy quest overlay follows the icon size')
        eq(proxy.ItemButton.Mask.allPoints,proxy.ItemButton.icon,'the inherited mask tracks proxy icon geometry')
    end
    v.scroll:SetWidth(oldScrollWidth+60)
    local reusedProxy=v:GetReorderProxy()
    eq(reusedProxy:GetWidth(),oldScrollWidth+60,'acquiring a proxy refreshes its current row width')
    v.scroll:SetWidth(oldScrollWidth)
    v:GetReorderProxy()
    v:SetRowHeight(oldRowHeight)

    v.selectedRecipeReagents={[2]=true}
    v:ApplyFilters(false,true)
    transition=assert(v.transition,'switching recipes should animate the new complete order')
    local mixedExpected={2,1,3,4,5,6,7,8}
    for i,itemIndex in ipairs(mixedExpected) do eq(v.visibleEntries[i].index,itemIndex) end
    near(v.rows[1].ztReorderTranslation.offsetY,7.2,'newly promoted reagent moves upward')
    near(v.rows[3].ztReorderTranslation.offsetY,48,'displaced rows move upward by their actual distance')
    near(v.rows[4].ztReorderTranslation.offsetY,-7.2,'reagent losing priority moves downward')
    near(v.rows[6].ztReorderTranslation.offsetY,-7.2,'another demoted reagent moves downward independently')
    transition.groups=transition.groups or {}
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil)

    settings.prioritizeFavorites=false
    settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=false
    v.selectedRecipeReagents={}
    v:ApplyFilters(false)
    local unchangedVisible=v.visibleEntries
    v.selectedRecipeReagents={[8]=true}
    v:RefreshItemHighlights(true)
    transition=assert(v.transition,'recipe highlights animate even when recipe sorting is disabled')
    eq(v.visibleEntries,unchangedVisible,'highlight-only updates preserve the visible-entry array and order')
    eq(v.rows[8].ztTintGroup:IsPlaying(),true)
    eq(v.rows[8].ztTintNewAlpha.fromAlpha,0)
    eq(v.rows[8].ztTintNewAlpha.toAlpha,ns:GetSettings('vendorList').reagentHighlightOpacity)
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil)

    settings.prioritizeSelectedReagents=true
    v.selectedRecipeReagents={[2]=true}
    v:ApplyFilters(false,true)
    transition=assert(v.transition,'priority movement starts before an ordinary refresh')
    v:Refresh(false,true)
    eq(v.transition,nil,'an ordinary inventory refresh cancels the active coordinated transition')
    for slot=1,8 do
        eq(v.rows[slot]:GetAlpha(),1)
        eq(v.rows[slot]:IsMouseEnabled(),true)
    end
    for _,proxy in ipairs(transition.proxies) do eq(proxy:IsShown(),false) end

    local captureRenderedState=v.CaptureRenderedState
    local disabledSnapshotCalls=0
    v.CaptureRenderedState=function(self,...)
        disabledSnapshotCalls=disabledSnapshotCalls+1
        return captureRenderedState(self,...)
    end
    ns:SetSetting('vendorList','reorderAnimation','off')
    eq(v.priorityByKey,nil,'switching Off releases the retained priority snapshot immediately')
    v.selectedRecipeReagents={[3]=true}
    v:ApplyFilters(false,true)
    v:RefreshItemHighlights(true)
    eq(disabledSnapshotCalls,0,'Off does not invoke reorder snapshot capture during highlight refresh')
    eq(v.transition,nil,'Off bypasses transition setup')
    eq(v.renderedState,nil,'Off skips persistent reorder snapshots')
    eq(v.builtRenderedState,nil,'Off skips building the reorder snapshot')
    eq(v.priorityByKey,nil,'Off releases the priority snapshot')
    for slot=1,8 do eq(v.rows[slot]:GetAlpha(),1) end
    ns:SetSetting('vendorList','reorderAnimation','fast')
    v.CaptureRenderedState=captureRenderedState
    assert(v.renderedState,'enabling animation captures a fresh baseline without animating')

    -- Keep the viewport to two rows and move an item from outside it to a
    -- position that also remains outside it. Only the rows whose visible
    -- positions change should receive animation resources or proxies.
    settings.reorderAnimation='fast'
    count=oldCount
    v:Refresh(true)
    v.scroll:SetHeight(v.rowPitch)
    v.scroll.scripts.OnVerticalScroll(v.scroll,199*v.rowPitch)
    local visibleVisuals=0
    for _ in pairs(v.renderedState.visuals) do visibleVisuals=visibleVisuals+1 end
    eq(visibleVisuals,2,'snapshot visuals are limited to the viewport rows')
    v.selectedRecipeReagents={[300]=true}
    v:ApplyFilters(false,true)
    transition=assert(v.transition,'visible displaced rows animate while the changed item stays offscreen')
    eq(v.rows[1].reorderRole,'displaced')
    eq(v.rows[2].reorderRole,'displaced')
    eq(#transition.proxies,1,'only the visible row leaving the viewport gets a proxy')
    for _,proxy in ipairs(transition.proxies) do
        assert(proxy.boundEntry.itemID~=300,'the fully offscreen priority item gets no visual proxy')
    end
    local viewportProxy=transition.proxies[1]
    eq(viewportProxy.reorderRole,'displaced')
    viewportProxy.ztReorderGroup:Finish()
    eq(viewportProxy:IsShown(),false,'a displaced proxy leaving the viewport hides when its motion ends')
    eq(v.transition,transition,'the other visible rows keep the coordinated transition active')
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil)

    count=oldCount
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    settings.prioritizeFavorites,settings.prioritizeTrackedReagents,settings.prioritizeSelectedReagents=
        oldPriorities[1],oldPriorities[2],oldPriorities[3]
    ns:SetSetting('vendorList','reorderAnimation','off')
    v.scroll:SetHeight(oldScrollHeight)
    v.scroll.scripts.OnVerticalScroll(v.scroll,0)
    v:Refresh(true);flush()
end)
test('vendor displaced rows start at their prior anchor and translate directly to the destination',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount,oldTab=count,MerchantFrame.selectedTab
    local oldHeight,oldScroll=v.scroll:GetHeight(),v.scroll:GetVerticalScroll()
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents
    local oldAnimation=settings.reorderAnimation
    local oldPriorities={settings.prioritizeFavorites,settings.prioritizeTrackedReagents,
        settings.prioritizeSelectedReagents}

    count=8;MerchantFrame.selectedTab=1
    settings.hideUnusable=false;settings.hideSoldOut=false;settings.favoritesOnly=false
    settings.filterProfessions=false;settings.filterClasses=false;settings.slots=nil
    settings.prioritizeFavorites=false;settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=true;settings.reorderAnimation='fast'
    v.selectedRecipeReagents={};v.trackedRecipeReagents={}
    v:Refresh(true);flush()
    local pitch=v.rowPitch
    v.scroll:SetHeight(8*pitch)
    v.scroll.scripts.OnVerticalScroll(v.scroll,0)

    local function FindRow(itemIndex)
        for _,row in ipairs(v.rows) do
            if row.boundEntry and row.boundEntry.index==itemIndex then return row end
        end
    end
    local function CheckTrajectory(itemIndex,oldIndex,newIndex)
        local row=assert(FindRow(itemIndex),'the displaced item should have a rendered row')
        local startY=select(5,row:GetPoint(1))
        local destinationY=-(newIndex-1)*pitch
        local expectedStartY=-(oldIndex-1)*pitch
        near(startY,expectedStartY,'displaced row begins at its previous anchor')
        near(row.ztReorderTranslation.offsetY,destinationY-expectedStartY,
            'native translation bridges the old and final anchors exactly once')
        local quarterY=startY+row.ztReorderTranslation.offsetY*.25
        local threeQuarterY=startY+row.ztReorderTranslation.offsetY*.75
        local lower,upper=math.min(expectedStartY,destinationY),math.max(expectedStartY,destinationY)
        assert(quarterY>=lower and quarterY<=upper and threeQuarterY>=lower and threeQuarterY<=upper,
            'intermediate translated positions stay between the old and final anchors')
        if destinationY<expectedStartY then assert(threeQuarterY<quarterY,'downward movement is monotonic')
        elseif destinationY>expectedStartY then assert(threeQuarterY>quarterY,'upward movement is monotonic') end
        row.ztReorderGroup:Finish()
        near(select(5,row:GetPoint(1)),destinationY,'individual completion leaves the row at its destination')
    end

    v.selectedRecipeReagents={[4]=true}
    v:ApplyFilters(false,true)
    assert(v.transition,'promoting a recipe reagent creates a coordinated movement')
    CheckTrajectory(1,1,2)
    local transition=v.transition
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil)

    v.selectedRecipeReagents={}
    v:ApplyFilters(false,true)
    assert(v.transition,'demoting the recipe reagent repositions the surrounding rows')
    CheckTrajectory(1,2,1)
    transition=v.transition
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil)

    settings.reorderAnimation=oldAnimation
    settings.prioritizeFavorites=oldPriorities[1];settings.prioritizeTrackedReagents=oldPriorities[2]
    settings.prioritizeSelectedReagents=oldPriorities[3]
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    count=oldCount;MerchantFrame.selectedTab=oldTab;v.scroll:SetHeight(oldHeight)
    v.scroll.scripts.OnVerticalScroll(v.scroll,oldScroll)
    v:Refresh(true);flush()
end)
test('vendor reorder animation style follows actual movement distance',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount,oldTab=count,MerchantFrame.selectedTab
    local oldHeight,oldScroll=v.scroll:GetHeight(),v.scroll:GetVerticalScroll()
    local oldRowHeight=v.rowHeight
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents
    local oldOptions={settings.hideUnusable,settings.hideSoldOut,settings.favoritesOnly,
        settings.filterProfessions,settings.filterClasses,settings.prioritizeFavorites,
        settings.prioritizeTrackedReagents,settings.prioritizeSelectedReagents,settings.reorderAnimation}

    count=8;MerchantFrame.selectedTab=1;zTweaksCharDB.vendorFavorites={}
    settings.hideUnusable=false;settings.hideSoldOut=false;settings.favoritesOnly=false
    settings.filterProfessions=false;settings.filterClasses=false;settings.slots=nil
    settings.prioritizeFavorites=false;settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=true;settings.reorderAnimation='fast'
    v.selectedRecipeReagents={};v.trackedRecipeReagents={}
    v:SetRowHeight(32)
    v:Refresh(true);flush()
    local pitch=v.rowPitch
    v.scroll:SetHeight(10*pitch);v.scroll.scripts.OnVerticalScroll(v.scroll,0)

    local function FindRow(itemIndex)
        for _,row in ipairs(v.rows) do
            if row.boundEntry and row.boundEntry.index==itemIndex then return row end
        end
    end
    local function FinishTransition()
        local transition=v.transition
        if transition then
            for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
        end
        eq(v.transition,nil,'coordinated animation should settle before the next case')
    end
    local function Select(index)
        v.selectedRecipeReagents=index and {[index]=true} or {}
        v:ApplyFilters(false,true)
    end

    Select(2)
    local transition=assert(v.transition,'a one-row priority move should animate')
    local row=assert(FindRow(2))
    eq(row.reorderRole,'displaced','a one-row priority move uses continuous translation')
    near(row.ztReorderTranslation.offsetY,pitch,'continuous movement covers the actual one-row distance')
    FinishTransition()

    Select(nil);FinishTransition()
    Select(3)
    row=assert(FindRow(3))
    eq(row.reorderRole,'displaced','a two-row priority move uses continuous translation')
    near(row.ztReorderTranslation.offsetY,2*pitch)
    FinishTransition()

    Select(nil);FinishTransition()
    Select(4)
    transition=assert(v.transition)
    row=assert(FindRow(4))
    eq(row.reorderRole,'arrival','a three-row upward move uses the shortcut animation')
    assert(row.ztReorderTranslation.offsetY>0,'upward shortcut movement enters from below')
    local departures=0
    for _,proxy in ipairs(transition.proxies) do
        if proxy.reorderRole=='departure' then departures=departures+1 end
    end
    eq(departures,1,'only the long-distance item receives shortcut departure artwork')
    FinishTransition()

    Select(nil)
    transition=assert(v.transition)
    row=assert(FindRow(4))
    eq(row.reorderRole,'arrival','a three-row downward move also uses the shortcut animation')
    assert(row.ztReorderTranslation.offsetY<0,'downward shortcut movement enters from above')
    FinishTransition()

    settings.prioritizeSelectedReagents=false;settings.prioritizeFavorites=true
    v.selectedRecipeReagents={};v:ApplyFilters(false)
    v:ToggleFavorite(2)
    transition=assert(v.transition,'favoriting an item uses the shared distance classifier')
    row=assert(FindRow(2))
    eq(row.reorderRole,'displaced','a one-row favorite promotion uses continuous translation')
    near(row.ztReorderTranslation.offsetY,pitch)
    FinishTransition()

    settings.prioritizeFavorites=false
    zTweaksCharDB.vendorFavorites={[2]=true,[3]=true,[8]=true}
    settings.favoritesOnly=false;v:ApplyFilters(false)
    ns:SetSetting('vendorList','favoritesOnly',true)
    transition=assert(v.transition,'filtering surviving rows uses distance-based movement')
    eq(v.visibleEntries[1].index,2);eq(v.visibleEntries[2].index,3);eq(v.visibleEntries[3].index,8)
    eq(FindRow(3).reorderRole,'displaced','a one-row filtered survivor uses continuous translation')
    near(FindRow(3).ztReorderTranslation.offsetY,pitch)
    row=assert(FindRow(8))
    eq(row.reorderRole,'arrival','a five-row filtered survivor uses the shortcut animation')
    assert(row.ztReorderTranslation.offsetY>0,'filtered shortcut uses the upward direction')
    local filterDepartures=0
    for _,proxy in ipairs(transition.proxies) do
        if proxy.reorderRole=='filterDeparture' then filterDepartures=filterDepartures+1 end
    end
    eq(filterDepartures,5,'true filter removals retain their quick membership departure animation')
    FinishTransition()

    settings.favoritesOnly=false;v:ApplyFilters(false)
    zTweaksCharDB.vendorFavorites={[5]=true,[8]=true};v:ApplyFilters(false)
    v.scroll:SetHeight(2*pitch);v.scroll.scripts.OnVerticalScroll(v.scroll,6*pitch)
    ns:SetSetting('vendorList','favoritesOnly',true)
    transition=assert(v.transition,'removing an off-anchor row can animate while preserving a survivor')
    row=assert(FindRow(8))
    eq(row.reorderRole,nil,'a six-index filtered survivor with zero viewport movement stays stationary')
    eq(row.transientTranslationOffset,nil,'stationary survivors receive no hidden translation')
    local preservedDeparture=false
    for _,proxy in ipairs(transition.proxies) do
        if proxy.reorderRole=='filterDeparture' then preservedDeparture=true end
    end
    assert(preservedDeparture,'the genuinely removed visible row keeps its membership departure')
    FinishTransition()

    settings.hideUnusable=oldOptions[1];settings.hideSoldOut=oldOptions[2]
    settings.favoritesOnly=oldOptions[3];settings.filterProfessions=oldOptions[4]
    settings.filterClasses=oldOptions[5];settings.prioritizeFavorites=oldOptions[6]
    settings.prioritizeTrackedReagents=oldOptions[7];settings.prioritizeSelectedReagents=oldOptions[8]
    settings.reorderAnimation=oldOptions[9]
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    count=oldCount;MerchantFrame.selectedTab=oldTab;v:SetRowHeight(oldRowHeight);v.scroll:SetHeight(oldHeight)
    v.scroll.scripts.OnVerticalScroll(v.scroll,oldScroll)
    v:Refresh(true);flush()
end)
test('vendor list animates filter removals and insertions with the shared transition engine',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount,oldTab=count,MerchantFrame.selectedTab
    local oldHeight,oldScroll=v.scroll:GetHeight(),v.scroll:GetVerticalScroll()
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldFilters={settings.hideUnusable,settings.hideSoldOut,settings.favoritesOnly,
        settings.filterProfessions,settings.filterClasses}
    local oldSlots={}
    for key,value in pairs(settings.slots or {}) do oldSlots[key]=value end
    local oldPriority={settings.prioritizeFavorites,settings.prioritizeTrackedReagents,
        settings.prioritizeSelectedReagents}
    local oldAnimation=settings.reorderAnimation
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents

    count=8;MerchantFrame.selectedTab=1;zTweaksCharDB.vendorFavorites={}
    settings.hideUnusable=false;settings.hideSoldOut=false;settings.favoritesOnly=false
    settings.filterProfessions=false;settings.filterClasses=false;settings.slots=nil
    settings.prioritizeFavorites=true;settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=false;settings.reorderAnimation='fast'
    v.selectedRecipeReagents={};v.trackedRecipeReagents={}
    v:Refresh(true);flush()
    v.scroll:SetHeight(2*v.rowPitch)
    v.scroll.scripts.OnVerticalScroll(v.scroll,0)
    for _,entry in ipairs(v.entries) do entry.info.isUsable=true end
    v.entries[2].info.isUsable=false

    ns:SetSetting('vendorList','hideUnusable',true)
    eq(v.count,7,'the ordinary usability filter removes the excluded item')
    local transition=assert(v.transition,'filter membership changes use the existing transition engine')
    local departure
    for _,proxy in ipairs(transition.proxies) do
        if proxy.boundEntry and proxy.boundEntry.index==2 then departure=proxy end
    end
    assert(departure,'a visible filtered item receives a departing visual proxy')
    eq(departure.reorderRole,'filterDeparture')
    near(departure.ztReorderTranslation.duration,.1,'Fast filter departures use 100 ms')
    near(departure.ztReorderTranslation.offsetY,6,'filter travel is 25% of a 24 px row')
    eq(departure.ztReorderTranslation.startDelay,0)
    eq(departure.ztReorderAlpha.toAlpha,0)
    eq(v.rows[2].ItemButton:GetID(),3,'the surviving row is bound at its final list position')
    eq(v.rows[2].reorderRole,'displaced')
    near(v.rows[2].ztReorderTranslation.duration,.25,'Fast displaced rows retain their 250 ms filtering duration')
    eq(v.rows[2].ztReorderTranslation.startDelay,0,'filter movements start together')
    eq(v.rows[1].reorderRole,nil,'unaffected rows stay stationary')
    eq(v.rows[2]:IsMouseEnabled(),false,'rows stay locked while another animated row could overlap')

    departure.ztReorderGroup:Finish()
    eq(departure:IsShown(),false,'a removed proxy is hidden as soon as its own departure ends')
    eq(v.transition,transition,'other row movement remains coordinated')
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil)

    ns:SetSetting('vendorList','hideUnusable',false)
    eq(v.count,8,'disabling the filter restores the item')
    transition=assert(v.transition,'restored membership uses the same transition engine')
    local arriving
    for _,row in ipairs(v.rows) do
        if row.boundEntry and row.boundEntry.index==2 then arriving=row;break end
    end
    assert(arriving,'the restored row is present in the new viewport')
    eq(arriving.reorderRole,'filterArrival')
    near(arriving.ztReorderTranslation.duration,.1)
    near(arriving.ztReorderTranslation.offsetY,6)
    eq(arriving.ztReorderTranslation.startDelay,0)
    eq(arriving.ztReorderAlpha.fromAlpha,0)
    eq(arriving.ztReorderAlpha.toAlpha,1)
    eq(arriving:IsMouseEnabled(),false,'an arriving row remains non-interactive until the coordinated transition settles')
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end

    settings.hideUnusable=oldFilters[1];settings.hideSoldOut=oldFilters[2]
    settings.favoritesOnly=oldFilters[3];settings.filterProfessions=oldFilters[4]
    settings.filterClasses=oldFilters[5];settings.slots=oldSlots
    settings.prioritizeFavorites=oldPriority[1];settings.prioritizeTrackedReagents=oldPriority[2]
    settings.prioritizeSelectedReagents=oldPriority[3];settings.reorderAnimation=oldAnimation
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    count=oldCount;MerchantFrame.selectedTab=oldTab;v.scroll:SetHeight(oldHeight)
    v.scroll.scripts.OnVerticalScroll(v.scroll,oldScroll)
    v:Refresh(true);flush()
end)
test('vendor filter transitions coordinate multiple membership changes with priority movement',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount,oldTab=count,MerchantFrame.selectedTab
    local oldHeight,oldScroll=v.scroll:GetHeight(),v.scroll:GetVerticalScroll()
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldFilters={settings.hideUnusable,settings.hideSoldOut,settings.favoritesOnly,
        settings.filterProfessions,settings.filterClasses}
    local oldSlots={}
    for key,value in pairs(settings.slots or {}) do oldSlots[key]=value end
    local oldPriorities={settings.prioritizeFavorites,settings.prioritizeTrackedReagents,
        settings.prioritizeSelectedReagents}
    local oldAnimation=settings.reorderAnimation
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents

    count=8;MerchantFrame.selectedTab=1;zTweaksCharDB.vendorFavorites={[2]=true,[4]=true,[6]=true}
    settings.hideUnusable=false;settings.hideSoldOut=false;settings.favoritesOnly=false
    settings.filterProfessions=false;settings.filterClasses=false;settings.slots=nil
    settings.prioritizeFavorites=false;settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=true;settings.reorderAnimation='fast'
    v.selectedRecipeReagents={};v.trackedRecipeReagents={}
    v:Refresh(true);flush();v.scroll:SetHeight(10*v.rowPitch)
    v.scroll.scripts.OnVerticalScroll(v.scroll,0)
    v.selectedRecipeReagents={[6]=true}

    ns:SetSetting('vendorList','favoritesOnly',true)
    eq(v.count,3,'the filter keeps all three favorites')
    eq(v.visibleEntries[1].index,6,'the selected recipe reagent keeps its sorting priority')
    local transition=assert(v.transition,'membership and priority changes share one coordinated transition')
    local removed,priorityDepartures=0,0
    for _,proxy in ipairs(transition.proxies) do
        if proxy.reorderRole=='filterDeparture' then removed=removed+1 end
        if proxy.reorderRole=='departure' then priorityDepartures=priorityDepartures+1 end
    end
    eq(removed,5,'all five excluded visible rows receive short departure visuals')
    eq(priorityDepartures,1,'the promoted recipe reagent keeps its priority departure crossfade')
    eq(v.rows[1].boundEntry.index,6)
    eq(v.rows[1].reorderRole,'arrival','the promoted reagent retains the existing arrival treatment')
    for _,proxy in ipairs(transition.proxies) do
        if proxy.reorderRole=='filterDeparture' then
            eq(proxy.ztReorderTranslation.startDelay,0,'membership exits begin with the coordinated motion')
        end
    end
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end

    ns:SetSetting('vendorList','favoritesOnly',false)
    eq(v.count,8)
    transition=assert(v.transition,'restoring several rows also uses one coordinated transition')
    local arrivals=0
    for _,row in ipairs(v.rows) do
        if row.reorderRole=='filterArrival' then arrivals=arrivals+1 end
    end
    eq(arrivals,5,'all restored visible rows receive short arrival visuals')
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end

    settings.hideUnusable=oldFilters[1];settings.hideSoldOut=oldFilters[2]
    settings.favoritesOnly=oldFilters[3];settings.filterProfessions=oldFilters[4]
    settings.filterClasses=oldFilters[5];settings.slots=oldSlots
    settings.prioritizeFavorites=oldPriorities[1];settings.prioritizeTrackedReagents=oldPriorities[2]
    settings.prioritizeSelectedReagents=oldPriorities[3];settings.reorderAnimation=oldAnimation
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    count=oldCount;MerchantFrame.selectedTab=oldTab;v.scroll:SetHeight(oldHeight)
    v.scroll.scripts.OnVerticalScroll(v.scroll,oldScroll)
    v:Refresh(true);flush()
end)
test('vendor filter changes preserve surviving viewport anchors and clamp empty results',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount,oldTab=count,MerchantFrame.selectedTab
    local oldHeight,oldScroll=v.scroll:GetHeight(),v.scroll:GetVerticalScroll()
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldFilters={settings.hideUnusable,settings.hideSoldOut,settings.favoritesOnly,
        settings.filterProfessions,settings.filterClasses}
    local oldPriority={settings.prioritizeFavorites,settings.prioritizeTrackedReagents,
        settings.prioritizeSelectedReagents}
    local oldAnimation=settings.reorderAnimation
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents

    count=8;MerchantFrame.selectedTab=1;zTweaksCharDB.vendorFavorites={}
    settings.hideUnusable=false;settings.hideSoldOut=false;settings.favoritesOnly=false
    settings.filterProfessions=false;settings.filterClasses=false
    settings.prioritizeFavorites=false;settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=false;settings.reorderAnimation='fast'
    v.selectedRecipeReagents={};v.trackedRecipeReagents={}
    v:Refresh(true);flush();v.scroll:SetHeight(2*v.rowPitch)
    for _,entry in ipairs(v.entries) do entry.info.isUsable=true end

    local pitch=v.rowPitch
    v.scroll.scripts.OnVerticalScroll(v.scroll,2*pitch+pitch/2)
    eq(v.renderedState.keys[v.renderedState.first],v.visibleEntries[3].key,
        'the first partially visible row is captured as the anchor')
    v.entries[1].info.isUsable=false
    local originalScrollSet,originalRender=v.scroll.SetVerticalScroll,v.Render
    local programmaticRenders=0
    v.scroll.SetVerticalScroll=function(scroll,value)
        local changed=scroll:GetVerticalScroll()~=value
        originalScrollSet(scroll,value)
        if changed and scroll.scripts.OnVerticalScroll then scroll.scripts.OnVerticalScroll(scroll,value) end
    end
    v.Render=function(self,...)
        programmaticRenders=programmaticRenders+1
        return originalRender(self,...)
    end
    ns:SetSetting('vendorList','hideUnusable',true)
    v.scroll.SetVerticalScroll=originalScrollSet
    v.Render=originalRender
    eq(programmaticRenders,1,'programmatic anchor adjustments do not trigger duplicate renders')
    near(v.scroll:GetVerticalScroll(),1.5*pitch,'a removed row above the viewport adjusts the offset to preserve its anchor')
    eq(v.visibleEntries[2].itemID,3)
    eq(v.transition,nil,'rows whose viewport positions are unchanged receive no needless animation')

    settings.reorderAnimation='off'
    v.scroll.scripts.OnVerticalScroll(v.scroll,1.5*pitch)
    v.entries[2].info.isUsable=false
    ns:SetSetting('vendorList','hideUnusable',false)
    v.scroll.scripts.OnVerticalScroll(v.scroll,1.5*pitch)
    ns:SetSetting('vendorList','hideUnusable',true)
    near(v.scroll:GetVerticalScroll(),.5*pitch,'when the anchor disappears, its next surviving row takes its place with the partial offset')
    eq(v.visibleEntries[1].itemID,3)
    eq(v.transition,nil,'Off preserves the anchor without animation setup')

    for _,entry in ipairs(v.entries) do entry.info.isUsable=false end
    ns:SetSetting('vendorList','hideUnusable',false)
    ns:SetSetting('vendorList','hideUnusable',true)
    eq(v.count,0,'all results can be filtered out')
    eq(v.scroll:GetVerticalScroll(),0,'empty results clamp the viewport to the top')
    eq(v.scroll.ScrollBar:GetValue(),0,'the native scrollbar value stays synchronized')
    eq(v.transition,nil,'Off bypasses transition preparation for empty results')
    ns:SetSetting('vendorList','hideUnusable',false)
    eq(v.count,8,'clearing the filter restores results from an empty list')
    eq(v.scroll:GetVerticalScroll(),0)

    settings.hideUnusable=oldFilters[1];settings.hideSoldOut=oldFilters[2]
    settings.favoritesOnly=oldFilters[3];settings.filterProfessions=oldFilters[4]
    settings.filterClasses=oldFilters[5]
    settings.prioritizeFavorites=oldPriority[1];settings.prioritizeTrackedReagents=oldPriority[2]
    settings.prioritizeSelectedReagents=oldPriority[3];settings.reorderAnimation=oldAnimation
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    count=oldCount;MerchantFrame.selectedTab=oldTab;v.scroll:SetHeight(oldHeight)
    v.scroll.scripts.OnVerticalScroll(v.scroll,oldScroll)
    v:Refresh(true);flush()
end)
test('filter displacement uses the old scrolled position exactly once when scroll compensation changes',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount,oldTab=count,MerchantFrame.selectedTab
    local oldHeight,oldScroll=v.scroll:GetHeight(),v.scroll:GetVerticalScroll()
    local oldFlags={settings.hideUnusable,settings.hideSoldOut,settings.favoritesOnly,
        settings.filterProfessions,settings.filterClasses}
    local oldSlots={}
    for key,value in pairs(settings.slots or {}) do oldSlots[key]=value end
    local oldAnimation=settings.reorderAnimation

    count=8;MerchantFrame.selectedTab=1
    settings.hideUnusable=false;settings.hideSoldOut=false;settings.favoritesOnly=false
    settings.filterProfessions=false;settings.filterClasses=false;settings.slots=nil
    settings.reorderAnimation='fast'
    for _,entry in ipairs(v.entries) do entry.info.isUsable=true end
    v:Refresh(true);flush()
    local pitch=v.rowPitch
    v.scroll:SetHeight(2*pitch)
    v.scroll.scripts.OnVerticalScroll(v.scroll,2*pitch+pitch/2)
    local oldViewportScroll=v.scroll:GetVerticalScroll()
    v.entries[1].info.isUsable=false
    v.entries[4].info.isUsable=false

    ns:SetSetting('vendorList','hideUnusable',true)
    near(v.scroll:GetVerticalScroll(),1.5*pitch,'a removed row above the anchor adjusts the scroll offset')
    eq(v.scroll.ScrollBar:GetValue(),v.scroll:GetVerticalScroll(),'the scrollbar follows the preserved viewport')
    local row
    for _,candidate in ipairs(v.rows) do
        if candidate.boundEntry and candidate.boundEntry.index==5 then row=candidate;break end
    end
    row=assert(row,'the surviving row below the second removal stays visible')
    local startY=select(5,row:GetPoint(1))
    local destinationY=-2*pitch
    near(startY,-4*pitch+oldViewportScroll-v.scroll:GetVerticalScroll(),
        'the row starts at its old content position compensated for the new scroll offset')
    near(row.ztReorderTranslation.offsetY,pitch,
        'the net viewport movement combines the two removed rows with the one-row scroll change')
    near(startY+row.ztReorderTranslation.offsetY,destinationY,
        'the filter translation ends exactly at the new content anchor')
    local anchorRow
    for _,candidate in ipairs(v.rows) do
        if candidate.boundEntry and candidate.boundEntry.index==3 then anchorRow=candidate;break end
    end
    eq(anchorRow.reorderRole,nil,'the surviving anchor receives no unnecessary movement')
    local transition=assert(v.transition)
    row.ztReorderGroup:Finish()
    near(select(5,row:GetPoint(1)),destinationY,'the individually completed filter row commits to its destination')
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil)

    settings.hideUnusable=oldFlags[1];settings.hideSoldOut=oldFlags[2]
    settings.favoritesOnly=oldFlags[3];settings.filterProfessions=oldFlags[4]
    settings.filterClasses=oldFlags[5];settings.slots=oldSlots;settings.reorderAnimation=oldAnimation
    for _,entry in ipairs(v.entries) do entry.info.isUsable=true end
    count=oldCount;MerchantFrame.selectedTab=oldTab;v.scroll:SetHeight(oldHeight)
    v.scroll.scripts.OnVerticalScroll(v.scroll,oldScroll)
    v:Refresh(true);flush()
end)
test('vendor list preset filter timings add faster motion without changing reorder presets',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount,oldTab=count,MerchantFrame.selectedTab
    local oldHeight,oldScroll=v.scroll:GetHeight(),v.scroll:GetVerticalScroll()
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldAnimation,oldHide,oldUsable=settings.reorderAnimation,settings.hideUnusable
    local oldPriority={settings.prioritizeFavorites,settings.prioritizeTrackedReagents,
        settings.prioritizeSelectedReagents}
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents

    count=8;MerchantFrame.selectedTab=1;zTweaksCharDB.vendorFavorites={}
    settings.hideUnusable=false;settings.prioritizeFavorites=false
    settings.prioritizeTrackedReagents=false;settings.prioritizeSelectedReagents=false
    v.selectedRecipeReagents={};v.trackedRecipeReagents={}
    v:Refresh(true);flush();v.scroll:SetHeight(2*v.rowPitch)
    for _,entry in ipairs(v.entries) do entry.info.isUsable=true end
    local presets={{'fast',.1,.25,.185},{'medium',.15,.35,.259},{'slow',.2,.5,.370}}
    for _,preset in ipairs(presets) do
        settings.reorderAnimation=preset[1]
        v:Refresh(true);flush()
        v.scroll.scripts.OnVerticalScroll(v.scroll,0)
        v.entries[2].info.isUsable=false
        ns:SetSetting('vendorList','hideUnusable',true)
        local transition=assert(v.transition,preset[1]..' filter should animate')
        local proxy=assert(transition.proxies[1])
        near(proxy.ztReorderTranslation.duration,preset[2],preset[1]..' removal duration')
        near(v.rows[2].ztReorderTranslation.duration,preset[3],preset[1]..' displacement duration')
        near(proxy.ztReorderTranslation.offsetY,6,'all presets use one quarter of row height for membership motion')
        for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
        ns:SetSetting('vendorList','hideUnusable',false)
        transition=assert(v.transition,preset[1]..' filter restoration should animate')
        for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end

        settings.prioritizeSelectedReagents=true
        v.selectedRecipeReagents={}
        v:ApplyFilters(false)
        v.selectedRecipeReagents={[8]=true}
        v:ApplyFilters(false,true)
        transition=assert(v.transition,preset[1]..' priority transition should remain enabled')
        local moving
        for _,row in ipairs(v.rows) do if row.reorderRole=='arrival' then moving=row;break end end
        assert(moving,'priority reorder should have a promoted row')
        near(moving.ztReorderTranslation.duration,preset[4],
            'filter presets must not change the existing priority animation duration')
        for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
        settings.prioritizeSelectedReagents=false
        v.selectedRecipeReagents={};settings.hideUnusable=false
        v:Refresh(true);flush()
        for _,entry in ipairs(v.entries) do entry.info.isUsable=true end
    end

    settings.reorderAnimation=oldAnimation;settings.hideUnusable=oldHide
    settings.prioritizeFavorites=oldPriority[1];settings.prioritizeTrackedReagents=oldPriority[2]
    settings.prioritizeSelectedReagents=oldPriority[3]
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    count=oldCount;MerchantFrame.selectedTab=oldTab;v.scroll:SetHeight(oldHeight)
    v.scroll.scripts.OnVerticalScroll(v.scroll,oldScroll)
    v:Refresh(true);flush()
end)
test('vendor favorite membership transitions cancel safely and filter reset preserves viewport context',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount,oldTab=count,MerchantFrame.selectedTab
    local oldHeight,oldScroll=v.scroll:GetHeight(),v.scroll:GetVerticalScroll()
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldFilters={settings.hideUnusable,settings.hideSoldOut,settings.favoritesOnly,
        settings.filterProfessions,settings.filterClasses}
    local oldSlots={}
    for key,value in pairs(settings.slots or {}) do oldSlots[key]=value end
    local oldPriority={settings.prioritizeFavorites,settings.prioritizeTrackedReagents,
        settings.prioritizeSelectedReagents}
    local oldAnimation=settings.reorderAnimation
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents

    count=8;MerchantFrame.selectedTab=1;zTweaksCharDB.vendorFavorites={[2]=true,[3]=true}
    settings.hideUnusable=false;settings.hideSoldOut=false;settings.favoritesOnly=false
    settings.filterProfessions=false;settings.filterClasses=false;settings.slots=nil
    settings.prioritizeFavorites=false;settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=false;settings.reorderAnimation='fast'
    v.selectedRecipeReagents={};v.trackedRecipeReagents={}
    v:Refresh(true);flush();v.scroll:SetHeight(2*v.rowPitch)
    v.scroll.scripts.OnVerticalScroll(v.scroll,0)

    ns:SetSetting('vendorList','favoritesOnly',true)
    local firstTransition=assert(v.transition,'favorites-only filtering shares the list transition')
    v:ToggleFavorite(2)
    local transition=assert(v.transition,'unfavoriting an item in favorites-only mode animates its removal')
    local removed
    for _,proxy in ipairs(transition.proxies) do
        if proxy.boundEntry and proxy.boundEntry.itemID==2 then removed=proxy end
    end
    assert(removed,'the unfavorited item keeps its visual until the departure finishes')
    eq(removed.reorderRole,'filterDeparture')
    for _,proxy in ipairs(firstTransition.proxies) do
        assert(not proxy:IsShown() or proxy.boundEntry.itemID~=1,
            'a reused proxy cannot retain the previous transition item identity')
    end

    v.scroll.scripts.OnVerticalScroll(v.scroll,0)
    eq(v.transition,nil,'player scrolling safely settles an active filter transition')
    for _,proxy in ipairs(transition.proxies) do eq(proxy:IsShown(),false) end
    for _,row in ipairs(v.rows) do
        eq(row:GetAlpha(),1)
        eq(row:IsMouseEnabled(),true,'settled rows regain their purchase controls')
    end

    v:ToggleFavorite(2)
    transition=assert(v.transition,'refavoriting restores the filtered row with an arrival')
    local restored
    for _,row in ipairs(v.rows) do
        if row.boundEntry and row.boundEntry.itemID==2 then restored=row;break end
    end
    eq(restored.reorderRole,'filterArrival')
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end

    ns:SetSetting('vendorList','favoritesOnly',false)
    transition=v.transition
    if transition then for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end end
    v.entries[1].info.isUsable=false
    ns:SetSetting('vendorList','hideUnusable',true)
    local pitch=v.rowPitch
    v.scroll.scripts.OnVerticalScroll(v.scroll,2*pitch)
    local priorityBefore=ns:GetSettings('vendorList').prioritizeFavorites
    v:ResetFilters()
    eq(settings.hideUnusable,false,'Reset clears restrictive filters')
    eq(settings.prioritizeFavorites,priorityBefore,'Reset leaves sorting preferences unchanged')
    near(v.scroll:GetVerticalScroll(),3*pitch,'Reset preserves the surviving item and its viewport position')
    eq(v.visibleEntries[4].itemID,4)

    v.searchBox:SetText('Item 3')
    eq(v.transition,nil,'ordinary search changes stay immediate')
    eq(v.scroll:GetVerticalScroll(),0,'search keeps its existing top-reset behavior')
    eq(v.count,1)

    settings.hideUnusable=oldFilters[1];settings.hideSoldOut=oldFilters[2]
    settings.favoritesOnly=oldFilters[3];settings.filterProfessions=oldFilters[4]
    settings.filterClasses=oldFilters[5];settings.slots=oldSlots
    settings.prioritizeFavorites=oldPriority[1];settings.prioritizeTrackedReagents=oldPriority[2]
    settings.prioritizeSelectedReagents=oldPriority[3];settings.reorderAnimation=oldAnimation
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    count=oldCount;MerchantFrame.selectedTab=oldTab;v.scroll:SetHeight(oldHeight)
    v.searchBox:SetText('')
    v.scroll.scripts.OnVerticalScroll(v.scroll,oldScroll)
    v:Refresh(true);flush()
end)
test('vendor reorder commits completed rows and retires proxies before global cleanup',function()
    local settings=ns:GetSettings('vendorList')
    local oldCount=count
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldSelected,oldTracked=v.selectedRecipeReagents,v.trackedRecipeReagents
    local oldPriorities={settings.prioritizeFavorites,settings.prioritizeTrackedReagents,settings.prioritizeSelectedReagents}
    local oldAnimation=settings.reorderAnimation
    count=8
    zTweaksCharDB.vendorFavorites={}
    settings.prioritizeFavorites=false
    settings.prioritizeTrackedReagents=false
    settings.prioritizeSelectedReagents=true
    settings.reorderAnimation='fast'
    v.selectedRecipeReagents={}
    v.trackedRecipeReagents={}
    v:Refresh(true);flush()

    -- One priority reorder also changes a stationary row's reagent highlight.
    -- That gives the test a tint group to complete while movement remains active.
    v.selectedRecipeReagents={[4]=true,[6]=true}
    v.trackedRecipeReagents={[8]=true}
    v:ApplyFilters(false,true)
    local transition=assert(v.transition,'priority change should start a coordinated transition')
    local proxy=assert(transition.proxies[1],'promoted rows should have departing visual proxies')
    local departure=proxy.ztReorderGroup
    local displaced
    for _,row in ipairs(v.rows) do
        if row.reorderRole=='displaced' and row.ztReorderGroup:IsPlaying() then displaced=row;break end
    end
    assert(displaced,'the reorder should include a continuously displaced row')
    local destinationY=-((displaced.displayIndex-1)*v.rowPitch)
    local _,_,_,_,initialY=displaced:GetPoint(1)
    assert(initialY~=destinationY,'displaced row should begin at its old anchor')
    eq(displaced.reorderLocked,true)
    eq(displaced:IsMouseEnabled(),false)
    local highlighted=v.rows[8]
    local tintGroup=assert(highlighted.ztTintGroup)
    eq(tintGroup:IsPlaying(),true,'stationary tracked reagent should animate its highlight')
    eq(highlighted.ItemTintTransition:GetAtlas(),nil,'the animated color layer uses a solid fill')
    eq(#highlighted.ItemTintTransition.masks,1)
    eq(highlighted.ItemTintTransition.masks[1],highlighted.StatusMask,
        'the animated semantic color layer shares the row mask')
    eq(highlighted.ItemTintTransition.allPoints,highlighted.StatusArtwork,
        'the animated semantic color layer shares the card bounds')

    -- Simulate native Translation completion before unrelated arrival groups.
    departure:Finish()
    eq(proxy.transientTranslationOffset,nil,'native translation offset is removed on completion')
    eq(proxy:IsShown(),false,'a completed departure proxy is hidden immediately')
    eq(v.transition,transition,'the coordinated transition remains active')

    displaced.ztReorderGroup:Finish()
    local _,_,_,_,committedY=displaced:GetPoint(1)
    near(committedY,destinationY,'displaced row anchor is committed in its own completion callback')
    eq(displaced.transientTranslationOffset,nil)
    eq(displaced.reorderLocked,true,'completed rows remain locked until all rows finish')
    eq(displaced:IsMouseEnabled(),false)
    eq(v.transition,transition)

    tintGroup:Finish()
    eq(highlighted.ItemTintTransition:IsShown(),false,'completed old highlight layer is hidden')
    eq(highlighted.ItemTint:IsShown(),true,'the new highlight retains its final visible state')
    near(highlighted.ItemTint.gradient[3].a,settings.reagentHighlightOpacity)
    eq(v.transition,transition,'highlight completion does not end movement coordination')

    local lastArrival
    for _,row in ipairs(v.rows) do
        if row.reorderRole=='arrival' and row.ztReorderGroup:IsPlaying() then lastArrival=row.ztReorderGroup;break end
    end
    assert(lastArrival,'the transition should still have an arriving row active')
    for _,group in ipairs(transition.groups) do
        if group:IsPlaying() and group~=lastArrival then group:Finish() end
    end
    eq(v.transition,transition,'one remaining arrival keeps all moved controls locked')
    local settledBeforeCleanup={}
    for _,row in ipairs(transition.lockedRows) do
        if row.ztReorderGroup~=lastArrival then
            settledBeforeCleanup[row]={row:GetPoint(1)}
        end
    end
    lastArrival:Finish()
    eq(v.transition,nil,'the final completion performs coordinated cleanup')
    for row,point in pairs(settledBeforeCleanup) do
        local after={row:GetPoint(1)}
        eq(after[1],point[1],'global cleanup does not move an individually settled row')
        eq(after[5],point[5],'global cleanup preserves its committed destination')
    end
    for _,row in ipairs(transition.lockedRows) do
        eq(row.reorderLocked,nil)
        eq(row:IsMouseEnabled(),true)
    end
    for _,row in ipairs(transition.proxies) do eq(row:IsShown(),false) end

    -- Reverse the priority direction and verify an arriving row commits before
    -- the remaining displaced and tint work finishes.
    v.selectedRecipeReagents={[2]=true}
    v.trackedRecipeReagents={}
    v:ApplyFilters(false,true)
    transition=assert(v.transition,'reverse priority change should also animate')
    local arrival
    for _,row in ipairs(v.rows) do
        if row.reorderRole=='arrival' and row.ztReorderGroup:IsPlaying() then arrival=row;break end
    end
    assert(arrival,'reverse movement should produce an arriving real row')
    local arrivalY=-((arrival.displayIndex-1)*v.rowPitch)
    arrival.ztReorderGroup:Finish()
    local _,_,_,_,arrivalCommittedY=arrival:GetPoint(1)
    near(arrivalCommittedY,arrivalY,'arriving row commits its final anchor immediately')
    eq(arrival.reorderLocked,true,'arrival remains locked while the coordinated transition continues')
    eq(arrival:IsMouseEnabled(),false)
    for _,group in ipairs(transition.groups) do if group:IsPlaying() then group:Finish() end end
    eq(v.transition,nil)

    count=oldCount
    zTweaksCharDB.vendorFavorites=oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    settings.prioritizeFavorites,settings.prioritizeTrackedReagents,settings.prioritizeSelectedReagents=
        oldPriorities[1],oldPriorities[2],oldPriorities[3]
    settings.reorderAnimation=oldAnimation
    v:Refresh(true);flush()
end)
test('vendor highlight controls update colors and opacity without reordering',function()
    ns:OpenOptions('vendorList')
    local oldPicker, oldCount = ColorPickerFrame,count
    local oldFavorites = zTweaksCharDB.vendorFavorites
    local oldSelected, oldTracked = v.selectedRecipeReagents,v.trackedRecipeReagents
    local oldQuestIDs, oldKnownState = v.questItemIDs, v.entries[2].alreadyKnown
    local settings = ns:GetSettings('vendorList')
    local favoriteColor, favoriteOpacity = settings.favoriteHighlightColor,settings.favoriteHighlightOpacity
    local reagentColor, reagentOpacity = settings.reagentHighlightColor,settings.reagentHighlightOpacity
    local knownColor, knownOpacity = settings.knownHighlightColor,settings.knownHighlightOpacity
    local questColor, questOpacity = settings.questHighlightColor,settings.questHighlightOpacity
    local info, picked
    eq(settings.prioritizeQuestItems,true,'quest-item sorting is enabled by default')
    assert(zTweaksVendorPrioritizeQuestItems,'Vendor List exposes the independent quest-priority checkbox')
    ColorPickerFrame=frame('ColorPickerFrame',UIParent)
    ColorPickerFrame:Hide()
    ColorPickerFrame.SetupColorPickerAndShow=function(self,value) info=value;self:Show() end
    ColorPickerFrame.GetColorRGB=function() return picked[1],picked[2],picked[3] end
    count=3
    zTweaksCharDB.vendorFavorites={[2]=true,[3]=true}
    v:Refresh(true)
    v.selectedRecipeReagents={[3]=true}
    v.trackedRecipeReagents={}
    v:ApplyFilters(true)
    local order=v.visibleEntries
    eq(order[1].itemID,3)
    eq(order[2].itemID,2)
    local function Pick(swatch, color)
        swatch.scripts.OnClick(swatch)
        picked=color
        info.swatchFunc()
    end
    Pick(zTweaksVendorFavoriteHighlightSwatch,{.1,.2,.3})
    eq(UISpecialFrames[#UISpecialFrames],nil,'the picker should receive Escape before the settings window')
    ColorPickerFrame:Hide()
    eq(UISpecialFrames[#UISpecialFrames],zTweaksOptionsWindow:GetName())
    eq(v.rows[2].ItemTint.gradient[3].r,.1)
    eq(zTweaksVendorFavoriteHighlightSwatch.swatchColor[3],.3)
    eq(v.rows[1].ItemTint.gradient[3].r,.267)
    zTweaksVendorFavoriteHighlightOpacity:SetValue(.34)
    near(v.rows[2].ItemTint.gradient[3].a,.34)
    Pick(zTweaksVendorReagentHighlightSwatch,{.4,.5,.6})
    eq(v.rows[1].ItemTint.gradient[3].r,.4)
    info.cancelFunc()
    eq(v.rows[1].ItemTint.gradient[3].r,.267)
    ColorPickerFrame:Hide()
    Pick(zTweaksVendorReagentHighlightSwatch,{.4,.5,.6})
    ns:OpenOptions('overview')
    eq(ColorPickerFrame:IsShown(),false,'navigation must dismiss the owned picker')
    eq(v.rows[1].ItemTint.gradient[3].r,.267,'navigation must cancel the preview color')
    ns:OpenOptions('vendorList')
    zTweaksVendorReagentHighlightOpacity:SetValue(0)
    eq(v.rows[1].ItemTint:IsShown(),false)
    eq(v.rows[1].FavoriteStar:IsShown(),true)
    eq(v.visibleEntries,order)
    zTweaksVendorReagentHighlightOpacity:SetValue(.65)
    eq(v.rows[1].ItemTint:IsShown(),true)
    near(v.rows[1].ItemTint.gradient[3].a,.65)

    v.questItemIDs={[2]=true};v:RefreshItemHighlights()
    near(v.rows[2].ItemTint.gradient[3].r,settings.questHighlightColor[1],
        'the required-quest swatch is used by matching vendor items')
    Pick(zTweaksVendorQuestHighlightSwatch,{.7,.6,.1})
    near(v.rows[2].ItemTint.gradient[3].r,.7)
    zTweaksVendorQuestHighlightOpacity:SetValue(0)
    eq(v.rows[2].ItemTint:IsShown(),false,'zero quest opacity hides its tint')
    eq(v.questItemIDs[2],true,'zero quest opacity leaves matching active')
    zTweaksVendorQuestHighlightOpacity:SetValue(questOpacity)

    v.questItemIDs={};v.entries[2].alreadyKnown=true;v:RefreshItemHighlights()
    near(v.rows[2].ItemTint.gradient[3].r,settings.knownHighlightColor[1],
        'known-item coloring applies to the pooled merchant row')
    Pick(zTweaksVendorKnownHighlightSwatch,{.2,.7,.3})
    near(v.rows[2].ItemTint.gradient[3].r,.2)
    zTweaksVendorKnownHighlightOpacity:SetValue(.42)
    near(v.rows[2].ItemTint.gradient[3].a,.42)
    ns:SetSetting('vendorList','favoriteHighlightColor',favoriteColor)
    ns:SetSetting('vendorList','favoriteHighlightOpacity',favoriteOpacity)
    ns:SetSetting('vendorList','reagentHighlightColor',reagentColor)
    ns:SetSetting('vendorList','reagentHighlightOpacity',reagentOpacity)
    ns:SetSetting('vendorList','knownHighlightColor',knownColor)
    ns:SetSetting('vendorList','knownHighlightOpacity',knownOpacity)
    ns:SetSetting('vendorList','questHighlightColor',questColor)
    ns:SetSetting('vendorList','questHighlightOpacity',questOpacity)
    ColorPickerFrame:Hide()
    ColorPickerFrame,count,zTweaksCharDB.vendorFavorites=oldPicker,oldCount,oldFavorites
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    v.questItemIDs,v.entries[2].alreadyKnown=oldQuestIDs,oldKnownState
    v:Refresh(true)
end)
test('Vendor List quest highlight styles update row tint and pooled icon glow',function()
    ns:OpenOptions('vendorList')
    local settings=ns:GetSettings('vendorList')
    local styleDropdown=zTweaksVendorQuestHighlightStyle
    local glowOpacity=zTweaksVendorQuestIconGlowOpacity
    local rowOpacity=zTweaksVendorQuestHighlightOpacity
    assert(styleDropdown and glowOpacity and rowOpacity,'quest style and opacity controls should exist')
    eq(settings.questHighlightStyle,'both','quest icon glow and row color are enabled by default')
    near(settings.questIconGlowOpacity,.85,'quest icon glow defaults to 85%')
    eq(glowOpacity:IsEnabled(),true);eq(rowOpacity:IsEnabled(),true)

    local entry=v.entries[1]
    local row=v.rows[1]
    local itemID=entry.itemID
    local oldQuestIDs,oldSelected,oldTracked=v.questItemIDs,v.selectedRecipeReagents,v.trackedRecipeReagents
    local oldFavorites=zTweaksCharDB.vendorFavorites
    local oldStyle,oldGlowOpacity=settings.questHighlightStyle,settings.questIconGlowOpacity
    local oldUsable=entry.info.isUsable
    local oldBorderColor={row.ItemButton.IconBorder:GetVertexColor()}
    zTweaksCharDB.vendorFavorites={}
    v.selectedRecipeReagents={};v.trackedRecipeReagents={}
    v.questItemIDs={[itemID]=true}
    settings.questHighlightStyle='both';settings.questIconGlowOpacity=.85
    row.ItemButton.IconBorder:SetVertexColor(.2,.4,.6,1)
    v:RenderEntry(row,entry,1)
    eq(row.NativeIconBorder:GetAtlas(),'UI-Character-Info-StatTab')
    eq(row.QuestIconGlow:GetAtlas(),'UI-Character-Info-StatTab-Selected')
    assert(row.QuestIconGlow.drawSubLevel>row.NativeIconBorder.drawSubLevel,
        'quest artwork overlays the normal border')
    eq(row.QuestIconGlow:IsShown(),true)
    near(row.QuestIconGlow:GetAlpha(),.85)
    eq(row.ItemTint:IsShown(),true,'Both retains the quest row color')
    near(row.NativeIconBorder:GetVertexColor(),.2,'native item quality color is transferred to the new border')
    assert(row.FavoriteStar:GetFrameLevel()>row.ItemButton:GetFrameLevel(),
        'favorite stars remain above icon glow artwork')

    local function Choose(target)
        styleDropdown.menuGenerator(styleDropdown,{CreateRadio=function(_,_,_,selectChoice,value)
            if value==target then selectChoice(value) end
        end})
    end
    Choose('icon')
    eq(settings.questHighlightStyle,'icon')
    eq(glowOpacity:IsEnabled(),true);eq(rowOpacity:IsEnabled(),false)
    eq(zTweaksVendorQuestHighlightSwatch:IsEnabled(),false)
    eq(row.QuestIconGlow:IsShown(),true,'Icon glow mode retains the quest marker')
    eq(row.ItemTint:IsShown(),false,'Icon glow mode skips only quest-specific row coloration')

    v.selectedRecipeReagents={[itemID]=true}
    v:RenderEntry(row,entry,1)
    eq(row.ItemTint:IsShown(),true,'other semantic row colors remain active in Icon glow mode')
    near(row.ItemTint.gradient[3].r,settings.reagentHighlightColor[1])
    settings.questIconGlowOpacity=0
    v:RefreshQuestIconArtwork()
    eq(row.QuestIconGlow:IsShown(),false,'zero opacity hides the glow')
    settings.questIconGlowOpacity=1
    v:RefreshQuestIconArtwork()
    near(row.QuestIconGlow:GetAlpha(),1)

    Choose('row')
    eq(glowOpacity:IsEnabled(),false);eq(rowOpacity:IsEnabled(),true)
    eq(row.QuestIconGlow:IsShown(),false,'Row color mode hides the icon glow')
    eq(row.ItemTint:IsShown(),true,'Row color mode retains the quest row tint')
    Choose('both')
    eq(row.QuestIconGlow:IsShown(),true)

    entry.info.isUsable=false
    v:RenderEntry(row,entry,1)
    eq(row.statusStyle,'unusable','quest glow does not replace genuine eligibility warnings')
    eq(row.QuestIconGlow:IsShown(),true,'a quest item with an eligibility warning retains its glow')
    entry.info.isUsable=oldUsable

    v.questItemIDs={}
    v:RenderEntry(row,entry,1)
    eq(row.QuestIconGlow:IsShown(),false,'reused rows clear a prior quest glow')
    local proxy=v:GetReorderProxy()
    v.questItemIDs={[itemID]=true}
    v:RenderEntry(proxy,entry,1)
    eq(proxy.QuestIconGlow:IsShown(),true,'animation proxies use the same quest icon artwork')

    v.questItemIDs=oldQuestIDs
    v.selectedRecipeReagents,v.trackedRecipeReagents=oldSelected,oldTracked
    zTweaksCharDB.vendorFavorites=oldFavorites
    if oldBorderColor[1] then row.ItemButton.IconBorder:SetVertexColor(unpack(oldBorderColor))
    else row.ItemButton.IconBorder:SetVertexColor(1,1,1,1) end
    entry.info.isUsable=oldUsable
    ns:SetSetting('vendorList','questHighlightStyle',oldStyle)
    ns:SetSetting('vendorList','questIconGlowOpacity',oldGlowOpacity)
    v:Refresh(true)
end)
test('legacy vendor dropdown provides independent priority checkboxes',function()
    local create, reset = CreateFrame, v.filterResetButton
    local setWidth, setText = UIDropDownMenu_SetWidth, UIDropDownMenu_SetText
    local initialize, addButton = UIDropDownMenu_Initialize, UIDropDownMenu_AddButton
    local options={}
    CreateFrame=function(kind, ...)
        if kind=='DropdownButton' then return {SetupMenu=false} end
        return create(kind, ...)
    end
    UIDropDownMenu_SetWidth=function() end
    UIDropDownMenu_SetText=function() end
    UIDropDownMenu_Initialize=function(dropdown, setup) setup(dropdown,1) end
    UIDropDownMenu_AddButton=function(option) options[option.text]=option end
    local legacy=v:CreateFilterDropdown()
    v.filterResetButton=reset
    CreateFrame,UIDropDownMenu_SetWidth,UIDropDownMenu_SetText=create,setWidth,setText
    UIDropDownMenu_Initialize,UIDropDownMenu_AddButton=initialize,addButton
    assert(options['Prioritize items'].isTitle)
    for label,key in pairs({
        ['Favorites first']='prioritizeFavorites',
        ['Tracked recipe reagents first']='prioritizeTrackedReagents',
        ['Selected recipe reagents first']='prioritizeSelectedReagents',
    }) do
        local option=options[label]
        assert(option.isNotRadio and option.checked and not option.disabled)
        option.func()
        eq(ns:GetSettings('vendorList')[key],false)
        ns:SetSetting('vendorList',key,true)
    end
    legacy:Hide()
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
    eq(point,'RIGHT');eq(relative,row);eq(relativePoint,'RIGHT');eq(x,-12,'token prices should use the shared price edge')
    merchantMaxStack=5;v:Refresh(true);flush()
    point,relative,relativePoint,x=alt:GetPoint(1)
    eq(point,'RIGHT');eq(relative,row);eq(relativePoint,'RIGHT');eq(x,-12,'quantity rows should preserve the shared token edge')
    merchantMaxStack=1;costs[1]=nil;v:Refresh(true);flush()
end)
test('gold prices use the same fixed endpoint with or without quantity controls',function()
    MerchantFrame.selectedTab=1;costs[1]=nil;merchantMaxStack=1
    v:Refresh(true);flush()
    local row=v.rows[1];local money=_G[row:GetName()..'MoneyFrame']
    local point,relative,relativePoint,x=money:GetPoint(1)
    eq(point,'RIGHT');eq(relative,row);eq(relativePoint,'RIGHT');eq(x,-2,'gold should sit closer to the row edge')
    merchantMaxStack=5;v:Refresh(true);flush()
    point,relative,relativePoint,x=money:GetPoint(1)
    eq(point,'RIGHT');eq(relative,row);eq(relativePoint,'RIGHT');eq(x,-2,'quantity rows should preserve the closer gold endpoint')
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
    eq(money.maxDisplayWidth,118,'the icon and 2 px money-frame inset should be reserved')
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
    ns:OpenOptions('vendorList')
    local slider=zTweaksVendorRowHeightSlider
    assert(slider,'Vendor List should expose a row-height slider')
    local minimum,maximum=slider:GetMinMaxValues();eq(minimum,20);eq(maximum,40);eq(slider:GetValueStep(),2)
    eq(ns:GetSettings('vendorList').rowHeight,24);eq(v.rowHeight,24);eq(v.rowPitch,24)
    slider:SetValue(36)
    eq(ns:GetSettings('vendorList').rowHeight,36);eq(v.rowHeight,36);eq(v.rowPitch,36)
    eq(v.rows[1].StatusArtwork:GetAtlas(),'common-button-list-small','36px rows keep the small native artwork')
    eq(v.iconSize,30);eq(v.rows[1]:GetHeight(),36)
    local displayedIconSize=math.max(15,v.iconSize-7)
    eq(v.rows[1].ItemButton:GetWidth(),displayedIconSize);eq(v.rows[1].ItemButton:GetHeight(),displayedIconSize)
    eq(v.rows[1].ItemButton.scale or 1,1,'resizing rows keeps item button scale at one')
    near(v.rows[1].ItemButton.IconQuestTexture:GetWidth(),displayedIconSize,'quest overlay follows row-height changes')
    slider:SetValue(24)
    eq(v.rowHeight,24);eq(v.rowPitch,24);eq(v.iconSize,20)
    slider:SetValue(20)
    eq(v.rowHeight,20);eq(v.rowPitch,20)
    eq(v.rows[1].ItemButton:GetWidth(),15,'minimum-height rows retain the minimum icon size')
    near(v.rows[1].NativeIconBorder:GetWidth(),15 * 42 / 32,
        'the custom icon border fits the minimum row height')
    slider:SetValue(24)
    slider:SetValue(40)
    eq(v.rows[1].StatusArtwork:GetAtlas(),'common-button-list-mid','40px rows switch to mid artwork')
    eq(v.rows[1].BuyAreaHighlight:GetAtlas(),'common-button-list-mid-selected','state artwork switches with the row')
    eq(v.rows[1].StatusMask:GetAtlas(),'common-button-list-mid','the semantic mask switches with the row')
    near(v.rows[1].NativeIconBorder:GetWidth(),(v.iconSize-7) * 42 / 32,
        'the custom icon border stays proportional at maximum row height')
    slider:SetValue(24)
end)
test('vendor list exposes independent optional name and currency sizing',function()
    ns:OpenOptions('vendorList')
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
    eq(settings.itemTextSize,14,'disabled size controls must not write new values')
    eq(select(2,row.Name:GetFont()),12,'size controls do not apply while override is disabled')
    toggle:SetChecked(true);toggle.scripts.OnClick(toggle)
    eq(settings.sizeOverride,true)
    nameSlider:SetValue(16);currencySlider:SetValue(16)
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
test('explicit class restrictions cover consumables, reagents, recipes and misc items',function()
    local filters=ns.VendorFilters
    local settings={filterClasses=true}
    local definitions={
        [8925]={classID=0,subclassID=0}, -- Dust of Decay
        [300]={classID=5,subclassID=0},
        [301]={classID=9,subclassID=1},
        [302]={classID=15,subclassID=0},
    }
    for id,rule in pairs(definitions) do
        instantItemRules[id]=rule
        tooltipResponses[id]={lines={{leftText='Classes: Rogue'}}}
        filters.ruleCache[id]=nil
    end
    playerClass='DRUID';filters:Prepare()
    local before=scanCount or 0
    for id in pairs(definitions) do
        local entry={link='item:'..id,info={}}
        eq(filters:ShouldHide(entry,settings),false,'unknown category rule fails open while the deferred scan is pending')
        if id==8925 then filters:ShouldHide(entry,settings) end
    end
    flush()
    eq(scanCount,before+4,'each distinct item category is scanned once')
    for id in pairs(definitions) do
        eq(filters:ShouldHide({link='item:'..id,info={}},settings),true,'Druid hides an item explicitly restricted to Rogues')
    end
    playerClass='ROGUE';filters:Prepare()
    for id in pairs(definitions) do
        eq(filters:ShouldHide({link='item:'..id,info={}},settings),false,'Rogue retains explicitly allowed items')
    end
    playerClass='DRUID';filters:Prepare()
    for id in pairs(definitions) do instantItemRules[id],tooltipResponses[id],filters.ruleCache[id]=nil,nil,nil end
end)
test('unrestricted items and multiple allowed classes are cached correctly',function()
    local filters=ns.VendorFilters
    local settings={filterClasses=true}
    instantItemRules[310]={classID=7,subclassID=0}
    instantItemRules[311]={classID=0,subclassID=0}
    instantItemRules[312]={classID=7,subclassID=0}
    tooltipResponses[310]={lines={{leftText='A plain reagent'}}}
    tooltipResponses[311]={lines={{leftText='Classes: Druid, Rogue'}}}
    tooltipResponses[312]={lines={{leftText='Classes: Unknown'}}}
    filters.ruleCache[310],filters.ruleCache[311],filters.ruleCache[312]=nil,nil,nil
    playerClass='DRUID';filters:Prepare()
    local before=scanCount or 0
    eq(filters:ShouldHide({link='item:310',info={}},settings),false)
    eq(filters:ShouldHide({link='item:311',info={}},settings),false)
    eq(filters:ShouldHide({link='item:312',info={}},settings),false)
    flush()
    eq(filters:ShouldHide({link='item:310',info={}},settings),false,'unrestricted reagent remains visible')
    eq(filters:ShouldHide({link='item:311',info={}},settings),false,'Druid is in the allowed-class list')
    eq(filters:ShouldHide({link='item:312',info={}},settings),false,'unknown localized class names fail open')
    eq(filters.ruleCache[310].classScanComplete,true,'successful unrestricted result is cached')
    eq(filters.ruleCache[312].classScanComplete,true,'a complete tooltip with an unknown class is cached fail-open')
    playerClass='MAGE';filters:Prepare()
    eq(filters:ShouldHide({link='item:311',info={}},settings),true,'unlisted class is filtered')
    local after=scanCount
    filters:ShouldHide({link='item:310',info={}},settings)
    flush()
    eq(scanCount,after,'cached unrestricted items are not scanned again')
    assert(scanCount>=before+3,'all three tooltips were inspected once')
    playerClass='DRUID';filters:Prepare()
    instantItemRules[310],instantItemRules[311],instantItemRules[312]=nil,nil,nil
    tooltipResponses[310],tooltipResponses[311],tooltipResponses[312]=nil,nil,nil
    filters.ruleCache[310],filters.ruleCache[311],filters.ruleCache[312]=nil,nil,nil
end)
test('incomplete class tooltips fail open and allow only a bounded retry',function()
    local filters=ns.VendorFilters
    local settings={filterClasses=true}
    local module=ns.modules.vendorList
    local oldActive,oldFilter,oldShown,oldTab=module.active,ns:GetSettings('vendorList').filterClasses,MerchantFrame:IsShown(),MerchantFrame.selectedTab
    module.active=true;MerchantFrame:Show();MerchantFrame.selectedTab=1;ns:GetSettings('vendorList').filterClasses=true
    instantItemRules[320]={classID=0,subclassID=0}
    tooltipResponses[320]={lines={}}
    filters.ruleCache[320]=nil
    playerClass='DRUID';filters:Prepare()
    local before=scanCount or 0
    local entry={link='item:320',info={}}
    eq(filters:ShouldHide(entry,settings),false)
    flush()
    eq(filters.ruleCache[320].classScanComplete,nil,'empty tooltip is not cached as unrestricted')
    eq(filters:ShouldHide(entry,settings),false,'missing tooltip data fails open')
    flush()
    eq(scanCount or 0,before+1,'an ordinary refilter does not retry unavailable data')
    assert(type(filters.RetryClassScanForItem)=='function','item-data arrival can request the bounded retry')
    assert(module.events and module.events.scripts.OnEvent,'Vendor List registers its item-data event handler')
    local oldQueueRefresh=module.QueueRefresh
    module.QueueRefresh=function() end
    module.events.scripts.OnEvent(module.events,'GET_ITEM_INFO_RECEIVED',320,false)
    module.QueueRefresh=oldQueueRefresh
    flush()
    eq(scanCount or 0,before+1,'failed item-data events do not retry an unavailable tooltip')
    tooltipResponses[320]={lines={{leftText='Classes: Rogue'}}}
    oldQueueRefresh=module.QueueRefresh
    module.QueueRefresh=function() end
    module.events.scripts.OnEvent(module.events,'GET_ITEM_INFO_RECEIVED',320,true)
    module.QueueRefresh=oldQueueRefresh
    flush()
    eq(filters:ShouldHide(entry,settings),true,'the retry applies the newly available restriction')
    local after=scanCount
    filters:RetryClassScanForItem(320);flush()
    eq(scanCount,after,'a successful retry is cached and never repeated')
    instantItemRules[320],tooltipResponses[320],filters.ruleCache[320]=nil,nil,nil
    filters:CancelClassScans()
    module.active,ns:GetSettings('vendorList').filterClasses=oldActive,oldFilter
    MerchantFrame.selectedTab=oldTab
    if oldShown then MerchantFrame:Show() else MerchantFrame:Hide() end
end)
test('class scan processing yields when its elapsed-time budget is reached',function()
    local filters=ns.VendorFilters
    local settings={filterClasses=true}
    playerClass='MAGE';filters:Prepare()
    local before=scanCount or 0
    profileClockMS=0;tooltipProfileCostMS=0.6
    for id=400,407 do
        instantItemRules[id]={classID=0,subclassID=0};filters.ruleCache[id]=nil
        eq(filters:ShouldHide({link='item:'..id,info={}},settings),false)
    end
    flush()
    eq(scanCount,before+2,'the 1 ms cooperative budget ends the batch before six tooltip calls')
    filters:CancelClassScans();profileClockMS=0;tooltipProfileCostMS=0
    for id=400,407 do instantItemRules[id],filters.ruleCache[id]=nil,nil end
    playerClass='DRUID';filters:Prepare()
end)
test('class scan completion refreshes only when a visible row becomes hidden',function()
    local filters=ns.VendorFilters
    local module=ns.modules.vendorList
    local oldActive,oldVisible,oldApply=module.active,module.visibleEntries,module.ApplyFilters
    local oldFilter,oldShown,oldTab=ns:GetSettings('vendorList').filterClasses,MerchantFrame:IsShown(),MerchantFrame.selectedTab
    module.active=true;module.visibleEntries={};MerchantFrame:Show();MerchantFrame.selectedTab=1
    ns:GetSettings('vendorList').filterClasses=true
    local refreshes,refreshRequests=0,{}
    module.ApplyFilters=function(_, ...)
        refreshes=refreshes+1
        refreshRequests[refreshes]={...}
    end
    instantItemRules[330]={classID=0,subclassID=0}
    tooltipResponses[330]={lines={{leftText='A plain reagent'}}};filters.ruleCache[330]=nil
    filters:QueueClassScan('item:330');flush()
    eq(refreshes,0,'an unrestricted scan does not rebuild the visible list')
    instantItemRules[331]={classID=0,subclassID=0}
    tooltipResponses[331]={lines={{leftText='Classes: Rogue'}}};filters.ruleCache[331]=nil
    playerClass='DRUID';filters:Prepare()
    module.visibleEntries={{itemID=331,link='item:331'}}
    filters:QueueClassScan('item:331');flush()
    eq(refreshes,1,'a newly hidden visible row triggers one consolidated refresh')
    eq(refreshRequests[1][1],false)
    eq(refreshRequests[1][2],false)
    eq(refreshRequests[1][3],false,
        'routine tooltip discovery refreshes the list without a filter animation')
    instantItemRules[332]={classID=0,subclassID=0}
    tooltipResponses[332]={lines={{leftText='Classes: Rogue'}}};filters.ruleCache[332]=nil
    module.visibleEntries={{itemID=332,link='item:332'}}
    filters:MarkClassScansForFilterTransition()
    filters:QueueClassScan('item:332');flush()
    eq(refreshes,2,'an explicit filter scan still produces only one consolidated refresh')
    eq(refreshRequests[2][1],false)
    eq(refreshRequests[2][2],false)
    eq(refreshRequests[2][3],true,
        'class restrictions discovered after the explicit filter action use a filter transition')
    filters:CancelClassScans()
    instantItemRules[330],instantItemRules[331],instantItemRules[332]=nil,nil,nil
    tooltipResponses[330],tooltipResponses[331],tooltipResponses[332]=nil,nil,nil
    filters.ruleCache[330],filters.ruleCache[331],filters.ruleCache[332]=nil,nil,nil
    module.active,module.visibleEntries,module.ApplyFilters=oldActive,oldVisible,oldApply
    ns:GetSettings('vendorList').filterClasses=oldFilter
    MerchantFrame.selectedTab=oldTab
    if oldShown then MerchantFrame:Show() else MerchantFrame:Hide() end
    playerClass='DRUID';filters:Prepare()
end)
test('switching to Buyback cancels pending class scans',function()
    local filters=ns.VendorFilters
    local module=ns.modules.vendorList
    local settings=ns:GetSettings('vendorList')
    local oldActive,oldCacheTab,oldLastTab=module.active,module.cacheTab,module.lastTab
    local oldEntries,oldVisible,oldCount=module.entries,module.visibleEntries,module.count
    local oldFilter,oldEnabled=settings.filterClasses,settings.enabled
    local oldShown,oldTab=MerchantFrame:IsShown(),MerchantFrame.selectedTab
    settings.filterClasses,settings.enabled=true,true
    module.active=true;module.cacheTab=1;module.lastTab=1
    MerchantFrame:Show();MerchantFrame.selectedTab=1
    instantItemRules[335]={classID=0,subclassID=0};filters.ruleCache[335]=nil
    local before=scanCount or 0
    filters:QueueClassScan('item:335')
    assert(filters.queuedItems[335],'the merchant scan is pending before the tab switch')
    MerchantFrame.selectedTab=2
    module:Refresh(true)
    flush()
    eq(scanCount or 0,before,'the cancelled tooltip callback performs no Buyback scan')
    eq(filters.queuedItems[335],nil,'pending work is removed on Buyback entry')
    instantItemRules[335],filters.ruleCache[335]=nil,nil
    settings.filterClasses,settings.enabled=oldFilter,oldEnabled
    module.active,module.cacheTab,module.lastTab=oldActive,oldCacheTab,oldLastTab
    module.entries,module.visibleEntries,module.count=oldEntries,oldVisible,oldCount
    MerchantFrame.selectedTab=oldTab
    if oldShown then MerchantFrame:Show() else MerchantFrame:Hide() end
end)
test('disabling class filtering does not request tooltip scans',function()
    local filters=ns.VendorFilters
    instantItemRules[340]={classID=0,subclassID=0};filters.ruleCache[340]=nil
    local before=scanCount or 0
    eq(filters:ShouldHide({link='item:340',info={}},{}),false)
    flush()
    eq(scanCount or 0,before,'class tooltips are untouched when class filtering is disabled')
    instantItemRules[340],filters.ruleCache[340]=nil,nil
end)
test('existing Druid armor restrictions remain independent of tooltip class scans',function()
    local filters=ns.VendorFilters
    instantItemRules[341]={classID=4,subclassID=3}
    filters.ruleCache[341]=nil
    playerClass='DRUID';filters:Prepare()
    local before=scanCount or 0
    eq(filters:ShouldHide({link='item:341',info={}}, {filterClasses=true}),true,
        'the existing Druid mail restriction is applied immediately')
    flush()
    eq(scanCount or 0,before,'known unusable armor is not sent to tooltip scanning')
    instantItemRules[341],filters.ruleCache[341]=nil,nil
end)
test('class scans are deferred in small batches and stop cleanly on close',function()
    playerClass='MAGE';ns.VendorFilters:Prepare()
    local settings={filterClasses=true};local entries={}
    for i=100,112 do entries[#entries+1]={link='item:'..i,info={}} end
    local before=scanCount or 0
    for _,entry in ipairs(entries) do eq(ns.VendorFilters:ShouldHide(entry,settings),false) end
    eq(scanCount or 0,before,'tooltip parsing is deferred')
    flush();eq(scanCount or 0,before+6,'one deferred pass examines at most six entries')
    ns.VendorFilters:CancelClassScans();flush()
    eq(scanCount or 0,before+6,'cancelled scans do not continue after the vendor closes')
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
    ns:OpenOptions('crafting')
    ns:OpenOptions('crafting')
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
    ns:OpenOptions('crafting')
    ns:OpenOptions('crafting')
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
test('crafting vendor indicators follow the recipe and merchant without buying',function()
    ns:OpenOptions('crafting')
    local oldTexture, oldErrors = C_Texture, UIErrorsFrame
    local oldCraftProfit = CraftProfit
    local oldBasic, oldRecipeInfo = Enum.CraftingReagentType, C_TradeSkillUI.GetRecipeInfo
    local oldKnown, oldItemInfo = zTweaksDB.knownVendorItems, C_MerchantFrame.GetItemInfo
    local oldTracked, oldSchematic = C_TradeSkillUI.GetRecipesTracked, C_TradeSkillUI.GetRecipeSchematic
    local oldBagAtlases = crafting.vendorBagAtlases
    CraftProfit = nil
    local oldPage = ProfessionsFrame.CraftingPage
    local page = frame(nil,ProfessionsFrame)
    page.RecipeList = oldPage.RecipeList
    ProfessionsFrame.CraftingPage = page
    local form = frame(nil,page)
    local slot = frame(nil,form)
    local reagent = frame(nil,slot)
    local reagentID, recipeID, stock = 77, 501, 3
    slot.Button, page.SchematicForm = reagent, form
    reagent:SetSize(40,40)
    function reagent:GetSize() return self:GetWidth(),self:GetHeight() end
    local function bounds(region,left,right,bottom,top)
        region.GetLeft,region.GetRight=function() return left end,function() return right end
        region.GetBottom,region.GetTop=function() return bottom end,function() return top end
    end
    bounds(form,100,480,100,380)
    bounds(slot,128,308,170,220)
    bounds(reagent,128,168,175,215)
    slot.Name=frame(nil,slot)
    bounds(slot.Name,174,282,177,213)
    local nameWidth=62
    function slot.Name:GetStringWidth() return nameWidth end
    function slot.Name:GetJustifyH() return 'LEFT' end
    function reagent:GetReagent() return reagentID and {itemID=reagentID} end
    function reagent:SetReagent(info) reagentID=info.itemID end
    function form:Init() end
    function form:GetRecipeInfo() return {recipeID=recipeID} end
    local slots={slot}
    function form:GetSlotsByReagentType() return slots end
    function page:SelectRecipe(info) recipeID=info.recipeID;form:Init() end
    Enum.CraftingReagentType={Basic=1}
    C_TradeSkillUI.GetRecipeInfo=function(id) return {recipeID=id, name='Crafted reagent', learned=true} end
    local atlasEnumerations=0
    C_Texture={
        GetAtlasElements=function() atlasEnumerations=atlasEnumerations+1;return {} end,
        GetAtlasInfo=function(name)
            if name=='Crosshair_buy_48' or name=='Crosshair_unablebuy_48' then return {width=48,height=48} end
            if name=='services-ring-large-glowspin' then return {width=253,height=256} end
            return {file=5}
        end,
    }
    UIErrorsFrame={AddMessage=function(self, message) self.message=message end}
    zTweaksDB.knownVendorItems={[77]=true,[78]=true}
    local oldRecipes, oldIndex = crafting.professionRecipeIDs, crafting.recipesByOutput
    crafting.professionRecipeIDs, crafting.recipesByOutput = {[501]=true,[502]=true}, {[77]={502}}
    local oldTexCoord = methods.GetTexCoord
    methods.GetTexCoord = function(self)
        if self.atlas and not self.texCoord then return 0,0,0,1,1,0,1,1 end
        return oldTexCoord(self)
    end
    C_MerchantFrame.GetItemInfo=function(index)
        local info=oldItemInfo(index)
        if info and index==77 then info.numAvailable=stock end
        return info
    end
    local oldCount=count
    count=1
    MerchantFrame:Hide()
    event('MERCHANT_CLOSED')
    crafting:InstallRecipeNavigation()
    form:Init()
    local badge=assert(crafting.vendorReagentButtons[reagent])
    local bookmark=assert(crafting.reagentTabs[reagent])
    eq(badge:IsShown(),true);eq(badge.icon:GetAtlas(),'Crosshair_buy_48',
        'vendor reagents keep their full-color artwork even when the current vendor does not sell them')
    eq(atlasEnumerations,0)
    eq(bookmark:IsShown(),true)
    local point, parent, relativePoint, x, y=badge:GetPoint()
    eq(point,'TOPRIGHT');eq(parent,reagent);eq(relativePoint,'TOPRIGHT')
    near(x,6,'the bag uses the fixed horizontal icon-corner overhang')
    near(y,6,'the bag uses the fixed vertical icon-corner overhang')
    eq(badge:GetWidth(),20);eq(badge:GetHeight(),20)
    eq(badge.icon:GetWidth(),19);eq(badge.icon:GetHeight(),19)
    eq(badge.icon.drawLayer,'ARTWORK');eq(badge.glow.drawLayer,'BACKGROUND')
    eq(badge.glow:GetWidth(),36);eq(badge.glow:GetHeight(),36)
    near(badge.glow:GetAlpha(),.85)
    eq(badge.rotation:GetParent(),badge.glow)
    eq(badge.rotation.looping,'REPEAT')
    local rotation=badge.rotation.animations[1]
    eq(rotation.animationType,'Rotation');eq(rotation.degrees,-360)
    eq(rotation.duration,10);eq(rotation.smoothing,'NONE')
    eq(rotation.origin,'CENTER');eq(rotation.originX,0);eq(rotation.originY,0)
    eq(badge.pulse,nil,'the previous alpha pulse is removed')
    eq(badge.rotation:IsPlaying(),false);eq(badge.glow:IsShown(),false)
    local originalPoints=badge.points
    bounds(slot,128,285,170,220)
    nameWidth=108
    slot.Name:SetText('0/1 Refreshing Spring Water')
    flush()
    eq(badge.points,originalPoints,'a long reagent name never changes the icon-corner anchor')
    bounds(slot,128,308,170,220)
    nameWidth=62
    bounds(form,100,nil,100,380)
    form:Init()
    eq(badge.points,originalPoints,'missing form bounds do not change the fixed anchor')
    bounds(form,100,480,100,380)
    form:Init()
    local bookmarkPoint,_,bookmarkRelative = bookmark:GetPoint()
    eq(bookmarkPoint,'RIGHT');eq(bookmarkRelative,'LEFT')
    eq(badge.points,originalPoints,'the badge leaves the recipe shortcut bookmark in place')
    badge.scripts.OnEnter(badge)
    eq(GameTooltip.title,'Vendor reagent')
    eq(GameTooltip.lines[1],'This item can be purchased from vendors.')
    eq(GameTooltip.lines[2],'Check vendor prices before purchasing from the Auction House.')

    CraftProfit={UI={PlaceSlotLines=function() end}}
    local price=frame(nil,slot)
    slot.cpPrice,slot.cpLineMode=price,'column'
    price.effectiveScale=0.8
    bounds(price,375,550,237.5,250)
    local priceWidth, justify = 30,'RIGHT'
    function price:GetStringWidth() return priceWidth end
    function price:GetJustifyH() return justify end
    event('ADDON_LOADED','CraftProfit');flush()
    eq(badge.points,originalPoints,'CraftProfit presence does not change the badge anchor')
    priceWidth=100
    CraftProfit.UI:PlaceSlotLines(form)
    CraftProfit.UI:PlaceSlotLines(form)
    flush()
    eq(badge.points,originalPoints,'third-party price width does not change the badge anchor')
    CraftProfit.UI:PlaceSlotLines(form);flush()
    eq(badge.points,originalPoints,'CraftProfit layout refreshes do not reanchor the badge')
    price:Hide()
    CraftProfit.UI:PlaceSlotLines(form);flush()
    eq(badge.points,originalPoints,'hiding price text does not change the badge anchor')

    local neighbor=frame(nil,form)
    neighbor.Button=frame(nil,neighbor)
    local neighborReagentID=78
    neighbor.Button:SetSize(40,40)
    function neighbor.Button:GetReagent() return {itemID=neighborReagentID} end
    function neighbor.Button:SetReagent(info) neighborReagentID=info.itemID end
    bounds(neighbor,302,480,230,280)
    bounds(neighbor.Button,302,342,235,275)
    slots={slot,neighbor}
    form:Init()
    local neighborBadge=assert(crafting.vendorReagentButtons[neighbor.Button])
    eq(neighborBadge:IsShown(),true);eq(neighborBadge.icon:GetAtlas(),'Crosshair_buy_48',
        'unrelated vendor reagents retain the full-color icon')
    local neighborPoint,neighborParent,neighborRelative,neighborX,neighborY=neighborBadge:GetPoint()
    eq(neighborPoint,'TOPRIGHT');eq(neighborParent,neighbor.Button);eq(neighborRelative,'TOPRIGHT')
    near(neighborX,6);near(neighborY,6)
    eq(neighborBadge:GetWidth(),20);eq(neighborBadge.rotation:IsPlaying(),false)
    local neighborPoints=neighborBadge.points
    eq(badge.points,originalPoints,'two-column reagent layouts do not change the badge anchor')
    bounds(neighbor,302,480,170,220)
    bounds(neighbor.Button,302,342,175,215)
    slots={slot,neighbor}
    slot.cpLineMode,justify='below','LEFT'
    price.effectiveScale=1
    bounds(price,174,300,169,180)
    priceWidth=110
    price:Show()
    CraftProfit.UI:PlaceSlotLines(form);flush()
    eq(badge.points,originalPoints,'column price placement does not change the badge anchor')
    bounds(price,174,300,176,190)
    CraftProfit.UI:PlaceSlotLines(form);flush()
    eq(badge.points,originalPoints,'below-name prices do not trigger fallback positioning')
    bounds(price,174,300,169,180)
    nameWidth=108
    slot.Name:SetText('0/1 A long reagent name that wraps')
    flush()
    eq(badge.points,originalPoints,'wrapped names do not trigger fallback positioning')
    eq(neighborBadge.points,neighborPoints,'other reagents retain their own fixed icon-corner anchors')
    slots={slot}
    nameWidth=62
    price:Hide();CraftProfit.UI:PlaceSlotLines(form);flush()
    badge.scripts.OnClick(badge,'LeftButton')
    ns:SetEnabled('vendorList',false)
    eq(badge:IsShown(),false)
    ns:SetEnabled('vendorList',true)
    eq(badge:IsShown(),true)

    MerchantFrame:Show();event('MERCHANT_SHOW');flush()
    eq(badge.icon:GetAtlas(),'Crosshair_buy_48',
        'vendor reagent artwork stays full-color when availability is not confirmed')
    badge.scripts.OnEnter(badge)
    eq(GameTooltip.lines[1],'This item can be purchased from vendors.')
    eq(GameTooltip.lines[2],'Check vendor prices before purchasing from the Auction House.')
    count=80
    event('MERCHANT_UPDATE');flush()
    eq(badge.icon:GetAtlas(),'Crosshair_buy_48')
    eq(badge.rotation:IsPlaying(),true);eq(badge.icon:GetAlpha(),1)
    eq(badge.glow:GetAtlas(),'services-ring-large-glowspin')
    eq(badge.glow:IsShown(),true)
    local playCount=badge.rotation.playCount
    event('MERCHANT_UPDATE');flush()
    eq(badge.rotation.playCount,playCount,'routine refreshes do not restart an active rotation')
    eq(badge.points,originalPoints,'merchant availability changes never move the badge')
    local purchases=#clicks
    C_TradeSkillUI.GetRecipesTracked=function(isRecraft) return isRecraft and {} or {94200} end
    C_TradeSkillUI.GetRecipeSchematic=function(id)
        if id==94200 then
            return {recipeID=id,reagentSlotSchematics={{required=true,reagents={{itemID=12}}}}}
        end
    end
    event('TRACKED_RECIPE_UPDATE',94200,true);flush()
    eq(v.visibleEntries[1].itemID,12)
    badge.scripts.OnClick(badge,'LeftButton')
    eq(ns:GetSettings('vendorList').prioritizeTrackedReagents,true,'a reagent shortcut preserves priorities')
    eq(v.searchBox:GetText(),'Item 77');eq(#clicks,purchases);eq(recipeID,501)
    ns:SetSetting('vendorList','favoritesOnly',true)
    badge.scripts.OnClick(badge,'LeftButton')
    assert(UIErrorsFrame.message:find('filter',1,true))
    eq(ns:GetSettings('vendorList').favoritesOnly,true)
    v:ResetFilters()

    MerchantFrame.selectedTab=2;MerchantFrame_Update();flush()
    eq(badge.rotation:IsPlaying(),false);eq(badge.glow:IsShown(),false)
    eq(badge.icon:GetAtlas(),'Crosshair_buy_48',
        'switching to Buyback does not dim an otherwise known vendor reagent')
    MerchantFrame.selectedTab=1;MerchantFrame_Update();flush()
    stock=0;event('MERCHANT_UPDATE');flush()
    badge.scripts.OnEnter(badge)
    eq(GameTooltip.lines[1],'Currently out of stock')
    eq(badge.rotation:IsPlaying(),false);eq(badge.glow:IsShown(),false)
    reagent:SetReagent({itemID=987654});flush()
    eq(badge:IsShown(),false);eq(badge.itemID,nil)
    reagentID=77;form:Init()
    eq(crafting.vendorReagentButtons[reagent],badge)
    eq(badge:IsShown(),true)
    eq(badge.points,originalPoints,'reusing the badge preserves its fixed anchor')
    stock=2;event('MERCHANT_UPDATE');flush()
    slot:Hide()
    eq(badge:IsShown(),false);eq(badge.rotation:IsPlaying(),false);eq(badge.glow:IsShown(),false)
    slot:Show();flush()
    eq(badge.rotation:IsPlaying(),true)
    form:Hide()
    eq(badge:IsShown(),false);eq(badge.rotation:IsPlaying(),false);eq(badge.glow:IsShown(),false)
    form:Show()
    eq(badge.rotation:IsPlaying(),true)
    ns:SetEnabled('vendorList',false)
    eq(badge:IsShown(),false);eq(bookmark:IsShown(),true)
    ns:SetEnabled('vendorList',true);flush()
    eq(badge.rotation:IsPlaying(),true)
    zTweaksCraftingVendorReagentToggle:SetChecked(false)
    zTweaksCraftingVendorReagentToggle.scripts.OnClick(zTweaksCraftingVendorReagentToggle)
    eq(badge:IsShown(),false);eq(bookmark:IsShown(),true)
    ns:SetSetting('crafting','vendorReagentIndicators',true)
    MerchantFrame:Hide();event('MERCHANT_CLOSED')
    eq(badge.icon:GetAtlas(),'Crosshair_buy_48',
        'closing the merchant keeps the known reagent icon full-color')
    eq(badge.rotation:IsPlaying(),false)
    eq(badge.glow:IsShown(),false)
    ns:SetEnabled('crafting',false)
    eq(badge:IsShown(),false);eq(bookmark:IsShown(),false)
    form:Hide()
    ns:SetEnabled('crafting',true)
    crafting.recipeForm, crafting.recipePage, ProfessionsFrame.CraftingPage = nil, nil, oldPage
    crafting.professionRecipeIDs, crafting.recipesByOutput = oldRecipes, oldIndex
    crafting.vendorReagentButtons[reagent], crafting.reagentTabs[reagent] = nil, nil
    crafting.vendorReagentButtons[neighbor.Button], crafting.reagentTabs[neighbor.Button] = nil, nil
    crafting.vendorBagAtlases, crafting.recipeGlow = oldBagAtlases, nil
    methods.GetTexCoord = oldTexCoord
    C_Texture, UIErrorsFrame = oldTexture, oldErrors
    CraftProfit = oldCraftProfit
    Enum.CraftingReagentType, C_TradeSkillUI.GetRecipeInfo = oldBasic, oldRecipeInfo
    C_TradeSkillUI.GetRecipesTracked, C_TradeSkillUI.GetRecipeSchematic = oldTracked, oldSchematic
    zTweaksDB.knownVendorItems, C_MerchantFrame.GetItemInfo = oldKnown, oldItemInfo
    count=oldCount
end)
test('cooldown bars are an isolated disabled module with native settings',function()
    local module=assert(ns.modules.cooldownBars,'tracked-bar module should be separately registered')
    local file=assert(io.open(root..'/zTweaks_Camelot.toc','r'))
    local toc=file:read('*a');file:close()
    local found=toc:find('Modules\\CooldownBars.lua',1,true)
    assert(found and found<toc:find('Options.lua',1,true),'the module should load before options')
    eq(ns:GetSettings('cooldownBars').enabled,false)
    eq(ns:GetSettings('cooldownBars').growUp,true)
    assert(zTweaksCooldownBarsEnabled and zTweaksCooldownBarsGrowUp,'native settings checkboxes should exist')
    eq(module.events:GetScript('OnUpdate'),nil,'no polling loop should be registered')
end)
test('tracked bars compact by Blizzard layout order and respect both growth directions',function()
    local module=ns.modules.cooldownBars
    local viewer=frame('BuffBarCooldownViewer',UIParent)
    local one=frame(nil,viewer);one.layoutIndex=1;one:SetSize(220,30)
    local two=frame(nil,viewer);two.layoutIndex=2;two:SetSize(220,30)
    local three=frame(nil,viewer);three.layoutIndex=3;three:SetSize(220,30)
    viewer.childYPadding=2
    viewer.itemFramePool={EnumerateActive=function()
        local items,i={one,two,three},0
        return function() i=i+1;return items[i] end
    end}
    -- Blizzard's grid uses one stable slot for every configured bar.
    viewer.Layout=function(self)
        for i,bar in ipairs({one,two,three}) do
            bar:ClearAllPoints();bar:SetPoint('TOPLEFT',self,'TOPLEFT',0,-(i-1)*32)
        end
    end
    viewer.RefreshLayout=function(self) self:Layout() end
    viewer:Layout();one:Hide();two:Hide()
    ns:SetEnabled('cooldownBars',true);flush()
    local point,relative,relativePoint,x,y=three:GetPoint()
    eq(point,'BOTTOMLEFT');eq(relative,viewer);eq(relativePoint,'BOTTOMLEFT');eq(y,0)
    two:Show();flush()
    eq(select(1,two:GetPoint()),'BOTTOMLEFT');eq(select(5,two:GetPoint()),0)
    eq(select(5,three:GetPoint()),32,'later visible bars should close gaps')
    ns:SetSetting('cooldownBars','growUp',false);flush()
    eq(select(1,two:GetPoint()),'TOPLEFT');eq(select(5,two:GetPoint()),0)
    eq(select(5,three:GetPoint()),-32,'down mode should grow below first bar')
    eq(module.events:GetScript('OnUpdate'),nil)

    -- Forever's tracked bars are unprotected: changes must reflow *in* combat.
    local old=select(5,three:GetPoint())
    combatLocked=true;one:Show();flush()
    eq(select(5,three:GetPoint()),-64,'unprotected tracked bars must stack during combat')
    eq(select(5,one:GetPoint()),0,'first visible bar anchors correctly in combat')
    -- Native GridLayout can overwrite anchors independently of RefreshLayout;
    -- the module should reclaim them after the native method returns.
    two:Hide();flush()
    eq(select(5,three:GetPoint()),-32,'bar removal compacts during combat')
    viewer:Layout();flush()
    eq(select(1,three:GetPoint()),'TOPLEFT','direct native layout is followed by zTweaks reflow')
    eq(select(5,three:GetPoint()),-32,'native re-layout must not restore a hidden bar gap')
    two:Show();flush()
    eq(select(5,three:GetPoint()),-64,'bar returning expands the stack in combat')
    local originalSetPoint=three.SetPoint
    local writes=0
    three.SetPoint=function(self,...) writes=writes+1;return originalSetPoint(self,...) end
    module:QueueReflow();flush()
    eq(writes,0,'unchanged positions should not be rewritten')
    three.SetPoint=originalSetPoint
    combatLocked=false;event('PLAYER_REGEN_ENABLED');flush()
    eq(select(5,three:GetPoint()),-64,'combat exit keeps the already compact layout')

    -- Edit Mode should retain Blizzard's preview layout.
    viewer.isEditing=true;viewer:RefreshLayout();flush()
    eq(select(1,three:GetPoint()),'TOPLEFT')
    eq(select(5,three:GetPoint()),-64)
    viewer.isEditing=false;viewer:RefreshLayout();flush()
    eq(select(5,one:GetPoint()),0)

    ns:SetEnabled('cooldownBars',false);flush()
    eq(select(1,one:GetPoint()),'TOPLEFT','disabling should restore Blizzard layout')
    eq(select(5,two:GetPoint()),-32)
    one:Hide();flush()
    eq(select(5,two:GetPoint()),-32,'disabled module should not position bars')
    BuffBarCooldownViewer=nil
end)


test('protected cooldown bars defer reflow until combat ends',function()
    local module=ns.modules.cooldownBars
    local viewer=frame('BuffBarCooldownViewer',UIParent)
    local one=frame(nil,viewer);one.layoutIndex=1;one:SetSize(220,30)
    local two=frame(nil,viewer);two.layoutIndex=2;two:SetSize(220,30)
    viewer.childYPadding=2
    viewer.itemFramePool={EnumerateActive=function()
        local items,i={one,two},0
        return function() i=i+1;return items[i] end
    end}
    viewer.Layout=function(self)
        for i,bar in ipairs({one,two}) do
            bar:ClearAllPoints();bar:SetPoint('TOPLEFT',self,'TOPLEFT',0,-(i-1)*32)
        end
    end
    viewer.RefreshLayout=function(self) self:Layout() end
    viewer:Layout()
    ns:SetSetting('cooldownBars','growUp',false)
    ns:SetEnabled('cooldownBars',true);flush()
    eq(select(5,two:GetPoint()),-32)
    combatLocked=true
    one:Hide();two.protected=true;flush()
    eq(select(5,two:GetPoint()),-32,'a protected bar must not be repositioned in combat')
    eq(module.needsReflow,true,'protected changes must remain queued')
    two.protected=false
    combatLocked=false;event('PLAYER_REGEN_ENABLED');flush()
    eq(select(5,two:GetPoint()),0,'deferred protected bar compacts after combat')
    combatLocked=true
    viewer.protected=true;one:Show();flush()
    eq(select(5,two:GetPoint()),0,'protected viewer must not be manipulated in combat')
    viewer.protected=false
    combatLocked=false;event('PLAYER_REGEN_ENABLED');flush()
    eq(select(5,two:GetPoint()),-32,'viewer deferral retries after combat')
    ns:SetEnabled('cooldownBars',false);flush()
    BuffBarCooldownViewer=nil
end)

assert(loadfile(root..'/dev/tests/loot_rolls.lua'))()(ns,test,eq,event,flush,frame,editModeLib)
assert(loadfile(root..'/dev/tests/edit_mode_visibility.lua'))()(ns,test,eq,frame,editModeLib)
assert(loadfile(root..'/dev/tests/bag_tweaks.lua'))()(ns,test,eq,frame)
print(n..' tests passed')
