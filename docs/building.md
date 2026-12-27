# Building and configuring the server

The server uses CMake 3.16 or later, a C++17 compiler, Boost 1.66 or later (Asio and Filesystem), LuaJIT, PugiXML, GMP, threads and the MySQL/MariaDB client library. [CMakeLists.txt](../CMakeLists.txt) defines the build.

## Ubuntu Linux

From the root of the repository, install the dependencies (Ubuntu 22.04, 24.04 or 26.04) and build:

```sh
sudo apt-get update
sudo apt-get install --no-install-recommends -y \
  build-essential cmake pkg-config \
  libboost-dev libboost-filesystem-dev \
  libluajit-5.1-dev luajit libpugixml-dev \
  libmariadb-dev libmariadb-dev-compat libgmp-dev

cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 2
```

The executable is written to `build/tfs`; Git ignores the `build/` folder. `libmariadb-dev-compat` provides the `mysqlclient` interface that CMake looks for through pkg-config.

## What you need to run it

For an automated local installation, use [Tibia74-Local.exe and the local guide](../local/README.md). Compose provides MariaDB, an empty schema, a demo character and a new RSA key; you do not need to import production data. The rest of this section covers a manual installation.

Copy the settings of the local environment, [local/config.lua](../local/config.lua), to the root as `config.lua` and adjust the database (`mysqlHost`, `mysqlUser`, `mysqlPass`, `mysqlDatabase`), ports, server name and welcome message to your environment:

```sh
cp local/config.lua config.lua
```

Git ignores the `config.lua` in the root. The program loads the settings and `data/` relative to the working directory, so run `./build/tfs` with the root of the repository as the working directory.

Have a compatible database ready before you start it. [local/schema.sql](../local/schema.sql) has the full structure, including the Market tables (`market_offers`, `market_claims`, `market_requests` and `market_history`), and a demo account; do not import that account in production.

## RSA key and client

The server only starts with `ANTIGAS_RSA_KEY_FILE` pointing to a private file the process can read. The [RSA loader](../src/rsa.cpp) expects exactly two decimal primes, `p` and `q`, separated by a space or a line break, whose modulus has 1024 bits; the public exponent is 65537. A PEM file is not the format this loader expects.

Keep the file out of the repository and set the variable in the environment that starts the server. The client must use the public key that matches the private pair you chose. The public key in the client snapshot does not give you the private key an independent installation needs.

The project uses its own protocol extensions. See [client, launcher and site](client-and-web.md) to put together a distribution that works with the server.
