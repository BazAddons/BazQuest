-- Test-only stand-in for the game client: enough of the widget API and
-- globals for the addon to load, initialize and lay out.
local frames, timers = {}, {}
TestFrames, TestTimers = frames, timers
local now = 0
function GetTime() return now end
function TestAdvance(seconds)
    local step = 1 / 60
    local t = 0
    while t < seconds do
        now = now + step
        t = t + step
        for i = #timers, 1, -1 do
            local timer = timers[i]
            if not timer.canceled and now >= timer.at then
                table.remove(timers, i)
                timer.fn()
            elseif timer.canceled then
                table.remove(timers, i)
            end
        end
        for _, frame in ipairs(frames) do
            local update = frame.scripts.OnUpdate
            if update and frame:IsVisible() then update(frame, step) end
        end
    end
end

local Object = {}
Object.__index = function(self, key)
    local method = rawget(Object, key)
    if method then return method end
    if key == "Background" or key == "Instructions" then return nil end -- Optional texture on journal rows.
    -- Any other widget method (CamelCase): accept and do nothing. Plain
    -- fields stay nil, as on a real frame.
    if type(key) == "string" and key:match("^%u") then return function() end end
end

local function New(kind, parent)
    local obj = setmetatable({ kind = kind, scripts = {}, shown = true, parent = parent, points = {} }, Object)
    return obj
end

function Object:SetScript(name, fn) self.scripts[name] = fn end
function Object:GetScript(name) return self.scripts[name] end
function Object:HookScript(name, fn)
    local old = self.scripts[name]
    self.scripts[name] = function(...) if old then old(...) end fn(...) end
end
function Object:Show() self.shown = true end
function Object:Hide() self.shown = false end
function Object:SetShown(v) self.shown = not not v end
function Object:IsShown() return self.shown end
function Object:IsVisible()
    local f = self
    while f do if not f.shown then return false end f = f.parent end
    return true
