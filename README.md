# CraftCheck

**Version 1.3.2** — a recipe inventory checker for Final Fantasy XI on
[Windower 4](https://www.windower.net/).

Tell CraftCheck what you want to synth and it checks everything you own —
inventory, Mog Safe, Storage, Locker, Satchel, Sack, Case, and Wardrobes —
then reports what you have, what you're missing, and how many you can make
right now. It ships with a bundled database of recipes across all crafts, and
you can add your own.

## Install

1. Copy this folder into your Windower `addons` folder, named `craftcheck`
   (so the addon file is `Windower/addons/craftcheck/craftcheck.lua`, with
   `data/` and `skins/` beside it).
2. In game: `//lua load craftcheck`
3. To load it every time, add `lua load craftcheck` to your Windower
   auto-load / `init.txt`.

## Usage

Commands are `//cc` (or `//craftcheck`). Partial recipe names work — if a
partial name matches more than one recipe, CraftCheck lists the matches.

| Command | What it does |
|---|---|
| `//cc <recipe> [count]` | Check one recipe (default count 1): have / need per ingredient, what's missing, and how many you can make |
| `//cc list` | How many recipes are loaded |
| `//cc track <recipe> [count]` | Show a live on-screen panel for a recipe that updates as your inventory changes (drag it to move it) |
| `//cc untrack` | Hide the tracking panel |
| `//cc add <name> = item xN, item xN` | Add or replace a custom recipe |
| `//cc del <name>` | Delete a custom recipe |
| `//cc skin <name>` | Switch the tracking panel skin: `default`, `ffxi`, `xiv`, or `ff1` |
| `//cc help` | Command list in chat |

Examples:

```
//cc cursed schaller
//cc voodoo schaller 3
//cc track cursed schaller 2
//cc add my recipe = Fire Crystal x1, Gold Ingot x2
```

## Recipes

- `data/allrecipes.lua` — the bundled recipe database (all crafts). Don't
  edit this by hand; updates will overwrite it.
- `data/recipes.lua` — your custom recipes. Anything here overrides a
  bundled recipe with the same name. Edit it by hand or with `//cc add` /
  `//cc del` in game; changes made in game are saved back to this file.

Ingredient names can be the full item name or the short name, and matching is
case-insensitive.

## Notes

- Counts are totals across every accessible bag, so ingredients sitting in
  Storage or a Wardrobe still count.
- The tracking panel refreshes about once a second while it's shown.
