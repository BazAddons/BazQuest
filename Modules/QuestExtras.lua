-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: more about each quest
--
-- * Hover a quest's title for its description, rewards, experience and
--   group size, plus its place in a quest chain when QuestieDB is there.
-- * Distance and direction beside each title, updated as you move.
-- * "2/5" after a title in a quest chain (QuestieDB).
--
-- QuestieDB is optional: without it the chain parts simply do not show.
---------------------------------------------------------------------------
local addonName = ...
local host = BazQuest
local T = host.Tracker

local Extras = {}
T.QuestExtras = Extras

---------------------------------------------------------------------------
-- QuestieDB
---------------------------------------------------------------------------

local QUESTIEDB_CONTRACT = 6
local questie, questieChecked

local function QuestieDB()
    if questieChecked then return questie end
    questieChecked = true
    if type(GetLibQuestieDB) == "function" then
        local ok, lib = pcall(GetLibQuestieDB, QUESTIEDB_CONTRACT, addonName)
        if ok and lib and lib.Quest then questie = lib end
    end
    return questie
end
Extras.QuestieDB = QuestieDB

local function Field(kind, id, key)
    local lib = QuestieDB()
    local entity = lib and lib[kind]
    if not (entity and entity.Get and id) then return nil end
    local ok, value = pcall(entity.Get, id, key)
    if ok then return value end
end

-- The only quest in a list, or nil when there is none or a choice.
local function Single(list)
    if type(list) == "table" and #list == 1 then return list[1] end
end

local function Previous(questID)
    return Single(Field("Quest", questID, "preQuestSingle")) or Single(Field("Quest", questID, "preQuestGroup"))
end

local function Next(questID)
    local nextID = Field("Quest", questID, "nextQuestInChain")
    if nextID and nextID ~= 0 then return nextID end
    return Single(Field("Quest", questID, "childQuests"))
end

-- { part, total, nextID } for a quest in a chain of two or more.
local chainCache = {}
function Extras:Chain(questID)
    if not QuestieDB() then return nil end
    local cached = chainCache[questID]
    if cached ~= nil then return cached or nil end
    local seen, before, after = { [questID] = true }, 0, 0
    local id = Previous(questID)
    while id and not seen[id] and before < 40 do
        seen[id] = true
        before = before + 1
        id = Previous(id)
    end
    local nextID = Next(questID)
    id = nextID
    while id and not seen[id] and after < 40 do
        seen[id] = true
        after = after + 1
        id = Next(id)
    end
    local result = false
    if before + after > 0 then
        result = { part = before + 1, total = before + after + 1, nextID = nextID }
    end
    chainCache[questID] = result
    return result or nil
end

local function AreaName(areaID)
    if not (areaID and areaID > 0 and C_Map and C_Map.GetAreaInfo) then return nil end
    return C_Map.GetAreaInfo(areaID)
end

-- "Name (Zone)" for the first NPC or object in a questgivers field.
local function Giver(givers)
    if type(givers) ~= "table" then return nil end
    for index, kind in ipairs({ "Npc", "Object" }) do
        local id = type(givers[index]) == "table" and givers[index][1]
        if id then
            local name = Field(kind, id, "name")
            if name then
                local zone = AreaName(Field(kind, id, "zoneID"))
                return zone and ("%s (%s)"):format(name, zone) or name
            end
        end
    end
end

---------------------------------------------------------------------------
-- Title tag
---------------------------------------------------------------------------

-- The "(2/5)" a quest chain adds after the title, or nil.
function Extras:ChainTag(questID)
    if not host:Get("chainInTitle") then return nil end
    local chain = self:Chain(questID)
    return chain and ("|cff999999(%d/%d)|r"):format(chain.part, chain.total) or nil
end

function Extras:Title(questID, title)
    local tag = self:ChainTag(questID)
    return tag and (title .. " " .. tag) or title
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------

local function QualityHex(quality)
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return color and color.hex or "|cffffffff"
end

local function AddItems(tooltip, label, count, info)
    if count <= 0 then return end
    tooltip:AddLine(label, 1, 0.82, 0)
    for i = 1, count do
        local name, texture, number, quality = info(i)
        if name then
            local amount = number and number > 1 and (" x" .. number) or ""
            tooltip:AddLine(("|T%s:14:14|t %s%s|r%s"):format(texture or 134400, QualityHex(quality), name, amount), 1, 1, 1)
        end
    end
