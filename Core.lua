-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: host
--
-- BazQuest is our own objective tracker. It looks and behaves like the
-- game's, but every frame, layout and update is ours, so it can grow new
-- features without touching Blizzard's tracker (and spreading taint).
-- Saved settings, slash commands and start-up come from BazLib's BazHost.
---------------------------------------------------------------------------
local _, private = ...
BazQuest = private.BazHost:Create({
    title = "BazQuest",
    db = "BazQuestDB",
    slash = { "/bazquest", "/bq" },
    -- Keep folded sections and dismissed notices across settings resets.
    keep = { "collapsed", "moduleCollapsed", "hideQuestieDBNotice" },
    migrate = function(db)
        -- "Nearest quests first" became a Sort by choice.
        if db.sortByDistance ~= nil then
            if db.questSort == nil then db.questSort = db.sortByDistance and "distance" or "game" end
            db.sortByDistance = nil
        end
    end,
})
