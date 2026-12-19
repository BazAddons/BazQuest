-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: start-up, and standing in for the game's tracker
--
-- The game's tracker is never changed: it is only moved under a hidden
-- frame, so it keeps running in the background (sorting quests by zone,
-- auto-watching new quests, adding quest pop-ups) without being seen.
-- Edit Mode still moves it: while Edit Mode is open the game's tracker
-- comes back so it can be dragged and sized, and ours follows it after.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker
local Frame = T.Frame

local Main = {}
T.Main = Main

local hiddenParent = CreateFrame("Frame", "BazQuestHiddenParent", UIParent)
hiddenParent:SetAllPoints(UIParent)
hiddenParent:Hide()

local blizzardParent
local inEditMode = false

local function BlizzardTracker() return _G.ObjectiveTrackerFrame end

function Main:IsActive() return host:Get("enabled") end

-- The game puts its tracker back by itself: whenever the whole interface
-- comes back (Alt-Z, a cinematic), its managed frames are parented to the
-- right-hand column again, and the game's tracker would show under ours
-- until a reload. So whenever it is moved while ours stands in, it goes
-- straight back out of sight.
local watching
local function WatchBlizzardTracker(blizzard)
    if watching then return end
    watching = true
    hooksecurefunc(blizzard, "SetParent", function(_, parent)
        if parent ~= hiddenParent and Main:IsActive() and not inEditMode then
            Main:UpdateBlizzardTracker()
        end
    end)
end

-- Hides or brings back the game's tracker. Reparenting is all we do.
function Main:UpdateBlizzardTracker()
    local blizzard = BlizzardTracker()
    if not blizzard then return end
    WatchBlizzardTracker(blizzard)
    T.AfterCombat("blizzardTracker", function()
        local hide = self:IsActive() and not inEditMode
        if hide then
            local parent = blizzard:GetParent()
            if parent ~= hiddenParent then
                blizzardParent = parent
                blizzard:SetParent(hiddenParent)
            end
        elseif blizzard:GetParent() == hiddenParent then
            blizzard:SetParent(blizzardParent or UIParent)
        end
    end)
end

---------------------------------------------------------------------------
-- Following Edit Mode: position, height, background and text size
---------------------------------------------------------------------------

function Main:FollowsEditMode() return host:Get("followEditMode") and BlizzardTracker() ~= nil end

-- Move the whole cluster by the distance to the actual map circle, which
-- sits off-center inside it. Keep Edit Mode's anchors and vertical offsets.
local mapAnchors = {}
local mapWatch = CreateFrame("Frame", nil, Frame)
mapWatch:Hide()
local function ShouldAlignMinimap()
    return Main:IsActive() and host:Get("alignMinimap") and not inEditMode
end

local function AlignMinimap()
    local cluster = MinimapCluster
    if not cluster then return end
    local align = ShouldAlignMinimap()
    -- A tracker snapped to the map in Edit Mode would chase its own offset.
    if align and Main:FollowsEditMode() and cluster.IsFrameAnchoredToMe and cluster:IsFrameAnchoredToMe(Frame) then
        align = false
    end
    local shift = 0
    if align then
        local target = Frame:GetCenter()
        local center = Minimap and Minimap:GetCenter()
        if not (target and center) then return end
        if cluster.MinimapContainer and Minimap:GetParent() ~= cluster.MinimapContainer then return end
        local scale = cluster:GetEffectiveScale()
        shift = (target * Frame:GetEffectiveScale() - center * Minimap:GetEffectiveScale()) / scale
        local left, right = cluster:GetLeft(), cluster:GetRight()
        if left and right then
            local ratio = UIParent:GetEffectiveScale() / scale
            shift = math.max(UIParent:GetLeft() * ratio - left, math.min(shift, UIParent:GetRight() * ratio - right))
        end
        if math.abs(shift) < 0.5 then return end
    end

    -- Use the native setter so this temporary offset doesn't change Edit
    -- Mode's snapping. Restore only offsets we still own after layout swaps.
    local setPoint = cluster.SetPointBase or cluster.SetPoint
    for i = 1, cluster:GetNumPoints() do
        local point, relative, anchor, x, y = cluster:GetPoint(i)
        local saved = mapAnchors[point]
        if saved and (saved.relative ~= relative or saved.anchor ~= anchor or math.abs(x - saved.applied) > 0.01) then
            saved = nil
        end
        if align then
            saved = saved or { relative = relative, anchor = anchor, original = x }
            saved.applied = x + shift
            mapAnchors[point] = saved
            setPoint(cluster, point, relative, anchor, saved.applied, y)
        elseif saved then
            setPoint(cluster, point, relative, anchor, saved.original, y)
        end
    end
    if not align then wipe(mapAnchors) end
