local _, ns = ...
local Artwork = ns.CardArtwork
local WINDOW_NAME = 'zTweaksOptionsWindow'
local MIN_WIDTH, MIN_HEIGHT = 560, 380
local DEFAULT_WIDTH, DEFAULT_HEIGHT = 780, 600
local SIDEBAR_WIDTH, SCROLLBAR_SPACE = 186, 24
local SIDEBAR_ROW_HEIGHT, SIDEBAR_ROW_GAP = 30, 0
local SIDEBAR_HOVER_ALPHA = .38
local SIDEBAR_DISABLED_LABEL_ALPHA = .55
local SIDEBAR_GLOW_WIDTH, SIDEBAR_GLOW_ALPHA = 32, .85
local SIDEBAR_GLOW_COLOR = {1, .8, .2}
local SIDEBAR_SHADES = {{1, .05}, {.15, .13}}
local NEW_BADGE_ATLAS = 'Mode-Selection-New'
local NEW_BADGE_SIZE = {32, 21.5}
local modules, modulesByKey, builders = {}, {}, {}
local window
local Relayout

function ns:IsNewBadgeSeen(id)
    if type(id) ~= 'string' or id == '' then return true end
    local seen = type(zTweaksDB) == 'table' and zTweaksDB.newBadgesSeen
    return type(seen) == 'table' and seen[id] == true
end

-- Give each release badge a unique ID so it is acknowledged once per account.
function ns:CreateNewBadge(parent, id)
    if not parent or self:IsNewBadgeSeen(id) then return nil end
    if type(zTweaksDB) ~= 'table' then zTweaksDB = {} end
    local badge = parent:CreateTexture(nil, 'OVERLAY')
    local ok = pcall(badge.SetAtlas, badge, NEW_BADGE_ATLAS)
    if not ok then badge:Hide(); return nil end
    badge:SetSize(NEW_BADGE_SIZE[1], NEW_BADGE_SIZE[2])
    if type(zTweaksDB.newBadgesSeen) ~= 'table' then zTweaksDB.newBadgesSeen = {} end
    zTweaksDB.newBadgesSeen[id] = true
    return badge
end

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(value, maximum))
end

local function Geometry()
    if type(zTweaksDB.optionsWindow) ~= 'table' then zTweaksDB.optionsWindow = {} end
    return zTweaksDB.optionsWindow
end

local function IsFinite(value)
    return type(value) == 'number' and value > -math.huge and value < math.huge
end

local function SaveGeometry(frame)
    local x, y = frame:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    if not (x and y and parentX and parentY) then return end
    local saved = Geometry()
    saved.x, saved.y = x - parentX, y - parentY
    saved.width, saved.height = frame:GetSize()
end

local function RestoreGeometry(frame)
    local screenWidth, screenHeight = UIParent:GetSize()
    local maxWidth, maxHeight = math.max(1, screenWidth - 16), math.max(1, screenHeight - 16)
    local minWidth, minHeight = math.min(MIN_WIDTH, maxWidth), math.min(MIN_HEIGHT, maxHeight)
    if frame.SetResizeBounds then
        frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
    else
        frame:SetMinResize(minWidth, minHeight)
        frame:SetMaxResize(maxWidth, maxHeight)
    end
    local saved = Geometry()
    local width = Clamp(IsFinite(saved.width) and saved.width > 0 and saved.width or DEFAULT_WIDTH, minWidth, maxWidth)
    local height = Clamp(IsFinite(saved.height) and saved.height > 0 and saved.height or DEFAULT_HEIGHT, minHeight, maxHeight)
    local x, y = saved.x, saved.y
    if not (IsFinite(x) and IsFinite(y) and math.abs(x) <= (screenWidth - width) / 2
        and math.abs(y) <= (screenHeight - height) / 2) then
        x, y = 0, 0
    end
    frame:SetSize(width, height)
    frame:ClearAllPoints()
    frame:SetPoint('CENTER', UIParent, 'CENTER', x, y)
end

