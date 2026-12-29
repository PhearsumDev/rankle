## Never cast an old rank again

You train a new rank, but your action bars still hold the old one. Nothing in the game tells you, so you keep casting the weaker version for days.

Rankle handles the whole cycle. It shows what's waiting at your trainer, buys it in one click, puts the new ranks straight onto your bars, and warns you if an old rank ever slips through.

### Your bars update themselves

Learn a new rank and Rankle swaps it in for the old one, on your action bars and in your macros:

> **Rankle:** replaced Frostbolt Rank 3 with Rank 4 (2 bar slots, 1 macro)

- **Deliberate downranks are safe.** Ignore a rank, such as a cheap low-rank heal, and it's never touched.
- **It stays out of your way.** It waits until you're out of combat with nothing on your cursor.
- **Already got old ranks on your bars?** The Bars tab lists every one. Replace them all with one click.
- **Rather do it yourself?** Turn it off in Settings.

### Train all, even when you're broke

Open your class trainer and a small panel appears beside it.

- **One click buys everything** you can learn. If Rank 2 unlocks Rank 3, that's picked up too.
- **Short on gold?** The spells on your action bars are bought first, then the cheapest.
- **Keep some back.** Set an amount Train all will never touch.
- **No surprises.** Hover the button to see exactly what it will buy, in order. Spells you've hidden are skipped.

### See your whole class at a glance

Type `/rankle`.

- **A level timeline from 1 to 60** shows what you've learned, what's ready and what's coming. Click a level to jump to it.
- **What's ready, what it costs, and whether you can afford it**, plus what your next level brings.
- **Quests and books are kept separate**, so you never go to your trainer for a spell they don't sell.
- **Search** by name, filter by school, and right-click any spell you never want to see again.
- **Prices from the start.** They're approximate until you visit your class trainer once. Then Rankle remembers the real ones.
- **Real tooltips and icons**, even for spells you haven't learned yet.

### Know where to go

Rankle shows your nearest class trainer and how far away they are. One click opens your map with a pin on them. It uses TomTom if you have it, otherwise the game's own pin.

### Weapon skills and professions

The Skills tab covers the other things trainers teach:

- **Weapons:** every one your class can use, whether you know it, what it costs, and the nearest master who teaches it.
- **Professions:** Rankle tells you when one has stopped going up, and exactly who teaches the next tier, what it costs and where they are. That includes the ones that come from a book or a quest.
- **Hunters** get a Pet tab with the skills pet trainers sell.

### In your tooltips

Hover any class spell, anywhere in the game, to see its next rank, the level and the price. If a button holds an old rank, the tooltip says so.

### Downrank warnings

> **Rankle:** downranked Frostbolt -- cast Rank 3, Rank 4 available [ignore this rank]

Click the link and that rank never warns again. Each spell warns once, then waits as long as you choose. There's an optional sound too.

### Reminders

Chat tells you what's new when you level, and mentions waiting ranks when you reach an inn or city. Each reminder can be turned off.

### Commands

| Command | What it does |
| --- | --- |
| `/rankle` | Open the Training tab |
| `/rankle where` | Pin your nearest class trainer on the map |
| `/rankle skills` | Weapon skills and professions |
| `/rankle pet` | Pet skills (hunters) |
| `/rankle bars` | Old ranks, recent downranks and your ignore list |
| `/rankle settings` | Settings (also in Options → AddOns → Rankle) |
| `/rankle fix` | Put your highest ranks on your bars and in your macros |
| `/rankle scan` | List old ranks on your bars |
| `/rankle trainall` | Buy everything you can, with your class trainer open |
| `/rankle ignore <spell> [rank]` | Never warn about a spell, or just one rank |
| `/rankle unignore <spell> [rank]` | Start warning again |
| `/rankle on` / `off` | Turn downrank warnings on or off |
| `/rankle status` | Check that Rankle is working and your settings are being saved |

### Where the data comes from

Spell levels are from the live client's data (build 1.60.1.71619) and have been checked against Wowhead. Prices start out as Wowhead's, marked ~ because some are left over from Classic. Your own class trainer always wins: open it once and its levels and prices replace both. Rankle works in every game language.

### Found a bug?

Please report it in the comments. If it's about the trainer, open your class trainer, type `/rankle trainerdebug`, and paste what it shows.
