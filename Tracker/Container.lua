-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: the tracker frame
--
-- All Objectives stays fixed. The sections below it share a clipped
-- viewport, so long lists can scroll without rebuilding quest blocks.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local BASE_TOP_PADDING = 38
local MIN_TRACKER_HEIGHT = BASE_TOP_PADDING + 52

-- The background runs the same distance past each side of the tracker, and
-- the header bars are stretched to just past it (Templates.lua). The game's
-- runs 30 past on the left and 5 on the right, which never lined up.
local BACKGROUND_LEFT, BACKGROUND_RIGHT = -T.HEADER_BACKGROUND_SIDE, T.HEADER_BACKGROUND_SIDE
local LINE_ABOVE_HEADER_BOTTOM = 2
local PRIMARY_LINE_ABOVE_BOTTOM = 3
local VIEWPORT_SIDE = T.HEADER_BACKGROUND_SIDE + 3 -- include the header end caps
local BAR_INSET = 5

T.ContainerMixin = {}
local Container = T.ContainerMixin

-- Use the journal's native art and button states, without the steppers
-- or the empty space the template reserves for them.
local function CreateScrollBar(owner)
    local bar = CreateFrame("EventFrame", nil, owner, "MinimalScrollBar")
    bar:Hide()
    bar:GetBackStepper():Hide()
    bar:GetForwardStepper():Hide()
    local track = bar:GetTrack()
    track:ClearAllPoints()
    track:SetAllPoints(bar)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", function(_, delta) owner:ScrollByWheel(delta) end)
    bar:RegisterCallback("OnScroll", function(self, fraction)
        if bar.syncing then return end
        self:ScrollTo(1 + math.floor(fraction * (self.lastScrollIndex - 1) + 0.5))
    end, owner)
    return bar
end

-- Blizzard fires OnScroll for programmatic changes as well as drags.
local function SyncScrollBar(self)
    local bar = self.scrollBar
    local fraction = (self.scrollIndex - 1) / (self.lastScrollIndex - 1)
    if bar:GetScrollPercentage() == fraction then return end
    bar.syncing = true
    bar:SetScrollPercentage(fraction, true)
    bar.syncing = false
end

function Container:Init()
    self.modules = {}
    self.topPaddingProviders = {}
    self.topModulePadding = 0
    self.bottomModulePadding = 10
    self.moduleSpacing = 10
    self.isCollapsed = false
    self.needsSorting = false
    self.scrollIndex, self.lastScrollIndex, self.scrollStops = 1, 1, {}
    self.viewport = CreateFrame("Frame", nil, self)
    self.viewport:SetClipsChildren(true)
    self.viewport:SetWidth(self:GetWidth() + 2 * VIEWPORT_SIDE)
    self.content = CreateFrame("Frame", nil, self.viewport)
    self.content:SetWidth(self:GetWidth())
    self.scrollBar = CreateScrollBar(self)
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
    return math.max(0, self:GetHeight() - self.topModulePadding)
end

-- A stop is a boundary between whole quests. Keep a section or expanded
-- zone heading with its first quest when both fit in the viewport.
function Container:AddScrollRow(bottom, keepWithNext)
    local stops = self.scrollStops
    local n = #stops
    if self.keepWithNext and bottom - stops[n - 1] <= self:GetAvailableHeight() then
        n = n - 1
    end
    stops[n + 1] = bottom
    self.keepWithNext = keepWithNext
end

