# Local test — server and client together

This mode creates an independent installation. No account, password, private key
or progress of the public server comes with the package.

## Windows: getting started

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
