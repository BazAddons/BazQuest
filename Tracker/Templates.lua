-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: frame templates
--
-- Every frame the tracker draws, built here with the same art, sizes,
-- offsets and animation timings as the game's tracker.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker
local Texture, Font, Anim = T.Texture, T.Font, T.AnimationGroup

-- The gap between the lines of a quest title or objective that wraps.
T.WRAP_SPACING = 3

local function Button(parent, size, normal, pushed, highlight)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size[1], size[2])
    button:SetNormalAtlas(normal, true)
    button:SetPushedAtlas(pushed, true)
    button:SetHighlightAtlas(highlight, "ADD")
    return button
end

---------------------------------------------------------------------------
-- The tracker header ("All Objectives") and module headers
---------------------------------------------------------------------------

T.ContainerHeaderMixin = {}
function T.ContainerHeaderMixin:SetCollapsed(collapsed)
    local button = self.MinimizeButton
    if collapsed then
        button:GetNormalTexture():SetAtlas("ui-questtrackerbutton-expand-all", true)
        button:GetPushedTexture():SetAtlas("ui-questtrackerbutton-expand-all-pressed", true)
    else
        button:GetNormalTexture():SetAtlas("ui-questtrackerbutton-collapse-all", true)
        button:GetPushedTexture():SetAtlas("ui-questtrackerbutton-collapse-all-pressed", true)
    end
end

-- The header bars are stretched to the width of the tracker's background,
-- their lines ending just past it on each side. Only the middle stretches;
-- the end caps keep their shape. The art's empty margins differ per bar and
-- per side, so each side's trim was matched by eye in game.
local BAR_OVERHANG = 2   -- how far the lines run past the background
local BACKGROUND_SIDE = 20 -- the background runs this far past the 260-wide tracker
-- Inset the header contents 10 units from the visible background edges.
-- Keep the buttons' individual trim offsets for their transparent margins.
local HEADER_OUTSET = BACKGROUND_SIDE - 10
local BUTTON_EDGE_GAP = 4

local function PlaceHeaderButton(header, x)
    local button = header.MinimizeButton
    if button.headerX == x then return end
    button.headerX = x
    button:ClearAllPoints()
    button:SetPoint("RIGHT", header, "RIGHT", x, 0)
end

-- Only the controls move inward. The book follows the primary button,
-- and section buttons must still scroll vertically with their headers.
function T:PositionHeaderButtons(frame)
    local right = frame:GetRight()
    if not right then return end
    local room = UIParent:GetRight() * UIParent:GetEffectiveScale() / frame:GetEffectiveScale() - right
    local x = math.min(HEADER_OUTSET, room - BUTTON_EDGE_GAP - 1)
    PlaceHeaderButton(frame.Header, x - 1)
    for _, module in ipairs(frame.modules) do
        PlaceHeaderButton(module.Header, x + 1)
    end
end

local function StretchBar(texture, emptyLeft, emptyRight)
    local left = -(BACKGROUND_SIDE + BAR_OVERHANG + emptyLeft)
    local right = BACKGROUND_SIDE + BAR_OVERHANG + emptyRight
    texture:ClearAllPoints()
    texture:SetPoint("LEFT", left, 0)
    texture:SetPoint("RIGHT", right, 0)
    if texture.SetTextureSliceMargins then texture:SetTextureSliceMargins(50, 0, 50, 0) end
end
T.HEADER_BACKGROUND_SIDE = BACKGROUND_SIDE

