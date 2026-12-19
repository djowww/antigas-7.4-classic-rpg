# Server damage formulas

This document sums up the calculations implemented in the server core.

## Player physical attack

The server calculates the maximum damage of a weapon with:

```text
maximum = round((whole level / 5) + ((((skill / 4 + 1) × (attack / 3)) × 1.03) / attackFactor))
```

Where `skill` is the skill the weapon uses (for example sword, axe, club or distance), `attack` is the attack value of the item and `attackFactor` depends on the fight mode:

- Offensive: `1.0`
- Balanced: `1.2`
- Defensive: `2.0`

For melee attacks, the damage is drawn from `0` up to the maximum. For distance attacks, the minimum depends on the target: `10% of the level` against players and `20% of the level` against monsters, rounded up. The maximum distance attack includes the attack of the ammunition and of the weapon, when there is one.

The value is multiplied by the vocation modifier (`meleeDamage` or `distDamage`). In the current vocations file these modifiers are `1.0` for every vocation.

## Spells with the level/magic level formula

The server's generic formula uses:

```text
base = 2 × level + 3 × magicLevel
minimum = base × minimumCoefficient + minimumConstant
maximum = base × maximumCoefficient + maximumConstant
damage = random value between minimum and maximum
```

Damage is stored internally as a negative value. Spells can set the coefficients and constants in their script or replace this calculation with a callback of their own. That is why no single range fits every spell.

## Mitigation and limits

The calculated damage can still be reduced or cancelled when it hits the target, by defense, armor, block or immunity, depending on the combat type and the parameters of the attack. Monsters can also have attacks with their own values, set in their files and scripts.

## Files used as reference

- [`src/weapons.cpp`](../src/weapons.cpp): maximum damage and random damage of weapons.
- [`src/player.cpp`](../src/player.cpp): attack factor of the fight modes.
- [`src/combat.cpp`](../src/combat.cpp): generic formula by level and magic level.
- [`src/game.cpp`](../src/game.cpp) and [`src/creature.cpp`](../src/creature.cpp): block and mitigation.
- [`data/XML/vocations.xml`](../data/XML/vocations.xml): damage modifiers by vocation.
- [`data/spells/lib/spells.lua`](../data/spells/lib/spells.lua): Lua helper function for damage.

Individual scripts can use calculations different from the core formulas.
