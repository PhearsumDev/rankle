# Rankle changelog

## 0.7.3

Rankle now lists its author as PhearsumDev in the AddOns list and in Settings.

If you're coming from 0.5.1, here's the rest of what's new:

- **One window** for everything, with a level timeline from 1 to 60 of what you've trained, what's ready and what's coming
- **Prices without a trainer visit.** They're estimates until you open your class trainer once, then they're exact
- **Nearest trainer,** with how far away they are and a button that opens the map with a pin on them
- **Skills tab** for weapon skills and professions: what you've learned, what's next, who teaches it and what it costs
- **Pet tab** for hunters

## 0.7.2

- **Professions now tell you who to see.** When one stops, or its next tier opens up, you get the trainer's name, city, distance and price, and a **Show on map** button. The chat message has a link that does the same. Covers all twelve professions, including the books and quests for Cooking, First Aid and Fishing
- These are based on what each trainer actually sells. Titles are misleading: an "Expert Leatherworker" stops at Journeyman, and it's the "Artisan" ones who teach Expert
- City trainers are suggested ahead of closer ones out in dangerous zones
- **Show on map now opens the map** on the right zone. Rankle's window steps aside while the map is open and comes back when you close it

## 0.7.1

- Every trainer position has been checked against Wowhead. Several city trainers moved to a better match, and Gennia Runetotem in Mulgore is no longer in the wrong place
- Removed a Thunder Bluff character who looked like a rogue trainer but isn't one

## 0.7.0 — Where to go, and what else to learn

- **Nearest trainer:** the Training tab shows your closest class trainer and how far away they are. Click **Show on map** to pin them, or step through the rest. 99 trainers are included. `/rankle where` does the same from chat, and so does the link on the inn and city reminder
- **New Skills tab:** every weapon your class can use, whether you've learned it, your skill if you have, and the price and nearest master if you haven't, with a map pin
- **Professions:** the same tab shows each profession's tier and when the next one opens. Rankle tells you in chat when one has stopped going up because you need the next tier, including the ones that come from a book or a quest
- **New Pet tab for hunters:** the skills pet trainers sell, by level, with prices. Open Beast Training once so Rankle can see which you already know
- Pins use TomTom if you have it, otherwise the game's own map pin
- New commands: `/rankle skills`, `/rankle where` and `/rankle pet`

## 0.6.3

- Fixed: after a trainer visit, some ranks you already knew were saved as level 1. A second character of the same class would then have seen them as ready to train far too early. Existing saved data is repaired by itself
- Much closer price estimates before your first trainer visit, corrected using a real trainer's prices. Hunter prices are now exact at neutral reputation, and most mage and priest prices have moved

## 0.6.2

- Tidied the addon details and the Settings tab. No feature changes

## 0.6.1 — Prices without a trainer visit

- Prices now show straight away, for 1,330 ranks across all nine classes, taken from Wowhead's Forever section. They're marked **~** (about) because some of Wowhead's prices are left over from Classic. Visit your class trainer once and the real ones replace them for good
- Spells you haven't learned now show the game's own tooltip and their real icon
- The planner works in every game language without visiting a trainer first
- Added Blessing of Kings, Omen of Clarity and the higher ranks of Lightwell
- Removed ranks no trainer sells: Hammer of the Righteous, the hunter's Lacerate, Enchanted Flare and Teleport: Dalaran. If your trainer does list one, it appears by itself
- Flame Shock Rank 6, Frost Ward Rank 5 and Shadow Ward Rank 4 are marked as coming from books
- Every level that Rankle and Wowhead both list has been checked, and they all agree

## 0.6.0 — One window, better data

**New look**

- Everything now lives in one window with three tabs: **Training**, **Bars** and **Settings**. `/rankle` opens it, and so does the addons button by the minimap (right-click for Settings). The settings are also still in Options → AddOns
- A level timeline shows what you've learned and what's coming at every level from 1 to 60. Hover a level for details, click it to jump there
- Search box, draggable scrollbar, and windows that reopen where you left them

**Training**

- Short on gold? Train all now buys the spells on your action bars first, then the cheapest. Hover the button to see exactly what it will buy, in order
- Keep some gold back: choose an amount Train all will never touch
- Optional second click before buying
- Prices are remembered between sessions once you've visited your trainer, so you know what to save for
- Spell tooltips everywhere show the next rank, its level and its price, or warn that a button holds an old rank
- A reminder when you reach an inn or city with ranks waiting. It doesn't repeat until something changes

**Corrected data (client build 1.60.1.71619, 23 December)**

