# Antigas systems

This guide describes how the custom systems of Antigas - 7.4 classic rpg behave. Their windows depend on the matching modules of the official client and on the server's own protocol extensions.

## Where each system lives

Each custom system lives in a folder `data/custom/<system>/`: `lib.lua` holds the rules and is loaded by [`data/custom/init.lua`](../data/custom/init.lua); `creature.lua`, `action.lua`, `globalevent.lua` and `talkaction.lua` are the scripts the server's XML files register. The TFS folders (`data/actions`, `data/creaturescripts`, `data/globalevents`...) only keep the 7.4 scripts. When a system has a window in the client, server and client talk through an extended opcode of its own.

| System | Server | Client (`client/modules/`) | Opcode |
| --- | --- | --- | --- |
| Market | `market/` | `game_market_antigas` | 202 |
| Store | `store/` | `game_shop` | 201 |
| Achievements (Trophy Hall) | `achievements/` (`deeds.lua`: halls II to XII) | `game_achievements` | 126 |
| Bestiary and Game Wiki | `bestiary/` | `game_wiki` | 124 |
| Quest journal | `questlog/` | `game_questlog` | 125 |
| Rarity | `rarity/` and [`src/groundrarity.cpp`](../src/groundrarity.cpp) | `game_inventory`, `game_rarityvisuals` and `game_groundrarity` | 127 and 129 |
| Loot channel | `loot/` and [`src/loot.cpp`](../src/loot.cpp) | `game_loot` | 128 |
| NPC shop at the counter | [`src/npctrade.cpp`](../src/npctrade.cpp) | `game_npcshop` | 130 |
| Food and regeneration in the Skills window | `regenstatus/` | `game_skills` | 131 |
| Exploration chests | `exploration/` | `game_exploration` | 132 |
| GM commands (`!commands`, `/ghost`) | `gmtools/` | `game_gmcommands` and `game_walking` | 134 and 133 |
| GM Island (staff: `/gmisland`, teleports to every hunt and quest chest, each with a sign) | `gmisland/` and the island in `data/world/map.otbm` (x 33570-33660, y 31270-31375) | `game_gmisland` | 147 |
| Bot detection | `botdetector/` | `game_humancheck` and `game_botinspect` | 138 and 135 |
| Guardian (launcher session) | `guardian/` | `game_guardian` | 136 |
| Houses | `houses/` | `game_houses` | 137 |
| Info window | `infopanel/` | `game_info` | 139 |
| Task board and Bounty Hunter | `taskboard/` and `bounty/` | `game_taskboard` | 140 |
| Tournament Camp and the training grounds of the towns | `camp/` | `game_camptraining` | 141 |
| Daily rewards | `dailyrewards/` | `game_dailyrewards` | 142 |
| Furniture kits | `furniture/` | `game_furniture` | 143 |
| Guilds | `guilds/` and [`src/guild.cpp`](../src/guild.cpp) | `game_guilds` (window, 144) and `game_guildemblem` (emblem beside the name, 145) | 144 and 145 |
| Loot, experience and supply analyzers | [`data/lib/core/analyzersLib.lua`](../data/lib/core/analyzersLib.lua) | `game_analyzers` and `game_lootstatistics`, from the base client (outside this repository) | 120 to 123 |

Server-only systems, with no window of their own:

