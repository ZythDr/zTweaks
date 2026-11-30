-- LootPop roll bars: compact Need / Greed / Disenchant / Pass bars in place of
-- the game's loot roll popups. Each bar has the item (hover for its tooltip,
-- shift-click to link it), the name in its quality colour, BoP when it binds
-- on pickup, and a timer. Buttons you can't use are greyed out, and their
-- tooltip says why.
--
-- The game's popups are kept from opening by taking START_LOOT_ROLL away from
-- the frames that open them (UIParent on this client). Nothing else of
-- Blizzard's is touched, so the Bind on Pickup confirmation still appears.
-- Adapted from the installed LootPop 1.5 roll implementation (Mathias).
-- Kept self-contained: no LootPop, feed, reminder or win-toast dependency.
local _, ns = ...
local Rolls = {}
ns.LootRolls = Rolls
local defaults = {
    enabled = false,
    previewEnabled = false,
    style = 1,
    fixedSlots = false,
    rollScale = 1,
    rollWidth = 320,
    rollGrow = "UP",
    rollStrata = "HIGH",
    positions = {},
}
local Styles = ns.LootRollStyles
local defaultPosition = {point = "BOTTOM", x = 0, y = 300}
local FRAME_STRATA = {'BACKGROUND', 'LOW', 'MEDIUM', 'HIGH', 'DIALOG', 'FULLSCREEN', 'FULLSCREEN_DIALOG', 'TOOLTIP'}
local FRAME_STRATA_INDEX, FRAME_STRATA_OPTIONS = {}, {
    {text = 'Background', value = 'BACKGROUND'},
    {text = 'Low', value = 'LOW'},
    {text = 'Medium', value = 'MEDIUM'},
    {text = 'High', value = 'HIGH'},
    {text = 'Dialog', value = 'DIALOG'},
    {text = 'Fullscreen', value = 'FULLSCREEN'},
    {text = 'Fullscreen Dialog', value = 'FULLSCREEN_DIALOG'},
    {text = 'Tooltip', value = 'TOOLTIP'},
}
for index, strata in ipairs(FRAME_STRATA) do FRAME_STRATA_INDEX[strata] = index end
local W = {fontFeedSmall = "GameFontHighlightSmall", fontFeed = "GameFontHighlight"}
local function SetThinOutline(fontString, sizeIncrease)
    local path, size = fontString:GetFont()
    if path and size then fontString:SetFont(path, size + sizeIncrease, "OUTLINE") end
end
local function Plain(value, kind)
    if issecretvalue and issecretvalue(value) then return nil end
    if kind and type(value) ~= kind then return nil end
    return value
