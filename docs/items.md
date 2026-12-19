# Items: items.otb and items.xml

The server reads the items from two files in the standard OpenTibia format, the same ones Remere's Map Editor (RME), ItemEditor and OTClient understand:

- `data/items/items.otb`: binary file with the group of each item (ground, container, weapon...), the map flags (blocks movement, blocks missiles, pickupable, stackable, always on top, hangs on a wall...), the ground speed, the light and the draw order. The server id is the same as the client id (the server refuses the file if they differ). Version 3.3, the same one recorded in the header of `map.otbm`.
- `data/items/items.xml`: name, article, description and every game attribute (weight, attack, defense, armor, slot, capacity, decay, fire/energy/poison fields, skill bonuses, protections, beds, disguises...).

Until December 2, 2026 everything was in `data/items/items.srv`. The switch kept the 5,275 items with the same ids and attributes: the new server loads exactly the same values, field by field, as the old loader.

## Editing

- **Map flags, group, light and speed:** ItemEditor opening `items.otb` (with the `Tibia.dat`/`Tibia.spr` of the 7.72 client).
- **Name and attributes:** directly in `items.xml`. Each attribute is an `<attribute key="..." value="..."/>` and applies in the order it appears (`slottype` and the `absorb*` protections add up).
- **Map:** in RME, use the `items.otb` and `items.xml` of this folder with the client version of the map.

A new item has to be in both files with the same id. A truly new sprite (one the 7.72 client does not have) goes at the end of `Tibia.dat`; since server ids 5302 to 5364 already belong to retired items, the server item gets another id and uses `disguise` + `disguisetarget` pointing to the client id. That is how the task board and the reward board were made (server 5365 to 5368, client 5302 to 5305). After changing items, the Game Wiki data of the client has to be generated again.

## items.xml keys

| Key | What it does |
| --- | --- |
| `type` | `container`, `chest`, `key`, `door`, `teleport`, `bed`, `rune`, `depot`, `mailbox`, `magicfield` |
| `weight`, `containersize`, `duration`, `decayto`, `charges`, `rotateto` | weight (hundredths of an oz), slots, seconds until it decays, item it decays into, charges, item when rotated |
| `attack`, `defense`, `armor`, `range`, `hitchance`, `maxhitchance` | combat |
| `weapontype`, `ammotype`, `missileeffect`, `slottype` | weapon type, ammunition, missile effect, body slot |
| `transformequipto`, `transformdeequipto`, `changetarget`, `destroytarget`, `disguisetarget` | id changes when equipping, using and destroying, and the id shown to the client |
| `writeable`, `writeonceitemid`, `maxtextlen` | writing |
| `speedboost`, `*boost`, `absorb*`, `healthgain`/`managain`/`*ticks`, `invisible`, `manashield`, `suppressdrunk` | equipment effects |
| `field` | magic field (`fire`, `energy`, `poison`) with `damage`, `ticks`, `count` and `start` inside, in this order |
| `useevent`, `collisionevent`, `separationevent`, `distuse`, `changeuse`, `disguise`, `corpse`, `destroy`, `showduration`, `stopduration`, `allowpickupable`, `replaceable` | 7.4 behaviors with no flag in the OTB |