- Removed 11 spells that Forever's trainers don't teach, including Blessing of Salvation, Sense Undead, Tiger's Fury and Binding Heal
- Added Shank, Poised, Death Mark, Primal Bite, Arcane Wrath and Totemic Call
- Fixed levels or missing ranks on 16 spells, including Ferocious Bite, Lacerate, Holy Shield, Mutilate, Berserker Rage and Righteous Fury
- Ranks taught by raid and dungeon books no longer show as ready to train
- Many more quest-taught spells are marked, and don't count towards what your trainer sells
- Priests only see their own race's spells
- Bear Form no longer shows as missing once you have Dire Bear Form
- Season of Discovery leftovers that nobody has seen in the game are left out

**Fixes**

- Auto-replace could miss a new rank if you cast something in the second after learning it
- `/rankle trainall` could have bought from a pet trainer
- A starting-area trainer no longer wipes prices learned from a bigger one
- Spellbook updates no longer reset the time between repeat warnings
- Macros with old ranks are now fixed in every game language
- On non-English clients the planner now builds itself from your trainer, instead of calling every spell untrained
- Bar names in messages now match the ones in Edit Mode
- Downrank warnings have an **[ignore this rank]** link

## 0.5.1

- Fixed: the Train all panel could get stuck on screen with no way to close it, after looking at a hunter's pet training. It now has a close button, Esc closes it, and it's attached to the trainer window so it closes whenever that does
- The Train all panel and the planner's trainer check now only act at your class trainer. Pet training and other trainers that list none of your class's spells are left alone, so pet abilities can no longer end up in the planner

## 0.5.0 — A proper options page

- Rankle's settings are now a native page in **Options → AddOns → Rankle**, built with Blizzard's own checkboxes, buttons, tabs and bordered groups, so it looks like RangeCheck, PackLeader and the rest of the game
- Four tabs: **Warnings**, **Training**, **Ignore list** and **About** (saving your settings, the command list, and the trainer report)
- `/rankle` and the addons button by the minimap now open this page, and typing `/rankle` again closes it. In combat it opens as soon as combat ends, since the game won't open settings during a fight
- The old floating menu is gone. It only comes back on a client with no settings page to use

## 0.4.5

- Fixed: a false "downranked" warning on spells that have only one rank, such as Comprehend Scroll. Rankle now only acts when both the rank you cast and the rank you know have a rank number, so rankless spells are never flagged, and never swapped on your bars by auto-replace or `/rankle fix`
- The addon list now describes what Rankle does today

## 0.4.4

- Fixed: the Train all panel's note ("Nothing left to learn here.") was cut off. It now uses the full width when there's no price beside it

## 0.4.3 — Coin icons

- Prices use Blizzard's gold, silver and copper coin icons everywhere Rankle shows them: the Train all panel, planner tiles and rows, tooltips and chat
- The Train all panel shows the total cost in its bottom-right corner

## 0.4.2 — Forever's trainer is read correctly

- Fixed: Rankle couldn't read Forever's class trainer, so Train all showed "All trained" when there were spells to learn. Forever's trainer lists its details in a different order from Classic; Rankle now picks them out by what they are, so either order works
- Fixed: the planner's trainer check recorded every spell as Rank 1, which could put wrong levels in the planner. Trainer data saved by older versions is now ignored and read again on your next visit
- Fixed: after reading the trainer, Rankle could leave its "unavailable" and "used" filters switched on. Your filter settings are now restored exactly
- Training costs now show in the planner after your first trainer visit, as intended

## 0.4.1 — Trainer fixes

- The Train all panel no longer says "All trained" when it couldn't read the trainer's list. It says "Can't read this trainer" instead
- New `/rankle trainerdebug`: run it with your class trainer open to get a copyable report of what the trainer tells addons, for bug reports

## 0.4.0 — Train all, automatic rank updates

**New: Train all at your class trainer**

- A small Rankle panel sits beside the class trainer with a **Train all** button, the number of ranks available and the total cost
- Buys everything you can learn in one click, one rank at a time, waiting for the trainer to confirm each. A rank that unlocks another (Rank 2 then Rank 3) is picked up in the same run
- Skips spells you've hidden in the planner, and anything you can't afford. Afterwards chat says what was trained, what it cost, and what you were short for
- Combined with auto-replace, every new rank goes straight onto your bars
- Stops cleanly if you close the trainer, or if the client refuses a purchase
- Class trainers only. Turn the panel off with **Show Train all at class trainers** in the menu. `/rankle trainall` does the same with the trainer open

**New: your bars update themselves when you learn a rank**

- Buy a new rank at the trainer and Rankle swaps the old rank for it on your action bars and in your macros
- Chat gets one line per spell, e.g. `replaced Frostbolt Rank 3 with Rank 4 (2 bar slots, 1 macro)`. Mute it with **Tell me when a spell is replaced** in the menu; if a replacement ever fails, you're still told
- Ranks on your ignore list are never touched, so deliberate downranks stay where you put them
- If you're in combat it waits until combat ends. If you're holding something on your cursor it waits until you put it down, so nothing gets dropped
- Turn it off with **Auto-replace spells when I learn a rank** in the menu, and Rankle goes back to just telling you
- A one-time notice on first load explains this and where to turn it off. On the current beta it reappears each login until you use **Save settings**, because the beta forgets saved settings

