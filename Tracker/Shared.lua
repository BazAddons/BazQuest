-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: the tracker's shared pieces
--
-- Colors, fonts, frame templates and pools used by every part of the
-- tracker. Templates are built in Lua (not XML) under our own names, so
-- nothing here inherits Blizzard's tracker templates or their mixins: the
-- only Blizzard templates used are generic ones (the quest POI button, the
-- secure action button, the cooldown swirl).
---------------------------------------------------------------------------
local host = BazQuest

local T = {}
host.Tracker = T

---------------------------------------------------------------------------
-- Mixins
---------------------------------------------------------------------------

function T.Mix(target, ...)
    for index = 1, select("#", ...) do
        local source = select(index, ...)
        if source then
            for key, value in pairs(source) do target[key] = value end
        end
    end
    return target
end

function T.CreateMixin(...)
    return T.Mix({}, ...)
end

---------------------------------------------------------------------------
-- Colors (the same values as the game's tracker)
---------------------------------------------------------------------------

local function RGB(color, fallback)
    color = color or fallback
    return { r = color.r, g = color.g, b = color.b }
end
local WHITE = { r = 1, g = 1, b = 1 }
local GOLD = { r = 1, g = 0.82, b = 0 }

T.COLOR = {
    Normal = { r = 0.8, g = 0.8, b = 0.8 },
    NormalHighlight = RGB(HIGHLIGHT_FONT_COLOR, WHITE),
    Failed = RGB(DIM_RED_FONT_COLOR, { r = 0.8, g = 0.1, b = 0.1 }),
    FailedHighlight = RGB(RED_FONT_COLOR, { r = 1, g = 0.1, b = 0.1 }),
    Header = RGB(OBJECTIVE_TRACKER_BLOCK_HEADER_COLOR, { r = 0.75, g = 0.61, b = 0 }),
    HeaderHighlight = RGB(NORMAL_FONT_COLOR, GOLD),
    Complete = { r = 0.6, g = 0.6, b = 0.6 },
    TimeLeft = RGB(DIM_RED_FONT_COLOR, { r = 0.8, g = 0.1, b = 0.1 }),
    TimeLeftHighlight = RGB(RED_FONT_COLOR, { r = 1, g = 0.1, b = 0.1 }),
}
local C = T.COLOR
C.Normal.reverse, C.NormalHighlight.reverse = C.NormalHighlight, C.Normal
C.Failed.reverse, C.FailedHighlight.reverse = C.FailedHighlight, C.Failed
C.Header.reverse, C.HeaderHighlight.reverse = C.HeaderHighlight, C.Header
C.TimeLeft.reverse, C.TimeLeftHighlight.reverse = C.TimeLeftHighlight, C.TimeLeft

T.DASH_SHOW, T.DASH_HIDE, T.DASH_HIDE_AND_COLLAPSE = 1, 2, 3

---------------------------------------------------------------------------
-- Fonts: our own copies, so our text size never changes the game's
---------------------------------------------------------------------------

T.MIN_TEXT_SIZE, T.MAX_TEXT_SIZE, T.HEADER_EXTRA_SIZE = 12, 20, 2

local function MakeFont(name, header)
    local font = CreateFont(name)
    font.isHeader = header
    return font
end
T.LineFont = MakeFont("BazQuestLineFont", false)
T.HeaderFont = MakeFont("BazQuestHeaderFont", true)

-- The face and outline chosen in settings; nil face keeps the game's.
T.fontFile, T.fontFlags = nil, ""

local function Style(font, size)
    local family = "ObjectiveTrackerFont" .. size
    if _G[family] then
        font:SetFontObject(family)
    else
        font:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
    end
    if T.fontFile or T.fontFlags ~= "" then
        local file, _, flags = font:GetFont()
        local wanted = T.fontFile or file
        if not (wanted and pcall(font.SetFont, font, wanted, size, T.fontFlags or flags or "")) then
            font:SetFont(file or STANDARD_TEXT_FONT, size, T.fontFlags or "")
        end
    end
    font:SetJustifyH("LEFT")
    font:SetJustifyV("TOP")
    font:SetShadowOffset(1, -1)
    font:SetShadowColor(0, 0, 0)
    if font.isHeader then
        font:SetTextColor(GOLD.r, GOLD.g, GOLD.b)
    end
end

function T:SetTextSize(size)
    size = size or self.textSize or 12
    size = math.max(self.MIN_TEXT_SIZE, math.min(self.MAX_TEXT_SIZE, math.floor(tonumber(size) or 12)))
    self.textSize = size
    Style(self.LineFont, size)
    Style(self.HeaderFont, size + self.HEADER_EXTRA_SIZE)
end
T:SetTextSize(12)

---------------------------------------------------------------------------
-- Building frames
---------------------------------------------------------------------------

-- Any texture: an atlas (sized to it when useAtlasSize), a file, or a color.
function T.Texture(parent, layer, sublevel, info)
    local texture = parent:CreateTexture(nil, layer, nil, sublevel)
    if info then
        if info.atlas then texture:SetAtlas(info.atlas, info.useAtlasSize) end
        if info.file then texture:SetTexture(info.file) end
        if info.color then texture:SetColorTexture(unpack(info.color)) end
        if info.coords then texture:SetTexCoord(unpack(info.coords)) end
        if info.size then texture:SetSize(info.size[1], info.size[2]) end
        if info.alpha then texture:SetAlpha(info.alpha) end
        if info.blend then texture:SetBlendMode(info.blend) end
        if info.hidden then texture:Hide() end
        if info.scale then texture:SetScale(info.scale) end
    end
    return texture
end

function T.Font(parent, layer, fontObject, info)
    local text = parent:CreateFontString(nil, layer)
    text:SetFontObject(fontObject)
    if info then
        if info.justifyH then text:SetJustifyH(info.justifyH) end
        if info.text then text:SetText(info.text) end
        if info.width then text:SetWidth(info.width) end
        if info.maxLines then text:SetMaxLines(info.maxLines) end
        if info.color then text:SetTextColor(unpack(info.color)) end
        if info.hidden then text:Hide() end
        if info.alpha then text:SetAlpha(info.alpha) end
    end
    return text
end

-- One animation group. Each step is { kind, target, settings }; the target
-- is a region of the group's frame (nil animates the frame itself).
function T.AnimationGroup(frame, key, steps, options)
    local group = frame:CreateAnimationGroup()
    if options and options.final then group:SetToFinalAlpha(true) end
    if options and options.looping then group:SetLooping(options.looping) end
    for _, step in ipairs(steps) do
        local kind, target, p = step[1], step[2], step[3]
        local animation = group:CreateAnimation(kind)
        if target then animation:SetTarget(target) end
        animation:SetDuration(p.duration or 0)
        animation:SetOrder(p.order or 1)
        if p.delay then animation:SetStartDelay(p.delay) end
        if p.smoothing then animation:SetSmoothing(p.smoothing) end
        if kind == "Alpha" then
            animation:SetFromAlpha(p.from)
            animation:SetToAlpha(p.to)
        elseif kind == "Scale" then
            animation:SetScaleFrom(p.fromX or 1, p.fromY or 1)
            animation:SetScaleTo(p.toX or 1, p.toY or 1)
            if p.origin then animation:SetOrigin(p.origin, 0, 0) end
        elseif kind == "Translation" then
            animation:SetOffset(p.x or 0, p.y or 0)
        end
        if p.key then group[p.key] = animation end
    end
    if key then frame[key] = group end
    return group
end

---------------------------------------------------------------------------
-- Templates and pools
---------------------------------------------------------------------------

-- name -> { type, inherits, mixins = { ... }, build = function(frame) }
T.templates = {}

function T:RegisterTemplate(name, info)
    info.name = name
    self.templates[name] = info
end

-- A template can extend another: its build runs after the base's.
local function Build(frame, info)
    if info.base then Build(frame, T.templates[info.base]) end
    if info.mixins then T.Mix(frame, unpack(info.mixins)) end
    if info.build then info.build(frame) end
end

function T:Create(name, parent)
    local info = assert(self.templates[name], "unknown template " .. tostring(name))
    local root = info
    while root.base and not root.type do root = self.templates[root.base] end
    local inherits = info.inherits
    local base = info
    while not inherits and base.base do base = self.templates[base.base]; inherits = base.inherits end
    local frame = CreateFrame(root.type or "Frame", nil, parent, inherits)
    frame.template = name
    Build(frame, info)
    if frame.OnLoad then frame:OnLoad() end
    return frame
end

local pools = {}
function T:Acquire(parent, name)
    local pool = pools[name]
    if not pool then pool = {}; pools[name] = pool end
    local frame = table.remove(pool)
    local isNew = false
    if not frame then
        frame = self:Create(name, parent)
        isNew = true
    else
        frame:SetParent(parent)
    end
    frame:ClearAllPoints()
    return frame, isNew
end

function T:Release(frame)
    if not frame or frame.released then return end
    frame:Hide()
    frame:ClearAllPoints()
    if frame.OnRelease then frame:OnRelease() end
    frame.released = true
    local pool = pools[frame.template]
    if not pool then pool = {}; pools[frame.template] = pool end
    pool[#pool + 1] = frame
end

-- Frames come back from the pool marked released; acquiring clears it.
local acquire = T.Acquire
function T:Acquire(parent, name)
    local frame, isNew = acquire(self, parent, name)
    frame.released = nil
    return frame, isNew
end

---------------------------------------------------------------------------
-- Small helpers shared by modules
---------------------------------------------------------------------------

function T.Readable(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

function T.PlaySound(kit)
    if kit and PlaySound then PlaySound(kit) end
end

function T.Sound(name)
    return SOUNDKIT and SOUNDKIT[name]
end

-- Runs fn once combat ends (or now, out of combat).
local afterCombat = {}
local combatFrame = CreateFrame("Frame")
combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
combatFrame:SetScript("OnEvent", function()
    local queue = afterCombat
    afterCombat = {}
    for _, fn in ipairs(queue) do fn() end
end)
function T.AfterCombat(key, fn)
    if not InCombatLockdown() then fn(); return end
    for _, entry in ipairs(afterCombat) do if entry == fn then return end end
    afterCombat[#afterCombat + 1] = fn
end
