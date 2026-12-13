-- Test-only stand-in for the quest log and the game's tracker, on top of
-- the widget stubs: a handful of watched quests the tracker can lay out.

-- Geometry the tracker reads.
local Object = getmetatable(UIParent)
local rawIndex = Object.__index
local extra = {}
function extra:GetTop() return self.top or 800 end
function extra:GetBottom() return self.bottom or 0 end
function extra:GetRight() return (self.w or 300) + 1000 end
function extra:SetAttribute(key, value) self.attributes = self.attributes or {}; self.attributes[key] = value end
function extra:GetAttribute(key) return self.attributes and self.attributes[key] end
function extra:GetHeight()
    if self.kind == "FontString" then return (self.text and self.text ~= "") and 12 or 0 end
    return self.h or 50
end
function extra:SetParent(parent) self.parent = parent end
function extra:GetNormalTexture() self.normal = self.normal or CreateFrame("Texture"); return self.normal end
function extra:GetPushedTexture() self.pushed = self.pushed or CreateFrame("Texture"); return self.pushed end
function extra:GetHighlightTexture() self.highlight = self.highlight or CreateFrame("Texture"); return self.highlight end
function extra:IsEnabled() return true end
function extra:IsMouseOver() return self.mouseOver end
-- Our own optional fields: absent unless the code set them.
local FIELDS = {}
for name in ("Dash FadeInAnim FreeUnusedLines HeaderText OnFree OnGet OnLayout OnLoad OnRelease PlaceOnBlock ReleaseFromBlock ItemButton DistanceText DistanceArrow"):gmatch("%S+") do
    FIELDS[name] = true
end
Object.__index = function(self, key)
    if FIELDS[key] then return nil end
    local method = extra[key]
    if method then return method end
    return rawIndex(self, key)
end

function Mixin(o, ...) for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do o[k] = v end end return o end
function CreateFromMixins(...) return Mixin({}, ...) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
function GetCVarBool(name) return name == "questPOI" end
function IsInInstance() return false, "none" end
function IsInGroup() return false end
function IsShiftKeyDown() return TestShift end
function GetMoneyString(m) return tostring(m) .. "c" end
function UIFrameFlash() end
function UIFrameFlashStop() end
function SetItemRef() end
function CooldownFrame_Set() end
SplashFrame = CreateFrame("Frame", "SplashFrame")
SplashFrame:Hide()
UIParentRightManagedFrameContainer = CreateFrame("Frame", "UIParentRightManagedFrameContainer", UIParent)
UIParentRightManagedFrameContainer.bottom = 100

SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON = 10
SOUNDKIT.UI_AUTO_QUEST_COMPLETE = 11
SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 = 12
QUEST_DASH = "- "
TRACKER_ALL_OBJECTIVES = "All Objectives"
TRACKER_HEADER_QUESTS = "Quests"
TRACKER_HEADER_CAMPAIGN_QUESTS = "Campaign"
QUEST_WATCH_QUEST_READY = "Ready for turn-in"
QUEST_WATCH_POPUP_CLICK_TO_COMPLETE = "Click to complete quest"
WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL = "%s (optional)"
FAILED = "Failed"
PERCENTAGE_STRING = "%d%%"
for _, name in ipairs({ "GameFontHighlightMedium", "NumberFontNormal", "NumberFontNormalSmall", "NumberFontNormalSmallGray",
    "QuestFont_Large", "QuestFont_Outline_Huge", "GameFontNormalSmall", "GameFontDisableSmall" }) do
    CreateFont(name)
end
for size = 12, 22 do CreateFont("ObjectiveTrackerFont" .. size) end

Enum = Enum or {}
Enum.QuestClassification = { Important = 0, Legendary = 1, Campaign = 2, Calling = 3, Meta = 4, Recurring = 5, Questline = 6, Normal = 7 }
Enum.EditModeObjectiveTrackerSetting = { Height = 0, Opacity = 1, TextSize = 2 }
POIButtonUtil = { Style = { QuestInProgress = 2, QuestComplete = 3, WorldQuest = 7 } }

EventRegistry = { callbacks = {} }
function EventRegistry:RegisterCallback(name, fn) self.callbacks[name] = fn end
function EventRegistry:TriggerEvent(name, ...) local fn = self.callbacks[name]; if fn then fn(...) end end

MenuUtil = { CreateContextMenu = function(owner, generator) TestMenuGenerator = generator end }

---------------------------------------------------------------------------
-- The game's own tracker, as far as BazQuest looks at it
---------------------------------------------------------------------------

ObjectiveTrackerFrame = CreateFrame("Frame", "ObjectiveTrackerFrame", UIParentRightManagedFrameContainer)
ObjectiveTrackerFrame.top = 780
TestEditMode = { [0] = 600, [1] = 40, [2] = 14 }
function ObjectiveTrackerFrame:GetSettingValue(setting) return TestEditMode[setting] end
function ObjectiveTrackerFrame:IsInDefaultPosition() return true end
ObjectiveTrackerManager = {}
function ObjectiveTrackerManager:SetOpacity(opacity) self.backgroundAlpha = opacity / 100 end
function ObjectiveTrackerManager:SetTextSize() end
QuestObjectiveTrackerMixin = { CanShowTimerBar = function() return false end }

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------

