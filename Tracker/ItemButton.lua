-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: quest item buttons
--
-- Using a quest item is a protected action, so these are secure action
-- buttons. Secure buttons cannot be moved, shown, hidden or changed in
-- combat, and any frame they are anchored to would become locked in
-- combat too - which would stop the tracker rearranging itself. So the
-- buttons live on their own holder and are placed by screen position
-- after each layout, out of combat. Anything that changes during combat
-- is caught up the moment combat ends. The look (frame art, range dot,
-- cooldown, glow inside the quest area) matches the game's buttons.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local Items = {}
T.ItemButtons = Items

local holder = CreateFrame("Frame", "BazQuestItemButtonHolder", UIParent)
holder:SetAllPoints(UIParent)
holder:SetFrameStrata("LOW")
holder:SetFrameLevel(50)
Items.holder = holder

local active, pool = {}, {}

---------------------------------------------------------------------------
-- The button
---------------------------------------------------------------------------

local Button = {}

function Button:UpdateCooldown()
    local index = self.questLogIndex
    if not index or not GetQuestLogSpecialItemCooldown then return end
    local start, duration, enable = GetQuestLogSpecialItemCooldown(index)
    if start then
        if CooldownFrame_Set then CooldownFrame_Set(self.Cooldown, start, duration, enable) end
        local dim = duration > 0 and enable == 0
        self.icon:SetVertexColor(dim and 0.4 or 1, dim and 0.4 or 1, dim and 0.4 or 1)
    end
end

function Button:UpdateInsideBlob(questID, inside)
    if questID == self.questID and inside then
        if not self.GlowAnim:IsPlaying() then
            self.Glow:Show()
            self.loopCount = 0
            self.GlowAnim:Restart()
        end
    end
end

function Button:OnUpdate(elapsed)
    local timer = self.rangeTimer
    if not timer or not self.questLogIndex then return end
    timer = timer - elapsed
    if timer <= 0 then
        local _, _, charges = GetQuestLogSpecialItemInfo(self.questLogIndex)
        if not charges or charges ~= self.charges then
            if T.modules and T.modules.quest then T.modules.quest:MarkDirty() end
            return
        end
        local valid = IsQuestLogSpecialItemInRange and IsQuestLogSpecialItemInRange(self.questLogIndex)
        if valid == 0 then
            self.HotKey:Show(); self.HotKey:SetVertexColor(1, 0.1, 0.1)
        elseif valid == 1 then
            self.HotKey:Show(); self.HotKey:SetVertexColor(0.6, 0.6, 0.6)
        else
            self.HotKey:Hide()
        end
        timer = TOOLTIP_UPDATE_TIME or 0.2
    end
    self.rangeTimer = timer
end

-- Called by the block during layout. The secure parts wait for peace.
function Button:SetUp(questLogIndex)
    local link, item, charges = GetQuestLogSpecialItemInfo(questLogIndex)
    self.questLogIndex = questLogIndex
    self.questID = C_QuestLog.GetQuestIDForLogIndex(questLogIndex)
    self.link, self.charges = link, charges
    self.rangeTimer = -1
    self.icon:SetTexture(item)
    if charges and charges > 1 then
        self.Count:SetText(charges); self.Count:Show()
    else
        self.Count:Hide()
    end
    self:UpdateCooldown()
    if C_Minimap and C_Minimap.IsInsideQuestBlob and self.questID then
        self:UpdateInsideBlob(self.questID, C_Minimap.IsInsideQuestBlob(self.questID))
    end
    if self:GetAttribute("item") ~= link then
        if InCombatLockdown() then
            Items.pending = true
        else
            self:SetAttribute("item", link)
        end
    end
end

-- Remember where on the block this button belongs; placed after layout.
function Button:PlaceOnBlock(block, previous, settings, spacing)
    self.ownerBlock, self.previous = block, previous
    self.offsetX, self.offsetY, self.spacing = settings.offsetX or 0, settings.offsetY or 0, spacing or 0
end

