-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: the manager
--
-- Puts the modules into the tracker in the game's order, follows the
-- "show quest POIs" setting, and shows the rewards toast that slides out
-- beside a finished bonus objective, world quest or scenario.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local Manager = { order = {} }
T.Manager = Manager

-- Module files call this as they load; the order matches the game's.
T.MODULE_ORDER = {
    "scenario", "widget", "campaign", "quest", "adventure", "achievement",
    "monthly", "initiative", "professions", "bonus", "worldquest",
}

function Manager:Register(module)
    self.order[module.key] = module
end

function Manager:GetContainerForModule(module) return module.parentContainer end

function Manager:UpdateModule(module) if module.parentContainer then module:MarkDirty() end end

function Manager:UpdateAll() T.Frame:Update() end

function Manager:EnumerateActiveBlocksByTag(tag, callback)
    T.Frame:ForEachModule(function(module)
        if module:MatchesTag(tag) then module:EnumerateActiveBlocks(callback) end
    end)
end

function Manager:Init()
    if self.initialized then return end
    self.initialized = true
    for index, key in ipairs(T.MODULE_ORDER) do
        local module = self.order[key]
        if module then
            module.uiOrder = index
            if host:Get("module_" .. key) ~= false then T.Frame:AddModule(module) end
        end
    end
    T.Frame:Update()
end

function Manager:SetModuleShown(key, shown)
    local module = self.order[key]
    if not module then return end
    if shown then T.Frame:AddModule(module) else T.Frame:RemoveModule(module) end
end

---------------------------------------------------------------------------
-- Quest POI buttons follow the game's "show quest POIs" setting
---------------------------------------------------------------------------

function Manager:CanShowPOIs()
    if self.questPOIEnabled == nil then
        self.questPOIEnabled = not GetCVarBool or GetCVarBool("questPOI")
        if CVarCallbackRegistry and CVarCallbackRegistry.RegisterCallback then
            CVarCallbackRegistry:RegisterCallback("questPOI", function(_, value)
                self.questPOIEnabled = value == "1"
                for _, module in pairs(self.order) do module:MarkDirty() end
            end, self)
        end
    end
    return self.questPOIEnabled
end

---------------------------------------------------------------------------
-- Rewards toast
---------------------------------------------------------------------------

local Texture, Font, Anim = T.Texture, T.Font, T.AnimationGroup

