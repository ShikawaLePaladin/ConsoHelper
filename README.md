# Conso Helper

A compact buff, consumable and weapon-enchant tracker for World of Warcraft 1.12 (Turtle WoW / OctoWoW).

Conso Helper watches your active buffs and consumables, tells you at a glance what's missing before a pull, and lets you use items or apply weapon enchants directly from its icon grid — all through a UI designed to stay small on screen instead of taking over half your interface.

## Features

- **Compact icon-grid buff tracker** — configurable scale, icons per row, icon spacing and update interval. Missing consumables glow red so they stand out as needing action; buffs about to expire dim and switch to a red countdown.
- **~150 tracked buffs and consumables** across Class Buffs, Flasks, Battle Elixirs, Guardian Elixirs, Protection Potions, Special Potions, Juju & Tribal, Food & Drinks, Alcoholic Beverages, Combat Potions and Weapon Enchants — cross-checked against a live server item-database scan rather than hand-typed guesses.
- **One-click weapon enchant application** — click a sharpening stone, oil or poison and it's applied straight to the correct weapon slot, no manual character-panel click required.
- **Dynamic icon resolution** — item icons are fetched live via `GetItemInfo`, so they always match what the server actually has (no stale or hardcoded icon paths to maintain).
- **Compact selection window** — a searchable icon grid (with live text filtering) instead of a giant single-column checklist, grouped by category.
- **Shopping list** — see at a glance which tracked consumables you're low on, with a configurable restock threshold.
- **Expiry warnings** — a sound and chat alert fire once when a tracked buff drops under 5 minutes remaining; the icon then dims and the timer turns red in its final 30 seconds.
- **Minimap button** — left-click to open buff selection, right-click for settings, draggable around the minimap.
- **Combat-aware** — optionally pause updates or hide the frame entirely while in combat.
- **Raid-only mode** — optionally show the tracker only while you're in a raid group.
- **Custom icon order** — drag each consumable to the position you want (arrange mode), saved per character.
- **Alert-only mode** — optionally hide healthy/active icons entirely and only show what's missing or about to expire, for a minimal always-on-screen alert view.

## Installation

1. Download or clone this repository.
2. Copy the `ConsoHelper` folder into your `Interface/AddOns/` directory.
3. Restart the game or reload your UI (`/reload`).

## Commands

| Command | Action |
|---|---|
| `/conso` | Open the buff & consumable selection window |
| `/conso config` | Open the settings panel |
| `/conso shop` | Open the shopping list |
| `/conso reset` | Reset all settings and selections to default |
| `/conso order` | Arrange mode: drag the icons to reorder them, click Done to finish (`/conso order reset` restores the default order) |
| `/conso minimap` | Hide or show the minimap button |
| `/conso debug` | Print currently active buff names/textures and the detection status of every tracked item, for diagnosing detection issues |

The minimap button gives the same access: left-click opens selection, right-click opens settings.

Click any tracked icon on the status frame to use the item or apply the weapon enchant.

## Settings

- **Layout**: scale, update interval, icons per row, icon size, icon spacing, expiry warning threshold (1-15 minutes).
- **Display**: show/hide background, show/hide the "Conso Helper" title text, show/hide timer text, tooltips on/off, hover-to-show, lock frame (prevents dragging), show only in raid, show only when missing/low.
- **Combat**: pause updates in combat, hide frame in combat.

## Credits

Conso Helper was built from scratch, taking inspiration from **[Akkio's Consume Helper](https://github.com/prodigystudios/Akkio_Consume_Helper)** (MIT licensed) — particularly its weapon-enchant tracking concept. The buff/consumable database and UI were rewritten to prioritize a compact interface, and every item ID was cross-checked against **[OctoWoW's public database](https://octowow.st/db/)**, the authoritative source for item data on this server.

## License

MIT — see [LICENSE](LICENSE).
