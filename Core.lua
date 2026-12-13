-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazQuest: host
--
-- BazQuest is our own objective tracker. It looks and behaves like the
-- game's, but every frame, layout and update is ours, so it can grow new
-- features without touching Blizzard's tracker (and spreading taint).
-- This file holds the saved settings, slash commands and start-up.
---------------------------------------------------------------------------
local addonName, private = ...
BazQuest = {}
local host = BazQuest
host.name = addonName

local function Metadata(field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    return get and get(addonName, field)
end
host.version = Metadata("Version") or "dev"

local initialized = false
local loginCallbacks = {}
function host:QueueForLogin(callback)
    if initialized then callback() else loginCallbacks[#loginCallbacks + 1] = callback end
end

host.fontSettings = {}
private.BazSettings:Install(host, { addonName = addonName, fontSettings = host.fontSettings })

---------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------

-- Filled by Settings.lua; every key a setting reads has a default here.
host.defaults = {}

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end
host.Copy = Copy

function host:Get(key)
    local db = BazQuestDB
    local value = db and db[key]
    if value == nil then return self.defaults[key] end
    return value
end

local listeners = {}
function host:OnSettingChanged(callback) listeners[#listeners + 1] = callback end

function host:Set(key, value)
    BazQuestDB[key] = value
    for _, callback in ipairs(listeners) do callback(key, value) end
end

-- What a reset keeps: where things are and state that is not a setting.
local KEEP = { "launcherMode", "minimap", "minimapAngle", "collapsed", "moduleCollapsed" }

function host:ResetSettings()
    local keep = {}
    for _, key in ipairs(KEEP) do keep[key] = BazQuestDB[key] end
    wipe(BazQuestDB)
    for key, value in pairs(keep) do BazQuestDB[key] = value end
    for key, value in pairs(self.defaults) do BazQuestDB[key] = Copy(value) end
    for _, callback in ipairs(listeners) do callback("*") end
end

---------------------------------------------------------------------------
-- Suite plumbing expected by the shared settings library
---------------------------------------------------------------------------

local moduleInfo = { config = { title = "BazQuest" } }
function host:GetModule(name)
    if name == addonName then return moduleInfo end
end

function host:Print(message)
    print("|cffffcc66BazQuest|r: " .. tostring(message))
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

host.commands = {}
function host:AddCommand(name, desc, handler)
    self.commands[name] = { desc = desc, handler = handler }
end

function host:Command(message)
    local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = (command or ""):lower()
    if command == "" or command == "settings" or command == "options" then return self:ShowOptions() end
    local entry = self.commands[command]
    if entry then return entry.handler(rest) end
    self:Print("Commands:")
    local names = {}
    for name in pairs(self.commands) do names[#names + 1] = name end
    table.sort(names)
    print("  |cffffd100/bq|r  open settings")
    for _, name in ipairs(names) do
        print(("  |cffffd100/bq %s|r  %s"):format(name, self.commands[name].desc))
    end
end

---------------------------------------------------------------------------
-- Start-up
---------------------------------------------------------------------------

local initializers = {}
-- Modules register what they need to do once the saved variables exist.
function host:OnInitialize(callback) initializers[#initializers + 1] = callback end

function host:Initialize()
    if initialized then return end
    BazQuestDB = type(BazQuestDB) == "table" and BazQuestDB or {}
    -- "Nearest quests first" became a Sort by choice.
    if BazQuestDB.sortByDistance ~= nil then
        if BazQuestDB.questSort == nil then BazQuestDB.questSort = BazQuestDB.sortByDistance and "distance" or "game" end
        BazQuestDB.sortByDistance = nil
    end
    for key, value in pairs(self.defaults) do
        if BazQuestDB[key] == nil or type(BazQuestDB[key]) ~= type(value) then BazQuestDB[key] = Copy(value) end
    end
    initialized = true

    SLASH_BAZQUEST1, SLASH_BAZQUEST2 = "/bazquest", "/bq"
    SlashCmdList.BAZQUEST = function(msg) self:Command(msg) end

    for _, callback in ipairs(initializers) do callback() end
    for _, callback in ipairs(loginCallbacks) do callback() end
    loginCallbacks = {}
end

function host:IsReady() return initialized end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_LOGIN" or (event == "ADDON_LOADED" and name == addonName and IsLoggedIn()) then
        host:Initialize()
    end
end)
