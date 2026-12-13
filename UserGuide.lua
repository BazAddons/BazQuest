-- SPDX-License-Identifier: GPL-2.0-or-later
local host = BazQuest

host:RegisterUserGuide(host.name, {
    title = "BazQuest",
    intro = "BazQuest's own objective tracker. It looks and works like the game's, but every part of it belongs to BazQuest, so it can grow features the game's tracker never had without disturbing the game's own code.",
    pages = {
        { title = "Getting started", blocks = {
            { type = "paragraph", text = "BazQuest takes the place of the game's objective tracker. Everything you know still works: click a quest to open it in the quest log, right-click it for options, click the quest number to focus it on the map, and use quest items from the buttons beside them." },
            { type = "list", items = {
                "Shift-click a quest to stop tracking it, or to link it in chat while typing.",
                "The buttons on each header collapse that section, or the whole tracker.",
                "Type /bq to open settings, or /bq blizzard to switch back to the game's tracker.",
            } },
        } },
        { title = "Moving and sizing", blocks = {
            { type = "paragraph", text = "By default the tracker follows Edit Mode: open Edit Mode and move or resize the objective tracker as usual, and BazQuest takes the same place, height, background opacity and text size." },
            { type = "paragraph", text = "To place it yourself, hold Shift and drag the tracker by its header. Or untick Lock position in settings (or type /bq unlock) and drag the header without Shift. Lock it again with /bq lock. /bq reset puts it back where the game's tracker sits." },
            { type = "paragraph", text = "Center under the minimap keeps the tracker lined up with the middle of the minimap. Dragging it then only moves it up and down, and it follows the minimap if you move that in Edit Mode." },
            { type = "paragraph", text = "Tracker scale (on the General page) makes the whole tracker bigger or smaller, from 50% to 200%, growing and shrinking from its middle so it stays put. It works whether or not the tracker follows Edit Mode." },
        } },
        { title = "Order and zones", blocks = {
            { type = "paragraph", text = "The Quests page in settings decides how quests are listed. Sort by puts them nearest first (checked every couple of seconds as you move), by level, by name, closest to done, or in the game's own order. The quest you have focused can stay at the top whatever the order." },
            { type = "paragraph", text = "Show can narrow the list to the zone you are in: just your tracked quests here, or every quest in your log that is here, tracked or not. Nothing is untracked - a line at the bottom counts the quests in other zones and shows them on a click." },
            { type = "paragraph", text = "Group quests by zone puts the Quests section under the quest log's zone headings, your zone first. Click a heading to fold it, or turn on Fold other zones so only your zone starts open." },
        } },
        { title = "Quest details", blocks = {
            { type = "paragraph", text = "Hover a quest's title for its description, rewards, experience and suggested group size. Each quest also shows how far away it is, with an arrow pointing the way when it is on your current map." },
            { type = "paragraph", text = "With the QuestieDB addon installed, quests in a chain show their place, such as (2/5), and the hover adds who to hand the quest in to and what comes next. Without QuestieDB these simply do not appear." },
            { type = "paragraph", text = "Track quests in this zone (on the Quests page) tracks every quest in your log that is in the zone you arrive in, and can untrack them again when you leave. Quests you track yourself are never untracked." },
        } },
        { title = "Commands", blocks = {
            { type = "list", items = {
                "/bq - open settings",
                "/bq unlock, /bq lock - drag the tracker by its header",
                "/bq reset - follow Edit Mode again",
                "/bq blizzard - switch between BazQuest's tracker and the game's",
            } },
        } },
    },
})
