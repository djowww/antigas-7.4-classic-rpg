# Local test — server and client together

This mode creates an independent installation. No account, password, private key
or progress of the public server comes with the package.

## Windows without Docker (recommended)

1. Download **Antigas-v4-Windows.zip** from the [local release](https://github.com/djowww/antigas-7.4-classic-rpg/releases/tag/local-test-v4)
   and extract the whole zip.
2. Open **Antigas.exe**. The server starts (the first time it also creates the database) and
   the game opens by itself. Log in with **`2` / `2`** or, as GOD,
   **`1` / `1`**.

The package has the server compiled for Windows, a portable MariaDB (port **3317**, only on
this computer) and the client, all in the folder `files`. Antigas.exe is also the server panel, and the only way to open this server. In English or
Portuguese, it shows the console (with search and filters), the players online, the last errors
and the use of processor and memory; creates and edits accounts and characters; backs up and
restores the database; sends messages, saves, disconnects a player, reloads the scripts and
restarts with a warning. Its Settings page changes the world name, rates, ports and more
(`files\server\config.lua`), and has the switch that lets friends connect: while it is off, the server
only answers on 127.0.0.1. Closing the game leaves the server on: **Stop**, or closing the panel,
saves and stops the server and the database. Progress is kept in `files\database`.
**Editors\Map Editor.exe** opens the map of this server (`files\server\data`), and its **Antigas > Item Editor**
menu edits the items: stop the server first and press Start again to see the changes. The client
has the protections of the public one: screen captures of its window come out black, and it closes
while a known bot or macro program is open. The RSA key is generated on the first start. It does not share
characters with the Docker mode below, and only one of the two can be open at a time.

To make the package again (Visual Studio, CMake, Ninja and vcpkg are needed):

```powershell
powershell -ExecutionPolicy Bypass -File local/windows/build/build-server.ps1 -Vcpkg C:\vcpkg -BuildDir C:\antigas-build
powershell -ExecutionPolicy Bypass -File local/windows/package.ps1 -ServerExe C:\antigas-build\out\tfs.exe -ClientZip Tibia74-Local-Client.zip -MariaDbZip mariadb-11.4.14-winx64.zip -Vcpkg C:\vcpkg -Output Antigas-v4-Windows.zip
```

`local/windows/build/windows.patch` has the few changes the server needs to compile on Windows
with a current Boost, and makes `tfs.exe` ask for the panel when it is opened by itself. It is
applied to a copy; `src/` stays the same.

## Windows with Docker

1. Install and open **Docker Desktop**, in Linux containers mode. It is what runs
   the Linux server and the database on Windows.
2. Download and extract the repository, or the full package of the local release.
3. Double-click **Tibia74-Local.exe** (in the repository it is in this folder, `local/`;
   in the release package, in the main folder). The first time, wait for the images
   to download and build. Later starts use the cache.
4. The client opens on its own. Log in with **account `2`**, **password `2`**
   and pick a Sample: **Sample Rookgaard** (level 1), one per vocation at level 8
   (Sample Knight, Paladin, Sorcerer, Druid) and promoted at level 20 (Sample Elite Knight,
   Royal Paladin, Master Sorcerer, Elder Druid). To test as GOD, use **account `1`**,
   **password `1`**, character **Gamemaster on Antigas** (GOD).

The repository downloads the client from the release and checks its SHA-256. The full package
already includes it in `local/client/`. You do not need to install a compiler, PHP or MySQL,
set up RSA keys or import SQL by hand. The first setup needs an internet
connection. The client provided is Windows x64; the containerized server can also
be started on Linux with `docker compose up -d --build --wait` in this folder.

## Addresses and data

- Login: **127.0.0.1:7171**, protocol **772** with the classic 7.4 presentation.
- Game: **127.0.0.1:7172**. These are the usual Tibia ports, so another Tibia server
  open on the same computer has to be closed first.
- Database: only on the private Compose network, with no port published on the computer.
- The demo account and the database credentials are public and only meant for this
  test environment. Do not use this profile to host a public server.
- RSA: a new pair per installation, kept in the `local-keys` volume; only the public
  part is copied to the client. The key of the public server is never used.
- Logs: `data/logs` (GM commands) and `data/reports` (disconnects, bot detector, reports of the players)
  are kept in the `local-logs` and `local-reports` volumes, so an update of the server does not delete them.
- Progress: kept in the `local-db` volume. When you close the game, Tibia74-Local.exe
  stops the services without deleting the data. Restarting the computer does not delete these volumes either.

The sign-up site, payments and the production launcher are not
needed or started in this mode. The client does not check the production
updater. Use the ready account to explore the local server.

## If it does not start

Open Docker Desktop and make sure Linux mode works. Run
`docker compose logs --tail 60` in this folder (`local/`) to see the diagnosis.
If ports 7171/7172 are already taken, stop the installation that uses them
before starting this one. You do not need to stop other Docker projects.

To start only the server, without opening the client:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File local/start.ps1 -NoClient
```

Do not run `docker compose down -v` if you want to keep your characters.

## Packing another compatible client

The source code in this repository does not build the OTClient executable. The
release client is a prebuilt binary with the assets and modules of the project's
distribution. Authorship notices are in [NOTICE.md](../docs/NOTICE.md).

With a complete distribution at hand, `package-client.py` creates a clean ZIP,
leaving out personal settings in the root and the production launcher:

```sh
python local/package-client.py CLIENT_PATH Tibia74-Local-Client.zip
```
