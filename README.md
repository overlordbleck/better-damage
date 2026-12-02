# Better Damage

A server-side Garry's Mod addon that applies configurable damage multipliers to player and NPC hitgroups. For bullets, it averages the first hitgroup's multiplier with those of distinct hitgroups intersected along the forward path through the same target, excluding any multiplier below the first hitgroup's value. Each hitgroup counts once, and heads follow the same rules. With defaults, arm → chest gives `0.625`, chest → arm keeps `1`, chest → head gives `1.5`, and head → chest keeps `2`. A single hitgroup or an unavailable continuation path keeps the original multiplier. Generic, gear, and unknown hitgroups are unchanged and excluded from averaging.

Player scaling applies to bullet hits handled by `PlayerTraceAttack`; NPC scaling applies to hits handled by `ScaleNPCDamage`, with non-bullet hits using the original hitgroup's multiplier. Continuation checks stop at world geometry or other solid entities and are limited to twice the target's bounding radius; player checks also respect the remaining bullet range. NPC checks use damage-force direction, so zero force retains the original multiplier and custom forces can affect the result. These are additional damage multipliers: the original hitgroup, gamemode scaling, armor, and headshot reporting remain in effect. Only the original target receives damage; the addon does not change hitboxes or provide bullet penetration. Other addons that replace damage or stop these hooks can affect the result.

## ConVars

All settings are archived server ConVars and apply on the next hit. Multipliers range from `0` to `10`: `0` scales damage to zero, `1` leaves it unchanged, and `2` doubles the damage passed to this addon.

| ConVar name | Description | Default value |
| --- | --- | --- |
| `better_damage_enabled` | Enable damage scaling (`0` disables, `1` enables). | `1` |
| `better_damage_debug` | Enable debug prints in the server console. This is not archived, you will need to enable per session. (`0` disables, `1` enables) | `0` |
| `better_damage_players` | Enable scaling for players (`0` disables, `1` enables). | `1` |
| `better_damage_npcs` | Enable scaling for NPCs (`0` disables, `1` enables). | `1` |
| `better_damage_head` | Head multiplier (`0`–`10`). | `2` |
| `better_damage_chest` | Chest multiplier (`0`–`10`). | `1` |
| `better_damage_stomach` | Stomach multiplier (`0`–`10`). | `1` |
| `better_damage_left_arm` | Left arm multiplier (`0`–`10`). | `0.25` |
| `better_damage_right_arm` | Right arm multiplier (`0`–`10`). | `0.25` |
| `better_damage_left_leg` | Left leg multiplier (`0`–`10`). | `0.25` |
| `better_damage_right_leg` | Right leg multiplier (`0`–`10`). | `0.25` |

