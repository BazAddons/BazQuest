-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: the tracker's font
--
-- The game's tracker font by default. Any font registered with
-- LibSharedMedia (by SharedMedia packs or other addons) can be chosen
-- instead, as can DorisPP, plus an outline. The picker is BazHost's.
---------------------------------------------------------------------------
local _, private = ...
local host = BazQuest
local T = host.Tracker

local Fonts = {}
T.Fonts = Fonts

local function Media() return LibStub and LibStub("LibSharedMedia-3.0", true) end

Fonts.OUTLINES = private.BazHost.OUTLINES
Fonts.OUTLINE_ORDER = private.BazHost.OUTLINE_ORDER

-- Saved keys: "game", "face:<BazLib face>", "lsm:<name>".
Fonts.PICKER = { gameLabel = "Game's tracker font", prefix = "face:", sharedMedia = true }

function Fonts:Apply()
    T.fontFile = host:FontPath(host:Get("trackerFont"), nil, Fonts.PICKER)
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
