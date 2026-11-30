-- Run from the addon directory with lua dev/tests/loot_history.lua.
local now, events = 2000000, {}
time = function() return now end
GetTime = time
GetRealZoneText = function() return 'Westfall' end
CreateFrame = function()
    return {
        RegisterEvent = function(self, key) events[key] = self end,
        UnregisterAllEvents = function(self)
            for k, f in pairs(events) do if f == self then events[k] = nil end end
        end,
        SetScript = function(self, _, handler) self.handler = handler end,
    }
end
local function fire(key, ...)
    local frame = assert(events[key], key)
    frame.handler(frame, key, ...)
end
local common = '|cffffffff|Hitem:1|h[Cloth]|h|r'
local green = '|cff1eff00|Hitem:2|h[Sword]|h|r'
local settings = {enabled = true, retentionDays = 7}
local ns = {GetSettings = function() return settings end, RegisterModule = function() end}
C_Item = {GetItemInfo = function(link)
    return 'item', link, (link == green or link:find('item:3', 1, true)) and 2 or 1,
        nil, nil, nil, nil, nil, nil, 134400
end}
zTweaksCharDB = {}
local path = 'Modules/LootHistory.lua'
assert(loadfile(path), 'Loot History collector is missing')
assert(loadfile(path))('zTweaks', ns)
local history = ns.LootHistory
history:Initialize()
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return common end
GetLootSourceInfo = function() return 'Creature-123', 2 end
UnitGUID = function(unit) if unit == 'target' then return 'Creature-123' end end
UnitName = function() return 'Defias Bandit' end
fire('LOOT_OPENED')
history:RecordAward(common, 2, 'chat', {})
local first = assert(history.records[1])
assert(first.source:find('Defias Bandit', 1, true) and first.quantity == 2)
local group = {}
history:RecordAward(green, 1, 'chatRoll', group)
history:RecordAward(green, 3, 'event', group)
history:RecordAward(green, 2, 'chat', {})
assert(#history.records == 3 and history.records[2].quantity == 3)
assert(#zTweaksCharDB.lootHistory == 2, 'Only green+ survives reload')
UnitName = function(unit) return unit == 'player' and 'Ada' or 'Defias Bandit' end
history.records[2].rollAward = false -- Keep this unrelated earlier award unpaired.
local correlatedLink = '|cff1eff00|Hitem:3|h[Correlated Sword]|h|r'
history:RecordAward(correlatedLink, 1, 'chatRoll', {})
local beforeGroupMatch = #history.records
local info = {itemHyperlink = green, startTime = 123, rollInfos = {
    {playerName = 'Ada', state = 0, roll = 87, isWinner = true},
    {playerName = 'Ben', state = 5},
}, winner = {playerName = 'Ada'}}
C_LootHistory = {GetSortedInfoForDrop = function(_, id)
    info.lootListKey = id
    if id == 3 then
        return {lootListKey = id, itemHyperlink = common, startTime = 124,
            allPassed = true, rollInfos = {{playerName = 'Cal', state = 5}}}
    end
    return info
end}
info.itemHyperlink = correlatedLink
fire('LOOT_HISTORY_UPDATE_DROP', 8, 4)
assert(#history.records == beforeGroupMatch,
    'A matching self roll award should merge into a single group entry')
assert(history.records[beforeGroupMatch].kind == 'group')
fire('LOOT_HISTORY_UPDATE_DROP', 8, 4)
assert(#history.records == beforeGroupMatch, 'Repeated group updates should not duplicate rows')
assert(history.records[beforeGroupMatch].winner == 'Ada')
assert(history.records[beforeGroupMatch].rolls[1].roll == 87
    and history.records[beforeGroupMatch].rolls[2].roll == nil)
info.itemHyperlink = green
fire('LOOT_HISTORY_UPDATE_DROP', 9, 1)
info.startTime = 124 -- Optional roll timing must not change a drop's identity.
fire('LOOT_HISTORY_UPDATE_DROP', 9, 1)
fire('LOOT_HISTORY_UPDATE_DROP', 9, 2)
assert(#history.records == beforeGroupMatch + 2, 'Distinct roll IDs must remain separate rows')
fire('LOOT_HISTORY_UPDATE_DROP', 9, 3)
assert(#zTweaksCharDB.lootHistory == 6,
    'Group rolls should persist even when their item quality is common')
-- Reload reuses stable native encounter/list identities for group entries.
assert(loadfile(path))('zTweaks', ns)
history = ns.LootHistory
history:Initialize()
assert(#history.records == 6, 'Common personal loot should disappear while group rolls persist')
C_LootHistory.GetSortedDropsForEncounter = function()
    info.lootListKey = 1
    return {info}
end
fire('LOOT_HISTORY_UPDATE_ENCOUNTER', 9)
assert(#history.records == 6 and history.records[3].rolls[1].roll == 87)
-- Common personal loot stays for the whole session while persistent rows obey
-- each selected retention length.
history:RecordAward(common, 1, 'chat', {})
now = now + 2 * 86400
settings.retentionDays = 3
history:OnSettingsChanged('retentionDays')
assert(#zTweaksCharDB.lootHistory == 6, 'Three-day retention keeps records younger than three days')
settings.retentionDays = 1
history:OnSettingsChanged('retentionDays')
assert(#zTweaksCharDB.lootHistory == 0 and #history.records == 1,
    'Expired group records should leave session memory while common personal loot stays')
history:RecordAward(green, 1, 'chat', {})
settings.retentionDays = 7
history:OnSettingsChanged('retentionDays')
assert(#zTweaksCharDB.lootHistory == 1, 'Seven-day retention keeps a new uncommon personal item')
now = now + 8 * 86400
history:OnSettingsChanged('retentionDays')
assert(#zTweaksCharDB.lootHistory == 0 and #history.records == 1,
    'Seven-day retention also prunes records older than seven days')
fire('LOOT_HISTORY_UPDATE_DROP', 10, 1)
history:Clear()
fire('LOOT_HISTORY_UPDATE_ENCOUNTER', 10)
assert(#history.records == 0, 'A later update must not undo a clear')
assert(next(zTweaksCharDB.lootHistoryClearedDrops) ~= nil, 'Clear tombstones survive in character storage')
assert(loadfile(path))('zTweaks', ns)
history = ns.LootHistory
history:Initialize()
fire('LOOT_HISTORY_UPDATE_ENCOUNTER', 10)
assert(#history.records == 0, 'A replay after reload must not resurrect cleared Blizzard drops')
print('PASS loot history source, award pairing, retention, distinct group rolls and exact results')
