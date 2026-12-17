local _, ns = ...

local QuestItems = {consumers = {}, consumerCallbacks = {}, cache = nil}
ns.QuestItems = QuestItems

local MAX_QUEST_DATA_REQUESTS = 2
local RECENTLY_COMPLETED_SECONDS = 10
local QUEST_EVENTS = {
    'QUEST_LOG_UPDATE', 'QUEST_LOG_CRITERIA_UPDATE', 'QUEST_ACCEPTED',
    'QUEST_REMOVED', 'QUEST_TURNED_IN', 'QUEST_DATA_LOAD_RESULT', 'ADDON_LOADED',
}

local function IsPlain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function Number(value)
    if not IsPlain(value) then return nil end
    value = tonumber(value)
    if value and value > 0 and value % 1 == 0 then return value end
end

local function NormalizeName(text)
    if not IsPlain(text) or type(text) ~= 'string' then return nil end
    text = text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
    text = text:gsub('|Hitem:%d+:[^|]*|h(.-)|h', '%1')
    local stripped = text:match('^(.-):%s*%d+%s*/%s*%d+%s*$')
        or text:match('^%d+%s*/%s*%d+%s+(.+)$')
    text = stripped or text
    text = text:lower():match('^%s*(.-)%s*$')
    return text ~= '' and text or nil
end

local function ObjectiveOutstanding(objective)
    if type(objective) ~= 'table' then return nil end
    local finished = IsPlain(objective.finished) and objective.finished
    if finished == true then return false end
    local required = IsPlain(objective.numRequired) and tonumber(objective.numRequired)
    local fulfilled = IsPlain(objective.numFulfilled) and tonumber(objective.numFulfilled)
    if required then
        if required <= 0 then return false end
        if fulfilled then return fulfilled < required end
    end
    if finished == false then return true end
    return nil
end

local function ImportQuestieModule(name)
    local loader = _G.QuestieLoader
    if not loader or type(loader.ImportModule) ~= 'function' then return nil end
    local ok, module = pcall(loader.ImportModule, loader, name)
    return ok and type(module) == 'table' and module or nil
end

local function AddName(snapshot, name, outstanding)
    local normalized = NormalizeName(name)
    if not normalized then return end
    snapshot.objectiveNames[normalized] = true
    if outstanding == true then snapshot.outstandingNames[normalized] = true end
end

local function AddItem(snapshot, questID, itemID, name, outstanding)
    itemID = Number(itemID)
    if itemID then
        snapshot.allItemIDs[itemID] = true
        snapshot.itemQuestIDs[itemID] = snapshot.itemQuestIDs[itemID] or {}
        snapshot.itemQuestIDs[itemID][questID] = true
        if outstanding == true then snapshot.outstandingItemIDs[itemID] = true end
        snapshot.itemStates[itemID] = snapshot.itemStates[itemID] or {}
        local state = snapshot.itemStates[itemID]
        state[questID] = state[questID] or {outstanding = false, fulfilled = false}
        if outstanding == true then state[questID].outstanding = true end
        if outstanding == false then state[questID].fulfilled = true end
    end
    if name then
        AddName(snapshot, name, outstanding)
    end
end

local function AddQuestieItemObjectives(snapshot, questID, acceptance, cachedQuest, nativeObjectives)
    local quest = type(acceptance) == 'table' and acceptance.quest
    local definitions = type(quest) == 'table' and quest.ObjectiveData
    local progressRows = type(cachedQuest) == 'table' and cachedQuest.objectives
    if type(definitions) ~= 'table' then return end
    local complete = type(cachedQuest) == 'table' and IsPlain(cachedQuest.isComplete)
        and cachedQuest.isComplete
    if complete == nil then
        local questDB = ImportQuestieModule('QuestieDB')
        if questDB and type(questDB.IsComplete) == 'function' then
            local ok, value = pcall(questDB.IsComplete, questID)
            if ok then complete = value end
        end
    end
    for index, definition in ipairs(definitions) do
        if type(definition) == 'table' and definition.Type == 'item' then
            local native = nativeObjectives and nativeObjectives[index]
            -- A current native non-item row wins over stale or differently indexed Questie data.
            if not (type(native) == 'table' and native.type and native.type ~= 'item') then
                local progress = type(progressRows) == 'table' and progressRows[index]
                local outstanding
                if IsPlain(complete) and complete == 1 then
                    outstanding = false
                elseif type(native) == 'table' and native.type == 'item' then
                    outstanding = ObjectiveOutstanding(native)
                elseif type(progress) == 'table' and progress.type == 'item' then
                    outstanding = ObjectiveOutstanding(progress)
                else
                    outstanding = nil
                end
                local itemID = Number(definition.Id)
                local name = type(native) == 'table' and native.text or definition.Text
                AddItem(snapshot, questID, itemID, name, outstanding)
            end
        end
    end
