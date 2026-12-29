-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: quests and campaign quests
--
-- The Quests and Campaign sections: every watched quest with its
-- objectives, quest-number button, quest item and find-group buttons,
-- plus the "Quest complete! Click to complete" pop-ups that sit at the
-- top of the section. Campaign quests get their own section above.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker
local C = T.COLOR
local LineState = T.LineState

---------------------------------------------------------------------------
-- Auto quest pop-ups
---------------------------------------------------------------------------

local questItems = {}

local AutoQuest = {}

function AutoQuest:ShouldDisplayAutoQuest(questID)
    return not C_QuestLog.IsQuestBounty(questID) and self:ShouldDisplayQuest(QuestCache:Get(questID))
end

function AutoQuest:AddAutoQuestObjectives()
    if SplashFrame and SplashFrame:IsShown() then return end
    for index = 1, GetNumAutoQuestPopUps() do
        local questID, popUpType = GetAutoQuestPopUp(index)
        if questID and self:ShouldDisplayAutoQuest(questID) then
            local title = C_QuestLog.GetTitleForQuestID(questID)
            if title and title ~= "" then
                local block = self:GetBlock(questID .. popUpType, "BazQuestAutoQuestPopUpBlock")
                if self:LayoutBlock(block) then
                    block:Update(title, questID, popUpType)
                else
                    return
                end
            end
        end
    end
end

-- The game keeps the list of pop-ups; adding one twice does nothing.
function AutoQuest:AddAutoQuestPopUp(questID, popUpType, itemID)
    if AddAutoQuestPopUp(questID, popUpType) then
        questItems[questID] = itemID
        T.PlaySound(T.Sound("UI_AUTO_QUEST_COMPLETE"))
    end
    self:ForceExpand()
end

function AutoQuest:RemoveAutoQuestPopUp(questID)
    RemoveAutoQuestPopUp(questID)
    if GetNumAutoQuestPopUps() == 0 then wipe(questItems) end
    self:MarkDirty()
end

local PopUp = T.CreateMixin(T.BlockMixin)

function PopUp:Init()
    self.usedLines = {}
    self.fixedWidth = true
    self.fixedHeight = true
    self.height = 68
    self.offsetX = -20
end

function PopUp:OnMouseUp(button, upInside)
    if button == "LeftButton" and upInside ~= false and self:IsMouseOver() then
        local questID = self.questID
        if self.popUpType == "OFFER" then ShowQuestOffer(questID) else ShowQuestComplete(questID) end
        self.parentModule:RemoveAutoQuestPopUp(questID)
    end
end

function PopUp:Update(title, questID, popUpType)
    if self.questID == questID then return end
    self.questID, self.popUpType = questID, popUpType
    self:UpdateIcon(questID, popUpType)
    local contents = self.Contents
    if popUpType == "COMPLETE" then
        if C_QuestLog.IsQuestTask(questID) then
            contents.TopText:SetText(QUEST_WATCH_POPUP_CLICK_TO_COMPLETE_TASK)
        else
            contents.TopText:SetText(QUEST_WATCH_POPUP_CLICK_TO_COMPLETE)
        end
        contents.BottomText:Hide()
        contents.TopText:SetPoint("TOP", 0, -15)
        contents.QuestName:SetText(title)
        if contents.QuestName:GetStringWidth() > contents.QuestName:GetWidth() then
            contents.QuestName:SetPoint("TOP", 0, -25)
        else
            contents.QuestName:SetPoint("TOP", 0, -29)
        end
    else
        contents.TopText:SetText(QUEST_WATCH_POPUP_QUEST_DISCOVERED)
        contents.BottomText:Show()
        contents.BottomText:SetText(QUEST_WATCH_POPUP_CLICK_TO_VIEW)
        contents.TopText:SetPoint("TOP", 0, -9)
        contents.QuestName:SetPoint("TOP", 0, -20)
        contents.FlashFrame:Hide()
    end
    contents.QuestName:SetText(title)
    self:Slide({ travel = 68, adjustModule = true, duration = 0.4 })