function Button:ReleaseFromBlock()
    self.ownerBlock, self.previous = nil, nil
    active[self] = nil
    pool[#pool + 1] = self
    self.used = nil
    Items:Refresh()
end

local function Create()
    local button = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
    T.Mix(button, Button)
    button:SetSize(26, 26)
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("type", "item")
    button:SetAttribute("shift-type1", "") -- Shift-click links the item instead

    button.Glow = T.Texture(button, "BACKGROUND", 0, { atlas = "UI-QuestTrackerButton-QuestItem-Frame-Glow", useAtlasSize = true, hidden = true })
    button.Glow:SetPoint("CENTER")
    button.HotKey = T.Font(button, "ARTWORK", NumberFontNormalSmallGray, { justifyH = "LEFT", text = RANGE_INDICATOR or "●" })
    button.HotKey:SetSize(29, 10)
    button.HotKey:SetPoint("TOPRIGHT", 16, -2)
    button.icon = T.Texture(button, "BORDER", 0)
    button.icon:SetAllPoints()
    button.Count = T.Font(button, "BORDER", NumberFontNormal, { justifyH = "RIGHT", hidden = true })
    button.Count:SetPoint("BOTTOMRIGHT", -3, 2)
    button.Cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.Cooldown:SetAllPoints()

    button:SetNormalAtlas("UI-QuestTrackerButton-QuestItem-Frame")
    local normal = button:GetNormalTexture()
    normal:ClearAllPoints()
    normal:SetSize(42, 42)
    normal:SetPoint("CENTER")
    button:SetPushedAtlas("UI-QuestTrackerButton-QuestItem-Frame")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    button.GlowAnim = T.AnimationGroup(button, nil, {
        { "Alpha", button.Glow, { duration = 1, from = 0, to = 1 } },
    }, { looping = "BOUNCE" })
    button.GlowAnim:SetScript("OnLoop", function()
        button.loopCount = (button.loopCount or 0) + 1
        if button.loopCount >= 6 then
            button.Glow:Hide()
            button.GlowAnim:Stop()
        end
    end)

    button:SetScript("OnUpdate", button.OnUpdate)
    button:SetScript("OnEvent", function(self, event, ...)
        if event == "PLAYER_TARGET_CHANGED" then
            self.rangeTimer = -1
        elseif event == "BAG_UPDATE_COOLDOWN" then
            self:UpdateCooldown()
        elseif event == "PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED" then
            self:UpdateInsideBlob(...)
        end
    end)
    button:SetScript("OnShow", function(self)
        self:RegisterEvent("PLAYER_TARGET_CHANGED")
        self:RegisterEvent("BAG_UPDATE_COOLDOWN")
        pcall(self.RegisterEvent, self, "PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED")
    end)
    button:SetScript("OnHide", function(self) self:UnregisterAllEvents() end)
    button:SetScript("OnEnter", function(self)
        if not self.questLogIndex then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetQuestLogSpecialItem(self.questLogIndex)
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:HookScript("OnClick", function(self)
        if IsModifiedClick("CHATLINK") and self.link and ChatFrameUtil and ChatFrameUtil.GetActiveWindow
            and ChatFrameUtil.GetActiveWindow() then
            ChatFrameUtil.InsertLink(self.link)
        end
    end)
    button:Hide()
    return button
end

-- Right-edge frame settings for quest modules use this to get a button.
function Items.Acquire()
    local button = table.remove(pool) or Create()
    active[button] = true
    button.used = true
    return button
end

---------------------------------------------------------------------------
-- Placement, after every layout (and when combat ends)
---------------------------------------------------------------------------

local function Place(button)
    local block = button.ownerBlock
    if not (block and block:IsVisible() and block:GetRight()) then
        button:Hide()
        return
    end
    -- With the tracker's scale, the block's own coordinates are the offsets.
    button:SetScale(block:GetEffectiveScale() / holder:GetEffectiveScale())
    button:ClearAllPoints()
    local previous = button.previous
    if previous and previous:IsVisible() and previous:GetLeft() then
        local _, y = previous:GetCenter()
        button:SetPoint("RIGHT", holder, "BOTTOMLEFT", previous:GetLeft() - button.spacing, y)
    else
        button:SetPoint("TOPRIGHT", holder, "BOTTOMLEFT", block:GetRight() + button.offsetX, block:GetTop() + button.offsetY)
    end
    if button.link and button:GetAttribute("item") ~= button.link then button:SetAttribute("item", button.link) end
    button:Show()
end

local function PlaceAll()
    Items.pending = nil
    for button in pairs(active) do Place(button) end
    for _, button in ipairs(pool) do button:Hide() end
end

-- Placement waits for the frame after layout, when positions are final.
local refresh = CreateFrame("Frame")
refresh:Hide()
refresh:SetScript("OnUpdate", function(self)
    self:Hide()
    if InCombatLockdown() then Items.pending = true; return end
    PlaceAll()
end)

function Items:Refresh()
    refresh:Show()
end

-- Places the buttons now, for when the tracker itself is moving.
function Items:PlaceNow()
    if InCombatLockdown() then self.pending = true; return end
    refresh:Hide()
    PlaceAll()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function() Items:Refresh() end)

function Items:IsPending() return self.pending end
function Items:ActiveButtons() return active end
