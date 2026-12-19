-- SPDX-License-Identifier: MIT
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

-- A log index can be reused even before the next tracker layout. Only read
-- item-specific UI data from a slot that still describes the committed action.
local function CurrentItem(button)
    local index = button.questLogIndex
    if not button.ownerBlock or not index or not button.link
        or C_QuestLog.GetQuestIDForLogIndex(index) ~= button.questID then return end
    local link, _, charges = GetQuestLogSpecialItemInfo(index)
    if link == button.link then return index, charges end
end

local function ShowTooltip(button)
    if not button.link then GameTooltip:Hide(); return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    local index = CurrentItem(button)
    if index then
        GameTooltip:SetQuestLogSpecialItem(index)
    else
        GameTooltip:SetHyperlink(button.link)
    end
end

function Button:UpdateCooldown(index)
    index = index or CurrentItem(self)
    if not index or not GetQuestLogSpecialItemCooldown then return end
    local start, duration, enable = GetQuestLogSpecialItemCooldown(index)
    if start and duration then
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
        self.rangeTimer = TOOLTIP_UPDATE_TIME or 0.2
        local index, charges = CurrentItem(self)
        if not index then
            self.HotKey:Hide()
            self.rangeTimer = nil
            if InCombatLockdown() then Items.pending = true
            elseif self.ownerBlock then self.ownerBlock.parentModule:MarkDirty() end
            return
        end
        if charges and charges ~= self.charges then
            self.ownerBlock.parentModule:MarkDirty()
            return
        end
        local valid = IsQuestLogSpecialItemInRange and IsQuestLogSpecialItemInRange(index)
        if valid == 0 then
            self.HotKey:Show(); self.HotKey:SetVertexColor(1, 0.1, 0.1)
        elseif valid == 1 then
            self.HotKey:Show(); self.HotKey:SetVertexColor(0.6, 0.6, 0.6)
        else
            self.HotKey:Hide()
        end
    else
        self.rangeTimer = timer
    end
end

-- Commit the secure item before changing anything that identifies it. Keep
-- the old action and its presentation together until a fresh post-combat layout.
function Button:SetUp(questID, questLogIndex)
    local link, item, charges
    if questLogIndex and C_QuestLog.GetQuestIDForLogIndex(questLogIndex) == questID then
        link, item, charges = GetQuestLogSpecialItemInfo(questLogIndex)
    end
    local current = self:GetAttribute("item")
    if InCombatLockdown() and (not link or current ~= link or self.questID ~= questID) then
        Items.pending = true
        self.rangeTimer = nil
        self.HotKey:Hide()
        if GameTooltip:IsOwned(self) then ShowTooltip(self) end
        return
    end
    if current ~= link then self:SetAttribute("item", link) end
    if self.link ~= link or self.questID ~= questID then
        self.Cooldown:Clear()
        self.icon:SetVertexColor(1, 1, 1)
        self.HotKey:Hide()
        self.GlowAnim:Stop()
        self.Glow:Hide()
    end
    self.questLogIndex, self.questID = questLogIndex, questID
    self.link, self.charges = link, charges
    if GameTooltip:IsOwned(self) then ShowTooltip(self) end
    if not link then self:Hide(); return end
    self.rangeTimer = -1
    self.icon:SetTexture(item)
    if charges and charges > 1 then
        self.Count:SetText(charges); self.Count:Show()
    else
        self.Count:Hide()
    end
    self:UpdateCooldown(questLogIndex)
    if C_Minimap and C_Minimap.IsInsideQuestBlob and self.questID then
        self:UpdateInsideBlob(self.questID, C_Minimap.IsInsideQuestBlob(self.questID))
    end
end

-- Remember where on the block this button belongs; placed after layout.
function Button:PlaceOnBlock(block, previous, settings, spacing)
    self.ownerBlock, self.previous = block, previous
    self.offsetX, self.offsetY, self.spacing = settings.offsetX or 0, settings.offsetY or 0, spacing or 0
end

function Button:ReleaseFromBlock()
    self.ownerBlock, self.previous = nil, nil
    self.rangeTimer = nil
    self.HotKey:Hide()
    self.GlowAnim:Stop()
    self.Glow:Hide()
    if GameTooltip:IsOwned(self) then ShowTooltip(self) end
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
        if not self.ownerBlock then return end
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
    button:SetScript("OnEnter", ShowTooltip)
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
    -- Even a released button may still be visible and usable in combat.
    if InCombatLockdown() then Items.pending = true; return end
    local button = table.remove(pool) or Create()
    active[button] = true
    button.used = true
    return button
end

---------------------------------------------------------------------------
-- Placement, after every layout (and when combat ends)
---------------------------------------------------------------------------

-- A visible secure button cannot follow a scroll during combat. This
-- includes released buttons still waiting to be hidden after combat.
function Items:ScrollLocked()
    if not InCombatLockdown() then return false end
    for button in pairs(active) do if button:IsVisible() then return true end end
    for _, button in ipairs(pool) do if button:IsVisible() then return true end end
    return false
end

local function Place(button)
    local block = button.ownerBlock
    local top = block and block:GetTop()
    if not (button.link and top and block:IsVisible() and block:GetRight()) then
        button:Hide()
        return
    end
    -- The secure holder is outside the clipping frame. Never leave a
    -- clickable quest item over the header or below the visible list.
    top = top + button.offsetY
    local viewport = T.Frame.viewport
    local edge = viewport:GetTop()
    if not edge or top > edge or top - button:GetHeight() < edge - viewport:GetHeight() then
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
        button:SetPoint("TOPRIGHT", holder, "BOTTOMLEFT", block:GetRight() + button.offsetX, top)
    end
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
events:SetScript("OnEvent", function()
    -- Re-read both watch lists, including removals, changed indices and items
    -- that were first requested while we couldn't acquire secure buttons.
    if Items.pending then
        T.modules.quest:MarkDirty()
        T.modules.campaign:MarkDirty()
    end
    Items:Refresh()
end)

function Items:IsPending() return self.pending end
function Items:ActiveButtons() return active end
