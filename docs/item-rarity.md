# Equipment rarity

## Rules

Rarity gives the character small bonuses (since December 9, 2026). Each attribute is worth what its tier allows: maximum health, maximum mana and resistance from 1% to 5%; speed from +1 to +5; skills, attack and defense from +1 to +3 (half the tier, rounded up). Adding up all the equipment, a character gets at most +10% health, +10% mana, 10% resistance per element, +10 speed and +3 in each skill. Magic level never comes from rarity: it is no longer drawn, and old items that have it neither apply nor show that attribute. An item only gives its bonus in its own slot (weapon and shield in the hands, everything else where it is worn); held in a hand or in the arrow slot, it gives nothing.

Each eligible piece of equipment created by monster loot can get a rarity. The number of attributes per item matches the tier: uncommon 1, rare 2, epic 3, legendary 4 and mythic 5. Each item gets different attributes, with no repeats on the same item. The `itemRarityLootChance` setting uses a scale from 0 to 10000; the default of 1000 means 10% of the eligible equipment. The original chances of each item in the loot still apply.

| Rarity | Visual identity | Weight among items with rarity | Attributes per item |
|---|---|---:|---:|
| Uncommon | Jade; 1 mark | 50% | 1 |
| Rare | Steel blue; 2 marks | 27% | 2 |
| Epic | Lavender; 3 marks | 14% | 3 |
| Legendary | Antique gold; 4 marks | 7% | 4 |
| Mythic | Crimson; 5 marks | 2% | 5 |

- The first line keeps the main attribute of the equipment type: weapons get attack, shields defense, boots speed, jewelry a skill, and torso and legs health, mana or resistance.
- The extra attributes are drawn, without repeats, among maximum health, maximum mana, speed, resistances (physical, energy, earth, fire and ice) and skills (fist, club, sword, axe, distance, shielding, fishing and magic level). Magic level was taken out of the draw.
- The value saved in the item stays the old one; what counts in the game and shows on look is the applied value above, calculated from the tier (`Item::getRarityAppliedValue`).
- Attack and defense add the bonus to the item's native or refined attribute; wands add the bonus to their damage.
- Helmets, backpacks, ammunition and other stackable items are left out of the draw.

Equipping, removing or transforming a rare item recalculates the bonuses once; gaining or losing a level recalculates the health and mana percentages. Native effects, such as the skill of an equipped ring, are still applied and removed as usual, only once.

## How the client shows it

The `game_rarityvisuals` module marks the tiers with colors and marks on the slots of the inventory and of containers, and with effects on items on the floor. Tooltips show the full attributes. The visual effects do not change the chances or the attributes of the items.

Corpses not opened yet get a visual hint until the server confirms they were opened. This hint does not say how many items are left in the corpse.

## Saving and integration

Rarity belongs to the item instance. Attribute 39 stores the tier and the main attribute; attribute 40 stores the extra attributes in compact five-bit codes. Clones, saves and transformations keep both. Equipment saved in the old format gets its missing attributes in a deterministic way when it loads, so the next save keeps them without changing the tier or the first attribute. No rarity bonus is saved into the character's base attributes.

Opcode 127 sends the tier and all the attributes to the client. Updates of inventory slots carry the metadata in the same packet as the item, to avoid a frame without color at login; containers still receive the metadata together with their content. Requests for pages and single changes still use tokens, and old answers are dropped. Tooltips list the full attributes; borders and colors come back after dragging and are cleared when the item changes.

The current Market stores offers by type and amount and does not support instance attributes, so it refuses rare and refined items. Sales to NPCs also protect rare items from being consumed by id. Quest deliveries keep the original rule for accepting items.

## Data compatibility

Rare items keep attributes 39 and 40. A server version that does not know these attributes can lose the metadata when it loads or saves items. Changes to the format must keep both attributes. Setting `itemRarityLootChance = 0` stops new draws and keeps the rarity of existing items.
