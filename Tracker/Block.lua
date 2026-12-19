-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: blocks and lines
--
-- A block is one entry in a module (a quest, an achievement...): a header
-- line and the objective lines under it, with optional bars, buttons on
-- the right edge, and animations. Layout runs top to bottom: a block's
-- height grows as each line is added, exactly as the game's tracker does.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker
local C = T.COLOR

---------------------------------------------------------------------------
-- Sliding (blocks and modules slide in and out)
---------------------------------------------------------------------------

T.SlidingMixin = {}
local Sliding = T.SlidingMixin

function Sliding:IsSliding() return not not self.slideInfo end

-- slideInfo: duration, travel (positive slides down into view, negative
-- slides up out of it), adjustModule, startDelay, endDelay
function Sliding:Slide(slideInfo)
    if self.slideInfo then return end
    self.slideInfo = slideInfo
    slideInfo.elapsed = -(slideInfo.startDelay or 0)
    if slideInfo.travel > 0 then self:UpdateSlideProgress(0) end
    if self.isModule then self.ContentsFrame:SetClipsChildren(true) else self:SetClipsChildren(true) end
    self:SetScript("OnUpdate", self.OnSlideUpdate)
end

function Sliding:OnSlideUpdate(elapsed)
    local info = self.slideInfo
    info.elapsed = info.elapsed + elapsed
    if info.elapsed <= 0 then return end
    if info.elapsed >= info.duration then
        if not info.endDelay or info.elapsed >= info.duration + info.endDelay then
            self:EndSlide(true)
        end
    else
        self:UpdateSlideProgress(math.min(info.elapsed, info.duration) / info.duration)
    end
end

function Sliding:UpdateSlideProgress(progress)
    local info = self.slideInfo
    local delta
    if info.travel > 0 then delta = info.travel * (1 - progress) else delta = -info.travel * progress end
    if not self.isModule then self:SetHeight(self.height - delta) end
    self:AdjustSlideAnchor(delta)
    if info.adjustModule then
        local module = self.isModule and self or self.parentModule
        module:SetHeightModifier(self, -delta)
    end
end

function Sliding:EndSlide(finished)
    local info = self.slideInfo
    if not info then return end
    self:AdjustSlideAnchor(0)
    if self.isModule then
        self.ContentsFrame:SetClipsChildren(false)
    else
        self:SetHeight(self.height)
        self:SetClipsChildren(false)
    end
    self:SetScript("OnUpdate", nil)
    if info.adjustModule then
        local module = self.isModule and self or self.parentModule
        module:ClearHeightModifier(self)
    end
    self.slideInfo = nil
    self:OnEndSlide(info.travel < 0, finished)
end

function Sliding:AdjustSlideAnchor(offsetY) end
function Sliding:OnEndSlide(slideOut, finished) end

---------------------------------------------------------------------------
-- Lines
---------------------------------------------------------------------------

T.LineMixin = {}
local Line = T.LineMixin

function Line:OnHyperlinkClick(link, text, button)
    SetItemRef(link, text, button)
end

function Line:UpdateModule()
    self.parentBlock.parentModule:MarkDirty()
end

-- Line states used by the animated line.
T.LineState = { Adding = 1, Present = 2, Completing = 3, Completed = 4, Fading = 5, Faded = 6 }
local State = T.LineState

T.AnimLineMixin = T.CreateMixin(Line)
local AnimLine = T.AnimLineMixin

function AnimLine:OnGlowAnimFinished()
    if self.state == State.Completing then
        self.state = State.Completed
        self:UpdateModule()
    elseif self.state == State.Adding then
        self.state = State.Present
    end
end

function AnimLine:OnFadeOutAnimFinished()
    self.state = State.Faded
    local stillFading = false
    self.parentBlock:ForEachUsedLine(function(line)
        if line.state == State.Fading then stillFading = true; return true end
    end)
    if not stillFading then self:UpdateModule() end
end

function AnimLine:SetState(desired)
    if not self.animsInit then
        self.animsInit = true
        self.FadeOutAnim:SetScript("OnFinished", function() self:OnFadeOutAnimFinished() end)
        self.GlowAnim:SetScript("OnFinished", function() self:OnGlowAnimFinished() end)
    end
    if desired == State.Present then
        self.Icon:Hide()
    elseif desired == State.Completed then
        if not self.noIcon then self.Icon:Show() end
    elseif desired == State.Completing then
        if not self.noIcon then
            self.Icon:Show()
            self.CheckAnim:Play()
        end
        self.GlowAnim:Play()
    elseif desired == State.Adding then
        self.GlowAnim:Play()
    elseif desired == State.Fading then
        self.FadeOutAnim:Play()
    else
        self.Icon:Hide()
    end
    self.state = desired
