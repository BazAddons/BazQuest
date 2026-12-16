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

-- Handing in quest 3 updates the counts.
done[3] = true
J:Refresh()
Check(elwynn.done == 3 and J.done == 3, "refresh did not count the hand-in")

-- The quest giver's spot, in the map's 0-1 range.
local spot = J:Starter(J.byID[3])
Check(spot and spot.name == "Marshal McBride" and spot.uiMap == 1429, "starter spot")
Check(math.abs(spot.x - 0.482) < 1e-6 and math.abs(spot.y - 0.421) < 1e-6, "starter coordinates")

Restore()
print("journal test passed")