T:RegisterTemplate("BazQuestContainerHeader", { type = "Frame", mixins = { T.ContainerHeaderMixin }, build = function(self)
    self:SetSize(260, 32)
    self:SetHitRectInsets(-HEADER_OUTSET, -HEADER_OUTSET, 0, 0)
    self.Background = Texture(self, "BACKGROUND", 0, { atlas = "ui-questtracker-primary-objective-header", useAtlasSize = true })
    StretchBar(self.Background, 11, 18)
    self.Text = Font(self, "ARTWORK", T.HeaderFont, { justifyH = "LEFT", maxLines = 1, width = 208 })
    self.Text:SetPoint("LEFT", -HEADER_OUTSET, 0)
    self.MinimizeButton = Button(self, { 18, 19 }, "ui-questtrackerbutton-collapse-all", "ui-questtrackerbutton-collapse-all-pressed", "ui-questtrackerbutton-red-highlight")
    PlaceHeaderButton(self, HEADER_OUTSET - 1)
    self.MinimizeButton:SetScript("OnClick", function()
        T.PlaySound(T.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON"))
        self:GetParent():ToggleCollapsed()
    end)
    self:SetCollapsed(false)
end })

T.ModuleHeaderMixin = {}
function T.ModuleHeaderMixin:PlayAddAnimation() self.AddAnim:Restart() end
function T.ModuleHeaderMixin:SetCollapsed(collapsed)
    local button = self.MinimizeButton
    if collapsed then
        button:GetNormalTexture():SetAtlas("ui-questtrackerbutton-secondary-expand", true)
        button:GetPushedTexture():SetAtlas("ui-questtrackerbutton-secondary-expand-pressed", true)
    else
        button:GetNormalTexture():SetAtlas("ui-questtrackerbutton-secondary-collapse", true)
        button:GetPushedTexture():SetAtlas("ui-questtrackerbutton-secondary-collapse-pressed", true)
    end
end

T:RegisterTemplate("BazQuestModuleHeader", { type = "Frame", mixins = { T.ModuleHeaderMixin }, build = function(self)
    self:SetSize(260, 26)
    self.Background = Texture(self, "BACKGROUND", 0, { atlas = "UI-QuestTracker-Secondary-Objective-Header", useAtlasSize = true })
    StretchBar(self.Background, 14.5, 18)
    self.Text = Font(self, "ARTWORK", T.HeaderFont, { justifyH = "LEFT", maxLines = 1, width = 200 })
    self.Text:SetPoint("LEFT", -HEADER_OUTSET, 0)
    self.Shine = Texture(self, "ARTWORK", 0, { atlas = "UI-QuestTracker-OBJFX-Shine", useAtlasSize = true, alpha = 0, scale = 0.95 })
    self.Shine:SetPoint("CENTER", -150, 1)
    self.Glow = Texture(self, "OVERLAY", 0, { atlas = "UI-QuestTracker-OBJFX-BarGlow", useAtlasSize = true, alpha = 0 })
    self.Glow:SetPoint("CENTER", -120, 1)
    self.MinimizeButton = Button(self, { 16, 16 }, "ui-questtrackerbutton-secondary-collapse", "ui-questtrackerbutton-secondary-collapse-pressed", "ui-questtrackerbutton-yellow-highlight")
    PlaceHeaderButton(self, HEADER_OUTSET + 1)
    self.MinimizeButton:SetScript("OnClick", function()
        T.PlaySound(T.Sound("IG_MAINMENU_OPTION_CHECKBOX_ON"))
        self:GetParent():ToggleCollapsed()
    end)
    Anim(self, "AddAnim", {
        { "Alpha", self.Background, { duration = 0.5, from = 0, to = 1 } },
        { "Alpha", self.MinimizeButton, { duration = 1, from = 0, to = 1 } },
        { "Alpha", self.Glow, { duration = 0.2, from = 0, to = 1 } },
        { "Alpha", self.Glow, { duration = 0.6, delay = 0.2, from = 1, to = 0 } },
        { "Translation", self.Shine, { duration = 0.7, delay = 0.2, smoothing = "IN_OUT", x = 200 } },
        { "Alpha", self.Shine, { duration = 1, delay = 0.2, from = 0, to = 1 } },
        { "Alpha", self.Shine, { duration = 1.2, delay = 0.2, from = 1, to = 0 } },
    }, { final = true })
    self:SetCollapsed(false)
end })

---------------------------------------------------------------------------
-- Blocks
---------------------------------------------------------------------------

T:RegisterTemplate("BazQuestBlock", { type = "Frame", mixins = { T.BlockMixin }, build = function(self)
    self:Hide()
    self.HeaderText = Font(self, "ARTWORK", T.LineFont)
    self.HeaderText:SetSpacing(T.WRAP_SPACING)
    self.HeaderText:SetPoint("TOPLEFT")
    self.HeaderText:SetPoint("RIGHT")
    local header = CreateFrame("Button", nil, self)
    header:SetPoint("TOPLEFT", self.HeaderText)
    header:SetPoint("BOTTOMRIGHT", self.HeaderText)
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:SetScript("OnClick", function(_, button) self:OnHeaderClick(button) end)
    header:SetScript("OnEnter", function() self:OnHeaderEnter() end)
    header:SetScript("OnLeave", function() self:OnHeaderLeave() end)
    self.HeaderButton = header
end })

T:RegisterTemplate("BazQuestAnimBlock", { base = "BazQuestBlock", mixins = { T.AnimBlockMixin }, build = function(self)
    self.HeaderGlow = Texture(self, "OVERLAY", 0, { atlas = "ui-questtracker-objfx-barglow", alpha = 0 })
    self.HeaderGlow:SetWidth(240)
    self.HeaderGlow:SetPoint("TOPLEFT", self.HeaderText, "TOPLEFT", 0, 3)
    self.HeaderGlow:SetPoint("BOTTOMLEFT", self.HeaderText, "BOTTOMLEFT", 0, -4)
    Anim(self, "AddAnim", {
        { "Scale", self.HeaderGlow, { duration = 0.31, delay = 0.15, fromX = 0, fromY = 1, toX = 1, toY = 1, origin = "LEFT" } },
        { "Alpha", self.HeaderGlow, { duration = 0, from = 0, to = 1 } },
        { "Alpha", self.HeaderGlow, { duration = 0.41, delay = 0.33, from = 1, to = 0 } },
        { "Alpha", self.HeaderText, { duration = 0.03, from = 0, to = 1 } },
    }, { final = true })
    Anim(self, "TurnInAnim", {
        { "Alpha", self.HeaderGlow, { duration = 0, from = 0, to = 1 } },
        { "Scale", self.HeaderGlow, { duration = 0.51, fromX = 0, fromY = 1, toX = 1, toY = 1, origin = "LEFT" } },
        { "Alpha", nil, { duration = 0.33, delay = 0.33, from = 1, to = 0 } },
    }, { final = true })
    Anim(self, "RemoveAnim", {
        { "Alpha", nil, { duration = 0.5, delay = 3.5, from = 1, to = 0, key = "Alpha" } },
    })
end })

T:RegisterTemplate("BazQuestQuestPOIBlock", { base = "BazQuestAnimBlock", mixins = { T.QuestPOIBlockMixin } })

-- The quest number / turn-in button, with its pop when a quest is added.
T:RegisterTemplate("BazQuestPOIButton", { type = "Button", inherits = "POIButtonTemplate", build = function(self)
    Anim(self, "AddAnim", {
        { "Scale", nil, { duration = 0.15, fromX = 1, fromY = 1, toX = 1.2, toY = 1.2 } },
        { "Scale", nil, { duration = 0.15, delay = 0.15, fromX = 1.2, fromY = 1.2, toX = 1, toY = 1 } },
        { "Alpha", nil, { duration = 0.15, from = 0, to = 1 } },
    }, { final = true })
end })

---------------------------------------------------------------------------
-- Lines
---------------------------------------------------------------------------

T:RegisterTemplate("BazQuestLine", { type = "Frame", mixins = { T.LineMixin }, build = function(self)
    self.Dash = Font(self, "ARTWORK", T.LineFont, { text = QUEST_DASH or "- " })
    self.Dash:SetPoint("TOPLEFT", 0, 1)
    self.Text = Font(self, "ARTWORK", T.LineFont)
    self.Text:SetSpacing(T.WRAP_SPACING)
    self.Text:SetPoint("TOP")
    self.Text:SetPoint("LEFT", self.Dash, "RIGHT")
    self.Text:SetPoint("RIGHT")
    if self.SetHyperlinksEnabled then self:SetHyperlinksEnabled(true) end
    self:SetScript("OnHyperlinkClick", function(_, ...) self:OnHyperlinkClick(...) end)
end })

T:RegisterTemplate("BazQuestAnimLine", { base = "BazQuestLine", mixins = { T.AnimLineMixin }, build = function(self)
    self:Hide()
    self.Icon = Texture(self, "ARTWORK", 0, { atlas = "ui-questtracker-tracker-check", size = { 16, 16 }, hidden = true })
    self.Icon:SetPoint("TOPLEFT", -10, 2)
    self.CheckGlow = Texture(self, "OVERLAY", 0, { atlas = "ui-questtracker-tracker-check-glow", size = { 16, 16 }, alpha = 0 })
    self.CheckGlow:SetPoint("CENTER", self.Icon)
    self.Glow = Texture(self, "OVERLAY", 0, { atlas = "ui-questtracker-objfx-barglow", alpha = 0 })
    self.Glow:SetWidth(180)
    self.Glow:SetPoint("LEFT", self.Text, "LEFT", -2, 0)
    self.Glow:SetPoint("TOP", 0, 0)
    self.Glow:SetPoint("BOTTOM", 0, -4)
    Anim(self, "CheckAnim", {
        { "Scale", self.Icon, { duration = 0.15, smoothing = "OUT", toX = 1.2, toY = 1.2 } },
        { "Scale", self.Icon, { duration = 0.15, delay = 0.15, smoothing = "OUT", fromX = 1.2, fromY = 1.2 } },
        { "Alpha", self.Icon, { duration = 0.16, from = 0, to = 1 } },
        { "Alpha", self.CheckGlow, { duration = 0.15, from = 0, to = 1 } },
        { "Alpha", self.CheckGlow, { duration = 0.15, delay = 0.15, from = 1, to = 0 } },
        { "Scale", self.CheckGlow, { duration = 0.15, toX = 1.2, toY = 1.2 } },
        { "Scale", self.CheckGlow, { duration = 0.15, delay = 0.15, fromX = 1.2, fromY = 1.2 } },
    }, { final = true })
    Anim(self, "GlowAnim", {
        { "Scale", self.Glow, { duration = 0.66, delay = 0.1, smoothing = "OUT", fromX = 0, fromY = 1, toX = 1, toY = 1, origin = "LEFT" } },
        { "Alpha", self.Glow, { duration = 0.58, delay = 0.33, from = 1, to = 0 } },
    }, { final = true })
    Anim(self, "FadeOutAnim", { { "Alpha", nil, { duration = 0.1, delay = 1, from = 1, to = 0 } } })
    Anim(self, "FadeInAnim", { { "Alpha", nil, { duration = 0.5, from = 0, to = 1, key = "Alpha" } } })
end })

---------------------------------------------------------------------------
-- Bars
---------------------------------------------------------------------------

local BAR_BORDER = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-BarBorder"

local function StatusBar(parent, size, borderHeight)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(size[1], size[2])
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.26, 0.42, 1)
    local left = Texture(bar, "ARTWORK", 0, { file = BAR_BORDER, size = { 9, borderHeight }, coords = { 0.007843, 0.043137, 0.193548, 0.774193 } })
    left:SetPoint("LEFT", -3, 0)
    local right = Texture(bar, "ARTWORK", 0, { file = BAR_BORDER, size = { 9, borderHeight }, coords = { 0.043137, 0.007843, 0.193548, 0.774193 } })
    right:SetPoint("RIGHT", 3, 0)
    local mid = Texture(bar, "ARTWORK", 0, { file = BAR_BORDER, coords = { 0.113726, 0.1490196, 0.193548, 0.774193 } })
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT")
    mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    bar.BorderLeft, bar.BorderRight, bar.BorderMid = left, right, mid
    local back = Texture(bar, "BACKGROUND", -1, { color = { 0.04, 0.07, 0.18, 1 } })
    back:SetAllPoints()
    return bar
