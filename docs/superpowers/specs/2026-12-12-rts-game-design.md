# Light RTS — Design

Date: 2026-12-12
Status: approved by owner (2026-12-12)

## 1. Intent

The owner wants a **finished, playable real-time strategy game** in the spirit of
C&C: Generals, but much lighter. You build a base, collect money, train an
army and destroy the enemy base. It's one map, played against a computer
opponent. The owner doesn't want to learn game programming: Claude writes all
the code, and the owner plays it and will host it in their own GitHub repo.

It must be an **original game**. It can use the same genre and mechanics, but
no names, factions, characters, units, art, sounds, maps or UI copied from
Generals or any other existing game.

## 2. Goals, non-goals, anti-goals

**Goals (owner's decisions)**
- Base building: keep.
- Collecting money: keep.
- 3 combat unit types.
- 2 factions.
- One map, player vs. AI.
- 3D low-poly graphics in Godot 4 (owner picked this after seeing mockups in `mockups/`).

**Explicitly dropped (owner's decisions)**
- General powers / promotion abilities.
- Superweapons.
- Story campaign.

**Non-goals for v1 (Claude's calls, to keep it light; can be added later)**
- Fog of war / shroud. Both sides see the whole map, and the AI only uses information the player can also see. The AI and the minimap should both go through one "is this visible to side X" check (always true in v1), so fog of war can be added later without a redesign.
- Multiplayer of any kind.
- More than one map, map editor, skirmish settings beyond picking a faction.
- Builder/dozer units. Buildings are bought from the sidebar instead (see §5.4).
- Selling or repairing buildings, unit veterancy, walls, defensive towers, aircraft, naval units.
- Control groups (Ctrl+1–9), attack-move, formations.
- Background music. Sound effects are in scope (§7).
- Save/load mid-match.
- Difficulty levels. There's a single "normal" AI.

**Anti-goals (would make it a failure even if it works)**
- Looks or reads like a copy of Generals: USA/China/GLA style factions, their unit names, their art or UI.
- Scope so large the game never reaches "playable start to finish".
- An AI that cheats (free money, map hacks beyond what the player sees, faster build times).
- Frame drops on the owner's PC during normal fights.

## 3. Constraints

- **Engine:** Godot 4, latest stable 4.x release at install time. **Language:** GDScript.
- **Renderer:** Forward+ (Vulkan). Owner's PC: NVIDIA RTX 4070 Laptop GPU (driver 595, Vulkan ICD present), 32 threads, 30 GB RAM, Linux.
- **Godot is not installed yet.** First step is installing the official Godot 4 Linux build (single executable). The same binary is used headless for automated tests.
- **Target platform:** Linux desktop (primary). Keep a Windows export preset working, but it's untested by the owner.
- **No external art.** All models are built from Godot primitive meshes (Box, Cylinder, Prism, Sphere) assembled in scenes, with flat colors and per-faction team-color materials. This matches `mockups/option3_3d_lowpoly.png`.
- **Assets that do come from outside** (sound effects only) must be CC0 or equivalent, with the source recorded in `CREDITS.md`.
- **Performance target:** steady 60 FPS at 1920×1080 on the owner's PC with ~150 units alive in total.
- The project folder isn't a git repo yet. The owner will create the GitHub repo.

## 4. Approaches considered

| # | Approach | Trade-off | Outcome |
|---|----------|-----------|---------|
| 1 | Godot 4, 2D top-down | Fastest to finish, simplest picking/pathing, runs anywhere; looks less like the genre's 3D games | Claude's recommendation |
| 2 | Browser game (JavaScript) | No install, shareable via GitHub Pages; no engine help (pathfinding, physics, UI) so more custom code; not Godot | Rejected: owner wants Godot |
| 3 | **Godot 4, 3D low-poly** | Looks closer to the genre; more work (3D camera, 3D picking, navmesh, models from primitives) | **Picked by owner.** Their PC handles it easily, and Godot 4's 3D navigation and rendering cover the hard parts |

## 5. Game design

### 5.1 Match flow
1. **Main menu:** New Game (pick faction: Azure Coalition or Crimson Front; the AI gets the other one), Quit.
2. Match starts with each side having **1 HQ, $5,000**, and nothing else.
3. Players build a base, harvest, train an army and attack.
4. **Victory:** every enemy building is destroyed. **Defeat:** every one of your buildings is destroyed. Units left alive don't count.
5. **End screen:** Victory/Defeat, match time, units built, units lost, buildings destroyed. Buttons: Play Again, Main Menu.
6. **Esc** opens the pause menu (Resume, Restart, Main Menu, Quit). The game is paused while it's open.

### 5.2 Factions (original)
Both factions have the same buildings and the same 4 unit roles. They differ in **team color, model details and stats**, so each plays a little differently:

| Faction | Color | Style | Stat modifiers vs. base table |
|---------|-------|-------|-------------------------------|
| **Azure Coalition** | Blue | Fast, cheaper, lighter | base values |
| **Crimson Front** | Red | Slow, tough, pricier | HP ×1.25, speed ×0.85, cost ×1.15, build time ×1.1 |

Model differences are small: for example, Crimson tanks get a wider body and a twin barrel, and Azure tanks a sleeker body. This is enough to tell them apart at a glance.

### 5.3 Units

Three combat units in a counter triangle: **Soldier beats Rocket Soldier, Rocket Soldier beats Tank, Tank beats Soldier.** Plus the Harvester, which can't fight.

Base stats (Azure). These are starting values for balancing and will change in playtesting:

| Unit | Built at | Cost | Build time | HP | Armor | Speed (m/s) | Range (m) | Weapon | Damage / reload |
|------|----------|------|-----------|----|-------|-------------|-----------|--------|-----------------|
| Soldier | Barracks | $150 | 5 s | 100 | Infantry | 4.0 | 10 | Bullets | 10 / 0.8 s |
| Rocket Soldier | Barracks | $300 | 8 s | 90 | Infantry | 3.5 | 14 | Rocket | 50 / 2.5 s |
| Tank | War Factory | $800 | 12 s | 500 | Vehicle | 6.0 | 13 | Cannon (2 m splash) | 60 / 2.0 s |
| Harvester | War Factory | $1,200 | 15 s | 600 | Vehicle | 5.0 | — | none | — |

Damage multipliers (weapon vs. armor):

| Weapon \ Armor | Infantry | Vehicle | Building |
|----------------|----------|---------|----------|
| Bullets | 1.0 | 0.25 | 0.2 |
| Rocket | 0.3 | 2.0 | 1.0 |
| Cannon | 1.25 | 0.8 | 1.2 |

**Unit behavior**
- Idle units automatically attack enemies that come within their range. They don't chase more than ~15 m from where they were standing, then return.
- Units given a move order ignore enemies until they arrive.
- An attack order makes the unit chase the target until it's dead or the order changes.
- Weapons deal instant damage on fire, shown with a visual: tracer, rocket trail or cannon shell. No physics projectiles. Cannon splash hurts enemies only (no friendly fire).
- Harvester loop: drive to the nearest ore field with ore left, collect for 6 s (one load = $300), drive to the nearest own Refinery, unload for 2 s (money added), repeat. If its field runs out, it moves to the next nearest one. If there's no refinery, it waits.

### 5.4 Buildings and construction

Construction works like a classic sidebar RTS, with no builder units:
1. Click a building button in the sidebar. It takes **money up front** and builds over its build time, with progress shown on the button.
2. When it's ready, the button says READY. Click it, and a ghost of the building follows the mouse: green if it can be placed, red if not.
3. Left-click places it instantly, and right-click or Esc cancels placement (it stays READY).
4. A placement is valid if it's on flat buildable ground, isn't overlapping anything, and is **within 20 m of one of your own buildings**.
5. Only one building can be in progress at a time, and a READY building that hasn't been placed yet still takes that slot. Each factory has its own unit queue of up to 5. With more than one factory of a type, a new order goes to the factory with the shortest queue, and the button shows the total count. Clicking a queued item, or an in-progress or READY building, cancels it and refunds the **full** cost.
6. The 20 m rule is measured edge to edge, between the new building's footprint and the nearest own building's footprint.

| Building | Cost | Build time | HP | Power | Requires | Produces |
|----------|------|-----------|----|-------|----------|----------|
| HQ | — (start only) | — | 3000 | +0 | — | buildings (via sidebar) |
| Power Plant | $500 | 10 s | 800 | +100 | HQ | — |
| Barracks | $600 | 12 s | 1000 | −20 | Power Plant | Soldier, Rocket Soldier |
| Refinery | $1,500 | 15 s | 1200 | −30 | Power Plant | comes with 1 free Harvester |
| War Factory | $2,000 | 20 s | 1500 | −40 | Refinery | Tank, Harvester |

- **Power:** if total power used is more than total produced, all production (buildings and units) runs at **half speed** and the power bar turns red. Nothing else changes.
- The HQ can't be built again. When a factory is selected, right-clicking the ground sets its **rally point**, and new units go there.
- Destroyed buildings leave a scorch mark and a short explosion effect, and are removed.
- Faction modifiers apply to buildings too (Crimson: HP ×1.25, cost ×1.15, build time ×1.1).

### 5.5 Economy
- Money comes only from harvesting ore. There's no passive income.
- **Ore fields** (yellow crystals) are finite. Crystals visibly shrink or disappear as a field empties.
  - 1 field next to each base: $10,000 each.
  - 2 contested fields in the middle of the map: $15,000 each.
- Total ore on the map is $50,000, enough for a 20–30 minute match. If both sides run dry, the match continues with whatever armies remain.

### 5.6 Map
- One handmade map of about **160 × 160 m**. It's flat, but blocked by obstacles: tree clusters, rock groups, a pond, and a couple of low ridges made of meshes. Units path around all of them.
- **Mirror-symmetric** for fairness. Player base in the south-west corner, AI base in the north-east. Ore placement as in §5.5.
- At least two clear routes between the bases (the middle and a flank) so attacks aren't all funneled into one choke point.
- A dirt road texture/tint shows the main routes. This is decoration only.

### 5.7 Camera and controls
- **Camera:** tilted ~55° down, fixed rotation (no rotating), perspective. Pan with WASD/arrow keys, by touching the screen edge with the mouse, or by dragging with the middle mouse button. Zoom with the mouse wheel between a close and a far limit. Camera stays inside the map bounds. Starts centered on the player's HQ. Clicking the minimap jumps the camera there.
- **Selection:** left-click a unit or building; left-drag draws a box that selects your units only (not buildings); Shift+click / Shift+drag adds to the selection. Clicking empty ground deselects.
- **Orders** (right-click): on ground = move; on an enemy unit/building = attack; Harvester on an ore field = harvest there; factory selected = set rally point.
- **X** = stop (S is taken by WASD camera pan). **Esc** = cancel placement, otherwise pause.
- **Feedback:** green selection rings under selected units, health bars over damaged or selected units/buildings, a small marker where a move order was given.

### 5.8 HUD (see the mockups for layout)
A right sidebar about 240 px wide, containing:
- Faction name, and a **minimap** showing the terrain, both sides' units and buildings as colored dots, and the camera view rectangle.
- **Money** and a **power bar** (used / produced).
- Two tabs: **Build** (4 buildings) and **Units** (4 units). Buttons show icon, name and cost. They're greyed out if the prerequisite is missing, and dimmed if you can't afford them. Hover shows a tooltip with stats and what it's good against. Production progress is shown on the button, and the queue count as a number.
- **Selection panel** at the bottom: what's selected (e.g. "4 Tanks"), with HP for a single selection.
- Short status messages: "Unit ready", "Building ready", "Not enough money", "Low power", "Base under attack".

### 5.9 Computer opponent (one difficulty, no cheating)
The AI follows the same rules, economy and build times as the player.
- **Build order:** Power Plant → Refinery → Barracks → Power Plant → War Factory → Refinery #2 → more Power Plants as needed. It rebuilds destroyed buildings when it can afford to.
- **Economy:** keeps 2 harvesters per refinery, and replaces lost ones first.
- **Army:** trains a mix. It looks at the player's army composition and favors the counter (more Rocket Soldiers if the player has many Tanks, and so on).
- **Placement:** picks valid spots near its HQ using the same rule as the player (§5.4).
- **Attacks in waves:** the first wave attacks when its army is worth about $2,500, or around 5–6 minutes in. Each later wave needs ~25% more value. Waves target the nearest player building, and fight units they meet on the way.
- **Defense:** if its buildings are attacked, idle units and the current wave (if close) come back to defend.
- It must lose to a reasonable player and still be a real threat to someone who doesn't build an army.

## 6. Visual style
- Low-poly, flat colors, matching `mockups/option3_3d_lowpoly.png`: grey concrete buildings with team-color roofs and stripes, dark treads, green grass ground with dirt patches, yellow ore crystals, faceted cone trees.
- One directional light (sun) with shadows, plus some ambient/environment light. Distant haze is optional.
- Effects with GPU particles: muzzle flashes, tracers, rocket smoke trails, explosions (unit death, building destroyed), harvester dust, scorch decals.
- Health bars and selection rings must stay readable at every zoom level.

## 7. Audio
- Short sound effects: rifle, rocket launch, cannon, explosion (small/large), building placed, building ready, unit ready, harvester unload, UI click, "base under attack" alert tone.
- CC0 sources only (e.g. Kenney.nl packs), credited in `CREDITS.md`. If a sound is missing, it's silent rather than borrowed from another game.
- Master volume slider in the pause menu.

## 8. Quality bar / done means
- A full match can be played start to finish against the AI with each faction, ending in Victory or Defeat, with no crashes or soft-locks.
- Automated headless tests cover the rules: damage multipliers and faction modifiers, costs/refunds, production queue and power slowdown, prerequisites, placement validity, harvester money flow, and the victory/defeat condition.
- A short manual playtest checklist in the repo (`docs/PLAYTEST.md`) is run before calling it done.
- Runs at the performance target in §3.
- `README.md` explains how to install Godot, open and run the project, controls, and how to export a build.

## 9. Left to the builder
- Godot project structure, scene/script organization, how stats are stored (e.g. Resource files per unit/building with faction modifiers applied on load).
- Navigation details: NavigationRegion3D baking, how placed buildings block paths (runtime rebake or obstacle carving), local avoidance settings.
- Picking/selection implementation (physics raycasts, screen-space box projection).
- Exact map layout within §5.6's rules, and exact model shapes within §6.
- Test framework choice (e.g. GUT addon or a small custom headless runner).
- Exact balance numbers after playtesting, keeping the counter triangle in §5.3.