end

local PARTS = "Interface\\QuestFrame\\AutoQuest-Parts"

function PopUp:UpdateIcon(questID, popUpType)
    local contents = self.Contents
    local isCampaign = C_QuestInfoSystem and C_QuestInfoSystem.GetQuestClassification
        and C_QuestInfoSystem.GetQuestClassification(questID) == Enum.QuestClassification.Campaign
    contents.QuestIconBadgeBorder:SetShown(not isCampaign)
    local isComplete = popUpType == "COMPLETE"
    contents.QuestionMark:SetShown(not isCampaign and isComplete)
    contents.Exclamation:SetShown(not isCampaign and not isComplete)
    if not isComplete then self:UpdateExclamationIcon(questItems[questID]) end
    if isCampaign then
        contents.QuestIconBg:SetTexCoord(0, 1, 0, 1)
        contents.QuestIconBg:SetAtlas("AutoQuest-Badge-Campaign", true)
    else
        contents.QuestIconBg:SetSize(60, 60)
        contents.QuestIconBg:SetTexture(PARTS)
        contents.QuestIconBg:SetTexCoord(0.30273438, 0.41992188, 0.01562500, 0.95312500)
    end
end

function PopUp:UpdateExclamationIcon(itemID)
    local icon, mask = self.Contents.Exclamation, self.Contents.CircleMask
    local texture = itemID and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
    if texture then
        icon:SetTexCoord(0.078125, 0.921875, 0.078125, 0.921875)
        icon:SetSize(35, 35)
        icon:SetTexture(texture)
        mask:Show()
    else
        icon:SetTexture(PARTS)
        icon:SetTexCoord(0.13476563, 0.17187500, 0.01562500, 0.53125000)
        icon:SetSize(19, 33)
        mask:Hide()
    end
end

function PopUp:OnEndSlide()
    self.Contents.Shine.Flash:Play()
    self.Contents.IconShine.Flash:Play()
    self.parentModule:MarkDirty() -- the slide may have pushed something off the bottom
end

function PopUp:AdjustSlideAnchor(offsetY)
    self.Contents:SetPoint("TOPLEFT", 0, offsetY)
end

function PopUp:OnIconFlashFinished()
    if self.popUpType == "COMPLETE" then self.Contents.FlashFrame:Show() end
end

function PopUp:Free()
    T.BlockMixin.Free(self)
    self.questID, self.popUpType = nil, nil
    self.Contents.FlashFrame:Hide()
end

local function Part(parent, layer, sublevel, size, coords)
    return T.Texture(parent, layer, sublevel, { file = PARTS, size = size, coords = coords })
end

