-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazQuest: settings pages
---------------------------------------------------------------------------
local host = BazQuest

local PAGES = {
    { key = "General", sections = { general = true, position = true, look = true, minimap = true, reset = true },
      intro = "BazQuest's own objective tracker. It looks and works like the game's, and follows Edit Mode until you choose to place it yourself." },
    { key = "Quests", sections = { questOrder = true, questZones = true, questDetails = true, questGiver = true, questLog = true, questJournal = true },
      intro = "How quests are arranged in the Quests and Campaign sections." },
    { key = "Sections", sections = { modules = true },
      intro = "Choose which sections the tracker shows. Each can also be collapsed with the button on its header." },
}

function host:RegisterBlizzardSettings()
    if self.settingsRegistered then return end
    self.settingsRegistered = true
    self:RegisterOptionsTable(self.name, { name = "BazQuest", type = "group", args = {} })
    self:AddToSettings(self.name, "BazQuest")
    for index, page in ipairs(PAGES) do
        local key = self.name .. "-" .. page.key
        self:RegisterOptionsTable(key, function()
            return self:BuildOptionsTableFromSpec(self.name, {
                name = page.key, only = page.sections, headers = true, intro = page.intro,
            })
        end)
        self:AddToSettings(key, page.key, self.name, index)
    end
end

function host:ShowOptions()
    self:OpenOptionsPanel(self.name)
end

host:OnInitialize(function() host:RegisterBlizzardSettings() end)

host:OnSettingChanged(function()
    if host.RefreshVisibleOptions then host:RefreshVisibleOptions() end
end)
