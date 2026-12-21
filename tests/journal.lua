-- The Quest Journal's data, against a small fake QuestieDB: which zone
-- each quest lands in, what counts, and where its quest giver stands.
local host = BazQuest
local J = host.Journal
local function Check(condition, message) if not condition then error(message, 2) end end
Check(J, "journal missing on Forever")

-- The player: a level 10 Human (race 1) Warrior (class 1) with no professions.
function UnitRace() return "Human", "Human", 1 end
function UnitClass() return "Warrior", "WARRIOR", 1 end
function UnitLevel() return 10 end
function GetProfessions() return nil end
function GetProfessionInfo() return nil end

-- The tracker shares these, so they are swapped in only around the checks.
local done = { [1] = true, [5] = true }
local realDone, realIndex = C_QuestLog.IsQuestFlaggedCompleted, C_QuestLog.GetLogIndexForQuestID
local function Swap()
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] == true end
    C_QuestLog.GetLogIndexForQuestID = function(id) return id == 2 and 1 or nil end
end
local function Restore()
    C_QuestLog.IsQuestFlaggedCompleted, C_QuestLog.GetLogIndexForQuestID = realDone, realIndex
end

local AREAS = { [12] = "Elwynn Forest", [6170] = "Northshire", [1581] = "The Deadmines", [40] = "Westfall" }
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(id) return AREAS[id] end
C_Map.GetMapInfo = function(id)
    if id == 1429 then return { name = "Elwynn Forest", mapType = 3, parentMapID = 1415 } end
    if id == 1415 then return { name = "Eastern Kingdoms", mapType = 2, parentMapID = 947 } end
end
Enum = Enum or {}
Enum.UIMapType = { Continent = 2 }