T:RegisterTemplate("BazQuestAutoQuestPopUpBlock", { type = "Frame", mixins = { PopUp }, build = function(self)
    self:Hide()
    self:SetSize(236, 68)
    self:EnableMouse(true)
    self:SetScript("OnMouseUp", function(frame, button, upInside) frame:OnMouseUp(button, upInside) end)
    local contents = CreateFrame("Frame", nil, self)
    contents:SetSize(236, 68)
    contents:SetPoint("TOPLEFT")
    self.Contents = contents

    local bg = T.Texture(contents, "BACKGROUND", 0, { color = { 0, 0, 0, 0.5 } })
    bg:SetPoint("TOPLEFT", 36, -4)
    bg:SetPoint("BOTTOMRIGHT", 0, 4)
    contents.Bg = bg

    local tl = Part(contents, "BORDER", 0, { 16, 16 }, { 0.02539063, 0.05664063, 0.01562500, 0.26562500 })
    tl:SetPoint("TOPLEFT", 32, 0)
    local tr = Part(contents, "BORDER", 0, { 16, 16 }, { 0.02539063, 0.05664063, 0.29687500, 0.54687500 })
    tr:SetPoint("TOPRIGHT")
    local bl = Part(contents, "BORDER", 0, { 16, 16 }, { 0.02539063, 0.05664063, 0.57812500, 0.82812500 })
    bl:SetPoint("BOTTOMLEFT", 32, 0)
    local br = Part(contents, "BORDER", 0, { 16, 16 }, { 0.06054688, 0.09179688, 0.01562500, 0.26562500 })
    br:SetPoint("BOTTOMRIGHT")
    local left = T.Texture(contents, "BORDER", 0, { file = "Interface\\QuestFrame\\AutoQuestToastBorder-LeftRight", coords = { 0, 0.5, 0, 1 } })
    left:SetWidth(8)
    left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT")
    left:SetPoint("BOTTOMLEFT", bl, "TOPLEFT")
    local right = T.Texture(contents, "BORDER", 0, { file = "Interface\\QuestFrame\\AutoQuestToastBorder-LeftRight", coords = { 0.5, 1, 0, 1 } })
    right:SetWidth(8)
    right:SetPoint("TOPRIGHT", tr, "BOTTOMRIGHT")
    right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    local top = T.Texture(contents, "BORDER", 0, { file = "Interface\\QuestFrame\\AutoQuestToastBorder-TopBot", coords = { 0, 1, 0, 0.5 } })
    top:SetHeight(8)
    top:SetPoint("TOPLEFT", tl, "TOPRIGHT")
    top:SetPoint("TOPRIGHT", tr, "TOPLEFT")
    local bottom = T.Texture(contents, "BORDER", 0, { file = "Interface\\QuestFrame\\AutoQuestToastBorder-TopBot", coords = { 0, 1, 0.5, 1 } })
    bottom:SetHeight(8)
    bottom:SetPoint("BOTTOMLEFT", bl, "BOTTOMRIGHT")
    bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")

    local iconBg = Part(contents, "ARTWORK", 0, { 60, 60 }, { 0.30273438, 0.41992188, 0.01562500, 0.95312500 })
    iconBg:SetPoint("CENTER", contents, "LEFT", 36, 0)
    contents.QuestIconBg = iconBg
    local exclamation = Part(contents, "ARTWORK", 1, { 19, 33 }, { 0.13476563, 0.17187500, 0.01562500, 0.53125000 })
    exclamation:SetPoint("CENTER", iconBg, "CENTER", 0.5, 0)
    exclamation:Hide()
    contents.Exclamation = exclamation
    local question = Part(contents, "ARTWORK", 1, { 19, 33 }, { 0.17578125, 0.21289063, 0.01562500, 0.53125000 })
    question:SetPoint("CENTER", iconBg, "CENTER", 0.5, 0)
    question:Hide()
    contents.QuestionMark = question
    local mask = contents:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(exclamation)
    exclamation:AddMaskTexture(mask)
    mask:Hide()
    contents.CircleMask = mask
    local badge = T.Texture(contents, "ARTWORK", 2, { atlas = "AutoQuest-badgeborder", useAtlasSize = true })
    badge:SetPoint("TOPLEFT", iconBg, "TOPLEFT", 8, -8)
    contents.QuestIconBadgeBorder = badge

    local name = T.Font(contents, "BORDER", QuestFont_Large, { color = { 1, 1, 1 } })
    name:SetHeight(30)
    name:SetPoint("LEFT", iconBg, "RIGHT", -6, 0)
    name:SetPoint("RIGHT", -12, 0)
    contents.QuestName = name
    local topText = T.Font(contents, "BORDER", GameFontNormalSmall)
    topText:SetPoint("LEFT", iconBg, "RIGHT", -6, 0)
    topText:SetPoint("RIGHT", -12, 0)
    contents.TopText = topText
    local bottomText = T.Font(contents, "BORDER", GameFontDisableSmall)
    bottomText:SetPoint("BOTTOM", 0, 8)
    bottomText:SetPoint("LEFT", iconBg, "RIGHT", -6, 0)
    bottomText:SetPoint("RIGHT", -12, 0)
    contents.BottomText = bottomText

    local shine = T.Texture(contents, "BORDER", 1, { color = { 1, 1, 1, 1 }, blend = "ADD", alpha = 0 })
    shine:SetPoint("TOPLEFT", 35, -3)
    shine:SetPoint("BOTTOMRIGHT", -5, 3)
    contents.Shine = shine
    shine.Flash = T.AnimationGroup(contents, nil, {
        { "Alpha", shine, { duration = 0.25, order = 1, from = 0, to = 0.4 } },
        { "Alpha", shine, { delay = 0.05, duration = 0.25, order = 2, from = 0.4, to = 0 } },
    }, { final = true })
    local iconShine = Part(contents, "OVERLAY", 0, { 42, 42 }, { 0.21679688, 0.29882813, 0.01562500, 0.67187500 })
    iconShine:SetBlendMode("ADD")
    iconShine:SetAlpha(0)
    iconShine:SetPoint("CENTER", iconBg)
    contents.IconShine = iconShine
    iconShine.Flash = T.AnimationGroup(contents, nil, {
        { "Alpha", iconShine, { duration = 0.25, order = 1, from = 0, to = 0.9 } },
        { "Alpha", iconShine, { delay = 0.05, duration = 0.25, order = 2, from = 0.9, to = 0 } },
    }, { final = true })
    iconShine.Flash:SetScript("OnFinished", function() self:OnIconFlashFinished() end)

    -- The red pulse on a quest that is ready to hand in.
    local flashFrame = CreateFrame("Frame", nil, contents)
    flashFrame:SetAllPoints()
    flashFrame:SetFrameLevel(contents:GetFrameLevel())
    flashFrame:Hide()
    local flash = T.Texture(flashFrame, "BORDER", 0, { file = "Interface\\Buttons\\UI-Panel-Button-Highlight", coords = { 0, 0.625, 0, 0.6875 }, blend = "ADD", size = { 180, 28 } })
    flash:SetPoint("TOPLEFT", 52, -6)
    local iconFlash = Part(flashFrame, "OVERLAY", 0, { 42, 42 }, { 0.21679688, 0.29882813, 0.01562500, 0.67187500 })
    iconFlash:SetBlendMode("ADD")
    iconFlash:SetAlpha(0.5)
    iconFlash:SetVertexColor(1, 0, 0)
    iconFlash:SetPoint("CENTER", flashFrame, "LEFT", 36, 0)
    flashFrame:SetScript("OnShow", function(frame) if UIFrameFlash then UIFrameFlash(frame, 0.75, 0.75, -1, nil) end end)
    flashFrame:SetScript("OnHide", function(frame) if UIFrameFlashStop then UIFrameFlashStop(frame) end end)
    contents.FlashFrame = flashFrame
end })

