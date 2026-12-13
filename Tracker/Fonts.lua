-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: the tracker's font
--
-- The game's tracker font by default. Any font registered with
-- LibSharedMedia (by SharedMedia packs or other addons) can be chosen
-- instead, as can the fonts the Baz Suite ships with, plus an outline.
---------------------------------------------------------------------------
local host = BazQuest
local T = host.Tracker

local Fonts = {}
T.Fonts = Fonts

local function Media() return LibStub and LibStub("LibSharedMedia-3.0", true) end

Fonts.OUTLINES = { [""] = "None", OUTLINE = "Outline", THICKOUTLINE = "Thick outline" }
Fonts.OUTLINE_ORDER = { "", "OUTLINE", "THICKOUTLINE" }

-- key -> label. Keys: "game", "face:<suite font>", "lsm:<name>".
function Fonts.Choices()
    local values = { game = "Game's tracker font" }
    local theme = host.Skin and host.Skin.Theme
    if theme and theme.FontFaces then
        for _, face in ipairs(theme.FontFaces()) do
            values["face:" .. face.key] = face.key == "baz" and "DorisPP" or face.label
        end
    end
    local media = Media()
    if media then
        for _, name in ipairs(media:List("font") or {}) do values["lsm:" .. name] = name end
    end
    return values
end

-- The game's font first, then the rest by name.
function Fonts.Sorted()
    local values, keys = Fonts.Choices(), {}
    for key in pairs(values) do if key ~= "game" then keys[#keys + 1] = key end end
    table.sort(keys, function(a, b) return values[a]:lower() < values[b]:lower() end)
    table.insert(keys, 1, "game")
    return keys
end

-- The file for a choice, or nil to keep the game's.
function Fonts.File(key)
    if type(key) ~= "string" or key == "game" then return nil end
    if key:sub(1, 4) == "lsm:" then
        local media = Media()
        return media and media:Fetch("font", key:sub(5), true)
    end
    if key:sub(1, 5) == "face:" then
        local theme = host.Skin and host.Skin.Theme
        for _, face in ipairs(theme and theme.FontFaces and theme.FontFaces() or {}) do
            if face.key == key:sub(6) then return face.path end
        end
    end
end

function Fonts:Apply()
    T.fontFile = Fonts.File(host:Get("trackerFont"))
    local flags = host:Get("trackerFontOutline")
    T.fontFlags = Fonts.OUTLINES[flags] and flags or ""
    if host:IsReady() and T.Main then T.Main:ApplyLooks() else T:SetTextSize() end
end

host:OnInitialize(function()
    Fonts:Apply()
    -- A font registered after we start (by an addon loading later).
    local media = Media()
    if media and media.RegisterCallback then
        media.RegisterCallback(Fonts, "LibSharedMedia_Registered", function(_, kind, name)
            if kind == "font" and host:Get("trackerFont") == "lsm:" .. name then Fonts:Apply() end
        end)
    end
end)

host:OnSettingChanged(function(key)
    if key == "*" or key == "trackerFont" or key == "trackerFontOutline" then Fonts:Apply() end
end)
