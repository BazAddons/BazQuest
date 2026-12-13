-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: accept and hand in for you
--
-- With Accept quests on, a quest a quest giver offers is accepted as soon
-- as it opens. With Hand in quests on, a finished quest is handed in: the
-- giver's list picks it, the progress page completes it and the reward
-- page takes the reward. Holding Shift while you talk to a quest giver
-- skips both, so you can read the text.
--
-- Some quests always wait for you:
--   * a quest that lets you choose a reward
--   * a quest that costs money to hand in
--   * a PvP quest, which asks you to confirm
--   * a gray quest, too low to be worth the time
---------------------------------------------------------------------------
local host = BazQuest

local Auto = {}
host.Tracker.AutoQuest = Auto

local function Accepting() return host:Get("enabled") and host:Get("autoAccept") and not IsShiftKeyDown() end
local function HandingIn() return host:Get("enabled") and host:Get("autoTurnIn") and not IsShiftKeyDown() end

-- The giver's list (gossip window): one quest a time. Choosing one opens
-- its page, and the list comes back afterwards with the next.
function Auto:Gossip()
    if HandingIn() then
        for _, quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
            if quest.isComplete and quest.questID then
                C_GossipInfo.SelectActiveQuest(quest.questID)
                return
            end
        end
    end
    if Accepting() then
        for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            if not quest.isTrivial and quest.questID then
                C_GossipInfo.SelectAvailableQuest(quest.questID)
                return
            end
        end
    end
end

-- The same list, from a quest giver who only has quests (greeting window).
function Auto:Greeting()
    if HandingIn() then
        for index = 1, GetNumActiveQuests() do
            local _, isComplete = GetActiveTitle(index)
            if isComplete then
                SelectActiveQuest(index)
                return
            end
        end
    end
    if Accepting() then
        for index = 1, GetNumAvailableQuests() do
            local isTrivial = GetAvailableQuestInfo(index)
            if not isTrivial then
                SelectAvailableQuest(index)
                return
            end
        end
    end
end

function Auto:Detail()
    if not Accepting() or QuestFlagsPVP() then return end
    -- A quest the game accepts by itself needs nothing from us.
    if QuestGetAutoAccept and QuestGetAutoAccept() then return end
    AcceptQuest()
end

function Auto:Progress()
    if HandingIn() and IsQuestCompletable() then CompleteQuest() end
end

function Auto:Complete()
    if not HandingIn() then return end
    local choices = GetNumQuestChoices() or 0
    if choices > 1 then return end
    local cost = GetQuestMoneyToGet()
    if cost and cost > 0 then return end
    GetQuestReward(choices)
end

local HANDLERS = {
    GOSSIP_SHOW = "Gossip",
    QUEST_GREETING = "Greeting",
    QUEST_DETAIL = "Detail",
    QUEST_PROGRESS = "Progress",
    QUEST_COMPLETE = "Complete",
}

host:OnInitialize(function()
    local events = CreateFrame("Frame")
    for event in pairs(HANDLERS) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event) Auto[HANDLERS[event]](Auto) end)
    Auto.events = events
end)
