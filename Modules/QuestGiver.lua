-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: at the quest giver
--
-- Reward marks: when a quest offers a choice, a green arrow on any choice
-- that is an upgrade for you, and a gold coin on the one that sells for the
-- most. The marking is BazLib's shared quest reward service, so with
-- BazLoot also installed each mark is drawn once.
---------------------------------------------------------------------------
local _, private = ...
local host = BazQuest

local Giver = {}
host.Tracker.QuestGiver = Giver

local Rewards = private.BazShared.QuestRewards
Giver.Rewards = Rewards

host:OnInitialize(function()
    Rewards:Register("BazQuest", {
        worth = function() return host:Get("enabled") and host:Get("rewardWorth") end,
        upgrade = function() return host:Get("enabled") and host:Get("rewardUpgrade") end,
    })
end)

host:OnSettingChanged(function(key)
    if key == "*" or key == "enabled" or key == "rewardWorth" or key == "rewardUpgrade" then Rewards:Refresh() end
end)
