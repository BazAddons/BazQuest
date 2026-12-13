-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: nearest quests first
--
-- Re-orders the Quests and Campaign sections by how far each quest is
-- from you. Distances are checked every couple of seconds, and the order
-- only changes when a quest is clearly closer than the one above it, so
-- two quests at much the same distance do not keep swapping places.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local Order = {}
T.QuestOrder = Order

local CHECK_EVERY = 2   -- seconds
local MIN_LEAD = 10     -- yards a quest must be closer by to move up...
local LEAD_SHARE = 0.1  -- ...or this share of the distance, if larger

Order.MODES = {
    game = "Game order",
    distance = "Nearest first",
    level = "Level, lowest first",
    name = "Name",
    progress = "Closest to done",
}
Order.MODE_ORDER = { "game", "distance", "level", "name", "progress" }

function Order:Mode()
    local mode = host:Get("questSort")
    return Order.MODES[mode] and mode or "game"
end

function Order:IsOn() return host:Get("enabled") and self:Mode() ~= "game" end

-- Keys for the simple sorts; lower comes first.
local function Level(quest)
    local index = quest:GetQuestLogIndex()
    local info = index and C_QuestLog.GetInfo(index)
    return info and info.level or 0
end

local function Progress(quest)
    if quest:IsComplete() then return -2 end
    local index = quest:GetQuestLogIndex()
    local total, done = index and GetNumQuestLeaderBoards(index) or 0, 0
    for i = 1, total do
        local _, _, finished = GetQuestLogLeaderBoard(i, index)
        if finished then done = done + 1 end
    end
    return total > 0 and -(done / total) or 0
end

local KEYS = {
    level = function(info) return Level(info.quest) end,
    name = function(info) return (info.quest.title or ""):lower() end,
    progress = function(info) return Progress(info.quest) end,
}

local function Distance(questID)
    if not (C_QuestLog and C_QuestLog.GetDistanceSqToQuest) then return end
    local ok, distanceSq, onContinent = pcall(C_QuestLog.GetDistanceSqToQuest, questID)
    distanceSq, onContinent = T.Readable(distanceSq), T.Readable(onContinent)
    if not ok or not onContinent or type(distanceSq) ~= "number" or distanceSq < 0 then return end
    return math.sqrt(distanceSq)
end

local function Clearly(closer, farther)
    return closer < farther - math.max(MIN_LEAD, farther * LEAD_SHARE)
end

-- infos arrive in the game's order. commit remembers the result, so the
-- next order starts from it (that is what keeps the order steady).
function Order:Apply(module, infos, commit)
    if not self:IsOn() then
        if commit then module.distanceOrder = nil end
        return infos
    end
    local focused = host:Get("sortFocusedFirst") and C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID() or nil
    local previous = {}
    for rank, questID in ipairs(module.distanceOrder or {}) do previous[questID] = rank end

    local mode = self:Mode()
    local top, near, rest = {}, {}, {}
    for gameRank, info in ipairs(infos) do
        local questID = info.quest:GetID()
        info.gameRank = gameRank
        info.distance = mode == "distance" and Distance(questID) or nil
        if questID == focused then
            top[#top + 1] = info
        elseif info.distance then
            near[#near + 1] = info
        else
            rest[#rest + 1] = info
        end
    end

    local key = KEYS[mode]
    if key then
        for _, info in ipairs(rest) do info.sortKey = key(info) end
        table.sort(rest, function(a, b)
            if a.sortKey ~= b.sortKey then return a.sortKey < b.sortKey end
            return a.gameRank < b.gameRank
        end)
    end

    -- Start from the last order (newcomers by distance after), then let
    -- quests that are clearly closer move up past the ones above them.
    table.sort(near, function(a, b)
        local ra, rb = previous[a.quest:GetID()], previous[b.quest:GetID()]
        if ra and rb then return ra < rb end
        if ra or rb then return ra ~= nil end
        if a.distance ~= b.distance then return a.distance < b.distance end
        return a.gameRank < b.gameRank
    end)
    for _ = 1, #near do
        local swapped = false
        for i = 1, #near - 1 do
            if Clearly(near[i + 1].distance, near[i].distance) then
                near[i], near[i + 1] = near[i + 1], near[i]
                swapped = true
            end
        end
        if not swapped then break end
    end

    local result = top
    for _, info in ipairs(near) do result[#result + 1] = info end
    for _, info in ipairs(rest) do result[#result + 1] = info end
    if commit then
        local ids = {}
        for index, info in ipairs(result) do ids[index] = info.quest:GetID() end
        module.distanceOrder = ids
    end
    return result
end

-- Distance can change without any event, so it is checked on a timer.
-- Would the sections come out in a different order now?
function Order:Changed(module)
    if not module.distanceOrder then return true end
    local infos = self:Apply(module, module:BuildQuestWatchInfos(true), false)
    if #infos ~= #module.distanceOrder then return true end
    for index, info in ipairs(infos) do
        if info.quest:GetID() ~= module.distanceOrder[index] then return true end
    end
    return false
end

local elapsed = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < CHECK_EVERY then return end
    elapsed = 0
    if not (host:IsReady() and Order:Mode() == "distance" and Order:IsOn() and T.Frame:IsShown() and not T.Frame:IsCollapsed()) then return end
    for _, key in ipairs({ "quest", "campaign" }) do
        local module = T.modules and T.modules[key]
        if module and module:IsShown() and not module:IsCollapsed() and Order:Changed(module) then
            module:MarkDirty()
        end
    end
end)

host:OnSettingChanged(function(key)
    if key == "*" or key == "questSort" or key == "sortFocusedFirst" then
        for _, name in ipairs({ "quest", "campaign" }) do
            local module = T.modules and T.modules[name]
            if module then module.distanceOrder = nil; module:MarkDirty() end
        end
    end
end)
