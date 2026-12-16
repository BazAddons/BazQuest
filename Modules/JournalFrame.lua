-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: the Quest Journal window (Forever only)
--
-- Built like Forever's own Legacy Challenges window, from the same art:
-- a portrait frame, the challenge backdrop, zones down the left with
-- search and filters, and the chosen zone's quests on the right. Every
-- quest the game has, and which of them this character has done.
---------------------------------------------------------------------------
local host = BazQuest
local Journal = host.Journal
if not Journal then return end

local UI = {}
Journal.UI = UI

local LEFT_WIDTH = 322
local ZONE_ROW, GROUP_ROW, QUEST_ROW = 28, 32, 30

-- Forever's atlases carry a -c60 suffix; Blizzard's own XML names them
-- without it. Try the plain name first, then the suffixed one.
local function Atlas(texture, name, useSize)
    if C_Texture and C_Texture.GetAtlasInfo and not C_Texture.GetAtlasInfo(name)
        and C_Texture.GetAtlasInfo(name:lower() .. "-c60") then
        name = name:lower() .. "-c60"
    end
    texture:SetAtlas(name, useSize)
    return texture
end

local function Texture(parent, layer, atlas, sub)
    local texture = parent:CreateTexture(nil, layer, nil, sub)
    if atlas then Atlas(texture, atlas) end
    return texture
end

local function Count(done, total)
    return ("%s / %s"):format(BreakUpLargeNumbers and BreakUpLargeNumbers(done) or done,
        BreakUpLargeNumbers and BreakUpLargeNumbers(total) or total)
end

---------------------------------------------------------------------------
-- Saved choices: filters and folded groups.
---------------------------------------------------------------------------

local DEFAULT_FILTERS = { done = true, open = true, unavailable = false, repeatable = false, hideFinished = false }

local function Saved()
    BazQuestDB.journal = BazQuestDB.journal or {}
    local saved = BazQuestDB.journal
    saved.filters = saved.filters or {}
    for key, value in pairs(DEFAULT_FILTERS) do
        if saved.filters[key] == nil then saved.filters[key] = value end
    end
    saved.folded = saved.folded or {}
    return saved
end

local function Filters() return Saved().filters end

local function IsDefaultFilters()
    local f = Filters()
    for key, value in pairs(DEFAULT_FILTERS) do
        if f[key] ~= value then return false end
    end
    return true
end

local SHOWN = {
    done = function(f) return f.done end,
    log = function(f) return f.open end,
    open = function(f) return f.open end,
    skipped = function(f) return f.unavailable end,
    other = function(f) return f.unavailable end,
    repeatable = function(f) return f.repeatable end,
}

local function Matches(quest, search)
    return search == "" or quest.name:lower():find(search, 1, true) ~= nil
end

