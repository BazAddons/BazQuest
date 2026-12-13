-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: a tidier quest log
--
-- Leaves out of the game's quest log (on the map) the quests you choose
-- not to see there: gray quests, too low to be worth the time, and
-- finished quests waiting to be handed in. A zone heading left with
-- nothing under it goes too. The quest you are following always shows,
-- and nothing is abandoned or untracked: turn the setting off and every
-- quest is back.
--
-- The game builds the log in its own code; this runs right after, hides
-- the rows it was asked to, and lays the list out again.
---------------------------------------------------------------------------
local host = BazQuest

local Log = {}
host.Tracker.QuestLog = Log

local function Readable(value) return host.Tracker.Readable(value) end

function Log:IsActive()
    return host:Get("enabled") and (host:Get("logHideGray") or host:Get("logHideDone"))
end

function Log:ShouldHide(questID)
    if questID == Readable(C_SuperTrack.GetSuperTrackedQuestID()) then return false end
    if host:Get("logHideDone") and Readable(C_QuestLog.IsComplete(questID)) then return true end
    if host:Get("logHideGray") then
        local difficulty = Readable(C_PlayerInfo.GetContentDifficultyQuestForPlayer(questID))
        if difficulty == Enum.RelativeContentDifficulty.Trivial then return true end
    end
    return false
end

function Log:Tidy()
    if not self:IsActive() then return end
    local frame = QuestScrollFrame
    if not (frame and frame.titleFramePool and frame.Contents) then return end

    local hidden, shownUnder, hadUnder = {}, {}, {}
    for button in frame.titleFramePool:EnumerateActive() do
        local header = button.info and button.info.header
        local headerIndex = header and header.questLogIndex
        if headerIndex then hadUnder[headerIndex] = true end
        if button.questID and self:ShouldHide(button.questID) then
            hidden[button] = true
            button:Hide()
        elseif headerIndex then
            shownUnder[headerIndex] = true
        end
    end
    if not next(hidden) then return end

    -- Their objective lines and map pins, which hang off the row.
    local hiddenQuest = {}
    for button in pairs(hidden) do hiddenQuest[button.questID] = true end
    for objective in frame.objectiveFramePool:EnumerateActive() do
        if hiddenQuest[objective.questID] then objective:Hide() end
    end
    for _, child in ipairs({ frame.Contents:GetChildren() }) do
        if child.parent and hidden[child.parent] then child:Hide() end
    end

    -- A zone heading whose quests are all hidden. A folded heading shows
    -- no quests anyway, so it never counts as emptied.
    for header in frame.headerFramePool:EnumerateActive() do
        local index = header.questLogIndex
        if index and hadUnder[index] and not shownUnder[index] then header:Hide() end
    end

    frame.Contents:Layout()
end

host:OnInitialize(function()
    if type(QuestLogQuests_Update) == "function" then
        hooksecurefunc("QuestLogQuests_Update", function() Log:Tidy() end)
    end
end)
