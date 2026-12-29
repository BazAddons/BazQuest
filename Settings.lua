-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: every setting, in one spec
--
-- Each entry names its default here, beside the control that changes it.
---------------------------------------------------------------------------
local host = BazQuest

local Section, Add, Button = host:NewSettingsSpec()

local function FollowingEditMode() return host:Get("followEditMode") end
local function Off() return not host:Get("enabled") end

-- State kept between sessions that is not a setting.
host.defaults.collapsed = false
host.defaults.moduleCollapsed = {}

---------------------------------------------------------------------------
-- General
---------------------------------------------------------------------------

Section("general", "BazQuest", 1)
Add("general", "enabled", "Use BazQuest's tracker", "toggle", true, {
    desc = "Shows BazQuest's tracker in place of the game's. Untick to bring the game's tracker back. Also /bq blizzard.",
})

Section("position", "Position and size", 2)
Add("position", "followEditMode", "Follow Edit Mode", "toggle", true, {
    desc = "Sits exactly where the game's tracker would, and takes its height, background opacity and text size from Edit Mode. Move it in Edit Mode as usual. Untick to place and size it here instead.",
    disabled = Off,
})
Add("position", "locked", "Lock position", "toggle", true, {
    desc = "Untick to drag the tracker by its header; it stays where you leave it. Even while locked, Shift-drag the header to move it. Right-click the header and choose Lock position to lock it again. Also /bq unlock and /bq lock.",
    get = function() return host:Get("locked") or host:Get("followEditMode") end,
    set = function(_, value) host:SetTrackerLocked(value) end,
    disabled = Off,
})
Add("position", "alignMinimap", "Center minimap over tracker", "toggle", false, {
    desc = "The minimap follows the tracker left and right and stays at its current height. Untick to put the minimap back.",
    disabled = Off,
})
Button("position", "resetPosition", "Reset position", function()
    BazQuestDB.position = nil
    host:Set("followEditMode", true)
end, { desc = "Puts the tracker back where the game's tracker sits, following Edit Mode again.", disabled = Off })
Add("position", "height", "Height", "slider", 0, {
    live = true,
    min = 0, max = 1200, step = 10,
    desc = "Maximum tracker height. Set it to 0 to use the space down to the bottom of the screen. Use the mouse wheel to scroll one quest at a time.",
    disabled = function() return Off() or FollowingEditMode() end,
})

Section("look", "Look", 3)
Add("look", "textSize", "Text size", "slider", 12, {
    live = true,
    min = 12, max = 20, step = 1,
    desc = "The size of quest and objective text. Headers are two sizes larger.",
    disabled = function() return Off() or FollowingEditMode() end,
})
Add("look", "trackerScale", "Tracker scale", "slider", 100, {
    live = true,
    min = 50, max = 200, step = 5,
    desc = "How big the whole tracker is, in percent: headers, text, buttons and spacing together. It grows and shrinks from its middle, so it stays where it is.",
    disabled = Off,
})
Add("look", "lineSpacing", "Line spacing", "slider", 6, {
    live = true,
    min = 0, max = 16, step = 1,
    desc = "Room between the lines of a quest. The game's tracker uses 4.",
    disabled = Off,
})
Add("look", "questSpacing", "Quest spacing", "slider", 14, {
    live = true,
    min = 2, max = 30, step = 1,
    desc = "Room between one quest and the next. The game's tracker uses 10.",
    disabled = Off,
})
Add("look", "trackerFont", "Font", "select", "game", {
    values = function() return host:FontChoices(host.Tracker.Fonts.PICKER) end,
    sorting = function() return host:FontOrder(host.Tracker.Fonts.PICKER) end,
    desc = "The game's tracker font, DorisPP, or any font added through LibSharedMedia by SharedMedia packs and other addons.",
    disabled = Off,
})
Add("look", "trackerFontOutline", "Outline", "select", "", {
    values = function() return host.Tracker.Fonts.OUTLINES end,
    sorting = host.Tracker.Fonts.OUTLINE_ORDER,
    disabled = Off,
})
Add("look", "opacity", "Background opacity", "slider", 0, {
    live = true,
    min = 0, max = 100, step = 1,
    desc = "How dark the panel behind the tracker is. 0 shows no background.",
    disabled = function() return Off() or FollowingEditMode() end,
})

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------

Section("questOrder", "Order", 5)
Add("questOrder", "questSort", "Sort by", "select", "distance", {
    values = {
        game = "Game order",
        distance = "Nearest first",
        level = "Level, lowest first",
        name = "Name",
        progress = "Closest to done",
    },
    sorting = { "game", "distance", "level", "name", "progress" },
    desc = "How quests are ordered. Nearest first is checked every couple of seconds as you move, and quests elsewhere in the world follow in the game's order. Closest to done puts quests ready to hand in first.",
    disabled = Off,
})
Add("questOrder", "sortFocusedFirst", "Keep the focused quest at the top", "toggle", true, {
    desc = "The quest you have focused (super-tracked) stays first, whatever the order.",
    disabled = function() return Off() or host:Get("questSort") == "game" end,
})