end

T:RegisterTemplate("BazQuestProgressBar", { type = "Frame", mixins = { T.ProgressBarMixin }, build = function(self)
    self:Hide()
    self:SetSize(192, 25)
    local bar = StatusBar(self, { 180, 15 }, 22)
    bar:SetPoint("RIGHT", 15, 0)
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(0)
    bar:EnableMouse(true)
    bar.Label = Font(bar, "ARTWORK", GameFontHighlightMedium, { justifyH = "LEFT" })
    bar.Label:SetPoint("CENTER", 0, -1)
    self.Bar = bar
end })

T:RegisterTemplate("BazQuestTimerBar", { type = "Frame", mixins = { T.TimerBarMixin }, build = function(self)
    self:Hide()
    self:SetSize(192, 20)
    self.Label = Font(self, "ARTWORK", GameFontHighlightMedium, { justifyH = "LEFT" })
    self.Label:SetPoint("LEFT")
    local bar = StatusBar(self, { 128, 10 }, 14)
    bar:SetPoint("RIGHT", -4, 0)
    bar:SetMinMaxValues(0, 1)
    self.Bar = bar
    self:SetScript("OnUpdate", function(frame, elapsed) frame:OnUpdate(elapsed) end)
end })

---------------------------------------------------------------------------
-- Find group button (the eye on group quests)
---------------------------------------------------------------------------

