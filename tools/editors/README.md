# Editors

```
tools/editors/
  map-editor/     Antigas Map Editor.exe: open it and edit data/world/map.otbm
  item-editor/    Item Editor in the browser (index.html)
```

- **Map Editor:** run `map-editor/Antigas Map Editor.exe` (Windows). It is Remere's Map Editor 3.7 with `map-editor/build/rme-3.7-antigas.patch` and the "Antigas 7.4" profile in `map-editor/data` (client item ids, 14 server tabs, monsters and NPCs). It opens `data/world/map.otbm` of this repository and reads `data/items/items.xml`; sprites come from `local/client/data/things/772`. The stock RME drops key, door and quest chest numbers when saving, so never save the map with it.
  - **Antigas > Item Editor...** edits `data/items` (items.otb + items.xml) inside the editor.
  - **Antigas > Walk simulator** (F12) walks a character with the server's stairs, holes, ladders, ropes and teleports and shows what blocks it.
- **Item Editor (browser):** open `item-editor/index.html` in Chrome or Edge, pick `data/items` and the folder with `Tibia.dat`/`Tibia.spr`.

Maintainers: `map-editor/build/build-rme-windows.sh` rebuilds the exe, `map-editor/build/build-rme-profile.py` rebuilds the profile.

Full guide (Portuguese): [docs/dev-tools.md](../../docs/dev-tools.md).
