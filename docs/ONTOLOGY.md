# Crystal Front: Ontology

This file lists the concepts in the game, the links between them, and the real objects
(units, buildings, factions) that exist. Every concept also points to the code file that owns it.
All numbers are copied from the code and the `data/` files.

## 1. Concept map

### What belongs to what

```
Match
├── Game map
│   ├── Ore field ×4
│   └── Obstacle (trees, rocks, pond, ridge)
└── Game
    ├── Side ×2  (side 0 = player, side 1 = computer)
    │   ├── Faction
    │   ├── Money
    │   ├── Power
    │   └── Build slot
    └── Entity  (anything with a side and HP)
        ├── Unit
        │   └── Harvester
        └── Building
            ├── Factory  (Barracks, War Factory) → has a production queue
            └── Refinery
```

### Money

```mermaid
flowchart TB
    Harvester -->|collects ore from| OreField[Ore field]
    Harvester -->|unloads at| Refinery
    Refinery -->|gives| Money
    Orders -->|spends| Money
```

### Production

```mermaid
flowchart TB
    BuildSlot[Build slot] -->|makes| Building
    Factory -->|queue trains| Unit
    PowerPlant[Power Plant] -->|makes| Power
    Power -->|low power halves speed of| BuildSlot
    Power -->|low power halves speed of| Factory
```

### Who controls what

```mermaid
flowchart TB
    Player[Player input] -->|controls side 0| Orders
    AI[AI controller] -->|controls side 1| Orders
    AI -->|asks| Brain[AI brain]
    Orders -->|queues and places| Production[Units and buildings]
```

## 2. Glossary

| Concept | Meaning | Code |
| --- | --- | --- |
| **Match** | One game on the map. Sets up both sides, bakes the navmesh, spawns the two HQs, and ends the game. | `scripts/game/match.gd` |
| **Game** | Match-wide state (autoload): the two sides, the list of all living entities, match time, and match signals. | `scripts/autoload/game.gd` |
| **Side** | One player. Side 0 is the human; side 1 is the computer. A side has a faction, money, power, a building count, a build slot and statistics. | `scripts/core/side_state.gd` (`SideState`) |
| **Faction** | One of the two teams. It has a color and four multipliers (HP, speed, cost, build time). | `data/faction_def.gd`, `data/factions/*.tres` |
| **Definition (Def)** | The base stats of one unit type or building type. They are stored as data, not code. | `data/unit_def.gd`, `data/building_def.gd`, `data/units/*.tres`, `data/buildings/*.tres` |
| **Defs** | The list of all unit, building and faction IDs, and how to load each one. | `data/defs.gd` |
| **Stats** | Applies a faction's multipliers to a definition. Cost is rounded to the nearest 5. | `scripts/core/stats.gd` |
| **Entity** | Anything that has a side and hit points: a unit or a building. | `scenes/entities/entity.gd` |
| **Unit** | An entity that moves. It moves on the navmesh, fires its weapon, and follows move, attack and stop orders. When idle, it attacks enemies in range. | `scenes/units/unit.gd` |
| **Harvester** | A unit with no weapon. It carries ore from ore fields to a refinery. | `scenes/units/harvester.gd` |
| **Building** | An entity that stays in place. It counts toward its side's buildings and power. A factory building also trains units. | `scenes/buildings/building.gd` |
| **Factory** | A building whose `produces` list is not empty (Barracks, War Factory). It has its own production queue and a rally point. | `scenes/buildings/building.gd` |
| **Production queue** | A first-in, first-out list of things being built. | `scripts/core/production_queue.gd` |
| **Build slot** | A side's single building production queue (size 1, hold mode). A finished building waits there as READY until the player places it. | `SideState.build_slot` |
| **Power** | Power plants produce power; other buildings use it. When used > produced, the side has *low power* and all production runs at half speed. | `SideState.production_speed()` |
| **Money** | Starts at 5000 for each side. It comes only from harvesting ore. | `SideState`, `Game.setup_sides()` |
| **Ore field** | A field of yellow crystals with a limited amount of ore. The crystals shrink as the field empties. | `scenes/ore/ore_field.gd` |
| **Obstacle** | Trees, rocks, a pond or a ridge. Units cannot walk through it and buildings cannot be placed on it. | `scenes/map/obstacle.gd` |
| **Game map** | The 160 × 160 m battlefield: ground, obstacles, ore fields, start positions and the navmesh. | `scenes/map/game_map.gd`, `scenes/map/map01.tscn` |
| **Rally point** | Where a factory sends its new units. Harvesters ignore it and go straight to work. | `Building.set_rally()` |
| **Orders** | The only code that spends or refunds money. It queues units, starts buildings, cancels them, and places buildings. Both the player and the AI use it. | `scripts/game/orders.gd` |
| **Placement rules** | Where a building may go. | `scripts/core/placement_rules.gd` |
| **Combat rules** | Damage per weapon type against each armor type. | `scripts/core/combat_rules.gd` |
| **Selection rules** | Box selection, and what a right-click means. | `scripts/core/selection_rules.gd` |
| **Player input** | The human's mouse and keyboard: selection, right-click orders, stop, and the building ghost shown while placing. | `scripts/game/player_input.gd` |
| **AI brain** | The computer's decisions as pure rules: what to build, which unit to train, when to attack. | `scripts/core/ai_brain.gd` |
| **AI controller** | Plays side 1 once per second using the AI brain, `Orders`, and unit orders. | `scripts/game/ai_controller.gd` |
| **HUD** | The sidebar (minimap, money, power, BUILD/UNITS tabs, selection panel) and the message feed. | `scenes/hud/*.gd`, `scripts/core/hud_rules.gd` |
| **Camera** | The tilted RTS camera: pan, zoom, and stay inside the map. | `scenes/camera/rts_camera.gd` |
| **Effects / Sfx** | Visual effects (tracers, explosions, scorch marks, dust) and pooled sounds (autoloads). | `scripts/autoload/effects.gd`, `scripts/autoload/sfx.gd` |
| **Menus** | Main menu (pick a faction, set the volume), pause menu, end screen. | `scenes/menus/*.gd` |