end
function Object:SetSize(w, h) self.w, self.h = w, h end
function Object:SetWidth(w) assert(type(w) == "number" and w == w, "bad width") self.w = w end
function Object:SetHeight(h) self.h = h end
function Object:GetWidth() return self.w or 300 end
function Object:GetHeight() return self.h or 50 end
function Object:GetCenter() return 200, 400 end
function Object:GetLeft() return 0 end
function Object:SetPoint(...)
    local a = { ... }
    for i = 2, 5 do
        if type(a[i]) == "number" then assert(a[i] == a[i], "NaN point offset") end
    end
    self.points[#self.points + 1] = a
end
function Object:ClearAllPoints() self.points = {} end
function Object:GetPoint(i) local p = self.points[i or 1]; if p then return p[1], p[2], p[3] or p[1], p[4] or 0, p[5] or 0 end end
function Object:GetNumPoints() return #self.points end
function Object:SetAlpha(a) assert(type(a) == "number" and a == a, "bad alpha") self.alpha = a end
function Object:GetAlpha() return self.alpha or 1 end
function Object:SetScale(s) assert(type(s) == "number" and s > 0, "bad scale " .. tostring(s)) self.scale = s end
function Object:GetScale() return self.scale or 1 end
function Object:GetEffectiveScale() return 1 end
function Object:GetFrameLevel() return 1 end
function Object:GetParent() return self.parent end
function Object:GetName() return self.name end
function Object:GetObjectType() return self.kind end
function Object:SetText(t) self.text = t end
function Object:GetText() return self.text end
function Object:GetStringWidth() return #(self.text or "") * 6 end
function Object:GetStringHeight() return 12 end
function Object:SetFont(file, size, flags)
    assert(type(size) == "number" and size > 0, "bad font size")
    self.font = { file, size, flags }
    return true
end
function Object:GetFont() local f = self.font or { "Fonts\\FRIZQT__.TTF", 12, "" } return f[1], f[2], f[3] end
function Object:GetBackdrop() return nil end
function Object:SetTexture(t) self.texture = t end
function Object:GetTexture() return self.texture end
function Object:IsMouseOver() return false end
function Object:IsPaused() return self.paused end
function Object:IsPlaying() return self.playing end
function Object:Play() self.playing = true; self.paused = false end
function Object:Stop() self.playing = false; self.paused = false end
function Object:Pause() self.paused = true end
function Object:IsOwned(owner) return self.owner == owner end
function Object:SetOwner(owner) self.owner = owner end
function Object:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
function Object:UnregisterEvent(event) if self.events then self.events[event] = nil end end
function Object:CreateTexture() return New("Texture", self) end
function Object:CreateMaskTexture() return New("Texture", self) end
function Object:CreateFontString() return New("FontString", self) end
function Object:CreateMaskTexture() return New("MaskTexture", self) end
function Object:CreateAnimationGroup() return New("AnimationGroup", self) end
function Object:CreateAnimation(kind) local a = New(kind or "Animation", self); a.SetScaleFrom = function() end; return a end
function Object:GetRegions() end
function Object:GetChildren() end

function SquareButton_SetIcon(button, icon) button.icon:SetTexture(icon) end
function CreateFrame(kind, name, parent, template)
    local frame = New(kind or "Frame", parent)
    frame.name = name
    if template == "UIPanelSquareButton" then frame.icon = New("Texture", frame) end
    if template == "MinimalScrollBar" then
        frame.minThumbExtent = 23
        frame.Back, frame.Forward, frame.Track = New("Button", frame), New("Button", frame), New("Frame", frame)
        function frame:GetBackStepper() return self.Back end
        function frame:GetForwardStepper() return self.Forward end
        function frame:GetTrack() return self.Track end
        function frame.Track:SetAllPoints(target) self.allPoints = target end
        function frame:RegisterCallback(event, callback, owner)
            if event == "OnScroll" then self.callback, self.owner = callback, owner end
        end
        function frame:SetVisibleExtentPercentage(value) self.extent = value end
        function frame:GetScrollPercentage() return self.fraction or 0 end
        function frame:SetScrollPercentage(value)
            self.fraction = value
            if self.callback then self.callback(self.owner, value) end
        end
    end
    if name then _G[name] = frame end
    frames[#frames + 1] = frame
    return frame
end
function CreateFont(name) local f = New("Font"); if name then _G[name] = f end return f end
function TestFire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events and frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
end

UIParent = CreateFrame("Frame", "UIParent")
UIParent.w, UIParent.h = 1920, 1080
Minimap = CreateFrame("Frame", "Minimap")
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
StaticPopupDialogs = {}
TestPopups = {}
function StaticPopup_Show(key)
    TestPopups[#TestPopups + 1] = assert(StaticPopupDialogs[key])
end
GameFontNormal, GameFontHighlightSmall = CreateFont("GameFontNormal"), CreateFont("GameFontHighlightSmall")
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

C_Timer = {}
function C_Timer.After(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
function C_Timer.NewTimer(delay, fn)
    local timer = { at = now + delay, fn = fn }
    function timer:Cancel() self.canceled = true end
    timers[#timers + 1] = timer
    return timer
end
function C_Timer.NewTicker(delay, fn) return C_Timer.NewTimer(delay, fn) end

C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and "001" or nil end, IsAddOnLoaded = function() return false end }
function IsLoggedIn() return true end
function GetLocale() return "enUS" end
function InCombatLockdown() return TestCombat end
function UnitAffectingCombat() return TestCombat end
TestMoney = 100000
function GetMoney() return TestMoney end
function IsModifiedClick() return false end
function hooksecurefunc() end
function issecretvalue() return false end
function Ambiguate(name) return (name:gsub("%-.*", "")) end
function GetPlayerInfoByGUID() return "Mage", "MAGE" end
function PlaySound(kit) TestSoundsPlayed = (TestSoundsPlayed or 0) + 1 end
function PlaySoundFile() end
function GetCursorPosition() return 0, 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CopyTable(t) local r = {} for k, v in pairs(t) do r[k] = type(v) == "table" and CopyTable(v) or v end return r end
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end
math.atan2 = math.atan2 or math.atan
SlashCmdList = {}
UISpecialFrames = {}
SOUNDKIT = { UI_EPICLOOT_TOAST = 1, UI_LEGENDARY_LOOT_TOAST = 2, LOOT_WINDOW_COIN_SOUND = 3, RAID_WARNING = 4, READY_CHECK = 5 }
ITEM_QUALITY_COLORS = {}
for q, c in pairs({ [0] = { .6, .6, .6 }, { 1, 1, 1 }, { .1, 1, 0 }, { 0, .4, .9 }, { .6, .2, .9 }, { 1, .5, 0 } }) do
    ITEM_QUALITY_COLORS[q] = { r = c[1], g = c[2], b = c[3] }
end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
C_Texture = { GetAtlasInfo = function(name) return name:find("loottoast") and {} or nil end }

LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
LOOT_ITEM_PUSHED_SELF_MULTIPLE = "You receive item: %sx%d."
LOOT_ITEM_CREATED_SELF = "You create: %s."
LOOT_ITEM = "%s receives loot: %s."
LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
INVTYPE_HEAD = "Head"

local ITEMS = {
    [2589] = { "Linen Cloth", 1, 5, "Trade Goods", "Cloth", "", 132889, 13, 7, 5 },
    [19019] = { "Thunderfury", 5, 80, "Weapon", "One-Handed Swords", "INVTYPE_WEAPON", 135349, 0, 2, 7 },
    [12345] = { "Lionheart Helm", 4, 63, "Armor", "Plate", "INVTYPE_HEAD", 133071, 0, 4, 4 },
    [4865] = { "Ruined Pelt", 0, 1, "Junk", "Junk", "", 134370, 5, 15, 0 },
    [3300] = { "Rabbit's Foot", 0, 1, "Junk", "Junk", "", 133854, 8, 15, 0 },
}
TestUncached = {}
local function ID(link) if type(link) == "number" then return link end return tonumber(tostring(link):match("item:(%d+)")) end
C_Item = {}
function C_Item.GetItemInfo(link)
    local id = ID(link)
    local i = ITEMS[id]
    if not i or TestUncached[id] then return nil end
    return i[1], link, i[2], i[3], 1, i[4], i[5], 20, i[6], i[7], i[8], i[9], i[10]
end
function C_Item.GetItemInfoInstant(link)
    local id = ID(link)
    local i = ITEMS[id] or {}
    return id, i[4], i[5], i[6], i[7] or 134400, i[9], i[10]
end
function C_Item.GetItemCount() return 7 end
function C_Item.GetDetailedItemLevelInfo(link) local i = ITEMS[ID(link)] return i and i[3] end
C_CurrencyInfo = {
    GetCurrencyInfo = function(id) return { name = "Honor", iconFileID = 1, quality = 1, quantity = 500, maxQuantity = 15000 } end,
    GetCurrencyLink = function(id) return "|Hcurrency:" .. id .. "|h[Honor]|h" end,
}

function TestLink(id, name, color)
    return "|cff" .. (color or "ffffff") .. "|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r"
end

-- Blizzard settings panel, enough for the shared library to register pages.
local function Category(name) return { name = name, GetID = function() return name end, SetName = function() end } end
Settings = {
    RegisterCanvasLayoutCategory = function(_, name) return Category(name) end,
    RegisterCanvasLayoutSubcategory = function(_, _, name) return Category(name) end,
    RegisterVerticalLayoutCategory = function(name) return Category(name) end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function() end,
}

-- Loot window.
TestLootSlots, TestLooted, TestClosed = {}, {}, 0
LootFrame = CreateFrame("Frame", "LootFrame")
LootFrame.shown = false
LootFrame:RegisterEvent("LOOT_OPENED")
LootFrame:SetScript("OnEvent", function(self, event) if event == "LOOT_OPENED" then self.openedCount = (self.openedCount or 0) + 1; self:Show() end end)
function GetNumLootItems() return #TestLootSlots end
function LootSlotHasItem(i) return TestLootSlots[i] == true or TestLootSlots[i] == "stuck" end
function LootSlot(i) if TestLootSlots[i] ~= "stuck" then TestLootSlots[i] = false; TestLooted[#TestLooted + 1] = i end end
function CloseLoot() TestClosed = TestClosed + 1 end

-- Soft targeting and nameplates.
TestSoft = nil -- { object = true, cursor = "Interface\\Cursor\\Mine", near = false }
TestCVars = { SoftTargetInteract = "1", SoftTargetInteractArc = "0", SoftTargetIconGameObject = "0", SoftTargetNameplateInteract = "0", SoftTargetInteractRange = "10", SoftTargetNameplateSize = "19", autoLootDefault = "1" }
C_CVar = { GetCVar = function(n) return TestCVars[n] end, SetCVar = function(n, v) TestCVars[n] = tostring(v) end }
function UnitIsGameObject(u) return u == "softinteract" and TestSoft and TestSoft.object or false end
function UnitExists(u) return u == "softinteract" and TestSoft ~= nil end
function UnitIsDead(u) return TestSoft and TestSoft.dead end
function UnitHasLootInteraction(u) return TestSoft and TestSoft.loot end
function UnitIsInInteractRange(u) return TestSoft and TestSoft.near end
function UnitIsUnit(a, b) return a == b end
function SetUnitCursorTexture(tex, unit) if TestSoft and TestSoft.cursor then tex:SetTexture(TestSoft.cursor) return true end return false end
TestPlate = CreateFrame("Frame", "TestPlate")
C_NamePlate = { GetNamePlateForUnit = function(u) return TestSoft and TestPlate or nil end, GetNamePlates = function() return {} end }
function UnitName(u) return TestSoft and TestSoft.name end
TestQuests = {}
C_QuestLog = {
    GetNumQuestLogEntries = function() return #TestQuests end,
    GetInfo = function(i) return { questID = i, isHeader = false } end,
    GetQuestObjectives = function(id) return TestQuests[id] end,
}
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
NineSliceUtil = { ApplyLayoutByName = function(f, name) f.layoutName = name end, ApplyLayout = function(frame, layout) assert(layout.TopLeftCorner) end }

-- Bags: bag -> slot -> info
TestBags = { [0] = {}, [1] = {} }
TestFree = 10
C_Container = {
    GetContainerNumSlots = function(bag) return TestBags[bag] and 16 or 0 end,
    GetContainerItemInfo = function(bag, slot) return TestBags[bag] and TestBags[bag][slot] end,
    GetContainerNumFreeSlots = function(bag) return bag == 0 and TestFree or 0, 0 end,
}
NUM_BAG_SLOTS = 1
TestHooks = {}
function hooksecurefunc(obj, name, fn) if type(obj) == "table" then TestHooks[#TestHooks + 1] = { obj, name, fn } end end
TestBagButtons = {}
for i = 1, 3 do
    local b = CreateFrame("Button")
    b.bag, b.slot = 0, i
    b.GetBagID = function(self) return self.bag end
    b.GetID = function(self) return self.slot end
    b.GetWidth = function() return 37 end
    TestBagButtons[i] = b
end
ContainerFrameCombinedBags = CreateFrame("Frame")
ContainerFrameCombinedBags.IsShown = function() return true end
ContainerFrameCombinedBags.UpdateItems = function() end
ContainerFrameCombinedBags.EnumerateValidItems = function() return ipairs(TestBagButtons) end
TestCorner = nil
Baganator = { API = {
    RegisterCornerWidget = function(label, id, onUpdate, onInit) TestCorner = { onUpdate = onUpdate, onInit = onInit } end,
    RequestItemButtonsRefresh = function() TestBaganatorRefreshes = (TestBaganatorRefreshes or 0) + 1 end,
} }

-- Loot slot details for the pickup filter.
TestSlotInfo = {}
function GetLootSlotType(i) local s = TestSlotInfo[i] return s and s.type or 1 end
function GetLootSlotInfo(i)
    local s = TestSlotInfo[i] or {}
    return 134400, s.name, s.count or 1, nil, s.quality, false, s.quest, nil
end
function GetLootSlotLink(i) local s = TestSlotInfo[i] return s and s.link end

-- Cursor and deleting, for the junk swap.
TestCursor, TestDeleted = nil, {}
function CursorHasItem() return TestCursor ~= nil end
function ClearCursor() TestCursor = nil end
C_Container.PickupContainerItem = function(bag, slot) local i = TestBags[bag][slot] TestCursor = i and { bag, slot, i.hyperlink } end
function GetCursorInfo() if TestCursor then return "item", 0, TestCursor[3] end end
function DeleteCursorItem()
    local c = TestCursor
    TestBags[c[1]][c[2]] = nil
    TestDeleted[#TestDeleted + 1] = c[3]
    TestCursor = nil
    for i, v in ipairs(TestLootSlots) do if v == "stuck" then TestLootSlots[i] = true end end
end
function GetBindingKey() return "CTRL-X" end
