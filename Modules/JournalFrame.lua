-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: the Quest Journal window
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
local JOURNAL_WIDTH = 880
local RIGHT_START, RIGHT_GUTTER = LEFT_WIDTH + 22, 28
local CONTENT_WIDTH = JOURNAL_WIDTH - 4 - RIGHT_START - RIGHT_GUTTER
local LIST_INSET = 8
local DETAIL_EXTENSION = 10
local DETAIL_RIGHT = 4
local DETAIL_WIDTH = CONTENT_WIDTH + DETAIL_EXTENSION + RIGHT_GUTTER - DETAIL_RIGHT
local PAPER_TEXT_PADDING = 26
-- Both lists use the same 30-high card atlas. Keep its end caps at native height.
local CARD_ROW, GROUP_ROW = 30, 32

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
        if quest == UI.trackerQuest or (SHOWN[quest.status](f) and (zoneMatched or Matches(quest, search))) then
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
        local targeted = UI.trackerQuest and UI.trackerQuest.zone == zone.id
        if targeted or (relevant and not (f.hideFinished and finished) and #ShownQuests(zone, search, zoneMatched) > 0) then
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

-- Fix all four chamfers. Apply the nine-slice margins after each atlas
-- change because the zone list reuses rows for group headers.
local function RowAtlas(texture, name)
    Atlas(texture, name)
    if texture.SetTextureSliceMargins then
        texture:SetTextureSliceMargins(12, 10, 12, 10)
    end
end

local function CreateRowArt(row)
    row.Background = Texture(row, "BACKGROUND")
    row.Background:SetAllPoints()
    row.Hover = Texture(row, "BORDER")
    RowAtlas(row.Hover, "Legacy-Challenge-Cards-Bar-Hover")
    row.Hover:SetAllPoints()
    row.Hover:Hide()
end

local function InitZoneRow(row, data)
    if not row.Background then
        CreateRowArt(row)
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
        RowAtlas(row.Background, "Legacy-Challenge-Left-Sub-Tab")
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
        RowAtlas(row.Background, "Legacy-Challenge-Cards-Bar")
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
        CreateRowArt(row)
        RowAtlas(row.Background, "Legacy-Challenge-Cards-Bar")
        row.Icon = Texture(row, "ARTWORK")
        row.Icon:SetPoint("CENTER", row, "LEFT", 20, 0)
        row.Name = row:CreateFontString(nil, "ARTWORK")
        row.Name:SetPoint("LEFT", 36, 1)
        row.Name:SetJustifyH("LEFT")
        row.Name:SetWordWrap(true)
        row.Name:SetMaxLines(2)
        row.Level = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.Level:SetPoint("RIGHT", -14, 0)
        row.Level:SetJustifyH("RIGHT")
        row.Name:SetPoint("RIGHT", row.Level, "LEFT", -10, 0)
        row:SetScript("OnEnter", function(self) self.Hover:Show(); UI:QuestTooltip(self) end)
        row:SetScript("OnLeave", function(self) self.Hover:SetShown(self.selected == true); GameTooltip:Hide() end)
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
        text = "|cffff5555" .. text .. "|r"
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
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click for details and quest chain.", 0.5, 0.8, 1)
    GameTooltip:Show()
end

local function SetDestination(quest, destination)
    local spot, name = Journal:Navigate(quest, destination)
    if spot then
        local zone = C_Map.GetMapInfo and C_Map.GetMapInfo(spot.uiMap)
        host:Print(("Waypoint set: %s%s."):format(spot.name or quest.name, zone and (" in " .. zone.name) or ""))
        PlaySound(SOUNDKIT and SOUNDKIT.UI_MAP_WAYPOINT_CONTROL_CLICK or 0)
    elseif name then
        host:Print(("Could not set a waypoint for %s."):format(name))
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

local DETAIL_GAP = 2
local CARD_GAP = 4
local RIBBON_HEIGHT, RIBBON_TOP_TRIM = 46, 3

local function ScrollList(parent)
    local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, 0)
    bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetPadding(2, 2, 0, 0, CARD_GAP)
    ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
    return box, view