**New: fix old ranks in one click** (`/rankle fix`, or **Fix old ranks** in the menu)

- Swaps every old rank on your action bars for the highest rank you know, in the same slot
- Rewrites macros that name an old rank, e.g. `/cast Frostbolt(Rank 3)` becomes `(Rank 5)`. Ranks on your ignore list are left alone
- Each change is checked afterwards. If the client refuses one, Rankle stops and says so, and never leaves a spell stuck on your cursor
- Out of combat only

**Gold for training**

- Planner tiles show what training everything that's ready now costs, and what your next level will cost. They warn you when you're short
- Hover a tile to see the cost, what you have, and how much you're short
- Prices come from your class trainer, so the totals fill in once you've opened it this session
- The level-up notice includes the price when it's known

**Quest spells are marked**

- Spells whose first rank comes from a class quest (Voidwalker, Succubus/Incubus, Felhunter, Defensive and Berserker Stance, Bear and Aquatic Form, Cure Poison, Tame Beast, Redemption, Poisons) are tagged QUEST instead of NEW, and left out of the gold totals
- If your trainer ever sells one of these, the tag drops off automatically

**New: Rankle in Blizzard's settings**

- Rankle now has its own page under **Options → AddOns**, holding the full Rankle menu
- `/rankle options` opens it; `/rankle` still opens the menu as a floating window

## 0.3.0 — Training planner

**New: training planner** (`/rankle plan`, or **Training planner** in the menu)

- Lists every spell and rank your class can learn, grouped by the level it unlocks at, for all nine classes
- Ready to train: everything your level already allows that you haven't learned, sorted to the top
- Tiles at the top show how many ranks are ready now, the next level that unlocks something, and how many ranks are left before 60
- Filter by spellbook school, show ranks you've already learned, or show talent ranks you don't have yet
- Knows what you've learned, passives included, so learned spells drop off the list
- Mages only see their own faction's teleports and portals
- Drag the corner grip to make the planner taller
- Hover a spell to see its unlock level, school, training cost and status. When the game has that exact spell and rank to hand (ranks you've learned, and new spells the spellbook lists greyed out), you get the game's own tooltip describing what it does
- Right-click a spell to hide it from the planner. Tick **Hidden** to see hidden spells again, and right-click one to bring it back. Save settings keeps the list
- Summon Succubus and Summon Incubus count as one choice, so learning either covers both

**The data corrects itself from your trainer**

- The planner ships with the Forever client's own spell data (build 1.60.1) for every class
- When you open your class trainer, Rankle reads its full list, including ranks you can't buy yet. The trainer's levels and costs then replace the bundled ones, and any spell the trainer has but the data doesn't gets added
- Your trainer's filter settings are put back exactly as they were

**Level-up and login notices**

- When you level, chat lists what's newly available at your trainer
- At login, chat says how many ranks are waiting to be trained
- Turn both off with **Tell me what to train when I level** in the menu

## 0.2.0 — first release

**Downrank warnings**

- Warns in chat when you cast a lower rank of a spell than the highest rank in your spellbook: `downranked Frostbolt -- cast Rank 1, Rank 2 available`
- Optional warning sound, played on the Master channel so it still plays when Sound Effects are turned down
- Each spell warns once, then waits before warning again. The wait is adjustable from 5 to 120 seconds and defaults to 20.
- Works for every class
- Goes dormant on a client without spell ranks, and switches on by itself if ranks appear later

**Action bar check**

- Scans your action bars and macros for old ranks at login and after you learn a new rank
- `/rankle scan`, or the button in the menu, runs a check at any time

**Ignore list**

- Ignore every rank of a spell, or only certain ranks, e.g. keep Healing Wave Rank 3 for cheap heals and still be warned about Rank 1
- Add spells from the menu (Tab completes the name from your spellbook) or with `/rankle ignore <spell> [rank]`

**Menu (`/rankle`)**

- Toggles for warnings, sound, the bar check after training, and the login message
- Ignore list with one-click remove
- This session's recent downranks, each with an Ignore button
- Test button, which plays the warning sound and reports whether it worked
- Save settings: generates a Settings.lua for you to paste in, because the beta doesn't load saved settings back at login
- Opens from the addons button by the minimap on clients that have it

**Commands**

`/rankle` · `on` · `off` · `scan` · `sound` · `test` · `status` · `ignore <spell> [rank]` · `unignore <spell> [rank]`

**Known issues**

- On the current beta, changes made in-game are lost at logout. Use **Save settings...** and paste the result over Settings.lua to keep them.
- Bar locations are shown by action slot ("bar 2, button 4"), which may not match how your bar addon numbers its bars.
