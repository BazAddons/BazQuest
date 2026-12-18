-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: modules
--
-- A module is one section of the tracker (Quests, Achievements...): a
-- header with its own minimize button and the blocks beneath it. Each
-- layout asks the module to fit as many blocks as the room it is given;
-- what does not fit is skipped, just like the game's tracker.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

T.ModuleState = { Skipped = 1, NoObjectives = 2, NotShown = 3, ShownPartially = 4, ShownFully = 5 }
local State = T.ModuleState

T.ModuleDefaults = {
    isModule = true,
    blockTemplate = "BazQuestBlock",
    lineTemplate = "BazQuestLine",
    progressBarTemplate = "BazQuestProgressBar",
    headerHeight = 25,        -- room the header takes, including space above it
    fromHeaderOffsetY = -10,  -- header to first block
    blockOffsetX = 20,        -- blocks are indented this far
    fromBlockOffsetY = -10,   -- block to block
    lineSpacing = 4,          -- line to line
    bottomSpacing = 0,
    rightEdgeFrameSpacing = 0,
    leftMargin = 0,
    hasDisplayPriority = false,
    mustFit = false,
}

T.ModuleMixin = T.CreateMixin(T.SlidingMixin)
local Module = T.ModuleMixin

-- Builds a module frame from a mixin (the module's own settings and code).
function T:CreateModule(key, ...)
    local module = CreateFrame("Frame", nil, UIParent)
    module:Hide()
    module:SetSize(260, 10)
    T.Mix(module, T.ModuleDefaults, Module, ...)
    module.key = key
    module.state = State.Skipped
    module.contentsHeight, module.availableHeight, module.numCachedBlocks = 0, 0, 0
    module.usedBlocks = {}

    local header = T:Create("BazQuestModuleHeader", module)
    header:SetPoint("TOPLEFT")
    module.Header = header

    local contents = CreateFrame("Frame", nil, module)
    contents:SetPoint("TOP", header, "BOTTOM")
    contents:SetPoint("LEFT")
    contents:SetPoint("RIGHT")
    contents:SetPoint("BOTTOM")
    module.ContentsFrame = contents

    module:SetScript("OnEvent", function(self, ...) self:OnEvent(...) end)
    module:SetScript("OnHide", function(self) self:EndSlide() end)
    if module.headerText then module:SetHeader(module.headerText) end
    T.modules = T.modules or {}
    T.modules[key] = module
    return module
end

function Module:OnEvent() end

function Module:SetContainer(container)
    self.parentContainer = container
    self:SetParent(container)
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT")
    if not self.init then
        self.init = true
        for _, event in ipairs(self.events or {}) do
            pcall(self.RegisterEvent, self, event)
        end
        self:InitModule()
        if host:Get("moduleCollapsed") and host:Get("moduleCollapsed")[self.key] then
            self:SetCollapsed(true, true)
        end
    end
end

function Module:InitModule() end

function Module:MarkDirty()
    if self.parentContainer then
        self.isDirty = true
        self.parentContainer:MarkDirty()
    end
end

function Module:IsDirty() return self.isDirty end
function Module:HasContents() return self.hasContents end
function Module:IsDisplayable() return self.state >= State.ShownPartially end
function Module:IsFullyDisplayable() return self.state == State.ShownFully end
function Module:IsComplete() return self.state == State.NoObjectives or self:IsFullyDisplayable() end
function Module:IsTruncated() return self.state == State.NotShown or self.state == State.ShownPartially end
function Module:GetContentsHeight() return self:IsDisplayable() and self.contentsHeight or 0 end
function Module:SetHeader(text) self.Header.Text:SetText(text) end
function Module:CanUpdate() return true end
function Module:LayoutContents() end
function Module:HasSkippedBlocks() return self.hasSkippedBlocks end

-- Returns the height used and whether anything was cut off.
function Module:Update(availableHeight, dirtyUpdate)
    if not self:CanUpdate() and not self.parentContainer:IsCollapsed() then
        return self:GetContentsHeight(), self:IsTruncated()
    end
    if dirtyUpdate and not self:IsDirty() then
        if self:IsComplete() and self.contentsHeight <= availableHeight and not self:IsCollapsed() then
            return self:GetContentsHeight(), false
        end
    end
    self:BeginLayout()
    if availableHeight > 0 then
        self.availableHeight = availableHeight
        self:LayoutContents()
        self:CheckCachedBlocks()
        if self.hasContents then
            if self.hasSkippedBlocks and not self:IsCollapsed() then
                self.state = State.ShownPartially
            else
                self.state = State.ShownFully
            end
        elseif self.hasTriedBlocks then
            self.state = State.NotShown
        else
            self.state = State.NoObjectives
        end
    end
    self:EndLayout()
    return self:GetContentsHeight(), self:IsTruncated()
end

function Module:BeginLayout()
    self:UpdateCachedOrderList()
    self.wasDisplayedLastLayout = self:IsDisplayable()
    self.isDirty = false
    self.hasTriedBlocks, self.hasSkippedBlocks, self.hasContents = false, false, false
    self.lastBlock, self.firstBlock = nil, nil
    self.contentsHeight = self.headerHeight or 0
    self:MarkBlocksUnused()
    self:MarkUnused(self.usedTimerBars)
    self:MarkUnused(self.usedProgressBars)
    self:MarkUnused(self.usedRightEdgeFrames)
    self.state = State.Skipped
end

function Module:EndLayout()
    self:FreeUnusedBlocks()
    self:FreeUnused(self.usedTimerBars)
    self:FreeUnused(self.usedProgressBars, "OnFree")
    self:FreeUnused(self.usedRightEdgeFrames)
    if self:IsDisplayable() and not self.parentContainer:IsCollapsed() then
        self:UpdateHeight()
        self:Show()
        if not self.wasDisplayedLastLayout then self.Header:PlayAddAnimation() end
    else
        self:Hide()
    end
    self.fanfares = nil
end

function Module:UpdateHeight()
    local modifier = 0
    for _, height in pairs(self.heightModifiers or {}) do modifier = modifier + height end
    self:SetHeight(self.contentsHeight + self.bottomSpacing + modifier)
end

function Module:SetHeightModifier(key, height)
    self.heightModifiers = self.heightModifiers or {}
    self.heightModifiers[key] = height
    self:UpdateHeight()
end

function Module:ClearHeightModifier(key)
    if self.heightModifiers then self.heightModifiers[key] = nil end
    self:UpdateHeight()
end

function Module:AcquireFrame(template)
    local frame, isNew = T:Acquire(self.ContentsFrame, template)
    return frame, isNew
end

function Module:GetBlock(id, template)
    template = template or self.blockTemplate
    self.usedBlocks[template] = self.usedBlocks[template] or {}
    local wasActive = true
    local block = self.usedBlocks[template][id]
    if not block then
        local isNew
        block, isNew = self:AcquireFrame(template)
        block.parentModule = self
        if isNew or not block.usedLines then block:Init() end
        self.usedBlocks[template][id] = block
        block.id = id
        wasActive = false
    end
    block:Reset()
    self:AnchorBlock(block)
    return block, wasActive
end

function Module:EnumerateActiveBlocks(callback)
    for _, blocks in pairs(self.usedBlocks) do
        for _, block in pairs(blocks) do callback(block) end
    end
end

function Module:GetExistingBlock(id, template)
    local blocks = self.usedBlocks[template or self.blockTemplate]
    return blocks and blocks[id]
end

function Module:MarkBlocksUnused()
    for _, blocks in pairs(self.usedBlocks) do
        for _, block in pairs(blocks) do block.used = nil end
    end
end

function Module:FreeUnusedBlocks()
    for _, blocks in pairs(self.usedBlocks) do
        for _, block in pairs(blocks) do
            if not block.used then self:FreeBlock(block) end
        end
    end
end

function Module:FreeBlock(block)
    self:RemoveBlockFromCache(block, true)
    block:Free()
    self.usedBlocks[block.template][block.id] = nil
    T:Release(block)
    self:OnFreeBlock(block)
end

function Module:OnFreeBlock(block) end

function Module:ForceRemoveBlock(block)
    block.used = nil
    self:FreeBlock(block)
    self:MarkDirty()
end

function Module:GetNextBlockAnchoring()
    if self.lastBlock then return self.lastBlock, self.fromBlockOffsetY, "BOTTOM" end
    return self.ContentsFrame, self.fromHeaderOffsetY, "TOP"
end

function Module:LayoutBlock(block)
    if not block.cached then self:CheckCachedBlocks(block) end
    block:SetHeight(block.height)
    if self:AddBlock(block) then
        block.used = true
        block:Show()
        if block.FreeUnusedLines then block:FreeUnusedLines() end
        if block.OnLayout then block:OnLayout() end
        return true
    end
    return false
end

function Module:AddBlock(block)
    self.hasTriedBlocks = true
    local added = self:CanFitBlock(block) and self:InternalAddBlock(block)
    if not added then self.hasSkippedBlocks = true end
    return added
end

function Module:CanFitBlock(block)
    local _, offsetY = self:GetNextBlockAnchoring()
    return (self.contentsHeight + block.height - offsetY) <= self.availableHeight
end

function Module:InternalAddBlock(block)
    self.hasContents = true
    -- A collapsed module shows its header only, once something could show.
    if self:IsCollapsed() then return false end
    block.nextBlock = nil
    local offsetY = self:AnchorBlock(block)
    if self.lastBlock then self.lastBlock.nextBlock = block end
    self.lastBlock = block
    if not self.firstBlock then self.firstBlock = block end
    self.contentsHeight = self.contentsHeight + block.height - offsetY
    return true
end

function Module:AnchorBlock(block)
    block:ClearAllPoints()
    local anchor, offsetY, relativePoint = self:GetNextBlockAnchoring()
    if anchor == block then anchor, offsetY, relativePoint = self.ContentsFrame, self.fromHeaderOffsetY, "TOP" end
    block:SetPoint("TOP", anchor, relativePoint, 0, offsetY)
    block:SetPoint("LEFT", block.offsetX or self.blockOffsetX, 0)
    if not block.fixedWidth then block:SetPoint("RIGHT") end
    return offsetY
end

function Module:GetLastBlock() return self.lastBlock or self.Header end
function Module:OnBlockHeaderClick(block, button) end
function Module:OnBlockHeaderEnter(block) end
function Module:OnBlockHeaderLeave(block) end

function Module:ToggleCollapsed() self:SetCollapsed(not self:IsCollapsed()) end

function Module:SetCollapsed(collapsed, silent)
    self.isCollapsed = collapsed
    self.ContentsFrame:SetShown(not collapsed)
    self.Header:SetCollapsed(collapsed)
    self:EndSlide()
    if not silent and host:IsReady() then
        local saved = host:Get("moduleCollapsed")
        saved = type(saved) == "table" and saved or {}
        saved[self.key] = collapsed or nil
        BazQuestDB.moduleCollapsed = saved
    end
    self:MarkDirty()
end

function Module:IsCollapsed() return self.isCollapsed end

function Module:GetContextMenuParent() return self.parentContainer end

---------------------------------------------------------------------------
-- Timer bars, progress bars and right-edge buttons: pooled per layout
---------------------------------------------------------------------------

function Module:MarkUnused(list)
    for _, frame in pairs(list or {}) do frame.used = nil end
end

function Module:FreeUnused(list, hook)
    for key, frame in pairs(list or {}) do
        if not frame.used then
            list[key] = nil
            if hook and frame[hook] then frame[hook](frame) end
            if frame.ReleaseFromBlock then frame:ReleaseFromBlock() else T:Release(frame) end
        end
    end
end

function Module:GetTimerBar(key)
    self.usedTimerBars = self.usedTimerBars or {}
    local bar = self.usedTimerBars[key]
    if not bar then
        bar = self:AcquireFrame("BazQuestTimerBar")
        self.usedTimerBars[key] = bar
        bar.height = bar.height or bar:GetHeight()
        bar:Show()
    end
    bar.used = true
    return bar
end

function Module:GetProgressBar(key, ...)
    self.usedProgressBars = self.usedProgressBars or {}
    local bar = self.usedProgressBars[key]
    local isNew = not bar
    if not bar then
        bar = self:AcquireFrame(self.progressBarTemplate)
        self.usedProgressBars[key] = bar
        bar.height = bar.height or bar:GetHeight()
        bar:Show()
    end
    bar.used = true
    if bar.OnGet then bar:OnGet(isNew, ...) end
    return bar
end

function Module:GetRightEdgeFrame(settings, identifier)
    self.usedRightEdgeFrames = self.usedRightEdgeFrames or {}
    local key = tostring(settings) .. tostring(identifier)
    local frame = self.usedRightEdgeFrames[key]
    if not frame then
        if settings.acquire then
            frame = settings.acquire(self)
            if not frame then return end -- deferred secure button
        else
            frame = self:AcquireFrame(settings.template)
            frame:Show()
        end
        self.usedRightEdgeFrames[key] = frame
    end
    frame.used = true
    return frame
end

function Module:AdjustSlideAnchor(offsetY)
    if self.firstBlock then
        self.firstBlock:SetPoint("TOP", self.ContentsFrame, "TOP", 0, offsetY + self.fromHeaderOffsetY)
    end
end

function Module:SetNeedsFanfare(key)
    if key then
        self.fanfares = self.fanfares or {}
        self.fanfares[key] = true
    end
end

function Module:NeedsFanfare(key) return self.fanfares and self.fanfares[key] end

function Module:ForceExpand()
    if self:IsCollapsed() then self:ToggleCollapsed() end
    if self.parentContainer then self.parentContainer:ForceExpand() end
    self:MarkDirty()
end

---------------------------------------------------------------------------
-- Cached blocks: kept on screen briefly after their quest is gone, so a
-- turned-in or removed entry can finish its animation in place.
---------------------------------------------------------------------------

function Module:AddBlockToCache(block)
    if not block.cached then
        block.cached = true
        self.numCachedBlocks = self.numCachedBlocks + 1
    end
end

function Module:RemoveBlockFromCache(block, fromFree)
    if block.cached then
        block.cached = false
        self.numCachedBlocks = math.max(0, self.numCachedBlocks - 1)
        if not fromFree then self:MarkDirty() end
    end
end

function Module:UpdateCachedOrderList()
    if self.numCachedBlocks == 0 then self.cachedOrderList = nil; return end
    self.cachedOrderList, self.cacheIndex = {}, 1
    local block = self.firstBlock
    while block do
        self.cachedOrderList[#self.cachedOrderList + 1] = block.cached and block or block.id
        block = block.nextBlock
    end
end

function Module:CheckCachedBlocks(upcoming)
    local list = self.cachedOrderList
    if not list then return end
    local count = #list
    local target = upcoming and upcoming.id
    if target then
        local found = false
        for index = self.cacheIndex, count do
            if list[index] == target then found = true; break end
        end
        if not found then return end
    end
    for index = self.cacheIndex, count do
        local item = list[index]
        if type(item) == "table" then
            if not item.used and not self:LayoutBlock(item) then break end
        elseif item == target then
            self.cacheIndex = index + 1
            return
        end
    end
    self.cacheIndex = count + 1
end

function Module:MatchesTag(tag) return self.tag == tag end
function Module:AddTag(tag) self.tag = tag end