end

local function MakeSnapshot(requestedQuests)
    local snapshot = {
        activeQuestIDs = {}, allItemIDs = {}, outstandingItemIDs = {},
        objectiveNames = {}, outstandingNames = {}, itemQuestIDs = {},
        itemStates = {}, kerzoMatches = {},
    }
    local questLog = C_QuestLog
    local blizzardReady = questLog and questLog.GetNumQuestLogEntries and questLog.GetInfo
    if blizzardReady then
        local countOK, count = pcall(questLog.GetNumQuestLogEntries)
        if countOK and type(count) == 'number' then
            snapshot.blizzardSnapshotReady = true
            for index = 1, count do
                local infoOK, info = pcall(questLog.GetInfo, index)
                if not infoOK or type(info) ~= 'table' then
                    snapshot.blizzardSnapshotReady = false
                    break
                end
                local questID = Number(info.questID)
                if questID and not (IsPlain(info.isHeader) and info.isHeader) then
                    snapshot.activeQuestIDs[questID] = true
                end
            end
        end
    end

    local questieReady = _G.Questie and _G.Questie.API and _G.Questie.API.isReady == true
    local activeQuests, questLogCache
    if questieReady then
        activeQuests = ImportQuestieModule('ActiveQuests')
        questLogCache = ImportQuestieModule('QuestLogCache')
        if activeQuests and type(activeQuests.GetAll) == 'function' then
            local ok, active = pcall(activeQuests.GetAll)
            if ok and type(active) == 'table' then
                snapshot.questieSnapshotReady = true
                snapshot.questieActive = {}
                for rawID, acceptance in pairs(active) do
                    local questID = Number(rawID)
                    if questID then snapshot.questieActive[questID] = acceptance end
                end
                if not snapshot.blizzardSnapshotReady then
                    for questID in pairs(snapshot.questieActive) do
                        snapshot.activeQuestIDs[questID] = true
                    end
                end
            end
        end
    end

    for questID in pairs(snapshot.activeQuestIDs) do
        local nativeObjectives
        if questLog and type(questLog.GetQuestObjectives) == 'function' then
            local ok, objectives = pcall(questLog.GetQuestObjectives, questID)
            if ok and type(objectives) == 'table' then
                nativeObjectives = objectives
                requestedQuests[questID] = MAX_QUEST_DATA_REQUESTS
            elseif type(questLog.RequestLoadQuestByID) == 'function' then
                local attempts = requestedQuests[questID] or 0
                if attempts < MAX_QUEST_DATA_REQUESTS then
                    requestedQuests[questID] = attempts + 1
                    pcall(questLog.RequestLoadQuestByID, questID)
                end
            end
        end
        if type(nativeObjectives) == 'table' then
            for _, objective in ipairs(nativeObjectives) do
                if type(objective) == 'table' then
                    local isItem = objective.type == 'item'
                    if isItem then
                        AddItem(snapshot, questID, objective.itemID, objective.text,
                            ObjectiveOutstanding(objective))
                    end
                end
            end
        end

        local acceptance = snapshot.questieActive and snapshot.questieActive[questID]
        local cachedQuest
        if acceptance and questLogCache and type(questLogCache.TryGetQuest) == 'function' then
            local ok, value = pcall(questLogCache.TryGetQuest, questID)
            if ok and type(value) == 'table' then cachedQuest = value end
        end
        if acceptance and cachedQuest then
            AddQuestieItemObjectives(snapshot, questID, acceptance, cachedQuest, nativeObjectives)
        end

        if questLog and type(questLog.GetQuestRequiredItems) == 'function' then
            local ok, items = pcall(questLog.GetQuestRequiredItems, questID)
            if ok and type(items) == 'table' then
                for _, item in ipairs(items) do
                    if type(item) == 'table' then
                        -- The required-item API is useful to Loot Feed for fulfilled items too.
                        -- Vendor priority only comes from objective progress above.
                        AddItem(snapshot, questID, item.itemID, item.name, nil)
                    end
                end
            end
        end
    end
    return snapshot