## 3. Instances

### Factions

| ID | Name | HP × | Speed × | Cost × | Build time × |
| --- | --- | --- | --- | --- | --- |
| `azure` | Azure Coalition (blue) | 1.0 | 1.0 | 1.0 | 1.0 |
| `crimson` | Crimson Front (red) | 1.25 | 0.85 | 1.15 | 1.1 |

The player picks a faction. The computer gets the other one.
The numbers below are base (Azure) values. Crimson's values are these numbers times its multipliers.

### Units

| ID | Name | Cost | Build time (s) | HP | Armor | Speed | Range | Weapon | Damage | Reload (s) | Splash | Made at |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `soldier` | Soldier | 150 | 5 | 100 | infantry | 4.0 | 10 | bullets | 10 | 0.8 | 0 | Barracks |
| `rocket_soldier` | Rocket Soldier | 300 | 8 | 90 | infantry | 3.5 | 14 | rocket | 50 | 2.5 | 0 | Barracks |
| `tank` | Tank | 800 | 12 | 500 | vehicle | 6.0 | 13 | cannon | 60 | 2.0 | 2.0 | War Factory |
| `harvester` | Harvester | 1200 | 15 | 600 | vehicle | 5.0 | – | none | – | – | – | War Factory |

### Buildings

| ID | Name | Cost | Build time (s) | HP | Power | Needs | Trains | Footprint (m) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `hq` | Headquarters | – | – | 3000 | 0 | – | – | 10 × 8 |
| `power_plant` | Power Plant | 500 | 10 | 800 | +100 | HQ | – | 5 × 6 |
| `barracks` | Barracks | 600 | 12 | 1000 | −20 | Power Plant | Soldier, Rocket Soldier | 7 × 5 |
| `refinery` | Refinery | 1500 | 15 | 1200 | −30 | Power Plant | – (comes with 1 free Harvester) | 8 × 6 |
| `war_factory` | War Factory | 2000 | 20 | 1500 | −40 | Refinery | Tank, Harvester | 9 × 7 |

The HQ cannot be built or rebuilt. Each side starts with one.

### Ore fields on map01

| Field | Ore |
| --- | --- |
| One next to each base (2 fields) | 10,000 each |
| Two in the middle of the map | 15,000 each |
| **Total** | **50,000** |

## 4. Relations and rules

### Tech tree

```
HQ ──► Power Plant ──► Barracks     ──► Soldier, Rocket Soldier
                   └─► Refinery ──► War Factory ──► Tank, Harvester
```