-- A single quest may be taller than the entire viewport. Only then
-- break it into chunks, preferring the gaps between objective lines.
local function SplitTallQuest(self, block, top, bottom)
    local cuts = {}
    local function Lines(text, y, height)
        local count = math.max(1, text:GetNumLines() or 1)
        local step = (height + T.WRAP_SPACING) / count
        for i = 1, count do
            cuts[#cuts + 1] = y + step * i - T.WRAP_SPACING
        end
    end
    if block.HeaderText then Lines(block.HeaderText, top, block.HeaderText:GetHeight()) end
    for _, line in pairs(block.usedLines) do
        if line.layoutTop then Lines(line.Text, top + line.layoutTop, line:GetHeight()) end
    end
    table.sort(cuts)
    local room = self:GetAvailableHeight()
    local stops = self.scrollStops
    local start = stops[#stops]
    -- Include the heading on the first page if we can fit text under it.
    if self.keepWithNext and cuts[1] and cuts[1] <= stops[#stops - 1] + room then
        start = stops[#stops - 1]
    end
    local index = 1
    while bottom - start > room do
        local cut
        while cuts[index] and cuts[index] <= start + room do
            cut = cuts[index]
            index = index + 1
        end
        -- Fixed artwork or a viewport too short for even one line.
        start = cut and cut > start and cut or start + room
        self:AddScrollRow(start)
    end
end

function Container:MeasureSection(module, y)
    local block = module.firstBlock
    local headerEnd = y + module.headerHeight
    local gap = block and math.min(5, -module.fromHeaderOffsetY / 2) or 0
    self:AddScrollRow(headerEnd + gap, block ~= nil)
    while block do
        local top = y + block.layoutTop
        local nextBlock = block.nextBlock
        local padding = nextBlock and math.min(6, -module.fromBlockOffsetY / 2) or 0
        local bottom = top + block.height
        local room = self:GetAvailableHeight()
        if bottom - self.scrollStops[#self.scrollStops] > room then
            SplitTallQuest(self, block, top, bottom)
        end
        -- Trailing space alone must never create an extra scroll step.
        local stops = self.scrollStops
        local limit = stops[#stops] + room
        if self.keepWithNext and bottom <= stops[#stops - 1] + room then
            limit = stops[#stops - 1] + room
        end
        self:AddScrollRow(math.min(bottom + padding, limit), block.keepWithNext and nextBlock ~= nil)
        block = nextBlock
    end
end

function Container:ShowScrollPage(index)
    local stops, room = self.scrollStops, self:GetAvailableHeight()
    self.scrollIndex = math.max(1, math.min(index, self.lastScrollIndex))
    local offset = stops[self.scrollIndex]
    local last = self.scrollIndex
    while stops[last + 1] and stops[last + 1] - offset <= room do last = last + 1 end
    local visible = stops[last] - offset
    if last == #stops then visible = math.min(room, visible + self.bottomModulePadding) end
    self.viewport:SetHeight(math.max(1, visible))
    self.content:ClearAllPoints()
    self.content:SetPoint("TOP", self.viewport, "TOP", 0, offset)
    -- Only clip the rows. Keep the background and scrollbar steady
    -- when a taller quest leaves some unused space at the bottom.
    -- Once the section header scrolls away, tuck the top edge under the
    -- All Objectives rule. Keep the gap below that rule for the text only.
    local inset = offset == 0 and self.backgroundInset
        or (self.Header:GetHeight() - PRIMARY_LINE_ABOVE_BOTTOM - BASE_TOP_PADDING)
    self.NineSlice:ClearAllPoints()
    self.NineSlice:SetPoint("TOPLEFT", self, "TOPLEFT", BACKGROUND_LEFT, -self.topModulePadding - inset)
    self.NineSlice:SetPoint("TOPRIGHT", self, "TOPRIGHT", BACKGROUND_RIGHT, -self.topModulePadding - inset)
    self.NineSlice:SetHeight(math.max(1, (self.lastScrollIndex > 1 and room or visible) - inset))
end

function Container:FitContents(height, hasBlocks)
    local room, stops = self:GetAvailableHeight(), self.scrollStops
    local shown = height > 0 and room > 0 and not self.isCollapsed
    self.viewport:ClearAllPoints()
    self.viewport:SetPoint("TOP", self, "TOP", 0, -self.topModulePadding)
    self.content:SetHeight(math.max(1, height))
    self.viewport:SetShown(shown)
    -- Collapsed sections still need clickable headers, but no backdrop.
    self.NineSlice:SetShown(shown and hasBlocks)
    local last = 1
    if shown then
        while last < #stops - 1 and stops[#stops] - stops[last] > room do last = last + 1 end
    end
    self.lastScrollIndex = last
    self:ShowScrollPage(self.scrollIndex)
    local bar = self.scrollBar
    -- Start below the first section's divider and keep the track stationary
    -- as the header scrolls away. Tiny trackers can still use the wheel.
    local top = self.backgroundInset + BAR_INSET
    local length = room - top - BAR_INSET
    local showBar = last > 1 and length > bar.minThumbExtent
    if showBar then
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", self, "TOPRIGHT", BACKGROUND_RIGHT - 6, -self.topModulePadding - top)
        bar:SetHeight(length)
        -- Leave enough travel to drag even when only one quest overflows.
        bar:SetVisibleExtentPercentage(math.min(1 - 12 / length, room / height))
        bar:SetPanExtentPercentage(1 / (last - 1))
        SyncScrollBar(self)
    end
    bar:SetShown(showBar)
    self.viewport:EnableMouseWheel(last > 1)
    self:EnableMouseWheel(last > 1)
end

function Container:ScrollTo(index)
    if self.lastScrollIndex <= 1 then return end
    index = math.max(1, math.min(index, self.lastScrollIndex))
    if index ~= self.scrollIndex and not T.ItemButtons:ScrollLocked() then
        self:ShowScrollPage(index)
        T.ItemButtons:PlaceNow()
    end
    -- A locked quest item can veto a drag. Keep the thumb on the actual row.
    SyncScrollBar(self)
end

function Container:ScrollByWheel(delta)
    local index = self.scrollIndex + (delta > 0 and -1 or 1)
    if IsShiftKeyDown() then index = delta > 0 and 1 or self.lastScrollIndex end
    self:ScrollTo(index)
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
    self:UpdateTopPadding()
    wipe(self.scrollStops)
    self.scrollStops[1] = 0
    self.keepWithNext = false
    local height, hasBlocks = 0, false
    for _, module in ipairs(self.modules) do
        -- Limit the viewport, never the number of quests a section builds.
        local used = module:Update(math.huge, dirtyUpdate)
        if used > 0 then
            hasBlocks = hasBlocks or module.firstBlock ~= nil
            module:ClearAllPoints()
            if previous then
                module:SetPoint("TOP", previous, "BOTTOM", 0, -self.moduleSpacing)
                height = height + self.moduleSpacing
            else
                module:SetPoint("TOP", self.content, "TOP")
            end
            module:SetPoint("LEFT", self.content, "LEFT", module.leftMargin, 0)
            if self:GetAvailableHeight() > 0 then self:MeasureSection(module, height) end
            height = height + used + module.bottomSpacing
            first = first or module
            previous = module
        end
    end
    -- The background starts at the line under the first section header.
    self.backgroundInset = first and first.headerHeight - LINE_ABOVE_HEADER_BOTTOM or 0
    self:FitContents(previous and height + self.bottomModulePadding or 0, hasBlocks)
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
    T:PositionHeaderButtons(self)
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

-- Use the same screen limit for manual placement and Edit Mode. Leave
-- room for a usable row even if the slider is set below the header height.
function Container:FitHeight(limit)
    local top = self:GetTop()
    local height = limit
    if top then
        local bottom = (UIParent:GetBottom() or 0) * UIParent:GetEffectiveScale() / self:GetEffectiveScale()
        local room = top - bottom - (tonumber(host:Get("bottomMargin")) or 0)
        height = math.min(height or room, room)
    end
    if height then self:SetHeight(math.max(MIN_TRACKER_HEIGHT, height)) end
end

function Container:UpdateHeight()
    local fixed = tonumber(host:Get("height")) or 0
    self:FitHeight(fixed > 0 and fixed / self:GetScale() or nil)
end

function Container:ApplyPosition()
    -- Saved in UIParent units; offsets are in the tracker's own (scaled) units.
    local position = host:Get("position")
    local scale = self:GetScale()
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
local function OnWheel(_, delta) frame:ScrollByWheel(delta) end
frame.viewport:SetScript("OnMouseWheel", OnWheel)
frame:SetScript("OnMouseWheel", OnWheel)

-- While unlocked, the header drags the tracker and a gold outline shows.
local overlay = CreateFrame("Frame", nil, header)
overlay:SetAllPoints()
overlay:Hide()
local outline = overlay:CreateTexture(nil, "OVERLAY")
outline:SetAllPoints()
outline:SetColorTexture(1, 0.82, 0, 0.18)
local hint = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
hint:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
hint:SetText("Drag to move - right-click for settings")
frame.MoveOverlay = overlay
header:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" then T:OpenHeaderMenu(self) end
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
    frame:StartMoving()
end)
header:SetScript("OnDragStop", function()
    if not frame.dragging then return end
    frame.dragging = nil
    frame:StopMovingOrSizing()
    frame.dragFollower:Hide()
    frame:SavePosition() -- also refits the height to the new place
    frame:Update()
    frame:SetClampRectInsets(0, 0, 0, 0)
    T:PositionHeaderButtons(frame)
    T.Main:UpdateMinimap()
    T.ItemButtons:PlaceNow()
end)
local follower = CreateFrame("Frame", nil, frame)
follower:Hide()
follower:SetScript("OnUpdate", function()
    T:PositionHeaderButtons(frame)
    T.ItemButtons:PlaceNow()
end)
frame.dragFollower = follower
header:EnableMouse(true)
header:RegisterForDrag("LeftButton")

frame:SetScript("OnSizeChanged", function(self) self:MarkDirty() end)
frame:SetScript("OnShow", function(self) self:UpdateHeight() end)

T.Frame = frame