end

function AnimLine:SetNoIcon(noIcon)
    self.noIcon = noIcon
    self.Icon:Hide()
end

function AnimLine:OnFree()
    if self.state then
        self.state, self.noIcon = nil, nil
        self.Glow:SetAlpha(0)
        self.CheckGlow:SetAlpha(0)
        self.GlowAnim:Stop()
        self.CheckAnim:Stop()
        self.FadeOutAnim:Stop()
        self.FadeInAnim:Stop()
    end
    self.Icon:Hide()
end

---------------------------------------------------------------------------
-- Progress and timer bars
---------------------------------------------------------------------------

T.ProgressBarMixin = {}
function T.ProgressBarMixin:SetPercent(percent)
    self.Bar:SetValue(percent)
    self.Bar.Label:SetFormattedText(PERCENTAGE_STRING or "%d%%", percent)
end

T.TimerBarMixin = {}
local Timer = T.TimerBarMixin

function Timer:OnUpdate()
    local remaining = self.duration - (GetTime() - self.startTime)
    self.Bar:SetValue(remaining)
    if remaining < 0 then
        if remaining > -1 then
            remaining = 0 -- hold at zero for a moment
        else
            self.parentLine.parentBlock.parentModule:MarkDirty()
        end
    end
    self.Label:SetText(SecondsToClock and SecondsToClock(remaining) or tostring(math.floor(remaining)))
    self.Label:SetTextColor(self:GetTextColor(remaining))
end

function Timer:GetTextColor(remaining)
    local left = 1 - ((self.duration - remaining) / self.duration)
    if left > 0.66 then
        return 1, 1, 1
    elseif left > 0.33 then
        return 1, 1, (left - 0.33) / 0.33
    else
        return 1, left / 0.33, 0
    end
end

---------------------------------------------------------------------------
-- Blocks
---------------------------------------------------------------------------

T.BlockMixin = T.CreateMixin(Sliding)
local Block = T.BlockMixin

-- Called once, when the frame is made.
function Block:Init()
    self.usedLines = {}
    self.rightEdgeOffset = 0
end

-- Called at the start of every layout.
function Block:Reset()
    self.used = false
    self.nextBlock = nil
    if self.rightEdgeOffset then
        if self.HeaderText then self.HeaderText:SetPoint("RIGHT", 0, 0) end
        self.rightEdgeOffset = 0
        self.rightEdgeFrame = nil
    end
    if not self.fixedHeight then self.height = 0 end
    self.lastRegion = nil
    self.addedRegions = nil
    for _, line in pairs(self.usedLines) do line.used = nil end
end

-- Called when the block stops being shown.
function Block:Free()
    for _, line in pairs(self.usedLines) do self:FreeLine(line) end
    wipe(self.usedLines)
    if self.HeaderText then self.HeaderText:SetText("") end
    if self.slideInfo then self:EndSlide() end
    if self.addedRegions then
        for region, managed in pairs(self.addedRegions) do
            if managed then region.used = nil else region:Hide() end
        end
    end
end

function Block:OnAddedRegion(region, managed)
    if not self.addedRegions then self.addedRegions = {} end
    self.addedRegions[region] = managed
end

function Block:GetLine(key, template)
    template = template or self.parentModule.lineTemplate
    local line = self.usedLines[key]
    if line and line.template ~= template then
        self:FreeLine(line)
        line = nil
    end
    if not line then
        local isNew
        line, isNew = T:Acquire(self, template)
        line:Show()
    end
    self.usedLines[key] = line
    line.objectiveKey = key
    line.parentBlock = self
    line.used = true
    return line
end

function Block:GetExistingLine(key) return self.usedLines[key] end

function Block:FreeUnusedLines()
    for _, line in pairs(self.usedLines) do
        if not line.used then self:FreeLine(line) end
    end
end

function Block:FreeLine(line)
    self.usedLines[line.objectiveKey] = nil
    T:Release(line)
    if line.OnFree then line:OnFree(self) end
end

function Block:ForEachUsedLine(func)
    for key, line in pairs(self.usedLines) do
        if func(line, key) then return end
    end
end

