# Copyright and third-party components

This file records the notices found in the code and the limits of what could be traced to its origin. It does not replace the terms of each component and does not give a single license to every file in the repository.

## Server code

[src/otserv.cpp](../src/otserv.cpp), [src/otpch.h](../src/otpch.h) and [src/rsa.cpp](../src/rsa.cpp), among other server files, identify the base as **Tibia GIMUD Server**, copyright **Alejandro Mujica, 2017**. Their headers declare the **GNU General Public License, version 2 or any later version**, and include the no-warranty notice.

Keep the copyright and license headers and the other existing credits when you modify or redistribute these files. The way the repository is organized does not change the terms declared in the code.

## Lua JSON library

[data/lib/core/json.lua](../data/lib/core/json.lua) carries the copyright of **rxi, 2018** and the **MIT** license notice. [client/modules/corelib/json.lua](../client/modules/corelib/json.lua) carries the copyright of **rxi, 2019** and the same MIT notice. The full texts are in the files and must go with copies or substantial parts of these libraries.

## Client, game content and assets

The client snapshot contains files of a distribution based on OTClient and changes specific to this project. Keep the notices present in these files and check the terms of the base you use when you prepare a complete distribution.

The client base was shared on OTLand by **Julian Bernal** ([JulianBernalV](https://otland.net/members/julianbernalv.273009/)), on top of OTClientV8. The modules that carry his notice keep a registration check marked `-- Anti-steal code`: [game_console](../client/modules/game_console/console.lua), [game_battle](../client/modules/game_battle/battle.lua), [client_options](../client/modules/client_options/options.lua), [game_containers](../client/modules/game_containers/containers.lua), [game_playerbars](../client/modules/game_playerbars/playerbars.lua) and [game_inventory](../client/modules/game_inventory/inventory.lua). The check compares `REGISTRATION_KEY` in [client/init.lua](../client/init.lua) and closes the client with his contact when the key does not match. Keep these blocks, the key and his contact when you copy or redistribute these modules.

Other authors named in the module files: **edubart** and **BeniS** (OTClient; player bars), **baxnie** and **edubart** (skills), **otclient.ovh** (OTClientV8; walking and the login screen), **Vithrax** (outfit window) and **bowt** (wiki window).

Maps, item definitions, NPCs, images, styles or other assets being in this repository does not, by itself, grant a license to redistribute them. The terms declared in the C++ headers do not prove rights over every asset or third-party work. Check the origin and the applicable terms of each component before you redistribute it.

## Remere's Map Editor profile

The brush, border, wall, doodad and palette files in [tools/editors/map-editor/data](../tools/editors/map-editor/data) were generated from the 7.60 data of **Remere's Map Editor** ([hjnilsson/rme](https://github.com/hjnilsson/rme)), distributed under the **GNU General Public License, version 3**, with the item ids translated to the ones of this server. `Antigas Map Editor.exe` is RME 3.7 built with the patch [tools/editors/map-editor/build/rme-3.7-antigas.patch](../tools/editors/map-editor/build/rme-3.7-antigas.patch) (same license; original source code at tag v3.7 of hjnilsson/rme, and the build script next to the patch). The executable includes the **mimalloc** allocator ([microsoft/mimalloc](https://github.com/microsoft/mimalloc), tag v2.1.7, MIT license), used for the tiles and items of the map.