---------------------------------------------------------------------------
-- Quest lines: a sequenced quest fades a finished step out
---------------------------------------------------------------------------

local QuestLine = T.CreateMixin(T.AnimLineMixin)
function QuestLine:OnGlowAnimFinished()
    if self.state == LineState.Completing then
        if IsQuestSequenced(self.parentBlock.id) then
            self:SetState(LineState.Fading)
        else
            self.state = LineState.Completed
            self:UpdateModule()
        end
    else
        T.AnimLineMixin.OnGlowAnimFinished(self)
    end
end
T:RegisterTemplate("BazQuestQuestLine", { base = "BazQuestAnimLine", mixins = { QuestLine } })

---------------------------------------------------------------------------
-- The quest module
---------------------------------------------------------------------------

-- The timer bar and level tags follow the game's own quest tracker for
-- this client (Forever has no timer bar and adds level tags).
local function GameAllowsTimerBar()
    local mixin = QuestObjectiveTrackerMixin
    if mixin and mixin.CanShowTimerBar then
        local ok, allowed = pcall(mixin.CanShowTimerBar, mixin)
        if ok then return allowed end
    end
    return true
end

local Quest = T.Mix({}, AutoQuest, {
    headerText = TRACKER_HEADER_QUESTS,
    events = { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_AUTOCOMPLETE", "SUPER_TRACKING_CHANGED",
        "QUEST_TURNED_IN", "QUEST_POI_UPDATE", "SUPER_TRACKING_PATH_UPDATED", "PLAYER_MONEY" },
    lineTemplate = "BazQuestQuestLine",
    blockTemplate = "BazQuestQuestPOIBlock",
    rightEdgeFrameSpacing = 2,
    questItemButtonSettings = { acquire = function() return T.ItemButtons.Acquire() end, offsetX = 0, offsetY = 0 },
    findGroupButtonSettings = { template = "BazQuestFindGroupButton", offsetX = 5, offsetY = 2 },
})

