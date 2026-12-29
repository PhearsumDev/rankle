<img src="media/icon.svg" alt="" width="96" align="right">

# Rankle

**Never cast an old rank again.**

**[Download Rankle on CurseForge](https://www.curseforge.com/wow/addons/rankle)**

Rankle is a World of Warcraft: Forever addon that shows what you can train and what it costs, buys it in one click, and puts the new ranks straight onto your action bars. If an old rank ever slips through, it tells you. It works for every class.

## Features

- **Bars that update themselves:** learn a rank and it replaces the old one, on your bars and in your macros. Ranks you've ignored are never touched
- **Train all:** one click buys everything you can learn, bar spells first if you're short on gold, and you can keep some gold back
- **Training plan:** a timeline from level 1 to 60 of what you've learned, what's ready and what's coming, with prices
- **Nearest trainer:** who, where and how far, with a pin on your map
- **Weapon skills and professions:** what you know, what's next, who teaches it and what it costs
- **Pet skills:** what pet trainers sell, for hunters
- **Tooltips:** the next rank, its level and its price on any class spell
- **Downrank warnings:** one chat line, with a link to ignore that rank for good

## Installing

1. Install [Rankle from CurseForge](https://www.curseforge.com/wow/addons/rankle). The CurseForge app keeps it up to date for you. If you download the zip there instead, copy its `Rankle` folder into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Fully restart the game. `/reload` doesn't pick up new files.
3. Type `/rankle`.

## Commands

| Command | What it does |
| --- | --- |
| `/rankle` | open the training plan |
| `/rankle where` | pin your nearest class trainer |
| `/rankle skills` | weapon skills and professions |
| `/rankle pet` | pet skills |
| `/rankle bars` | old ranks, recent downranks and your ignore list |
| `/rankle settings` | open the settings |
| `/rankle fix` | put your highest ranks on your bars and in your macros |
| `/rankle trainall` | buy everything you can, with your class trainer open |
| `/rankle ignore <spell> [rank]` | never warn about a spell, or just one rank |
| `/rankle help` | list the commands |

## Reporting a bug

Open an issue and say what went wrong, your class and your level. If it's about a trainer, open yours, type `/rankle trainerdebug` and paste what it shows.

## The code

Rankle is plain Lua with no libraries. The addon is in `Rankle/`:

| File | What's in it |
| --- | --- |
| `Rankle.lua` | downrank warnings, bar and macro updates, the ignore list and commands |
| `Planner.lua` | the training plan, trainer prices, tooltips and reminders |
| `Trainer.lua` | Train all |
| `Skills.lua` | nearest trainers, map pins, weapon skills, professions and pets |
| `Data.lua`, `Places.lua` | spell levels and prices, and where trainers are |
| `Window.lua`, `Pages.lua`, `Options.lua`, `UI.lua` | the window, its tabs and the settings |

The tests run the addon's real code against a small stand-in for the game, for every class:

```
pip install lupa pillow
python3 test/run.py
```

They measure text in DejaVu Sans Condensed, so on Ubuntu you'll also need `fonts-dejavu-extra`.

## Releasing

1. Change the version in `Rankle/Rankle.toc` and `Rankle/Rankle.lua`, and add its entry to `CHANGELOG.md`.
2. Merge that into `main`. The tests run, and nothing is published.
3. Merge `main` into `release`. That runs the tests again, then publishes the version here and on CurseForge.

[Changelog](CHANGELOG.md)
