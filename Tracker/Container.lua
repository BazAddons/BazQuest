-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: the tracker frame
--
-- The container holds the "All Objectives" header, the translucent
-- background and the modules stacked beneath it. Each update hands the
-- modules the room left, top to bottom, in their fixed order.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local BASE_TOP_PADDING = 38

-- The background runs the same distance past each side of the tracker, and
-- the header bars are stretched to just past it (Templates.lua). The game's
-- runs 30 past on the left and 5 on the right, which never lined up.
local BACKGROUND_LEFT, BACKGROUND_RIGHT = -T.HEADER_BACKGROUND_SIDE, T.HEADER_BACKGROUND_SIDE
local LINE_ABOVE_HEADER_BOTTOM = 2

T.ContainerMixin = {}
local Container = T.ContainerMixin

function Container:Init()
    self.modules = {}
    self.topPaddingProviders = {}
    self.topModulePadding = 0
    self.bottomModulePadding = 10
    self.moduleSpacing = 10
    self.isCollapsed = false
    self.needsSorting = false
    -- Dirty updates run once, on the next frame. The driver is not a child
    -- of the tracker, so it still runs while the tracker is hidden.
    local driver = CreateFrame("Frame", nil, UIParent)
    driver:Hide()
    driver:SetScript("OnUpdate", function(frame)
        frame:Hide()
        self:Update(true)
    end)
    self.dirtyDriver = driver
end

function Container:MarkDirty()
    self.dirtyDriver:Show()
end

function Container:AddTopPaddingProvider(provider)
    self.topPaddingProviders[provider] = true
end

function Container:GetAvailableHeight()
    return self:GetHeight() - self.topModulePadding
end

function Container:UpdateTopPadding()
    local y = BASE_TOP_PADDING
    for provider in pairs(self.topPaddingProviders) do y = y + provider:GetTopPadding() end
    self.topModulePadding = y
end

function Container:ShouldShowHeader()
    if C_GameRules and C_GameRules.IsGameRuleActive and Enum.GameRule and Enum.GameRule.ObjectiveTrackerDisabled then
        local ok, disabled = pcall(C_GameRules.IsGameRuleActive, Enum.GameRule.ObjectiveTrackerDisabled)
        if ok and disabled then return false end
    end
    return #self.modules > 0
end

function Container:Update(dirtyUpdate)
    if not host:IsReady() or self.suspended then return end
    if not self:ShouldShowHeader() then
        self.Header:Hide()
        self:Hide()
        return
    end
    self.Header:Show()
    self.dirtyDriver:Hide()
    if self.needsSorting then
        table.sort(self.modules, function(a, b) return a.uiOrder < b.uiOrder end)
        self.needsSorting = false
    end
    self:UpdateHeight()
    local previous, first
    local availableHeight = self:GetAvailableHeight()
    self:UpdateTopPadding()

    -- Modules with priority take their room first, whatever their order.
    for _, module in ipairs(self.modules) do
        if module.hasDisplayPriority then
            local used, truncated = module:Update(availableHeight, dirtyUpdate)
            if truncated then
                availableHeight = 0
            elseif used > 0 then
                availableHeight = availableHeight - used
            end
        end
    end

    for _, module in ipairs(self.modules) do
        if not module.hasDisplayPriority then module:Update(availableHeight, dirtyUpdate) end
        local used = module:GetContentsHeight()
        if used > 0 then
            if not module.hasDisplayPriority then availableHeight = availableHeight - used end
            module:ClearAllPoints()
            if previous then
                module:SetPoint("TOP", previous, "BOTTOM", 0, -self.moduleSpacing)
            else
                module:SetPoint("TOP", 0, -self.topModulePadding)
            end
            module:SetPoint("LEFT", self, "LEFT", module.leftMargin, 0)
            first = first or module
            previous = module
        end
        if module:IsTruncated() then availableHeight = 0 end
    end

    -- A collapsed tracker's sections are hidden but keep their height, so
    -- the background goes with them, leaving the header alone.
    if previous and not self.isCollapsed then
        -- The background starts at the line under the first section's
        -- header. That line is 2 to 5 above the header frame's bottom in the art;
        -- starting at 2 keeps the background from showing above it.
        local top = first and first.Header and first.Header:IsShown() and first.Header
        self.NineSlice:ClearAllPoints()
        if top then
            self.NineSlice:SetPoint("TOP", top, "BOTTOM", 0, LINE_ABOVE_HEADER_BOTTOM)
            self.NineSlice:SetPoint("LEFT", self, "LEFT", BACKGROUND_LEFT, 0)
            self.NineSlice:SetPoint("RIGHT", self, "RIGHT", BACKGROUND_RIGHT, 0)
        else
            self.NineSlice:SetPoint("TOPLEFT", BACKGROUND_LEFT, 0)
            self.NineSlice:SetPoint("TOPRIGHT", BACKGROUND_RIGHT, 0)
        end
        self.NineSlice:SetPoint("BOTTOM", previous, "BOTTOM", 0, -self.bottomModulePadding)
        self.NineSlice:Show()
    else
        self.NineSlice:Hide()
    end
    -- The header always shows while there are modules; it is the handle
    -- that brings a collapsed tracker back.
    self:SetShown(previous ~= nil or self.isCollapsed or self.alwaysShowHeader)
    self:UpdateHeaderPosition()
    T.ItemButtons:Refresh()