local quests = {
    -- id = { name, level, zone, races, classes, special, flags, exclusive, breadcrumbFor }
    [1] = { "Done in Northshire", 1, 6170 },
    [2] = { "In the log", 2, 12 },
    [3] = { "Still open", 3, 12 },
    [4] = { "Orcs only", 3, 12, 2 },
    [5] = { "Chose this one", 4, 12 },
    [6] = { "The other choice", 4, 12, nil, nil, nil, nil, { 5 } },
    [7] = { "Daily", 5, 12, nil, nil, 1 },
    [8] = { "Deadmines quest", 18, 1581 },
    [9] = { "Mage only", 4, -161, nil, 128 },
    [10] = { "<NYI> Junk", 1, 12 },
}
local function Field(index) return function(id) local q = quests[id]; return q and q[index] end end
local lib = {
    Quest = {
        GetAllIds = function() local ids = {} for id in pairs(quests) do ids[#ids + 1] = id end table.sort(ids) return ids end,
        name = Field(1), questLevel = Field(2), requiredLevel = Field(2), zoneOrSort = Field(3),
        requiredRaces = Field(4), requiredClasses = Field(5), specialFlags = Field(6), questFlags = Field(7),
        exclusiveTo = Field(8), breadcrumbForQuestId = Field(9), availableUntilCompleted = function() end,
        requiredSkill = function() end,
        nextQuestInChain = function(id) if id == 1 then return 2 end end,
        preQuestSingle = function(id) if id == 3 then return { 2 } end end,
        childQuests = function(id) if id == 3 then return { 7, 8 } end end,
        objectivesText = function(id) if id == 3 then return { "Speak with Marshal McBride." } end end,
        finishedBy = function(id) if id == 3 then return { { 100 } } end end,
        startedBy = function(id) if id == 3 then return { { 100 } } end end,
    },
    Npc = {
        name = function() return "Marshal McBride" end,
        spawns = function() return { [12] = { { 48.2, 42.1 } } } end,
    },
    Enum = { raceMaskById = { [1] = 1, [2] = 2 } },
    Support = { Get = function(name)
        if name ~= "ZoneDB" then return nil end
        return { private = {
            subZoneToParentZone = "return { [6170] = 12 }",
            areaIdToUiMapId = "return { [12] = 1429 }",
            dungeons = { [1581] = { "The Deadmines", nil, 40, {} } },
        } }
    end },
}
host.Tracker.QuestExtras.QuestieDB = function() return lib end
Check(J:Available(), "QuestieDB not seen")

local tracker = host.Tracker
local header = tracker.Frame.Header
Check(header.journalButton, "book missing at login with QuestieDB")
local book = header.journalButton
local edge, anchor, side, gap = book:GetPoint()
Check(edge == "RIGHT" and anchor == header.MinimizeButton and side == "LEFT" and gap == -2, "book spacing")
-- The header artwork can overhang the screen. Keep the controls together
-- and inside the right edge, including during a drag at a different scale.
do
    local frame = tracker.Frame
    local section = tracker.modules.quest.Header
    local function x(h) return select(4, h.MinimizeButton:GetPoint()) end
    local primary, secondary = x(header), x(section)
    function frame:GetEffectiveScale() return 1.5 end
    local room = 0
    function frame:GetRight() return UIParent:GetRight() / 1.5 - room end
    frame.dragFollower.scripts.OnUpdate()
    Check(x(header) <= -4 and x(section) <= -4, "buttons outside the screen")
    Check(primary - x(header) == secondary - x(section), "uneven button shift")
    Check(select(2, book:GetPoint()) == header.MinimizeButton and select(4, book:GetPoint()) == gap, "book detached")
    room = 8
    frame.dragFollower.scripts.OnUpdate()
    Check(x(section) == 4, "buttons did not slide back during drag")
    frame.GetRight, frame.GetEffectiveScale = nil, nil
    frame:UpdateHeaderPosition()
    Check(x(header) == primary and x(section) == secondary, "header button positions not restored")
end
Check(not rawget(header, "FilterButton"), "unexpected tracker menu button")
tracker:SetupJournalButton()
Check(header.journalButton == book and header.Text:GetWidth() == 208, "duplicate book")
local journalFrame = CreateFrame("Frame")
J.UI.frame = journalFrame
journalFrame:Hide()
book:GetScript("OnClick")(book)
Check(journalFrame:IsShown(), "book did not open journal")
book:GetScript("OnClick")(book)
Check(not journalFrame:IsShown(), "book did not close journal")
J.UI.frame = nil

-- The list and its border leave room for one stationary journal button.
local ui = J.UI
local panel = CreateFrame("Frame")
local list = CreateFrame("ScrollFrame", nil, panel)
list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -29)
list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
local available = J.Available
J.Available = function() return false end
local savedFrame = tracker.Frame
tracker.Frame = { Header = {} }
tracker:SetupJournalButton()
Check(not tracker.Frame.Header.journalButton, "book shown without QuestieDB")
tracker.Frame = savedFrame
ui:AttachJournalButton(list)
Check(not ui.journalButton and list:GetNumPoints() == 2, "changed log without QuestieDB")
J.Available = available
ui:AttachJournalButton(list)
local button = ui.journalButton
Check(button and button:GetParent() == list and button.text == "Quest Journal", "journal button")
ui:AttachJournalButton(list)
Check(ui.journalButton == button and list:GetNumPoints() == 3, "duplicate footer")
-- The stub appends SetPoint calls, including replacements.
local edge, _, _, _, inset = list:GetPoint(3)
Check(edge == "BOTTOMRIGHT" and inset == 34, "journal footer inset")
local frame = CreateFrame("Frame")
frame:Hide()
function frame:Raise() self.raised = true end
ui.frame = frame
button:GetScript("OnClick")(button)
Check(frame:IsShown() and frame.raised, "journal did not open above the map")
ui.frame = nil

-- The stubs have no completion check; the tracker never asks it.
C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] == true end
local finished
Check(J:Build(nil, function() finished = true end), "build did not start")
for _ = 1, 10 do TestAdvance(0.05) end
Check(finished and J.ready, "build did not finish")
Swap()
J:Refresh()