end

-- The progress-bar rail is part of the 813 x 510 journal background.
-- Sample its middle at the same scale as the full page, including the shadow.
local function BronzeRail(parent, edge, left, right)
    local rail = Texture(parent, "OVERLAY", "Legacy-Challenge-BG")
    local half = DETAIL_WIDTH / (JOURNAL_WIDTH - 4) / 2
    rail:SetTexCoord(0.5 - half, 0.5 + half, 53 / 510, 60 / 510)
    rail:SetHeight(8)
    rail:SetPoint("LEFT", edge, left)
    rail:SetPoint("RIGHT", edge, right)
    return rail
end

-- Keep the buttons' normal left-click handlers and native pressed states.
local function DetailMouseUp(_, button)
    if button == "RightButton" then
        GameTooltip:Hide()
        UI:ShowList()
    end
end

local function DestinationButton(panel, role)
    local button = CreateFrame("Button", nil, panel)
    local glow = Texture(button, "HIGHLIGHT")
    glow:SetAllPoints()
    glow:SetColorTexture(1, 0.78, 0.25, 0.10)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(role .. " - " .. self.spot.name, 1, 0.82, 0)
        GameTooltip:AddLine("Click to set a waypoint.", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnMouseUp", DetailMouseUp)
    button:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        SetDestination(self.quest, self.spot)
    end)
    return button
end

local function BindDestination(button, data, spot, right)
    button.spot, button.quest = spot, data.quest
    button:Hide()
    if not (spot and spot.name and spot.uiMap and spot.x and spot.y) then return end
    local travel = button:GetParent().travel
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", travel, data.paired and right and "TOP" or "TOPLEFT")
    button:SetPoint("BOTTOMRIGHT", travel, data.paired and not right and "BOTTOM" or "BOTTOMRIGHT")
    button:Show()
end

