# Editors: map and items

Two ready-to-use tools to edit the world of Antigas 7.4 without assembling anything by hand. Both work directly on the repository files (`data/world/map.otbm`, `data/items/items.otb` and `data/items/items.xml`), so the result goes into a pull request like any other change.

| Tool | What for | Where |
| --- | --- | --- |
| Map Editor (Remere's Map Editor 3.7 with a patch and the "Antigas 7.4" profile) | Map, spawns, houses, walk simulator | [`tools/editors/map-editor/`](../tools/editors/map-editor/) |
| Item Editor (a window of the Map Editor and a browser page) | Flags of `items.otb` and attributes of `items.xml`, with sprites and checks | [`tools/editors/item-editor/`](../tools/editors/item-editor/) |

The sprites come from the `Tibia.dat`/`Tibia.spr` of the project's 7.72 client, which are not in Git. If you already run the local package, you have both in `local/client/data/things/772`, which is where the Map Editor looks for them; if they are not there, it asks for the folder the first time.

## Map Editor (RME)

It is ready in `tools/editors/map-editor/`, with nothing to install:

```
tools/editors/
  map-editor/
    Antigas Map Editor.exe   the editor (RME 3.7 with the Antigas patch)
    data/                    "Antigas 7.4" profile: clients.xml, menubar.xml and antigas/ (brushes, palettes, creatures)
    rme-default.cfg          sprite folder (local/client/data/things/772)
    build/                   patch, build script and profile generator (maintainers)
  item-editor/               Item Editor in the browser
```

Open **`Antigas Map Editor.exe`**: it opens the repository's `data/world/map.otbm` right away, with `spawns.xml` and `houses.xml`, and saving writes over the same files. It reads the server's `data/items/items.xml` directly, so there is no copy to keep in sync. The first time, it creates `rme.cfg` from `rme-default.cfg` (`rme.cfg` and the `data/user` folder stay out of Git).

It works in folders with accents (`C:\Users\Usuário`), because the exe runs with the Windows UTF-8 code page (Windows 10 1903 or newer).

### Why a patched RME

The official RME 3.7 opens the map, but **loses data when saving**:

- the numbers of keys, locks, quest doors, level doors and quest chests (OTBM attributes 23 to 28, about 540 on the map);
- the content of quest chests disguised as a hole or a loose board (2555, 2556);
- the spawn of the Oracle, which has radius 0;
- the NPCs whose file has a monster name (`beholder.npc`, `cobra.npc`), which turn into monsters.

`Antigas Map Editor.exe` is RME 3.7 with [`build/rme-3.7-antigas.patch`](../tools/editors/map-editor/build/rme-3.7-antigas.patch): it keeps all of that, shows the numbers in the item tooltip and in the properties window ("Antigas" section), and replaces the File, Floor and About menus with the **Antigas** menu (the + and - keys change the floor, [ and ] the brush size). The interface looks like the client: grey stone, miniwindow titles, item slots on the brushes, dark menu and status bar. The map fills the whole area, with no tab and no scroll bars (move with the arrows, Ctrl+drag, the middle mouse button or the minimap), and it opens at the temple of the first town. Around it is the workbench: the **tool strip on the left** (select/draw mode, border, eraser, PZ/no-PvP/no-logout/PvP zones, doors and windows); the **options bar on top** (brush shape and size, Show buttons for the grid, creatures, spawns, houses, zones and tooltips, a **Find** box that opens the brush search with the text already typed, and a **Go to** box that takes `x, y, z`); the **side panel on the right** with the minimap (a click goes to the place, dragging moves, the wheel zooms the minimap; next to it, the floor, the map zoom and Go to temple), the palette (tabs as buttons, a **Recent** row with the last brushes used, the tileset list with a name filter in the icon views) and the sheet of the tile under the mouse (ground, items, zone and house); and the **favorites bar** over the map, which shows the RME shortcuts 1 to 0 (a click uses one, a right-click or Ctrl+number saves the current brush, or the position in selection mode). The palette draws every brush in a single window and the map is read in several threads (tiles and items come from the mimalloc allocator), so the editor opens with the whole map in about 2.5 seconds. **Antigas** menu: **Save map** (Ctrl+S, writes `data/world/map.otbm`), **Reload data** (F5), **Preferences...**, **Item Editor...**, which opens the item editor inside RME (items in a sprite grid or a list, with search and categories; a sheet with a preview of the game's "You see..."; fields for name, description, attack, defense, armor, weight and slot and the other attributes of `items.xml`; group, stack order, speed, light and the `items.otb` flags as buttons; a "Not saved" list with Revert per item, "New item based on this", a built-in Check and Save, Ctrl+S, writing both server files), and **Item Editor in the browser**, which opens the browser page. **Do not save the map with the official RME.**

To build the exe again, on Linux or WSL with MinGW-w64, run `tools/editors/map-editor/build/build-rme-windows.sh`: it builds the libraries and RME with the patch and replaces `Antigas Map Editor.exe`.

Test run: opening and saving the whole map keeps every attribute (keys, doors, chests, texts, action and unique ids, depots, house doors) and the content of the chests. The only things that change in the file are the ones the server already ignores: ground hidden under another ground (the server keeps only the last one), empty tiles, monster names in lowercase in `spawns.xml` and the recalculated `size` of the houses.

### What the "Antigas 7.4" profile changes

- **Ids:** this server uses the client ids (gold coin 3031), and RME 7.60 uses the old TFS ids (gold coin 2148). Every ground, border, wall and doodad brush of RME was translated to the client ids; the few 7.60 items that 7.4 does not have were removed.
- **Walk simulator (Antigas > Walk simulator, F12):** puts a character in the middle of the screen and opens a simulator panel: walk with the arrows and/or W A S D (pick in the panel; diagonals Q E Z C or numpad 7/9/1/3), following the server's rules: blocking items, the stairs and holes of `data/movements/scripts/others/floorchange.lua`, ladders and sewer grates (`teleporters.lua`), rope (`rope.lua`), shovel and pick holes (`shovel.lua`, `pick.lua`) and the map's teleports. Space uses a ladder, rope, sewer grate or hole, Home takes the character to the tile under the mouse, Insert or the box in the panel turns ghost mode on, and Esc or "Stop simulator" leaves. While the simulator runs, the one-letter shortcuts of RME are off. If the middle of the screen has nowhere to stand (sea), it starts at the temple of the first town. The status bar shows the position and what blocked the way, with "PROBLEM:" when stairs, a hole or a teleport lead to a place without ground or that is blocked. Closed doors open and show the key, quest or level they ask for. It reads the scripts directly from the repository's `data` folder.
- **Quests (last tab of the palette):** lists everything that gives a reward when a player clicks it: the quest chests of the map (any item with the quest number, attribute 28, opened by `data/actions/scripts/others/chests.lua`), the hiding spots of the exploration chests (`data/custom/exploration/lib.lua`) and the daily rewards boards (`data/custom/dailyrewards/lib.lua`). Each row shows the reward with its sprite, the quest name and region from the Quest Log (`data/custom/questlog/catalog.lua`), the position and the quest number; a search box (name, reward, region, number or `x, y, z`) and the buttons All, Quest chests, Scripts and Problems filter it. A click goes there and selects the chest; a double click (or Properties) opens its properties to change the quest number or the reward, and the list reads the map again. While the tab is open the map marks them: gold quest chest, blue exploration spot, green daily board, red problem. **Problems** are chests that are empty, that hold a retired item (`data/items/retired-items.json`, the server drops it) or whose item has no `chests.lua` action. Refresh reads the map and the scripts again after editing.
- **Leaner tabs:** the ~40 tabs of the RME 7.60 profile became 14 tabs for the server, with brushes and items together: Grounds (every ground), Borders (only borders: the loose ones first, then the grounds drawn as a border), Walls, doors and roofs, Stairs and holes, Nature, Exterior, Interior, Fields and splashes, Corpses, Weapons, Equipment, Containers, Runes, and Tools and other items. No server item is left out of a tab (tested).
- **Monsters and NPCs:** the **Monsters** palette comes from `data/monster` (164 names, with outfit) and the **NPCs** palette from `data/npc` (file name, as in `spawns.xml`).
- **Disguises:** an item with `disguise` shows the way the player sees it, with the sprite of its `disguisetarget` (mountain 1099 shows as 1128, task board 5365 as 5302). The profile file is only for the editor; the server still reads `data/items/items.otb`.
- **Spawn marker:** a mystic flame (item 1959); RME used item 1507, which is a wall in 7.4.
- **Format:** the map stays in OTBM 2 with item header 3.3, as it was already saved.

### Updating the profile (maintainers)

After adding monsters or NPCs or changing `items.otb`/`items.xml` (new items only reach the palettes this way), rebuild the profile:

```sh
python3 tools/editors/map-editor/build/build-rme-profile.py --rme-data <RME 3.7>/data/760
```

## Item Editor

In the Map Editor, **Antigas > Item Editor...** opens the item editor in a window of RME itself, already pointed at `data/items`. The browser version is still in **Antigas > Item Editor in the browser**, or open `tools/editors/item-editor/index.html` in Chrome or Edge (it runs straight from the disk, with no server and nothing to install).

1. **Open data/items** and pick the repository's `data/items` folder.
2. **Open client sprites** and pick the folder with `Tibia.dat` and `Tibia.spr`.
3. Edit and click **Save**: both files are written back to the folder. In other browsers, or when opened through the **Files…** button, they are downloaded for you to copy.

What it does:

- **List** with sprites, search by id or name and filters (changed, with problems, server-only items). Retired items (`retired-items.json`) are hidden by default.
- **Game data (`items.xml`):** article, name and attributes, with suggestions of the keys the server understands, magic fields (`field`) with their inner values, and a link to the target item of `decayto`, `transformequipto`, `disguisetarget` and the like.
- **Map flags (`items.otb`):** group, map flags, ground speed, light and stack order. A flag that differs from what `Tibia.dat` says shows in orange, and **Copy flags from Tibia.dat** copies the client's.
- **New item based on this:** creates a new server item with the next free id, the data of the chosen item and its sprite through `disguise` + `disguisetarget` (the server requires the server id to match the client id, so a new item without a new sprite always goes this way).
- **Problems:** checks duplicated ids, items that are only in one of the two files, references to items that do not exist, an invalid `type`, unknown keys, items with no sprite and no disguise, containers without `containersize`, pickupable items without weight and walkable ground without speed.
- **Same format:** opening and saving without changes writes both files byte for byte the same, so `git diff` only shows what was edited.

A truly new sprite (one the client does not have) still goes through `Tibia.dat`; see [Items](items.md).