local elwynn, deadmines, mage = J.zones[12], J.zones[1581], J.zones[-161]
Check(elwynn and elwynn.name == "Elwynn Forest" and elwynn.group == "Eastern Kingdoms", "Elwynn not grouped under Eastern Kingdoms")
Check(deadmines and deadmines.group == "dungeons", "Deadmines not a dungeon")
Check(mage and mage.group == "classes", "class quests not grouped")
Check(not J.byID[10], "junk quest kept")
Check(J.byID[1].zone == 12, "Northshire not folded into Elwynn")

local status = {}
for id, quest in pairs(J.byID) do status[id] = quest.status end
Check(status[1] == "done", "1: " .. tostring(status[1]))
Check(status[2] == "log", "2: " .. tostring(status[2]))
Check(status[3] == "open", "3: " .. tostring(status[3]))
Check(status[4] == "other", "4: " .. tostring(status[4]))
Check(status[6] == "skipped", "6: " .. tostring(status[6]))
Check(status[7] == "repeatable", "7: " .. tostring(status[7]))
Check(status[9] == "other", "9: " .. tostring(status[9]))

-- Elwynn counts 1, 2, 3 and 5 (two done); the orc, skipped and daily quests don't count.
Check(elwynn.done == 2 and elwynn.total == 4, ("Elwynn %d/%d"):format(elwynn.done, elwynn.total))
Check(mage.total == 0, "other class's quests counted")
Check(J.done == 2 and J.total == 5, ("overall %d/%d"):format(J.done, J.total))

