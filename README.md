# Heroique

<img src=".github/images/logo.png" alt="Heroique" width="160">

A character panel for World of Warcraft Classic Era. It takes the place of the game's own panel and does the work of a stats addon and an honor addon too. Friends, guild, raid, talents, quests and professions get windows in the same style, and each of those can be switched back to the game's own.

## Install

1. Copy the `Heroique` folder into `World of Warcraft\_classic_era_\Interface\AddOns`.
2. Turn off Extended Character Stats and Ranker if you use them. Heroique covers both.
3. Start the game and press **C**. A short guide helps you pick a look the first time.

## Use

- **Views.** The buttons at the top right switch between Simple (just your character), Detailed (with your stats) and Showcase (hides the interface and shows off your character). The small tab on the right edge folds the stats away, or the planner on the Honor page.
- **Stats.** Heroique picks the stats that matter from your talents. Press **Edit stats** to hide, add and reorder them. Click one of the six numbers under your character to pick another stat for it. Hover any number to see what it does and where it comes from.
- **Level 60 or 63.** The button above your stats measures everything against an enemy of your own level or against a raid boss.
- **Goals.** The bars at the top show how close you are to numbers such as the hit cap. Click one, or **Edit stats**, to add any stat as a goal, type your own targets, change the order or go back to the usual ones.
- **Buffs.** Green and red numbers show what buffs and consumables change. That includes buffs you already had when you logged in. A buff Heroique doesn't know yet shows up once it has seen it start or end.
- **Compare.** Press **Compare**, change your gear, and arrows show what went up or down.
- **Swap gear.** Click a slot to see what fits from your bags. Dragging and right-clicking work as always. With ItemRack on, its menus open on the slots instead and Heroique's own stay out of the way.
- **Honor.** Pick a goal rank and the most honor you want to earn in a week. The page shows your rank after the reset, what the next step needs and how many weeks are left. **What if** lets you try other numbers.
- **Showcase.** Move the mouse for the tools. In the studio, drag to turn, right-drag to move and use the wheel to zoom in on what the mouse points at. Double-click to start over. Side by side puts both gear lists on the left and you beside them. Hide puts the tools away until you move the mouse to the bottom of the screen, or press H. Press Escape, or enter combat, to leave.
- **Friends, guild and raid.** One window with a tab for each, opened with the usual keys. Click a heading to sort. Click a name for details, notes and buttons, or right-click it for a menu. Run a raid from one page: invites, loot, roles, groups, raid marks, ready checks and who's missing which buff. Drag a name to another group. The "Not here" box lists who's offline or in another zone.
- **Talents.** All three trees at once. Click a talent to plan a point and right-click to take it back. **Learn** spends one planned point per click.
- **Quest log.** Pick a quest on the left to read it on the right. Shift-click a quest to track it.
- **Professions.** Type a recipe or a reagent in the search box. **Can make** shows what you have the reagents for, **Skill up** what can still raise your skill, and **Starred** your favorites. Point at a crafted reagent to see what it's made from.
- **One window for everything.** The bar at the bottom switches between your character, talents, quests, professions and friends, and so do the usual keys. Drag a name off the bar to give that panel a window of its own; the button at the bottom right puts it back. On its own, Talents stands beside your character until you move it.
- **Your own layout.** The tab on the right edge of these windows folds their right side away. Click the title of a box to fold it, drag it to move the box, or right-click it to fold all, open all or go back to the usual order. The same menu hides or shows the tips about clicking and dragging.
- **The game's own windows.** Under Settings, **Other windows**, tick the ones you'd rather have back.
- **Settings.** The sliders at the top right: themes, fonts, sizes, what's under your name, and more. Drag the bottom right corner to resize the window, or double-click it to fit your stats.

## Commands

| Command | What it does |
| --- | --- |
| `/heroique` | Opens your character panel |
| `/heroique settings` | Opens the settings |
| `/heroique honor` | Opens the honor planner |
| `/heroique showcase` | Opens Showcase |
| `/heroique setup` | Runs the guide again |
| `/heroique off`, `/heroique on` | Switches to the game's own panel and back |

## Good to know

- The game doesn't tell addons how many dishonorable kills you have this week, so Heroique counts them as they happen.
- When you inspect someone, the game only shares their gear and honor. The stats you see are what their gear adds, not their full total.
- Heroique never sends anything by itself: whispers, invites and friend requests only go out when you click them. Its settings stay on your computer.

## License

Free, under the GPL v2 (see [LICENSE](LICENSE)). See [CREDITS.md](Heroique/CREDITS.md) for the work it builds on. Heroique isn't made or endorsed by Blizzard Entertainment.