-- The quests a zone shows with the current filters and search.
local function ShownQuests(zone, search, zoneMatched)
    local f, list = Filters(), {}
    for _, quest in ipairs(zone.quests) do
        if SHOWN[quest.status](f) and (zoneMatched or Matches(quest, search)) then
            list[#list + 1] = quest
        end
    end
    return list
end

---------------------------------------------------------------------------
-- The left list: groups (continents and kinds of quest) and their zones.
---------------------------------------------------------------------------

local function ZoneList(search)
    local f, saved = Filters(), Saved()
    local byGroup = {}
    for _, zone in pairs(Journal.zones) do
        -- Class quests for other classes never count, and only clutter.
        local relevant = zone.total > 0 or f.unavailable or f.repeatable
        local zoneMatched = search == "" or zone.name:lower():find(search, 1, true) ~= nil
        local finished = zone.total > 0 and zone.done == zone.total
        if relevant and not (f.hideFinished and finished) and #ShownQuests(zone, search, zoneMatched) > 0 then
            byGroup[zone.group] = byGroup[zone.group] or {}
            table.insert(byGroup[zone.group], zone)
            zone.matched = zoneMatched
        end
    end
    local list = {}
    for _, group in ipairs(Journal.GROUPS) do
        local zones = byGroup[group.key]
        if zones then
            table.sort(zones, function(a, b) return a.name < b.name end)
            local done, total = 0, 0
            for _, zone in ipairs(zones) do done, total = done + zone.done, total + zone.total end
            local folded = saved.folded[group.key] and search == ""
            list[#list + 1] = { kind = "group", key = group.key, label = group.label or group.key,
                done = done, total = total, folded = folded }
            if not folded then
                for _, zone in ipairs(zones) do list[#list + 1] = { kind = "zone", zone = zone } end
            end
        end
    end
    return list
end

local function ShowFill(row, done, total)
    local fraction = total > 0 and done / total or 0
    row.Fill:SetShown(fraction > 0)
    local width = (UI.Zones and UI.Zones:GetWidth() or LEFT_WIDTH) - 20
    row.Fill:SetWidth(math.max(1, width * fraction))
end

local function InitZoneRow(row, data)
    if not row.Background then
        row.Background = Texture(row, "BACKGROUND")
        row.Background:SetAllPoints()
        row.Hover = Texture(row, "BORDER", "Legacy-Challenge-Cards-Bar-Hover")
        row.Hover:SetAllPoints()
        row.Hover:Hide()
        row.Toggle = Texture(row, "ARTWORK")
        row.Toggle:SetSize(14, 14)
        row.Toggle:SetPoint("LEFT", 10, 0)
        row.Label = row:CreateFontString(nil, "ARTWORK")
        row.Count = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.Count:SetPoint("RIGHT", -12, 0)
        row.Check = Texture(row, "OVERLAY", "worldquest-tracker-checkmark")
        row.Check:SetSize(14, 12)
        row.Check:SetPoint("RIGHT", row.Count, "LEFT", -4, 0)
        row.Fill = Texture(row, "ARTWORK", "Legacy-Progressbar-Fill", 1)
        row.Fill:SetHeight(2)
        row.Fill:SetPoint("BOTTOMLEFT", 8, 3)
        row:SetScript("OnEnter", function(self) self.Hover:Show() end)
        row:SetScript("OnLeave", function(self) if not self.selected then self.Hover:Hide() end end)
        row:SetScript("OnClick", function(self) UI:ClickZoneRow(self.data) end)
    end
    row.data = data
    row.Label:ClearAllPoints()
    if data.kind == "group" then
        Atlas(row.Background, "Legacy-Challenge-Left-Sub-Tab")
        Atlas(row.Toggle, data.folded and "questlog-icon-expand" or "questlog-icon-shrink")
        row.Toggle:Show()
        row.Label:SetFontObject("GameFontNormal")
        row.Label:SetPoint("LEFT", row.Toggle, "RIGHT", 6, 0)
        row.Label:SetText(data.label)
        row.Count:SetText(Count(data.done, data.total))
        row.Check:SetShown(data.total > 0 and data.done == data.total)
        row.Fill:Hide()
        row.selected = false
    else
        local zone = data.zone
        Atlas(row.Background, "Legacy-Challenge-Cards-Bar")
        row.Toggle:Hide()
        row.selected = UI.selected == zone.id
        row.Label:SetFontObject(row.selected and "GameFontHighlight" or "GameFontNormal")
        row.Label:SetPoint("LEFT", 14, 1)
        row.Label:SetText(zone.name)
        row.Count:SetText(zone.total > 0 and Count(zone.done, zone.total) or "")
        row.Check:SetShown(zone.total > 0 and zone.done == zone.total)
        ShowFill(row, zone.done, zone.total)
    end
    row.Label:SetPoint("RIGHT", row.Check, "LEFT", -4, 0)
    row.Label:SetJustifyH("LEFT")
    row.Label:SetWordWrap(false)
    row.Hover:SetShown(row.selected)
end

---------------------------------------------------------------------------
-- The right list: the chosen zone's quests.
---------------------------------------------------------------------------

local STATUS = {
    done = { atlas = "worldquest-tracker-checkmark", w = 16, h = 14, font = "GameFontHighlight" },
    log = { atlas = "questlog-questtypeicon-quest", w = 16, h = 16, font = "GameFontNormal" },
    open = { atlas = "questnormal", w = 22, h = 22, font = "GameFontNormal" },
    skipped = { atlas = "questlog-questtypeicon-lock", w = 16, h = 16, font = "GameFontDisable", dim = true },
    other = { atlas = "questlog-questtypeicon-lock", w = 16, h = 16, font = "GameFontDisable", dim = true },
    repeatable = { atlas = "questlog-questtypeicon-daily", w = 16, h = 16, font = "GameFontDisable", dim = true },
}

local STATUS_TEXT = {
    done = "|cff20ff20Completed|r",
    log = "|cffffd200In your quest log|r",
    open = "Not completed yet",
    skipped = "|cff9d9d9dNo longer available: another quest was chosen or reached instead|r",
    other = "|cff9d9d9dFor another race, class or profession|r",
    repeatable = "|cff9d9d9dRepeatable, so the game never marks it done|r",
}

local function LevelColor(level)
    if GetQuestDifficultyColor and level and level > 0 then
        local c = GetQuestDifficultyColor(level)
        if c then return c.r, c.g, c.b end
    end
    return 1, 1, 1
end

local function InitQuestRow(row, quest)
    if not row.Background then
        row.Background = Texture(row, "BACKGROUND", "Legacy-Challenge-Cards-Bar")
        row.Background:SetAllPoints()
        row.Hover = Texture(row, "BORDER", "Legacy-Challenge-Cards-Bar-Hover")
        row.Hover:SetAllPoints()
        row.Hover:Hide()
        row.Icon = Texture(row, "ARTWORK")
        row.Icon:SetPoint("CENTER", row, "LEFT", 20, 0)
        row.Name = row:CreateFontString(nil, "ARTWORK")
        row.Name:SetPoint("LEFT", 36, 1)
        row.Name:SetJustifyH("LEFT")
        row.Name:SetWordWrap(false)
        row.Level = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.Level:SetPoint("RIGHT", -14, 0)
        row.Level:SetJustifyH("RIGHT")
        row.Name:SetPoint("RIGHT", row.Level, "LEFT", -10, 0)
        row:SetScript("OnEnter", function(self) self.Hover:Show(); UI:QuestTooltip(self) end)
        row:SetScript("OnLeave", function(self) self.Hover:Hide(); GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self) UI:ClickQuest(self.quest) end)
    end
    row.quest = quest
    local style = STATUS[quest.status] or STATUS.open
    Atlas(row.Icon, style.atlas)
    row.Icon:SetSize(style.w, style.h)
    row.Icon:SetDesaturated(style.dim or false)
    row.Icon:SetAlpha(style.dim and 0.6 or 1)
    row.Name:SetFontObject(style.font)
    row.Name:SetText(quest.name)
    local level = quest.level > 0 and quest.level or quest.requiredLevel
    local text = level > 0 and tostring(level) or ""
    local playerLevel = UnitLevel("player") or 0
    if quest.status ~= "done" and quest.requiredLevel > playerLevel then
        text = "|cffff5555Level too low|r  " .. text
    end
    row.Level:SetText(text)
    if style.dim or quest.status == "done" then
        row.Level:SetTextColor(0.6, 0.6, 0.6)
    else
        row.Level:SetTextColor(LevelColor(level))
    end
end

function UI:QuestTooltip(row)
    local quest = row.quest
    local lib = Journal.QuestieDB()
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(quest.name, 1, 0.82, 0)
    local level = quest.level > 0 and ("Level %d"):format(quest.level) or nil
    if quest.requiredLevel > 0 and quest.requiredLevel ~= quest.level then
        level = (level and level .. ", " or "") .. ("needs level %d"):format(quest.requiredLevel)
    end
    if level then GameTooltip:AddLine(level, 1, 1, 1) end
    GameTooltip:AddLine(STATUS_TEXT[quest.status] or "", 1, 1, 1, true)
    if lib then
        local ok, before = pcall(function()
            local list = {}
            for _, key in ipairs({ "preQuestSingle", "preQuestGroup" }) do
                for _, id in ipairs(lib.Quest[key](quest.id) or {}) do list[#list + 1] = id end
            end
            return list
        end)
        if ok and #before > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Comes after", 1, 0.82, 0)
            for i = 1, math.min(#before, 4) do
                local id = before[i]
                local name = lib.Quest.name(id) or ("Quest " .. id)
                local done = C_QuestLog.IsQuestFlaggedCompleted(id)
                GameTooltip:AddLine((done and "|cff20ff20" or "|cffff5555") .. name .. "|r")
            end
        end
        local okNext, nextID = pcall(lib.Quest.nextQuestInChain, quest.id)
        if okNext and nextID and nextID > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine("Leads to", lib.Quest.name(nextID) or "", 1, 0.82, 0, 1, 1, 1)
        end
    end
    if quest.status == "log" then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open it in your quest log.", 0.5, 0.8, 1)
    elseif quest.status ~= "done" then
        local spot = Journal:Starter(quest)
        if spot and spot.name then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine("Starts with", spot.name, 1, 0.82, 0, 1, 1, 1)
            if spot.uiMap then
                local where = BazGPS and BazGPS.AddWaypoint and "Click to point BazGPS at them." or "Click to set a map pin on them."
                GameTooltip:AddLine(where, 0.5, 0.8, 1)
            end
        end
    end
    GameTooltip:Show()
end

function UI:ClickQuest(quest)
    if quest.status == "log" then
        if QuestMapFrame_OpenToQuestDetails then QuestMapFrame_OpenToQuestDetails(quest.id) end
        return
    end
    if quest.status == "done" then return end
    local spot, name = Journal:Navigate(quest)
    if spot then
        local zone = C_Map.GetMapInfo and C_Map.GetMapInfo(spot.uiMap)
        host:Print(("Waypoint set: %s%s."):format(spot.name or quest.name, zone and (" in " .. zone.name) or ""))
        PlaySound(SOUNDKIT and SOUNDKIT.UI_MAP_WAYPOINT_CONTROL_CLICK or 0)
    elseif name then
        host:Print(("%s starts with %s, but there's no spot on the map for them."):format(quest.name, name))
    end
end

---------------------------------------------------------------------------
-- The window.
---------------------------------------------------------------------------

local function ProgressBar(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(16)
    local bg = Texture(holder, "ARTWORK", "Legacy-Progressbar-BG")
    bg:SetAllPoints()
    local bar = CreateFrame("StatusBar", nil, holder)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("BOTTOMRIGHT", 0, 3)
    local fill = Texture(bar, "ARTWORK", "Legacy-Progressbar-Fill")
    bar:SetStatusBarTexture(fill)
    bar:SetMinMaxValues(0, 1)
    local frame = Texture(bar, "OVERLAY", "Legacy-Progressbar-Frame")
    frame:SetPoint("TOPLEFT", -8, 7)
    frame:SetPoint("BOTTOMRIGHT", 8, -10)
    bar.Text = bar:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    -- The frame art hangs lower than the bar, and digits have no
    -- descenders, so the text sits a pixel below where it would by default.
    bar.Text:SetPoint("CENTER", 0, 0)
    holder.Bar = bar
    function holder:SetProgress(done, total)
        bar:SetValue(total > 0 and done / total or 0)
        bar.Text:SetText(total > 0 and ("%s  (%d%%)"):format(Count(done, total), math.floor(done / total * 100)) or "")
    end
    return holder
end

local function ScrollList(parent)
    local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, 0)
    bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetPadding(2, 2, 0, 0, 2)
    ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
    return box, view
end

function UI:Create()
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "BazQuestJournalFrame", UIParent, "PortraitFrameTemplate")
    self.frame = f
    f:SetSize(880, 590)
    f:SetPoint("CENTER")
    f:SetToplevel(true)
    f:SetFrameStrata("HIGH")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, f:GetName())
    if f.SetTitle then f:SetTitle("Quest Journal")
    elseif f.TitleContainer then f.TitleContainer.TitleText:SetText("Quest Journal") end
    if f.SetPortraitToAsset then f:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Book_09") end

    local page = CreateFrame("Frame", nil, f)
    page:SetPoint("TOPLEFT", 2, -21)
    page:SetPoint("BOTTOMRIGHT", -2, 2)
    local bg = Texture(page, "BACKGROUND", "Legacy-Challenge-BG")
    bg:SetAllPoints()
    self.page = page

    -- Top left: every quest for this character.
    local overall = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    overall:SetPoint("TOPLEFT", 58, -14)
    overall:SetText("Quests completed")
    self.Overall = ProgressBar(page)
    self.Overall:SetPoint("TOPLEFT", 22, -40)
    self.Overall:SetWidth(LEFT_WIDTH - 36)

    -- Top right: the chosen zone.
    self.ZoneTitle = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
    self.ZoneTitle:SetPoint("TOPLEFT", LEFT_WIDTH + 36, -14)
    self.ZoneTitle:SetPoint("RIGHT", -40, 0)
    self.ZoneTitle:SetJustifyH("LEFT")
    self.ZoneBar = ProgressBar(page)
    self.ZoneBar:SetPoint("TOPLEFT", LEFT_WIDTH + 36, -40)
    self.ZoneBar:SetPoint("RIGHT", -36, 0)

    local divider = Texture(page, "ARTWORK", "Legacy-Tree-Frame-divider-Vertical")
    divider:SetWidth(12)
    divider:SetPoint("TOPLEFT", LEFT_WIDTH + 4, -66)
    divider:SetPoint("BOTTOMLEFT", LEFT_WIDTH + 4, 8)

    -- Left: search, filters and zones.
    local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
    search:SetHeight(20)
    search:SetPoint("TOPLEFT", 16, -72)
    search:SetAutoFocus(false)
    if search.Instructions then search.Instructions:SetText("Search zones and quests") end
    search:HookScript("OnTextChanged", function(box)
        UI.search = (box:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        UI:Update()
    end)
    self.Search = search

    local filter = CreateFrame("DropdownButton", nil, page, "WowStyle1FilterDropdownTemplate")
    -- The filter button sits at the list's right edge; the search box
    -- stretches up to it (as in the game's Legacy Challenges window).
    filter:SetPoint("TOPRIGHT", page, "TOPLEFT", LEFT_WIDTH - 8, -71)
    search:SetPoint("RIGHT", filter, "LEFT", -6, 0)
    self:SetUpFilters(filter)
    self.Filter = filter

    local zones, zoneView = ScrollList(page)
    zones:SetPoint("TOPLEFT", 8, -100)
    zones:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT_WIDTH - 16, 8)
    zoneView:SetElementExtentCalculator(function(_, data) return data.kind == "group" and GROUP_ROW or ZONE_ROW end)
    zoneView:SetElementInitializer("Button", InitZoneRow)
    self.Zones = zones

    -- Right: the zone's quests.
    local quests, questView = ScrollList(page)
    quests:SetPoint("TOPLEFT", LEFT_WIDTH + 22, -72)
    quests:SetPoint("BOTTOMRIGHT", -28, 8)
    questView:SetElementExtent(QUEST_ROW)
    questView:SetElementInitializer("Button", InitQuestRow)
    self.Quests = quests

    -- Messages: reading quests, no QuestieDB, nothing to show.
    local message = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    message:SetPoint("TOP", quests, "TOP", 0, -120)
    message:SetWidth(380)
    self.Message = message
    self.Loading = ProgressBar(page)
    self.Loading:SetPoint("TOP", message, "BOTTOM", 0, -16)
    self.Loading:SetWidth(300)
    self.Loading:Hide()

    f:SetScript("OnShow", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839)
        UI:Load()
    end)
    f:SetScript("OnHide", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
    end)
    Journal.OnChanged = function() if f:IsShown() then UI:Update() end end
    f:Hide()
    return f
end

function UI:SetUpFilters(dropdown)
    local function Toggle(key)
        return function() return Filters()[key] end, function()
            Filters()[key] = not Filters()[key]
            UI:Update()
        end
    end
    if dropdown.SetDefaultCallback then
        dropdown:SetDefaultCallback(function()
            Saved().filters = {}
            Saved()
            UI:Update()
        end)
        dropdown:SetIsDefaultCallback(IsDefaultFilters)
    end
    dropdown:SetupMenu(function(_, root)
        root:CreateTitle("Show")
        for _, row in ipairs({
            { "done", "Completed" },
            { "open", "Not completed" },
            { "unavailable", "Not available to you" },
            { "repeatable", "Repeatable quests" },
        }) do
            root:CreateCheckbox(row[2], Toggle(row[1]))
        end
        root:CreateDivider()
        root:CreateCheckbox("Hide finished zones", Toggle("hideFinished"))
    end)
end

function UI:ClickZoneRow(data)
    if data.kind == "group" then
        local folded = Saved().folded
        folded[data.key] = not folded[data.key] or nil
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    else
        self.selected = data.zone.id
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    end
    self:Update()
end

local function ShowMessage(text)
    UI.Message:SetText(text or "")
    UI.Message:SetShown(text ~= nil)
end

function UI:Load()
    if not Journal:Available() then
        self.Overall:Hide()
        self.ZoneBar:Hide()
        self.ZoneTitle:SetText("")
        ShowMessage("The Quest Journal reads every quest from the QuestieDB addon.\n\nInstall QuestieDB, then reload your interface.")
        return
    end
    if Journal.ready then
        Journal:Refresh()
        self:Update()
        return
    end
    ShowMessage("Reading every quest in Azeroth...")
    self.Loading:Show()
    self.Loading:SetProgress(0, 1)
    Journal:Build(function(done, total)
        UI.Loading:SetProgress(done, total)
    end, function()
        UI.Loading:Hide()
        ShowMessage(nil)
        UI:Update()
    end)
end

-- The zone the player is in, so the window opens somewhere useful.
local function HereZone()
    local uiMap = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not uiMap then return nil end
    local info = C_Map.GetMapInfo(uiMap)
    for id, zone in pairs(Journal.zones) do
        if info and zone.name == info.name and zone.total > 0 then return id end
    end
    return nil
end

function UI:Update()
    if not (self.frame and Journal.ready) then return end
    local search = self.search or ""
    self.Overall:Show()
    self.Overall:SetProgress(Journal.done or 0, Journal.total or 0)

    local list = ZoneList(search)
    local selectedShown
    for _, data in ipairs(list) do
        if data.kind == "zone" and data.zone.id == self.selected then selectedShown = true end
    end
    if not selectedShown then
        local here = HereZone()
        for _, data in ipairs(list) do
            if data.kind == "zone" and (data.zone.id == here) then self.selected = here; selectedShown = true end
        end
        if not selectedShown then
            for _, data in ipairs(list) do
                if data.kind == "zone" then self.selected = data.zone.id; selectedShown = true; break end
            end
        end
    end
    self.Zones:SetDataProvider(CreateDataProvider(list), ScrollBoxConstants.RetainScrollPosition)

    local zone = selectedShown and Journal.zones[self.selected]
    if not zone then
        self.ZoneTitle:SetText("")
        self.ZoneBar:Hide()
        self.Quests:SetDataProvider(CreateDataProvider({}))
        ShowMessage(search ~= "" and "No zones or quests match your search." or "No quests match your filters.")
        return
    end
    ShowMessage(nil)
    self.ZoneTitle:SetText(zone.name)
    self.ZoneBar:SetShown(zone.total > 0)
    self.ZoneBar:SetProgress(zone.done, zone.total)
    local quests = ShownQuests(zone, search, zone.matched)
    local keep = self.shownZone == zone.id and ScrollBoxConstants.RetainScrollPosition or nil
    self.shownZone = zone.id
    self.Quests:SetDataProvider(CreateDataProvider(quests), keep)
end

function UI:Toggle()
    local f = self:Create()
    f:SetShown(not f:IsShown())
end

function Journal:Toggle() UI:Toggle() end

host:AddCommand("journal", "open the Quest Journal: every quest, done or not", function() UI:Toggle() end)