-- Forward-only and reverse-only links should work from either end.
local chain, earlier, later = J:Chain(J.byID[2])
Check(#chain == 3 and chain[1].id == 1 and chain[3].id == 3, "chain order")
Check(not earlier and later[1].id == 7 and later[2].id == 8, "chain fork")
Check(#J:Chain(J.byID[9]) == 1, "standalone quest")
J.after[8] = { [8] = true }
Check(#J:Chain(J.byID[8]) == 4, "cycle handling")
J.after[8] = nil

-- Browsing another zone's step keeps the list and its scroll state intact.
local provider = CreateDataProvider
function CreateDataProvider(rows) return rows end
ui.listPane = CreateFrame("Frame")
ui.details = CreateFrame("Frame")
ui.details:SetWidth(538)
ui.details.measure = ui.details:CreateFontString()
ui.details.action = CreateFrame("Button")
ui.details.action.icon = ui.details.action:CreateTexture()
ui.details.scroll = { SetDataProvider = function(self, rows) self.rows = rows end }
ui.selected = 12
ui:ClickQuest(J.byID[3])
Check(ui.details:IsShown() and not ui.listPane:IsShown(), "detail view")
Check(not ui.details.action:IsShown(), "no header compass")
local objective, location
local function Lines() return ui.details.scroll.rows[1].lines end
for _, row in ipairs(Lines()) do
    if row.text == "Speak with Marshal McBride." then objective = true end
    if row.text and row.text:find("48.2, 42.1", 1, true) then location = true end
end
Check(objective and location, "objective and coordinates")
local function DetailLine(text)
    for _, row in ipairs(Lines()) do
        if row.text == text then return row end
    end
end
Check(ui.details.scroll.rows[1].paired and DetailLine("Start").second == "Turn in", "separate roles for same NPC")
Check(DetailLine("Marshal McBride").second == "Marshal McBride", "same NPC in both columns")
Check(Lines()[#Lines()].second == Lines()[#Lines()].text, "matching coordinates in both columns")
local originalStarter = J.Starter
function J:Starter(quest, turnIn)
    if turnIn then return { name = "A long destination name", uiMap = 1429, x = .25, y = .50 } end
    return originalStarter(self, quest)
end
local infoText = Lines()[2].text
local singleLineRule = ui.details.scroll.rows[1].ruleTop
function ui.details.measure:GetStringHeight()
    if self.text == J.byID[3].name then return 38 end
    if self.text == infoText then return 27 end
    return self.text == "A long destination name" and 30 or 12
end
ui:ClickQuest(J.byID[3])
local pair = DetailLine("Marshal McBride")
Check(DetailLine("Start").second == "Turn in", "paired headings")
Check(pair and pair.second == "A long destination name" and Lines()[#Lines()].top >= 30 + pair.top, "wrapped travel columns")
-- Recycle a single row across the parchment, carved divider and chain steps.
local recycled = CreateFrame("Frame")
local summary = ui.details.scroll.rows[1]
ui.InitDetailRow(recycled, summary)
Check(summary.ruleTop == singleLineRule + 20, "divider follows wrapped title")
Check(Lines()[2].top == summary.ruleTop + 8 and recycled.summary.titleRule:GetHeight() == 1, "divider spacing")
Check(summary.infoRuleTop == Lines()[2].top + 27 + 7, "divider follows wrapped metadata")
Check(Lines()[3].top == summary.infoRuleTop + 8 and recycled.summary.infoRule:GetHeight() == 1, "objective divider spacing")
Check(Lines()[1].left == 26 and Lines()[1].width == 462, "title within wide parchment")
Check(pair.width == 239 and pair.width * 2 + 32 <= 538, "travel columns fit")
Check(recycled.summary.paper:GetHeight() == summary.paperHeight, "paper height")
Check(recycled.summary.bottomRail:GetHeight() == 8, "bronze rail below parchment")
Check(recycled.summary.divider:IsShown(), "travel divider")
local labels = recycled.summary.labels
for i = #labels - 5, #labels do
    local label = labels[i]
    local anchor, _, _, x = label:GetPoint()
    local center = (#labels - i) % 2 == 1 and 134.5 or 403.5
    if label.mark and label.mark:IsShown() then
        local _, _, _, iconX = label.mark:GetPoint()
        Check((iconX + x + label:GetStringWidth() / 2) / 2 == center, "centered icon and heading")
    else
        Check(anchor == "TOP" and x == center, "centered NPC and coordinates")
    end
end
local travel = recycled.summary.travel
local top, parent1, _, x1, y1 = recycled.summary.divider:GetPoint(1)
local bottom, parent2, _, x2, y2 = recycled.summary.divider:GetPoint(2)
Check(top == "TOP" and bottom == "BOTTOM" and parent1 == travel and parent2 == travel
    and x1 == 0 and x2 == 0 and y1 == -y2, "centered travel divider")
Check(Lines()[1].font == "QuestTitleFont" and Lines()[1].icon, "quest title")
Check(DetailLine("Start").secondIcon == "QuestTurnin", "turn-in icon")
local oldGPS, target = BazGPS
BazGPS = { AddWaypoint = function(_, map, x, y) target = { map, x, y }; return true end }
local startButton, finishButton = recycled.summary.startButton, recycled.summary.finishButton
Check(startButton:IsShown() and finishButton:IsShown(), "both destinations clickable")
startButton:GetScript("OnClick")(startButton)
Check(target[1] == summary.giver.uiMap and target[2] == 48.2 / 100 and target[3] == 42.1 / 100, "start waypoint")
finishButton:GetScript("OnClick")(finishButton)
Check(target[1] == 1429 and target[2] == .25 and target[3] == .50, "turn-in waypoint")
local savedStatus = summary.quest.status
summary.quest.status = "done"
target = nil
finishButton:GetScript("OnClick")(finishButton)
Check(target and target[2] == .25, "completed quest still navigates")
summary.quest.status = savedStatus
BazGPS = oldGPS
local numbered
for _, row in ipairs(ui.details.scroll.rows) do
    ui.InitDetailRow(recycled, row)
    if row.banner then
        Check(row.height + 2 == 43 and #recycled.ribbon == 4 and not recycled.summary:IsShown(), "chain heading")
    end
    for _, part in ipairs(recycled.ribbon or {}) do
        Check(part:IsShown() == (row.banner == true), "ribbon only on chain heading")
    end
    if row.number then
        Check(recycled.step:GetHeight() == 30, "chain button retains native height")
        if row.number == 1 then Check(row.height == 32, "extra space between chain steps") end
    end
    if row.quest == J.byID[3] then numbered = row.number end
end
Check(numbered == 3, "step numbering")
local release = recycled.step:GetScript("OnMouseUp")
release(recycled.step, "LeftButton")
Check(ui.detailQuest == J.byID[3], "left release keeps details open")
recycled.step:GetScript("OnClick")(recycled.step, "LeftButton")
Check(ui.detailQuest == recycled.step.quest, "left click follows chain link")
release(recycled.step, "RightButton")
Check(ui.selected == 12 and not ui.detailQuest and ui.listPane:IsShown() and not ui.details:IsShown(), "right click returns to list")
J.Starter = originalStarter
ui:ClickQuest(J.byID[2])
Check(ui.details.action:IsShown(), "log action")
ui:ClickQuest(J.byID[8])
Check(not ui.details.action:IsShown(), "missing giver")
ui.InitDetailRow(recycled, ui.details.scroll.rows[1])
Check(not recycled.step:IsShown() and not recycled.summary.divider:IsShown(), "stale detail art")
Check(not startButton:IsShown() and not finishButton:IsShown() and not startButton.spot and not finishButton.spot, "stale destination buttons")
ui:ShowList()
Check(ui.selected == 12 and not ui.detailQuest and ui.listPane:IsShown() and not ui.details:IsShown(), "back to list")
-- A tracker request must survive loading and reveal a filtered, folded quest.
do
    local savedConstants, savedJournal = ScrollBoxConstants, BazQuestDB.journal
    ScrollBoxConstants = {}
    BazQuestDB.journal = { filters = { open = false }, folded = { [elwynn.group] = true } }
    ui.frame = frame
    ui.search = "no match"
    for _, key in ipairs({"Message", "ZoneTitle", "ZoneBar", "Overall", "Zones", "Quests", "Loading"}) do
        ui[key] = CreateFrame("Frame")
    end
    for _, list in ipairs({ui.Zones, ui.Quests}) do
        function list:SetDataProvider(rows) self.rows = rows end
        function list:ScrollToNearest(index) self.visibleRow = self.rows[index] end
    end
    local build, complete = J.Build
    J.ready = false
    function J:Build(_, callback) complete = callback end
    J:OpenQuest(2)
    Check(ui.pendingQuestID == 2 and complete, "tracker request queued")
    J.ready, J.Build = true, build
    complete()
    Check(ui.detailQuest == J.byID[2] and ui.details:IsShown(), "tracker detail after build")
    Check(ui.Zones.visibleRow.zone == elwynn and ui.Quests.visibleRow == J.byID[2], "tracker list position")
    Check(not BazQuestDB.journal.filters.open and ui.search == "no match", "preserve journal filters")
    J:OpenQuest(3)
    Check(ui.detailQuest == J.byID[3], "change quest in open journal")
    ui:ShowList()
    Check(ui.listPane:IsShown() and ui.Quests.visibleRow == J.byID[3], "return to requested row")
    ui.frame, ui.search = nil, nil
    ScrollBoxConstants, BazQuestDB.journal = savedConstants, savedJournal
end
CreateDataProvider = provider

-- Handing in quest 3 updates the counts.
done[3] = true
J:Refresh()
Check(elwynn.done == 3 and J.done == 3, "refresh did not count the hand-in")

-- The quest giver's spot, in the map's 0-1 range.
local spot = J:Starter(J.byID[3])
Check(spot and spot.name == "Marshal McBride" and spot.uiMap == 1429, "starter spot")
Check(math.abs(spot.x - 0.482) < 1e-6 and math.abs(spot.y - 0.421) < 1e-6, "starter coordinates")

Restore()
function CreateScrollBoxListLinearView() return CreateFrame("Frame") end
ScrollUtil = { InitScrollBoxListWithScrollBar = function() end }
local journal = ui:Create()
Check(journal.NineSlice.layoutName == "HeldBagLayout" and journal.bazIcon.portrait:GetWidth() == 36, "journal portrait")
print("journal test passed")