local function RewardFrame(toast)
    local frame = CreateFrame("Frame", nil, toast)
    frame:SetSize(32, 32)
    frame.ItemIcon = Texture(frame, "ARTWORK", 0, { file = "Interface\\Icons\\XP_Icon", size = { 32, 32 }, alpha = 0 })
    frame.ItemIcon:SetPoint("TOPLEFT")
    frame.ItemBorder = Texture(frame, "ARTWORK", 0, { atlas = "Objective-ItemBorder", useAtlasSize = true, alpha = 0 })
    frame.ItemBorder:SetPoint("TOPLEFT", frame.ItemIcon, "TOPRIGHT", 2, -1)
    frame.Label = Font(frame, "OVERLAY", GameFontHighlightSmall, { justifyH = "LEFT", alpha = 0 })
    frame.Label:SetSize(76, 36)
    frame.Label:SetPoint("LEFT", frame.ItemIcon, "RIGHT", 6, 0)
    frame.ItemOverlay = Texture(frame, "OVERLAY", 0, { size = { 51, 51 }, alpha = 0 })
    frame.ItemOverlay:SetPoint("CENTER", frame.ItemIcon)
    frame.Count = Font(frame, "OVERLAY", NumberFontNormalSmall, { justifyH = "RIGHT", alpha = 0 })
    frame.Count:SetPoint("BOTTOMRIGHT", frame.ItemIcon, "BOTTOMRIGHT", 5, 2)
    local steps = {}
    for _, key in ipairs({ "ItemIcon", "ItemOverlay", "Label", "Count", "ItemBorder" }) do
        steps[#steps + 1] = { "Alpha", frame[key], { delay = 0.95, duration = 0.3, order = 1, from = 0, to = 1 } }
        steps[#steps + 1] = { "Alpha", frame[key], { delay = 2, duration = 1, order = 2, from = 1, to = 0 } }
    end
    Anim(frame, "Anim", steps)
    return frame
end

local function CreateToast()
    local toast = CreateFrame("Frame", nil, UIParent)
    toast:SetFrameStrata("HIGH")
    toast:SetSize(168, 128)
    toast:Hide()
    toast.RewardsTop = Texture(toast, "ARTWORK", 0, { atlas = "Rewards-Top", useAtlasSize = true, alpha = 0 })
    toast.RewardsTop:SetPoint("TOPRIGHT")
    toast.HeaderTop = Texture(toast, "ARTWORK", 0, { atlas = "OBJFX_LineGlow", useAtlasSize = true, alpha = 0 })
    toast.HeaderTop:SetPoint("CENTER", toast.RewardsTop, "CENTER", 50, 6)
    toast.RewardsBottom = Texture(toast, "ARTWORK", 0, { atlas = "Rewards-Top", useAtlasSize = true, alpha = 0 })
    toast.RewardsBottom:SetPoint("CENTER", toast.RewardsTop)
    toast.RewardsShadow = Texture(toast, "BORDER", 0, { atlas = "Rewards-Shadow", useAtlasSize = true, alpha = 0 })
    toast.RewardsShadow:SetPoint("TOP", toast.RewardsBottom, "BOTTOM", 0, 10)
    toast.Header = Font(toast, "OVERLAY", QuestFont_Outline_Huge, { alpha = 0, text = REWARDS or "Rewards" })
    toast.Header:SetPoint("TOP", 0, 2)
    toast.HeaderGlow = Texture(toast, "OVERLAY", 0, { atlas = "OBJFX_LineGlow", useAtlasSize = true, alpha = 0, blend = "ADD" })
    toast.HeaderGlow:SetPoint("CENTER", toast.HeaderTop, "CENTER", -25, 0)
    Anim(toast, "Anim", {
        { "Scale", toast.RewardsTop, { duration = 0.25, fromX = 0.25, fromY = 1, toX = 1, toY = 1, origin = "RIGHT" } },
        { "Alpha", toast.RewardsTop, { duration = 0.25, from = 0, to = 1 } },
        { "Alpha", toast.RewardsTop, { delay = 2, duration = 1, order = 2, from = 1, to = 0 } },
        { "Alpha", toast.Header, { duration = 0.25, from = 0, to = 1 } },
        { "Alpha", toast.Header, { delay = 2, duration = 1, order = 2, from = 1, to = 0 } },
        { "Scale", toast.HeaderTop, { duration = 0.25, fromX = 0.25, fromY = 1.2, toX = 1.2, toY = 1.2 } },
        { "Alpha", toast.HeaderTop, { duration = 0.25, from = 0, to = 1 } },
        { "Translation", toast.HeaderTop, { duration = 0.25, x = -30 } },
        { "Alpha", toast.HeaderTop, { delay = 2, duration = 1, order = 2, from = 1, to = 0 } },
        { "Scale", toast.HeaderGlow, { delay = 0.05, duration = 0.5, fromX = 1, fromY = 1.2, toX = 1.2, toY = 1.2 } },
        { "Alpha", toast.HeaderGlow, { delay = 0.05, duration = 0.25, from = 0, to = 1 } },
        { "Alpha", toast.HeaderGlow, { delay = 0.3, duration = 0.5, from = 1, to = 0 } },
        { "Translation", toast.HeaderGlow, { delay = 0.05, duration = 0.5, x = -70 } },
        { "Alpha", toast.RewardsBottom, { delay = 0.5, duration = 0.25, from = 0, to = 1 } },
        { "Translation", toast.RewardsBottom, { delay = 0.5, duration = 0.35, y = -83, key = "RewardsBottomAnim" } },
        { "Alpha", toast.RewardsBottom, { delay = 2, duration = 1, order = 2, from = 1, to = 0 } },
        { "Scale", toast.RewardsShadow, { delay = 0.5, duration = 0.35, fromX = 0.8, fromY = 0.2, toX = 0.8, toY = 3, origin = "TOP", key = "RewardsShadowAnim" } },
        { "Alpha", toast.RewardsShadow, { delay = 0.5, duration = 0.35, from = 0, to = 1 } },
        { "Alpha", toast.RewardsShadow, { delay = 2, duration = 1, order = 2, from = 1, to = 0 } },
    }, { final = true })
    toast.frames = {}
    toast.Anim:SetScript("OnFinished", function()
        if toast.callback then
            local callback = toast.callback
            toast.callback = nil
            callback()
        end
        Manager:HideRewardsToast(toast)
    end)
    return toast
end

local toastPool, activeToasts = {}, {}

-- rewards: { { count, font, label, texture, overlay }, ... }
function Manager:ShowRewardsToast(rewards, module, block, headerText, callback)
    if not rewards or #rewards == 0 then return end
    local toast = table.remove(toastPool) or CreateToast()
    activeToasts[toast] = true
    toast.block = block
    toast.callback = callback
    local count = 0
    for _ in pairs(activeToasts) do count = count + 1 end
    toast:SetFrameLevel(1000 + count * 10)
    toast.Header:SetText(headerText or REWARDS or "Rewards")
    for _, frame in ipairs(toast.frames) do frame:Hide() end
    local last
    for index, reward in ipairs(rewards) do
        local frame = toast.frames[index] or RewardFrame(toast)
        toast.frames[index] = frame
        frame:ClearAllPoints()
        if last then
            frame:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -4)
        else
            frame:SetPoint("TOPLEFT", toast.RewardsTop, "BOTTOMLEFT", 25, 0)
        end
        if reward.count and reward.count > 1 then
            frame.Count:SetText(reward.count); frame.Count:Show()
        else
            frame.Count:Hide()
        end
        if reward.font then frame.Label:SetFontObject(reward.font) end
        frame.Label:SetText(reward.label)
        frame.ItemIcon:SetTexture(reward.texture)
        if reward.overlay then
            frame.ItemOverlay:SetTexture(reward.overlay); frame.ItemOverlay:Show()
        else
            frame.ItemOverlay:Hide()
        end
        frame:Show()
        frame.Anim:Restart()
        last = frame
    end
    toast:ClearAllPoints()
    local container = module.parentContainer or T.Frame
    if container:IsCollapsed() then
        toast:SetPoint("TOPRIGHT", container, "TOPLEFT", 20, 0)
    elseif block then
        toast:SetPoint("TOPRIGHT", block, "TOPLEFT", 10, -4)
    elseif module:HasContents() then
        if module:IsCollapsed() then
            toast:SetPoint("TOPRIGHT", module.Header, "TOPLEFT")
        else
            toast:SetPoint("TOPRIGHT", module:GetLastBlock(), "BOTTOMLEFT")
        end
    else
        toast:SetPoint("TOPRIGHT", container, "BOTTOMLEFT", 20, 16)
    end
    toast:Show()
    local height = 12 + #rewards * 36
    toast.Anim.RewardsBottomAnim:SetOffset(0, -height)
    toast.Anim.RewardsShadowAnim:SetScaleTo(0.8, height / 16)
    toast.Anim:Play()
    T.PlaySound(T.Sound("UI_BONUS_EVENT_SYSTEM_VIGNETTES"))
end

function Manager:HideRewardsToast(toast)
    toast:Hide()
    activeToasts[toast] = nil
    toastPool[#toastPool + 1] = toast
end

function Manager:HasRewardsToastForBlock(block)
    for toast in pairs(activeToasts) do
        if toast.block == block then return true end
    end
    return false
end