-- Keep the original scroll box alive behind the detail view. Back never
-- has to reconstruct the list, its filters or its scroll offset.
-- One scroll element keeps the parchment continuous across wrapped text.
local function DrawSummary(row, data)
    if not row.summary then
        local panel = CreateFrame("Frame", nil, row)
        row.summary = panel
        panel:SetAllPoints()
        panel.paper = Texture(panel, "BACKGROUND")
        -- The Forever page includes the Spellbook's toolbar above the paper.
        local page = "spellbook-Page-Right-C60"
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(page) then
            Atlas(panel.paper, page)
            panel.paper:SetTexCoord(0, 796 / 810, 54 / 682, 1)
        else
            Atlas(panel.paper, "QuestDetailsBackgrounds")
        end
        panel.paper:SetPoint("TOPLEFT")
        panel.paper:SetPoint("TOPRIGHT")
        if panel.paper.SetTextureSliceMargins then
            panel.paper:SetTextureSliceMargins(24, 22, 24, 20)
        end
        panel.bottomRail = BronzeRail(panel, panel.paper, "BOTTOMLEFT", "BOTTOMRIGHT")
        panel.travel = Texture(panel, "BACKGROUND")
        panel.travel:SetColorTexture(0.055, 0.023, 0.012, 0.36)
        panel.travel:SetPoint("TOPLEFT", panel.bottomRail, "BOTTOMLEFT")
        panel.travel:SetPoint("BOTTOMRIGHT")
        panel.divider = Texture(panel, "BORDER")
        panel.divider:SetColorTexture(0.82, 0.61, 0.35, 0.35)
        panel.divider:SetWidth(1)
        -- Center between the visible rail and the chain header as either column wraps.
        panel.divider:SetPoint("TOP", panel.travel, "TOP", 0, -6)
        panel.divider:SetPoint("BOTTOM", panel.travel, "BOTTOM", 0, 6)
        panel.startButton = DestinationButton(panel, "Start")
        panel.finishButton = DestinationButton(panel, "Turn in")
        panel.labels = {}
    end
    local panel = row.summary
    panel:Show()
    panel.paper:SetHeight(data.paperHeight)
    local function PlaceRule(rule, top)
        if not rule then
            rule = Texture(panel, "BORDER")
            rule:SetColorTexture(0.31, 0.14, 0.05, 0.55)
            rule:SetHeight(1)
        end
        rule:ClearAllPoints()
        rule:SetPoint("TOPLEFT", panel, "TOPLEFT", PAPER_TEXT_PADDING, -top)
        rule:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAPER_TEXT_PADDING, -top)
        return rule
    end
    panel.titleRule = PlaceRule(panel.titleRule, data.ruleTop)
    panel.infoRule = PlaceRule(panel.infoRule, data.infoRuleTop)
    panel.travel:SetShown(data.height > data.paperHeight)
    panel.divider:SetShown(data.paired == true)
    BindDestination(panel.startButton, data, data.giver, false)
    BindDestination(panel.finishButton, data, data.receiver, true)
    local used = 0
    local function Place(line, text, center, icon)
        used = used + 1
        local label = panel.labels[used]
        if not label then
            label = panel:CreateFontString(nil, "ARTWORK")
            panel.labels[used] = label
            label:SetWordWrap(true)
            label:SetSpacing(3)
        end
        label:Show()
        label:ClearAllPoints()
        label:SetJustifyH(center and "CENTER" or "LEFT")
        if center then
            label:SetPoint("TOP", panel, "TOPLEFT", center + line.indent / 2, -line.top)
        else
            label:SetPoint("TOPLEFT", line.left + line.indent, -line.top)
        end
        label:SetWidth(line.width)
        label:SetFontObject(line.font)
        label:SetTextColor(unpack(line.color))
        label:SetText(text)
        if icon then
            if not label.mark then label.mark = Texture(panel, "ARTWORK") end
            Atlas(label.mark, icon)
            label.mark:SetSize(20, 20)
            label.mark:ClearAllPoints()
            -- Center the icon and heading together using the rendered text width.
            local x = center and center - (line.indent + label:GetStringWidth()) / 2 or line.left
            label.mark:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -line.top + 2)
            label.mark:Show()
        elseif label.mark then
            label.mark:Hide()
        end
    end
    for _, line in ipairs(data.lines) do
        Place(line, line.text, line.second and data.halfWidth / 2, line.icon)
        if line.second then Place(line, line.second, data.halfWidth * 1.5, line.secondIcon) end
    end
    for i = used + 1, #panel.labels do
        local label = panel.labels[i]
        label:Hide()
        if label.mark then label.mark:Hide() end
    end
end

local INK, BROWN = { 0.12, 0.055, 0.015 }, { 0.34, 0.16, 0.055 }
local GOLD, CREAM, WHITE = { 1, 0.82, 0.25 }, { 0.91, 0.79, 0.65 }, { 1, 1, 1 }