end

local function SameSet(a, b)
    for value in pairs(a or {}) do if not (b and b[value]) then return false end end
    for value in pairs(b or {}) do if not (a and a[value]) then return false end end
    return true
end

local function SnapshotChanges(old, new, reasons)
    local changes = {
        vendorItems = not old or not SameSet(old.outstandingItemIDs, new.outstandingItemIDs)
            or not SameSet(old.outstandingNames, new.outstandingNames),
        lootItems = not old or not SameSet(old.allItemIDs, new.allItemIDs)
            or not SameSet(old.objectiveNames, new.objectiveNames),
        activeQuests = not old or not SameSet(old.activeQuestIDs, new.activeQuestIDs),
        provider = reasons.QUESTIE_READY or reasons.QUESTIE_LOADED or reasons.QUEST_PROVIDER_LOADED or false,
    }
    changes.any = changes.vendorItems or changes.lootItems or changes.activeQuests or changes.provider
    return changes
end

local function ActiveConsumerCount(self)
    local count = 0
    for _, active in pairs(self.consumers) do if active then count = count + 1 end end
    return count
end

local function Notify(self, snapshot, reason, changes)
    if ActiveConsumerCount(self) == 0 then return end
    for name, active in pairs(self.consumers) do
        local callback = active and self.consumerCallbacks[name]
        if callback then pcall(callback, snapshot, reason, changes) end
    end
end

local eventFrame, refreshTicket
local questieReadyRegistered, questieUpdateRegistered = false, false
local requestedQuestLoads, recentlyCompleted = {}, {}

local function ScheduleRefresh(self, reason)
    if ActiveConsumerCount(self) == 0 then return end
    local old = self.cache
    self.cache = nil
    if refreshTicket then
        if reason then refreshTicket.reasons[reason] = true end
        return
    end
    local ticket = {reason = reason, reasons = {}}
    if reason then ticket.reasons[reason] = true end
    refreshTicket = ticket
    local function refresh()
        if refreshTicket ~= ticket then return end
        refreshTicket = nil
        if ActiveConsumerCount(self) == 0 then return end
        -- A consumer may need an immediate answer while this coalesced refresh
        -- is queued (for example Loot Feed handling a bag update at the same
        -- time as quest progress). Reuse that lazy read instead of scanning the
        -- quest log a second time in the timer callback.
        local snapshot = self.cache or MakeSnapshot(requestedQuestLoads)
        if old and ticket.reasons.QUEST_TURNED_IN then
            for itemID, questIDs in pairs(old.itemQuestIDs) do
                for questID in pairs(questIDs) do
                    local state = old.itemStates[itemID] and old.itemStates[itemID][questID]
                    if state and state.fulfilled and not snapshot.activeQuestIDs[questID] then
                        recentlyCompleted[itemID] = GetTime() + RECENTLY_COMPLETED_SECONDS
                    end
                end
            end
        end
        self.cache = snapshot
        local changes = SnapshotChanges(old, snapshot, ticket.reasons)
        if changes.any then Notify(self, snapshot, ticket.reason, changes) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, refresh) else refresh() end
end

local function QuestieCallbacks(self)
    local api = _G.Questie and _G.Questie.API
    if type(api) ~= 'table' then return end
    if not questieReadyRegistered and type(api.RegisterOnReady) == 'function' then
        questieReadyRegistered = true
        pcall(api.RegisterOnReady, function()
            if ActiveConsumerCount(self) > 0 and self.cache then ScheduleRefresh(self, 'QUESTIE_READY') end
        end)
    end
    if not questieUpdateRegistered and type(api.RegisterForQuestUpdates) == 'function' then
        questieUpdateRegistered = true
        pcall(api.RegisterForQuestUpdates, function(questID)
            if ActiveConsumerCount(self) == 0 then return end
            local id = Number(questID)
            if id and self.cache and not self.cache.activeQuestIDs[id] then return end
            ScheduleRefresh(self, 'QUESTIE_QUEST_UPDATE')
        end)
    end