end

function Main:UpdateMinimap()
    mapWatch:SetShown(ShouldAlignMinimap())
    if next(mapAnchors) or mapWatch:IsShown() then
        T.AfterCombat("alignMinimap", AlignMinimap)
    end
end

-- Managed frames can move after a layout event. Follow immediately during
-- a drag and check occasionally while the tracker is at rest.
local elapsed = 0
mapWatch:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if not Frame.dragging and elapsed < 0.2 then return end
    elapsed = 0
    if not InCombatLockdown() then AlignMinimap() end
end)

local function EditModeSetting(setting)
    local blizzard = BlizzardTracker()
    if not (blizzard and blizzard.GetSettingValue and Enum.EditModeObjectiveTrackerSetting) then return end
    local ok, value = pcall(blizzard.GetSettingValue, blizzard, Enum.EditModeObjectiveTrackerSetting[setting])
    if ok then return value end
end

function Main:GetOpacity()
    if self:FollowsEditMode() then
        local manager = ObjectiveTrackerManager
        if manager and manager.backgroundAlpha then return manager.backgroundAlpha end
        local value = EditModeSetting("Opacity")
        if value then return value / 100 end
    end
    return (tonumber(host:Get("opacity")) or 0) / 100
end

function Main:GetTextSize()
    if self:FollowsEditMode() then
        local value = EditModeSetting("TextSize")
        if value then return value end
    end
    return tonumber(host:Get("textSize")) or 12
end

-- Where the tracker sits and how tall it is.
-- The tracker reaches to the bottom of the screen and is kept on screen.
-- Placed or scaled while still at its old height, it can stick out past the
-- bottom and get pushed up, then height is measured from there. So it is
-- made short first and sized again once it is in place.
local function Shrink() Frame:SetHeight(32) end

function Main:ApplyPlacement()
    Shrink()
    Frame:ClearAllPoints()
    local blizzard = BlizzardTracker()
    if self:FollowsEditMode() and blizzard and blizzard:GetTop() then
        -- Centered on the game's tracker (the same width), so a scale other
        -- than 100% grows out from the middle.
        Frame:SetPoint("TOP", blizzard, "TOP")
        self.placement = "editmode"
    else
        Frame:ApplyPosition()
        self.placement = "own"
    end
    self:UpdateHeight()
end

function Main:UpdateHeight()
    local blizzard = BlizzardTracker()
    if self.placement == "editmode" and blizzard then
        local inDefault = blizzard.IsInDefaultPosition and blizzard:IsInDefaultPosition()
        if inDefault then
            -- Down to the bottom of the right-hand column, as the game does.
            local column = UIParentRightManagedFrameContainer
            local top, bottom = Frame:GetTop(), column and column:GetBottom()
            if top and bottom then
                local scale = column:GetEffectiveScale() / Frame:GetEffectiveScale()
                Frame:FitHeight(top - bottom * scale)
                return
            end
        end
        local blizzardHeight = (EditModeSetting("Height") or blizzard.editModeHeight or 800) / Frame:GetScale()
        Frame:FitHeight(blizzardHeight)
        return
    end
    Frame:UpdateOwnHeight()
end

-- The container asks us for its height before every layout.
Frame.UpdateOwnHeight = Frame.UpdateHeight
function Frame:UpdateHeight() Main:UpdateHeight() end

function Main:ApplyScale()
    local scale = (tonumber(host:Get("trackerScale")) or 100) / 100
    local old = Frame:GetScale()
    if math.abs(old - scale) < 0.001 then return end
    -- Placed ourselves: keep the top edge and the middle where they are.
    -- The saved position is the top-right corner in UIParent units.
    if host:IsReady() and self.placement == "own" and Frame:GetRight() then
        if type(BazQuestDB.position) ~= "table" then Frame:SavePosition() end
        local position = BazQuestDB.position
        local halfWidth = Frame:GetWidth() / 2
        position.x = position.x - halfWidth * old + halfWidth * scale
    end
    Shrink()
    Frame:SetScale(scale)
    if host:IsReady() then
        self:ApplyPlacement()
        Frame:Update()
        self:UpdateMinimap()
        T.ItemButtons:PlaceNow()
    end