function UI.InitDetailRow(row, data)
    if row.summary then row.summary:Hide() end
    if row.step then row.step:Hide() end
    if row.caption then row.caption:Hide() end
    if row.ribbon then
        for _, part in ipairs(row.ribbon) do part:Hide() end
    end
    if data.lines then
        DrawSummary(row, data)
    elseif data.quest then
        if not row.step then
            row.step = CreateFrame("Button", nil, row)
            row.step:SetPoint("TOPLEFT", LIST_INSET, 0)
            row.step:SetPoint("TOPRIGHT", -LIST_INSET, 0)
            row.step:SetHeight(CARD_ROW)
            row.step:HookScript("OnMouseUp", DetailMouseUp)
        end
        row.step:Show()
        InitQuestRow(row.step, data.quest)
        row.step.selected = data.quest == UI.detailQuest
        row.step.Hover:SetShown(row.step.selected)
        if data.number then
            row.step.Name:SetText(("%d.  %s"):format(data.number, data.quest.name))
        end
        row.step.Level:SetWordWrap(false)
        row.step.Level:SetText(data.tag)
        row.step.Level:SetTextColor(unpack(row.step.selected and WHITE or CREAM))
        if row.step.selected then row.step.Name:SetFontObject("GameFontHighlight") end
    else
        if not row.caption then row.caption = row:CreateFontString(nil, "ARTWORK") end
        local caption = row.caption
        caption:Show()
        caption:ClearAllPoints()
        caption:SetFontObject(data.font)
        caption:SetText(data.text)
        if data.banner then
            if not row.ribbon then
                -- Repeat an opaque leather strip at native scale. Alternate
                -- directions so the grain and trim meet at each seam.
                row.ribbon = {}
                -- Crop the transparent top and bridge the gap to the summary above.
                local u, v = 40 / 479, (40 + DETAIL_WIDTH / 4) / 479
                for i = 1, 4 do
                    local part = Texture(row, "BORDER", "Legacy-Challenge-Cards-Ribbon-Brown")
                    part:SetPoint("TOPLEFT", row, "TOPLEFT", (i - 1) * DETAIL_WIDTH / 4, DETAIL_GAP)
                    part:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", (i - 4) * DETAIL_WIDTH / 4, 0)
                    part:SetTexCoord(u, v, RIBBON_TOP_TRIM / RIBBON_HEIGHT, 1)
                    u, v = v, u
                    row.ribbon[i] = part
                end
            end
            for _, part in ipairs(row.ribbon) do part:Show() end
            caption:SetPoint("CENTER", 0, 4)
            caption:SetTextColor(unpack(CREAM))
        else
            caption:SetPoint("LEFT", 12, 0)
            if data.font == "GameFontDisable" then caption:SetTextColor(unpack(CREAM))
            else caption:SetTextColor(unpack(GOLD)) end
        end
    end
end

local function Location(spot)
    if not spot or not spot.name then return end
    if not spot.uiMap then return "" end
    local zone = C_Map.GetMapInfo(spot.uiMap)
    return ("%s  (%.1f, %.1f)"):format(zone and zone.name or "", spot.x * 100, spot.y * 100)
end

function UI:ShowList()
    self.trackerQuest = nil
    if not self.detailQuest then return end
    self.detailQuest = nil
    self.details:Hide()
    self.listPane:Show()
end

