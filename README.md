# Clualess Raid Prep

Never show up to raid short on consumables. Pick the flasks, potions, stones, food and anything else you want to
carry, set how many of each, and type `/rp` to see what you're missing. For WoW Classic Era.

## Checking

`/rp` opens a small window with every item on your list: what you have and what you want (`3/12`).

- Items are grouped by category (world buffs, key items, flasks, potions...), each under a header.
- Inside each group, missing items come first, in red; items you have enough of are greyed out below them.
- Tick **Missing only** to hide what you already have enough of (remembered).
- "+4 in bank" tells you when the rest is in your bank (after you've opened the bank this session).
- The window updates as your bags change, so you can keep it open while you shop.
- `/rp` again, the close button or Escape closes it.

## At the bank

Open your bank and, if there's anything to move, Raid Prep syncs by itself and opens its window so you see the
**Bank** bar fill. Untick **Auto** in that bar to sync only when you click **Sync** (or type `/rp bank`). A sync takes what your list is short of from the bank and stores whatever your bags hold
above the list amounts. Only items on the active list move, worn gear stays on you, and the moves go one at a time;
a bar fills as it goes ("Moving 5 of 10"), and it stops with a reason if your bags or bank are full or you close the bank.

## Picking consumables

Click **Edit** (or type `/rp edit`).

- **Add items** on the right lists about 130 Classic Era raid consumables by type: flasks, elixirs, potions,
  protection potions, food, weapon stones and oils, rogue poisons, scrolls, runes and healthstones, engineering
  and class reagents. Search by name or type, click an item to add it with a suggested amount.
- **World buffs** are at the top of the list: Rallying Cry, Warchief's Blessing, Spirit of Zandalar,
  Songflower, the three Dire Maul buffs and every Sayge's Dark Fortune. They count as there when they're on you
  ("Active") or stored in your Chronoboon Displacer ("Booned").
- **Key items** follow: Onyxia Scale Cloak, Drakefire Amulet, Hourglass Sand (Chromaggus), Aqual and Eternal Quintessence, frost wands and
  weapons for Viscidus, and a Qiraji Resonating Crystal entry that any of the five colors satisfies.
- **Nature resistance** gear for Huhuran (AQ40): the Cenarion Circle crafted pieces (Sylvan, Bramblewood,
  Sandstalker, Ironvine, Gaea's Embrace...) and nature resistance drops, by armor type plus any-class pieces. Resistance gear is level 50 and up.
- **Frost resistance** gear for Sapphiron comes last: the Glacial, Polar, Icy Scale and Icebane sets (cloth,
  leather, mail, plate) plus cloaks, necks, rings and other pieces any class can wear. Gear you're wearing counts
  ("worn").
- **Drag any item** from your bags onto your list to add something the built-in list doesn't have.
- Set amounts with **-** / **+** (Shift for steps of 5) or type them in; **x** removes an item.
- Improved Major Healthstones count as Major Healthstones.

## Lists for each raid

Click the list name in the header to switch lists, or to make a new one, rename, copy or delete one. Copy can take
a list from any of your characters.

**Use this list in** links a list to raids: entering Molten Core switches to your MC list, for example, and Raid
Helper tells you in chat if anything is missing. Each character has its own lists.

## Commands

- `/rp` (or `/raidprep`): show or hide what you're missing
- `/rp edit`: pick consumables and amounts
- `/rp list <name>`: switch to another list
- `/rp bank`: at the bank, take what's missing and store what's above your amounts
- `/rp reset`: put the window back in the middle of the screen

## Development

`lua tests/run.lua` runs the offline tests against a fake client (`tests/fake.lua`).