function Block:SetStringText(fontString, text, useFullHeight, colorStyle, useHighlight)
    fontString:SetMaxLines(useFullHeight and 0 or 2)
    fontString:SetHeight(0) -- clears cached measurements
    fontString:SetText(text)
    local height = fontString:GetHeight()
    colorStyle = colorStyle or C.Normal
    if useHighlight and colorStyle.reverse then colorStyle = colorStyle.reverse end
    if fontString.colorStyle ~= colorStyle then
        fontString:SetTextColor(colorStyle.r, colorStyle.g, colorStyle.b)
        fontString.colorStyle = colorStyle
    end
    return height
end

function Block:SetHeader(text)
    self.HeaderText:SetPoint("RIGHT", self.rightEdgeOffset, 0)
    self.height = self:SetStringText(self.HeaderText, text, nil, C.Header, self.isHighlighted)
end

function Block:AddObjective(key, text, template, useFullHeight, dashStyle, colorStyle, adjustForNoText, overrideHeight)
    local line = self:GetLine(key, template)
    line.progressBar = nil
    if line.Dash then
        dashStyle = dashStyle or T.DASH_SHOW
        if line.dashStyle ~= dashStyle then
            if dashStyle == T.DASH_SHOW then
                line.Dash:Show(); line.Dash:SetText(QUEST_DASH or "- ")
            elseif dashStyle == T.DASH_HIDE then
                line.Dash:Hide(); line.Dash:SetText(QUEST_DASH or "- ")
            else
                line.Dash:Hide(); line.Dash:SetText(nil)
            end
            line.dashStyle = dashStyle
        end
    end
    local spacing = self.parentModule.lineSpacing
    local anchor = self.lastRegion or self.HeaderText
    if anchor then
        line:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -spacing)
    else
        line:SetPoint("TOPLEFT", 0, -spacing)
    end
    line:SetPoint("RIGHT", self.rightEdgeOffset, 0)
    local textHeight = self:SetStringText(line.Text, text, useFullHeight, colorStyle, self.isHighlighted)
    local height = overrideHeight or textHeight
    line:SetHeight(height)
    line.layoutTop = self.height + spacing
    self.height = self.height + height + spacing
    self.lastRegion = line
    return line
end

function Block:AddCustomRegion(region, offsetX, offsetY)
    offsetX = offsetX or 0
    offsetY = offsetY or -self.parentModule.lineSpacing
    local anchor = self.lastRegion or self.HeaderText
    if anchor then
        region:SetPoint("TOP", anchor, "BOTTOM", 0, offsetY)
        region:SetPoint("LEFT", offsetX, 0)
    else
        region:SetPoint("TOPLEFT", offsetX, offsetY)
    end
    self.height = self.height + region:GetHeight() - offsetY
    self.lastRegion = region
    region:Show()
    self:OnAddedRegion(region, false)
end

function Block:AddTimerBar(duration, startTime)
    local line = self.lastRegion
    if not line then return end
    local bar = self.parentModule:GetTimerBar(line)
    local spacing = self.parentModule.lineSpacing
    bar:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -spacing)
    bar.Bar:SetMinMaxValues(0, duration)
    bar.duration, bar.startTime, bar.parentLine = duration, startTime, line
    self.height = self.height + bar.height + spacing
    self.lastRegion = bar
    self:OnAddedRegion(bar, true)
    return bar
end

function Block:AddProgressBar(id, lineSpacing)
    local line = self.lastRegion
    if not line then return end
    local bar = self.parentModule:GetProgressBar(line, id)
    lineSpacing = lineSpacing or self.parentModule.lineSpacing
    bar:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -lineSpacing)
    line.progressBar = bar
    bar.parentLine = line
    self.height = self.height + bar.height + lineSpacing
    self.lastRegion = bar
    self:OnAddedRegion(bar, true)
    return bar
end

function Block:OnHeaderClick(button) self.parentModule:OnBlockHeaderClick(self, button) end

function Block:OnHeaderEnter()
    self.isHighlighted = true
    self:UpdateHighlight()
    self.parentModule:OnBlockHeaderEnter(self)
end

function Block:OnHeaderLeave()
    self.isHighlighted = false
    self:UpdateHighlight()
    self.parentModule:OnBlockHeaderLeave(self)
end

local function DifficultyColors(questID)
    if not (C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer and GetDifficultyColor) then return end
    local ok, difficulty = pcall(C_PlayerInfo.GetContentDifficultyQuestForPlayer, questID)
    if not ok or difficulty == nil then return end
    return GetDifficultyColor(difficulty)
end