end

function Container:UpdateHeaderPosition()
    local y = 0
    for provider in pairs(self.topPaddingProviders) do y = y - provider:GetTopPadding() end
    self.Header:SetPoint("TOPLEFT", self, "TOPLEFT", 0, y)
end

function Container:AddModule(module)
    for _, existing in ipairs(self.modules) do if existing == module then return end end
    self.modules[#self.modules + 1] = module
    self.needsSorting = true
    module:SetContainer(self)
    module:MarkDirty() -- lay it out afresh, even if nothing in it changed
end

function Container:RemoveModule(module)
    for index, existing in ipairs(self.modules) do
        if existing == module then
            table.remove(self.modules, index)
            module:Hide()
            self.needsSorting = true
            self:MarkDirty()
            return
        end
    end
end

function Container:HasAnyModules() return #self.modules > 0 end

function Container:HasModule(module)
    for _, existing in ipairs(self.modules) do if existing == module then return true end end
    return false
end

function Container:GetHeightToModule(target)
    if not self:HasModule(target) then return 0 end
    local height = self.topModulePadding
    for _, module in ipairs(self.modules) do
        if module == target then break end
        local moduleHeight = module:GetContentsHeight()
        if moduleHeight > 0 and height > 0 then height = height + self.moduleSpacing end
        height = height + moduleHeight
    end
    return height
end

function Container:SetBackgroundAlpha(alpha) self.NineSlice:SetAlpha(alpha) end

function Container:ToggleCollapsed() self:SetCollapsed(not self:IsCollapsed()) end

function Container:SetCollapsed(collapsed)
    self.isCollapsed = collapsed
    if host:IsReady() then BazQuestDB.collapsed = collapsed or nil end
    self.Header:SetCollapsed(collapsed)
    self:Update()
end

function Container:IsCollapsed() return self.isCollapsed end

function Container:ForceExpand()
    if self:IsCollapsed() then self:ToggleCollapsed() else self:Update() end
end

function Container:ForEachModule(callback)
    for _, module in ipairs(self.modules) do callback(module) end
end

---------------------------------------------------------------------------
-- Size and position
---------------------------------------------------------------------------

-- With no fixed height the tracker reaches down to the bottom of the
-- screen, like the game's tracker in its default place.
function Container:UpdateHeight()
    local fixed = tonumber(host:Get("height")) or 0
    if fixed > 0 then
        self:SetHeight(fixed / self:GetScale())
        return
    end
    local top = self:GetTop()
    if top then
        local bottom = (UIParent:GetBottom() or 0) * UIParent:GetEffectiveScale() / self:GetEffectiveScale()
        self:SetHeight(math.max(20, top - bottom - (tonumber(host:Get("bottomMargin")) or 0)))
    end
end

-- The minimap's horizontal center, in UIParent units.
local function MinimapCenterX()
    local x = Minimap and Minimap:GetCenter()
    if not x then return nil end
    return x * Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

function Container:IsAlignedToMinimap()
    return host:Get("alignMinimap") and MinimapCenterX() ~= nil
end

-- Centered under the minimap, its top edge at `top` (UIParent units).
function Container:PlaceAligned(top)
    local scale = self:GetScale()
    local right = MinimapCenterX() + self:GetWidth() * scale / 2
    self:ClearAllPoints()
    self:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right / scale, top / scale)
end

function Container:ApplyPosition()
    -- Saved in UIParent units; offsets are in the tracker's own (scaled) units.
    local position = host:Get("position")
    local scale = self:GetScale()
    if self:IsAlignedToMinimap() then
        local top = type(position) == "table" and position.y
        if not top then
            local currentTop = self:GetTop()
            top = currentTop and currentTop * scale or (UIParent:GetHeight() - 225)
        end
        self:PlaceAligned(top)
        self:UpdateHeight()
        return
    end
    self:ClearAllPoints()
    if type(position) == "table" and position.x and position.y then
        self:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", position.x / scale, position.y / scale)
    else
        self:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -85 / scale, -225 / scale)
    end
    self:UpdateHeight()
end

function Container:SavePosition()
    local right, top = self:GetRight(), self:GetTop()
    if not (right and top) then return end
    local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
    BazQuestDB.position = { x = right * scale, y = top * scale }
    self:ApplyPosition()
end

-- The header always takes drags: unlocked, any drag moves the tracker;
-- locked, only a Shift-drag does.
function Container:SetLocked(locked)
    self.locked = locked
    self.MoveOverlay:SetShown(not locked)
end

---------------------------------------------------------------------------
-- The frame itself
---------------------------------------------------------------------------

local frame = CreateFrame("Frame", "BazQuestTrackerFrame", UIParent)
T.Mix(frame, Container)
frame:SetSize(260, 32)
frame:SetFrameStrata("LOW")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:Hide()
frame:Init()

