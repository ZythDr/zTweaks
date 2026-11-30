local _, ns = ...
local History = {records = {}}
ns.LootHistory = History

local DAY = 86400
local events, saved, nextPrune
local generation = 0
local notifyPending = false
local pendingNewEntries, pendingNewEntrySet = {}, {}
local drops, clearedDrops, lootSlots, rewards = {}, {}, {}, {}
local persistedEntries = {}
local currentSessionEntries = {}
local lootExpires, rewardExpires, questTitle
local function Plain(value, kind)
    if issecretvalue and issecretvalue(value) then return end
    if type(value) ~= kind then return end
    if kind == 'table' and canaccesstable and not canaccesstable(value) then return end
    return value
end

local function Zone()
    return Plain(GetRealZoneText and GetRealZoneText(), 'string') or 'Unknown area'
end

local function FlushNotifications()
    notifyPending = false
    local arrivals = pendingNewEntries
    pendingNewEntries, pendingNewEntrySet = {}, {}
    if History.WindowChanged then History:WindowChanged(nil, arrivals) end
end

local function Notify(newEntry)
    if newEntry and not pendingNewEntrySet[newEntry] then
        pendingNewEntrySet[newEntry] = true
        pendingNewEntries[#pendingNewEntries + 1] = newEntry
    end
    if not History.WindowChanged or notifyPending then return end
    if not (C_Timer and C_Timer.After) then
        FlushNotifications()
        return
    end
    notifyPending = true
    C_Timer.After(0, FlushNotifications)
end

local function AppendSignaturePart(parts, value)
    if value == nil then
        parts[#parts + 1] = '-;'
    else
        value = tostring(value)
        parts[#parts + 1] = #value .. ':' .. value
    end
end

local function DropSignature(entry)
    local parts = {}
    for _, key in ipairs({'kind', 'name', 'link', 'icon', 'quality', 'quantity', 'source', 'zone',
        'winner', 'winnerClass', 'winnerIsSelf', 'allPassed', 'isTied', 'playerRollState'}) do
        AppendSignaturePart(parts, entry[key])
    end
    local leader = entry.currentLeader
    if leader then
        AppendSignaturePart(parts, leader.name)
        AppendSignaturePart(parts, leader.roll)
        AppendSignaturePart(parts, leader.playerClass)
    else
        AppendSignaturePart(parts, nil)
    end
    for _, roll in ipairs(entry.rolls or {}) do
        AppendSignaturePart(parts, roll.name)
        AppendSignaturePart(parts, roll.class)
        AppendSignaturePart(parts, roll.isSelf)
        AppendSignaturePart(parts, roll.state)
        AppendSignaturePart(parts, roll.roll)
        AppendSignaturePart(parts, roll.isWinner)
    end
    return table.concat(parts, '|')
end

local function Compact(list, keep)
    local write = 1
    for _, entry in ipairs(list) do
        if keep(entry) then
            list[write] = entry
            write = write + 1
        end
    end
    for i = #list, write, -1 do list[i] = nil end
end

function History:Prune()
    local now = time()
    local cutoff = now - self.settings.retentionDays * DAY
    local function isPersistent(entry)
        return entry.kind == 'group' or (entry.kind == 'personal' and entry.quality and entry.quality >= 2)
    end
    local function keepSaved(entry)
        return type(entry) == 'table' and type(entry.timestamp) == 'number'
            and isPersistent(entry) and entry.timestamp >= cutoff
    end
    for _, entry in ipairs(saved) do
        if type(entry) == 'table' and entry.kind == 'group' and type(entry.timestamp) == 'number'
            and entry.timestamp < cutoff and entry.dropKey then
            clearedDrops[entry.dropKey] = entry.timestamp
        end
    end
    Compact(saved, keepSaved)
    for entry in pairs(persistedEntries) do
        if not keepSaved(entry) then persistedEntries[entry] = nil end
    end
    Compact(self.records, function(entry)
        if type(entry) ~= 'table' or type(entry.timestamp) ~= 'number' then return false end
        if entry.kind == 'personal' and (not entry.quality or entry.quality < 2) then return true end
        return entry.timestamp >= cutoff and isPersistent(entry)
    end)
    -- Keep drop tombstones across reloads. Blizzard can replay encounter
    -- updates later, and cleared/expired native drops must not be re-added.
    for key, entry in pairs(drops) do
        if entry.timestamp < cutoff then
            clearedDrops[key] = entry.timestamp
            drops[key] = nil
        end
    end
    nextPrune = now + 3600
end

local function LinkQuality(link)
    local quality = link:match('|cnIQ(%d+):')
    if quality then return tonumber(quality) end
    local hex = link:match('|c(%x%x%x%x%x%x%x%x)')
    if hex then
        for index, color in pairs(ITEM_QUALITY_COLORS or {}) do
            if type(index) == 'number' and color.hex and color.hex:lower():sub(-8) == hex:lower() then
                return index
            end
        end
    end
end

local function SaveEntry(entry)
    local shouldSave = entry.kind == 'group' or (entry.kind == 'personal' and entry.quality and entry.quality >= 2)
    if not shouldSave or persistedEntries[entry] then return end
    if entry.timestamp < time() - History.settings.retentionDays * DAY then return end
    local index = #saved + 1
    while index > 1 and (saved[index - 1].timestamp or 0) > entry.timestamp do index = index - 1 end
    table.insert(saved, index, entry)
    persistedEntries[entry] = true
end

local function NewRecord(kind, link, quantity, source)
    local timestamp = time()
    if not nextPrune or timestamp >= nextPrune then History:Prune() end
    local entry = {kind = kind, timestamp = timestamp, link = link, quantity = quantity,
        source = source, zone = Zone(), name = link:match('|h%[(.-)%]|h') or link}
    entry.quality = LinkQuality(link)
    History.records[#History.records + 1] = entry
    currentSessionEntries[entry] = true
    SaveEntry(entry)
    local function ReadItem()
        local get = C_Item and C_Item.GetItemInfo or GetItemInfo
        if get then
            local name, full, rarity, _, _, _, _, _, _, icon = get(link)
            entry.name = Plain(name, 'string') or entry.name
            entry.link = Plain(full, 'string') or entry.link
            entry.quality = Plain(rarity, 'number') or entry.quality
            entry.icon = Plain(icon, 'number') or Plain(icon, 'string') or entry.icon
        end
        entry.quality = entry.quality or LinkQuality(link)
        -- Group rolls are persistent even before item metadata is cached.
        -- A personal item is saved as soon as its quality becomes available.
        SaveEntry(entry)
        return entry.icon ~= nil and entry.quality ~= nil
    end
    if not ReadItem() and Item and Item.CreateFromItemID then
        local id = tonumber(link:match('item:(%d+)'))
        local epoch = generation
        if id then
            Item:CreateFromItemID(id):ContinueOnItemLoad(function()
                if epoch == generation then ReadItem(); Notify() end
            end)
        end
    end
    return entry
end

local function SourceName(guid)
    local unit = UnitTokenFromGUID and Plain(UnitTokenFromGUID(guid), 'string')
    if unit then return Plain(UnitName(unit), 'string') end
    for _, token in ipairs({'target', 'mouseover', 'focus'}) do
        if Plain(UnitGUID(token), 'string') == guid then return Plain(UnitName(token), 'string') end
    end
    -- Corpses can lose their unit token before the loot window opens.
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, 'unit:' .. guid)
        local lines = ok and Plain(data, 'table') and Plain(data.lines, 'table')
        local line = lines and Plain(lines[1], 'table')
        return line and Plain(line.leftText, 'string')
    end
end

local function SnapshotLoot()
    lootSlots, lootExpires = {}, nil
    if not (GetNumLootItems and GetLootSlotLink and GetLootSourceInfo) then return end
    local names = {}
    for slot = 1, Plain(GetNumLootItems(), 'number') or 0 do
        local link = Plain(GetLootSlotLink(slot), 'string')
        local id = link and link:match('item:(%d+)')
        if id then
            local guids = {GetLootSourceInfo(slot)}
            local source, ambiguous
            for i = 1, #guids, 2 do
                local guid = Plain(guids[i], 'string')
                if guid and names[guid] == nil then names[guid] = SourceName(guid) or false end
                local name = guid and names[guid]
                if not name or (source and name ~= source) then ambiguous = true end
                source = name
            end
            local name = not ambiguous and source or Zone()
            local previous = lootSlots[id]
            lootSlots[id] = previous and previous ~= name and Zone() or name
        end
    end
end

local function SnapshotRewards()
    rewards, questTitle, rewardExpires = {}, nil, nil
    if not GetQuestItemLink then return end
    questTitle = Plain(GetTitleText and GetTitleText(), 'string')
    for _, mode in ipairs({'reward', 'choice'}) do
        local count = mode == 'reward' and GetNumQuestRewards or GetNumQuestChoices
        for i = 1, Plain(count and count(), 'number') or 0 do
            local link = Plain(GetQuestItemLink(mode, i), 'string')
            local id = link and link:match('item:(%d+)')
            if id then rewards[id] = true end
        end
    end
end

local function SourceFor(link, channel)
    local id = link:match('item:(%d+)')
    if channel == 'event' or channel == 'chatRoll' then return 'Group roll' end
    if channel and channel:find('CREATED', 1, true) then return 'Crafted' end
    if channel and channel:find('BONUS_ROLL', 1, true) then return 'Bonus roll' end
    if rewards[id] and (not rewardExpires or GetTime() <= rewardExpires) then
        return questTitle and ('Quest reward — ' .. questTitle) or 'Quest reward'
    end
    if lootSlots[id] and (not lootExpires or GetTime() <= lootExpires) then return lootSlots[id] end
    return Zone()
end

local function SameCharacter(name)
    local selfName = Plain(UnitName and UnitName('player'), 'string')
    if not (name and selfName) then return false end
    name, selfName = name:match('^[^-]+'), selfName:match('^[^-]+')
    return name == selfName
end

function History:RecordAward(link, quantity, channel, group)
    if not self.active or quantity < 1 then return end
    local entry = group and group.historyEntry
    local created = false
    if entry then
        if group.historyGeneration ~= generation then return end
        local changed = entry.quantity ~= quantity
        entry.quantity = quantity
        if channel == 'event' or channel == 'chatRoll' then
            changed = changed or entry.source ~= 'Group roll'
            entry.source = 'Group roll'
        end
        if changed then Notify() end
        return
    else
        local isRollAward = channel == 'event' or channel == 'chatRoll'
        if isRollAward then
            local itemID = link:match('item:(%d+)')
            local matched
            for _, candidate in pairs(drops) do
                if candidate.winnerIsSelf and candidate.timestamp >= time() - 15
                    and candidate.link and candidate.link:match('item:(%d+)') == itemID then
                    if matched then matched = false; break end
                    matched = candidate
                end
            end
            if matched then
                local changed = matched.quantity ~= quantity
                matched.quantity = quantity
                if group then group.historyEntry, group.historyGeneration = matched, generation end
                if changed then Notify() end
                return
            end
        end
        entry = NewRecord('personal', link, quantity, SourceFor(link, channel))
        created = true
        entry.rollAward = isRollAward
        if group then group.historyEntry, group.historyGeneration = entry, generation end
    end
    Notify(created and entry or nil)
end

local function DropID(value)
    return Plain(value, 'number') or Plain(value, 'string')
end

local function ReadDrop(encounterID, drop, encounterName, eventID)
    drop = Plain(drop, 'table')
    if not drop then return end
    local link = Plain(drop.itemHyperlink, 'string')
    local listID = eventID or DropID(drop.lootListKey) or DropID(drop.lootListID)
    if not (link and link:find('item:', 1, true) and listID) then return end
    -- A lootListKey is stable for the lifetime of a drop; startTime can be
    -- absent in one update and present in another, so it must not split identity.
    local key = tostring(encounterID) .. ':' .. tostring(listID)
    if clearedDrops[key] then return end
    local entry = drops[key]
    local previousSignature = entry and DropSignature(entry)
    local removedDuplicate = false
    local created = false
    if not entry then
        -- If Blizzard's roll-win event/chat message arrived just before its
        -- history row, fold the personal notification into the single group
        -- record when it is an unambiguous matching self-win.
        local winner = Plain(drop.winner, 'table')
        local winnerName = winner and Plain(winner.playerName, 'string')
        local itemID = link:match('item:(%d+)')
        local match
        if winnerName and SameCharacter(winnerName) then
            for _, candidate in ipairs(History.records) do
                if candidate.kind == 'personal' and candidate.rollAward and candidate.timestamp >= time() - 15
                    and candidate.link and candidate.link:match('item:(%d+)') == itemID then
                    if match then match = false; break end
                    match = candidate
                end
            end
        end
        if match then
            entry = match
            entry.kind = 'group'
            entry.source = encounterName or entry.source or Zone()
            entry.rollAward = nil
        else
            entry = NewRecord('group', link, nil, encounterName or Zone())
            created = true
        end
        entry.dropKey = key
        SaveEntry(entry)
        drops[key] = entry
    elseif encounterName then
        entry.source = encounterName
    end
    local winner = Plain(drop.winner, 'table')
    entry.winner = (winner and Plain(winner.playerName, 'string')) or entry.winner
    entry.winnerClass = (winner and Plain(winner.playerClass, 'string')) or entry.winnerClass
    entry.winnerIsSelf = winner and (Plain(winner.isSelf, 'boolean') or SameCharacter(entry.winner)) or entry.winnerIsSelf
    local allPassed = Plain(drop.allPassed, 'boolean')
    if allPassed ~= nil then
        entry.allPassed = allPassed
        if allPassed then entry.winner, entry.winnerClass, entry.winnerIsSelf = nil, nil, false end
    end
    local leader = Plain(drop.currentLeader, 'table')
    if leader then
        entry.currentLeader = {name = Plain(leader.playerName, 'string'), roll = Plain(leader.roll, 'number'),
            playerClass = Plain(leader.playerClass, 'string')}
    end
    entry.isTied = Plain(drop.isTied, 'boolean') or false
    entry.playerRollState = Plain(drop.playerRollState, 'number')
    local infos = Plain(drop.rollInfos, 'table')
    if infos or winner then
        local rolls = entry.rolls or {}
        local byName = {}
        for _, player in ipairs(rolls) do byName[player.name] = player end
        local function ReadPlayer(info)
            local name = Plain(info, 'table') and Plain(info.playerName, 'string')
            if name then
                local player = byName[name]
                if not player then
                    player = {name = name}
                    rolls[#rolls + 1], byName[name] = player, player
                end
                player.class = Plain(info.playerClass, 'string') or player.class
                player.isSelf = Plain(info.isSelf, 'boolean') or player.isSelf
                local state = Plain(info.state, 'number')
                if state and state ~= player.state then player.state, player.roll = state, nil end
                local value = Plain(info.roll, 'number')
                if value and value > 0 then player.roll = value end
                if Plain(info.isWinner, 'boolean') then
                    entry.winner = name
                    entry.winnerClass = player.class or entry.winnerClass
                end
            end
        end
        for _, info in ipairs(infos or {}) do ReadPlayer(info) end
        if winner then ReadPlayer(winner) end
        entry.rolls = rolls
    end
    if entry.winnerIsSelf then
        local itemID = link:match('item:(%d+)')
        local duplicate
        for _, candidate in ipairs(History.records) do
            if candidate ~= entry and candidate.kind == 'personal' and candidate.rollAward
                and candidate.timestamp >= time() - 15 and candidate.link
                and candidate.link:match('item:(%d+)') == itemID then
                if duplicate then duplicate = false; break end
                duplicate = candidate
            end
        end
        if duplicate then
            if not entry.quantity then entry.quantity = duplicate.quantity end
            for index = #History.records, 1, -1 do
                if History.records[index] == duplicate then
                    table.remove(History.records, index)
                    removedDuplicate = true
                    break
                end
            end
            for index = #saved, 1, -1 do
                if saved[index] == duplicate then table.remove(saved, index); break end
            end
            persistedEntries[duplicate] = nil
        end
    end
    SaveEntry(entry)
    if not previousSignature or removedDuplicate or previousSignature ~= DropSignature(entry) then
        Notify(created and entry or nil)
    end
end

local function UpdateRolls(event, encounterID, listID)
    local api = C_LootHistory
    encounterID = Plain(encounterID, 'number')
    if not (api and encounterID) then return end
    local name
    if api.GetInfoForEncounter then
        local ok, encounter = pcall(api.GetInfoForEncounter, encounterID)
        if ok and Plain(encounter, 'table') then name = Plain(encounter.encounterName, 'string') end
        if name == '' then name = nil end
    end
    if event == 'LOOT_HISTORY_UPDATE_DROP' then
        listID = DropID(listID)
        if not (listID and api.GetSortedInfoForDrop) then return end
        local ok, drop = pcall(api.GetSortedInfoForDrop, encounterID, listID)
        if ok then ReadDrop(encounterID, drop, name, listID) end
    elseif api.GetSortedDropsForEncounter then
        local ok, list = pcall(api.GetSortedDropsForEncounter, encounterID)
        if ok and Plain(list, 'table') then
            for _, drop in ipairs(list) do ReadDrop(encounterID, drop, name) end
        end
    end
end

local function OnEvent(_, event, ...)
    if event == 'LOOT_OPENED' then SnapshotLoot()
    elseif event == 'LOOT_CLOSED' then lootExpires = GetTime() + 1
    elseif event == 'QUEST_COMPLETE' then SnapshotRewards()
    elseif event == 'QUEST_FINISHED' or event == 'QUEST_TURNED_IN' then rewardExpires = GetTime() + 2
    elseif event == 'PLAYER_LOGOUT' then History:Prune()
    else UpdateRolls(event, ...) end
end

function History:Clear()
    generation = generation + 1
    pendingNewEntries, pendingNewEntrySet = {}, {}
    for key, entry in pairs(drops) do clearedDrops[key] = entry.timestamp end
    for _, entry in ipairs(self.records) do
        if entry.kind == 'group' and entry.dropKey then clearedDrops[entry.dropKey] = time() end
    end
    zTweaksCharDB.lootHistoryClearedDrops = clearedDrops
    self.records, drops, saved = {}, {}, {}
    persistedEntries = {}
    currentSessionEntries = {}
    zTweaksCharDB.lootHistory = saved
    Notify()
end

function History:IsCurrentSessionEntry(entry)
    return currentSessionEntries[entry] == true
end

function History:OnSettingsChanged(setting)
    local days = tonumber(self.settings.retentionDays)
    self.settings.retentionDays = (days == 1 or days == 3) and days or 7
    self.settings.historyStyle = self.settings.historyStyle == 'COMPACT' and 'COMPACT' or 'DEFAULT'
    self.settings.mergeSameItems = self.settings.mergeSameItems == true
    self.settings.fadeWhenIdle = self.settings.fadeWhenIdle == true
    self.settings.restoreOnNewLoot = self.settings.restoreOnNewLoot ~= false
    local idleDelay = tonumber(self.settings.idleDelay) or 3
    self.settings.idleDelay = math.max(1, math.min(10, math.floor(idleDelay + 0.5)))
    local scale = tonumber(self.settings.historyScale) or 1
    scale = math.floor(scale * 10 + 0.5) / 10
    self.settings.historyScale = math.max(0.5, math.min(2, scale))
    local opacity = tonumber(self.settings.idleOpacity) or 0.45
    opacity = math.max(0.10, math.min(1, opacity))
    self.settings.idleOpacity = math.floor(opacity * 20 + 0.5) / 20
    if setting == nil or setting == 'retentionDays' then self:Prune() end
    if self.active ~= self.settings.enabled then
        self.active = self.settings.enabled
        events:UnregisterAllEvents()
        lootSlots, rewards = {}, {}
        if self.active then
            for _, event in ipairs({'LOOT_OPENED', 'LOOT_CLOSED', 'QUEST_COMPLETE', 'QUEST_FINISHED',
                'QUEST_TURNED_IN', 'LOOT_HISTORY_UPDATE_DROP', 'LOOT_HISTORY_UPDATE_ENCOUNTER', 'PLAYER_LOGOUT'}) do
                pcall(events.RegisterEvent, events, event)
            end
        end
        if ns.LootFeed then ns.LootFeed:RefreshItemEvents() end
    end
    if self.RefreshAvailability and (setting == nil or setting == 'enabled' or setting == 'historyStrata') then
        self:RefreshAvailability()
    end
    if self.RefreshWindowScale then self:RefreshWindowScale() end
    if self.RefreshWindowOpacity then self:RefreshWindowOpacity() end
    if setting ~= 'historyStrata' then Notify() end
end

function History:Initialize()
    self.settings = ns:GetSettings('lootHistory')
    generation = generation + 1
    if events then events:UnregisterAllEvents() end
    lootSlots, rewards, drops, nextPrune = {}, {}, {}, nil
    if type(zTweaksCharDB.lootHistory) ~= 'table' then zTweaksCharDB.lootHistory = {} end
    saved = zTweaksCharDB.lootHistory
    if type(zTweaksCharDB.lootHistoryClearedDrops) ~= 'table' then zTweaksCharDB.lootHistoryClearedDrops = {} end
    clearedDrops = zTweaksCharDB.lootHistoryClearedDrops
    -- Migrate identities from the earlier encounter:list:start key format.
    local migratedTombstones = {}
    for key, timestamp in pairs(clearedDrops) do
        local encounter, list = key:match('^([^:]+):([^:]+):')
        if encounter and list then
            local stableKey = encounter .. ':' .. list
            if clearedDrops[stableKey] == nil then migratedTombstones[stableKey] = timestamp end
        end
    end
    for key, timestamp in pairs(migratedTombstones) do clearedDrops[key] = timestamp end
    persistedEntries = {}
    currentSessionEntries = {}
    drops = {}
    self.records = {}
    for _, entry in ipairs(saved) do
        if type(entry) == 'table' then
            persistedEntries[entry] = true
            if entry.dropKey then
                local encounter, list = entry.dropKey:match('^([^:]+):([^:]+):')
                if encounter and list then entry.dropKey = encounter .. ':' .. list end
                drops[entry.dropKey] = entry
            end
        end
    end
    events = CreateFrame('Frame')
    events:SetScript('OnEvent', OnEvent)
    self:OnSettingsChanged()
    for _, entry in ipairs(saved) do self.records[#self.records + 1] = entry end
    self:Prune()
    if self.AttachNativeFrame then self:AttachNativeFrame() end
    return true
end

ns:RegisterModule('lootHistory', History, {
    enabled = true,
    retentionDays = 7,
    historyStrata = 'DIALOG',
    historyScale = 1,
    historyStyle = 'DEFAULT',
    mergeSameItems = true,
    fadeWhenIdle = false,
    idleDelay = 3,
    idleOpacity = 0.45,
    restoreOnNewLoot = true,
    positions = {},
})
