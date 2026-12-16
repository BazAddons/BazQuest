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
    settings = function() host:ShowOptions() end,
    rightClick = { "switch trackers", function() host:Command("blizzard") end },
    middleClick = host.Journal and { "open the Quest Journal", function() host.Journal:Toggle() end } or nil,
})
host.launcher:AddToSettings(host.settingsSpec)
host:OnInitialize(function() host.launcher:Initialize() end)