end

function Extras:ShowTooltip(block)
    local questID = block.id
    local index = C_QuestLog.GetLogIndexForQuestID(questID)
    if not index then return false end
    local info = C_QuestLog.GetInfo(index)
    local tooltip = GameTooltip
    tooltip:ClearAllPoints()
    tooltip:SetPoint("TOPRIGHT", block, "TOPLEFT", -20, 0)
    tooltip:SetOwner(block, "ANCHOR_PRESERVE")
    local title = C_QuestLog.GetTitleForQuestID(questID) or ""
    if info and info.level and info.level > 0 then title = ("[%d] %s"):format(info.level, title) end
    tooltip:SetText(title, 1, 0.82, 0, 1, true)

    local groupSize = C_QuestLog.GetSuggestedGroupSize and C_QuestLog.GetSuggestedGroupSize(questID)
    if groupSize and groupSize > 1 then
        tooltip:AddLine((GROUP_NUMBER or "Group: %d"):format(groupSize), 1, 0.5, 0.25)
    end

    local description = GetQuestLogQuestText(index)
    if description and description ~= "" then
        if #description > 400 then description = description:sub(1, 397):gsub("%s+%S*$", "") .. "..." end
        tooltip:AddLine(" ")
        tooltip:AddLine(description, 0.9, 0.9, 0.9, true)
    end

    local chain = self:Chain(questID)
    if chain then
        tooltip:AddLine(" ")
        tooltip:AddLine(("Quest chain: part %d of %d"):format(chain.part, chain.total), 0.6, 0.8, 1)
        if chain.nextID then
            local nextName = Field("Quest", chain.nextID, "name")
            if nextName then tooltip:AddLine("Next: " .. nextName, 0.8, 0.8, 0.8, true) end
            local from = Giver(Field("Quest", chain.nextID, "startedBy"))
            if from then tooltip:AddLine("From " .. from, 0.6, 0.6, 0.6, true) end
        end
    end
    local turnIn = QuestieDB() and Giver(Field("Quest", questID, "finishedBy"))
    if turnIn then
        if not chain then tooltip:AddLine(" ") end
        tooltip:AddLine("Turn in to " .. turnIn, 0.6, 0.6, 0.6, true)
    end

    local xp = GetQuestLogRewardXP and GetQuestLogRewardXP(questID) or 0
    local money = GetQuestLogRewardMoney and GetQuestLogRewardMoney(questID) or 0
    local rewards = GetNumQuestLogRewards and GetNumQuestLogRewards(questID) or 0
    local choices = GetNumQuestLogChoices and GetNumQuestLogChoices(questID, true) or 0
    if xp > 0 or money > 0 or rewards > 0 or choices > 0 then
        tooltip:AddLine(" ")
        if xp > 0 then
            tooltip:AddDoubleLine(EXPERIENCE_COLON or "Experience:", BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp, 1, 0.82, 0, 1, 1, 1)
        end
        if money > 0 then
            tooltip:AddDoubleLine(MONEY or "Money", GetMoneyString(money), 1, 0.82, 0, 1, 1, 1)
        end
        AddItems(tooltip, REWARD_ITEMS_ONLY or "You will receive:", rewards, function(i) return GetQuestLogRewardInfo(i, questID) end)
        AddItems(tooltip, REWARD_CHOICES or "Choose one:", choices, function(i) return GetQuestLogChoiceInfo(i, questID) end)
    end
    tooltip:Show()
    return true
end

---------------------------------------------------------------------------
-- Distance and direction
---------------------------------------------------------------------------

local RESERVE = 58 -- room kept at the end of the title for "999 yd" and the arrow

local function Distance(questID)
    if not C_QuestLog.GetDistanceSqToQuest then return nil end
    local ok, distanceSq, onContinent = pcall(C_QuestLog.GetDistanceSqToQuest, questID)
    distanceSq, onContinent = T.Readable(distanceSq), T.Readable(onContinent)
    if ok and onContinent and type(distanceSq) == "number" and distanceSq >= 0 then return math.sqrt(distanceSq) end
