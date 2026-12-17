![Tibia 7.4 - A classic rpg version](docs/assets/tibia74-banner.png)

# Tibia 7.4 - A classic rpg version

[![Discord](https://img.shields.io/badge/Discord-join-5865F2?logo=discord&logoColor=white)](https://discord.gg/CVneyh53mZ)
[![Site](https://img.shields.io/badge/site-tibia74.tech-c8a040)](https://tibia74.tech/)
[![License](https://img.shields.io/badge/license-GPL--2.0-blue)](LICENSE)

An independent MMORPG server inspired by Tibia 7.4. This repository holds the C++ core, the Lua scripts, the project's client modules (OTClient, OpenGL only) and a localhost environment for development and testing.

The server is called **Antigas**, the name you see in the launcher, in the client and on the in-game currency (Antigas Coins). *Tibia 7.4 - A classic rpg version* is the name of the project and of this repository.

**Official site:** [tibia74.tech](https://tibia74.tech/) · **Discord:** [discord.gg/CVneyh53mZ](https://discord.gg/CVneyh53mZ)

## Play now

The official server is online. Create an account on the [site](https://tibia74.tech/index.php?jogar=1#criar-conta), download the [launcher](https://tibia74.tech/index.php?jogar=1#download) and log in. The [player guide](https://tibia74.tech/wiki.php#guia) covers the first steps.

The launcher downloads the client, checks the signatures and keeps everything up to date. It needs Windows and an OpenGL graphics card.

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
- **Trophy Hall:** achievements shown as a hall of three rooms with pedestals that improve with each goal, and the ranks on the back wall. Achievements give a trophy, a furniture package or +0.1% experience for the whole account, and so do the level and skill marks (up to +6% in all). Each one completes once per account, and kills or sales between characters on the same connection do not count.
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
| ![Borderless client with the ping and FPS plate and the three window buttons](docs/screenshots/13-borderless-client.jpg) | ![Night Watch character screen in the temple of Thais](docs/screenshots/14-night-watch-character-screen.jpg) |
| ![Task board of Thais with three hunting tasks](docs/screenshots/16-task-board.jpg) | ![Bounty Hunter tab with the wanted player killers](docs/screenshots/17-bounty-hunter.jpg) |
| ![Daily rewards board with the bronze, silver and gold seals](docs/screenshots/18-daily-rewards.jpg) | ![City guard attacking an orc warrior at the north gate of Thais](docs/screenshots/15-city-guards.jpg) |
| ![Tournament Camp with training dummies and the offline training window](docs/screenshots/19-tournament-camp.jpg) | ![Trophy Hall, room II of the achievements](docs/screenshots/28-trophy-hall-room-2.jpg) |
| ![Game Wiki: Bestiary diary with undiscovered creatures as shadows](docs/screenshots/10-wiki-bestiary.jpg) | ![Store with the offers in points](docs/screenshots/27-store.jpg) |

<details>
<summary>More screenshots</summary>

| | |
| --- | --- |
| ![Game Wiki: Houses tab with map, owner, price and rent](docs/screenshots/20-wiki-houses.jpg) | ![Houses window with every house of Thais on the map](docs/screenshots/21-houses-window.jpg) |
| ![Info window with game time, rates, frags, bounties and fatigue](docs/screenshots/22-info-window.jpg) | ![NPC shop: the purchase goes straight into the backpack](docs/screenshots/23-npc-shop-backpack.jpg) |
| ![Rarity aura in the inventory slots](docs/screenshots/24-rarity-aura.gif) | ![NPCs talking on their own](docs/screenshots/25-npc-speech.gif) |
| ![Day and night with the city lights](docs/screenshots/26-day-night.gif) | ![Skills window with the skill bars](docs/screenshots/06-skill-bars.gif) |
| ![Widescreen hunt with the Loot channel colored by rarity](docs/screenshots/01-widescreen-hunt.jpg) | ![Market with buy and sell offers](docs/screenshots/05-market.jpg) |
| ![Game Wiki: Hunting Guide with the list of hunts and the detail page](docs/screenshots/12-wiki-hunting-guide.jpg) | ![Game Wiki: Itempedia with attributes, droppers and NPCs](docs/screenshots/11-wiki-itempedia.jpg) |
| ![Trophy Hall, room I of the achievements](docs/screenshots/02-trophy-hall.jpg) | |

</details>

## What's new

Since the last local release (December 8 to 17):

- **No bank, as in 7.4:** Market, tasks, bounties and houses use the coins in your backpack and the depot; old bank balances became coins in the depot.
- **Store** in three columns with utility items only, and **Store and Market only inside a protection zone.**
- **Furniture shops** are back, with furniture in packages that unpack inside your house.
- **Bestiary diary** with undiscovered creatures as shadows, and the **Hunting Guide** as a list and detail page.
- **24 new achievements** in rooms II and III of the Trophy Hall, and level, skill and achievement goals that give experience to the whole account.
- **Rare items** with small real bonuses and a small glint on the ground.
- **Houses** priced by size (400 gp per sqm) and every shop, boat and depot marked on the minimap.
- **One reward per connection** on the daily board, the Bounty Hunter and PvP achievements, against farming with a second account.
- Several rounds of bug hunting with up to 150 test players: the Tournament Camp and the Market list no longer freeze the server, and saves of houses, trades and characters are safer.

The full history is in the [CHANGELOG](CHANGELOG.md) (in Portuguese).

## Try it on your computer

Download the [local package for Windows](https://github.com/djowww/tibia-7.4-a-classic-rpg-version/releases/tag/local-test-v3), extract it and open **Tibia74-Local.exe**, with Docker Desktop installed. The package includes the client; when you use the repository instead, the starter downloads the client and checks it by SHA-256. The starter's code is in [`local/launcher/Tibia74Local.cs`](local/launcher/Tibia74Local.cs).

| Account | Password | Character |
| --- | --- | --- |
| `2` | `local123` | `Local Adventurer` |
| `1` | `1` | `Gamemaster on Antigas` (GOD, for testing) |

Server and client use **127.0.0.1**, ports **17173/17174**. Database and keys are prepared automatically, with no production data. The first start compiles the server and can take several minutes; it needs internet. Closing the game stops the local server without erasing progress.

See the [local environment guide](local/README.md) for requirements, persistence and troubleshooting. You do not need to set up the website or payments to play locally.

## For developers

### Repository layout

| Path | Contents |
| --- | --- |
| `src/` | C++ core: world, combat, network, persistence and Lua APIs. |
| `data/` | Base 7.4 Lua scripts, NPCs, monsters, items, XML definitions and map. |
| `data/custom/` | The project's own systems, one folder each (`market/`, `taskboard/`, `achievements/`...) with its `lib.lua` and the scripts the XML files register. |
| `data/sql/` | Market schema and migrations. |
| `client/` | Modules, layouts, images and styles of the project's client, and the borderless window helper (`client/window`). Not a full OTClient distribution. |
| `local/` and `compose.yaml` | Localhost environment: empty database, test accounts and client starter. |
| `tests/` | Tests by language (`cpp/`, `js/`, `lua/`, `python/`). |
| `tools/` | `editors/`: Map Editor (Remere's Map Editor with the Antigas profile) and Item Editor, see [editors](docs/dev-tools.md). `generate/`: Game Wiki, minimap, quest catalog, client sprites and pictures. `lint/`: Lua and script lint. |
| `docs/` | Build, systems and component guides, and the screenshots of this page. |
| `config.example.lua` | Configuration template for your own installation. |

The server uses MySQL/MariaDB. The local environment includes a demo database and Docker Compose setup; the full client is distributed in the local release. The website, the production launcher and the private services of tibia74.tech (portal and payments) are not part of this repository. See [building and configuration](docs/building.md) and [client](docs/client-and-web.md).

### Build the server

On Linux, with CMake 3.16+, a C++11 compiler and the dependencies installed:

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
```

Dependencies include Boost System/Filesystem, LuaJIT, PugiXML, GMP and the MySQL/MariaDB client library. The [build guide](docs/building.md) lists the requirements and the configuration needed to run the server.

### Run the tests

From the repository root:

```sh
# Python: code, data, workflows and this README
PYTHONPATH=tests/python python3 -m unittest discover -s tests/python -p "test_*.py"

# Lua: server scripts and client modules
luajit tests/lua/achievements-tests.lua

# C++: enable the suites with the TFS_BUILD_*_TESTS CMake options
cmake -S . -B build -DTFS_BUILD_RARITY_TESTS=ON -DTFS_BUILD_CLASSIC_RULES_TESTS=ON
cmake --build build --parallel
ctest --test-dir build --output-on-failure
```

The [tests guide](tests/README.md) explains each folder.

## Contributing

Read the [contribution guide](CONTRIBUTING.md) to propose changes and the [security policy](SECURITY.md) to report vulnerabilities. To chat, ask questions or report bugs, join the [Discord](https://discord.gg/CVneyh53mZ) or open an [issue](https://github.com/djowww/tibia-7.4-a-classic-rpg-version/issues/new/choose). More documentation in [docs/INDEX.md](docs/INDEX.md). Most guides are in Portuguese.

## Credits and licenses

The maintenance and adaptations of this project keep the authorship of the bases it uses:

- **CipSoft and the creators of Tibia:** creators of the game and of the reference universe. This project is independent and has no official link with CipSoft.
- **Alejandro Mujica:** the core headers identify the base as **Tibia GIMUD Server**, copyright 2017, under GPL version 2 or later.
- **The OpenTibia and OTClient communities and the contributors of the distributions used:** bases, tools and knowledge. The client contains references to OTClientV8; each component's notices stay in its files.
- **rxi:** Lua JSON library, under the MIT license, with the original notices kept in the server and in the client.
- **Contributors and community:** contributions, tests and reports recorded in the [commit history](https://github.com/djowww/tibia-7.4-a-classic-rpg-version/commits/main/) and the [contributor list](https://github.com/djowww/tibia-7.4-a-classic-rpg-version/graphs/contributors).

The server code is distributed under the [GPL version 2 or later](LICENSE). See [NOTICE.md](NOTICE.md) and each file's header for origin and terms. These notices do not give a single license to maps, graphics, music or other third-party content. The banner and the screenshots use captures of the project's own client.