local function ShowDifficultyColor()
    if CVarCallbackRegistry and CVarCallbackRegistry.GetCVarValueBool then
        return CVarCallbackRegistry:GetCVarValueBool("showQuestDifficultyColor")
    end
    return GetCVarBool and GetCVarBool("showQuestDifficultyColor")
end

function Block:UpdateHighlight()
    if not self.poiQuestID then return end
    local showDifficulty = ShowDifficultyColor()
    local dashColor = C.Normal
    local questColor, questColorHighlight
    if showDifficulty then questColor, questColorHighlight = DifficultyColors(self.poiQuestID) end
    local headerColor = (showDifficulty and questColor) or C.Header
    if self.isHighlighted then
        headerColor = (showDifficulty and questColorHighlight) or C.HeaderHighlight
        dashColor = C.NormalHighlight
    end
    if self.HeaderText then
        self.HeaderText:SetTextColor(headerColor.r, headerColor.g, headerColor.b)
        self.HeaderText.colorStyle = headerColor
    end
    for _, line in pairs(self.usedLines) do
        local style = line.Text.colorStyle and line.Text.colorStyle.reverse
        if style then
            line.Text:SetTextColor(style.r, style.g, style.b)
            line.Text.colorStyle = style
            if line.Dash then line.Dash:SetTextColor(dashColor.r, dashColor.g, dashColor.b) end
        end
    end
end

function Block:AdjustSlideAnchor(offsetY)
    self.HeaderText:SetPoint("TOPLEFT", 0, offsetY)
end

function Block:AdjustRightEdgeOffset(offset)
    self.rightEdgeOffset = self.rightEdgeOffset + offset
end

-- A button on the right edge (quest item, find group). Buttons stack
-- leftwards and push the header and lines in from the right.
function Block:AddRightEdgeFrame(settings, identifier, ...)
    local frame = self.parentModule:GetRightEdgeFrame(settings, identifier)
    if not frame or self.rightEdgeFrame == frame then return end
    local spacing = self.parentModule.rightEdgeFrameSpacing
    if frame.PlaceOnBlock then
        frame:PlaceOnBlock(self, self.rightEdgeFrame, settings, spacing)
    else
        frame:ClearAllPoints()
        if self.rightEdgeFrame then
            frame:SetPoint("RIGHT", self.rightEdgeFrame, "LEFT", -spacing, 0)
        else
            frame:SetPoint("TOPRIGHT", self, settings.offsetX, settings.offsetY)
        end
    end
    if not self.rightEdgeFrame then self:AdjustRightEdgeOffset(settings.offsetX) end
    frame:SetUp(identifier, ...)
    self.rightEdgeFrame = frame
    self:AdjustRightEdgeOffset(-frame:GetWidth() - spacing)
    self:OnAddedRegion(frame, true)
    return frame
end

function Block:HasActiveAnim() return false end

---------------------------------------------------------------------------
-- Animated blocks: fanfare when added, glow on turn-in, fade on removal
---------------------------------------------------------------------------

T.AnimBlockMixin = T.CreateMixin(Block)
local AnimBlock = T.AnimBlockMixin

function AnimBlock:OnLayout()
    if self.parentModule:NeedsFanfare(self.id) then self:TryPlayAnim(self.AddAnim) end
end

function AnimBlock:HasActiveAnim() return not not self.activeAnim end

function AnimBlock:OnAnimFinished()
    if self.activeAnim ~= self.AddAnim then
        if not T.Manager:HasRewardsToastForBlock(self) then
            self.parentModule:RemoveBlockFromCache(self)
            self.parentModule:MarkDirty()
        end
        self:SetAlpha(0)
    end
    self.activeAnim = nil
    if self.pendingAnim then
        local anim = self.pendingAnim
        self.pendingAnim = nil
        self:TryPlayAnim(anim)
    end
end

function AnimBlock:OnAnimStopped()
    if self.activeAnim == self.AddAnim then
        if self.extraAddAnim then self.extraAddAnim:Stop() end
    elseif self.activeAnim == self.TurnInAnim or self.activeAnim == self.RemoveAnim then
        self.parentModule:RemoveBlockFromCache(self)
    end
    self.activeAnim = nil
end

local function Hook(block, anim)
    if not anim.hooked then
        anim.hooked = true
        anim:SetScript("OnFinished", function() block:OnAnimFinished() end)
        anim:SetScript("OnStop", function() block:OnAnimStopped() end)
    end
end

