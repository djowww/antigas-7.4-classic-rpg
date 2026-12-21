# Compatibility with Tibia 7.4

Antigas combines a classic cut with systems of its own. The changes below remove behaviors that CipSoft documented as introduced after 7.4. This does not certify a complete reproduction of the 2004 game, map or protocol.

## Documented corrections

| Topic | Cut applied | Official source |
| --- | --- | --- |
| Port Hope, Tiquanda and the Dark Cathedral | These areas only arrived with Tibia 7.5, so they are not in the map: the jungle west of the Kha'zeel mountains is sea, as in the 7.4 map, and their monsters, NPCs, houses and boat routes were removed. | [Tibia 7.5](https://www.tibia.com/news/?id=329&subtopic=newsarchive) |
| Furniture | The stock construction kits were turned off in this revision. Since December 8, 2026 the furniture shops sell again, as a custom system: the furniture comes in a kit that only opens inside the owner's house (see the [CHANGELOG](../CHANGELOG.md)). This does not reproduce how furniture was sold in 7.4. | [Solutions Against Cheaters](https://www.tibia.com/news/?id=327&subtopic=newsarchive) |
| Addons and travel | Addon trades and the instant travel of captains in the `BUSY` state were turned off. Greetings, the queue and normal travel to the destinations kept were preserved. | [Tibia 7.8](https://www.tibia.com/news/?id=399&subtopic=newsarchive) |
| Bank | The balance, deposit and withdraw commands of the NPCs were removed. Money exchange is still available. | [Tibia 7.9](https://www.tibia.com/news/?id=437&subtopic=newsarchive) |
| Combat | Stock wands and rods have no combat (none is in `weapons.xml`) and the ice spells (Ice Strike, Avalanche Rune and Icicle Rune) were removed. Spears and throwing stars no longer have a chance to break. | [Tibia 7.6](https://www.tibia.com/news/?id=355&subtopic=newsarchive), [Tibia 8.1](https://www.tibia.com/news/?id=643&subtopic=newsarchive), [announcement of breaking throwing weapons](https://www.tibia.com/news/?id=327&subtopic=newsarchive) |
| Client and speech | Item hotkeys are blocked in `OLD_SCHOOL` mode; text hotkeys are still available. Muting is checked before a spell is cast, and the reference settings no longer turn the message limiter off. | [Tibia 7.8](https://www.tibia.com/news/?id=399&subtopic=newsarchive), [Tibia 7.3](https://www.tibia.com/news/?id=271&subtopic=newsarchive) |
| Later monsters | 90 entries of Cyclops Drone, Cyclops Smith, Frost Dragon and Crystal Spider were removed. Species without proof of being later were not removed on assumption. | [Cyclops Drone and Smith](https://www.tibia.com/news/?id=623&subtopic=newsarchive), [Frost Dragon and Crystal Spider](https://www.tibia.com/news/?id=521&subtopic=newsarchive) |

## Custom systems

Spears do not break, and each throw moves one unit from the hand to the target tile, on a hit or a miss; you have to pick them up to keep using the same stack. This rule was not extended to throwing stars: what happened to them before the 2005 change has not been confirmed in a primary source yet.

The party does not split experience, as in 7.4: shared experience only arrived in [Tibia 8.1](https://tibia.fandom.com/wiki/Updates/8.10). The server already did not split experience; on December 18, 2026 the menu option, which only changed the icon, and the rest of the code were removed too. The party is still there to invite, lead and receive the loot notice in the Loot channel. The custom systems stay, including Market, rarity, achievements and Bestiary.

The custom systems have not used a bank since December 8, 2026 either: Market, tasks, bounty and houses pay and receive in coins (backpack or the depot of the town), and an old balance turns into coins in the depot at login. The arenas, their ticket NPC and all the custom trainers stay turned off.

## Limits of compatibility

- The official corrections listed do not certify the historical origin of the map, the spawns or the ground objects.
- The rent is weekly in the reference settings (`houseRentPeriod = "weekly"`) and comes from the depot of the house's town; after 7 warnings without payment the house is freed. The announcement of the [bank in 7.9](https://www.tibia.com/news/?id=437&subtopic=newsarchive) proves that charging the bank came later, but it does not certify the amounts or deadlines of the 7.4 rent; the weekly period and the price by size are choices of this server.
- The Explorer Society keeps its missions, requirements, storages and ranks, including Plant Collection and the other area missions.
- Throwing knives and small stones keep their existing behavior, because no earlier algorithm was documented well enough to rebuild it. Formulas and values without proof are not presented as official 7.4 numbers either.
- Full compatibility of the client and the protocol with 7.4 was not certified. The `ADDRESS` shortcuts to the destinations kept and the ids and prices of the furniture sold directly were not historically certified by these sources either.

The linked sources support the specific differences described here. They do not automatically validate the rest of the content of Antigas.