local function Rule(parent)
    local line = parent:CreateTexture(nil, 'ARTWORK')
    line:SetColorTexture(.65, .52, .30, .30)
    return line
end

local Layout = {}
Layout.__index = Layout

local function NewLayout(parent, padding, gap)
    return setmetatable({parent = parent, padding = padding, gap = gap, rows = {}}, Layout)
end

function Layout:Add(region, height)
    self.rows[#self.rows + 1] = {region = region, height = height}
    return region
end

local UI = {
    titleFont = 'GameFontNormalLarge',
    headingFont = GameFontNormalMed3 and 'GameFontNormalMed3' or 'GameFontNormal',
    labelFont = 'GameFontHighlight',
    noteFont = 'GameFontHighlightSmall',
    padding = 16,
    gap = 8,
    muted = .76,
}
ns.OptionsUI = UI

function Layout:Text(text, font, align)
    local label = self.parent:CreateFontString(nil, 'ARTWORK', font or UI.noteFont)
    label:SetJustifyH(align or 'LEFT')
    label:SetWordWrap(true)
    label:SetText(text)
    if not font or font == UI.noteFont then label:SetTextColor(UI.muted, UI.muted, UI.muted) end
    return self:Add(label)
end

function UI.Section(parent, text)
    local row = CreateFrame('Frame', nil, parent)
    local title = row:CreateFontString(nil, 'ARTWORK', UI.headingFont)
    title:SetPoint('BOTTOMLEFT', row, 'BOTTOMLEFT', 0, 0)
    title:SetJustifyH('LEFT')
    title:SetText(text)
    local line = Rule(row)
    line:SetPoint('LEFT', title, 'RIGHT', 10, 0)
    line:SetPoint('RIGHT', row, 'RIGHT', 0, 0)
    line:SetHeight(1)
    return row
end

function Layout:Heading(text)
    return self:Add(UI.Section(self.parent, text), 27)
end

function Layout:Arrange(width)
    self.parent:SetWidth(width)
    local available = math.max(1, width - self.padding * 2)
    local y = self.padding
    for _, row in ipairs(self.rows) do
        local region = row.region
        if region.IsShown and not region:IsShown() then
            region:SetHeight(0)
        else
            region:ClearAllPoints()
            region:SetPoint('TOPLEFT', self.parent, 'TOPLEFT', self.padding, -y)
            region:SetWidth(available)
            local height = row.height
            if type(height) == 'function' then height = height(available) end
            if height then
                region:SetHeight(height)
            else
                height = region:GetStringHeight()
            end
            y = y + math.max(1, height) + self.gap
        end
    end
    local height = math.max(1, y + self.padding - self.gap)
    self.parent:SetHeight(height)
    return height
end

function ns:RegisterOptionsModule(key, name, description, newBadgeId)
    local entry = {key = key, name = name, description = description, newBadgeId = newBadgeId}
    modules[#modules + 1], modulesByKey[key] = entry, entry
end

function ns:RegisterOptionsPage(key, build)
    builders[key] = build
end

local function NewViewport(parent, name, x, rightInset)
    local modern = ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar
        and DoesTemplateExist and DoesTemplateExist('MinimalScrollBar')
    local scroll = CreateFrame('ScrollFrame', name, parent, not modern and 'UIPanelScrollFrameTemplate' or nil)
    if modern then
        local bar = CreateFrame('EventFrame', nil, scroll, 'MinimalScrollBar')
        bar:SetPoint('TOPLEFT', scroll, 'TOPRIGHT', 3, 0)
        bar:SetPoint('BOTTOMLEFT', scroll, 'BOTTOMRIGHT', 3, 0)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
        scroll:EnableMouseWheel(true)
        scroll.ScrollBar = bar
    end
    scroll:SetPoint('TOPLEFT', parent, 'TOPLEFT', x, -36)
    scroll:SetPoint('BOTTOMRIGHT', parent, 'BOTTOMRIGHT', -rightInset, 51)
    return scroll
end

local function LayoutViewport(scroll, layout, offset, width)
    local height = layout:Arrange(width)
    scroll:UpdateScrollChildRect()
    local range = math.max(0, height - scroll:GetHeight())
    scroll:SetVerticalScroll(Clamp(offset, 0, range))
    if scroll.ScrollBar then scroll.ScrollBar:SetShown(range > 0) end
end

local function SyncEscape()
    if not (window and UISpecialFrames) then return end
    local enabled = not window.openMenu and not window.activeEditor
        and not (window.urlDialog and window.urlDialog:IsShown())
        and not (ColorPickerFrame and ColorPickerFrame:IsShown())
    for i, name in ipairs(UISpecialFrames) do
        if name == WINDOW_NAME then
            if not enabled then table.remove(UISpecialFrames, i) end
            return
        end
    end
    if enabled then table.insert(UISpecialFrames, WINDOW_NAME) end
end

local function WatchColorPicker()
    if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow)
        or window.watchedPicker == ColorPickerFrame then return end
    window.watchedPicker = ColorPickerFrame
    ColorPickerFrame:HookScript('OnShow', SyncEscape)
    ColorPickerFrame:HookScript('OnHide', function()
        window.cancelColor = nil
        SyncEscape()
    end)
    -- Clear ownership if another UI reconfigures the shared picker in place.
    hooksecurefunc(ColorPickerFrame, 'SetupColorPickerAndShow', function()
        window.cancelColor = nil
    end)
end

local function CloseTransient()
    if window.urlDialog then window.urlDialog:Hide() end
    if window.activeEditor then window.activeEditor:ClearFocus() end
    local menu = window.openMenu
    if menu then menu:CloseMenu() end
    if window.cancelColor then
        local cancel = window.cancelColor
        window.cancelColor = nil
        cancel()
        ColorPickerFrame:Hide()
    end
    local owner = GameTooltip and GameTooltip:GetOwner()
    while owner do
        if owner == window then GameTooltip:Hide(); break end
        owner = owner:GetParent()
    end
end

local function NewPage(entry)
    local page = CreateFrame('Frame', nil, window.content)
    page:Hide()
    local layout = NewLayout(page, UI.padding, UI.gap)
    page.moduleKey = entry.key
    if entry.description then
        layout:Text(entry.name, UI.titleFont)
        layout:Text(entry.description)
    end
    local refreshers = {}
    function page:Reflow()
        if window.pages[window.activeKey] == self then Relayout() end
    end
    function page:Watch(setting, refresh)
        refreshers[setting] = refreshers[setting] or {}
        table.insert(refreshers[setting], refresh)
    end
    function page:Refresh(setting)
        if setting then
            for _, refresh in ipairs(refreshers[setting] or {}) do refresh(setting) end
        else
            for _, callbacks in pairs(refreshers) do
                for _, refresh in ipairs(callbacks) do refresh() end
            end
        end
    end
    function page:TrackEditor(edit)
        edit:HookScript('OnEditFocusGained', function()
            window.activeEditor = edit
            SyncEscape()
        end)
        edit:HookScript('OnEditFocusLost', function()
            if window.activeEditor == edit then window.activeEditor = nil end
            SyncEscape()
        end)
    end

    function page:TrackDropdown(dropdown)
        if not dropdown.RegisterCallback then return end
        dropdown:RegisterCallback('OnMenuOpen', function()
            window.openMenu = dropdown
            SyncEscape()
        end, self)
        dropdown:RegisterCallback('OnMenuClose', function()
            if window.openMenu == dropdown then window.openMenu = nil end
            SyncEscape()
        end, self)
    end

    function page:PickColor(previous, apply)
        local picker = ColorPickerFrame
        if not (picker and picker.SetupColorPickerAndShow) then return end
        WatchColorPicker()
        local function Cancel() apply(previous) end
        picker:SetupColorPickerAndShow({
            r = previous[1], g = previous[2], b = previous[3], hasOpacity = false,
            swatchFunc = function() apply({picker:GetColorRGB()}) end,
            cancelFunc = Cancel,
        })
        if picker:IsShown() then window.cancelColor = Cancel end
        SyncEscape()
    end

    page.layout = layout
    return page
end

function ns:OpenOptionsURL(title, url)
    if not window or not window:IsShown() then self:OpenOptions() end
    local dialog = window.urlDialog
    if not dialog then
        dialog = CreateFrame('Frame', 'zTweaksOptionsURLDialog', window)
        dialog:Hide()
        dialog:SetPoint('CENTER')
        dialog:SetSize(360, 140)
        dialog:SetFrameStrata('DIALOG')
        dialog:EnableMouse(true)
        local border = CreateFrame('Frame', nil, dialog, 'DialogBorderTranslucentTemplate')
        border:SetAllPoints(dialog)
        dialog.title = dialog:CreateFontString(nil, 'OVERLAY', UI.titleFont)
        dialog.title:SetPoint('TOP', 0, -16)
        local instruction = dialog:CreateFontString(nil, 'OVERLAY', UI.labelFont)
        instruction:SetPoint('TOP', dialog.title, 'BOTTOM', 0, -8)
        instruction:SetText('Press Ctrl+C to copy the project URL.')
        local input = UI.CreateEditBox(dialog, nil, 310)
        input:SetPoint('TOP', instruction, 'BOTTOM', 0, -8)
        local close = UI.CreateButton(dialog, nil, 'Close', 100, function() dialog:Hide() end)
        close:SetPoint('BOTTOM', 0, 12)
        input:SetScript('OnEnterPressed', function() dialog:Hide() end)
        input:SetScript('OnEscapePressed', function() dialog:Hide() end)
        dialog:SetScript('OnHide', function()
            input:ClearFocus()
            -- Restore the main window's Escape handler after Blizzard closes special frames.
            C_Timer.After(0, SyncEscape)
        end)
        dialog.input = input
        window.urlDialog = dialog
        if UISpecialFrames then table.insert(UISpecialFrames, dialog:GetName()) end
    end
    dialog.title:SetText(title)
    dialog.input:SetText(url)
    dialog:Show()
    dialog:Raise()
    SyncEscape()
    dialog.input:SetFocus()
    dialog.input:HighlightText()
end

local projects = {
    GnomishVendorShrinker = 'https://www.curseforge.com/wow/addons/gnomishvendorshrinker',
    FriendGroups = 'https://www.curseforge.com/wow/addons/friendgroups',
    XLoot = 'https://www.curseforge.com/wow/addons/xloot',
    ElvUI = 'https://tukui.org/elvui',
    LootPop = 'https://www.curseforge.com/wow/addons/lootpop',
    BetterGroupLoot = 'https://www.curseforge.com/wow/addons/bettergrouploot',
    RPGLootFeed = 'https://www.curseforge.com/wow/addons/rpglootfeed',
    ['Waylaid Costs'] = 'https://www.curseforge.com/wow/addons/waylaid-costs',
}
local credits = {
    {'Vendor List', 'Compact, scrollable list layout and search filtering inspired by {GnomishVendorShrinker}, and modern artwork choices inspired by {FriendGroups}.'},
    {'Loot Rolls', 'Heavily inspired by the design and functionality of {XLoot}, {ElvUI}, {LootPop}, and {BetterGroupLoot}.'},
    {'Loot Feed', 'Inspired by the loot notification systems of {RPGLootFeed} and {LootPop}, with a focus on simplicity and native presentation.'},
    {'Waylaid Costs', 'Inspired by {Waylaid Costs} and its approach to estimating the material costs of Waylaid Crates.'},
}

local function AddProjectLinks(layout, text)
    local html = CreateFrame('SimpleHTML', nil, layout.parent)
    html:SetFontObject('p', GameFontHighlightSmall)
    html:SetTextColor('p', UI.muted, UI.muted, UI.muted)
    html:EnableMouse(true)
    html:SetHyperlinksEnabled(true)
    html:SetHyperlinkFormat('|cff80bfff|H%s|h%s|h|r')
    local markup = text:gsub('{(.-)}', function(name)
        return ('<a href="zTweaksCredit:%s">%s</a>'):format(name:gsub(' ', '_'), name)
    end)
    markup = '<html><body><p>' .. markup .. '</p></body></html>'
    local function Project(link)
        if not html:IsVisible() or not window.content:IsMouseOver() then return end
        local name = link:match('^zTweaksCredit:(.+)$')
        if name then name = name:gsub('_', ' ') end
        if projects[name] then return name, projects[name] end
    end
    html:SetScript('OnHyperlinkEnter', function(self, link)
        local name = Project(link)
        if not name then return end
        GameTooltip:SetOwner(self, 'ANCHOR_CURSOR')
        GameTooltip:SetText(name)
        GameTooltip:AddLine('Click to copy project URL', 1, 1, 1)
        GameTooltip:Show()
    end)
    local function HideTooltip()
        if GameTooltip:IsOwned(html) then GameTooltip:Hide() end
    end
    html:SetScript('OnHyperlinkLeave', HideTooltip)
    html:SetScript('OnHide', HideTooltip)
    html:SetScript('OnHyperlinkClick', function(_, link)
        local name, url = Project(link)
        if url then HideTooltip(); ns:OpenOptionsURL(name, url) end
    end)
    local lastWidth
    layout:Add(html, function(width)
        if width ~= lastWidth then
            lastWidth = width
            html:SetText(markup)
        end
        return math.max(1, html:GetContentHeight())
    end)
end

local overview = {key = 'overview', name = 'Welcome'}

local function BuildOverview(page)
    local layout = page.layout
    local versionAPI = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = versionAPI and versionAPI(ns.name, 'Version')
    local title = layout:Text('zTweaks', UI.titleFont, 'CENTER')
    title:SetFont('Fonts\\MORPHEUS.TTF', 38)
    title:SetShadowColor(0, 0, 0, .8)
    title:SetShadowOffset(1, -2)
    if version and version ~= '' then layout:Text('Version ' .. version, UI.noteFont, 'CENTER') end

    local ornament = CreateFrame('Frame', nil, page)
    local rule = Rule(ornament)
    rule:SetPoint('CENTER')
    rule:SetSize(160, 1)
    layout:Add(ornament, 9)
    local intro = CreateFrame('Frame', nil, page)
    local description = intro:CreateFontString(nil, 'ARTWORK', UI.labelFont)
    description:SetPoint('TOP')
    description:SetJustifyH('CENTER')
    description:SetWordWrap(true)
    description:SetTextColor(UI.muted, UI.muted, UI.muted)
    description:SetText('A collection of lightweight, independently configurable quality-of-life improvements for World of Warcraft Forever, with an emphasis on performance, customization and preserving the native interface.')
    layout:Add(intro, function(width)
        description:SetWidth(math.min(410, width))
        return description:GetStringHeight() + 8
    end)

    layout:Heading('Getting Started')
    layout:Text('Choose a module on the left to configure it. A gold glow along the right edge indicates that a module is enabled. Settings apply live while you play.')
    layout:Heading('Credits & Inspirations')
    layout:Text('Thanks to the addon developers whose work inspired the features, functionality and visual design of zTweaks.')
    for _, credit in ipairs(credits) do
        layout:Add(CreateFrame('Frame', nil, page), 1)
        layout:Text(credit[1], 'GameFontNormalSmall')
        AddProjectLinks(layout, credit[2])
    end
    layout:Text('Native interface artwork and controls by Blizzard Entertainment.')
end

local function RefreshNavigation()
    for key, row in pairs(window.navigation) do
        row.selected:SetShown(key == window.activeKey)
        row.hover:SetShown(row.hovered == true and key ~= window.activeKey)
        local settings = key ~= overview.key and ns:GetSettings(key) or nil
        local enabled = settings and settings.enabled == true or false
        if key == 'miscTweaks' and settings
            and (settings.auctionSaleSoundEnabled == true or settings.auctionatorAutoscanEnabled == true) then
            enabled = true
        end
        if row.enabledGlow then row.enabledGlow:SetShown(enabled) end
        if row.label and key ~= overview.key then
            row.label:SetAlpha(enabled and 1 or SIDEBAR_DISABLED_LABEL_ALPHA)
        end
    end
    window.scope:SetText(ns:IsCharacterSettings() and 'Scope: This character' or 'Scope: Account-wide')
end

Relayout = function()
    if not window:IsShown() then return end
    local width = window:GetWidth()
    local sidebarWidth = math.min(SIDEBAR_WIDTH, math.floor(width / 3))
    window.content:ClearAllPoints()
    window.content:SetPoint('TOPLEFT', window, 'TOPLEFT', sidebarWidth + 26, -36)
    window.content:SetPoint('BOTTOMRIGHT', window, 'BOTTOMRIGHT', -34, 51)
    window.sidebarInset:SetWidth(sidebarWidth + 6)
    local rowCount = #window.sidebarLayout.rows
    local listHeight = rowCount * (SIDEBAR_ROW_HEIGHT + SIDEBAR_ROW_GAP) - SIDEBAR_ROW_GAP
    local gutter = listHeight > window.sidebar:GetHeight() and SCROLLBAR_SPACE or 2
    local listWidth = sidebarWidth - gutter
    window.sidebar:SetWidth(listWidth)
    LayoutViewport(window.sidebar, window.sidebarLayout, window.sidebar:GetVerticalScroll(), listWidth)
    local page = window.pages[window.activeKey]
    if page then
        LayoutViewport(window.content, page.layout, window.content:GetVerticalScroll(), width - sidebarWidth - 60)
    end
end

local function SelectPage(entry)
    local previous = window.pages[window.activeKey]
    if previous and window.activeKey ~= entry.key then
        previous.offset = window.content:GetVerticalScroll()
        CloseTransient()
        previous:Hide()
    end

    local page = window.pages[entry.key]
    if not page then
        page = NewPage(entry)
        local build = entry.key == overview.key and BuildOverview or builders[entry.key]
        build(page)
        window.pages[entry.key] = page
    end
    local offset = previous == page and window.content:GetVerticalScroll() or page.offset or 0
    window.activeKey = entry.key
    if previous ~= page then window.content:SetScrollChild(page) end
    if page.Refresh then page:Refresh() end
    Relayout()
    page:Show()
    RefreshNavigation()
    window.content:SetVerticalScroll(Clamp(offset, 0, window.content:GetVerticalScrollRange()))
end

local function AddNavigation(entry)
    local row = CreateFrame('Button', nil, window.sidebarLayout.parent)
    local card, mask = Artwork.CreateCard(row, 0, 0, SIDEBAR_ROW_HEIGHT)
    local shade = SIDEBAR_SHADES[#window.sidebarLayout.rows % 2 + 1]
    local tint = row:CreateTexture(nil, 'BACKGROUND', nil, -1)
    tint:SetAllPoints(card)
    tint:SetColorTexture(shade[1], shade[1], shade[1], shade[2])
    tint:AddMaskTexture(mask)
    row.selected = Artwork.CreateSelected(row, card)
    row.hover = Artwork.CreateHover(row, card, SIDEBAR_HOVER_ALPHA, true)
    row:SetScript('OnEnter', function(self)
        self.hovered = true
        self.hover:SetShown(window.activeKey ~= entry.key)
    end)
    row:SetScript('OnLeave', function(self)
        self.hovered = nil
        self.hover:Hide()
    end)
    row:SetScript('OnHide', row:GetScript('OnLeave'))
    local label = row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    local fontPath, fontSize, fontFlags
    if GameFontHighlightSmall then fontPath, fontSize, fontFlags = GameFontHighlightSmall:GetFont() end
    label:SetFont(fontPath or STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF', (fontSize or 12) + 2, fontFlags)
    label:SetPoint('LEFT', row, 'LEFT', 8, 0)
    local newBadge = entry.newBadgeId and ns:CreateNewBadge(row, entry.newBadgeId)
    if newBadge then
        newBadge:SetPoint('RIGHT', row, 'RIGHT', -4, 0)
        row.newBadge = newBadge
        label:SetPoint('RIGHT', newBadge, 'LEFT', -2, 0)
    else
        label:SetPoint('RIGHT', row, 'RIGHT', -16, 0)
    end
    label:SetJustifyH('LEFT')
    label:SetWordWrap(false)
    label:SetText(entry.name)
    row.label = label
    if entry.key ~= overview.key then
        local glow = Artwork.CreateEdgeGlow(row, mask)
        local r, g, b = unpack(SIDEBAR_GLOW_COLOR)
        glow:SetColorTexture(r, g, b, 1)
        glow:SetAlpha(SIDEBAR_GLOW_ALPHA)
        glow:SetSize(SIDEBAR_GLOW_WIDTH, SIDEBAR_ROW_HEIGHT)
        -- The rotated atlas has transparent padding, so let its mask reach past the card edge.
        glow:SetPoint('CENTER', card, 'RIGHT', -SIDEBAR_ROW_HEIGHT * .28, 0)
        row.enabledGlow = glow
    end
    row:SetScript('OnClick', function() ns:OpenOptions(entry.key) end)
    window.navigation[entry.key] = row
    window.sidebarLayout:Add(row, SIDEBAR_ROW_HEIGHT)
end

local function CreateWindow()
    window = CreateFrame('Frame', WINDOW_NAME, UIParent, 'PortraitFrameTemplate')
    local frame = window
    frame:Hide()
    frame:SetFrameStrata('HIGH')
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetClampedToScreen(true)
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(frame) end
    if frame.SetTitle then frame:SetTitle('zTweaks')
    else frame.TitleText:SetText('zTweaks') end
    frame.CloseButton:SetScript('OnClick', function() frame:Hide() end)

    local function Inset()
        local panel = CreateFrame('Frame', nil, frame, 'InsetFrameTemplate4')
        panel:SetFrameLevel(frame:GetFrameLevel() + 1)
        local background = panel:CreateTexture(nil, 'BACKGROUND')
        background:SetPoint('TOPLEFT', panel, 'TOPLEFT', 1, -1)
        background:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', -1, 1)
        -- Texture Atlas Viewer dims the marble already drawn by PortraitFrameTemplate.
        background:SetColorTexture(0, 0, 0, .5)
        return panel
    end

    local sidebarInset = Inset()
    sidebarInset:SetPoint('TOPLEFT', frame, 'TOPLEFT', 6, -26)
    sidebarInset:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 6, 43)
    frame.sidebarInset = sidebarInset
    local contentInset = Inset()
    contentInset:SetPoint('TOPLEFT', sidebarInset, 'TOPRIGHT', 4, 0)
    contentInset:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -6, 43)

    local function StopMovement()
        if not frame.moving then return end
        frame:StopMovingOrSizing()
        frame.moving = nil
        SaveGeometry(frame)
    end

    local title = CreateFrame('Frame', nil, frame)
    title:SetPoint('TOPLEFT', frame, 'TOPLEFT', 6, 0)
    title:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -28, 0)
    title:SetHeight(24)
    title:EnableMouse(true)
    title:RegisterForDrag('LeftButton')
    title:SetScript('OnDragStart', function()
        frame:Raise()
        frame.moving = true
        frame:StartMoving()
    end)
    title:SetScript('OnDragStop', StopMovement)

    local resize = CreateFrame('Button', nil, frame)
    resize:SetSize(16, 16)
    resize:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -4, 4)
    resize:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
    resize:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight')
    resize:SetPushedTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down')
    resize:SetScript('OnMouseDown', function(_, button)
        if button ~= 'LeftButton' then return end
        frame:Raise()
        frame.moving = true
        frame:StartSizing('BOTTOMRIGHT')
    end)
    resize:SetScript('OnMouseUp', StopMovement)

    frame.sidebar = NewViewport(frame, 'zTweaksOptionsNavigationScroll', 10, 34)
    frame.sidebar:ClearAllPoints()
    frame.sidebar:SetPoint('TOPLEFT', frame, 'TOPLEFT', 10, -36)
    frame.sidebar:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 10, 51)
    local nav = CreateFrame('Frame', nil, frame.sidebar)
    frame.sidebarLayout = NewLayout(nav, 0, SIDEBAR_ROW_GAP)
    frame.sidebar:SetScrollChild(nav)
    frame.content = NewViewport(frame, 'zTweaksOptionsContentScroll', SIDEBAR_WIDTH + 26, 34)
    frame.sidebar:SetFrameLevel(sidebarInset:GetFrameLevel() + 1)
    frame.content:SetFrameLevel(contentInset:GetFrameLevel() + 1)
    frame.navigation, frame.pages = {}, {}
    AddNavigation(overview)
    for _, entry in ipairs(modules) do AddNavigation(entry) end

    local line = Rule(frame)
    line:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 10, 43)
    line:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -10, 43)
    line:SetHeight(1)
    local scope = CreateFrame('Button', 'zTweaksSettingsScopeButton', frame, 'UIPanelButtonTemplate')
    scope:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 12, 12)
    scope:SetSize(170, 24)
    frame.scope = scope
    local note = frame:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
    note:SetPoint('LEFT', scope, 'RIGHT', 10, 0)
    note:SetPoint('RIGHT', frame, 'RIGHT', -28, 0)
    note:SetJustifyH('LEFT')
    note:SetText('Switching scope reloads the UI.')
    scope:SetScript('OnClick', function()
        if not ns:SetCharacterSettings(not ns:IsCharacterSettings()) then
            note:SetText('|cffff5555Cannot switch scope during combat or without ReloadUI.|r')
        end
    end)

    frame:SetScript('OnSizeChanged', Relayout)
    frame:SetScript('OnEvent', function()
        StopMovement()
        RestoreGeometry(frame)
        Relayout()
    end)
    frame:SetScript('OnHide', function()
        StopMovement()
        SyncEscape()
        CloseTransient()
        frame:UnregisterEvent('DISPLAY_SIZE_CHANGED')
        frame:UnregisterEvent('UI_SCALE_CHANGED')
    end)
    frame:SetScript('OnShow', function()
        note:SetText('Switching scope reloads the UI.')
        frame:RegisterEvent('DISPLAY_SIZE_CHANGED')
        frame:RegisterEvent('UI_SCALE_CHANGED')
        WatchColorPicker()
        SyncEscape()
    end)
    return frame