T.FindGroupButtonMixin = {}
local FindGroup = T.FindGroupButtonMixin
function FindGroup:SetUp(questID) self.questID = questID end

T:RegisterTemplate("BazQuestFindGroupButton", { type = "Button", mixins = { FindGroup }, build = function(self)
    self:SetSize(30, 30)
    self:SetMotionScriptsWhileDisabled(true)
    self.Icon = Texture(self, "ARTWORK", 5, { atlas = "socialqueuing-icon-eye", size = { 13, 13 } })
    self.Icon:SetPoint("CENTER", -1, 0)
    self:SetNormalTexture("Interface\\Buttons\\UI-SquareButton-Up")
    self:SetPushedTexture("Interface\\Buttons\\UI-SquareButton-Down")
    self:SetDisabledTexture("Interface\\Buttons\\UI-SquareButton-Disabled")
    self:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    self:GetHighlightTexture():SetAlpha(0.5)
    self:SetScript("OnMouseDown", function(button)
        if button:IsEnabled() then button.Icon:SetPoint("CENTER", button, "CENTER", -2, -1) end
    end)
    self:SetScript("OnMouseUp", function(button)
        if button:IsEnabled() then button.Icon:SetPoint("CENTER", button, "CENTER", -1, 0) end
    end)
    self:SetScript("OnEnter", function(button)
        GameTooltip:SetOwner(button)
        GameTooltip:AddLine(TOOLTIP_TRACKER_FIND_GROUP_BUTTON or "Find a group", 1, 1, 1)
        GameTooltip:Show()
    end)
    self:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self:SetScript("OnClick", function(button)
        if LFGListUtil_FindQuestGroup then LFGListUtil_FindQuestGroup(button.questID, true) end
    end)
end })
