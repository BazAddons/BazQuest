-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: track quests in your zone
--
-- When you arrive in a zone, every quest in your log that is there gets
-- tracked. When you leave, the quests BazQuest tracked that way are
-- untracked again (if that option is on). Quests you tracked yourself are
-- never untracked, and a quest you untrack by hand stays untracked until
-- you next arrive in its zone. Remembered per character.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local AutoTrack = {}
T.AutoTrack = AutoTrack

local MAX_WATCHES = Constants and Constants.QuestWatchConsts and Constants.QuestWatchConsts.MAX_QUEST_WATCHES or 25

function AutoTrack:IsOn() return host:Get("enabled") and host:Get("autoTrackZone") end

local function Tracked()
    BazQuestCharDB = type(BazQuestCharDB) == "table" and BazQuestCharDB or {}
    BazQuestCharDB.autoTracked = type(BazQuestCharDB.autoTracked) == "table" and BazQuestCharDB.autoTracked or {}
    return BazQuestCharDB.autoTracked
end

local function IsWatched(questID)
    for index = 1, C_QuestLog.GetNumQuestWatches() do
        if C_QuestLog.GetQuestIDForQuestWatchIndex(index) == questID then return true end
    end
    return false
end

function AutoTrack:Run()
    if not self:IsOn() then return end
    local View = T.QuestView
    local here = View:PlayerZone()
    if not here then return end
    local tracked = Tracked()

    -- Forget quests that are no longer tracked (finished, or untracked by hand).
    for questID in pairs(tracked) do
        if not IsWatched(questID) then tracked[questID] = nil end
    end

    if host:Get("untrackOnLeave") then
        local focused = C_SuperTrack.GetSuperTrackedQuestID()
        for questID in pairs(tracked) do
            if questID ~= focused and not View:IsHere(questID, here) then
                C_QuestLog.RemoveQuestWatch(questID)
                tracked[questID] = nil
            end
        end
    end

    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        if C_QuestLog.GetNumQuestWatches() >= MAX_WATCHES then break end
        local entry = C_QuestLog.GetInfo(index)
        local questID = entry and not entry.isHeader and not entry.isHidden and not entry.isTask and entry.questID
        if questID and not C_QuestLog.IsQuestBounty(questID) and not IsWatched(questID) and View:IsHere(questID, here) then
            C_QuestLog.AddQuestWatch(questID)
            tracked[questID] = true
        end
    end
end

-- Untracks everything auto-tracking added (when it is switched off).
function AutoTrack:Undo()
    local tracked = Tracked()
    for questID in pairs(tracked) do
        if IsWatched(questID) then C_QuestLog.RemoveQuestWatch(questID) end
        tracked[questID] = nil
    end
end

-- Map data settles a moment after arriving, so wait briefly.
local pending
local function Soon()
    if pending or not host:IsReady() then return end
    pending = true
    C_Timer.After(1, function()
        pending = nil
        AutoTrack:Run()
    end)
end
AutoTrack.Soon = Soon

-- A new quest in this zone is tracked on its own; the rest of the zone is
-- left as you have it until you next arrive.
function AutoTrack:Accepted(questID)
    if not (self:IsOn() and questID) or IsWatched(questID) then return end
    if C_QuestLog.GetNumQuestWatches() >= MAX_WATCHES then return end
    if T.QuestView:IsHere(questID, T.QuestView:PlayerZone()) then
        C_QuestLog.AddQuestWatch(questID)
        Tracked()[questID] = true
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("QUEST_ACCEPTED")
events:SetScript("OnEvent", function(_, event, questID)
    if event == "QUEST_ACCEPTED" then
        if host:IsReady() then C_Timer.After(0.5, function() AutoTrack:Accepted(questID) end) end
    else
        Soon()
    end
end)

host:OnSettingChanged(function(key)
    if not host:IsReady() then return end
    if key == "autoTrackZone" then
        if host:Get("autoTrackZone") then Soon() else AutoTrack:Undo() end
    elseif key == "untrackOnLeave" and host:Get("untrackOnLeave") then
        Soon()
    end
end)