end

function ns:OpenOptions(key)
    local entry = modulesByKey[key]
    if key and key ~= overview.key and not entry then return false end
    if not entry and not key then
        -- Keep the page in memory while this UI session is active, but don't
        -- restore a page from SavedVariables after a reload or fresh login.
        local last = window and window.activeKey
        entry = builders[last] and modulesByKey[last]
    end
    local frame = window or CreateWindow()
    if not frame:IsShown() then RestoreGeometry(frame) end
    frame:Show()
    SelectPage(entry or overview)
    frame:Raise()
    return true
end

function ns:ToggleOptions()
    if window and window:IsShown() then window:Hide()
    else self:OpenOptions() end
end

function ns:OpenOptionsCommand(command)
    if command == 'overview' or command == 'welcome' then return self:OpenOptions('overview') end
    for _, entry in ipairs(modules) do
        if command == entry.key:lower() or command == entry.name:lower() then
            return self:OpenOptions(entry.key)
        end
    end
    return false
end

function ns:RefreshOptionsState(key, setting)
    if not (window and window:IsShown()) then return end
    if setting == 'enabled' or (key == 'miscTweaks'
        and (setting == 'auctionSaleSoundEnabled' or setting == 'auctionatorAutoscanEnabled')) then
        RefreshNavigation()
    end
    local page = window.pages[window.activeKey]
    if page and page.Refresh and window.activeKey == key then
        page:Refresh(setting)
    end
end