function Quest:InitModule()
    self:AddTag("quest")
    self:WatchMoney(false)
end

function Quest:OnEvent(event, ...)
    if event == "QUEST_AUTOCOMPLETE" then
        self:AddAutoQuestPopUp((...), "COMPLETE")
        self:MarkDirty()
    elseif event == "QUEST_WATCH_LIST_CHANGED" then
        local questID, added = ...
        if added and not self:GetExistingBlock(questID) then self:SetNeedsFanfare(questID) end
        self:MarkDirty()
    elseif event == "QUEST_TURNED_IN" then
        local block = self:GetExistingBlock(...)
        if block then block:PlayTurnInAnimation() end
    elseif event == "PLAYER_MONEY" then
        if self.watchMoney then self:MarkDirty() end
    else
        self:MarkDirty()
    end
end

function Quest:OnBlockHeaderClick(block, button)
    local questID = block.id
    if ChatFrameUtil and ChatFrameUtil.TryInsertQuestLinkForQuestID and ChatFrameUtil.TryInsertQuestLinkForQuestID(questID) then
        return
    end
    if button ~= "RightButton" then
        if button == "LeftButton" and IsShiftKeyDown() and host.Journal and host.Journal:Available() then
            host.Journal:OpenQuest(questID)
        elseif IsModifiedClick("QUESTWATCHTOGGLE") then
            if QuestUtil.CanRemoveQuestWatch() then C_QuestLog.RemoveQuestWatch(questID) end
        else
            local quest = QuestCache:Get(questID)
            if quest.isAutoComplete and quest:IsComplete() then
                self:RemoveAutoQuestPopUp(questID)
                ShowQuestComplete(questID)
            else
                if button == "LeftButton" and host:Get("useBazUIQuestLog")
                    and BazUI and BazUI.OpenQuestJournal and BazUI:OpenQuestJournal(questID) then
                    return
                end
                QuestMapFrame_OpenToQuestDetails(questID)
            end
        end
        return
    end
    MenuUtil.CreateContextMenu(self:GetContextMenuParent(), function(_, root)
        root:SetTag("MENU_BAZQUEST_QUEST")
        root:CreateTitle(C_QuestLog.GetTitleForQuestID(questID))
        if C_SuperTrack.GetSuperTrackedQuestID() ~= questID then
            root:CreateButton(SUPER_TRACK_QUEST, function() C_SuperTrack.SetSuperTrackedQuestID(questID) end)
        else
            root:CreateButton(STOP_SUPER_TRACK_QUEST, function() C_SuperTrack.SetSuperTrackedQuestID(0) end)
        end
        local detailsText = QuestUtil.IsShowingQuestDetails(questID) and OBJECTIVES_HIDE_VIEW_IN_QUESTLOG or OBJECTIVES_VIEW_IN_QUESTLOG
        root:CreateButton(detailsText, function() QuestUtil.OpenQuestDetails(questID) end)
        root:CreateButton(OBJECTIVES_SHOW_QUEST_MAP, function() QuestMapFrame_OpenToQuestDetails(questID) end)
        if QuestUtil.CanRemoveQuestWatch() then
            root:CreateButton(OBJECTIVES_STOP_TRACKING, function() C_QuestLog.RemoveQuestWatch(questID) end)
        end
        if C_QuestLog.IsPushableQuest(questID) and IsInGroup() then
            root:CreateButton(SHARE_QUEST, function() QuestUtil.ShareQuest(questID) end)
        end
        root:CreateButton(ABANDON_QUEST_ABBREV, function() QuestMapQuestOptions_AbandonQuest(questID) end)
    end)