Section("questZones", "Zones", 6)
Add("questZones", "questFilter", "Show", "select", "tracked", {
    values = {
        tracked = "Tracked quests",
        trackedZone = "Tracked quests in this zone",
        allZone = "All quests in this zone",
    },
    sorting = { "tracked", "trackedZone", "allZone" },
    desc = "Narrow the list to the zone you are in. A quest counts when its next objective, or its turn-in once complete, is in this zone. Nothing is untracked: a line at the bottom counts the quests left out and shows them on a click. The focused quest always shows. All quests in this zone adds quests from your log that you are not tracking.",
    disabled = Off,
})
Add("questZones", "groupByZone", "Group quests by zone", "toggle", false, {
    desc = "Puts the Quests section under the quest log's zone headings, your zone first. Click a heading to fold it. Headings only appear when quests come from more than one zone.",
    disabled = Off,
})
Add("questZones", "collapseOtherZones", "Fold other zones", "toggle", false, {
    desc = "Only your zone's heading starts open. Others open with a click until you change zone settings or reload.",
    disabled = function() return Off() or not host:Get("groupByZone") end,
})
Add("questZones", "autoTrackZone", "Track quests in this zone", "toggle", false, {
    desc = "When you arrive in a zone, every quest in your log that is there is tracked for you. A quest you accept here is tracked too. Turning this off untracks the quests it added.",
    disabled = Off,
})
Add("questZones", "untrackOnLeave", "Untrack them when you leave", "toggle", true, {
    desc = "Quests tracked for you are untracked again when you go to another zone. Quests you tracked yourself, and the focused quest, are never untracked.",
    disabled = function() return Off() or not host:Get("autoTrackZone") end,
})
host.defaults.zoneCollapsed = {}

Section("questDetails", "Details", 7)
Add("questDetails", "showQuestLogCount", "Show quest log count", "toggle", true, {
    desc = "Shows how many of your 40 quest log slots are used beside the Quests heading, including untracked quests.",
    disabled = Off,
})
Add("questDetails", "questTooltip", "Quest details on hover", "toggle", true, {
    desc = "Hovering a quest's title shows its description, rewards, experience and group size. With QuestieDB installed it also shows where the quest is handed in and what comes next in its chain.",
    disabled = Off,
})
Add("questDetails", "questDistance", "Distance and direction", "toggle", true, {
    desc = "Shows how far each quest is, with an arrow pointing the way when it is on your current map.",
    disabled = Off,
})
Add("questDetails", "chainInTitle", "Quest chain progress", "toggle", true, {
    desc = "Adds (2/5) after a quest that is part of a chain. Needs the QuestieDB addon.",
    disabled = function() return Off() or not (host.Tracker.QuestExtras and host.Tracker.QuestExtras.QuestieDB()) end,
})

---------------------------------------------------------------------------
-- Sections of the tracker
---------------------------------------------------------------------------

Section("questGiver", "At the quest giver", 8)
Add("questGiver", "rewardUpgrade", "Mark upgrades", "toggle", true, {
    desc = "When a quest lets you choose a reward, any choice with a higher item level than what you wear in that slot gets a green arrow. Its tooltip says both item levels.",
    disabled = Off,
})
Add("questGiver", "rewardWorth", "Mark the reward worth the most", "toggle", true, {
    desc = "The choice that sells to a vendor for the most gets a gold coin.",
    disabled = Off,
})

Add("questGiver", "autoAccept", "Accept quests", "toggle", false, {
    desc = "Accepts a quest as soon as a quest giver offers it. Gray quests, too low to be worth the time, and PvP quests still wait for you. Hold Shift while you talk to skip it.",
    disabled = Off,
})
Add("questGiver", "autoTurnIn", "Hand in quests", "toggle", false, {
    desc = "Hands in a finished quest as soon as you talk to its quest giver. A quest that lets you choose a reward, or that costs money to hand in, still waits for you. Hold Shift while you talk to skip it.",
    disabled = Off,
})

Section("questLog", "Quest log", 9)
Add("questLog", "useBazUIQuestLog", "Open tracked quests in BazUI", "toggle", true, {
    desc = "Click a quest title in the tracker to open it in BazUI. If BazUI is unavailable or this is off, the game's quest log opens instead.",
    disabled = Off,
})
Add("questLog", "logHideGray", "Hide gray quests", "toggle", false, {
    desc = "Leaves quests that are too low to be worth the time out of the quest log on the map. Nothing is abandoned: turn this off and they are back.",
    disabled = Off,
})
Add("questLog", "logHideDone", "Hide finished quests", "toggle", false, {
    desc = "Leaves quests that are ready to hand in out of the quest log on the map, so it shows only what is left to do. They still show in the tracker.",
    disabled = Off,
})

-- Every quest the game has, and which this character has done.
if host.Journal then
    Section("questJournal", "Quest Journal", 9.5)
    Button("questJournal", "openJournal", "Open the Quest Journal", function()
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then HideUIPanel(SettingsPanel) end
        host.Journal:Toggle()
    end, {
        desc = "Every quest in the game by zone, with what this character has done and what's left. In Quest Details, click Start or Turn In to set a waypoint. Also /bq journal, or middle-click the minimap button. Needs the QuestieDB addon.",
    })
end

Section("modules", "Sections", 10)
for _, row in ipairs({
    { "scenario", "Scenarios, dungeons and delves" },
    { "widget", "Zone status bars" },
    { "campaign", "Campaign quests" },
    { "quest", "Quests" },
    { "adventure", "Collections being tracked" },
    { "achievement", "Achievements" },
    { "monthly", "Traveler's Log" },
    { "initiative", "Endeavors" },
    { "professions", "Profession recipes" },
    { "bonus", "Bonus objectives" },
    { "worldquest", "World quests" },
}) do
    Add("modules", "module_" .. row[1], row[2], "toggle", true, { disabled = Off })
end

---------------------------------------------------------------------------
-- Reset
---------------------------------------------------------------------------

Section("reset", "Start over", 90)
Button("reset", "resetAll", "Reset all BazQuest settings", function() host:ResetSettings() end, {
    confirm = true, confirmText = "Reset every BazQuest setting to its default? Your launcher choice is kept.",
})

host.defaults.fontFace = host.defaults.fontFace or "baz"