- `economy/`: purchases and coin exchanges save the item and the balance together, safe against crashes.
- `globalboost/`: `/globalboost` (GOD) raises experience, skill or magic gain for a few hours.
- `onlinebonus/`: +0.2% experience and skill for each hour online without a break, up to 5%.
- `huntrules/`: hunting night (+25% experience from 19:00 to 05:00 game time) and fatigue per creature.
- `cityguards/`: the guards attack monsters inside the towns.
- `citylights/`: the town lights turn on at dusk and stay on until dawn.
- `charmanage/`: the **Rename** and **Delete** buttons of the character list. The client sends the request with the login packet (marker `ACM1` in [`src/protocollogin.cpp`](../src/protocollogin.cpp)); after the password check the login server calls the Lua function `onLoginCharacterAction` and answers with the new character list or the reason. The character has to be logged out. The first name change of an account is free (`freerename_<account id>` in `server_config`); after that each change uses up one **name change scroll** (5140, sold in the Store) kept by that character, in its inventory or a depot. A house owner, a guild leader or a character with open Market offers cannot be deleted. A deleted character keeps its row with `deletion` and `deleted` set, so staff can bring it back, but its name becomes `#<id> <name>` and is free again.
- `networkguard/`: the `/netguard` command of the [network guard](#network-guard), the protection of the login and game ports against connection floods.
- `helptutor/`: the **Antigas Tutor** answers the Help channel: it looks for known words in the message (English, Portuguese or Spanish) and answers the best topic with a short orange line in Help, addressed to the player, plus the full answer in a red private message. The answer comes in the language of the message (a lone game word like "boat" keeps the language the player used before; English when nothing tells it). The Portuguese and Spanish texts are in `translations.lua`, by the first key of each topic: change them together with the English text in `lib.lua`. They are saved in UTF-8 and sent in Latin-1, the encoding of the client. Longer sentences that ask nothing and report no problem are chat and get no answer, words also used in chat ("light", "level") count only in questions, and a trade offer is pointed to the Trade channel. "Where can I find" a creature or an item of the server is answered with the Hunting Guide or the Itempedia, and a word with one typing mistake is still understood. A topic answered in Help in the last 30 seconds gets a shorter line there, a question with no known word gets only a private list of topics (at most once every 10 minutes), and normal chat and thanks get no answer. Only players with the Help channel open are answered there. Players can also ask the tutor in private (one question every 10 seconds): `Game::playerSpeakTo` in [`src/game.cpp`](../src/game.cpp) hands private messages to names that are not players to the Lua function `onPrivateToNonPlayer`, and `Game::playerOpenPrivateChannel` accepts `HELP_TUTOR_NAME`, so "Message to" opens the conversation. Help has a cooldown of 1 minute per character, with the notice in the language of the player; tutors and staff are exempt, and the tutor answers them only when they clearly ask something (a question mark, a question word at the start or a single word), so it stays quiet when they answer a player.
- `books/`: counts the books read for the Bookworm achievement.
- `maptiles/`: teleports and storage marks of map tiles, by movement id.
- `server/`: automatic save every 5 minutes and a database connection kept alive.

## Market

The Market lets you create buy and sell offers in **Gold** or **Antigas Coins**. An offer reserves the items or the currency it needs and can be traded in parts. Cancellations and trades create pending deliveries, which the character collects in the Market window.

The history records purchases, sales and cancellations together with the system's operations. A partial collection keeps the pending balance; a full collection records the delivery as collected. There is no bank, as in 7.4: offers are paid with the coins carried in the backpack, and Gold (in crystal, platinum and gold coins), items and Antigas Coins are delivered to the depot of the character's town. The Market only answers inside a protection zone.

The catalog has a filter for your own items and the best prices of the active offers per currency. These values show the offers available, never mix Gold and Antigas Coins and do not guarantee that a trade will close at that price.

Offers stand for an item type and an amount. Rare or refined equipment is refused, because it carries individual attributes this format does not keep. Containers, fluid containers, doors, fields, splashes and items with an action id or unique id are refused too, because they cannot be rebuilt from the id and the amount alone. Combat wands and rods are blocked for new offers; the fishing rod is still allowed.

Each character has at most 15 active offers, and an offer reserves at most 100,000,000 Gold or 10,000 Antigas Coins. A character whose town is Rookgaard (no depot) keeps the deliveries reserved until reaching the mainland.

The client uses its own module [`game_market_antigas`](../client/modules/game_market_antigas/) (opcode 202); OTClient's `game_market` speaks the protocol of the official Market, which this server does not have. The currencies are the gold coin (3031, exchanged into platinum 3035 and crystal 3043) and the Antigas Coin (5130). The tables `market_offers`, `market_claims`, `market_requests` and `market_history` are in [`local/schema.sql`](../local/schema.sql).

References: [`market/creature.lua`](../data/custom/market/creature.lua) and [`economy/lib.lua`](../data/custom/economy/lib.lua).

## Store

The Store sells convenience, cosmetic and house items for premium points; nothing in it makes a character stronger. It opens from the client, only inside a protection zone.

- **Points** belong to the account (`premium_points` in `accounts`). Using an Antigas Coin (5130) adds 1 point, and the Store's buy button opens the [site](https://tibia74.tech/coins.php). Antigas Coins are also a currency of the Market.
- **Categories:** Premium Points (Antigas Ticket and Antigas Coin), Utilities (rope, shovel, pick, machete, scythe, fishing rod, bucket, watch, torches, farm and kitchen tools, parcel, label, letter and brown mushrooms), Backpacks (only the colour changes: they hold what the plain bag or backpack holds), Music and Toys, and House (pictures and the dustbin, blackboard, mailbox and home depot kits; see [houses and furniture](#houses-and-furniture)).
- **Purchases** save the points and the item together, or neither. Without room or capacity for the item, nothing is charged. The window also shows the purchase history.

Reference: [`store/creature.lua`](../data/custom/store/creature.lua).

## Task board and Bounty Hunter

A task board hangs in every depot (Thais, Carlin, Kazordoon, Ab'Dendriel, both depots of Venore, Edron, Darashia and Ankrahmun; in Ab'Dendriel it is a sign) and sparkles blue every 3 seconds. Using it opens the **Task board** window.

- The board draws 3 hunting tasks for the character's level range: Novice (1 to 19), Adept (20 to 39), Expert (40 to 69) or Master (70 and up). Each task asks for 15 to 60 kills of one monster, and the task just finished is never drawn again right away.
- Taking or dropping a task needs the character within 3 tiles of a board. There is one task at a time, and dropping it loses the progress.
- Up to 3 tasks are paid per character per day. The day turns at 06:00 server time, with the server save.
- The reward is paid on the last kill: gold worth 12% of the base experience of the monsters asked (rounded to 50), in coins to the bags, and experience worth 50% of it (rounded to 100). Coins that do not fit go to the depot of the home town.
- The third task of the day adds a ring or amulet, drawn from a list per level range. It goes to the backpack, never straight to the ring or necklace slot, or to the depot when there is no room.
- Each monster counts once, for the first character that has it as the task. A monster a town guard has hit does not count (see [city guards](#city-guards)).
- The first task of the day also fills the gold seal of the [daily rewards](#daily-rewards).

The **Bounty Hunter** tab of the same window shows the 9 biggest bounties on player killers, online or offline, with their outfit. Each unjustified kill takes 100 gold per level of the killer from the money they carry (as much as they have; there is no bank) and puts it on their head. Whoever kills them (last hit or most damage; a summon counts for its owner) collects the whole bounty into the backpack, and what does not fit goes to the depot; the server announces it to everyone. A character on the same connection as the wanted one cannot collect it, so the bounty stays. The gold only changes hands: no new gold is created.

References: [`taskboard/lib.lua`](../data/custom/taskboard/lib.lua), [`bounty/lib.lua`](../data/custom/bounty/lib.lua) and [`bounty/creature.lua`](../data/custom/bounty/creature.lua).

## Daily rewards

A reward board hangs next to the task board in every depot. Each day it has three seals, claimed at the board (within 3 tiles), and each one pays its reward when claimed:

| Level range | Bronze: come to a reward board | Silver: earn experience hunting | Gold: finish a task of the task board |
| --- | --- | --- | --- |
| Novice (1 to 19) | 30 gold coins and 3 brown mushrooms | 2,000 experience: 1 mana fluid and 50 gold coins | ultimate healing rune with 1 charge and 1 platinum coin |
| Adept (20 to 39) | 50 gold coins and 5 brown mushrooms | 20,000 experience: 3 mana fluids and 1 platinum coin | ultimate healing rune with 2 charges and 3 platinum coins |
| Expert (40 to 69) | 100 gold coins and 10 brown mushrooms | 60,000 experience: 5 mana fluids and 3 platinum coins | ultimate healing rune with 3 charges and 5 platinum coins |
| Master (70 and up) | 2 platinum coins and 15 brown mushrooms | 150,000 experience: 8 mana fluids and 5 platinum coins | ultimate healing rune with 5 charges and 10 platinum coins |

A day with the three seals claimed counts for the **weekly chest**. After 7 such days, not necessarily in a row, the chest gives 5, 10, 20 or 30 platinum coins by level range and a ring or amulet of the task board's list.

- The level ranges and the day are the task board's: the day turns at 06:00 server time.
- Each seal pays once a day per connection (IP): other characters and accounts on the same connection see it as claimed, so extra accounts cannot farm the board.
- The board sparkles green only for characters that have a seal ready.
- Rewards go to the bags; what does not fit goes to the depot.

Reference: [`dailyrewards/lib.lua`](../data/custom/dailyrewards/lib.lua).

## Houses and furniture

Houses have no "!" commands. The right-click menu of a house door offers **Buy house** and **Leave house**, and the **Houses** window of the client lists the houses of each town with price, weekly rent, size, beds and owner.

- **Buying:** stand within 5 tiles of a door of the house. The price is 400 gold per tile, paid with the money you carry, and it includes the first week. A character owns at most one house and needs a premium account (the official server makes every account premium with `freePremium = true`).
- **Rent:** from the second week on, the weekly rent (a quarter of the monthly rent in `houses.xml`) is taken from the depot of the house's town. When it is missing, a warning letter arrives in that depot once a day, and after 7 warnings the house is freed. Paying clears the warnings.
- **Moving out:** with Leave house, or when the house is lost, the items inside go to the owner's depot.
- **Transfer:** the house changes owner when a house transfer document is traded.

The furniture shops of the towns sell furniture as light **kits**. A kit only becomes furniture inside a house, used by its owner or a subowner: lying on the floor it is built where it lies, and from a bag it is built on the tile the character faces. Kits never go on the floor outside a house, not even inside a bag lying on the street, and built furniture stays inside the house. The owner and subowners turn kit furniture back into its kit with **Wrap** on the right-click menu. Furniture that blocks the way must leave the doors free, and kits cannot go on stairs, holes or ladders. When the house changes hands, the kit furniture goes to the owner's depot as kits; furniture placed by the map stays with the house. The Store sells the dustbin, blackboard, mailbox and home depot kits; the home depot opens the depot of the house's town.

References: [`houses/lib.lua`](../data/custom/houses/lib.lua), [`furniture/lib.lua`](../data/custom/furniture/lib.lua) and `House::transferToDepot` in [`src/house.cpp`](../src/house.cpp).

## Tournament Camp and training grounds

The Tournament Camp, north of Thais and west of the road to the north gate, has training dummies (Target Dummy, Sparring Dummy and Archery Target), three archery lanes and straw mats around a fire. Carlin, Kazordoon, Ab'Dendriel, Venore, Edron, Darashia and Ankrahmun have a training ground with the same ring of straw mats, a flag and a sign, but no dummies, because the town guards attack every monster.

- **Online,** the dummies only measure damage: they give no skill, never die and report every hit to the attacker ("Damage test" in the client).
- **Offline,** skills are trained: use a straw mat, pick sword, axe, club, distance or magic level, and log out there. While the character is away, the picked skill and shielding advance at half the pace of hitting a monster every turn (magic level at half the mana the character would regenerate).
- Offline training is paid from the **rest reserve**, which fills while you play: 1 hour for every 2 hours online, up to 12 hours. A new character starts with 2 hours.
- You cannot rest right after attacking a player, with enemies around or with an empty reserve. Rests shorter than a minute are not reported; longer ones show the progress on login and in the Server Log.

Reference: [`camp/lib.lua`](../data/custom/camp/lib.lua).

## Guilds

The shield icon of the icon bar (next to Achievements) opens the **Guilds** window. Anyone can search the existing guilds, see their crest, level and leader, and apply to the ones that are recruiting. Founding a guild takes level 20 and 10,000 gold carried, inside a protection zone.

- **Ranks:** Leader, Officer, Soldier and Recruit. Officers accept applications, invite players, promote up to Soldier and remove Soldiers and Recruits. Only the Leader changes the crest, the name, the dues, the salaries and the leadership.
- **Crest and name:** the Leader picks the shield, the background, the emblem and three colours, the motto, and whether the group shows as a Guild, Family, Order or Clan. A new name shows on the characters after the next server save.
- **Members:** the list shows rank, level, vocation, salary, donations and the **region** of the members who are online (the nearest town, never the exact spot).
- **Fund:** members donate carried gold in a protection zone, and the guild may charge weekly dues. Every Sunday at the server save the dues come in (carried coins first, then the depot of the home town; a member who was offline pays at the next login), the salaries of Officers and Soldiers go to their depots, and the share the Leader picked (10% to 50% of what is left) buys guild experience at 1 gold for 1 XP. If the fund cannot pay every salary, all are cut alike and no XP is bought that week. Three missed dues turn a member into a Recruit. A salary that was still waiting is never lost: a member who leaves or is removed gets it in the depot (table `guild_owed` holds it until the next login), and the salary of a deleted character goes back to the fund.
- **Levels:** level N to N+1 costs N x 100,000 XP, up to level 40. A guild starts with 10 member slots and each level opens 2 more.
- **Passive bonuses,** one every 4 levels, for every member: 4 regeneration +5%, 8 capacity +5%, 12 experience +2%, 16 food lasts 10% longer, 20 5% less loss on death, 24 skill and magic level training +3%, 28 +3% gold in monster loot, 32 experience +4%, 36 +5 speed, 40 golden crest frame and regeneration +10%.
- **No skull between members:** attacking or killing a member of the same guild gives no skull and no unjustified kill. The damage is dealt as usual.
- **Emblem beside the name:** everyone sees a small banner next to the characters of a guild, gold for the viewer's own guild and silver for the others; the Leader's is larger, purple and crowned. The server decides it in `Player::getGuildEmblem` and sends it with each new creature; later changes go through opcode 145. The party shields use the same place: yellow for the leader, blue for the members, half white for an invitation and grey for players of another party.
- The **Fief** tab is reserved for the future capture of towns.

References: [`guilds/lib.lua`](../data/custom/guilds/lib.lua), `Guild::setLevel` in [`src/guild.cpp`](../src/guild.cpp) and `Player::isAttackJustified` in [`src/player.cpp`](../src/player.cpp).

## City guards

The guards of the towns attack monsters that come into town, so monsters cannot be lured there. There are 10 guards from the original map (Rookgaard, Thais, Carlin, Ab'Dendriel, Edron and Kazordoon) and 7 City Guards added in Thais, Carlin and Venore; Darashia and Ankrahmun have none.

- A guard hits the closest monster within 7 tiles east-west and 5 tiles north-south that it can see, every 2 seconds, for 3% to 5% of the monster's maximum health (at least 10), ignoring armor.
- Guards never attack players, player summons or NPCs, nor monsters on protection zones or monsters that spawn within 12 tiles of the guard (the ones that live there).
- A monster a guard has hit was lured into town: it drops no loot and counts for no task, Bestiary entry or achievement.

Reference: [`cityguards/lib.lua`](../data/custom/cityguards/lib.lua).

## Achievements

Achievements follow goals of the character and keep their progress and rewards in persistent storages. The server counts the progress, the milestones and the prizes; the client shows the progress and asks for the reward.

The panel highlights goals that are close and rewards that are pending. When a goal is reached, the right to the prize is recorded before the delivery is tried. If capacity or room is missing, the reward stays pending to be claimed later. Asking again never delivers a prize already received.

The deeds of halls IV to XII (`deeds.lua`, 108 of one tier each) only give the trophy. Most read what other systems already keep (Bestiary kills, quest and chest storages, the raid bits, the counters of halls II and III); their account record is `achdeedb_<account id>` in `server_config`, apart from the record of halls II and III because the column holds 256 characters. Clients send `rooms = 12` to receive them; older clients only get halls I to III.

Every completed achievement gives a title (`titles.lua`). The player wears one, or none, chosen in **Title** in the Trophy Hall; the choice is kept per character in storage 17811 and shows on look, after the name. A title is the name of the achievement, or the `title` of the deed when the name does not read as a title. The client sends `setTitle` with the id of the achievement, and the server only accepts completed ones.

References: [`achievements/lib.lua`](../data/custom/achievements/lib.lua), [`achievements/titles.lua`](../data/custom/achievements/titles.lua) and [`achievements/creature.lua`](../data/custom/achievements/creature.lua).

## Bestiary

The Bestiary keeps kill counters per monster and character. The data is kept on the server and sent to the client to show the catalog and the progress. Monsters summoned by players do not count.

The catalog lists only creatures with enough spawns on the map: one that needs more than 100 hours of nonstop hunting for the 1,000 kills stays out, like the Black Knight, and so do bosses and creatures that only come in raids.

Each completed Bestiary entry gives a permanent bonus of **0.2% experience**. The server controls the counters and the total of completed entries.

In the client, the Bestiary is a tab of the **Game Wiki** (Wiki button of the inventory), next to the Itempedia and the Hunting Guide. The data of these tabs is generated from the server files by a maintainer script (outside the repository): locations from `spawns.xml`, the monsters' loot, item attributes from `items.otb`/`items.xml` and what the NPCs buy and sell. It is generated again after changes to spawns, monsters, items or NPCs.

The Hunting Guide shows three places at a time, each with a picture of the map where the creature lives (`client/data/images/huntguide/<x>-<y>-<z>.png`, drawn by a maintainer script from `map.otbm` and `spawns.xml`; a place without a picture shows the creature on a dark background). The **Show the way** button draws a trail from the nearest temple to the place, drawn only by the player's own client (`client/modules/game_wiki/huntroute.lua`). Gold steps are attached to the map tiles around the player, the minimap (`gamelib/ui/uiminimap.lua`, `updateRouteFlags`) shows dots along the way and a ring around each stair, hole, ladder, rope spot, lever or travel NPC, and a message says what to do there (for a boat: whom to talk to, the word to say and the price). The routes are in `client/modules/game_wiki/data/routes.lua`, made by a maintainer script (outside the repository) that searches the server map with the same floor changes as `floorchange.lua`, `teleporters.lua` and the rope, shovel and pick scripts, plus the travel NPCs; it runs again after map, NPC or Hunting Guide changes. Places only opened by a quest or puzzle get a trail up to where the way is blocked, or none.

References: [`bestiary/lib.lua`](../data/custom/bestiary/lib.lua) and [`bestiary/creature.lua`](../data/custom/bestiary/creature.lua).

## Quest journal

The journal follows what the character has discovered. Lists, search, filters and details only include known quests and steps that were accepted or finished; the server filters the answers before sending them to the client.

The catalog reads the existing states of the quests. A mission with no sign of a start may show up only once its end is recorded. The notes show the known progress, and specific rewards only show when the records tell which item was received.

The journal organizes the information for the player without replacing the original scripts of NPCs, missions and rewards.

References: [`questlog/journal.lua`](../data/custom/questlog/journal.lua), [`questlog/catalog.lua`](../data/custom/questlog/catalog.lua) and [`questlog/creature.lua`](../data/custom/questlog/creature.lua).

## Equipment rarity

Eligible equipment dropped by monsters can get a rarity and extra attributes. There are five tiers: **uncommon, rare, epic, legendary and mythic**. The rarity belongs to that copy of the item and stays with it when it is saved or transformed.

The client uses borders, colors and tooltips to show the attributes. The visual marks show in the inventory, in open containers and on items on the floor. The trading systems protect items with individual attributes from trades that would lose that data.

See [equipment rarity](item-rarity.md) for the weights, bonuses, eligible items and how it is saved.

## Loot

The **Loot** channel opens when you log in and can be opened again from the channel list. Each kill sends a message to the owner of the loot and to the members of the party at that moment. Item names follow the rarity of each copy, so items of the same type can have different colors.

Drops with rarity also show an effect and animated text to the receivers who can see the corpse. The color of the notice matches the highest rarity found.

References: [`src/loot.cpp`](../src/loot.cpp) and [`loot/chatchannel.lua`](../data/custom/loot/chatchannel.lua).

## Exploration chests

Each region has a hidden chest: Thais, Carlin, Kazordoon, Ab'Dendriel, Edron, Darashia, Venore, Ankrahmun and Rookgaard. Every time the server starts, the chest of each region is placed at one of a few possible hiding spots, in corners off the beaten path and away from houses and protected areas.

When opening a chest, the player picks one of three prizes in the **Exploration** window:

- **Gold:** 0.4% of the character's total experience.
- **Mana:** +0.2% maximum mana and extra mana regeneration.
- **Life:** +0.3% maximum health and extra health regeneration.

Each chest can be taken only once per character, and the attribute bonuses stay after logging out and in again. The window shows how many regions the character has explored. The staff sees the list of chests of the current boot with the `/chests` command.

References: [`exploration/lib.lua`](../data/custom/exploration/lib.lua), [`exploration/action.lua`](../data/custom/exploration/action.lua) and the client module [`game_exploration`](../client/modules/game_exploration/).

## Light and torches

The game light is always on in the client, as in 7.4: the options to turn the lights off and to change the ambient light are locked, so dark places stay dark. A torch burns for 20 minutes, as in 7.4: 10 minutes at full light and 5 in each of the two weaker stages.

The client's Lua terminal (Ctrl+T) only opens for staff accounts.

References: [`options.lua`](../client/modules/client_options/options.lua), [`terminal.lua`](../client/modules/client_terminal/terminal.lua) and the torch times in `data/items/items.xml` (the `duration` attribute).

## Skills window

The skill progress bars use a discreet dark track, without a black outline, and stay empty at 0%. The window also shows the food time left on the Food line.

References: [`skills.otui`](../client/modules/game_skills/skills.otui) and [`skills.lua`](../client/modules/game_skills/skills.lua).

## Bot detection

The server watches for patterns of automated play and warns the staff when a character seems to use a bot. No punishment is automatic: the staff decides. The criteria are not documented publicly.

The client itself and the official launcher take part with the **Guardian**. The client DLL (`client/window/capguard`, shipped as `dbghelp.dll`) asks the server for a session token as soon as the game opens, renews it every minute and leaves it in `guardian-<pid>.session`; the module `game_guardian` presents it after login. The launcher, when used, also checks the client files against the signed list of the version (`client.files.json`) and looks for known bot programs; its session goes first and its findings add points to the staff alert. With `requireLauncher` in [`guardian/lib.lua`](../data/custom/guardian/lib.lua) (off until the players have client v151) the server drops, about a minute after login, players whose client never sent a valid token: another client, or the official one without its DLL. Staff is never dropped.

## Disconnect protection

A character killed by monsters while its connection was down loses nothing: experience, skills, magic level, items and the Amulet of Loss are kept. The server cannot tell a pulled cable from a failed connection, so all these rules must hold:

- the client was silent for 5 seconds or more; closing the game does not count;
- when the silence began the character had 40% or more of its health (mana included under magic shield), had not lost more than 25% in the 10 seconds before, and was already in the fight;
- no damage from a player or a player's summon in the last minute, no PZ lock and no skull;
- the account is 7 days old and has 20 hours of play, did not use the protection in the last 7 days and did not lose the connection more than 3 times in the week.

When 5 or more accounts lose the connection within a minute it was a general failure: it counts against nobody. A protected character rests in the temple for 30 minutes, counted from the moment the connection failed. Staff sees every case with `/drops [name]` and in `data/reports/disconnect.log`.

References: [`disconnect/lib.lua`](../data/custom/disconnect/lib.lua) and `Player::getConnectionInfo` in [`player.cpp`](../src/player.cpp).

## Combat and legacy content

The [combat formulas](combat-formulas.md) describe the calculations of the core and where they plug in. Spell scripts and monster definitions can set their own values.

With `needLearnSpells = true` in `config.lua` (the default) a character casts a spell only after learning it from an NPC (`TeachSpell` in `data/npc`, saved in `player_spells`). With `false` everyone casts the spells of their vocation, and the NPCs answer that the spell is already known. The magic level is asked in both cases. The name of a spell in `spells.xml` must be the one the NPCs use.

The Tusker systems (NPCs, tasks and the `!tasks` command), the old bounty hunter by command (`!hunt`; the Bounty Hunter tab of the task board is another system), the custom automatic collection of empty vials (`!vial`) and the legacy critical damage chance were removed. Using vials as usual and the NPC dialogs to buy, use or sell vials are still available.

[`src/tasks.cpp`](../src/tasks.cpp) implements the server's internal task queues and does not depend on the NPC task system.

## Removed on December 18, 2026

A sweep crossed what the server loads (XML, `dofile`, C++, database and client) with what exists in the repository. What nothing used was removed:

- **Mounts:** 7.4 has none. `mounts.xml`, `src/mounts.*` and the mounting code were removed. The client protocol still asks for the field, so the server always sends "no mount".
- **Modal windows** (`ModalWindow`): no script opened one. The offline training of the Tournament Camp uses its own window on opcode 141.
- **Guild wars:** no command or table used them. Guilds stay.
- **Shared experience:** the server already did not split experience (see [compatibility](classic-74-compatibility.md)); the menu option, which only changed the icon, and the code were removed.
- **Ice spells:** Ice Strike, Avalanche Rune and Icicle Rune were turned off (they are from Tibia 8.1).
- **`data/sql/`:** the old Market migrations. The four tables and the index are already in `local/schema.sql`.
- **Database:** `local/schema.sql` no longer creates the `lookmount`, `ridingmount`, `offlinetraining_time`, `offlinetraining_skill` and `online_time` columns of `players`, nor the `guild_invites`, `guild_wars` and `guildwar_kills` tables. An existing database does not need any change.
- **Dead code:** 24 old Lua functions no script called (`doCreateItem`, `doPlayerAddItem`, `getWorldLight`, `saveServer`...), about 30 C++ functions without a caller, `data/lib/core/teleport.lua`, `Player:conjureItem`, `weatherConfig` and an unused client image.

Kept on purpose, even though nothing uses them today:

- The TFS Lua API methods (`Player`, `Item`, `Creature`...) that no script calls: they are the toolbox for new scripts.
- The GM-only monsters (Apocalypse, Ferumbras, Infernatil, Morgaroth, Gamemaster, Mimic), with no spawn on the map, for events.
- The Windows package without Docker (`local/windows/`): server panel, patch and scripts that build `tfs.exe` and the zip of the local release. The panel talks to the running server through the table `panel_commands` of the local database, read by `data/custom/panel/globalevent.lua`, which the panel itself installs in the package; `Game.reloadScripts()` exists for its Reload scripts button.
- The local package with Docker (`local/compose.yaml`, `local/Tibia74-Local.exe` and the `.dockerignore` in the root, which also serves the VPS builds), used by the test release.

## Network guard

The server protects its own ports against floods of connections, logins and status queries. Only new connections are limited: nobody who is already playing is disconnected.

- **Allowance per address:** an address may open 40 connections at once and gets 3 back each second. A wrong password or a packet that no client sends costs 4 more. An address that is refused 60 times without a pause is blocked for 1 minute, then 2, 4, 8 and at most 16.
- **Known addresses:** an address where somebody logged in with the right password in the last 30 days (read from `players.lastip` at startup) is never blocked, only slowed down, because several players may share it.
- **Shared allowance of the others:** the addresses the server does not know share 300 logins and queries per second. During an attack by many computers this allowance runs out, while the players keep logging in. Someone logging in for the first time may have to try again.
- **Silent connections:** a client has 10 seconds to send its first packet, of 4 KB at most. At most 512 connections of unknown addresses may be silent; past that, or when the server is full, the oldest one is closed to make room.
- **Staff:** when more than 100 connections are refused in 5 seconds the console and the staff online are told, and again when it ends. `/netguard` shows the numbers.

The limits are in `config.lua` (`connectionBurstPerIP`, `connectionsPerSecondPerIP`, `newRequestsPerSecond`, `maxWaitingConnections` and `maxConnectionsPerIP`). The server has to see the real address of the players: behind a proxy that hides it, everybody counts as one address.

This does not stop an attack that fills the network link or the connection table of the machine: that traffic has to be dropped before it reaches the server, by the firewall or by the hosting provider.

References: [`src/networkguard.cpp`](../src/networkguard.cpp), [`src/connection.cpp`](../src/connection.cpp) and [`networkguard/talkaction.lua`](../data/custom/networkguard/talkaction.lua).
