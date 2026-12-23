-- SPDX-License-Identifier: MIT
local _, private = ...
BazQuest.Journal = private.BazJournal
-- Reuse the tracker’s database connection.
function BazQuest.Journal.QuestieDB()
    return BazQuest.Tracker.QuestExtras.QuestieDB()
end
