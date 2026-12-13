-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: every setting, in one spec
--
-- Each entry names its default here, beside the control that changes it.
---------------------------------------------------------------------------
local host = BazQuest

local spec = { sections = {}, entries = {} }
host.settingsSpec = spec

local function Section(key, label, order) spec.sections[key] = { label = label, order = order } end

local order = 0
local function Add(section, key, label, kind, default, extra)
    order = order + 1
    local entry = extra or {}
    entry.key, entry.label, entry.type, entry.section, entry.order = key, label, kind, section, order
    if default ~= nil then
        host.defaults[key] = default
        entry.get = entry.get or function() return host:Get(key) end
        entry.set = entry.set or function(_, value) host:Set(key, value) end
    end
    spec.entries[#spec.entries + 1] = entry
    return entry
end

local function Button(section, key, label, func, extra)
    local entry = extra or {}
    entry.func = func
    return Add(section, key, label, "execute", nil, entry)
end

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
    desc = "Untick to drag the tracker by its header; it stays where you leave it. Even while locked, Shift-drag the header to move it. Right-click the header to lock it again. Also /bq unlock and /bq lock.",
    get = function() return host:Get("locked") or host:Get("followEditMode") end,
    set = function(_, value) host:SetTrackerLocked(value) end,
    disabled = Off,
})
Add("position", "alignMinimap", "Center under the minimap", "toggle", false, {
    desc = "Keeps the tracker's middle lined up with the middle of the minimap, so dragging it only moves it up and down. It follows the minimap if you move that in Edit Mode. Turning this on stops following Edit Mode for the tracker itself.",
    disabled = Off,
})
Button("position", "resetPosition", "Reset position", function()
    BazQuestDB.position = nil
    host:Set("followEditMode", true)
end, { desc = "Puts the tracker back where the game's tracker sits, following Edit Mode again.", disabled = Off })
Add("position", "height", "Height", "slider", 0, {
    live = true,
    min = 0, max = 1200, step = 10,
    desc = "How tall the tracker may grow. 0 reaches down to the bottom of the screen.",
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
    values = function() return host.Tracker.Fonts.Choices() end,
    sorting = function() return host.Tracker.Fonts.Sorted() end,
    desc = "The game's tracker font, DorisPP, or any font added through LibSharedMedia by SharedMedia packs and other addons.",
    disabled = Off,
})
Add("look", "trackerFontOutline", "Outline", "select", "", {
    values = function() return host.Tracker.Fonts.OUTLINES end,
    sorting = { "", "OUTLINE", "THICKOUTLINE" },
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
    desc = "The choice that sells to a vendor for the most gets a gold coin. If BazLoot is installed too, the coin is shared: it shows while either addon has it turned on.",
    disabled = Off,
})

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
host:RegisterSettingsSpec(host.name, spec)
