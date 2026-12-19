-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: right-click the tracker title bar for quick settings.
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

function T:OpenHeaderMenu(header)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    GameTooltip:Hide()
    local x, y = header:GetCenter()
    if not (x and y and Menu and Menu.GetManager and Menu.PopulateDescription
        and MenuVariants and AnchorUtil and MenuUtil.CreateRootMenuDescription) then
        return MenuUtil.CreateContextMenu(header, BuildMenu)
    end

    -- Anchor to the title bar and grow inward, even at a custom tracker scale.
    local scale = header:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local right = x * scale > UIParent:GetWidth() / 2
    local below = y * scale > UIParent:GetHeight() / 2
    local side = right and "RIGHT" or "LEFT"
    local point = (below and "TOP" or "BOTTOM") .. side
    local relative = (below and "BOTTOM" or "TOP") .. side
    local anchor = AnchorUtil.CreateAnchor(point, header, relative, right and -8 or 8, below and -4 or 4)
    local description = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
    Menu.PopulateDescription(BuildMenu, header, description)
    self.PlaySound(self.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON"))
    Menu.GetManager():OpenMenu(header, description, anchor)
end

-- The 36x38 artwork sits in the top left of a 64x64 game texture.
local function BookTexture(button, suffix)
    local texture = button:CreateTexture(nil, "ARTWORK")
    texture:SetTexture("Interface\\AddOns\\BazQuest\\Skin\\Assets\\Journal" .. suffix .. ".tga")
    texture:SetTexCoord(0, 36 / 64, 0, 38 / 64)
    texture:SetAllPoints(button)
    return texture
end

function T:SetupJournalButton()
    local header = self.Frame and self.Frame.Header
    if not header or header.journalButton or not host.Journal or not host.Journal:Available() then return end

    local button = CreateFrame("Button", nil, header)
    header.journalButton = button
    button:SetSize(18, 19)
    button:SetPoint("RIGHT", header.MinimizeButton, "LEFT", -2, 0)
    button:SetNormalTexture(BookTexture(button, ""))
    button:SetPushedTexture(BookTexture(button, "-pressed"))
    button:SetHighlightAtlas("ui-questtrackerbutton-red-highlight", "ADD")
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Quest Journal")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function()
        GameTooltip:Hide()
        host.Journal:Toggle()
    end)
end

host:OnInitialize(function() T:SetupJournalButton() end)
