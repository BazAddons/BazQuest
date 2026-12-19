GetLibQuestieDB = nil
BazQuestDB = { hideQuestieDBNotice = true }
TestFire("PLAYER_LOGIN")
TestAdvance(0.1)
assert(#TestPopups == 0, "dismissed notice returned on login")
assert(BazQuest.Tracker.Frame:IsShown())
print("saved QuestieDB dismissal test passed")
