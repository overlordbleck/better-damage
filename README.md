# Better Damage

A server-side Garry's Mod addon that scales damage by the body part hit on players and NPCs.
Arms and legs use a `0.25` multiplier and heads use `2` by default; chest and stomach use `1`.
When a bullet hits a limb in front of another body part, the addon prefers the highest configured
multiplier among the hitboxes intersected along the forward bullet path through that same target.
The head is excluded from selection: original head hits keep their head multiplier, and other hits
cannot be promoted to the head multiplier.

## Installation

Place this folder in `garrysmod/addons/better-damage` and restart the server or start a new map.

## Configuration

Run these ConVars in the **server console** or through authorized RCON. Changes take effect on the next hit.
Settings are archived by the engine; add desired values to `garrysmod/cfg/server.cfg` for explicit startup settings.
Clients cannot change server policy through their local console.

| ConVar | Default | Range / purpose |
| --- | --- | --- |
| `better_damage_enabled` | `1` | 0 disables the addon; 1 enables it |
| `better_damage_players` | `1` | 0 disables scaling for players; 1 enables it |
| `better_damage_npcs` | `1` | 0 disables scaling for NPCs; 1 enables it |
| `better_damage_prefer_higher_damage` | `1` | 0 uses the original hit group; 1 checks for a higher multiplier |
| `better_damage_average_multipliers` | `0` | 0 disables averaging; 1 averages distinct intersected body hit groups, overriding highest-multiplier selection |
| `better_damage_head` | `2` | 0–10 multiplier |
| `better_damage_chest` | `1` | 0–10 multiplier |
| `better_damage_stomach` | `1` | 0–10 multiplier |
| `better_damage_left_arm` | `0.25` | 0–10 multiplier |
| `better_damage_right_arm` | `0.25` | 0–10 multiplier |
| `better_damage_left_leg` | `0.25` | 0–10 multiplier |
| `better_damage_right_leg` | `0.25` | 0–10 multiplier |

For example, reduce leg damage to 25% and double head damage:

```text
better_damage_left_leg 0.25
better_damage_right_leg 0.25
better_damage_head 2
```

A multiplier of `1` leaves damage unchanged, `0` scales damage to zero, and `2` doubles it.
These are **additional multipliers**, applied alongside the gamemode's existing scaling and armor rules.
For example, a limb hit that normally deals 20 damage deals 10 with a multiplier of `0.5`,
assuming no other addon subsequently replaces that damage.

## Compatibility

Uses [PlayerTraceAttack](https://wiki.facepunch.com/gmod/GM:PlayerTraceAttack) and
[ScaleNPCDamage](https://wiki.facepunch.com/gmod/GM:ScaleNPCDamage) without overriding gamemode methods
or stopping other hooks. Player scaling applies to bullet hits. NPC scaling applies to hits dispatched
through the NPC hit-group hook. Explosions, falls, and custom weapons that bypass these hooks are unaffected.
Generic, gear, and unknown hit groups are unchanged and are not promotion candidates.
Models must provide the appropriate hit groups.
This addon changes damage, not hitboxes, bullet traces, or lag compensation.

Player selection uses the actual trace direction, including bullet spread, and the trace's remaining
distance. It checks the active hitbox set in bone space and stops at intervening world geometry or
other solid entities. Only the original victim takes damage, once; this is not bullet penetration.
Equal multipliers keep the original hit group. Setting `better_damage_prefer_higher_damage 0`
restores scaling solely by the original hit group when averaging is also disabled.

Selection changes **only this addon's multiplier**. The engine and gamemode still see the original
hit group for their own scaling, armor, effects, and headshot reporting. For example, an arm hit
promoted to the chest multiplier still receives any gamemode arm penalty. Arbitrary gamemode rules
cannot be ranked by these ConVars, so this does not guarantee the highest final damage across all gamemodes.

NPCs do not expose the player trace hook. Their selection uses damage position and damage-force direction,
which follows the flight direction for standard bullets. Zero-force bullets retain the original NPC hit group;
custom redirected forces can give incorrect NPC selection. NPC scans are limited to twice the target's
bounding radius because their hook does not expose the bullet range. Player scans use the same bound
in addition to the remaining bullet range. Missing bone data retains the original selection.
Hull bullets are checked along their center line. Custom models, scaled bones, and lag-compensated
moving targets need verification in the intended server environment.

Other addons that replace damage or stop these hooks can affect the result; hook execution order is not guaranteed.

## Optional averaging

Set better_damage_average_multipliers to 1 in the server console to average the multipliers of
distinct intersected body hit groups, including the original hit group. Each group counts once,
even if several of its hitboxes intersect the path. Chest and stomach are included; the head,
generic, gear, and unknown groups remain excluded. Direct head hits retain their head multiplier.

For example, an arm at 0.25 and chest at 1 produce (0.25 + 1) / 2 = 0.625.
Lower multipliers also participate, so averaging can reduce damage compared with the original hit.
A lone hit or an unavailable continuation path keeps its original multiplier.

This archived server ConVar defaults to 0 and applies on the next hit. When enabled it takes
precedence over better_damage_prefer_higher_damage, even if that setting is 0. Disable averaging
to restore the existing preference setting. Other server enable switches still apply.

Manual in-game checks (outstanding):

- Compare arm/chest alignment with averaging off and on: highest 1 versus average 0.625.
- Intersect several hitboxes from one group and verify it is counted only once.
- Check a single limb, zero multipliers, lower-valued groups behind a higher-valued original hit,
  direct head hits, and a head behind a limb.
- Toggle both selection ConVars live, test players and NPCs, and verify persistence after restart.
- Compare tick time during sustained fire and shotgun bursts with averaging enabled and disabled.
