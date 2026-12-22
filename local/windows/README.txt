Antigas v4 - Antigas 7.4 on your computer (no Docker)
====================================================

1. Extract the whole zip to a folder of your own (Desktop or Documents, for example).
2. Open Antigas.exe (two clicks). The server starts and the game opens by itself.
   The first time it creates the database, which can take a minute.
3. Log in:
     Account 2 / password 2 - Sample characters, one per vocation (level 8 and level 20)
     Account 1 / password 1 - Gamemaster on Antigas (GOD)

Nothing to install. Everything runs only on this computer (127.0.0.1): login 7171,
game 7172, database 3317. Close any other Tibia server first.

Windows may show a SmartScreen warning because the programs are not signed:
choose "More info" and "Run anyway".

Closed the game and want to play again? Open Antigas.exe once more, or press Open game.
To turn everything off, close the window of Antigas.exe: it saves and stops the server and
the database.

Antigas.exe is also the panel of the server, and the only way to open it.
The panel is in English or Portuguese (Settings > Panel > Language). Its pages:
  Overview    who is online, the last errors and the console
  Console     search and filter the lines, send a message to everyone, save now, reload the
              scripts without closing the server, restart with a warning to the players
  Players     who is online; disconnect a player
  Accounts    create accounts and characters, change passwords, level, vocation, town and group
  Errors      errors and warnings of the server
  Health      players, processor and memory in the last hour
  Backups     back up and restore everything; one is made each time the server starts
  Log files   the console of every day
  Settings    world, rates, ports, gameplay, daily restart, and friends on your network

The server keeps running when you close the game, and when you minimize the panel (it goes to
the icon next to the clock). If you prefer to press Start yourself, turn off Settings > Panel >
Start the server when this panel opens.
Your progress is in the folder files\database: do not delete it. To move the game to another
computer, close the panel and copy the whole folder.

To play with friends, turn on Settings > Network > Let friends connect, press Save, and then
"Make a game folder for friends". Before you do that, change the passwords of accounts 1 and 2
in Accounts: everyone knows them.

Map and items: open Editors\Map Editor.exe with the server stopped. It opens the map of this
server; the menu Antigas > Item Editor edits the items. Press Start again to see the changes.
Keep a copy of files\server\data before you edit.

The game is the same client of the site, protections included: screen captures of its
window come out black, and it closes while a bot or macro program (AutoHotkey, for example)
is open.

If something does not open, see the Errors and Log files pages of the panel, or the folder files\logs.

Source code: https://github.com/djowww/antigas-7.4-classic-rpg
Licenses: files\licenses, and files\mariadb\COPYING for the database.
