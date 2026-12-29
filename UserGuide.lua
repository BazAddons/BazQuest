-- SPDX-License-Identifier: MIT
local host = BazQuest

-- Parts that may not apply are written as `x and ...`; when they don't,
-- they are false, and Clean takes them out of every list.
local function Clean(t)
    if type(t) ~= "table" then return t end
    local out, n = {}, 0
    for i = 1, table.maxn(t) do
        if t[i] ~= false and t[i] ~= nil then n = n + 1; out[n] = Clean(t[i]) end
    end
    for k, v in pairs(t) do
        if type(k) ~= "number" then out[k] = Clean(v) end
    end
    return out
end

host:RegisterUserGuide(host.name, Clean({
    title = "BazQuest",
    intro = "An objective tracker of its own. It looks and works like the game's tracker, then adds the things the game's never had: smarter ordering, zone filters, quest details on hover, and help at the quest giver.",
    pages = {
        {
            title = "Getting started",
            blocks = {
                { type = "lead", text = "BazQuest takes the place of the game's objective tracker as soon as you log in. There is nothing to set up." },
                { type = "paragraph", text = "Everything you already know still works. Your tracked quests show with their objectives, quest items and the quest number button, just like before." },
                { type = "h3", text = "On a quest" },
                { type = "table", columns = { "You do this", "It does this" }, rows = {
                    { "Click the title", "Opens the quest in BazUI when available. Turn off {setting:useBazUIQuestLog} to use the game's quest log." },
                    { "Right-click the title", "A menu: focus the quest, view it in the quest log, show it on the map, stop tracking, share it with your group, or abandon it." },
                    { "Shift-click the title", "With QuestieDB installed, opens that quest in the Quest Journal. To stop tracking it, right-click the title and choose Stop Tracking." },
                    { "Click the title while typing in chat", "Links the quest in your message." },
                    { "Hover the title", "Shows the quest's details. See **Quest details**." },
                    { "Click a quest item button", "Uses the item. Shift-click links it in chat." },
                } },
                { type = "paragraph", text = "Group quests get a **Find a group** button beside them. A quest that can be finished on the spot shows a **Quest complete! Click to complete** pop-up at the top of the list." },
                { type = "h3", text = "Folding things away" },
                { type = "paragraph", text = "The button on the top header folds the whole tracker. The button on each section header folds just that section. BazQuest remembers what you folded." },
                { type = "note", style = "tip", text = "Want the game's tracker back for a moment? Type **/bq blizzard**, or right-click the BazQuest minimap button. Do the same again to switch back." },
            },
        },

        {
            title = "Moving and sizing",
            blocks = {
                { type = "paragraph", text = "Out of the box, the tracker follows Edit Mode. Move or resize the game's objective tracker in Edit Mode as usual, and BazQuest takes the same place, height, background opacity and text size." },
                { type = "h3", text = "Placing it yourself" },
                { type = "list", items = {
                    "**Shift-drag** the tracker's top header to move it at any time.",
                    "Or untick {setting:locked} on the General page (or type **/bq unlock**). The header glows gold, and a plain drag moves it.",
                    "Right-click the title bar for quick settings. Choose **Lock position** to lock the tracker again, or type **/bq lock**.",
                    "{setting:resetPosition} (or **/bq reset**) puts it back where the game's tracker sits and follows Edit Mode again.",
                } },
                { type = "paragraph", text = "Moving the tracker by hand switches {setting:followEditMode} off, so it stays exactly where you dropped it." },
                { type = "h3", text = "Center minimap over tracker" },
                { type = "paragraph", text = "{setting:alignMinimap} lines up the middle of the minimap with the middle of the tracker. Drag the tracker in either direction and the minimap follows it left and right. Set the minimap's height in Edit Mode. Untick this option to put the minimap back where you placed it in Edit Mode." },
                { type = "h3", text = "Size" },
                { type = "table", columns = { "Setting", "What it does" }, rows = {
                    { "{setting:height}", "How tall the tracker may grow. Set it to 0 to use the space down to the bottom of the screen. When quests run out of room, drag the scrollbar or use the mouse wheel to scroll one quest at a time. Hold Shift and scroll to jump to the top or bottom." },
                    { "{setting:trackerScale}", "Makes the whole tracker bigger or smaller, from 50% to 200%. It grows and shrinks from its middle, so it stays put." },
                } },
                { type = "note", style = "info", text = "While {setting:followEditMode} is on, {setting:height}, {setting:textSize} and {setting:opacity} are grayed out, because Edit Mode sets them. {setting:trackerScale} works either way." },
            },
        },

        {
            title = "How it looks",
            blocks = {
                { type = "paragraph", text = "The **Look** settings on the General page change the tracker's text and spacing. Every change shows straight away." },
                { type = "table", columns = { "Setting", "What it does" }, rows = {
                    { "{setting:textSize}", "Quest and objective text, from 12 to 20. Headers are two sizes larger." },
                    { "{setting:lineSpacing}", "Room between the lines of one quest. The game's tracker uses 4." },
                    { "{setting:questSpacing}", "Room between one quest and the next. The game's tracker uses 10." },
                    { "{setting:trackerFont}", "The game's tracker font, DorisPP, or any font added by SharedMedia packs and other addons." },
                    { "{setting:trackerFontOutline}", "An outline around the text, for reading it against a busy background." },
                    { "{setting:opacity}", "How dark the panel behind the tracker is. 0 shows no background." },
                } },
                { type = "paragraph", text = "Quest titles take their difficulty color (gray, green, yellow, orange, red) when the game's own quest difficulty colors are switched on." },
            },
        },

        {
            title = "Order and zones",
            blocks = {
                { type = "paragraph", text = "The **Quests** page decides how your quests are listed. These settings shape the Quests and Campaign sections." },
                { type = "h3", text = "Order" },
                { type = "paragraph", text = "{setting:questSort} offers five orders:" },
                { type = "table", columns = { "Choice", "Order" }, rows = {
                    { "Game order", "The game's own order." },
                    { "Nearest first", "The closest quest on top. Checked every couple of seconds as you move. Quests elsewhere in the world follow in the game's order." },
                    { "Level, lowest first", "Easiest quests first." },
                    { "Name", "Alphabetical." },
                    { "Closest to done", "Quests ready to hand in first, then the ones with the most objectives done." },
                } },
                { type = "paragraph", text = "{setting:sortFocusedFirst} holds your focused quest in first place, whatever the order." },
                { type = "h3", text = "Which quests" },
                { type = "paragraph", text = "{setting:questFilter} can narrow the list to the zone you are in:" },
                { type = "list", items = {
                    "**Tracked quests**: everything you track, the usual way.",
                    "**Tracked quests in this zone**: only the tracked quests that are here.",
                    "**All quests in this zone**: every quest in your log that is here, tracked or not.",
                } },
                { type = "paragraph", text = "A quest counts as here when its next objective, or its turn-in once it is done, is in this zone. Nothing is untracked. A line at the bottom counts the quests in other zones; click it to show them, and click again to hide them." },
                { type = "h3", text = "Zone headings" },
                { type = "paragraph", text = "{setting:groupByZone} puts the Quests section under the quest log's zone headings, with your zone first. Click a heading to fold it. Headings only appear when your quests come from more than one zone." },
                { type = "paragraph", text = "{setting:collapseOtherZones} starts every heading but your own zone folded. One you open stays open until you reload or change these settings." },
                { type = "note", style = "info", text = "Your focused quest always shows, whatever the filter." },
            },
        },

        {
            title = "Tracking your zone",
            blocks = {
                { type = "paragraph", text = "{setting:autoTrackZone} tracks every quest in your log that is in the zone you arrive in. A quest you accept while you are there is tracked too." },
                { type = "list", items = {
                    "{setting:untrackOnLeave} (on by default) untracks those quests again when you move on.",
                    "Quests you tracked yourself are never untracked.",
                    "Your focused quest is never untracked either.",
                    "Untrack one by hand and it stays untracked until you next arrive in its zone.",
                    "Turning the setting off untracks every quest it added.",
                } },
                { type = "paragraph", text = "It never goes past the game's limit on how many quests can be tracked at once." },
                { type = "note", style = "tip", text = "Pair it with {setting:questFilter}: **Tracked quests in this zone** and {setting:questSort}: **Nearest first** for a tracker that only ever shows what is around you, closest on top." },
            },
        },

        {
            title = "Quest details",
            blocks = {
                { type = "paragraph", text = "Three settings on the Quests page add more about each quest. All three start on." },
                { type = "table", columns = { "Setting", "What it does" }, rows = {
                    { "{setting:showQuestLogCount}", "Shows the full quest log count beside Quests, including quests hidden by tracker filters." },
                    { "{setting:questTooltip}", "Hover a quest's title for its level, description, suggested group size, experience, money and item rewards." },
                    { "{setting:questDistance}", "How far away each quest is, with an arrow pointing the way when it is on your current map. It updates as you move." },
                    { "{setting:chainInTitle}", "Adds a tag such as (2/5) after a quest that is part of a chain." },
                } },
                { type = "h3", text = "With QuestieDB" },
                { type = "paragraph", text = "Quest chains come from the QuestieDB addon. With it installed, the hover also says which part of a chain a quest is, what comes next and who gives it, and who to hand the quest in to." },
                { type = "note", style = "info", text = "Without QuestieDB, the chain tag and chain lines simply do not appear, and {setting:chainInTitle} is grayed out. Everything else works the same." },
                { type = "paragraph", text = "With {setting:questTooltip} off, hovering a quest in a group shows your party's progress on it instead, as the game does." },
            },
        },

        {
            title = "At the quest giver",
            blocks = {
                { type = "h3", text = "Reward marks" },
                { type = "paragraph", text = "When a quest lets you choose a reward, BazQuest marks the choices worth a look." },
                { type = "table", columns = { "Setting", "Mark" }, rows = {
                    { "{setting:rewardUpgrade}", "A green arrow on any choice with a higher item level than what you wear in that slot. Its tooltip gives both item levels." },
                    { "{setting:rewardWorth}", "A gold coin on the choice that sells to a vendor for the most." },
                } },
                { type = "h3", text = "Accept and hand in for you" },
                { type = "paragraph", text = "Both of these start off." },
                { type = "list", items = {
                    "{setting:autoAccept} accepts a quest as soon as a quest giver offers it.",
                    "{setting:autoTurnIn} hands in a finished quest as soon as you talk to its quest giver.",
                } },
                { type = "paragraph", text = "Some quests always wait for you: a quest that lets you choose a reward, a quest that costs money to hand in, a PvP quest, and a gray quest that is too low to be worth the time." },
                { type = "note", style = "tip", text = "Hold **Shift** while you talk to a quest giver to skip both, so you can read the quest text first." },
            },
        },

        {
            title = "A tidier quest log",
            blocks = {
                { type = "paragraph", text = "Two settings on the Quests page clear clutter out of the quest log on the map. Both start off." },
                { type = "list", items = {
                    "{setting:logHideGray} leaves out quests that are too low to be worth the time.",
                    "{setting:logHideDone} leaves out quests that are ready to hand in, so the log shows only what is left to do. They still show in the tracker.",
                } },
                { type = "paragraph", text = "A zone heading with nothing left under it is hidden too. Your focused quest always shows." },
                { type = "note", style = "info", text = "Nothing is abandoned or untracked. Turn the setting off and every quest is back." },
            },
        },

        {
            title = "Quest Journal",
            blocks = {
                { type = "lead", text = "Every quest in the game, sorted by zone, with what this character has done and what's left." },
                { type = "paragraph", text = "With **QuestieDB** installed, click the gold book beside the minimize button to open or close the Quest Journal. In **Map & Quest Log**, click **Quest Journal** below the quest list. You can also middle-click the BazQuest minimap button, choose {setting:openJournal} on the Quests page or type **/bq journal**." },
                { type = "h3", text = "Reading it" },
                { type = "list", items = {
                    "The bar at the top left counts every quest you can do. The bar at the top right counts the zone you've chosen.",
                    "Zones are grouped by continent, then dungeons and raids, class quests, professions and world events. Click a group's heading to fold it.",
                    "A check mark means done. A gold **!** means not done yet. A quest log icon means it's in your log now.",
                    "A level in red means you're not high enough yet.",
                } },
                { type = "h3", text = "On a quest" },
                { type = "table", columns = { "You do this", "It does this" }, rows = {
                    { "Hover it", "Its level, status, prerequisites and follow-up." },
                    { "Click a quest", "See its objectives, start and turn-in locations, and quest chain when known. Click a linked quest to see that step." },
                    { "Back to list", "Return to your place in the original zone." },
                    { "Click Start or Turn In", "Set the BazGPS arrow or the game's map pin to that location when coordinates are available, even for completed quests." },
                    { "Open Quest Log", "Open an accepted quest in the game's quest log." },
                } },
                { type = "h3", text = "Filters" },
                { type = "paragraph", text = "The search box finds zones and quests by name. The filter button chooses what shows: done quests, quests not done yet, quests you can't do, and repeatable quests. It can also hide zones you've finished." },
                { type = "note", style = "info", text = "Only quests you can still do are counted. Quests for another race, class or profession, the other choice when two quests rule each other out, and breadcrumbs you went past don't count. Daily and repeatable quests don't count either, since the game never marks them done. QuestieDB doesn't know every quest that's been removed from the game, so a few may show as not done." },
            },
        } or false,

        {
            title = "Sections",
            blocks = {
                { type = "paragraph", text = "The **Sections** page has a switch for each section of the tracker. Turn one off to leave it out." },
                { type = "paragraph", text = "Today, BazQuest's tracker draws two of them: {setting:module_campaign} and {setting:module_quest}. The other switches on the page are there for sections still to come." },
                { type = "note", style = "warning", text = "Scenarios, delves, achievements, world quests, bonus objectives and the game's other sections do not show in BazQuest's tracker yet. When you need one, switch to the game's tracker with **/bq blizzard**, then switch back the same way." },
            },
        },

        {
            title = "Settings and launcher",
            blocks = {
                { type = "paragraph", text = "Open settings with **/bq**, from the minimap button, or from Options > AddOns > BazQuest. Settings are spread over three pages: General, Quests and Sections." },
                { type = "h3", text = "The tracker's menu" },
                { type = "paragraph", text = "The button beside the tracker's minimize button opens a menu of the switches you'd change while playing: what the tracker shows and in what order, zone headings, tracking the quests in your zone, accepting and handing in quests, and locking the tracker. With BazGPS installed it also turns BazGPS's compass line and arrow on and off. **BazQuest settings...** at the bottom opens everything else." },
                { type = "h3", text = "The minimap button" },
                { type = "list", items = {
                    "Click it to open settings.",
                    "Right-click it to switch between BazQuest's tracker and the game's.",
                    "Middle-click it to open the Quest Journal.",
                    "Drag it to move it around the minimap.",
                } },
                { type = "paragraph", text = "{setting:launcherMode} on the General page chooses where that button lives: **Minimap button**, **Addon compartment menu**, or **Off**. Slash commands always work, whichever you pick." },
                { type = "h3", text = "Turning it off" },
                { type = "paragraph", text = "Untick {setting:enabled} to bring the game's tracker back. Your settings are kept for when you turn it on again." },
                { type = "h3", text = "Start over" },
                { type = "paragraph", text = "{setting:resetAll}, at the bottom of the General page, puts every setting back to its default after asking. Your launcher choice and the sections you folded are kept." },
            },
        },

        {
            title = "Slash commands",
            blocks = {
                { type = "paragraph", text = "**/bq** and **/bazquest** are the same, and both take every command below." },
                { type = "table", columns = { "Command", "What it does" }, rows = {
                    { "/bq", "Opens settings." },
                    { "/bq unlock", "Lets you drag the tracker by its header." },
                    { "/bq lock", "Stops the tracker moving." },
                    { "/bq reset", "Puts the tracker back where the game's tracker sits, following Edit Mode again." },
                    { "/bq blizzard", "Switches between BazQuest's tracker and the game's." },
                    { "/bq journal", "Opens the Quest Journal." },
                    { "/bq errors", "Shows error reports you can copy and send in." },
                    { "/bq help", "Lists every command in chat." },
                } },
            },
        },
    },
}))