end

function Quest:OnBlockHeaderEnter(block)
    local grouped = IsInGroup()
    -- BazQuest's fuller tooltip, when on; otherwise the game's party progress.
    local shown = host:Get("questTooltip") and T.QuestExtras and T.QuestExtras:ShowTooltip(block)
    if not shown and grouped then
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOPRIGHT", block, "TOPLEFT", 0, 0)
        GameTooltip:SetOwner(block, "ANCHOR_PRESERVE")
        GameTooltip:SetQuestPartyProgress(block.id)
    end
    if EventRegistry then EventRegistry:TriggerEvent("OnQuestBlockHeader.OnEnter", block, block.id, grouped) end
end

function Quest:OnBlockHeaderLeave() GameTooltip:Hide() end

function Quest:OnFreeBlock(block)
    block.ItemButton = nil
    if T.QuestExtras then T.QuestExtras:ClearBlock(block) end
end

local function CompareWatches(a, b)
    local qa, qb = a.quest, b.quest
    if qa:IsCalling() ~= qb:IsCalling() then return qa:IsCalling() end
    if qa.overridesSortOrder ~= qb.overridesSortOrder then return qa.overridesSortOrder end
    return a.index < b.index
end

-- The game's order, then any order BazQuest's settings ask for (nearest
-- first, for one). gameOrderOnly skips the latter.
function Quest:BuildQuestWatchInfos(gameOrderOnly)
    local infos = {}
    for index = 1, C_QuestLog.GetNumQuestWatches() do
        local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
        if questID then
            local quest = QuestCache:Get(questID)
            if self:ShouldDisplayQuest(quest) then infos[#infos + 1] = { quest = quest, index = index } end
        end
    end
    table.sort(infos, CompareWatches)
    if T.QuestView then infos = T.QuestView:Filter(self, infos) end
    if not gameOrderOnly and T.QuestOrder then
        infos = T.QuestOrder:Apply(self, infos, true)
    end
    return infos
end

function Quest:DoQuestObjectives(block, questCompleted, questSequenced, isExistingBlock, useFullHeight)
    local questID = block.id
    local completing = false
    local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
    for objectiveIndex = 1, GetNumQuestLeaderBoards(logIndex) do
        local text, objectiveType, finished = GetQuestLogLeaderBoard(objectiveIndex, logIndex, true)
        if text then
            local line = block:GetExistingLine(objectiveIndex)
            if questCompleted then
                -- only existing lines that have not faded out yet
                if line and line.state ~= LineState.Faded then
                    line = block:AddObjective(objectiveIndex, text, nil, useFullHeight, T.DASH_HIDE, C.Complete)
                    if not line.state or line.state == LineState.Present then line:SetState(LineState.Completing) end
                end
            elseif finished then
                if line and line.state == LineState.Faded then
                    line = nil -- done and gone
                elseif line then
                    line = block:AddObjective(objectiveIndex, text, nil, useFullHeight, T.DASH_HIDE, C.Complete)
                    if not line.state or line.state == LineState.Present then line:SetState(LineState.Completing) end
                elseif not questSequenced then
                    line = block:AddObjective(objectiveIndex, text, nil, useFullHeight, T.DASH_HIDE, C.Complete)
                    line:SetState(LineState.Completed)
                end
            else
                -- a sequenced quest waits for the last step's tick before showing the next
                if not (not line and questSequenced and completing) then
                    local isNewStep = questSequenced and isExistingBlock and not line
                    line = block:AddObjective(objectiveIndex, text, nil, useFullHeight)
                    if isNewStep then
                        line:SetState(LineState.Adding)
                        T.PlaySound(T.Sound("UI_QUEST_ROLLING_FORWARD_01"))
                    elseif line.state == LineState.Completed then
                        line:SetState(LineState.Present) -- some objectives can be undone
                    end
                    if objectiveType == "progressbar" then
                        block:AddProgressBar(questID):SetPercent(GetQuestProgressBarPercent(questID))
                    end
                end
            end
            if line and line.state == LineState.Completing then completing = true end
        end
    end
    if questCompleted and not completing then
        block:ForEachUsedLine(function(line)
            if line.state == LineState.Completed then line:SetState(LineState.Fading) end
        end)
    end
    return completing
end

local function FocusedQuestID()
    return QuestMapFrame_GetFocusedQuestID and QuestMapFrame_GetFocusedQuestID()
end

function Quest:UpdateSingle(quest)
    local questID = quest:GetID()
    local isComplete = quest:IsComplete()
    local isSuperTracked = questID == C_SuperTrack.GetSuperTrackedQuestID()
    local showWaypoint = isSuperTracked or questID == FocusedQuestID()
    local isSequenced = IsQuestSequenced(questID)
    local logIndex = quest:GetQuestLogIndex()
    local block, isExistingBlock = self:GetBlock(questID)

    local title = quest.title
    local tag = self:GetQuestTagText(questID)
    if tag then title = title .. " " .. tag end
    local chainTag = T.QuestExtras and T.QuestExtras:ChainTag(questID)
    title = SetQuestTitleLevelAndDifficultyColor(questID, title)

    if QuestUtil.CanCreateQuestGroup(questID) then
        block:AddRightEdgeFrame(self.findGroupButtonSettings, questID)
    end
    block.ItemButton = nil
    if QuestUtil.QuestShowsItemByIndex(logIndex, isComplete) then
        -- The log can reorder while the secure button is locked to this quest.
        block.ItemButton = block:AddRightEdgeFrame(self.questItemButtonSettings, questID, logIndex)
    end
    local giveBack = T.QuestExtras and T.QuestExtras:ReserveDistance(block, questID)
    block:SetHeader(title)
    if chainTag then
        -- The game may break a line after the "/", leaving "(1/" on one
        -- line and "3)" on the next. If the tag makes the title wrap
        -- again, it goes onto that new line whole.
        local lines = block.HeaderText:GetNumLines() or 1
        block:SetHeader(title .. " " .. chainTag)
        if (block.HeaderText:GetNumLines() or 1) > lines then
            block:SetHeader(title .. "\n" .. chainTag)
        end
    end
    if giveBack then block:AdjustRightEdgeOffset(giveBack) end

    if quest.requiredMoney > 0 then self:WatchMoney(true) end

    if isComplete then
        -- the "ready" line waits until the last objective's tick has played
        if not self:DoQuestObjectives(block, true, isSequenced, isExistingBlock, true) then
            if quest.isAutoComplete then
                block:AddObjective("QuestComplete", QUEST_WATCH_QUEST_COMPLETE)
                block:AddObjective("ClickComplete", QUEST_WATCH_CLICK_TO_COMPLETE)
            else
                local completionText = GetQuestLogCompletionText(logIndex)
                if completionText then
                    if showWaypoint then
                        local waypoint = C_QuestLog.GetNextWaypointText(questID)
                        if waypoint then
                            block:AddObjective("Waypoint", WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL:format(waypoint), nil, true)
                        end
                    end
                    block:AddObjective("QuestComplete", completionText, nil, true, T.DASH_HIDE)
                else
                    local waypoint = C_QuestLog.GetNextWaypointText(questID)
                    if waypoint then
                        block:AddObjective("Waypoint", waypoint, nil, true)
                    else
                        block:AddObjective("QuestComplete", QUEST_WATCH_QUEST_READY, nil, true, T.DASH_HIDE, C.Complete)
                    end
                end
            end
        end
    elseif C_QuestLog.IsFailed(questID) then
        block:AddObjective("Failed", FAILED, nil, true, T.DASH_HIDE, C.Failed)
    else
        if showWaypoint then
            local waypoint = C_QuestLog.GetNextWaypointText(questID)
            if waypoint then
                block:AddObjective("Waypoint", WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL:format(waypoint), nil, true)
            end
        end
        self:DoQuestObjectives(block, false, isSequenced, isExistingBlock, true)
        if quest.requiredMoney > self.playerMoney then
            block:AddObjective("Money", GetMoneyString(self.playerMoney) .. " / " .. GetMoneyString(quest.requiredMoney), nil, true)
        end
        local total, elapsed = C_QuestLog.GetTimeAllowed(questID)
        if self:CanShowTimerBar() and total and elapsed and elapsed < total then
            block:AddTimerBar(total, GetTime() - elapsed)
        end
    end

    block:SetPOIInfo(questID, isComplete, isSuperTracked)
    return self:LayoutBlock(block)
end

function Quest:CanShowTimerBar()
    if self.timerBarAllowed == nil then self.timerBarAllowed = GameAllowsTimerBar() end
    return self.timerBarAllowed
end

function Quest:GetQuestTagText(questID)
    if QuestUtilsOverrides and QuestUtilsOverrides.GetQuestTagText then
        return QuestUtilsOverrides.GetQuestTagText(questID)
    end
end

function Quest:WatchMoney(watch)
    if self.watchMoney ~= watch then
        self.watchMoney = watch
        self.playerMoney = GetMoney()
    end
end

local function QuestLogCount()
    local entries, count = C_QuestLog.GetNumQuestLogEntries()
    if count then return count end
    -- Some clients only return the row count, which includes zone headers.
    count = 0
    for index = 1, entries do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and not info.isHidden then count = count + 1 end
    end
    return count
end

host:OnSettingChanged(function(key)
    if key == "showQuestLogCount" or key == "*" then
        local module = T.modules and T.modules.quest
        if module then module:MarkDirty() end
    end
end)

function Quest:LayoutContents()
    if self.key == "quest" then
        local title = self.headerText
        if host:Get("showQuestLogCount") then
            title = title .. "   |cffa0a0a0" .. QuestLogCount() .. "/40|r"
        end
        self:SetHeader(title)
    end
    local _, instanceType = IsInInstance()
    if instanceType == "arena" then return end -- no quests in arenas
    self:AddAutoQuestObjectives()
    if self:HasSkippedBlocks() then return end -- the pop-ups filled the room
    self:WatchMoney(false)
    local infos = self:BuildQuestWatchInfos()
    if T.QuestView then
        T.QuestView:Layout(self, infos)
        return
    end
    for _, info in ipairs(infos) do
        if not self:UpdateSingle(info.quest) then return end
    end
end

function Quest:ShouldDisplayQuest(quest)
    if quest.isTask or quest.isBounty or quest:IsDisabledForSession() then return false end
    return quest:GetQuestClassification() ~= Enum.QuestClassification.Campaign
end

T.QuestModuleMixin = Quest
T.Manager:Register(T:CreateModule("quest", Quest))

---------------------------------------------------------------------------
-- Campaign quests: the same, in their own section
---------------------------------------------------------------------------

local Campaign = T.Mix({}, Quest, {
    headerText = TRACKER_HEADER_CAMPAIGN_QUESTS,
    events = { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_PATH_UPDATED", "PLAYER_MONEY" },
    lineTemplate = "BazQuestAnimLine",
})

function Campaign:ShouldDisplayQuest(quest)
    return quest:GetQuestClassification() == Enum.QuestClassification.Campaign and not quest:IsDisabledForSession()
end

T.Manager:Register(T:CreateModule("campaign", Campaign))