local nineSlice = CreateFrame("Frame", nil, frame, "NineSlicePanelTemplate")
nineSlice:SetPoint("TOPLEFT", BACKGROUND_LEFT, 0)
nineSlice:SetPoint("TOPRIGHT", BACKGROUND_RIGHT, 0)
nineSlice:SetFrameLevel(frame:GetFrameLevel())
if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
    pcall(NineSliceUtil.ApplyLayoutByName, nineSlice, "UniqueCornersLayout", "common-opacity-background")
end
-- Square top corners: the top sits under a header's line, so the angled
-- corner pieces are swapped for the plain side edges, run up to the top.
-- The side edge art is the same width as each corner (12 and 14).
for corner, edge in pairs({ TopLeftCorner = "!common-opacity-background-nineslice-edgeleft",
                            TopRightCorner = "!common-opacity-background-nineslice-edgeright" }) do
    local piece = nineSlice[corner]
    if type(piece) == "table" and piece.SetAtlas then piece:SetAtlas(edge, false) end
end
nineSlice:SetAlpha(0)
frame.NineSlice = nineSlice

local header = T:Create("BazQuestContainerHeader", frame)
header:SetPoint("TOPLEFT")
header.Text:SetText(TRACKER_ALL_OBJECTIVES or "All Objectives")
frame.Header = header

-- While unlocked, the header drags the tracker and a gold outline shows.
local overlay = CreateFrame("Frame", nil, header)
overlay:SetAllPoints()
overlay:Hide()
local outline = overlay:CreateTexture(nil, "OVERLAY")
outline:SetAllPoints()
outline:SetColorTexture(1, 0.82, 0, 0.18)
local hint = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
hint:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
hint:SetText("Drag to move - right-click to lock")
frame.MoveOverlay = overlay
header:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and not frame.locked then host:SetTrackerLocked(true) end
end)
header:SetMovable(true)
-- The tracker reaches down to the screen's bottom, so keeping all of it on
-- screen would stop it moving up or down. Only the header must stay on.
header:SetScript("OnDragStart", function()
    if frame.locked and not IsShiftKeyDown() then return end
    -- Moving it by hand means it stops following Edit Mode, from right here.
    if host:Get("followEditMode") then
        frame:SavePosition()
        host:Set("followEditMode", false)
    end
    frame.dragging = true
    -- Quest item buttons are placed by screen position; keep them with us.
    frame.dragFollower:Show()
    -- Only the header has to stay on screen while dragging; the rest of the
    -- tracker reaches to the bottom and would otherwise stop it moving down.
    frame:SetClampRectInsets(0, 0, 0, math.max(0, frame:GetHeight() - header:GetHeight()))
    if frame:IsAlignedToMinimap() then
        -- Centered under the minimap: up and down only, moved by hand.
        local uiScale = UIParent:GetEffectiveScale()
        local _, cursorY = GetCursorPosition()
        frame.verticalDrag = { cursor = cursorY / uiScale, top = frame:GetTop() * frame:GetScale() }
        return
    end
    frame:StartMoving()
end)
header:SetScript("OnDragStop", function()
    if not frame.dragging then return end
    frame.dragging = nil
    frame.verticalDrag = nil
    frame:StopMovingOrSizing()
    frame.dragFollower:Hide()
    frame:SavePosition() -- also refits the height to the new place
    frame:Update()
    frame:SetClampRectInsets(0, 0, 0, 0)
    T.ItemButtons:PlaceNow()
end)
local follower = CreateFrame("Frame", nil, frame)
follower:Hide()
follower:SetScript("OnUpdate", function()
    local drag = frame.verticalDrag
    if drag then
        local _, cursorY = GetCursorPosition()
        local top = drag.top + cursorY / UIParent:GetEffectiveScale() - drag.cursor
        -- Keep the header on screen.
        local headerHeight = header:GetHeight() * frame:GetScale()
        top = math.max(headerHeight, math.min(UIParent:GetHeight(), top))
        frame:PlaceAligned(top)
    end
    T.ItemButtons:PlaceNow()
end)
frame.dragFollower = follower
header:EnableMouse(true)
header:RegisterForDrag("LeftButton")

frame:SetScript("OnSizeChanged", function(self) self:MarkDirty() end)
frame:SetScript("OnShow", function(self) self:UpdateHeight() end)

-- Centered under the minimap: re-center whenever the minimap moves
-- (Edit Mode, another addon, a UI scale change). Checked a few times a
-- second; only the horizontal center matters.
local minimapWatch, lastMinimapX, sinceCheck = CreateFrame("Frame", nil, UIParent), nil, 0
minimapWatch:SetScript("OnUpdate", function(_, delta)
    sinceCheck = sinceCheck + delta
    if sinceCheck < 0.2 then return end
    sinceCheck = 0
    if not (frame:IsShown() and frame:IsAlignedToMinimap()) or frame.dragging then
        lastMinimapX = nil
        return
    end
    local x = MinimapCenterX()
    if lastMinimapX and math.abs(x - lastMinimapX) > 0.5 then
        frame:ApplyPosition()
        T.ItemButtons:Refresh()
    end
    lastMinimapX = x
end)

T.Frame = frame