-- id -> quest; objectives are { text, type, finished }.
TestQuests = {
    [101] = { title = "Boar Hunt", objectives = { { "0/8 Boars slain", "monster", false } } },
    [102] = { title = "The Last Stand", campaign = true, objectives = { { "Defend the gate", "event", false } } },
    [103] = { title = "Bring Supplies", item = true, objectives = { { "Crates delivered: 3/3", "item", true } }, complete = true },
    [104] = { title = "Shards", objectives = { { "Shards 2/5", "item", false }, { "Read the tome", "object", true } } },
}
TestQuests[105] = { title = "Wolves", objectives = { { "0/5 Wolves", "monster", false } } }
for id, level in pairs({ [101] = 10, [102] = 12, [103] = 5, [104] = 7, [105] = 9 }) do TestQuests[id].level = level end
TestWatches = { 101, 102, 103, 104 }
-- The quest log, headings and all.
TestLog = {
    { header = "Elwynn Forest" }, { questID = 101 }, { questID = 104 }, { questID = 105 },
    { header = "Westfall" }, { questID = 103 },
    { header = "The War Within" }, { questID = 102 },
}
-- Maps: 1 Elwynn (zone), 2 Goldshire (inside Elwynn), 3 Westfall, 13 the continent.
TestMaps = {
    [1] = { name = "Elwynn Forest", mapType = 3, parentMapID = 13 },
    [2] = { name = "Goldshire", mapType = 5, parentMapID = 1 },
    [3] = { name = "Westfall", mapType = 3, parentMapID = 13 },
    [13] = { name = "Eastern Kingdoms", mapType = 2, parentMapID = 0 },
}
TestPlayerMap = 2
TestQuestMaps = { [101] = 1, [102] = 1, [103] = 3, [104] = 2, [105] = 1 }
C_Map = {
    GetMapInfo = function(id) return TestMaps[id] end,
    GetBestMapForUnit = function() return TestPlayerMap end,
}
function GetQuestUiMapID(id) return TestQuestMaps[id] or 0 end
TestSuperTracked = 0
TestPopUps = {}

local function LogIndex(questID)
    for index, entry in ipairs(TestLog) do if entry.questID == questID then return index end end
end
local function ByIndex(index) return TestQuests[TestLog[index].questID] end

local QuestObject = {}
QuestObject.__index = QuestObject
function QuestObject:GetID() return self.id end
function QuestObject:IsComplete() return TestQuests[self.id].complete == true end
function QuestObject:IsCalling() return false end
function QuestObject:GetQuestLogIndex() return LogIndex(self.id) end
function QuestObject:IsDisabledForSession() return false end
function QuestObject:GetQuestClassification()
    return TestQuests[self.id].campaign and Enum.QuestClassification.Campaign or Enum.QuestClassification.Normal
end
QuestCache = {}
function QuestCache:Get(id)
    local q = TestQuests[id]
    return setmetatable({ id = id, title = q.title, requiredMoney = 0, isTask = false, isBounty = false,
        isAutoComplete = q.autoComplete, overridesSortOrder = false }, QuestObject)
end

C_QuestLog = {}
function C_QuestLog.GetNumQuestWatches() return #TestWatches end
function C_QuestLog.GetQuestIDForQuestWatchIndex(i) return TestWatches[i] end
function C_QuestLog.GetLogIndexForQuestID(id) return LogIndex(id) end
function C_QuestLog.GetQuestIDForLogIndex(i) return TestLog[i] and TestLog[i].questID end
function C_QuestLog.GetNumQuestLogEntries() return #TestLog end
function C_QuestLog.GetInfo(i)
    local entry = TestLog[i]
    if not entry then return nil end
    if entry.header then return { isHeader = true, title = entry.header } end
    return { questID = entry.questID, title = TestQuests[entry.questID].title, level = TestQuests[entry.questID].level }
end
function C_QuestLog.GetTitleForQuestID(id) return TestQuests[id] and TestQuests[id].title end
function C_QuestLog.IsFailed() return false end
TestDistances = {}
function C_QuestLog.GetDistanceSqToQuest(id)
    local d = TestDistances[id]
    if d then return d * d, true end
    return 0, false
end
function C_QuestLog.GetNextWaypointText() return nil end
function C_QuestLog.GetTimeAllowed() return nil end
function C_QuestLog.IsQuestBounty() return false end
function C_QuestLog.IsQuestTask() return false end
function C_QuestLog.IsPushableQuest() return true end
function C_QuestLog.RemoveQuestWatch(id)
    for i, watched in ipairs(TestWatches) do if watched == id then table.remove(TestWatches, i) end end
