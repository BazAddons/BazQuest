-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: where its settings open from (BazLib's launcher): a minimap
-- button, the addon compartment menu, or off.
---------------------------------------------------------------------------
local _, private = ...
local host = BazQuest
host.launcher = private.BazLauncher:Create({
    name = "BazQuest", icon = "Interface\\Icons\\INV_Scroll_03",
    version = function() return host.version end,
    store = function() return BazQuestDB end,
    click = function(button)
        if button == "RightButton" then host:Command("blizzard") else host:ShowOptions() end
    end,
    hints = { "Click for settings", "Right-click to switch trackers" },
})
host.launcher:AddToSettings(host.settingsSpec)
host:OnInitialize(function() host.launcher:Initialize() end)
