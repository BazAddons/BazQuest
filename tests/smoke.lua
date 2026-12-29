-- Loads BazQuest against the stubs, logs in and checks the tracker lays
-- out the fake quest log the way the game's tracker would.
local host = BazQuest
local T = host.Tracker

TestFire("PLAYER_LOGIN")
TestAdvance(0.1)
assert(host:IsReady(), "did not initialize")
assert(#TestPopups == 0, "unexpected notice with QuestieDB installed")

local function Check(condition, message) if not condition then error(message, 2) end end

-- The game's tracker is moved out of sight, not changed.
Check(ObjectiveTrackerFrame:GetParent() == BazQuestHiddenParent, "Blizzard tracker not hidden")
Check(T.Frame:IsShown(), "tracker not shown")

-- Follows Edit Mode: opacity 40, text size 14, placed on the game's tracker.
Check(T.Main.placement == "editmode", "not following Edit Mode")
Check(T.Frame.NineSlice:GetAlpha() == 0.4, "opacity not taken from Edit Mode: " .. tostring(T.Frame.NineSlice:GetAlpha()))
Check(select(2, T.Frame:GetPoint(1)) == ObjectiveTrackerFrame, "not anchored to the game's tracker")
-- Default position reaches the bottom of the right-hand column.
Check(T.Frame:GetHeight() == 800 - 100, "height " .. tostring(T.Frame:GetHeight()))

local quest, campaign = T.modules.quest, T.modules.campaign
Check(quest:IsShown() and campaign:IsShown(), "modules not shown")
local function CheckCount(n)
    Check(quest.Header.Text:GetText() == "Quests   |cffa0a0a0" .. n .. "/40|r", "quest log count")
    Check(campaign.Header.Text:GetText() == TRACKER_HEADER_CAMPAIGN_QUESTS, "campaign header changed")
end
CheckCount(5) -- Four watches, one untracked quest and three zone headers.
host:Set("showQuestLogCount", false)
TestAdvance(0.1)
Check(quest.Header.Text:GetText() == "Quests", "quest count toggle")
host:Set("showQuestLogCount", true)
TestAdvance(0.1)
CheckCount(5)

local function Block(module, id) return module:GetExistingBlock(id) end
Check(Block(quest, 101) and Block(quest, 103) and Block(quest, 104), "quest blocks missing")
Check(not Block(quest, 102), "campaign quest in the quest section")
Check(Block(campaign, 102), "campaign quest missing")

local boar = Block(quest, 101)
Check(boar.HeaderText:GetText() == "Boar Hunt", "header text")
local line = boar:GetExistingLine(1)
Check(line and line.Text:GetText() == "0/8 Boars slain", "objective text")
Check(line.Dash:IsShown(), "dash hidden on an open objective")
-- Header (12) + line spacing (6, BazQuest's default) + line (12)
Check(boar.height == 30, "block height " .. tostring(boar.height))

-- A finished quest shows "Ready for turn-in" and its quest item button.
local supplies = Block(quest, 103)
Check(supplies:GetExistingLine("QuestComplete").Text:GetText() == "Ready for turn-in", "ready line")
Check(supplies.ItemButton and supplies.ItemButton:GetAttribute("item") == "|Hitem:5000|h[Crate]|h", "item button")
Check(supplies.ItemButton:GetAttribute("type") == "item", "item button type")
Check(supplies.rightEdgeOffset < 0, "header not pushed in by the item button")

-- A finished objective on an open quest is shown complete, with no dash.
local shards = Block(quest, 104)
local done = shards:GetExistingLine(2)
Check(done and done.state == T.LineState.Completed and not done.Dash:IsShown(), "finished objective")

-- Order follows the watch list.
Check(quest.firstBlock == boar and boar.nextBlock == supplies and supplies.nextBlock == shards, "block order")

-- Completing an objective: line ticks, then the quest becomes ready.
TestQuests[101].objectives[1] = { "8/8 Boars slain", "monster", true }
TestFire("QUEST_LOG_UPDATE")
TestAdvance(0.1)
Check(boar:GetExistingLine(1).state == T.LineState.Completing, "objective did not animate")

-- Collapsing a section keeps its header only.
quest.Header.MinimizeButton.scripts.OnClick(quest.Header.MinimizeButton)
TestAdvance(0.1)
Check(quest:IsCollapsed() and not quest.ContentsFrame:IsShown(), "section did not collapse")
Check(BazQuestDB.moduleCollapsed.quest == true, "collapse not saved")
local getEntries = C_QuestLog.GetNumQuestLogEntries
C_QuestLog.GetNumQuestLogEntries = function() return #TestLog, 40 end
TestFire("QUEST_LOG_UPDATE")
TestAdvance(0.1)
CheckCount(40)
C_QuestLog.GetNumQuestLogEntries = getEntries
TestFire("QUEST_LOG_UPDATE")
TestAdvance(0.1)
CheckCount(5)
quest.Header.MinimizeButton.scripts.OnClick(quest.Header.MinimizeButton)
TestAdvance(0.1)
Check(not quest:IsCollapsed(), "section did not expand")

-- Collapsing the whole tracker hides every section.
T.Frame.Header.MinimizeButton.scripts.OnClick(T.Frame.Header.MinimizeButton)
TestAdvance(0.1)
Check(not quest:IsShown() and T.Frame:IsShown(), "tracker did not collapse")
T.Frame.Header.MinimizeButton.scripts.OnClick(T.Frame.Header.MinimizeButton)
TestAdvance(0.1)
Check(quest:IsShown(), "tracker did not expand")

-- Quest pop-up for an auto-complete quest appears above the quests.
TestFire("QUEST_AUTOCOMPLETE", 104)
TestAdvance(0.1)
local popUp = quest:GetExistingBlock("104COMPLETE", "BazQuestAutoQuestPopUpBlock")
Check(popUp and popUp:IsShown(), "pop-up missing")
Check(quest.firstBlock == popUp, "pop-up not first")
popUp.mouseOver = true
popUp.scripts.OnMouseUp(popUp, "LeftButton", true)
TestAdvance(0.1)
Check(TestShownComplete == 104 and #TestPopUps == 0, "pop-up click")

-- Header clicks open the quest; right-click builds the menu.
boar = Block(quest, 101)
boar.HeaderButton.scripts.OnClick(boar.HeaderButton, "LeftButton")
Check(TestOpenedQuest == 101, "header click without BazUI")
do
    local previous, target = BazUI
    local function clickTitle()
        TestOpenedQuest, target = nil, nil
        boar.HeaderButton.scripts.OnClick(boar.HeaderButton, "LeftButton")
    end
    BazUI = { OpenQuestJournal = function(_, id) target = id return true end }
    clickTitle()
    Check(target == 101 and not TestOpenedQuest, "BazUI opens the clicked quest by default")
    host:Set("useBazUIQuestLog", false)
    clickTitle()
    Check(not target and TestOpenedQuest == 101, "disabled BazUI routing")
    host:Set("useBazUIQuestLog", true)
    BazUI.OpenQuestJournal = function() return false end
    clickTitle()
    Check(TestOpenedQuest == 101, "BazUI declined the request")
    BazUI = previous
end
do
    local oldJournal, target = host.Journal
    host.Journal = { Available = function() return true end, OpenQuest = function(_, id) target = id end }
    TestOpenedQuest, TestShift = nil, true
    boar.HeaderButton.scripts.OnClick(boar.HeaderButton, "LeftButton")
    Check(target == 101 and not TestOpenedQuest, "shift click opens journal for tracked quest")
    TestShift, host.Journal = nil, oldJournal
end
boar.HeaderButton.scripts.OnClick(boar.HeaderButton, "RightButton")
Check(TestMenuGenerator, "no context menu")

-- Untracking removes the block.
C_QuestLog.RemoveQuestWatch(104)
TestFire("QUEST_WATCH_LIST_CHANGED", 104, false)
TestAdvance(0.1)
Check(not Block(quest, 104), "untracked quest still shown")

-- Placing it ourselves, with our own look.
host:Set("followEditMode", false)
host:Set("opacity", 75)
host:Set("textSize", 16)
TestAdvance(0.1)
Check(T.Main.placement == "own", "own placement")
Check(T.Frame.NineSlice:GetAlpha() == 0.75, "own opacity")

-- Hiding a section.
host:Set("module_campaign", false)
TestAdvance(0.1)
Check(not campaign:IsShown(), "campaign section still shown")
host:Set("module_campaign", true)
TestAdvance(0.1)
Check(campaign:IsShown(), "campaign section not back")

-- Edit Mode brings the game's tracker back while it is open.
EventRegistry:TriggerEvent("EditMode.Enter")
Check(ObjectiveTrackerFrame:GetParent() == UIParentRightManagedFrameContainer and not T.Frame:IsShown(), "edit mode enter")
EventRegistry:TriggerEvent("EditMode.Exit")
Check(ObjectiveTrackerFrame:GetParent() == BazQuestHiddenParent and T.Frame:IsShown(), "edit mode exit")

-- The game parents its tracker to the right-hand column again whenever the
-- interface comes back (Alt-Z, a cinematic). It must go straight back out
-- of sight, not show under ours until a reload.
local function GameSetsTrackerParent(parent)
    ObjectiveTrackerFrame:SetParent(parent)
    for _, hook in ipairs(TestHooks) do
        if hook[1] == ObjectiveTrackerFrame and hook[2] == "SetParent" then hook[3](ObjectiveTrackerFrame, parent) end
    end
end
GameSetsTrackerParent(UIParentRightManagedFrameContainer)
Check(ObjectiveTrackerFrame:GetParent() == BazQuestHiddenParent, "game's tracker shown again when the interface came back")
-- In combat it waits for combat to end.
TestCombat = true
GameSetsTrackerParent(UIParentRightManagedFrameContainer)
TestCombat = false
TestFire("PLAYER_REGEN_ENABLED")
Check(ObjectiveTrackerFrame:GetParent() == BazQuestHiddenParent, "game's tracker not hidden after combat")

-- Switching back to the game's tracker.
host:Command("blizzard")
Check(ObjectiveTrackerFrame:GetParent() == UIParentRightManagedFrameContainer and not T.Frame:IsShown(), "switch to Blizzard")
GameSetsTrackerParent(UIParentRightManagedFrameContainer)
Check(ObjectiveTrackerFrame:GetParent() == UIParentRightManagedFrameContainer, "game's tracker hidden while it is the one in use")
host:Command("blizzard")
Check(T.Frame:IsShown(), "switch back")

host:ResetSettings()
TestAdvance(0.1)
Check(T.Main.placement == "editmode", "reset did not follow Edit Mode again")

-- Unlocking while following Edit Mode keeps the tracker where it is.
Check(T.Main.placement == "editmode", "should follow Edit Mode before unlocking")
host:Command("unlock")
TestAdvance(0.1)
Check(T.Main.placement == "own" and not host:Get("followEditMode"), "unlock did not stop following Edit Mode")
Check(BazQuestDB.position and BazQuestDB.position.y == 800, "unlock did not keep the position")
Check(T.Frame.MoveOverlay:IsShown(), "drag outline not shown")
TestMenuGenerator = nil
T.Frame.Header.scripts.OnMouseUp(T.Frame.Header, "LeftButton")
Check(not TestMenuGenerator, "left click opened settings")
T.Frame.Header.scripts.OnMouseUp(T.Frame.Header, "RightButton")
Check(TestMenuGenerator and not host:Get("locked") and T.Frame.MoveOverlay:IsShown(), "unlocked tracker menu")
host:Command("lock")
TestMenuGenerator = nil
T.Frame.Header.scripts.OnMouseUp(T.Frame.Header, "RightButton")
Check(TestMenuGenerator and host:Get("locked") and not T.Frame.MoveOverlay:IsShown(), "locked tracker menu")
TestMenuGenerator = nil

-- Exercise the native anchored menu path at all four screen corners.
do
    local savedMenu, variants, anchors, root = Menu, MenuVariants, AnchorUtil, MenuUtil.CreateRootMenuDescription
    local position
    MenuVariants = { GetDefaultContextMenuMixin = function() return {} end }
    MenuUtil.CreateRootMenuDescription = function() return {} end
    AnchorUtil = { CreateAnchor = function(...) return { ... } end }
    Menu = { PopulateDescription = function() end, GetManager = function()
        return { OpenMenu = function(_, _, _, anchor) position = anchor end }
    end }
    for _, corner in ipairs({"TOPRIGHT", "BOTTOMLEFT", "TOPLEFT", "BOTTOMRIGHT"}) do
        local bar = CreateFrame("Frame")
        local right, high = corner:find("RIGHT"), corner:find("TOP")
        function bar:GetCenter() return right and 950 or 10, high and 530 or 10 end
        function bar:GetEffectiveScale() return 2 end
        T:OpenHeaderMenu(bar)
        Check(position[1] == corner and position[2] == bar and position[3] ==
            ((high and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT")), "menu placement " .. corner)
    end
    Menu, MenuVariants, AnchorUtil, MenuUtil.CreateRootMenuDescription = savedMenu, variants, anchors, root
end

-- Locked: a plain drag does nothing, a Shift-drag moves it.
host:ResetSettings()
TestAdvance(0.1)
local header = T.Frame.Header
header.scripts.OnDragStart(header)
Check(not T.Frame.dragging and T.Main.placement == "editmode", "plain drag moved a locked tracker")
TestShift = true
header.scripts.OnDragStart(header)
Check(T.Frame.dragging and not host:Get("followEditMode"), "Shift-drag did not start moving")
header.scripts.OnDragStop(header)
TestShift = nil
Check(host:Get("locked") and BazQuestDB.position, "Shift-drag should keep it locked and save the place")

-- Nearest first, with no flip-flopping between near-equal distances.
TestWatches = { 101, 103, 104 }
TestSuperTracked = 0
host:Set("followEditMode", true)
local function Order()
    local ids, block = {}, quest.firstBlock
    while block do ids[#ids + 1] = block.id; block = block.nextBlock end
    return table.concat(ids, ",")
end
TestDistances = { [101] = 300, [103] = 50, [104] = 120 }
TestAdvance(2.5)
Check(Order() == "103,104,101", "not nearest first: " .. Order())
TestDistances[104] = 45 -- closer, but not clearly (needs 10 yards)
TestAdvance(2.5)
Check(Order() == "103,104,101", "swapped on a near tie: " .. Order())
TestDistances[104] = 20
TestAdvance(2.5)
Check(Order() == "104,103,101", "clearly closer quest did not move up: " .. Order())
TestDistances[103] = nil -- on another continent: after the rest
TestAdvance(2.5)
Check(Order() == "104,101,103", "far-away quest not last: " .. Order())
TestSuperTracked = 101
TestFire("SUPER_TRACKING_CHANGED")
TestAdvance(0.1)
Check(Order() == "101,104,103", "focused quest not first: " .. Order())
host:Set("questSort", "game")
TestAdvance(0.1)
Check(Order() == "101,103,104", "game order not restored: " .. Order())

-- Fonts: the game's by default, LibSharedMedia when chosen.
Check(T.fontFile == nil, "default font should be the game's")
local registered = { Expressway = "Fonts\\Expressway.ttf" }
LibStub = function(name) if name == "LibSharedMedia-3.0" then return {
    List = function() return { "Expressway" } end,
    Fetch = function(_, _, font) return registered[font] end,
} end end
Check(host:FontChoices(T.Fonts.PICKER)["lsm:Expressway"] == "Expressway", "shared media font not listed")
Check(host:FontOrder(T.Fonts.PICKER)[1] == "game", "game font not first")
host:Set("trackerFont", "lsm:Expressway")
host:Set("trackerFontOutline", "OUTLINE")
Check(T.fontFile == "Fonts\\Expressway.ttf" and T.fontFlags == "OUTLINE", "font not applied")
Check(select(1, T.LineFont:GetFont()) == "Fonts\\Expressway.ttf", "line font not changed")
host:Set("trackerFont", "game")
host:Set("trackerFontOutline", "")
Check(T.fontFile == nil, "game font not restored")

-- Other sorts.
local function Sorted(mode)
    host:Set("questSort", mode)
    TestAdvance(0.1)
    return Order()
end
TestSuperTracked = 0
Check(Sorted("level") == "103,104,101", "level sort: " .. Order())
Check(Sorted("name") == "101,103,104", "name sort: " .. Order())
Check(Sorted("progress") == "103,101,104", "progress sort: " .. Order())
host:Set("questSort", "game")

-- Only this zone: Westfall's quest is left out, and counted.
host:Set("questFilter", "trackedZone")
TestAdvance(0.1)
Check(Order() == "101,104,elsewhere", "zone filter: " .. Order())
local elsewhere = quest:GetExistingBlock("elsewhere", "BazQuestElsewhereLine")
Check(elsewhere.HeaderText:GetText() == "+1 quest in other zones", "elsewhere text")
Check(TestWatches[2] == 103, "filter must not untrack")
elsewhere.scripts = elsewhere.scripts or {}
elsewhere.HeaderButton.scripts.OnClick(elsewhere.HeaderButton, "LeftButton")
TestAdvance(0.1)
Check(Order() == "101,103,104,elsewhere", "show elsewhere: " .. Order())
elsewhere = quest:GetExistingBlock("elsewhere", "BazQuestElsewhereLine")
elsewhere.HeaderButton.scripts.OnClick(elsewhere.HeaderButton, "LeftButton")
TestAdvance(0.1)
-- The focused quest always shows.
TestSuperTracked = 103
TestFire("SUPER_TRACKING_CHANGED")
TestAdvance(0.1)
Check(Order() == "101,103,104", "focused quest hidden: " .. Order())
TestSuperTracked = 0
TestFire("SUPER_TRACKING_CHANGED")
-- Every quest here, tracked or not.
host:Set("questFilter", "allZone")
TestAdvance(0.1)
Check(Order() == "101,104,105,elsewhere", "all quests here: " .. Order())
-- Traveling to Westfall.
TestPlayerMap = 3
TestFire("ZONE_CHANGED_NEW_AREA")
TestAdvance(0.1)
Check(Order() == "103,elsewhere", "after traveling: " .. Order())
TestPlayerMap = 2
host:Set("questFilter", "tracked")

-- Zone headers, your zone first.
TestPlayerMap = 3
host:Set("groupByZone", true)
TestAdvance(0.1)
Check(Order() == "zone:Westfall,103,zone:Elwynn Forest,101,104", "groups: " .. Order())
local heading = quest:GetExistingBlock("zone:Elwynn Forest", "BazQuestZoneHeader")
heading.ToggleButton.scripts.OnClick(heading.ToggleButton)
TestAdvance(0.1)
Check(Order() == "zone:Westfall,103,zone:Elwynn Forest", "fold a zone: " .. Order())
Check(quest:GetExistingBlock("zone:Elwynn Forest", "BazQuestZoneHeader").HeaderText:GetText():find("%(2%)"), "folded count")
quest:GetExistingBlock("zone:Elwynn Forest", "BazQuestZoneHeader").ToggleButton.scripts.OnClick(heading.ToggleButton)
TestAdvance(0.1)
host:Set("collapseOtherZones", true)
TestAdvance(0.1)
Check(Order() == "zone:Westfall,103,zone:Elwynn Forest", "other zones not folded: " .. Order())
-- One zone only: no headings.
TestWatches = { 101, 104 }
TestFire("QUEST_WATCH_LIST_CHANGED")
TestAdvance(0.1)
Check(Order() == "101,104", "heading with one zone: " .. Order())
host:Set("groupByZone", false)
host:Set("collapseOtherZones", false)

-- Quest chains from QuestieDB.
TestWatches = { 101, 103, 104 }
TestPlayerMap = 2
TestFire("QUEST_WATCH_LIST_CHANGED")
TestAdvance(0.1)
Check(TestQuestieAsked[2] == "BazQuest", "QuestieDB not asked by name")
local shardsBlock = quest:GetExistingBlock(104)
Check(shardsBlock.HeaderText:GetText():find("%(2/4%)"), "chain tag missing: " .. tostring(shardsBlock.HeaderText:GetText()))
Check(not quest:GetExistingBlock(101).HeaderText:GetText():find("/"), "chain tag on a lone quest")

-- Hover details.
shardsBlock.HeaderButton.scripts.OnEnter(shardsBlock.HeaderButton)
local tip = table.concat(TestTooltip, "\n")
Check(tip:find("Boars have overrun"), "no description")
Check(tip:find("part 2 of 4") and tip:find("Next: Shards III") and tip:find("From Marshal Dughan %(Elwynn Forest%)"), "no chain lines: " .. tip)
Check(tip:find("Turn in to Marshal Dughan"), "no turn-in line")
Check(tip:find("1,250") or tip:find("1250"), "no experience")
Check(tip:find("Shard Ring"), "no reward item")
host:Set("chainInTitle", false)
TestAdvance(0.1)
Check(not quest:GetExistingBlock(104).HeaderText:GetText():find("2/4"), "chain tag not removed")

-- Distance and direction.
TestDistances = { [101] = 100, [104] = 1500 }
TestAdvance(0.3)
local boarBlock = quest:GetExistingBlock(101)
Check(boarBlock.DistanceText:GetText() == "100 yd", "distance: " .. tostring(boarBlock.DistanceText:GetText()))
Check(quest:GetExistingBlock(104).DistanceText:GetText() == "1.5k yd", "long distance")
Check(boarBlock.DistanceArrow:IsShown(), "no arrow for a quest on this map")
Check(not quest:GetExistingBlock(104).DistanceArrow:IsShown(), "arrow for a quest off this map")
Check(boarBlock.rightEdgeOffset == 0, "objective lines should keep their width")
host:Set("questDistance", false)
TestAdvance(0.1)
Check(not quest:GetExistingBlock(101).DistanceText:IsShown(), "distance not hidden")

-- Tracking the zone's quests, and untracking them on leaving.
TestWatches = { 103 } -- Westfall's, tracked by hand
TestPlayerMap = 2
host:Set("autoTrackZone", true)
TestAdvance(1.1)
local sortedWatches = {}
for i, id in ipairs(TestWatches) do sortedWatches[i] = id end
table.sort(sortedWatches)
local watched = table.concat(sortedWatches, ",")
Check(watched == "101,102,103,104,105", "auto-track: " .. watched)
TestPlayerMap = 3
TestFire("ZONE_CHANGED_NEW_AREA")
TestAdvance(1.1)
Check(table.concat(TestWatches, ",") == "103", "untrack on leave: " .. table.concat(TestWatches, ","))
TestPlayerMap = 2
TestFire("ZONE_CHANGED_NEW_AREA")
TestAdvance(1.1)
host:Set("autoTrackZone", false)
Check(table.concat(TestWatches, ",") == "103", "turning off did not undo: " .. table.concat(TestWatches, ","))

-- Tracker scale grows from the middle: the right edge moves out by half
-- the extra width (260 wide: 130 * 1.5 - 130 = 65).
local trackerFrame = BazQuestTrackerFrame
host:Set("followEditMode", false)
host:Set("position", { x = 1000, y = 700 })
host:Set("trackerScale", 150)
Check(math.abs(trackerFrame:GetScale() - 1.5) < 0.001, "scale not applied")
local _, _, _, px, py = trackerFrame:GetPoint(1)
Check(math.abs(px - 1065 / 1.5) < 0.01 and math.abs(py - 700 / 1.5) < 0.01, "scaled position: " .. tostring(px) .. "," .. tostring(py))
host:Set("trackerScale", 100)
Check(math.abs(trackerFrame:GetScale() - 1) < 0.001, "scale not reset")
Check(math.abs(BazQuestDB.position.x - 1000) < 0.01, "scaling back did not return: " .. BazQuestDB.position.x)

-- The circle is offset inside a scaled cluster. Moving the tracker must
-- leave the minimap's vertical anchor and the tracker's saved position alone.
do
    MinimapCluster = CreateFrame("Frame", nil, UIParent)
    local cluster = MinimapCluster
    local originalParent = Minimap:GetParent()
    cluster.MinimapContainer = CreateFrame("Frame", nil, cluster)
    Minimap:SetParent(cluster.MinimapContainer)
    function cluster:SetPointBase(...)
        assert(not TestCombat, "moved minimap in combat")
        self.points[1] = { ... }
    end
    function cluster:SetPoint() error("changed Edit Mode snapping") end
    cluster:SetPointBase("TOPLEFT", UIParent, "TOPLEFT", 600, -50)
    function cluster:GetEffectiveScale() return 1.25 end
    function cluster:GetLeft() return self.points[1][4] end
    function cluster:GetRight() return self:GetLeft() + 200 end
    function Minimap:GetCenter() return (cluster:GetLeft() + 110) * 1.25, 600 end
    local target = 870
    function trackerFrame:GetCenter() return target, 300 end
    host:Set("position", { x = 1000, y = 700 })
    host:Set("alignMinimap", true)
    Check(Minimap:GetCenter() == target and cluster.points[1][5] == -50, "minimap alignment")
    local _, _, _, ax, ay = trackerFrame:GetPoint(1)
    Check(ax == 1000 and ay == 700, "minimap moved the tracker")
    TestShift = true
    trackerFrame.Header.scripts.OnDragStart()
    target = 950
    TestAdvance(0.05)
    Check(Minimap:GetCenter() == target and cluster.points[1][5] == -50, "map did not follow drag")
    trackerFrame.Header.scripts.OnDragStop()
    TestShift = nil
    target = 60
    TestAdvance(0.3)
    Check(cluster:GetLeft() == 0, "map moved off left screen edge")
    target = 950
    TestAdvance(0.3)
    Check(Minimap:GetCenter() == target, "alignment did not resume away from screen edge")
    host:Set("alignMinimap", false)
    Check(cluster:GetLeft() == 600, "minimap was not restored")
    host:Set("followEditMode", true)
    host:Set("alignMinimap", true)
    Check(host:Get("followEditMode") and Minimap:GetCenter() == target, "alignment disabled Follow Edit Mode")
    target = 780
    TestAdvance(0.3)
    Check(Minimap:GetCenter() == target, "minimap missed managed tracker movement")
    host:Set("enabled", false)
    Check(cluster:GetLeft() == 600, "disabling tracker left minimap aligned")
    host:Set("enabled", true)
    Check(Minimap:GetCenter() == target, "enabling tracker did not align minimap")
    EventRegistry:TriggerEvent("EditMode.Enter")
    Check(cluster:GetLeft() == 600, "minimap still aligned in Edit Mode")
    cluster:SetPointBase("TOPLEFT", UIParent, "TOPLEFT", 500, -75)
    EventRegistry:TriggerEvent("EditMode.Exit")
    Check(Minimap:GetCenter() == target and cluster.points[1][5] == -75, "lost Edit Mode height")
    TestCombat = true
    host:Set("alignMinimap", false)
    TestCombat = false
    TestFire("PLAYER_REGEN_ENABLED")
    Check(cluster:GetLeft() == 500 and cluster.points[1][5] == -75, "lost new map position")
    host:Set("alignMinimap", true)
    cluster:SetPointBase("TOPLEFT", UIParent, "TOPLEFT", 300, -40)
    host:Set("alignMinimap", false)
    Check(cluster:GetLeft() == 300, "overwrote a replacement layout")
    host:Set("followEditMode", false)
    Minimap:SetParent(originalParent)
    trackerFrame.GetCenter, Minimap.GetCenter, MinimapCluster = nil, nil, nil
end

-- Spacing settings reach the modules.
host:Set("lineSpacing", 9)
host:Set("questSpacing", 20)
Check(quest.lineSpacing == 9 and quest.fromBlockOffsetY == -20, "spacing not applied")
host:Set("lineSpacing", 6)
host:Set("questSpacing", 14)

-- Reward marks through BazLib: an upgrade arrow and the worth-the-most coin.
do
    local Rewards = host.Tracker.QuestGiver.Rewards
    local links = { TestLink(12345, "Lionheart Helm"), TestLink(2589, "Linen Cloth") }
    GetQuestItemLink = function(kind, id) return kind == "choice" and links[id] or nil end
    GetQuestItemInfo = function(kind, id) return "Item", 1, 1, 1, true, 1 end
    local worn = {}
    GetInventoryItemLink = function(_, slot) return worn[slot] end
    local frame = CreateFrame("Frame")
    frame.RewardButtons = {}
    for i = 1, 2 do
        local b = CreateFrame("Button", nil, frame)
        b.type, b.objectType = "choice", "item"
        b.GetID = function() return i end
        frame.RewardButtons[i] = b
    end
    local function Shown(i, key) local m = frame.RewardButtons[i][key] return m and m:IsShown() or false end
    Rewards:Scan(frame, false)
    Check(Shown(1, "bazUpgradeMark") and not Shown(2, "bazUpgradeMark"), "helm should be an upgrade over an empty head")
    Check(Shown(2, "bazWorthMark") and not Shown(1, "bazWorthMark"), "linen sells for the most")
    worn[1] = TestLink(12345, "Lionheart Helm")
    Rewards:Scan(frame, false)
    Check(not Shown(1, "bazUpgradeMark"), "same item level is not an upgrade")
    worn[1] = nil
    host:Set("rewardUpgrade", false)
    Rewards:Scan(frame, false)
    Check(not Shown(1, "bazUpgradeMark"), "upgrade setting off")
    host:Set("rewardWorth", false)
    Rewards:Scan(frame, false)
    Check(not Shown(2, "bazWorthMark"), "worth setting off")
    host:Set("rewardUpgrade", true)
    host:Set("rewardWorth", true)
end

-- BazLib's launcher draws the minimap button.
host.launcher:SetMode("minimap")
local mmb = _G.BazQuestMinimapButton
Check(mmb and mmb:IsShown(), "minimap button missing")
host.launcher:SetMode("off")
Check(not mmb:IsShown(), "minimap button not hidden")
host.launcher:SetMode("minimap")
local opened
local realShow = host.ShowOptions
host.ShowOptions = function() opened = true end
mmb.scripts.OnClick(mmb, "LeftButton")
host.ShowOptions = realShow
Check(opened, "left-click should open settings")

-- Accept and hand in: off by default; Shift skips; reward choices wait.
local calls = {}
local function Record(name) return function(...) calls[#calls + 1] = { name, ... } end end
local shift = false
IsShiftKeyDown = function() return shift end
C_GossipInfo = {
    GetActiveQuests = function() return { { questID = 11, isComplete = false }, { questID = 12, isComplete = true } } end,
    GetAvailableQuests = function() return { { questID = 21, isTrivial = true }, { questID = 22, isTrivial = false } } end,
    SelectActiveQuest = Record("active"), SelectAvailableQuest = Record("available"),
}
local choices, cost, pvp = 0, 0, false
GetNumQuestChoices = function() return choices end
GetQuestMoneyToGet = function() return cost end
QuestFlagsPVP = function() return pvp end
IsQuestCompletable = function() return true end
AcceptQuest, CompleteQuest, GetQuestReward = Record("accept"), Record("complete"), Record("reward")
TestFire("GOSSIP_SHOW"); TestFire("QUEST_DETAIL"); TestFire("QUEST_COMPLETE")
Check(#calls == 0, "auto quest acts while switched off")
host:Set("autoAccept", true); host:Set("autoTurnIn", true)
TestFire("GOSSIP_SHOW")
Check(calls[1][1] == "active" and calls[1][2] == 12, "finished quest not picked first")
host:Set("autoTurnIn", false); calls = {}
TestFire("GOSSIP_SHOW")
Check(calls[1][1] == "available" and calls[1][2] == 22, "gray quest picked, or next quest not offered")
host:Set("autoTurnIn", true); calls = {}
TestFire("QUEST_DETAIL"); TestFire("QUEST_PROGRESS"); TestFire("QUEST_COMPLETE")
Check(calls[1][1] == "accept" and calls[2][1] == "complete" and calls[3][1] == "reward" and calls[3][2] == 0, "quest pages not handled")
calls = {}; choices = 2; TestFire("QUEST_COMPLETE"); choices = 1; cost = 500; TestFire("QUEST_COMPLETE"); cost = 0
pvp = true; TestFire("QUEST_DETAIL"); pvp = false
shift = true; TestFire("GOSSIP_SHOW"); TestFire("QUEST_DETAIL"); shift = false
Check(#calls == 0, "reward choice, cost, PvP or Shift did not wait")
host:Set("autoAccept", false); host:Set("autoTurnIn", false)

-- Quest log: gray and finished quests hidden, the followed quest kept,
-- an emptied zone heading hidden and a folded one left alone.
local function Pool(list)
    return { EnumerateActive = function() local i = 0 return function() i = i + 1 return list[i] end end }
end
local function Row(fields) local f = CreateFrame("Frame"); for k, v in pairs(fields) do f[k] = v end; f:Show(); return f end
local zoneA, zoneB = { questLogIndex = 1 }, { questLogIndex = 5 }
local gray = Row({ questID = 101, info = { header = zoneA } })
local done = Row({ questID = 102, info = { header = zoneA } })
local followed = Row({ questID = 103, info = { header = zoneB } })
local normal = Row({ questID = 104, info = { header = zoneB } })
local headerA, headerB, folded = Row({ questLogIndex = 1 }), Row({ questLogIndex = 5 }), Row({ questLogIndex = 9 })
local objective = Row({ questID = 102 })
local pin = Row({ parent = gray })
local laidOut = false
local contents = CreateFrame("Frame")
contents.GetChildren = function() return pin end
contents.Layout = function() laidOut = true end
QuestScrollFrame = { Contents = contents, titleFramePool = Pool({ gray, done, followed, normal }),
    objectiveFramePool = Pool({ objective }), headerFramePool = Pool({ headerA, headerB, folded }) }
Enum.RelativeContentDifficulty = Enum.RelativeContentDifficulty or { Trivial = 0 }
C_PlayerInfo = { GetContentDifficultyQuestForPlayer = function(id) return id == 101 and 0 or 2 end }
C_QuestLog.IsComplete = function(id) return id == 102 or id == 103 end
C_SuperTrack = C_SuperTrack or {}
C_SuperTrack.GetSuperTrackedQuestID = function() return 103 end
local Log = T.QuestLog
Log:Tidy()
Check(gray:IsShown() and done:IsShown() and not laidOut, "quest log tidied while switched off")
host:Set("logHideGray", true); host:Set("logHideDone", true)
Log:Tidy()
Check(not gray:IsShown() and not done:IsShown() and followed:IsShown() and normal:IsShown(), "wrong quests hidden")
Check(not objective:IsShown() and not pin:IsShown(), "hidden quest's objective or map pin left behind")
Check(not headerA:IsShown() and headerB:IsShown() and folded:IsShown() and laidOut, "zone headings not tidied")
host:Set("logHideGray", false); host:Set("logHideDone", false)

-- The manual names only settings that exist.
Check(#host:UserGuideProblems(host.name) == 0, "every setting the manual names exists")

print("smoke test passed")