end

-- Room between lines of a quest, and between one quest and the next.
-- The game uses 4 and 10.
function Main:ApplySpacing()
    local line = tonumber(host:Get("lineSpacing")) or 4
    local block = tonumber(host:Get("questSpacing")) or 10
    T.ModuleDefaults.lineSpacing, T.ModuleDefaults.fromBlockOffsetY = line, -block
    for _, module in pairs(T.modules or {}) do
        module.lineSpacing, module.fromBlockOffsetY = line, -block
        if module.MarkDirty then module:MarkDirty() end
    end
end

function Main:ApplyLooks()
    self:ApplySpacing()
    T:SetTextSize(self:GetTextSize())
    Frame:SetBackgroundAlpha(self:GetOpacity())
    Frame:Update()
end

function Main:ApplyLock()
    Frame:SetLocked(host:Get("locked") or self:FollowsEditMode())
end

---------------------------------------------------------------------------
-- On and off
---------------------------------------------------------------------------

function Main:Refresh()
    self:UpdateBlizzardTracker()
    Frame.suspended = not self:IsActive() or inEditMode
    if not Frame.suspended then
        Shrink()
        Frame:SetScale((tonumber(host:Get("trackerScale")) or 100) / 100)
        self:ApplyPlacement()
        self:ApplyLock()
        Frame:Show()
        self:ApplyLooks()
    else
        Frame:Hide()
    end
    self:UpdateMinimap()
    T.ItemButtons:Refresh()
end

local function OnEditMode(entering)
    inEditMode = entering
    Main:Refresh()
end

host:OnInitialize(function()
    Frame.isCollapsed = host:Get("collapsed") and true or false
    Frame.Header:SetCollapsed(Frame.isCollapsed)
    T.Manager:Init()
    Main:Refresh()

    if EventRegistry then
        EventRegistry:RegisterCallback("EditMode.Enter", function() OnEditMode(true) end, Main)
        EventRegistry:RegisterCallback("EditMode.Exit", function() OnEditMode(false) end, Main)
    end
    -- Edit Mode settings arrive (and change) through the game's manager.
    if ObjectiveTrackerManager then
        hooksecurefunc(ObjectiveTrackerManager, "SetOpacity", function()
            if Main:FollowsEditMode() then Main:ApplyLooks() end
        end)
        hooksecurefunc(ObjectiveTrackerManager, "SetTextSize", function()
            if Main:FollowsEditMode() then Main:ApplyLooks() end
        end)
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
pcall(events.RegisterEvent, events, "EDIT_MODE_LAYOUTS_UPDATED")
events:SetScript("OnEvent", function()
    if host:IsReady() then
        -- after the game has placed its own frames for this layout
        C_Timer.After(0, function() Main:Refresh() end)
    end
end)

host:OnSettingChanged(function(key)
    if not host:IsReady() then return end
    if key == "*" or key == "enabled" or key == "followEditMode" or key == "position" or key == "height" then
        Main:Refresh()
    elseif key == "locked" then
        Main:ApplyLock()
    elseif key == "alignMinimap" then
        Main:UpdateMinimap()
    elseif key == "trackerScale" then
        Main:ApplyScale()
    elseif key == "lineSpacing" or key == "questSpacing" then
        Main:ApplySpacing()
    elseif key == "opacity" or key == "textSize" then
        Main:ApplyLooks()
    elseif type(key) == "string" and key:match("^module_") then
        T.Manager:SetModuleShown(key:sub(8), host:Get(key))
    end
end)

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------

-- Unlocking stops following Edit Mode, keeping the tracker where it is.
function host:SetTrackerLocked(locked)
    if not locked and self:Get("followEditMode") then
        Frame:SavePosition()
        self:Set("followEditMode", false)
    end
    self:Set("locked", locked and true or false)
end

host:AddCommand("unlock", "drag the tracker by its header", function() host:SetTrackerLocked(false) end)
host:AddCommand("lock", "stop the tracker moving", function() host:SetTrackerLocked(true) end)
host:AddCommand("reset", "put the tracker back where the game's tracker sits", function()
    BazQuestDB.position = nil
    host:Set("followEditMode", true)
end)
host:AddCommand("blizzard", "switch between BazQuest's tracker and the game's", function()
    host:Set("enabled", not host:Get("enabled"))
    host:Print(host:Get("enabled") and "Using BazQuest's tracker." or "Using the game's tracker.")
end)