function AnimBlock:PlayAddAnimation()
    self.activeAnim = self.AddAnim
    Hook(self, self.AddAnim)
    self:ForEachUsedLine(function(line) if line.FadeInAnim then line.FadeInAnim:Restart() end end)
    self.AddAnim:Play()
    if self.extraAddAnim then self.extraAddAnim:Play() end
end

function AnimBlock:PlayTurnInAnimation()
    self.activeAnim = self.TurnInAnim
    Hook(self, self.TurnInAnim)
    self.TurnInAnim:Play()
    self.parentModule:AddBlockToCache(self)
end

function AnimBlock:PlayRemoveAnimation()
    self.activeAnim = self.RemoveAnim
    Hook(self, self.RemoveAnim)
    self.RemoveAnim:Play()
    self.parentModule:AddBlockToCache(self)
end

function AnimBlock:Free()
    Block.Free(self)
    if self.activeAnim then self.activeAnim:Stop() end
    self.pendingAnim = nil
    self:SetAlpha(1)
end

function AnimBlock:TryPlayAnim(anim, arg)
    if self.activeAnim == anim then return end
    if anim == self.AddAnim then
        if self.activeAnim then self.activeAnim:Stop() else self:PlayAddAnimation() end
    elseif anim == self.TurnInAnim then
        if self.activeAnim == self.RemoveAnim then
            self.activeAnim:Stop()
            self:PlayTurnInAnimation()
        elseif self.activeAnim then
            self.pendingAnim = anim
            self.parentModule:AddBlockToCache(self)
        else
            self:PlayTurnInAnimation()
        end
    elseif anim == self.RemoveAnim then
        self.RemoveAnim.Alpha:SetStartDelay(arg or 3.5)
        if self.activeAnim == self.TurnInAnim or self.pendingAnim == self.TurnInAnim then
            return -- a turned-in quest is never "removed"
        elseif self.activeAnim then
            self.pendingAnim = anim
            self.parentModule:AddBlockToCache(self)
        else
            self:PlayRemoveAnimation()
        end
    end
end

function AnimBlock:SetExtraAddAnimation(anim) self.extraAddAnim = anim end

---------------------------------------------------------------------------
-- Quest blocks: an animated block with the quest's POI button
---------------------------------------------------------------------------

T.QuestPOIBlockMixin = T.CreateMixin(AnimBlock)
local POIBlock = T.QuestPOIBlockMixin

local poiPool = {}

function POIBlock:OnLayout()
    local module = self.parentModule
    if self.poiQuestID and (module.showWorldQuests or T.Manager:CanShowPOIs(module)) then
        self:AddPOIButton()
    else
        self:CheckAndReleasePOIButton()
    end
    AnimBlock.OnLayout(self)
end

function POIBlock:AddPOIButton()
    local style
    local styles = POIButtonUtil and POIButtonUtil.Style
    if not styles then return end
    if self.poiIsWorldQuest then
        style = styles.WorldQuest
    elseif self.poiIsComplete then
        style = styles.QuestComplete
    else
        style = styles.QuestInProgress
    end
    local button = self:GetPOIButton(style)
    if not button then return end
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT", self.HeaderText, "TOPLEFT", -7, 5)
    if button.SetPingWorldMap then button:SetPingWorldMap(self.poiIsWorldQuest) end
end

function POIBlock:GetPOIButton(style)
    local button = self.poiButton
    if not button then
        button = table.remove(poiPool)
        if not button then
            local ok, made = pcall(T.Create, T, "BazQuestPOIButton", self)
            if not ok then return end
            button = made
        end
        button:SetParent(self)
        button:SetQuestID(self.poiQuestID)
        self.poiButton = button
        self:SetExtraAddAnimation(button.AddAnim)
    end
    button:SetStyle(style)
    button:SetSelected(self.poiIsSuperTracked)
    button:UpdateButtonStyle()
    button:Show()
    return button
end

function POIBlock:SetPOIInfo(questID, isComplete, isSuperTracked, isWorldQuest)
    self.poiQuestID = questID
    self.poiIsComplete = isComplete
    self.poiIsSuperTracked = isSuperTracked
    self.poiIsWorldQuest = isWorldQuest
end

function POIBlock:Free()
    AnimBlock.Free(self)
    self:CheckAndReleasePOIButton()
end

function POIBlock:CheckAndReleasePOIButton()
    if self.poiButton then
        local button = self.poiButton
        button:Hide()
        button:ClearAllPoints()
        poiPool[#poiPool + 1] = button
        self.poiButton = nil
        self:SetExtraAddAnimation(nil)
        self:SetPOIInfo()
    end
end
