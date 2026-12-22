![Antigas - 7.4 classic rpg](https://tibia74.tech/readme/tibia74-banner.png)

# Antigas - 7.4 classic rpg

[![Discord](https://img.shields.io/badge/Discord-join-5865F2?logo=discord&logoColor=white)](https://discord.gg/CVneyh53mZ)
[![Site](https://img.shields.io/badge/site-tibia74.tech-c8a040)](https://tibia74.tech/)
[![Local package](https://img.shields.io/github/v/release/djowww/antigas-7.4-classic-rpg?label=local%20package&color=2f7a3a)](https://github.com/djowww/antigas-7.4-classic-rpg/releases/latest)
[![License](https://img.shields.io/badge/license-GPL--2.0-blue)](LICENSE)

An open-source MMORPG server inspired by Tibia 7.4, with systems of its own. This repository holds the C++ core, the Lua scripts, the project's client modules (OTClient, OpenGL only), the map and item editors and a localhost environment for development and testing.

**Antigas** is the name of the server, of the client and of the in-game currency (Antigas Coins). Official site: [tibia74.tech](https://tibia74.tech/).

## Play now

The official server is online. Create an account on the [site](https://tibia74.tech/index.php?jogar=1#criar-conta), download the [client](https://tibia74.tech/index.php?jogar=1#download), unzip it and open `Antigas_gl.exe`. The [player guide](https://tibia74.tech/wiki.php#guia) covers the first steps.

The client updates itself when it opens and checks the signature of each release. It needs Windows and an OpenGL graphics card. It closes while a bot or macro program (AutoHotkey, for example) is open.

## What is different

**True to 7.4.** The goal is to get as close as possible to Tibia 7.4 as it was, in sprites, map and systems. The map is back to the original: areas that did not exist back then (Yalahar, trainers, arenas, extra islands and buildings) were removed. Most combat, defense, experience and progression formulas come from the 7.72 server code that circulates in the community, adapted to this core. There is no bank: you pay with the coins you carry, and gold you earn in the Market or that does not fit in your backpack goes to the depot. Light is always the game's own light, with no option to brighten the screen. Premium is free for every account. See the [damage and defense formulas](docs/combat-formulas.md) and the [known differences from 7.4](docs/classic-74-compatibility.md).

**Systems of its own.** The look is classic, but the server has systems that did not exist back then:

- **Task board and Bounty Hunter:** a board in every depot draws 3 hunting tasks for your level range; gold goes to your backpack (what does not fit goes to the depot) and the third task of the day gives a ring or amulet. The Bounty Hunter tab lists the wanted player killers and the gold on each head; a kill from the same connection as the wanted player pays nothing.
- **Daily rewards:** a second board in every depot with three seals a day (visit, hunt, finish a task). Each seal pays once a day per connection. Seven days with all three seals open the weekly chest.
- **City guards:** guards attack monsters that are lured into town. A monster hit by a guard drops no loot and does not count for tasks.
- **Tournament Camp:** a camp north of Thais with archery targets, training dummies and straw mats. Dummies show a damage test window; a mat logs you out to train a skill offline.
- **Houses:** buy or leave a house with a right-click on its door. A house costs 400 gp per sqm and the purchase pays the first week of rent; later rent is taken from the depot of the house's town. A Houses window shows the city map with every house, owner, price, weekly rent and beds, and the Game Wiki has a Houses tab.
- **Furniture shops:** furniture comes in a light package that only unpacks inside a house you own or share. Right-click Wrap packs it again, and when a house changes owner its furniture goes back to the depot as packages.
- **Info window:** game time and hunting night, rates, frags, bounties and creature fatigue in one window, in place of the old `!` commands.
- **Night Watch character screen:** your character stands in the temple of its home town, under the light of the game clock.
- **Borderless client:** fullscreen without the Windows title bar, with three small buttons (minimize, window mode, exit) and a stone-and-gold plate for ping and FPS.
- **Trophy Hall:** achievements shown as a hall of twelve rooms with pedestals that improve with each goal, and the ranks on the back wall. Achievements give a trophy, a furniture package or +0.1% experience for the whole account, and so do the level and skill marks (up to +6% in all). Each one completes once per account, and kills or sales between characters on the same connection do not count.
- **Guilds:** a window to find, found and manage a guild, with crest, ranks, salaries, a gold fund and levels that give bonuses to every member.
- **Antigas Tutor:** answers questions in the Help channel, in English, Portuguese or Spanish.
- **Disconnect protection:** a character killed by monsters while its connection is down loses nothing, once every 7 days per account.
- **Item rarity:** five tiers with small bonuses (1% to 5% health, mana or resistance, +1 to +3 skill, attack or defense, +1 to +5 speed, with a cap per character), a colored aura behind the slot, a small glint over rare items on the ground and a **Loot** channel colored by rarity.
- **NPC shop and speech:** a shop window behind the NPC's counter; what you buy goes straight into your backpacks, and NPCs talk on their own (rumors and quest hints).
- **Market and Store:** buy and sell offers in Gold and Antigas Coins, and a three-column Store that sells only utilities, backpacks, toys and house items for points, nothing that gives an edge. Both only open inside a protection zone.
- **Bestiary diary and Game Wiki:** creatures you never killed show as shadows named "???"; their page opens in stages (1, 100, 500 and 1,000 kills) and a completed creature gives +0.2% experience. The in-client book also has the Itempedia, a Hunting Guide with a list and a detail page for each hunt, and Houses.
- **Full minimap:** shops, boats, carpets and depots of every town are already marked.
- **Exploration chests** and a **quest journal.**

See the [systems guide](docs/systems.md) for the rules of each one. Use the client distributed by the project to stay compatible.

## Screenshots

Taken with the project's client on the test server (December 2026).

| | |
| --- | --- |
| ![Borderless client with the ping and FPS plate and the three window buttons](https://tibia74.tech/readme/13-borderless-client.jpg) | ![Night Watch character screen in the temple of Thais](https://tibia74.tech/readme/14-night-watch-character-screen.jpg) |
| ![Task board of Thais with three hunting tasks](https://tibia74.tech/readme/16-task-board.jpg) | ![Bounty Hunter tab with the wanted player killers](https://tibia74.tech/readme/17-bounty-hunter.jpg) |
| ![Daily rewards board with the bronze, silver and gold seals](https://tibia74.tech/readme/18-daily-rewards.jpg) | ![City guard attacking an orc warrior at the north gate of Thais](https://tibia74.tech/readme/15-city-guards.jpg) |
| ![Tournament Camp with training dummies and the offline training window](https://tibia74.tech/readme/19-tournament-camp.jpg) | ![Trophy Hall, room II of the achievements](https://tibia74.tech/readme/28-trophy-hall-room-2.jpg) |
| ![Game Wiki: Bestiary diary with undiscovered creatures as shadows](https://tibia74.tech/readme/10-wiki-bestiary.jpg) | ![Store with the offers in points](https://tibia74.tech/readme/27-store.jpg) |

<details>
<summary>More screenshots</summary>

| | |
| --- | --- |
| ![Game Wiki: Houses tab with map, owner, price and rent](https://tibia74.tech/readme/20-wiki-houses.jpg) | ![Houses window with every house of Thais on the map](https://tibia74.tech/readme/21-houses-window.jpg) |
| ![Info window with game time, rates, frags, bounties and fatigue](https://tibia74.tech/readme/22-info-window.jpg) | ![NPC shop: the purchase goes straight into the backpack](https://tibia74.tech/readme/23-npc-shop-backpack.jpg) |
| ![Rarity aura in the inventory slots](https://tibia74.tech/readme/24-rarity-aura.gif) | ![NPCs talking on their own](https://tibia74.tech/readme/25-npc-speech.gif) |
| ![Day and night with the city lights](https://tibia74.tech/readme/26-day-night.gif) | ![Skills window with the skill bars](https://tibia74.tech/readme/06-skill-bars.gif) |
| ![Widescreen hunt with the Loot channel colored by rarity](https://tibia74.tech/readme/01-widescreen-hunt.jpg) | ![Market with buy and sell offers](https://tibia74.tech/readme/05-market.jpg) |
| ![Game Wiki: Hunting Guide with the list of hunts and the detail page](https://tibia74.tech/readme/12-wiki-hunting-guide.jpg) | ![Game Wiki: Itempedia with attributes, droppers and NPCs](https://tibia74.tech/readme/11-wiki-itempedia.jpg) |
| ![Trophy Hall, room I of the achievements](https://tibia74.tech/readme/02-trophy-hall.jpg) | |

</details>

## What's new

In **Antigas v4**, since local-test-v3 (December 8 to 22):

- **Windows package without Docker**, with the server, the database, the client, the map and item editors and the **Antigas Console**, the server panel.
- **Map with 7.4 content only:** Port Hope, Tiquanda, Banuta and the Dark Cathedral are gone, and the map was compared with one recorded in the 7.4 era.
- **Guilds** window, **Antigas Tutor** in the Help channel and **disconnect protection.**
- **Trophy Hall** with twelve rooms: 24 and then 108 new achievements.
- **Hunting Guide** as a list and a page for each hunt, with **How to get there**, and the **Bestiary diary** with undiscovered creatures as shadows.
- **Rename and delete characters** in the character list, and Create Account inside the client.
- **The client updates itself** and has its own protection against bots, macros and screen capture.
- **No bank, as in 7.4:** Market, tasks, bounties and houses use the coins in your backpack and the depot.
- **Store** in three columns with utility items only; Store and Market only open inside a protection zone.
- **Furniture shops** are back, and **houses** are priced by size (400 gp per sqm).
- **Offline training** next to the depot or temple of Carlin, Kazordoon, Ab'Dendriel, Venore, Edron, Darashia and Ankrahmun, besides the Tournament Camp.
- **Closer to 7.4:** spawns and combat formulas follow the original game more closely, Paralyze no longer works on immune monsters and you can wear only one shield at a time.
- **Standard Tibia ports**, 7171 and 7172.
- Several rounds of bug hunting with up to 150 test players.

The full history is in the [CHANGELOG](CHANGELOG.md) (entries up to December 18, 2026 are in Portuguese).

## Try it on your computer

Download **Antigas-v4-Windows.zip** from the [local release](https://github.com/djowww/antigas-7.4-classic-rpg/releases/tag/local-test-v4), extract it and open **Antigas.exe**: the server starts and the game opens by itself. It brings the server, the database and the client ready to run: no Docker, nothing to install and nothing to compile. Antigas.exe is also the server panel (Antigas Console): in English and Portuguese, it shows the console, who is online and the last errors; it also edits accounts and characters, makes and restores backups, sends messages and restarts with a warning, lets friends connect and changes the world name, rates and ports. The Map Editor and the Item Editor come in the same package (`Editors\Map Editor.exe`).

With the repository, or on Linux, the same server runs with Docker: on Windows open `local/Tibia74-Local.exe` with Docker Desktop installed, and it downloads the client and checks it by SHA-256.

| Account | Password | Character |
| --- | --- | --- |
| `2` | `2` | `Sample Rookgaard` (level 1), `Sample Knight`/`Paladin`/`Sorcerer`/`Druid` (level 8), `Sample Elite Knight`/`Royal Paladin`/`Master Sorcerer`/`Elder Druid` (level 20) |
| `1` | `1` | `Gamemaster on Antigas` (GOD, for testing) |

Server and client use **127.0.0.1**, ports **7171/7172**. Database and keys are prepared automatically, with no production data. Without Docker, the server runs until you press Stop or close the panel; with Docker, closing the game stops it. Neither erases progress. With Docker, the first start compiles the server, takes several minutes and needs internet.

See the [local environment guide](local/README.md) for requirements, persistence and troubleshooting. You do not need to set up the website or payments to play locally.

## For developers

### Repository layout

| Path | Contents |
| --- | --- |
| `src/` | C++ core: world, combat, network, persistence and Lua APIs. |
| `data/` | Base 7.4 Lua scripts, NPCs, monsters, items, XML definitions and map. |
| `data/custom/` | The project's own systems, one folder each (`market/`, `taskboard/`, `achievements/`...) with its `lib.lua` and the scripts the XML files register. |
| `client/` | Modules, layouts, images and styles of the project's client, and the borderless window helper (`client/window`). Not a full OTClient distribution. |
| `local/windows/` | Windows package without Docker: server panel, Windows build of the server and the script that makes the zip. |
| `local/` | Localhost environment with Docker: `compose.yaml`, empty database (`schema.sql`, Market tables included), test accounts, the server configuration (`config.lua`) and the client starter (`Tibia74-Local.exe`). |
| `tools/editors/` | Antigas Map Editor (Remere's Map Editor 3.7 patched for this server) and Item Editor, see [editors](docs/dev-tools.md). |
| `docs/` | Build, systems and component guides, contribution guide and license notices. |

The server uses MySQL/MariaDB. The local environment includes a demo database, a Windows package without Docker and a Docker Compose setup; the full client is distributed in the local release. The website, the production launcher and the private services of tibia74.tech (portal and payments) are not part of this repository. See [building and configuration](docs/building.md) and [client](docs/client-and-web.md).

### Map and item editors

`tools/editors/map-editor/Antigas Map Editor.exe` is Remere's Map Editor 3.7 patched for this server. It opens `data/world/map.otbm` directly, keeps keys, doors and quest chests when saving (the stock RME drops them), has 14 tabs that hold every server item plus the monsters and NPCs, and a walk simulator (F12) that follows the server's stairs, ropes and teleports and points out the broken ones. **Antigas > Item Editor** edits `items.otb` and `items.xml` with sprites; a browser version is in `tools/editors/item-editor`. See the [editors guide](docs/dev-tools.md).

### Build the server

On Linux, with CMake 3.16+, a C++11 compiler and the dependencies installed:

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
```

Dependencies include Boost System/Filesystem, LuaJIT, PugiXML, GMP and the MySQL/MariaDB client library. The [build guide](docs/building.md) lists the requirements and the configuration needed to run the server.

## Contributing

Read the [contribution guide](docs/CONTRIBUTING.md) to propose changes and the [private report form](https://github.com/djowww/antigas-7.4-classic-rpg/security/advisories/new) for vulnerabilities. To chat, ask questions or report bugs, join the [Discord](https://discord.gg/CVneyh53mZ) or open an [issue](https://github.com/djowww/antigas-7.4-classic-rpg/issues/new). More documentation in [docs/INDEX.md](docs/INDEX.md).

## Credits and licenses

The maintenance and adaptations of this project keep the authorship of the bases it uses:

- **CipSoft and the creators of Tibia:** creators of the game and of the reference universe. This project is independent and has no official link with CipSoft.
- **Alejandro Mujica:** the core headers identify the base as **Tibia GIMUD Server**, copyright 2017, under GPL version 2 or later.
- **The OpenTibia and OTClient communities and the contributors of the distributions used:** bases, tools and knowledge. The client contains references to OTClientV8; each component's notices stay in its files.
- **Julian Bernal** ([JulianBernalV on OTLand](https://otland.net/members/julianbernalv.273009/)): the client base, shared on OTLand. The modules with his notice keep his registration check and contact.
- **rxi:** Lua JSON library, under the MIT license, with the original notices kept in the server and in the client.
- **Contributors and community:** contributions, tests and reports recorded in the [commit history](https://github.com/djowww/antigas-7.4-classic-rpg/commits/main/) and the [contributor list](https://github.com/djowww/antigas-7.4-classic-rpg/graphs/contributors).

The server code is distributed under the [GPL version 2 or later](LICENSE). See [NOTICE.md](docs/NOTICE.md) and each file's header for origin and terms. These notices do not give a single license to maps, graphics, music or other third-party content. The banner and the screenshots use captures of the project's own client.
