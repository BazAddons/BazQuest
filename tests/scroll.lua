local host, T = BazQuest, BazQuest.Tracker
local f = T.Frame
local bar = f.scrollBar
assert(not bar.Back:IsShown() and not bar.Forward:IsShown() and bar.Track.allPoints == bar)
local function wheel(delta, shift)
    TestShift = shift
    f.viewport.scripts.OnMouseWheel(f.viewport, delta)
    TestShift = false
end
local function offset() return select(5, f.content:GetPoint()) end
local function refresh()
    TestFire("QUEST_LOG_UPDATE")
    TestAdvance(0.1)
end
TestFire("PLAYER_LOGIN")
host:Set("followEditMode", false)
host:Set("module_campaign", false)
host:Set("height", 120)
refresh()
local q = T.modules.quest
local a, b, c = q:GetExistingBlock(101), q:GetExistingBlock(103), q:GetExistingBlock(104)
assert(a and b and c and not q:IsTruncated(), "height discarded watched quests")
assert(f.viewport:GetParent() == f and q:GetParent() == f.content)
assert(f.Header:GetParent() == f and bar:IsShown())
assert(#f.scrollStops == 4 and f.lastScrollIndex == 3, "one stop per quest")
assert(bar:GetScrollPercentage() == 0)
assert(bar.extent > 0 and bar.extent < 1)
local function barTop() return -select(5, bar:GetPoint(1)) end
local initialBarTop = barTop()
assert(initialBarTop > f.topModulePadding + q.Header:GetHeight(), "scrollbar overlaps Quests header")
assert(initialBarTop + bar:GetHeight() < f:GetHeight(), "scrollbar extends past the list")

-- The stub has no anchor solver. Model the secure item's screen position.
function b:GetTop() return f.viewport:GetTop() + offset() - self.layoutTop end
T.ItemButtons:PlaceNow()
assert(not b.ItemButton:IsShown(), "offscreen secure button over the world")
assert(offset() == 0 and f.viewport:GetHeight() >= a.layoutTop + a.height)
assert(f.viewport:GetHeight() < b.layoutTop, "partial second quest")
local function backgroundTop() return select(5, f.NineSlice:GetPoint(1)) end
local initialTop = backgroundTop()
local bottom = initialTop - f.NineSlice:GetHeight()
wheel(-1)
assert(barTop() == initialBarTop, "scrollbar jumped while scrolling")
assert(backgroundTop() > -f.Header:GetHeight(), "gap below All Objectives")
assert(backgroundTop() - f.NineSlice:GetHeight() == bottom, "background bottom moved")
assert(offset() > 0 and offset() <= b.layoutTop and b.ItemButton:IsShown())
assert(offset() + f.viewport:GetHeight() < c.layoutTop)
local second = offset()
assert(bar:GetScrollPercentage() == 0.5, "wheel did not move thumb")
bar:SetScrollPercentage(0.6)
assert(offset() == second and bar:GetScrollPercentage() == 0.5, "did not snap to nearest quest")
bar:SetScrollPercentage(0.9)
assert(f.scrollIndex == 3 and not b.ItemButton:IsShown(), "drag did not move quest and item together")
bar.scripts.OnMouseWheel(bar, 1)
assert(bar:GetScrollPercentage() == 0.5 and offset() == second and b.ItemButton:IsShown())
refresh()
assert(offset() == second, "refresh lost scroll position")
TestCombat = true
bar:SetScrollPercentage(1)
assert(offset() == second and bar:GetScrollPercentage() == 0.5, "locked drag moved thumb")
wheel(-1)
assert(offset() == second, "scrolled away from a combat-locked button")
TestCombat = false
wheel(-1)
assert(not b.ItemButton:IsShown() and offset() > second)
assert(offset() <= c.layoutTop and offset() + f.viewport:GetHeight() >= c.layoutTop + c.height)
wheel(1)
assert(offset() == second)
wheel(1, true)
assert(offset() == 0)
assert(backgroundTop() == initialTop, "background did not return to the section header")
wheel(-1, true)
assert(f.scrollIndex == f.lastScrollIndex and bar:GetScrollPercentage() == 1)
f:SetCollapsed(true)
assert(not f.viewport:IsShown() and not bar:IsShown())
assert(not f.NineSlice:IsShown())
f:SetCollapsed(false)
assert(offset() == 0)
q:ToggleCollapsed()
TestAdvance(0.1)
assert(q.Header:IsVisible() and not f.NineSlice:IsShown(), "background under collapsed Quests")
q:ToggleCollapsed()
TestAdvance(0.1)
assert(f.NineSlice:IsVisible(), "missing background after expanding Quests")

-- The native thumb may be taller than the space below the divider.
host:Set("height", 90)
assert(not bar:IsShown() and f.lastScrollIndex > 1)
wheel(-1)
assert(f.scrollIndex == 2, "small tracker lost wheel scrolling")
host:Set("height", 120)
assert(bar:IsShown(), "scrollbar did not return after resizing")

-- Auto height, an oversized fixed height and Edit Mode all cap the list.
f.top = 145
host:Set("height", 0)
assert(f:GetHeight() == 145 and bar:IsShown())
host:Set("height", 1200)
assert(f:GetHeight() == 145)
f.top = 800
host:Set("followEditMode", true)
assert(f:GetHeight() == 700 and not bar:IsShown())
function ObjectiveTrackerFrame:IsInDefaultPosition() return false end
TestEditMode[0] = 120
T.Main:Refresh()
assert(f:GetHeight() == 120 and bar:IsShown())
host:Set("groupByZone", true)
TestEditMode[0] = 160
T.Main:Refresh()
refresh()
assert(q.firstBlock.zoneName and #f.scrollStops == 4, "orphaned zone heading")

-- One quest taller than the window must still expose every objective.
host:Set("groupByZone", false)
TestWatches = { 101 }
for i = 2, 11 do TestQuests[101].objectives[i] = { "Objective " .. i, "monster", false } end
refresh()
a = q:GetExistingBlock(101)
assert(f.lastScrollIndex > 1)
local ends = {}
for _, line in pairs(a.usedLines) do ends[a.layoutTop + line.layoutTop + line:GetHeight()] = true end
for i = 2, #f.scrollStops - 1 do
    assert(ends[f.scrollStops[i]], "cut through an objective")
end
wheel(-1, true)
assert(offset() + f.viewport:GetHeight() >= a.layoutTop + a.height)
TestQuests[101].objectives = { TestQuests[101].objectives[1] }
refresh()
assert(offset() == 0 and not bar:IsShown(), "stale overflow")

-- A single wrapped paragraph with twelve lines of text, 12 units each.
local _, line = next(a.usedLines)
function line.Text:GetNumLines() return 12 end
function line.Text:GetHeight() return 12 * 12 + 11 * T.WRAP_SPACING end
refresh()
local firstEnd = a.layoutTop + line.layoutTop + 12
assert(f.lastScrollIndex > 1)
for i = 2, #f.scrollStops - 1 do
    assert((f.scrollStops[i] - firstEnd) % (12 + T.WRAP_SPACING) == 0, "partial wrapped line")
end
line.Text.GetNumLines, line.Text.GetHeight = nil, nil

-- Two sections share the wheel, including the gap between them.
TestWatches = { 101, 102, 103, 104 }
host:Set("module_campaign", true)
refresh()
local campaign = T.modules.campaign
assert(campaign:GetExistingBlock(102) and #f.scrollStops == 5)
wheel(-1)
assert(offset() == campaign:GetContentsHeight(), "skipped the Quests heading")
wheel(-1, true)
local endOfList = campaign:GetContentsHeight() + f.moduleSpacing + q:GetContentsHeight()
assert(offset() + f.viewport:GetHeight() >= endOfList, "last quest was clipped")
q:SetCollapsed(true)
TestAdvance(0.1)
assert(f.NineSlice:IsVisible(), "expanded campaign lost its background")
campaign:SetCollapsed(true)
TestAdvance(0.1)
assert(q.Header:IsVisible() and campaign.Header:IsVisible() and not f.NineSlice:IsShown(),
    "collapsed sections should only show their headers")
print("tracker scrolling test passed")
