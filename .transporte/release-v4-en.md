Server and client of Antigas 7.4 to run on your own PC, only on 127.0.0.1. Now **without Docker** and with the **Antigas Console**, the panel that takes care of the server: download, extract and double-click **Antigas.exe**. The client is **v158**, with a map of 7.4 content only.

## How to use

1. Download **Antigas-v4-Windows.zip** and extract the whole zip.
2. In the **Antigas** folder, double-click **Antigas.exe**. The server starts and the game opens by itself. The first time, it also creates the database.
3. Closed the game? Open **Antigas.exe** again to go back. To save and shut everything down, close the Antigas Console window. Your progress is in the folder `files\database`: do not delete it.

- Account **2**, password **2**: Sample characters.
- Account **1**, password **1**: Gamemaster on Antigas (GOD).
- Login on 127.0.0.1:**7171** and game on 7172. Close any other Tibia server that uses these ports.

It needs 64-bit Windows. There is nothing to install. Windows may show a SmartScreen warning, because the programs are not signed: click "More info" and "Run anyway".

**With Docker (optional):** **Tibia74-Local-Complete.zip** is still available; open `local\Tibia74-Local.exe` with Docker Desktop installed. **Tibia74-Local-Client.zip** is the client that the repository downloads by itself. The version without Docker starts a new world and does not use the characters of the Docker version.

## Antigas Console

It is the window of Antigas.exe, and the server only opens through it. In English or Portuguese; it follows the language of Windows and can be changed in Settings.

- **Console** with search and filters (errors, logins and logouts, panel) and one log file per day.
- **Players** online, with the invisible GOD marked, and a button to disconnect.
- **Accounts and characters:** create them, change passwords, and change the level, vocation, town and group of whoever is offline.
- **Backups** of the database with one click, and an automatic one at every start. Restoring asks for confirmation and saves the current state first.
- **Health:** players, processor and memory of the last hour.
- **Commands** without closing the server: message to everyone, save, reload scripts and restart in 5 minutes with a warning.
- **Daily restart** at the time you choose, with warnings 5, 3 and 1 minute before.
- **Play with friends:** it comes turned off, and the server only answers on your PC. Turned on, friends join through the address of your network, and the panel prepares the game folder to send them. Change the passwords of accounts 1 and 2 first.
- **World settings:** name, type, rates, ports, premium, death loss, fight lock, red skull, house rent and more.
- **Icon next to the clock**, which warns about errors or a server that closed.

**Map Editor and Item Editor:** with the server stopped, open **Map Editor.exe**, in the **Editors** folder. It already opens the map of this server; the Item Editor is in the menu **Antigas > Item Editor**. Press Start again to see the changes in the game.

**Client protections:** the same as the client of the site. Screenshots of the game window come out black, and the game closes if a bot or macro program (AutoHotkey, for example) is open.

## What changed since local-test-v3

- Windows package without Docker, with the compiled server and the database included.
- Antigas Console, the server panel (see above). If the database closes by itself, the panel starts it again.
- Map with 7.4 content only: Port Hope, Tiquanda, Banuta and the Dark Cathedral are gone. East of Thais, the smuggler and bandit camps and the witch house gave way to the forest, hills and rivers of the time.
- Standard Tibia ports, 7171 and 7172; 17173 no longer exists.
- Guilds window, with search, founding, ranks and guild gold.
- Rename and delete characters in the character list.
- Trophy Hall with twelve halls and 108 new achievements.
- Hunting Guide as a list and a page for each hunt, with routes, and the Bestiary as a discovery journal.
- Antigas Tutor answers questions in the Help channel.
- Offline training areas in other cities, besides Thais.
- Loot on the screen, Discord in the profile and new interface options.
- Protection against dying from a dropped connection.
- Closer to 7.4: no bank, one shield at a time, and Paralyze has no effect on immune monsters.
- Magic shops sell the backpack of mana fluid again.
- Map Editor and Item Editor included, already linked to the map and items of the package.
- Protection against screenshots and bots, the same as the client of the site.
- Several rounds of fixes.

Full list, day by day: [CHANGELOG.md](https://github.com/djowww/antigas-7.4-classic-rpg/blob/main/CHANGELOG.md).