end
C_QuestInfoSystem = { GetQuestClassification = function(id) return QuestCache:Get(id):GetQuestClassification() end }
C_SuperTrack = { GetSuperTrackedQuestID = function() return TestSuperTracked end, SetSuperTrackedQuestID = function(id) TestSuperTracked = id end }

function GetNumQuestLeaderBoards(index) return #ByIndex(index).objectives end
function GetQuestLogLeaderBoard(i, index) local o = ByIndex(index).objectives[i]; return o[1], o[2], o[3] end
function IsQuestSequenced() return false end
function GetQuestLogCompletionText() return nil end
function GetQuestProgressBarPercent() return 40 end
function SetQuestTitleLevelAndDifficultyColor(_, title) return title end
function QuestMapFrame_GetFocusedQuestID() return nil end
function QuestMapFrame_OpenToQuestDetails(id) TestOpenedQuest = id end

QuestUtil = {}
function QuestUtil.CanCreateQuestGroup() return false end
function QuestUtil.QuestShowsItemByIndex(index) return ByIndex(index).item == true end
function QuestUtil.CanRemoveQuestWatch() return true end
function QuestUtil.IsShowingQuestDetails() return false end
function GetQuestLogSpecialItemInfo(index) return "|Hitem:5000|h[Crate]|h", 12345, 1 end
function GetQuestLogSpecialItemCooldown() return 0, 0, 1 end
function IsQuestLogSpecialItemInRange() return 1 end

function GetNumAutoQuestPopUps() return #TestPopUps end
function GetAutoQuestPopUp(i) local p = TestPopUps[i]; return p[1], p[2] end
function AddAutoQuestPopUp(id, kind)
    for _, p in ipairs(TestPopUps) do if p[1] == id then return false end end
    TestPopUps[#TestPopUps + 1] = { id, kind }
    return true
end
function RemoveAutoQuestPopUp(id)
    for i, p in ipairs(TestPopUps) do if p[1] == id then table.remove(TestPopUps, i) return end end
end
function ShowQuestComplete(id) TestShownComplete = id end

-- Settings categories that accept any method the settings library calls.
local function Category(name)
    local category = CreateFrame("Frame")
    category.GetID = function() return name end
    category.GetName = function() return name end
    category.GetSubcategories = function() return {} end
    return category
end
Settings.RegisterCanvasLayoutCategory = function(_, name) return Category(name) end
Settings.RegisterCanvasLayoutSubcategory = function(_, _, name) return Category(name) end
Settings.RegisterVerticalLayoutCategory = function(name) return Category(name) end

-- Quest text, rewards, positions.
function GetQuestLogQuestText(index) return "Boars have overrun the fields. Thin them out.", "Kill 8 boars." end
function GetQuestLogRewardXP(id) return id == 104 and 1250 or 0 end
function GetQuestLogRewardMoney(id) return id == 104 and 1500 or 0 end
function GetNumQuestLogRewards(id) return id == 104 and 1 or 0 end
function GetQuestLogRewardInfo(i, id) return "Shard Ring", 133, 1, 3 end
function GetNumQuestLogChoices() return 0 end
C_QuestLog.GetSuggestedGroupSize = function(id) return id == 104 and 3 or 0 end
function C_QuestLog.AddQuestWatch(id) TestWatches[#TestWatches + 1] = id end
function C_QuestLog.GetQuestsOnMap(map) return { { questID = 101, x = 0.5, y = 0.4 } } end
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end
C_Map.GetMapWorldSize = function() return 1000, 1000 end
C_Map.GetAreaInfo = function(id) return id == 12 and "Elwynn Forest" or nil end
function GetPlayerFacing() return 0 end
ITEM_QUALITY_COLORS = { [3] = { hex = "|cff0070dd" } }
TestTooltip = {}
function GameTooltip:SetText(text) TestTooltip = { text } end
function GameTooltip:AddLine(text) TestTooltip[#TestTooltip + 1] = text end
function GameTooltip:AddDoubleLine(left, right) TestTooltip[#TestTooltip + 1] = left .. " " .. right end

-- A slice of QuestieDB: 100 -> 104 -> 106 -> 107, handed in to Marshal Dughan.
TestQuestie = {
    [100] = { name = "Shards I" },
    [104] = { name = "Shards", preQuestSingle = { 100 }, nextQuestInChain = 106, finishedBy = { { 240 } } },
    [106] = { name = "Shards III", nextQuestInChain = 107, startedBy = { { 240 } } },
    [107] = { name = "Shards IV" },
}
local function Entity(data)
    return { Get = function(id, key) return data[id] and data[id][key] end }
end
function GetLibQuestieDB(contract, name)
    TestQuestieAsked = { contract, name }
    return { Quest = Entity(TestQuestie), Npc = Entity({ [240] = { name = "Marshal Dughan", zoneID = 12 } }), Object = Entity({}) }
end
