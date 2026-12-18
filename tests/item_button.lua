-- Simulate a real login, quest log events, hover, shift-click and combat.
local T = BazQuest.Tracker
local create = CreateFrame
function CreateFrame(kind, name, parent, template, ...)
    local button = create(kind, name, parent, template, ...)
    if template ~= "SecureActionButtonTemplate" then return button end
    assert(not TestCombat, "created a protected button in combat")
    for _, key in ipairs({ "SetAttribute", "SetParent", "SetPoint", "ClearAllPoints", "SetScale",
                            "SetSize", "SetShown", "Show", "Hide" }) do
        local method = button[key]
        button[key] = function(self, ...)
            assert(not TestCombat, key .. " on a protected button in combat")
            return method(self, ...)
        end
    end
    return button
end

local items = { [103] = { 5000, 2 }, [104] = { 8000, 3 }, [102] = { 9000, 4 } }
local function Link(id) return "|Hitem:" .. id .. "|h[Test]|h" end
local function At(index) return items[C_QuestLog.GetQuestIDForLogIndex(index)] end
function GetQuestLogSpecialItemInfo(index)
    local item = At(index)
    if item then return Link(item[1]), item[1] + 1, item[2] end
end
local cooldown, range, tip, inserted
function GetQuestLogSpecialItemCooldown(index) cooldown = At(index)[1]; return 0, 0, 1 end
function IsQuestLogSpecialItemInRange(index) range = At(index)[1]; return 1 end
function GameTooltip:SetQuestLogSpecialItem(index) tip = GetQuestLogSpecialItemInfo(index) end
function GameTooltip:SetHyperlink(link) tip = link end
function IsModifiedClick(what) return what == "CHATLINK" end
ChatFrameUtil = { GetActiveWindow = function() return true end, InsertLink = function(link) inserted = link end }
local function Fire(event)
    TestFire(event or "QUEST_LOG_UPDATE")
    TestAdvance(0.1)
end
local function Combat(on)
    TestCombat = on
    Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
local function Button(id)
    local module = TestQuests[id].campaign and T.modules.campaign or T.modules.quest
    return module:GetExistingBlock(id).ItemButton
end
local function Check(button, id, count)
    local link = Link(id)
    assert(button:IsVisible() and button:GetAttribute("type") == "item", "no visible item button")
    assert(button.link == link and button:GetAttribute("item") == link,
        "display " .. tostring(button.link) .. " vs action " .. tostring(button:GetAttribute("item")))
    assert(button.icon:GetTexture() == id + 1, "wrong icon")
    assert(button.Count:IsShown() == (count > 1) and (count == 1 or button.Count:GetText() == count), "wrong charges")
    tip, inserted = nil, nil
    button.scripts.OnEnter(button)
    button.scripts.OnClick(button)
    assert(tip == link and inserted == link, "tooltip or shift-click disagrees with the secure action")
end

Fire("PLAYER_LOGIN")
local first = Button(103)
Check(first, 5000, 2)
-- The widget stub doesn't fire OnShow automatically.
first.scripts.OnShow(first)
Combat(true)
items[103] = { 6000, 5 }
Fire()
Check(first, 5000, 2)
assert(T.ItemButtons:IsPending(), "replacement not queued")
cooldown, range = nil, nil
Fire("BAG_UPDATE_COOLDOWN")
Fire("PLAYER_TARGET_CHANGED")
TestAdvance(0.35)
assert(not cooldown and not range, "borrowed the replacement's cooldown or range")

-- Both the slot and item change again, without another log event before regen.
TestLog[3], TestLog[6] = TestLog[6], TestLog[3]
items[103] = { 7000, 6 }
Check(first, 5000, 2)
Combat(false)
assert(first == Button(103) and first.questLogIndex == 3, "did not follow the same quest to its new index")
assert(tip == Link(7000), "open tooltip left on the old item")
Check(first, 7000, 6)
assert(cooldown == 7000 and range == 7000 and not T.ItemButtons:IsPending(), "incomplete reconciliation")

-- A change of charges alone is safe even during combat.
Combat(true)
items[103][2] = 1
TestAdvance(0.5)
Check(first, 7000, 1)
-- Release, then need two buttons, one in each quest module. Neither reuses
-- the still-visible button or creates a protected frame during lockdown.
TestQuests[103].item = false
items[103] = nil
Fire()
assert(not Button(103), "removed item retained by the block")
TestQuests[104].item, TestQuests[102].item = true, true
Fire()
assert(not Button(104) and not Button(102), "new item button attached in combat")
Check(first, 7000, 1)
Combat(false)
Check(Button(104), 8000, 3)
Check(Button(102), 9000, 4)
assert(Button(104) ~= Button(102), "button shared by two quests")
items[104] = { 8100, 2 }
Fire()
Check(Button(104), 8100, 2)

-- Removing a quest with a pending replacement must not revive its item.
local released = Button(104)
Combat(true)
items[104] = { 8200, 1 }
Fire()
C_QuestLog.RemoveQuestWatch(104)
Fire("QUEST_WATCH_LIST_CHANGED")
Check(released, 8100, 2)
Combat(false)
assert(not released:IsShown() and not T.ItemButtons:ActiveButtons()[released], "removed button resurrected")
Check(Button(102), 9000, 4)
-- Incomplete item data must not inherit a cooldown, expose an old action
-- or cause a tracker layout on every frame while awaiting charge data.
local campaign = Button(102)
function campaign.Cooldown:Clear() self.swipe = nil end
function CooldownFrame_Set(widget, _, duration) widget.swipe = duration end
function GetQuestLogSpecialItemCooldown(index)
    if At(index)[1] == 9000 then return 1, 12, 0 end
end
Fire()
assert(campaign.Cooldown.swipe == 12)
items[102] = { 9100, 2 }
Fire()
Check(campaign, 9100, 2)
assert(not campaign.Cooldown.swipe, "replacement inherited the old cooldown")
items[102] = nil
Fire()
assert(not campaign:IsShown() and not campaign:GetAttribute("item"), "empty item retained an action")
items[102] = { 9200, 2 }
Fire()
Check(campaign, 9200, 2)
local reads, old = 0, GetQuestLogSpecialItemInfo
function GetQuestLogSpecialItemInfo(index)
    reads = reads + 1
    return old(index)
end
items[102][2] = nil
TestAdvance(1.5)
assert(reads > 0 and reads < 12, "unbounded refreshes with unknown charges")
print("quest item button test passed")
