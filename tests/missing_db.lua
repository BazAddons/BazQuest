GetLibQuestieDB = nil
TestCombat = true
TestFire("PLAYER_LOGIN")
assert(#TestPopups == 0, "notice appeared in combat")
TestCombat = false
TestFire("PLAYER_REGEN_ENABLED")
TestAdvance(0.1)
assert(BazQuest.Tracker.Frame:IsShown(), "tracker missing without QuestieDB")
assert(not BazQuest.Journal:Available())
TestFire("PLAYER_ENTERING_WORLD")
TestFire("PLAYER_REGEN_ENABLED")
assert(#TestPopups == 1, "expected one notice per login")
local popup = TestPopups[1]
assert(popup.button1 == "Okay" and popup.button2 == "Never show this again")
assert(popup.hideOnEscape and not popup.OnAccept)
popup.OnCancel(nil, nil, "escape")
assert(not BazQuestDB.hideQuestieDBNotice)
popup.OnCancel(nil, nil, "clicked")
assert(BazQuestDB.hideQuestieDBNotice)
BazQuest:ResetSettings()
assert(BazQuestDB.hideQuestieDBNotice, "reset forgot dismissal")
print("missing QuestieDB notice test passed")