- A building can be built when its `requires` building exists (`SideState.meets_requirement`).
- A unit can be trained when a building of its `produced_at` type exists.

### Combat (weapon × armor)

| Weapon | vs infantry | vs vehicle | vs building |
| --- | --- | --- | --- |
| bullets | 1.0 | 0.25 | 0.2 |
| rocket | 0.3 | 2.0 | 1.0 |
| cannon | 1.25 | 0.8 | 1.2 |

- Damage = base damage × the number in the table.
- Buildings always have armor type `building`.
- A cannon hit also does splash damage: 50% of the hit to other enemies within the splash radius.
- Counters: Soldier beats Rocket Soldier, Rocket Soldier beats Tank, Tank beats Soldier.

### Economy loop

1. A Harvester drives to the nearest ore field that still has ore.
2. It collects one load (300 ore) in 6 s.
3. It drives to the dock of its side's nearest Refinery and unloads in 2 s. The side gets +300 money.
4. It repeats. If its side has no refinery, it waits and keeps its load.

Harvester states: `SEEK → TO_FIELD → COLLECTING → TO_REFINERY → UNLOADING`, plus `WAITING`.
A manual move pauses the loop. A harvest order or stop (X) starts it again.

### Production

- **Buildings:** each side builds one building at a time in its build slot. When it is READY, the player places it.
- **Units:** each factory has its own queue of up to 5 units. A new order goes to the least busy factory of the right type.
- **Cancel:** gives back the full cost.
- **Low power:** factory queues and the build slot both run at half speed.

### Placement

A building can be placed when its footprint:
- is inside the map,
- does not overlap a building, obstacle, ore field or unit,
- is within 20 m (edge to edge) of one of its side's buildings.

### Orders (right-click)

| Selection | Right-click on | Result |
| --- | --- | --- |
| Units | Ground | Move (the group spreads out on a grid with 1.5 m spacing) |
| Units | Enemy unit or building | Attack |
| Units with a Harvester | Ore field | Harvest |
| Only a factory | Anywhere | Set rally point |

Unit order states: `IDLE`, `MOVE`, `ATTACK`. An idle unit attacks enemies in range, chases up to 15 m,
then goes back to where it was standing.

### Computer opponent

- **Build order:** Power Plant → Refinery → Barracks → Power Plant → War Factory → Refinery.
  After that, it builds another Power Plant when spare power is under 40.
  It rebuilds missing buildings.
- **Harvesters:** it keeps 2 per refinery.
- **Army:** it trains the counter to the enemy's most common combat unit.
  If it cannot train that counter, it rotates through the combat units it can train.
- **Attack waves:** wave *n* attacks when the army is worth 2500 × 1.25ⁿ.
  If the army is not big enough, the first wave goes anyway after 330 s.
  After 330 s, any army also attacks once income has stopped for 90 s.
- **Defense:** when one of its buildings is attacked, its units attack the attacker. Units already fighting
  another unit keep fighting. Units in an attack wave that are more than 40 m from the base keep going.
- It follows the same rules as the player: same money, same build times, and it acts only through `Orders`.

### Win condition

A side **loses when it has no buildings left**. Units still alive do not save it.
When this happens, the game pauses and shows the end screen (`Match._on_entity_died`).

## 5. Code layers

| Layer | Folder | Contains |
| --- | --- | --- |
| Data | `data/` | Definitions (units, buildings, factions) and the `Defs` list |
| Pure rules | `scripts/core/` | Side state, stats, combat, placement, selection, production queue, AI brain, HUD rules. No scene access, so tests can check them directly. |
| World objects | `scenes/` | Entity, Unit, Harvester, Building, Ore field, Obstacle, Game map, Camera, HUD, Menus |
| Match control | `scripts/game/` | Match, Orders, Player input, AI controller |
| Global services | `scripts/autoload/` | Game, Effects, Sfx, DebugTools |
| Tests | `tests/` | Test runner, one test file per area |

## 6. Not in the game (v1)

These come from the design doc's non-goals (`docs/superpowers/specs/2026-12-12-rts-game-design.md` §2):

- Fog of war (`Game.is_visible_to` is always true, so fog can be added later).
- Multiplayer, more maps, save/load, difficulty levels.
- Builder units, selling or repairing buildings, walls, towers, aircraft, ships.
- Control groups, attack-move, formations, background music.
- General powers, superweapons, campaign (dropped by the owner).
