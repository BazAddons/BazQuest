-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: the tracker header's menu button
--
-- The button left of the minimize button opens the tracker's menu: the
-- Quest Journal (Forever), the quest switches you'd flip while playing,
-- BazGPS's compass line and arrow when BazGPS is installed, and a way to
-- the rest of the settings.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local function GPS()
    local gps = BazGPS
    if type(gps) == "table" and gps.Get and gps.Set and gps.ApplyCompassSettings then return gps end
end

local function SetGPS(key, value)
    local gps = GPS()
    if not gps then return end
    gps:Set(key, value)
    gps:ApplyCompassSettings()
end

-- BazQuest's own settings, read and changed through their settings
-- entries, so the menu does exactly what the settings window does.
local function Entry(key)
    for _, entry in ipairs(host.settingsSpec and host.settingsSpec.entries or {}) do
        if entry.key == key then return entry end
    end
end

local function Disabled(entry)
    return type(entry.disabled) == "function" and entry.disabled() or false
end

local function Checkbox(root, key, label)
    local entry = Entry(key)
    if not entry then return end
    local item = root:CreateCheckbox(label or entry.label,
        function() return entry.get(entry) and true or false end,
        function() entry.set(entry, not entry.get(entry)) end)
    if entry.disabled then item:SetEnabled(function() return not Disabled(entry) end) end
    return item
end

-- A submenu of choices for a "select" setting, in the settings' own order.
local function Choices(root, key, label)
    local entry = Entry(key)
    if not entry or not entry.values then return end
    local sub = root:CreateButton(label or entry.label)
    for _, value in ipairs(entry.sorting or {}) do
        sub:CreateRadio(entry.values[value],
            function() return entry.get(entry) == value end,
            function() entry.set(entry, value) end)
    end
    if entry.disabled then sub:SetEnabled(function() return not Disabled(entry) end) end
end

local function BuildMenu(_, root)
    if host.Journal then
        root:CreateButton("Quest Journal", function() host.Journal:Toggle() end)
        root:CreateDivider()
    end

    root:CreateTitle("Quests")
    Choices(root, "questFilter")
    Choices(root, "questSort")
    Checkbox(root, "groupByZone")
    Checkbox(root, "collapseOtherZones")
    Checkbox(root, "autoTrackZone")

    root:CreateDivider()
    root:CreateTitle("Quest givers")
    Checkbox(root, "autoAccept")
    Checkbox(root, "autoTurnIn")

    local gps = GPS()
    if gps then
        root:CreateDivider()
        root:CreateTitle("BazGPS")
        root:CreateCheckbox("Compass line",
            function() return gps:Get("compass") and true or false end,
            function() SetGPS("compass", not gps:Get("compass")) end)
        root:CreateCheckbox("Navigation arrow",
            function() return gps:Get("showArrow") ~= false end,
            function() SetGPS("showArrow", gps:Get("showArrow") == false) end)
    end

    root:CreateDivider()
    Checkbox(root, "locked")
    root:CreateButton("BazQuest settings...", function() host:ShowOptions() end)
end

-- The menu opens off the button, toward the middle of the screen, so it
-- never runs off an edge wherever the tracker sits.
local function OpenMenu(button)
    if not (Menu and Menu.GetManager and AnchorUtil and MenuUtil.CreateRootMenuDescription) then
        return MenuUtil.CreateContextMenu(button, BuildMenu)
    end
    local description = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
    Menu.PopulateDescription(BuildMenu, button, description)
    local x, y = button:GetCenter()
    local width, height = UIParent:GetSize()
    local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local right = x and x * scale > width / 2
    local below = not y or y * scale > height / 2
    local point = (below and "TOP" or "BOTTOM") .. (right and "RIGHT" or "LEFT")
    local relative = (below and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT")
    local anchor = AnchorUtil.CreateAnchor(point, button, relative, 0, below and -2 or 2)
    Menu.GetManager():OpenMenu(button, description, anchor)
end

local function Setup()
    local header = T.Frame and T.Frame.Header
    local button = header and header.FilterButton
    if not button or not MenuUtil then return end
    button:Show()
    button:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        T.PlaySound(T.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON"))
        OpenMenu(self)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("BazQuest", 1, 1, 1)
        GameTooltip:AddLine(host.Journal and "Quest Journal and quick settings" or "Quick settings")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- BazGPS may load after BazQuest, so look again once everything is in.
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", Setup)
Setup()
