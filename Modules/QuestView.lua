-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: quests by zone
--
-- Two views of the Quests and Campaign sections, both off by default:
--
-- * Which quests: everything tracked (the game's way), only tracked
--   quests in the zone you are in, or every quest in your log that is in
--   this zone, tracked or not. Filtering never untracks anything; a line
--   at the bottom counts the quests left out and shows them on a click.
--   The focused quest always shows.
--
-- * Zone headers: the Quests section grouped under the quest log's zone
--   headings, your zone first, each heading collapsible. Optionally every
--   other zone starts collapsed.
--
-- A quest is "in this zone" when its next objective (or its turn-in, once
-- complete) is here, sub-zones and instances included. Groups use the
-- quest log's heading instead, so a quest never jumps between groups as
-- it progresses.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local View = {}
T.QuestView = View

local GROUPED_MODULES = { quest = true }

---------------------------------------------------------------------------
-- Zones
---------------------------------------------------------------------------

local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3

-- The zone a map belongs to: sub-zones, dungeons and micro maps walk up
-- to the zone around them.
local zoneCache = {}
local function ZoneOf(mapID)
    if not mapID or mapID == 0 then return nil end
    if zoneCache[mapID] ~= nil then return zoneCache[mapID] or nil end
    local result, id = mapID, mapID
    for _ = 1, 8 do
        local info = C_Map.GetMapInfo(id)
        if not info then break end
        result = id
        if info.mapType <= ZONE then break end
        local parent = info.parentMapID and info.parentMapID ~= 0 and C_Map.GetMapInfo(info.parentMapID)
        if not parent or parent.mapType < ZONE then break end
        id = info.parentMapID
    end
    zoneCache[mapID] = result
    return result
end
View.ZoneOf = ZoneOf

function View:PlayerZone()
    local map = T.Readable(C_Map.GetBestMapForUnit("player"))
    return ZoneOf(map)
end

function View:QuestZone(questID)
    if not GetQuestUiMapID then return nil end
    local ok, map = pcall(GetQuestUiMapID, questID)
    return ok and ZoneOf(T.Readable(map)) or nil
end

function View:IsHere(questID, playerZone)
    return playerZone ~= nil and self:QuestZone(questID) == playerZone
end

-- The quest log heading a quest sits under.
function View:LogHeading(questID)
    local index = C_QuestLog.GetLogIndexForQuestID(questID)
    while index and index > 0 do
        local info = C_QuestLog.GetInfo(index)
        if info and info.isHeader then return info.title end
        index = index - 1
    end
    return OTHER or "Other"
end

---------------------------------------------------------------------------
-- Which quests
---------------------------------------------------------------------------

function View:Mode()
    local mode = host:Get("questFilter")
    if mode == "trackedZone" or mode == "allZone" then return mode end
    return "tracked"
end

-- infos: the watched quests in the game's order. Returns the quests to
-- show; module.hiddenElsewhere counts what the filter leaves out.
function View:Filter(module, infos)
    module.hiddenElsewhere = 0
    local mode = self:Mode()
    if mode == "tracked" then return infos end
    local here = self:PlayerZone()
    local focused = C_SuperTrack.GetSuperTrackedQuestID()
    local result, seen = {}, {}
    for _, info in ipairs(infos) do
        local questID = info.quest:GetID()
        seen[questID] = true
        if questID == focused or self:IsHere(questID, here) or module.showingElsewhere then
            result[#result + 1] = info
        end
        if not (questID == focused or self:IsHere(questID, here)) then
            module.hiddenElsewhere = module.hiddenElsewhere + 1
        end
    end
    if mode == "allZone" and here then
        local count = C_QuestLog.GetNumQuestLogEntries()
        for index = 1, count do
            local entry = C_QuestLog.GetInfo(index)
            local questID = entry and not entry.isHeader and not entry.isHidden and entry.questID
            if questID and not seen[questID] and not C_QuestLog.IsQuestBounty(questID) then
                local quest = QuestCache:Get(questID)
                if module:ShouldDisplayQuest(quest) and self:IsHere(questID, here) then
                    seen[questID] = true
                    result[#result + 1] = { quest = quest, index = 1000 + index }
                end
            end
        end
    end
    return result
end

---------------------------------------------------------------------------
-- Groups
---------------------------------------------------------------------------

function View:IsGrouped(module) return GROUPED_MODULES[module.key] and host:Get("groupByZone") end

local openThisSession = {}

local function SavedCollapsed()
    local saved = host:Get("zoneCollapsed")
    if type(saved) ~= "table" then saved = {}; BazQuestDB.zoneCollapsed = saved end
    return saved
end

function View:IsCollapsed(name, isCurrent)
    if host:Get("collapseOtherZones") and not isCurrent then return not openThisSession[name] end
    return SavedCollapsed()[name] == true
end

function View:ToggleZone(module, name, isCurrent)
    if host:Get("collapseOtherZones") and not isCurrent then
        openThisSession[name] = not openThisSession[name] or nil
    else
        local saved = SavedCollapsed()
        saved[name] = not saved[name] or nil
    end
    T.PlaySound(T.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON"))
    module:MarkDirty()
end

-- Splits ordered infos into groups: your zone first, then by nearest
-- quest (or first appearance, without distances).
function View:Groups(infos)
    local here = self:PlayerZone()
    local hereName = here and C_Map.GetMapInfo(here)
    hereName = hereName and hereName.name
    local groups, byName = {}, {}
    for position, info in ipairs(infos) do
        local questID = info.quest:GetID()
        local name = self:LogHeading(questID)
        local group = byName[name]
        if not group then
            group = { name = name, infos = {}, first = position, nearest = math.huge, isCurrent = name == hereName }
            byName[name] = group
            groups[#groups + 1] = group
        end
        group.infos[#group.infos + 1] = info
        if info.distance and info.distance < group.nearest then group.nearest = info.distance end
        if not group.isCurrent and self:IsHere(questID, here) then group.isCurrent = true end
    end
    table.sort(groups, function(a, b)
        if a.isCurrent ~= b.isCurrent then return a.isCurrent end
        if a.nearest ~= b.nearest then return a.nearest < b.nearest end
        return a.first < b.first
    end)
    return groups
end

---------------------------------------------------------------------------
-- Laying the section out
---------------------------------------------------------------------------

-- Returns false once the section is full.
function View:Layout(module, infos)
    if self:IsGrouped(module) then
        local groups = self:Groups(infos)
        local headed = #groups > 1
        for _, group in ipairs(groups) do
            local collapsed = headed and self:IsCollapsed(group.name, group.isCurrent)
            if headed then
                local header = module:GetBlock("zone:" .. group.name, "BazQuestZoneHeader")
                header:SetZone(group.name, collapsed, #group.infos, group.isCurrent)
                if not module:LayoutBlock(header) then return false end
            end
            if not collapsed then
                for _, info in ipairs(group.infos) do
                    if not module:UpdateSingle(info.quest) then return false end
                end
            end
        end
    else
        for _, info in ipairs(infos) do
            if not module:UpdateSingle(info.quest) then return false end
        end
    end
    if (module.hiddenElsewhere or 0) > 0 then
        local line = module:GetBlock("elsewhere", "BazQuestElsewhereLine")
        line:SetCount(module.hiddenElsewhere, module.showingElsewhere)
        if not module:LayoutBlock(line) then return false end
    end
    return true
end

---------------------------------------------------------------------------
-- The zone heading and the "other zones" line
---------------------------------------------------------------------------

local ZoneHeader = T.CreateMixin(T.BlockMixin)

function ZoneHeader:Init()
    T.BlockMixin.Init(self)
    self.offsetX = 4
end

function ZoneHeader:SetZone(name, collapsed, count, isCurrent)
    self.zoneName, self.isCurrent = name, isCurrent
    self.keepWithNext = not collapsed
    local text = collapsed and ("%s |cff808080(%d)|r"):format(name, count) or name
    self.height = self:SetStringText(self.HeaderText, text, false, T.COLOR.HeaderHighlight)
    local button = self.ToggleButton
    local state = collapsed and "expand" or "collapse"
    button:GetNormalTexture():SetAtlas("ui-questtrackerbutton-secondary-" .. state, true)
    button:GetPushedTexture():SetAtlas("ui-questtrackerbutton-secondary-" .. state .. "-pressed", true)
end

-- Headings are not quests: highlight only, no quest tooltip.
local function HighlightOnly(mixin)
    function mixin:OnHeaderEnter() self.isHighlighted = true; self:UpdateHighlight() end
    function mixin:OnHeaderLeave() self.isHighlighted = false; self:UpdateHighlight() end
end
HighlightOnly(ZoneHeader)

function ZoneHeader:Toggle() View:ToggleZone(self.parentModule, self.zoneName, self.isCurrent) end
function ZoneHeader:OnHeaderClick() self:Toggle() end
function ZoneHeader:UpdateHighlight()
    local color = self.isHighlighted and T.COLOR.NormalHighlight or T.COLOR.HeaderHighlight
    self.HeaderText:SetTextColor(color.r, color.g, color.b)
end

T:RegisterTemplate("BazQuestZoneHeader", { base = "BazQuestBlock", mixins = { ZoneHeader }, build = function(self)
    self.HeaderText:ClearAllPoints()
    self.HeaderText:SetPoint("TOPLEFT", 20, 0)
    self.HeaderText:SetPoint("RIGHT")
    local button = CreateFrame("Button", nil, self)
    button:SetSize(16, 16)
    button:SetNormalAtlas("ui-questtrackerbutton-secondary-collapse", true)
    button:SetPushedAtlas("ui-questtrackerbutton-secondary-collapse-pressed", true)
    button:SetHighlightAtlas("ui-questtrackerbutton-yellow-highlight", "ADD")
    button:SetPoint("RIGHT", self.HeaderText, "LEFT", -2, 0)
    button:SetScript("OnClick", function() self:Toggle() end)
    self.ToggleButton = button
end })

local Elsewhere = T.CreateMixin(T.BlockMixin)

function Elsewhere:SetCount(count, showing)
    local text
    if showing then
        text = "Hide quests in other zones"
    else
        text = count == 1 and "+1 quest in other zones" or ("+%d quests in other zones"):format(count)
    end
    self.height = self:SetStringText(self.HeaderText, text, false, T.COLOR.Complete, self.isHighlighted)
end

function Elsewhere:OnHeaderClick()
    local module = self.parentModule
    module.showingElsewhere = not module.showingElsewhere or nil
    module:MarkDirty()
end

function Elsewhere:UpdateHighlight()
    local color = self.isHighlighted and T.COLOR.NormalHighlight or T.COLOR.Complete
    self.HeaderText:SetTextColor(color.r, color.g, color.b)
end

HighlightOnly(Elsewhere)

T:RegisterTemplate("BazQuestElsewhereLine", { base = "BazQuestBlock", mixins = { Elsewhere } })

---------------------------------------------------------------------------
-- Keeping up as you travel
---------------------------------------------------------------------------

local function Refresh()
    for _, key in ipairs({ "quest", "campaign" }) do
        local module = T.modules and T.modules[key]
        if module then module:MarkDirty() end
    end
end
View.Refresh = Refresh

local events = CreateFrame("Frame")
for _, event in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function()
    if host:IsReady() and (View:Mode() ~= "tracked" or host:Get("groupByZone")) then Refresh() end
end)

host:OnSettingChanged(function(key)
    if key == "*" or key == "questFilter" or key == "groupByZone" or key == "collapseOtherZones" then
        if key == "collapseOtherZones" then wipe(openThisSession) end
        for _, name in ipairs({ "quest", "campaign" }) do
            local module = T.modules and T.modules[name]
            if module then module.showingElsewhere = nil end
        end
        Refresh()
    end
end)
