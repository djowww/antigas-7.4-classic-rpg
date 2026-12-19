# How to contribute

Antigas - 7.4 classic rpg brings together C++ code, Lua scripts and the client modules. Start with the [documentation](INDEX.md) and the [build guide](building.md).

## Reporting a problem

Open an [issue](https://github.com/djowww/antigas-7.4-classic-rpg/issues) with the expected behavior, what happened, the version or commit you used and the steps to reproduce it. Include only the part of the log that matters.

For vulnerabilities, use the private report at [Report a vulnerability](https://github.com/djowww/antigas-7.4-classic-rpg/security/advisories/new).

## Proposing a change

1. Create a branch from the current `main`.
2. Keep the pull request focused on one change and explain the problem it solves.
3. Keep the authorship and license notices of the files.
4. Update the documentation when you change a rule, a setting or an interface.
5. Describe the checks you ran and any limitations.

Use an isolated installation for changes that depend on the world, the database or accounts. Personal settings, private keys, dumps, player logs and operational results stay out of Git.

## Where things go

- The project's own systems live in `data/custom/<system>/`, one folder per system, apart from the scripts of the 7.4 base (which stay in `data/actions`, `data/creaturescripts` and so on). The folder holds everything of the system: `lib.lua` (loaded by `data/custom/init.lua`) and the scripts the XML files register, named after their type: `creature.lua`, `action.lua`, `globalevent.lua`, `talkaction.lua`.
- In the XML files, a script of a custom system is registered with its path from `data/`, for example `script="data/custom/market/creature.lua"`. A path without `data/` is still relative to `<type>/scripts/`.
- New system: create its folder in `data/custom/`, add the `dofile` of its `lib.lua` to `data/custom/init.lua` and register its events in the XML of each type.
- Map and items: use the [project's editors](dev-tools.md) (RME with the "Antigas 7.4" profile and the Item Editor), which already know the server's ids and sprites.
- Client modules live in `client/modules/`. The site and the production launcher are not part of this repository.
- Record changes players can see in the [CHANGELOG](../CHANGELOG.md).

## Checks

For documentation, check the relative links and run `git diff --check`. For server changes, build with CMake and test on a test server; say in the pull request what you checked.

The modules in [`client/`](../client/) must be integrated into a complete client to validate the interface.