function UI:ClickQuest(quest)
    GameTooltip:Hide()
    local pane = self.details
    self.detailQuest = quest
    self.listPane:Hide()
    pane:Show()
    local summary = { lines = {}, height = 17, halfWidth = pane:GetWidth() / 2 }
    local rows = { summary }
    -- Measure both columns with the same font, spacing and width used to draw.
    local function Line(text, font, color, gap, second, icon, secondIcon)
        local measure = pane.measure
        local indent = icon and 24 or 0
        local left = summary.paperHeight and 16 or PAPER_TEXT_PADDING
        local width = (second and summary.halfWidth - 30 or pane:GetWidth() - 2 * left) - indent
        measure:SetFontObject(font)
        measure:SetWidth(width)
        measure:SetSpacing(3)
        measure:SetText(text)
        local height = measure:GetStringHeight()
        if second then
            measure:SetText(second)
            height = math.max(height, measure:GetStringHeight())
        end
        local top = summary.height + gap
        summary.height = top + math.ceil(math.max(height, icon and 18 or 0))
        table.insert(summary.lines, { text = text, second = second, font = font, width = width,
            left = left, indent = indent, icon = icon, secondIcon = secondIcon, top = top, color = color })
    end
    local function Heading(text, font)
        rows[#rows + 1] = { text = text, font = font, height = 24 }
    end
    local function Steps(list, numbered)
        for index, step in ipairs(list) do
            local tag = ({ done = "Complete", log = "In log", skipped = "Skipped",
                other = "Restricted", repeatable = "Repeatable" })[step.status] or "Incomplete"
            if step == quest then
                tag = numbered and ("Viewing step %d of %d"):format(index, #list) or "Viewing"
            elseif step.status == "open" and numbered then
                local nextTo = list[index - 1]
                local following = list[index + 1]
                if (nextTo and nextTo.name == step.name) or (following and following.name == step.name) then
                    local finish = Journal:Starter(step, true)
                    if finish and finish.name and #finish.name <= 30 then tag = "To " .. finish.name end
                end
            end
            local padding = index < #list and (CARD_GAP - DETAIL_GAP) or 0
            rows[#rows + 1] = { quest = step, tag = tag, height = CARD_ROW + padding,
                number = numbered and index or nil }
        end
    end
    Line(quest.name, "QuestTitleFont", INK, 3, nil, (STATUS[quest.status] or STATUS.open).atlas)
    local zone = Journal.zones[quest.zone]
    local info = { zone and zone.name or "Quest" }
    if quest.level > 0 then info[#info + 1] = "Level " .. quest.level end
    if quest.requiredLevel > 0 and quest.requiredLevel ~= quest.level then
        local requirement = "Requires level " .. quest.requiredLevel
        if quest.requiredLevel > (UnitLevel("player") or 0) then
            requirement = "|cff892014" .. requirement .. "|r"
        end
        info[#info + 1] = requirement
    end
    -- The list tooltip uses bright colors intended for a dark background.
    local status = STATUS_TEXT[quest.status]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    info[#info + 1] = quest.status == "done" and "|cff225525Completed|r" or status
    -- Position each rule after measuring the wrapped text above it.
    summary.ruleTop = summary.height + 7
    summary.height = summary.ruleTop + 1
    Line(table.concat(info, "   ·   "), "QuestFontNormalSmall", BROWN, 7)
    summary.infoRuleTop = summary.height + 7
    summary.height = summary.infoRuleTop + 1


    local lib = Journal.QuestieDB()
    local ok, goals = pcall(lib and lib.Quest.objectivesText, quest.id)
    if ok and type(goals) == "table" then
        local gap = 7
        for _, text in ipairs(goals) do
            if type(text) == "string" and text ~= "" then
                Line(text, "QuestFont", INK, gap)
                gap = 10
            end
        end
    end
    summary.paperHeight = math.max(92, summary.height + 22)
    summary.height = summary.paperHeight
    local giver = Journal:Starter(quest)
    local receiver = Journal:Starter(quest, true)
    summary.quest, summary.giver, summary.receiver = quest, giver, receiver
    local start, finish = Location(giver), Location(receiver)
    if start and finish then
        summary.paired = true
        Line("Start", "QuestFont_Huge", GOLD, 10, "Turn in", "QuestNormal", "QuestTurnin")
        Line(giver.name, "GameFontHighlight", WHITE, 4, receiver.name)
        if start ~= "" or finish ~= "" then Line(start, "GameFontHighlightSmall", CREAM, 5, finish) end
    elseif start or finish then
        local label = start and "Start" or "Turn in"
        Line(label, "QuestFont_Huge", GOLD, 10, nil, start and "QuestNormal" or "QuestTurnin")
        Line(start and giver.name or receiver.name, "GameFontHighlight", WHITE, 4)
        if (start or finish) ~= "" then Line(start or finish, "GameFontHighlightSmall", CREAM, 5) end
    end
    if start or finish then summary.height = summary.height + 9 end
    pane.action:SetShown(quest.status == "log")

    local chain, earlier, later = Journal:Chain(quest)
    rows[#rows + 1] = { text = "Quest Chain", font = "QuestFont_Huge", banner = true,
        height = RIBBON_HEIGHT - RIBBON_TOP_TRIM - DETAIL_GAP }
    if #chain == 1 and not earlier and not later then
        Heading("No linked quests recorded.", "GameFontDisable")
    else
        if earlier then
            Heading("Earlier quests", "GameFontNormal")
            Steps(earlier)
            Heading("Continues with", "GameFontNormal")
        end
        Steps(chain, #chain > 1)
        if later then
            Heading("Follow-up quests", "GameFontNormal")
            Steps(later)
        end
    end
    pane.scroll:SetDataProvider(CreateDataProvider(rows))
end

-- The stone starts 6 units above the pane and the bronze rail overlaps it by 4.
local DETAIL_HEADER_HEIGHT = 40
local HEADER_CENTER = (DETAIL_HEADER_HEIGHT - 4 - 6) / 2
local ICON_SIZE = 15

local function DetailButton(pane, anchor, offset, onClick)
    local button = CreateFrame("Button", nil, pane, "UIPanelSquareButton")
    button:SetPoint(anchor, offset, button:GetHeight() / 2 - HEADER_CENTER)
    button:HookScript("OnMouseUp", DetailMouseUp)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.tooltipText, 1, 0.82, 0)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function()
        GameTooltip:Hide()
        onClick()
    end)
    return button
end

local function CreateDetails(page, listPane)
    local pane = CreateFrame("Frame", nil, page)
    pane:EnableMouse(true)
    pane:SetScript("OnMouseUp", DetailMouseUp)
    -- Details use the full width between the divider and the inner frame.
    pane:SetPoint("TOPLEFT", listPane, "TOPLEFT", -DETAIL_EXTENSION, 0)
    pane:SetPoint("BOTTOMRIGHT", listPane, "BOTTOMRIGHT", RIGHT_GUTTER - DETAIL_RIGHT, 0)
    -- Tile the Appearances stone across the full inset.
    local stone = Texture(pane, "BACKGROUND")
    Atlas(stone, "collections-background-tile", true)
    stone:SetHorizTile(true)
    stone:SetVertTile(true)
    stone:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 6)
    stone:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -DETAIL_RIGHT, 3)
    local buttonInset = 8
    local heading = pane:CreateFontString(nil, "ARTWORK", "QuestFont_Huge")
    local face, size, flags = heading:GetFont()
    if face and size then heading:SetFont(face, size * 1.10, flags) end
    -- Compensate for the title font's low baseline.
    heading:SetPoint("CENTER", pane, "TOP", 0, 1.5 - HEADER_CENTER)
    heading:SetTextColor(unpack(CREAM))
    heading:SetText("Quest Details")

    local back = DetailButton(pane, "TOPLEFT", buttonInset, function() UI:ShowList() end)
    SquareButton_SetIcon(back, "LEFT")
    back.tooltipText = "Back to list"
    local action = DetailButton(pane, "TOPRIGHT", -buttonInset, function()
        if QuestMapFrame_OpenToQuestDetails then QuestMapFrame_OpenToQuestDetails(UI.detailQuest.id) end
    end)
    action.tooltipText = "Open Quest Log"
    action.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    action.icon:SetSize(ICON_SIZE, ICON_SIZE)
    action.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pane.action = action
    pane.measure = pane:CreateFontString(nil, "ARTWORK")
    pane.measure:SetWordWrap(true)
    pane.measure:Hide()
    -- WowScrollBoxList handles wheel input independently of a scrollbar.
    local scroll = CreateFrame("Frame", nil, pane, "WowScrollBoxList")
    local view = CreateScrollBoxListLinearView()
    view:SetPadding(0, 2, 0, 0, DETAIL_GAP)
    scroll:Init(view)
    scroll:EnableMouseWheel(true)
    scroll:EnableMouse(true)
    scroll:HookScript("OnMouseUp", DetailMouseUp)
    scroll:SetPoint("TOPLEFT", 0, -DETAIL_HEADER_HEIGHT)
    scroll:SetPoint("BOTTOMRIGHT")
    -- Keep the upper rail fixed as long quest chains scroll beneath it.
    local seam = CreateFrame("Frame", nil, pane)
    seam:SetFrameLevel(scroll:GetFrameLevel() + 10)
    seam:SetAllPoints(pane)
    BronzeRail(seam, scroll, "TOPLEFT", "TOPRIGHT")
    view:SetElementExtentCalculator(function(_, data) return data.height end)
    view:SetElementInitializer("Frame", UI.InitDetailRow)
    pane.scroll = scroll
    pane:Hide()
    return pane
end

function UI:Create()
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "BazQuestJournalFrame", UIParent, "PortraitFrameTemplate")
    self.frame = f
    f:SetSize(JOURNAL_WIDTH, 590)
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
    self.ZoneTitle:SetWordWrap(false)
    self.ZoneBar = ProgressBar(page)
    self.ZoneBar:SetPoint("TOPLEFT", LEFT_WIDTH + 36, -40)
    self.ZoneBar:SetPoint("RIGHT", -36, 0)

    -- Keep the divider finials above the expanded stone background.
    local trim = CreateFrame("Frame", nil, page)
    trim:SetAllPoints()
    trim:SetFrameLevel(page:GetFrameLevel() + 2)
    local divider = Texture(trim, "ARTWORK", "Legacy-Tree-Frame-divider-Vertical")
    divider:SetWidth(12)
    divider:SetPoint("TOPLEFT", LEFT_WIDTH + 4, -66)
    divider:SetPoint("BOTTOMLEFT", LEFT_WIDTH + 4, 2.5)

    -- Left: search, filters and zones.
    local controlHeight, controlTop = 20, -72
    local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
    search:SetHeight(controlHeight)
    search:SetPoint("TOPLEFT", 16, controlTop)
    search:SetAutoFocus(false)
    if search.Instructions then search.Instructions:SetText("Search zones and quests") end
    search:HookScript("OnTextChanged", function(box)
        UI:ShowList()
        UI.search = (box:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        UI:Update()
    end)
    self.Search = search

    local filter = CreateFrame("DropdownButton", nil, page, "WowStyle1FilterDropdownTemplate")
    -- The filter button sits at the list's right edge; the search box
    -- stretches up to it (as in the game's Legacy Challenges window).
    filter:SetHeight(controlHeight)
    filter:SetPoint("TOPRIGHT", page, "TOPLEFT", LEFT_WIDTH - 8, controlTop)
    search:SetPoint("TOPRIGHT", filter, "TOPLEFT", -6, 0)
    self:SetUpFilters(filter)
    -- Forever's dropdown art has extra transparent padding above and below.
    -- Extend only the border, keeping the label, arrow and reset button in place.
    local border = filter.Background
    if border then
        border:ClearAllPoints()
        border:SetPoint("TOPLEFT", filter, "TOPLEFT", -4, 4.5)
        border:SetPoint("BOTTOMRIGHT", filter, "BOTTOMRIGHT", 4, -5)
    end
    self.Filter = filter

    local zones, zoneView = ScrollList(page)
    zones:SetPoint("TOPLEFT", LIST_INSET, -100)
    zones:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT_WIDTH - 16, 8)
    zoneView:SetElementExtentCalculator(function(_, data) return data.kind == "group" and GROUP_ROW or CARD_ROW end)
    zoneView:SetElementInitializer("Button", InitZoneRow)
    self.Zones = zones

    -- Right: the zone's quests.
    local listPane = CreateFrame("Frame", nil, page)
    listPane:SetPoint("TOPLEFT", RIGHT_START, -72)
    listPane:SetPoint("BOTTOMRIGHT", -RIGHT_GUTTER, 8)
    self.listPane = listPane
    self.details = CreateDetails(page, listPane)
    local quests, questView = ScrollList(listPane)
    quests:SetAllPoints(listPane)
    questView:SetElementExtent(CARD_ROW)
    questView:SetElementInitializer("Button", InitQuestRow)
    self.Quests = quests

    -- Messages: reading quests, no QuestieDB, nothing to show.
    local message = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    message:SetPoint("TOP", quests, "TOP", 0, -120)
    message:SetWidth(CONTENT_WIDTH - 32)
    self.Message = message
    self.Loading = ProgressBar(page)
    self.Loading:SetPoint("TOP", message, "BOTTOM", 0, -16)
    self.Loading:SetWidth(CONTENT_WIDTH - 32)
    self.Loading:Hide()

    f:SetScript("OnShow", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839)
        UI:Load()
    end)
    f:SetScript("OnHide", function()
        UI.pendingQuestID = nil
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
    end)
    Journal.OnChanged = function() if f:IsShown() then UI:Update() end end
    f:Hide()
    return f
end

function UI:SetUpFilters(dropdown)
    local function Toggle(key)
        return function() return Filters()[key] end, function()
            UI:ShowList()
            Filters()[key] = not Filters()[key]
            UI:Update()
        end
    end
    if dropdown.SetDefaultCallback then
        dropdown:SetDefaultCallback(function()
            UI:ShowList()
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
    self:ShowList()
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
    -- Shift-click may arrive while QuestieDB is still building its index.
    local requested = self.pendingQuestID
    self.pendingQuestID = nil
    if requested then
        self:ShowList()
        local quest = Journal.byID[requested]
        local zone = quest and Journal.zones[quest.zone]
        if not zone then
            host:Print("This quest is missing from the Journal. Opening the quest log.")
            self.frame:Hide()
            QuestMapFrame_OpenToQuestDetails(requested)
            return
        end
        self.selected, self.detailQuest, self.trackerQuest = zone.id, quest, quest
        Saved().folded[zone.group] = nil
    end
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
        self:ShowList()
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
    if requested then
        for i, row in ipairs(list) do
            if row.zone == zone then self.Zones:ScrollToNearest(i, 0, true); break end
        end
        for i, quest in ipairs(quests) do
            if quest == self.trackerQuest then self.Quests:ScrollToNearest(i, 0, true); break end
        end
    end
    if self.detailQuest then self:ClickQuest(self.detailQuest) end
end

function UI:Toggle()
    local f = self:Create()
    f:SetShown(not f:IsShown())
end

function Journal:Toggle() UI:Toggle() end

function Journal:OpenQuest(questID)
    local frame = UI:Create()
    UI.pendingQuestID = questID
    if frame:IsShown() then
        UI:Load()
    else
        frame:Show() -- OnShow starts the load.
    end
    if frame:IsShown() then frame:Raise() end
end

-- Like the search box, this belongs to the scroll frame, outside its
-- scrolling Contents. It disappears with the list when details open.
function UI:AttachJournalButton(list)
    if self.journalButton or not list or not Journal:Available() then return end

    -- Preserve the top and the search row. Only inset the stock bottom edge.
    for i = 1, list:GetNumPoints() do
        local point, relative, relativePoint, x, y = list:GetPoint(i)
        if point == "BOTTOMRIGHT" then
            -- QuestLogBorderFrameTemplate extends six pixels below the list.
            local border, height, gap = 6, 22, 3
            list:SetPoint(point, relative, relativePoint, x, y + border + height + 2 * gap)
            local button = CreateFrame("Button", nil, list, "UIPanelButtonTemplate")
            self.journalButton = button
            button:SetSize(140, height)
            button:SetPoint("TOP", list, "BOTTOM", 0, -border - gap)
            button:SetText("Quest Journal")
            button:SetScript("OnClick", function()
                local frame = UI:Create()
                frame:Show()
                frame:Raise()
            end)
            return
        end
    end
end

local function ShowQuestieDBNotice()
    if host:Get("hideQuestieDBNotice") or Journal:Available() then return end
    StaticPopupDialogs.BAZQUEST_MISSING_QUESTIEDB = {
        text = "|cffffd100BazQuest|r\n\nThe Quest Journal is unavailable without QuestieDB. Install or enable QuestieDB to use it.\n\nYour quest tracker will still work.",
        button1 = "Okay",
        button2 = "Never show this again",
        -- Escape and other dismissals also call OnCancel.
        OnCancel = function(_, _, reason)
            if reason == "clicked" then host:Set("hideQuestieDBNotice", true) end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    StaticPopup_Show("BAZQUEST_MISSING_QUESTIEDB")
end

host:OnInitialize(function()
    if not Journal:Available() then
        host.Tracker.AfterCombat("questieDBNotice", ShowQuestieDBNotice)
        return
    end
    if QuestScrollFrame then
        UI:AttachJournalButton(QuestScrollFrame)
    else
        -- The world map can load after login.
        local loader = CreateFrame("Frame")
        loader:RegisterEvent("ADDON_LOADED")
        loader:SetScript("OnEvent", function(self)
            if QuestScrollFrame then
                self:UnregisterEvent("ADDON_LOADED")
                UI:AttachJournalButton(QuestScrollFrame)
            end
        end)
    end
end)

host:AddCommand("journal", "open the Quest Journal: every quest, done or not", function() UI:Toggle() end)