end

local function EnsureEventFrame(self)
    if ActiveConsumerCount(self) == 0 then
        if eventFrame then eventFrame:UnregisterAllEvents() end
        return
    end
    if not eventFrame then
        eventFrame = CreateFrame('Frame')
        eventFrame:SetScript('OnEvent', function(_, event, arg1, arg2)
            if ActiveConsumerCount(self) == 0 then return end
            if event == 'ADDON_LOADED' then
                if arg1 == 'Questie' then
                    QuestieCallbacks(self)
                    ScheduleRefresh(self, 'QUESTIE_LOADED')
                elseif type(arg1) == 'string' and arg1:lower():find('kerzo', 1, true) then
                    ScheduleRefresh(self, 'QUEST_PROVIDER_LOADED')
                end
                return
            end
            if event == 'QUEST_ACCEPTED' then
                local questID = Number(arg1)
                if questID then requestedQuestLoads[questID] = nil end
            elseif event == 'QUEST_REMOVED' or event == 'QUEST_TURNED_IN' then
                local questID = Number(arg1)
                if questID then requestedQuestLoads[questID] = nil end
            end
            ScheduleRefresh(self, event)
        end)
    end
    for _, event in ipairs(QUEST_EVENTS) do pcall(eventFrame.RegisterEvent, eventFrame, event) end
    QuestieCallbacks(self)
end

function QuestItems:RegisterConsumer(name, callback)
    if type(name) ~= 'string' or type(callback) ~= 'function' then return false end
    self.consumerCallbacks[name] = callback
    if self.consumers[name] == nil then self.consumers[name] = false end
    return true
end

function QuestItems:SetConsumerActive(name, active)
    if self.consumerCallbacks[name] == nil then return false end
    local wasNeeded = ActiveConsumerCount(self) > 0
    self.consumers[name] = active == true
    if active and not wasNeeded then self.cache = nil end
    EnsureEventFrame(self)
    return true
end

function QuestItems:Invalidate(reason)
    if ActiveConsumerCount(self) > 0 then ScheduleRefresh(self, reason or 'INVALIDATED')
    else self.cache = nil end
end

function QuestItems:GetSnapshot()
    if not self.cache then self.cache = MakeSnapshot(requestedQuestLoads) end
    return self.cache
end

function QuestItems:NormalizeName(text)
    return NormalizeName(text)
end

function QuestItems:GetOutstandingItemIDs()
    return self:GetSnapshot().outstandingItemIDs
end

function QuestItems:GetVendorRequirements()
    local snapshot = self:GetSnapshot()
    return snapshot.outstandingItemIDs, snapshot.outstandingNames
end

local function NameMatches(names, name, substring)
    local normalized = NormalizeName(name)
    if not normalized then return false end
    if names[normalized] then return true end
    if substring then
        for objectiveName in pairs(names) do
            if #normalized >= 3 and objectiveName:find(normalized, 1, true) then return true end
        end
    end
    return false
end

function QuestItems:IsLootQuestItem(itemID, itemName, permanent)
    if permanent then return true end
    local snapshot = self:GetSnapshot()
    itemID = Number(itemID)
    if itemID and snapshot.allItemIDs[itemID] then return true end
    if itemID then
        local expires = recentlyCompleted[itemID]
        if expires and expires > GetTime() then return true end
        recentlyCompleted[itemID] = nil
        if snapshot.kerzoMatches[itemID] == true then return true end
        local bridge = _G.KerzosQuestLog and _G.KerzosQuestLog.Questie
        local matched = false
        if bridge and type(bridge.ObtenerMisionesDeObjeto) == 'function' then
            local ok, questIDs = pcall(bridge.ObtenerMisionesDeObjeto, bridge, itemID)
            if ok and type(questIDs) == 'table' then
                for _, questID in ipairs(questIDs) do
                    if snapshot.activeQuestIDs[Number(questID)] then matched = true; break end
                end
            end
        end
        snapshot.kerzoMatches[itemID] = matched
        if matched then return true end
    end
    return NameMatches(snapshot.objectiveNames, itemName, true)
end