end
local function Flag(value) return Plain(value) and value ~= 0 and true or false end
local function Say(text) print("|cffffd100zTweaks:|r " .. text) end
local function QualityColor(quality)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- Compile Blizzard's localized format, including positional placeholders.
local formats = {}
local function MatchFormat(key, text)
    local fmt = _G[key]
    if type(fmt) ~= "string" or fmt == "" then return end
    local c = formats[fmt]
    if not c then
        local parts, order, offset, index = {}, {}, 1, 0
        while true do
            local first, last, pos, kind = fmt:find("%%(%d*)%$?([sd])", offset)
            parts[#parts + 1] = (fmt:sub(offset, first and first - 1 or -1):gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0"))
            if not first then break end
            index = index + 1
            order[index] = tonumber(pos) or index
            parts[#parts + 1] = kind == "d" and "(%d+)" or "(.-)"
            offset = last + 1
        end
        c = {pattern = "^" .. table.concat(parts) .. "$", order = order}
        formats[fmt] = c
    end
    local matches, values = {text:match(c.pattern)}, {}
    for i, value in ipairs(matches) do values[c.order[i]] = value end
    return values[1], values[2]
end
local LOOT_TOAST = "Interface\\LootFrame\\LootToast"
local CONTENT_PADDING = 4
local BAR_H, GAP, BTN = 42 + CONTENT_PADDING * 2, 5, 22
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local function NormalizeRollScale(value)
    value = tonumber(value) or defaults.rollScale
    value = math.floor(value * 10 + 0.5) / 10
    return math.max(0.5, math.min(2, value))
end

local function NormalizeFrameStrata(value)
    return FRAME_STRATA_INDEX[value] and value or defaults.rollStrata
end


local function FormatRollScale(value)
    return ('%.1f'):format(NormalizeRollScale(value))
end

local ROLL_TYPES = {
    { type = 1, key = "need", tex = "Interface\\Buttons\\UI-GroupLoot-Dice", name = NEED or "Need" },
    { type = 2, key = "greed", tex = "Interface\\Buttons\\UI-GroupLoot-Coin", name = GREED or "Greed" },
    { type = 3, key = "disenchant", tex = "Interface\\Buttons\\UI-GroupLoot-DE", name = ROLL_DISENCHANT or "Disenchant" },
    { type = 0, key = "pass", tex = "Interface\\Buttons\\UI-GroupLoot-Pass", name = PASS or "Pass" },
}

local anchor, events
local bars, pool = {}, {} -- bars: shown, oldest first
Rolls.bars = bars
local generation = 0
local historyBindings = {}

local function DB() return Rolls.settings end

------------------------------------------------------------------------------
-- Bars
------------------------------------------------------------------------------
local function ItemEnter(item)
    local b = item.bar
    GameTooltip:SetOwner(item, "ANCHOR_RIGHT")
    if b.test or not (GameTooltip.SetLootRollItem and pcall(GameTooltip.SetLootRollItem, GameTooltip, b.rollID)) then
        GameTooltip:SetText(b.itemName or "")
        if b.test then GameTooltip:AddLine("A test roll.", 1, 1, 1) end
    end
    GameTooltip:Show()
end

local function ItemClick(item)
    local b = item.bar
    if b.test or not GetLootRollItemLink then return end
    local link = Plain(GetLootRollItemLink(b.rollID), "string")
    if not link then return end
    if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
        ChatEdit_InsertLink(link)
    elseif IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then
        DressUpItemLink(link)
    end
end

local function ReasonText(btn)
    if not btn.reason or btn.reason == 0 then return end
    local text = _G["LOOT_ROLL_INELIGIBLE_REASON" .. btn.reason]
    if type(text) ~= "string" then return end
    if text:find("%%") then
        local ok, s = pcall(string.format, text, btn.skill or 0)
        text = ok and s or text
    end
    return text
end

------------------------------------------------------------------------------
-- Who chose what, from the game's chat lines ("Thrall has selected Greed
-- for: [item]"). Shown as a count on each button and listed in its tooltip.
------------------------------------------------------------------------------
local KINDS = { "need", "greed", "disenchant", "pass" }
local KIND_NAMES = { need = NEED or "Need", greed = GREED or "Greed",
    disenchant = ROLL_DISENCHANT or "Disenchant", pass = PASS or "Pass" }

-- Forever names can have two parts ("Jake Bidle"), but UnitName() gives only the first word,
-- while the chat roll lines carry the full name. The full name comes from the GUID.
local function FullName(unit)
    local guid = UnitGUID and Plain(UnitGUID(unit), "string")
    if guid and GetPlayerInfoByGUID then
        local ok, _, _, _, _, _, name = pcall(GetPlayerInfoByGUID, guid)
        name = ok and Plain(name, "string")
        if name and name ~= "" then return name end
    end
    return Plain(UnitName(unit), "string")
end
Rolls._FullName = FullName

local function FirstWord(name) return name and name:match("^(%S+)") end

local function ClassColor(name)
    local ok, _, class = pcall(UnitClass, name)
    class = ok and Plain(class, "string")
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- Group members who haven't chosen yet for bar b.
local function Waiting(b)
    local out = {}
    if not (GetNumGroupMembers and IsInGroup and IsInGroup()) then return out end
    local units = {}
    local n = GetNumGroupMembers()
    if IsInRaid and IsInRaid() then
        for i = 1, n do units[#units + 1] = "raid" .. i end
    else
        units[1] = "player"
        for i = 1, n - 1 do units[#units + 1] = "party" .. i end
    end
    for _, u in ipairs(units) do
        local name = FullName(u)
        if name and not (b.chosenBy and b.chosenBy[name])
            and not (b.chosenFirst and b.chosenFirst[FirstWord(name)]) then
            out[#out + 1] = name
        end
    end
    return out
end

local function PaintCounts(b)
    for key, btn in pairs(b.buttons) do
        local list = b.choices and b.choices[key]
        btn.count:SetText(list and #list > 0 and #list or "")
    end
end

local function Record(b, name, kind)
    b.choices = b.choices or { need = {}, greed = {}, disenchant = {}, pass = {} }
    b.chosenBy = b.chosenBy or {}
    local old = b.chosenBy[name]
    if old == kind then return end
    if not old then
        -- the same player recorded under the other form of the name (own click vs chat line)
        for other, k in pairs(b.chosenBy) do
            if other ~= name and FirstWord(other) == FirstWord(name)
                and (not other:find(" ") or not name:find(" ")) then
                local list = b.choices[k]
                for i = #list, 1, -1 do
                    if list[i] == other then table.remove(list, i) end
                end
                b.chosenBy[other] = nil
                if not name:find(" ") then name = other end
                break
            end
        end
        old = b.chosenBy[name]
        if old == kind then PaintCounts(b) return end
        if old then
            local list = b.choices[old]
            for i = #list, 1, -1 do
                if list[i] == name then table.remove(list, i) end
            end
        end
    end
    if old then
        local list = b.choices[old]
        for i = #list, 1, -1 do
            if list[i] == name then table.remove(list, i) end
        end
    end
    table.insert(b.choices[kind], name)
    b.chosenBy[name] = kind
    b.chosenFirst = b.chosenFirst or {}
    b.chosenFirst[FirstWord(name)] = true
    PaintCounts(b)
end

-- The tooltip's list: the hovered button's choice first, then the others,
-- then who is still choosing.
local function AddChoiceLines(b, first)
    local order = { first }
    for _, k in ipairs(KINDS) do
        if k ~= first then order[#order + 1] = k end
    end
    local any = false
    for _, k in ipairs(order) do
        local list = b.choices and b.choices[k]
        if list and #list > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(KIND_NAMES[k] .. " (" .. #list .. ")", 1, 0.82, 0)
            for _, name in ipairs(list) do GameTooltip:AddLine("  " .. name, ClassColor(name)) end
            any = true
        end
    end
    local waiting = Waiting(b)
    if #waiting > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Still choosing (" .. #waiting .. ")", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("  " .. table.concat(waiting, ", "), 0.6, 0.6, 0.6, true)
    elseif not any then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Nobody has chosen yet.", 0.6, 0.6, 0.6)
    end
end

-- The oldest bar for this item where name hasn't chosen yet (two of the same
-- item can drop at once), else the oldest bar for it.
local function BarForItem(itemID, name)
    local fallback
    for _, b in ipairs(bars) do
        if not b.test and b.itemID == itemID then
            fallback = fallback or b
            if not (b.chosenBy and b.chosenBy[name]) then return b end
        end
    end
    return fallback
end

-- Choices seen before their bar was up (the item info can be a moment late).
local pending = {}
local function TakePending(b)
    local list = b.itemID and pending[b.itemID]
    if not list then return end
    local now = GetTime()
    for _, e in ipairs(list) do
        if now - e.at < 10 then Record(b, e.name, e.kind) end
    end
    pending[b.itemID] = nil
end

-- Yours first: the general "%s passed on: %s" also matches "You passed on: ...".
-- The automatic passes come before the plain ones for the same reason.
local SELF_KEYS = {
    { "LOOT_ROLL_PASSED_SELF_AUTO", "pass" }, { "LOOT_ROLL_NEED_SELF", "need" },
    { "LOOT_ROLL_GREED_SELF", "greed" }, { "LOOT_ROLL_DISENCHANT_SELF", "disenchant" },
    { "LOOT_ROLL_PASSED_SELF", "pass" },
}
local OTHER_KEYS = {
    { "LOOT_ROLL_PASSED_AUTO", "pass" }, { "LOOT_ROLL_PASSED_AUTO_FEMALE", "pass" },
    { "LOOT_ROLL_NEED", "need" }, { "LOOT_ROLL_GREED", "greed" },
    { "LOOT_ROLL_DISENCHANT", "disenchant" }, { "LOOT_ROLL_PASSED", "pass" },
}

local function CleanName(n)
    n = n:gsub("|Hplayer:[^|]*|h%[?(.-)%]?|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return n:match("^[^%-]+") or n -- without the realm
end

local function OnChoiceLine(text)
    local Match = MatchFormat
    if not Match then return end
    local name, item, kind
    for _, k in ipairs(SELF_KEYS) do
        local a = Match(k[1], text)
        if a then
            item, kind, name = a, k[2], FullName("player")
            break
        end
    end
    if not kind then
        for _, k in ipairs(OTHER_KEYS) do
            local a, c = Match(k[1], text)
            if a and c then
                name, item, kind = a, c, k[2]
                break
            end
        end
    end
    if not (kind and name and item) then return end
    local id = tonumber(item:match("item:(%d+)"))
    if not id then return end
    name = CleanName(name)
    local b = BarForItem(id, name)
    if b then
        Record(b, name, kind)
    else
        local now = GetTime()
        for k, list in pairs(pending) do
            if now - list[#list].at > 30 then pending[k] = nil end
        end
        local list = pending[id] or {}
        pending[id] = list
        list[#list + 1] = { name = name, kind = kind, at = now }
    end
end
Rolls._OnChoiceLine = OnChoiceLine

-- Ignore per-drop identifiers, but distinguish random suffixes and bonus variants.
local function RuleKey(rollID)
    local link = GetLootRollItemLink and Plain(GetLootRollItemLink(rollID), "string")
    local item = link and link:match("item:([%d:%-]+)")
    if not item then return end
    local fields = {}
    for field in (item .. ":"):gmatch("([^:]*):") do fields[#fields + 1] = field end
    if not tonumber(fields[1]) then return end
    local parts = {fields[1], tostring(tonumber(fields[7]) or 0)}
    for i = 1, tonumber(fields[13]) or 0 do
        if not tonumber(fields[13 + i]) then return end
        parts[#parts + 1] = fields[13 + i]
    end
    return table.concat(parts, ":")
end

local function ButtonEnter(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:SetText(btn.def.name)
    if not btn.can then
        local why = ReasonText(btn)
        GameTooltip:AddLine(why or "You can't choose this for this item.", 1, 0.3, 0.3, true)
    end
    if btn.can and not btn.bar.test then
        GameTooltip:AddLine("Right-click to roll and remember this choice for this character.", 1, .82, 0, true)
    end
    AddChoiceLines(btn.bar, btn.def.key)
    GameTooltip:Show()
end

-- The chosen button stays bright, the others dim; all stay clickable, so a
-- declined Bind on Pickup confirmation can be answered again.
local function PaintChoice(b)
    for key, btn in pairs(b.buttons) do
        local a = btn.can and 1 or 0.35
        if b.choice and key ~= b.choice and btn.can then a = 0.45 end
        btn:SetAlpha(a)
    end
end

local Remove

local function Dismiss(b)
    if b.exitAt then return end
    if Styles:GetStyle(DB().style) ~= 1 then Remove(b); return end
    b.exitAt = GetTime()
    b.exitAlpha = b:GetAlpha()
    b.timer:SetValue(0)
    b.item:Disable()
    for _, button in pairs(b.buttons) do button:Disable() end
end

local function ButtonClick(btn, mouseButton)
    if not btn.can then return end
    local b = btn.bar
    if b.exitAt then return end
    if b.test then
        if b.editPreview then return end
        Say(("test roll: you chose %s for %s."):format(btn.def.name, b.itemName or "?"))
        Dismiss(b)
        return
    end
    b.rollAttempted = true
    if mouseButton == "RightButton" then
        local key = RuleKey(b.rollID)
        if key then
            Rolls.savedRules[key] = {name = b.itemName, choice = btn.def.key}
            Say(("Saved %s for %s."):format(btn.def.name, b.itemName))
        else
            Say("Item link unavailable. Rolling once without saving.")
        end
    end
    local ok, err = pcall(RollOnLoot, b.rollID, btn.def.type)
    if not ok then Say("RollOnLoot failed: " .. tostring(err)) end
    -- A Bind on Pickup roll asks for confirmation first, which can be declined.
    if ok and not b.bop then
        b.choice = btn.def.key
        PaintChoice(b)
        local me = FullName("player")
        if ok and me then Record(b, me, btn.def.key) end
    end
end

local function BarUpdate(b, elapsed)
    if b.exitAt or b.slideAt or b.enterAt then
        local now = GetTime()
        local y = b.targetY or 0
        if b.slideAt then
            local t = math.min(1, (now - b.slideAt) / .12)
            y = y + (b.fromY - y) * (1 - t)^2
            if t == 1 then b.slideAt = nil end
        end
        if b.exitAt then
            local t = (now - b.exitAt) / .16
            if t >= 1 then Remove(b); return end
            if not DB().fixedSlots then y = y - b.direction * 4 * t end
            b:SetAlpha(b.exitAlpha * (1 - t))
        elseif b.enterAt then
            local t = math.min(1, (now - b.enterAt) / .10)
            b:SetAlpha(t)
            if t == 1 then b.enterAt = nil end
        end
        if y ~= b.drawY then
            b:SetPoint(b.slotPoint, anchor, b.slotPoint, 0, y)
            b.drawY = y
        end
        if b.exitAt then return end
    end
    b.acc = (b.acc or 0) + elapsed
    if b.acc < 0.05 then return end
    b.acc = 0
    local left
    if b.test then
        left = (b.endsAt - GetTime()) * 1000
    else
        left = GetLootRollTimeLeft and Plain(GetLootRollTimeLeft(b.rollID), "number")
    end
    if not left then return end
    left = math.max(0, left)
    b.timer:SetValue(left)
    if left <= 0 then
        b.zeroAt = b.zeroAt or GetTime()
        -- the game cancels an expired roll itself; this only cleans up if it doesn't
        if b.test or Styles:GetStyle(DB().style) == 1 or GetTime() - b.zeroAt > 2 then Dismiss(b) end
    end
end

local function LootTexture(parent, layer, left, right, top, bottom)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetTexture(LOOT_TOAST)
    texture:SetTexCoord(left, right, top, bottom)
    return texture
end

-- GroupLootFrame's neutral 286x76 border, split into corners and edges. Only
-- the edges stretch; the corners scale to edgeSize for compact icon borders.
local function CreateLootBorder(parent, edgeSize, layer, outset)
    edgeSize = edgeSize or 12
    layer = layer or 'BORDER'
    outset = outset or 0
    local u = {1 / 1024, 13 / 1024, 275 / 1024, 287 / 1024}
    local v = {112 / 256, 124 / 256, 176 / 256, 188 / 256}
    local border = {}
    for row = 1, 3 do
        for col = 1, 3 do
            if row ~= 2 or col ~= 2 then
                local piece = LootTexture(parent, layer, u[col], u[col + 1], v[row], v[row + 1])
                if row ~= 2 and col ~= 2 then
                    local point = (row == 1 and 'TOP' or 'BOTTOM') .. (col == 1 and 'LEFT' or 'RIGHT')
                    local x = col == 1 and -outset or outset
                    local y = row == 1 and outset or -outset
                    piece:SetSize(edgeSize, edgeSize)
                    piece:SetPoint(point, parent, point, x, y)
                elseif col == 2 then
                    local edge = row == 1 and 'TOP' or 'BOTTOM'
                    piece:SetHeight(edgeSize)
                    local y = row == 1 and outset or -outset
                    piece:SetPoint(edge .. 'LEFT', parent, edge .. 'LEFT', edgeSize - outset, y)
                    piece:SetPoint(edge .. 'RIGHT', parent, edge .. 'RIGHT', outset - edgeSize, y)
                else
                    local edge = col == 1 and 'LEFT' or 'RIGHT'
                    local x = col == 1 and -outset or outset
                    piece:SetWidth(edgeSize)
                    piece:SetPoint('TOP' .. edge, parent, 'TOP' .. edge, x, outset - edgeSize)
                    piece:SetPoint('BOTTOM' .. edge, parent, 'BOTTOM' .. edge, x, edgeSize - outset)
                end
                border[#border + 1] = piece
            end
        end
    end
    return border
end

local function NewBar()
    local b = CreateFrame("Frame", nil, anchor)
    b:SetHeight(BAR_H)
    -- Sample the plain right-hand panel of LootFrame-Background, excluding
    -- its baked-in icon/name/timer wells. Those are laid out independently.
    b.background = LootTexture(b, 'BACKGROUND', 490 / 1024, 550 / 1024, 91 / 256, 125 / 256)
    b.background:SetPoint('TOPLEFT', 3, -3)
    b.background:SetPoint('BOTTOMRIGHT', -3, 3)
    b.border = CreateLootBorder(b)

    local content = CreateFrame('Frame', nil, b)
    b.content = content
    content:SetPoint('TOPLEFT', b, 'TOPLEFT', CONTENT_PADDING, -CONTENT_PADDING)
    content:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', -CONTENT_PADDING, CONTENT_PADDING)

    local item = CreateFrame("Button", nil, content)
    item:SetSize(28, 28)
    item:SetPoint("LEFT", content, "LEFT", 7, 0)
    item.bar = b
    item:RegisterForClicks("LeftButtonUp")
    item:SetScript("OnEnter", ItemEnter)
    item:SetScript("OnLeave", function() GameTooltip:Hide() end)
    item:SetScript("OnClick", ItemClick)
    b.item = item
    b.icon = item:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(item)
    -- Crop the baked-in icon rim; the separate quality frame supplies the border.
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- Reuse the loot-toast frame for the icon with a 10px edge so its
    -- quality edge has comparable visual weight to the timer border.
    b.edge = CreateLootBorder(item, 10, 'OVERLAY', 4)
    b.buttons = {}
    local prev
    for i = #ROLL_TYPES, 1, -1 do -- right to left, Pass outermost
        local def = ROLL_TYPES[i]
        local btn = CreateFrame("Button", nil, content)
        btn:SetSize(BTN, BTN)
        if prev then
            btn:SetPoint("RIGHT", prev, "LEFT", -5, 0)
        else
            btn:SetPoint("RIGHT", content, "RIGHT", -8, 0)
        end
        btn:SetNormalTexture(def.tex .. "-Up")
        btn:SetPushedTexture(def.tex .. "-Down")
        btn:SetHighlightTexture(def.tex .. "-Highlight", "ADD")
        -- Retail's dice, coin and red Pass artwork when this client has it.
        -- Disenchant retains its own icon; it is not a Transmog choice.
        local atlas = 'lootroll-toast-icon-' .. def.key
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas .. '-up')
            and C_Texture.GetAtlasInfo(atlas .. '-down') and C_Texture.GetAtlasInfo(atlas .. '-highlight') then
            btn:GetNormalTexture():SetAtlas(atlas .. '-up')
            btn:GetPushedTexture():SetAtlas(atlas .. '-down')
            btn:GetHighlightTexture():SetAtlas(atlas .. '-highlight')
        end
        btn:SetMotionScriptsWhileDisabled(true)
        btn.def, btn.bar = def, b
        btn:SetScript("OnEnter", ButtonEnter)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:SetScript("OnClick", ButtonClick)
        -- how many in the group chose this
        btn.count = btn:CreateFontString(nil, "OVERLAY")
        btn.count:SetFontObject(W.fontFeedSmall)
        SetThinOutline(btn.count, 1)
        btn.count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)
        b.buttons[def.key] = btn
        prev = btn
    end

    b.nameWell = CreateFrame('Frame', nil, content)
    local controlsInset = #ROLL_TYPES * BTN + (#ROLL_TYPES - 1) * 5 + 16
    b.nameWell:SetPoint('TOPLEFT', content, 'TOPLEFT', 43, -5)
    b.nameWell:SetPoint('BOTTOMRIGHT', content, 'BOTTOMRIGHT', -controlsInset, 16)
    -- SmallItemNameBorder: Blizzard's inset three-piece name panel.
    b.nameLeft = LootTexture(b.nameWell, 'BACKGROUND', .79101563, .80664063, .57421875, .69921875)
    b.nameLeft:SetWidth(12)
    b.nameLeft:SetPoint('TOPLEFT'); b.nameLeft:SetPoint('BOTTOMLEFT')
    b.nameRight = LootTexture(b.nameWell, 'BACKGROUND', .73242188, .74804688, .80859375, .93359375)
    b.nameRight:SetWidth(12)
    b.nameRight:SetPoint('TOPRIGHT'); b.nameRight:SetPoint('BOTTOMRIGHT')
    b.nameMiddle = LootTexture(b.nameWell, 'BACKGROUND', .75, .764648438, .80859375, .93359375)
    b.nameMiddle:SetPoint('TOPLEFT', b.nameLeft, 'TOPRIGHT')
    b.nameMiddle:SetPoint('BOTTOMRIGHT', b.nameRight, 'BOTTOMLEFT')

    b.bind = b.nameWell:CreateFontString(nil, "OVERLAY")
    b.bind:SetFontObject(W.fontFeedSmall)
    SetThinOutline(b.bind, 1)
    b.bind:SetPoint("RIGHT", b.nameWell, "RIGHT", -5, 0)
    b.name = b.nameWell:CreateFontString(nil, "OVERLAY")
    b.name:SetFontObject(W.fontFeed)
    SetThinOutline(b.name, 1)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.name:SetPoint("LEFT", b.nameWell, "LEFT", 6, 0)
    b.name:SetPoint("RIGHT", b.bind, "LEFT", -4, 0)
    b.name:SetHeight(18)

    b.timerWell = CreateFrame('Frame', nil, content, 'BackdropTemplate')
    -- The compact icon occupies the full content height. Keep the timer
    -- below the name, clear of both that icon and the outer bottom bevel.
    b.timerWell:SetPoint('BOTTOMLEFT', content, 'BOTTOMLEFT', 43, 6)
    b.timerWell:SetPoint('BOTTOMRIGHT', content, 'BOTTOMRIGHT', -controlsInset, 6)
    b.timerWell:SetHeight(8)
    b.timerWell:SetBackdrop({bgFile = 'Interface\\Buttons\\WHITE8x8', edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border', edgeSize = 8})
    b.timerWell:SetBackdropColor(0, 0, 0, 1)
    b.timerWell:SetBackdropBorderColor(.35, .35, .35, 1)
    b.timerBorder = CreateFrame('Frame', nil, b, 'BackdropTemplate')
    b.timer = CreateFrame("StatusBar", nil, b.timerWell)
    b.timer:SetStatusBarTexture('Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar')
    b.timer:SetPoint('TOPLEFT', b.timerWell, 'TOPLEFT', 1, -1)
    b.timer:SetPoint('BOTTOMRIGHT', b.timerWell, 'BOTTOMRIGHT', -1, 1)
    b.timer.bg = b.timer:CreateTexture(nil, "BACKGROUND")
    b.timer.bg:SetAllPoints(b.timer)
    b.timer.bg:SetColorTexture(0, 0, 0, 1)

    b:SetScript("OnUpdate", BarUpdate)
    return b
end

local function SetButton(btn, can, reason, skill)
    btn.can, btn.reason, btn.skill = can, reason, skill
    local t = btn:GetNormalTexture()
    if t and t.SetDesaturated then t:SetDesaturated(not can) end
    btn:SetEnabled(can)
end

function Rolls:RaiseEditModeSelection()
    if not self.editing then return end
    local lib = ns.LibEditMode
    local selection = lib and lib.frameSelections and lib.frameSelections[anchor]
    if not selection then return end
    local highest = anchor:GetFrameLevel()
    local function Visit(frame)
        highest = math.max(highest, frame:GetFrameLevel() or 0)
        for _, child in ipairs({frame:GetChildren()}) do Visit(child) end
    end
    for _, bar in ipairs(bars) do Visit(bar) end
    selection:SetFrameStrata('HIGH')
    selection:SetFrameLevel(highest + 1)
end

local function Layout()
    local db = DB()
    local height = Styles:GetHeight(db.style)
    anchor:SetShown(Rolls.settings and Rolls.settings.enabled == true
        and (Rolls.active or Rolls.editing or #bars > 0))
    local used = {}
    if db.fixedSlots then
        for _, bar in ipairs(bars) do
            if bar.slot ~= nil then used[bar.slot] = true end
        end
    end
    anchor:SetHeight((db.fixedSlots and 4 or math.max(4, #bars)) * (height + GAP) - GAP)
    for i, b in ipairs(bars) do
        b:SetWidth(db.rollWidth + CONTENT_PADDING * 2)
        local direction = db.rollGrow == "UP" and 1 or -1
        local point = direction == 1 and "BOTTOMLEFT" or "TOPLEFT"
        local animate = Styles:GetStyle(db.style) == 1
        local slot = i - 1
        if db.fixedSlots then
            if b.slot == nil then
                slot = 0
                while used[slot] do slot = slot + 1 end
                used[slot] = true
            else
                slot = b.slot
            end
        end
        b.slot = slot
        local target = direction * slot * (height + GAP)
        if b.slotPoint ~= point then
            b:ClearAllPoints()
            b.drawY, b.targetY = nil, nil
        end
        if animate and db.fixedSlots then
            b.slideAt, b.drawY = nil, target
            if b.fresh then b.enterAt = GetTime(); b:SetAlpha(0) end
        elseif animate and b.targetY ~= target then
            b.fromY = b.drawY or (target + direction * 4)
            b.slideAt = GetTime()
            if b.fresh then
                b.enterAt = b.slideAt
                b:SetAlpha(0)
            end
            b.drawY = b.fromY
        elseif not animate then
            b.enterAt, b.slideAt = nil, nil
            b:SetAlpha(1)
            b.drawY = target
        end
        b.slotPoint, b.direction, b.targetY = point, direction, target
        b.fresh = nil
        b:SetPoint(point, anchor, point, 0, b.drawY)
    end
    Rolls:RaiseEditModeSelection()
end

Remove = function(b)
    for i, x in ipairs(bars) do
        if x == b then table.remove(bars, i) break end
    end
    b:Hide()
    b.rollID, b.test, b.choice, b.zeroAt, b.itemName = nil, nil, nil, nil, nil
    b.choices, b.chosenBy, b.itemID, b.chosenFirst = nil, nil, nil, nil
    b.historyKey = nil
    b.editPreview = nil
    pool[#pool + 1] = b
    Layout()
end

local function Acquire()
    local b = table.remove(pool) or NewBar()
    b.slotPoint, b.targetY, b.drawY = nil, nil, nil
    b.exitAt, b.enterAt, b.slideAt = nil, nil, nil
    b.slot, b.rollAttempted = nil, nil
    b.fresh = true
    b:SetAlpha(1)
    b.item:Enable()
    b.acc, b.zeroAt, b.choice = 0, nil, nil
    b.choices, b.chosenBy, b.itemID, b.chosenFirst = nil, nil, nil, nil
    PaintCounts(b)
    return b
end

-- d: icon, name, count, quality, bop, need/greed/de (can), reasons, skill, total (ms)
local function Paint(b, d)
    local r, g, bl = QualityColor(d.quality)
    b.qualityR, b.qualityG, b.qualityB = r, g, bl
    b.icon:SetTexture(d.icon or UNKNOWN_ICON)
    for _, piece in ipairs(b.border) do piece:SetVertexColor(r, g, bl, 1) end
    for _, edge in ipairs(b.edge) do edge:SetVertexColor(r, g, bl, 1) end
    b.name:SetText(d.name)
    b.name:SetTextColor(r, g, bl)
    local bindText = d.bop and "|cffff4d4dBoP|r" or ""
    b.bind:SetText(bindText)
    SetButton(b.buttons.need, d.need, d.reasonNeed)
    SetButton(b.buttons.greed, d.greed, d.reasonGreed)
    SetButton(b.buttons.disenchant, d.de, d.reasonDE, d.skill)
    SetButton(b.buttons.pass, true)
    b.itemName, b.bop = d.name, d.bop
    b.timer:SetMinMaxValues(0, d.total)
    b.timer:SetValue(d.total)
    b.timer:SetStatusBarColor(1, 1, 0)
    PaintChoice(b)
    Styles:Apply(b, DB().style)
end

local function RollData(rollID, rollTime)
    if not GetLootRollItemInfo then return end
    local tex, name, count, quality, bop, canNeed, canGreed, canDE, rNeed, rGreed, rDE, deSkill =
        GetLootRollItemInfo(rollID)
    name = Plain(name, "string")
    if not name then return end
    local total = Plain(rollTime, "number")
    if not total or total <= 0 then
        total = GetLootRollTimeLeft and Plain(GetLootRollTimeLeft(rollID), "number") or 0
    end
    if total <= 0 then total = 60000 end
    return {
        icon = Plain(tex), name = name, quality = Plain(quality, "number") or 1,
        bop = Flag(bop), need = Flag(canNeed), greed = Flag(canGreed), de = Flag(canDE),
        reasonNeed = Plain(rNeed, "number"), reasonGreed = Plain(rGreed, "number"),
        reasonDE = Plain(rDE, "number"), skill = Plain(deSkill, "number"), total = total,
    }
end

local function FindRoll(rollID)
    for _, b in ipairs(bars) do
        if not b.test and b.rollID == rollID then return b end
    end
end

-- Rolls whose end the game has announced, and rolls handed to the game's own popup.
local cancelled, allowed = {}, {}
Rolls.pendingRolls = {}

local function TimeLeft(rollID)
    return GetLootRollTimeLeft and Plain(GetLootRollTimeLeft(rollID), "number") or 0
end

------------------------------------------------------------------------------
-- The game's own popups: kept closed, but used as a last resort
------------------------------------------------------------------------------
local hidden = {} -- frame -> list of { frame, mouse was on }, for frames made invisible

local function BlizzardRollFrames()
    local out, seen = {}, {}
    local c = GroupLootContainer
    if c and type(c.rollFrames) == "table" then
        for _, f in pairs(c.rollFrames) do
            if type(f) == "table" and not seen[f] then seen[f] = true; out[#out + 1] = f end
        end
    end
    for i = 1, 8 do
        local f = _G["GroupLootFrame" .. i]
        if type(f) == "table" and not seen[f] then seen[f] = true; out[#out + 1] = f end
    end
    return out
end

-- Invisible and click-through, without touching its place in the layout.
local function Conceal(f)
    if (f.IsForbidden and f:IsForbidden()) or (f.IsProtected and f:IsProtected()) then return end
    local kids = hidden[f] or {alpha = f:GetAlpha(), states = {}}
    -- the frame and everything in it stops taking clicks (buttons sit a level or two down)
    local function Walk(x, depth)
        if (x.IsForbidden and x:IsForbidden()) or (x.IsProtected and x:IsProtected()) then return end
        if not kids.states[x] then
            kids[#kids + 1] = { x, x:IsMouseEnabled() }
            kids.states[x] = true
        end
        x:EnableMouse(false)
        if depth < 4 then
            for _, c in ipairs({ x:GetChildren() }) do Walk(c, depth + 1) end
        end
    end
    pcall(function()
        Walk(f, 0)
        f:SetAlpha(0)
    end)
    hidden[f] = kids
end

-- Every game roll popup on screen that LootPop didn't hand a roll to.
local function ConcealAll()
    for _, f in ipairs(BlizzardRollFrames()) do
        local ok, shown = pcall(f.IsShown, f)
        local fid = Plain(f.rollID, "number")
        if ok and shown and fid and (FindRoll(fid) or Rolls.pendingRolls[fid]) and not allowed[fid] then
            Conceal(f)
        end
    end
end

-- Undo Conceal: on every frame, or only on ones not showing a roll (idleOnly).
local function Reveal(idleOnly)
    for f, kids in pairs(hidden) do
        if not idleOnly or not f:IsShown() then
            pcall(function()
                for _, k in ipairs(kids) do k[1]:EnableMouse(k[2]) end
                f:SetAlpha(kids.alpha)
            end)
            hidden[f] = nil
        end
    end
end

-- Pending item-info retries and restored rolls both enter through Add.
-- Detach the watcher once its last real roll has left, including cancellation.
local function WatchRolls(watch, elapsed)
    watch.acc = watch.acc + elapsed
    if watch.acc < .2 then return end
    watch.acc = 0
    if not next(Rolls.pendingRolls) then
        local hasRealRoll = false
        for _, bar in ipairs(bars) do
            if not bar.test then hasRealRoll = true; break end
        end
        if not hasRealRoll then
            Reveal(true)
            watch:SetScript('OnUpdate', nil)
            return
        end
    end
    ConcealAll()
end

local function BlizzardShows(rollID)
    for _, f in ipairs(BlizzardRollFrames()) do
        if f:IsShown() and Plain(f.rollID, "number") == rollID then return true end
    end
end

-- Hand a roll to the game's popup so it is never lost.
local function OpenBlizzard(rollID, rollTime)
    allowed[rollID] = true
    Reveal(false)
    if not GroupLootFrame_OpenNewFrame then return end
    local left = TimeLeft(rollID)
    if left <= 0 then left = Plain(rollTime, "number") or 0 end
    local ok, err = pcall(GroupLootFrame_OpenNewFrame, rollID, left)
    if not ok then Say("couldn't open the game's roll popup: " .. tostring(err)) end
    if Rolls.active then ConcealAll() end
end

------------------------------------------------------------------------------
-- Adding bars
------------------------------------------------------------------------------
local function ApplySavedRoll(b, rollID, tries)
    if b.rollID ~= rollID or b.exitAt or b.rollAttempted or not Rolls.active then return end
    local key = RuleKey(rollID)
    if not key and tries < 4 then
        C_Timer.After(.25, function() ApplySavedRoll(b, rollID, tries + 1) end)
        return
    end
    local rule = key and Rolls.savedRules[key]
    local button = rule and b.buttons[rule.choice]
    if button and button.def.key == "disenchant" and not button.can then button = b.buttons.greed end
    if button and button.can then ButtonClick(button) end
end

local Add
Add = function(rollID, rollTime, tries, version, newDrop)
    version = version or generation
    if version ~= generation then return end
    if not (Rolls.active and anchor) or cancelled[rollID] or allowed[rollID] then return end
    tries = tries or 0
    if not Rolls.watch:GetScript('OnUpdate') then
        Rolls.watch.acc = 0
        Rolls.watch:SetScript('OnUpdate', WatchRolls)
    end
    Rolls.pendingRolls[rollID] = true
    local d = RollData(rollID, rollTime)
    if not d then
        -- The item can be a moment late. After a second the game's popup takes it.
        if tries > 0 and TimeLeft(rollID) <= 0 then Rolls.pendingRolls[rollID] = nil; return end
        if tries < 4 then
            C_Timer.After(0.25, function() Add(rollID, rollTime, tries + 1, version, newDrop) end)
        else
            Say("roll " .. rollID .. " had no item info, so the game's popup shows it")
            Rolls.pendingRolls[rollID] = nil
            OpenBlizzard(rollID, rollTime)
        end
        return
    end
    Rolls.pendingRolls[rollID] = nil
    local b = FindRoll(rollID)
    if not b then
        b = Acquire()
        bars[#bars + 1] = b
    end
    b.rollID, b.test = rollID, nil
    Paint(b, d)
    if not b.itemID and GetLootRollItemLink then
        local link = Plain(GetLootRollItemLink(rollID), "string")
        b.itemID = link and tonumber(link:match("item:(%d+)"))
        TakePending(b)
    end
    b:Show()
    Layout()
    if newDrop and next(Rolls.savedRules) then ApplySavedRoll(b, rollID, 0) end
end
Rolls._Add = Add

local function ClearReal()
    for i = #bars, 1, -1 do
        if not bars[i].test then Remove(bars[i]) end
    end
end

------------------------------------------------------------------------------
-- Keeping the game's own popups from opening
------------------------------------------------------------------------------
local taken = {}
local function TakeOver(on)
    if on then
        local frames = { UIParent }
        if GetFramesRegisteredForEvent then
            frames = { GetFramesRegisteredForEvent("START_LOOT_ROLL") }
        end
        for _, f in ipairs(frames) do
            local ok, name = pcall(function() return f:GetName() end)
            if (f == UIParent or (ok and type(name) == "string" and name:find("^GroupLoot")))
                and (not f.IsEventRegistered or f:IsEventRegistered("START_LOOT_ROLL")) then
                if pcall(f.UnregisterEvent, f, "START_LOOT_ROLL") then taken[f] = true end
            end
        end
    else
        for f in pairs(taken) do pcall(f.RegisterEvent, f, "START_LOOT_ROLL") end
        wipe(taken)
    end
end
Rolls._taken = taken

------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------
-- The open rolls. The game returns them as a table; older clients as a list.
local function ActiveRolls()
    if not GetActiveLootRollIDs then return {} end
    local ok, ids = pcall(GetActiveLootRollIDs)
    if not ok then return {} end
    if type(ids) ~= "table" then
        local ok2, list = pcall(function() return { GetActiveLootRollIDs() } end)
        ids = ok2 and list or {}
    end
    return ids
end

local hooked = false
local function HookOpen()
    if hooked or not (hooksecurefunc and GroupLootFrame_OpenNewFrame) then return end
    hooked = true
    -- The game opens its popup here (after a /reload or a loading screen, and
    -- whenever something else still opens it). Hidden on the next frame, not
    -- inside the game's own call, unless LootPop handed the roll over itself.
    hooksecurefunc("GroupLootFrame_OpenNewFrame", function(id)
        if not Rolls.active then return end
        id = Plain(id, "number")
        if id and allowed[id] then return end
        C_Timer.After(0, function() if Rolls.active then ConcealAll() end end)
    end)
end

-- Second source: the game's loot history, which lists each player's roll state for a drop.
-- Used where it exists and is readable; chat lines can be secret inside instances.
local secretLogged = 0
local HISTORY_KIND = { [0] = "need", [1] = "need", [2] = "greed", [3] = "greed", [5] = "pass" }
local function HistoryDrop(encounterID, lootListID)
    if not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
    encounterID, lootListID = Plain(encounterID, "number"), Plain(lootListID, "number")
    if not (encounterID and lootListID) then return end
    local ok, drop = pcall(C_LootHistory.GetSortedInfoForDrop, encounterID, lootListID)
    if not (ok and type(drop) == "table") then return end
    local link = Plain(drop.itemHyperlink, "string")
    local id = link and tonumber(link:match("item:(%d+)"))
    if not id or type(drop.rollInfos) ~= "table" then return end
    -- A history update identifies a drop, not just an item type. Keep its
    -- assignment stable when two copies of the same item are being rolled.
    local key = encounterID .. ':' .. lootListID
    local bar = historyBindings[key] and FindRoll(historyBindings[key])
    if not bar and not historyBindings[key] then
        for _, candidate in ipairs(bars) do
            if not candidate.test and candidate.itemID == id and not candidate.historyKey then
                bar = candidate
                bar.historyKey = key
                historyBindings[key] = bar.rollID
                break
            end
        end
    end
    if not bar then return end
    for _, info in ipairs(drop.rollInfos) do
        local name = Plain(info.playerName, "string")
        local state = Plain(info.state, "number")
        local kind = state and HISTORY_KIND[state]
        if name and kind then
            name = CleanName(name)
            Record(bar, name, kind)
        end
    end

end

local function OnEvent(_, event, ...)
    if event == "START_LOOT_ROLL" then
        local rollID, rollTime = ...
        rollID = Plain(rollID, "number")
        TakeOver(true) -- catches anything that started listening after login
        if rollID then
            cancelled[rollID], allowed[rollID] = nil, nil
            Add(rollID, rollTime, nil, nil, true)
        end
        C_Timer.After(0, function() if Rolls.active then ConcealAll() end end)
    elseif event == "CANCEL_LOOT_ROLL" then
        local rollID = Plain((...), "number")
        if not rollID then return end
        cancelled[rollID] = true
        Rolls.pendingRolls[rollID] = nil
        local b = FindRoll(rollID)
        if b then Dismiss(b) end
    elseif event == "CHAT_MSG_LOOT" then
        local text = Plain((...), "string")
        if text then
            OnChoiceLine(text)
        elseif #bars > 0 and secretLogged < 3 then
            secretLogged = secretLogged + 1
            Say("a loot chat line was unreadable (chat lockdown), roll choices can't be read from chat here")
        end
    elseif event == "LOOT_HISTORY_UPDATE_DROP" then
        HistoryDrop(...)
    elseif event == "CANCEL_ALL_LOOT_ROLLS" then
        generation = generation + 1
        wipe(Rolls.pendingRolls)
        wipe(pending)
        wipe(historyBindings)
        ClearReal()
        Reveal(false)
    elseif event == "ADDON_LOADED" then
        if Rolls:HasConflict() then Rolls:OnSettingsChanged(); return end
        -- The native roll code may load after this addon.
        HookOpen()
        TakeOver(true)
    elseif event == "PLAYER_ENTERING_WORLD" then
        generation = generation + 1
        wipe(Rolls.pendingRolls)
        wipe(cancelled)
        wipe(allowed)
        wipe(pending)
        wipe(historyBindings)
        ClearReal()
        Reveal(false)
        HookOpen()
        TakeOver(true)
        -- rolls still open after a /reload or a loading screen
        for _, id in ipairs(ActiveRolls()) do
            id = Plain(id, "number")
            if id then Add(id) end
        end
    end
end


local SAMPLES = {
    { icon = "Interface\\Icons\\INV_Sword_04", name = "Thornblade", quality = 3, bop = true,
      need = true, greed = true, de = false, reasonDE = 0,
      choices = { need = { "Grokka" }, greed = { "Lyrell", "Tamsin" }, pass = { "Borvak" } } },
    { icon = "Interface\\Icons\\INV_Chest_Leather_09", name = "Ravager's Armor", quality = 2,
      need = false, reasonNeed = 2, greed = true, de = false,
      choices = { greed = { "Grokka" } } },
    { icon = "Interface\\Icons\\INV_Misc_Gem_Emerald_01", name = "Malachite", quality = 2, count = 3,
      need = true, greed = true, de = false },
}

local function ShowSample(i, editPreview)
    local s = SAMPLES[i]
    local b = Acquire()
    local d = {}
    for k, v in pairs(s) do d[k] = v end
    d.total = editPreview and 7800 or (20000 - (i - 1) * 3000)
    b.test, b.rollID = true, nil
    b.editPreview = editPreview
    b.endsAt = GetTime() + d.total / 1000
    Paint(b, d)
    for kind, names in pairs(s.choices or {}) do
        for _, name in ipairs(names) do Record(b, name, kind) end
    end
    bars[#bars + 1] = b
    b:Show()
end

function Rolls.Test()
    if not anchor or not (Rolls.settings and Rolls.settings.enabled == true) then return end
    Rolls.ClearTests(false)
    for i = 1, #SAMPLES do ShowSample(i, false) end
    Layout()
end

function Rolls.Count() return #bars end

function Rolls.ClearTests(editPreview)
    editPreview = editPreview == true
    for i = #bars, 1, -1 do
        if bars[i].test and (bars[i].editPreview == true) == editPreview then Remove(bars[i]) end
    end
    Layout()
end

function Rolls:SetEditMode(editing)
    self.editing = self.settings and self.settings.enabled == true and editing == true
    anchor:SetFrameStrata(self.editing and 'MEDIUM' or self.settings.rollStrata)
    if self.editing then
        self.ClearTests()
    else
        self.testMode = false
    end
    self:RefreshEditModeVisibility()
end

function Rolls:SetTestMode(enabled)
	if not (self.settings and self.settings.enabled == true) then return end
    self.settings.previewEnabled = enabled == true
    self:RefreshEditModeVisibility()
end

function Rolls:RefreshEditModeVisibility()
    local enabled = self.settings and self.settings.enabled == true
    local visible = enabled and (not ns.EditModeVisibility or ns.EditModeVisibility:IsVisible('lootRolls'))
    self.testMode = enabled and self.editing and visible and self.settings.previewEnabled == true
    if self.testMode then
        if not self.previewTicker then
            local index = 0
            local function NextSample()
                if not self.testMode then return end
                local count = 0
                for _, bar in ipairs(bars) do
                    if bar.editPreview then count = count + 1 end
                end
                if count >= #SAMPLES then return end
                index = index % #SAMPLES + 1
                ShowSample(index, true)
                Layout()
            end
            NextSample()
            self.previewTicker = C_Timer.NewTicker(3, NextSample)
        end
    else
        if self.previewTicker then
            self.previewTicker:Cancel()
            self.previewTicker = nil
        end
        self.ClearTests(true)
    end
    Layout()
end

function Rolls:HasConflict()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return loaded and loaded('LootPop') and (not LootPopDB or LootPopDB.rolls ~= false)
end

function Rolls:Place(layout)
    self.layout = layout or self.layout or '__fallback'
    local pos = self.settings.positions[self.layout] or defaultPosition
    anchor:ClearAllPoints()
    anchor:SetPoint(pos.point, UIParent, pos.point, pos.x, pos.y)
end

function Rolls:SetupEditMode()
    if not (self.settings and self.settings.enabled == true) then return false end
    if self.editModeSetup then
        if ns.EditModeVisibility then
            ns.EditModeVisibility:Register('lootRolls', 'Loot Rolls', anchor,
                function() self:RefreshEditModeVisibility() end)
        end
        local lib = ns.LibEditMode
        if lib and lib.IsInEditMode and lib:IsInEditMode() then self:SetEditMode(true) end
        self:RefreshEditModeVisibility()
        return true
    end
    local lib = ns.LibEditMode
    if not (lib and lib.AddFrame and lib.RegisterCallback) then
        -- A usable fallback when Edit Mode is unavailable on a client.
        anchor:SetMovable(true)
        anchor:EnableMouse(true)
        anchor:RegisterForDrag('LeftButton')
        anchor:SetScript('OnDragStart', function()
            if IsShiftKeyDown and IsShiftKeyDown() then anchor:StartMoving() end
        end)
        anchor:SetScript('OnDragStop', function()
            anchor:StopMovingOrSizing()
            local point, _, _, x, y = anchor:GetPoint(1)
            self.settings.positions.__fallback = {point = point, x = x, y = y}
        end)
        self.editModeSetup = true
        return
    end
    lib:AddFrame(anchor, function(_, layout, point, x, y)
        self.layout = layout or '__fallback'
        self.settings.positions[self.layout] = {point = point, x = x, y = y}
    end, {point = defaultPosition.point, x = defaultPosition.x, y = defaultPosition.y}, 'Loot Rolls')
    local selection = lib.frameSelections and lib.frameSelections[anchor]
    if selection then
        selection:HookScript('OnShow', function() self:RaiseEditModeSelection() end)
    end
    if lib.AddFrameSettings and lib.SettingType then
        local types, controls = lib.SettingType, {}
        if types.Dropdown then
            local values = {}
            for index, name in ipairs(Styles.names) do values[#values + 1] = {text = name, value = index} end
            controls[#controls + 1] = {
                kind = types.Dropdown, name = 'Style', default = 1, values = values,
                get = function() return Styles:GetStyle(self.settings.style) end,
                set = function(_, value) ns:SetSetting('lootRolls', 'style', value) end,
            }
            controls[#controls + 1] = {
                kind = types.Dropdown, name = 'Frame strata', default = defaults.rollStrata,
                desc = 'Choose how high the loot roll frames draw relative to other interface frames.',
                values = FRAME_STRATA_OPTIONS,
                get = function() return NormalizeFrameStrata(self.settings.rollStrata) end,
                set = function(_, value) ns:SetSetting('lootRolls', 'rollStrata', value) end,
            }
        end
        if types.Slider then
            for _, entry in ipairs({
                {'Scale', 'rollScale', .5, 2, .1},
                {'Width', 'rollWidth', 280, 600, 10},
            }) do
                local label, key, low, high, step = (unpack or table.unpack)(entry)
                controls[#controls + 1] = {
                    kind = types.Slider, name = label, default = defaults[key],
                    minValue = low, maxValue = high, valueStep = step,
                    formatter = key == 'rollScale' and FormatRollScale or nil,
                    get = function()
                        if key == 'rollScale' then return NormalizeRollScale(self.settings[key]) end
                        return self.settings[key]
                    end,
                    set = function(_, value)
                        if key == 'rollScale' then value = NormalizeRollScale(value) end
                        ns:SetSetting('lootRolls', key, value)
                    end,
                }
            end
        end
        if types.Checkbox then
            controls[#controls + 1] = {
                kind = types.Checkbox, name = 'Keep fixed slots', default = false,
                get = function() return self.settings.fixedSlots == true end,
                set = function(_, value) ns:SetSetting('lootRolls', 'fixedSlots', value == true) end,
            }
            controls[#controls + 1] = {
                kind = types.Checkbox, name = 'Grow upward', default = true,
                get = function() return self.settings.rollGrow == 'UP' end,
                set = function(_, value) ns:SetSetting('lootRolls', 'rollGrow', value and 'UP' or 'DOWN') end,
            }
            controls[#controls + 1] = {
                kind = types.Checkbox, name = 'Test mode', default = false,
                desc = 'Show looping sample loot rolls while Edit Mode is open.',
                get = function() return self.settings.previewEnabled == true end,
                set = function(_, value) self:SetTestMode(value) end,
            }
        end
        lib:AddFrameSettings(anchor, controls)
    end
    if lib.AddFrameSettingsButtons then
        lib:AddFrameSettingsButtons(anchor, {{text = 'Open Loot Rolls Settings', click = function()
            if EditModeManagerFrame and EditModeManagerFrame:IsShown() then EditModeManagerFrame:Hide() end
            local category = ns.settingsCategories and ns.settingsCategories.lootRolls
            if category then Settings.OpenToCategory(category:GetID()) end
        end}})
    end
    lib:RegisterCallback('layout', function(layout) self:Place(layout) end)
    lib:RegisterCallback('enter', function()
        self:SetEditMode(true)
    end)
    lib:RegisterCallback('exit', function() self:SetEditMode(false) end)
    if lib.GetActiveLayoutName then self:Place(lib:GetActiveLayoutName()) end
    if lib.IsInEditMode and lib:IsInEditMode() then self:SetEditMode(true) end
    self:RaiseEditModeSelection()
    if ns.EditModeVisibility then
        ns.EditModeVisibility:Register('lootRolls', 'Loot Rolls', anchor, function() self:RefreshEditModeVisibility() end)
    end
    self.editModeSetup = true
    return true
end

local function RestoreRoll(id)
    if TimeLeft(id) > 0 and not BlizzardShows(id) then OpenBlizzard(id) end
end

function Rolls:OnSettingsChanged(setting)
    self.settings.rollStrata = NormalizeFrameStrata(self.settings.rollStrata)
    if setting == 'enabled' then
        if self.settings.enabled then
            self:SetupEditMode()
        else
            self.editing = false
            self.testMode = false
            if self.previewTicker then self.previewTicker:Cancel(); self.previewTicker = nil end
            if ns.EditModeVisibility then ns.EditModeVisibility:Unregister('lootRolls') end
        end
    end
    anchor:SetFrameStrata(self.editing and 'MEDIUM' or self.settings.rollStrata)
    if setting == 'fixedSlots' then Layout(); return end
    if setting == 'style' then
        for _, bar in ipairs(bars) do Styles:Apply(bar, self.settings.style) end
        Layout()
        return
    elseif setting == 'rollStrata' then
        self:RaiseEditModeSelection()
        Layout()
        return
    end
    local conflict = self.settings.enabled and self:HasConflict()
    local enabled = self.settings.enabled and not conflict
    if conflict and not self.conflictWarned then
        Say('Disable LootPop\'s Need / Greed bars (or LootPop itself) to enable zTweaks Loot Rolls.')
    end
    self.conflictWarned = conflict
    anchor:SetScale(self.settings.rollScale)
    anchor:SetSize(self.settings.rollWidth + CONTENT_PADDING * 2,
        4 * (Styles:GetHeight(self.settings.style) + GAP) - GAP)
    self:Place()
    events:UnregisterAllEvents()
    if enabled then
        self.active = true
        for _, event in ipairs({'START_LOOT_ROLL', 'CANCEL_LOOT_ROLL', 'CANCEL_ALL_LOOT_ROLLS',
                'PLAYER_ENTERING_WORLD', 'ADDON_LOADED', 'CHAT_MSG_LOOT'}) do events:RegisterEvent(event) end
        if C_LootHistory then pcall(events.RegisterEvent, events, 'LOOT_HISTORY_UPDATE_DROP') end
        HookOpen()
        TakeOver(true)
        for _, id in ipairs(ActiveRolls()) do
            id = Plain(id, 'number')
            if id and not FindRoll(id) then Add(id) end
        end
    else
        self.active = false
        generation = generation + 1
        self.watch:SetScript('OnUpdate', nil)
        TakeOver(false)
        Reveal(false)
        for id in pairs(self.pendingRolls) do RestoreRoll(id) end
        wipe(self.pendingRolls)
        for i = #bars, 1, -1 do
            local id = not bars[i].test and bars[i].rollID
            Remove(bars[i])
            if id then RestoreRoll(id) end
        end
        wipe(cancelled); wipe(allowed); wipe(pending); wipe(historyBindings)
    end
    self:RefreshEditModeVisibility()
end

function Rolls:Initialize()
    if type(zTweaksCharDB.savedLootRolls) ~= "table" then zTweaksCharDB.savedLootRolls = {} end
    self.savedRules = zTweaksCharDB.savedLootRolls
    self.settings = ns:GetSettings('lootRolls')
    self.settings.rollScale = NormalizeRollScale(self.settings.rollScale)
    self.settings.rollStrata = NormalizeFrameStrata(self.settings.rollStrata)
    anchor = CreateFrame('Frame', 'zTweaksLootRolls', UIParent)
    anchor:SetFrameStrata(self.editing and 'MEDIUM' or self.settings.rollStrata)
    anchor:SetClampedToScreen(true)
    self.anchor = anchor
    events = CreateFrame('Frame')
    events:SetScript('OnEvent', OnEvent)
    self.events = events
    self.watch = CreateFrame('Frame')
    self:OnSettingsChanged()
    self:SetupEditMode()
    return true
end

ns:RegisterModule('lootRolls', Rolls, defaults)