end

local function FormatDistance(yards)
    if yards >= 1000 then return ("%.1fk yd"):format(yards / 1000) end
    return ("%d yd"):format(yards)
end

-- Where the quest's marker is on your current map, in yards from you,
-- as an angle the way the game measures facing (0 north, turning left).
local function Bearing(questID)
    local map = C_Map.GetBestMapForUnit("player")
    if not (map and C_Map.GetPlayerMapPosition and C_Map.GetMapWorldSize and GetPlayerFacing) then return nil end
    local facing = T.Readable(GetPlayerFacing())
    local position = C_Map.GetPlayerMapPosition(map, "player")
    if not (facing and position) then return nil end
    local px, py = position:GetXY()
    local width, height = C_Map.GetMapWorldSize(map)
    if not (px and width and width > 0) then return nil end
    for _, poi in ipairs(C_QuestLog.GetQuestsOnMap(map) or {}) do
        if poi.questID == questID and poi.x and poi.y then
            local dx, dy = (poi.x - px) * width, (poi.y - py) * height
            if dx * dx + dy * dy < 4 then return nil end -- standing on it
            return math.atan2(-dx, -dy) - facing
        end
    end
end

function Extras:ShowsDistance() return host:Get("questDistance") end

-- Before the title is set: keeps room at its end. Returns how much to
-- give back afterwards, so objective lines keep their full width.
function Extras:ReserveDistance(block, questID)
    local text = block.DistanceText
    if not (self:ShowsDistance() and Distance(questID)) then
        if text then text:Hide(); block.DistanceArrow:Hide() end
        block.distanceQuestID = nil
        return nil
    end
    if not text then
        text = block:CreateFontString(nil, "ARTWORK")
        text:SetFontObject(T.LineFont)
        text:SetJustifyH("RIGHT")
        block.DistanceText = text
        local arrow = block:CreateTexture(nil, "ARTWORK")
        arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
        arrow:SetSize(14, 14)
        arrow:SetVertexColor(0.8, 0.8, 0.8)
        block.DistanceArrow = arrow
    end
    text:ClearAllPoints()
    block.DistanceArrow:ClearAllPoints()
    block.DistanceArrow:SetPoint("TOPRIGHT", block, "TOPRIGHT", block.rightEdgeOffset, 0)
    text:SetPoint("TOPRIGHT", block.DistanceArrow, "TOPLEFT", -1, 0)
    text:Show()
    block.distanceQuestID = questID
    self:UpdateDistance(block)
    block:AdjustRightEdgeOffset(-RESERVE)
    return RESERVE
end

function Extras:UpdateDistance(block)
    local questID = block.distanceQuestID
    if not questID or not block.DistanceText then return end
    local yards = Distance(questID)
    if not yards then
        block.DistanceText:SetText("")
        block.DistanceArrow:Hide()
        return
    end
    block.DistanceText:SetText(FormatDistance(yards))
    local color = block.isHighlighted and T.COLOR.NormalHighlight or T.COLOR.Complete
    block.DistanceText:SetTextColor(color.r, color.g, color.b)
    local angle = Bearing(questID)
    if angle then
        block.DistanceArrow:SetRotation(angle)
        block.DistanceArrow:Show()
    else
        block.DistanceArrow:Hide()
    end
end

function Extras:ClearBlock(block)
    block.distanceQuestID = nil
    if block.DistanceText then block.DistanceText:Hide(); block.DistanceArrow:Hide() end
end

local elapsed = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.2 then return end
    elapsed = 0
    if not (host:IsReady() and Extras:ShowsDistance() and T.Frame:IsVisible()) then return end
    for _, key in ipairs({ "quest", "campaign" }) do
        local module = T.modules and T.modules[key]
        if module and module:IsVisible() then
            module:EnumerateActiveBlocks(function(block)
                if block.distanceQuestID then Extras:UpdateDistance(block) end
            end)
        end
    end
end)

host:OnSettingChanged(function(key)
    if key == "*" or key == "questDistance" or key == "chainInTitle" then
        for _, name in ipairs({ "quest", "campaign" }) do
            local module = T.modules and T.modules[name]
            if module then module:MarkDirty() end
        end
    end
end)
