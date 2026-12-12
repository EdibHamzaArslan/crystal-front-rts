# Crystal Front — Milestone 1: Core Rules and World

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Lay the foundation. Every game rule (stats, combat, money, power, production queue, placement) is pure code with headless tests. The map, navigation and camera exist. Combat units move, auto-attack and die correctly in a test arena.

**Read first:** the overview `docs/superpowers/plans/2026-12-12-crystal-front-rts.md` (Global Constraints, Review Focus, File Structure, test command) and the spec `docs/superpowers/specs/2026-12-12-rts-game-design.md`. Task numbers are shared across all three milestones, so "Task 12" means the same task everywhere.

**Starts from:** an empty repo (only docs, mockups and `tools/mockup_art.py`).

## Done when

- [ ] Godot 4.8 is installed at `~/.local/bin/godot`, and the project opens without errors.
- [ ] `godot --headless --path . tests/test_runner.tscn` prints `PASSED n` and exits 0. It covers: `test_sanity`, `test_combat`, `test_defs`, `test_side_state`, `test_production_queue`, `test_placement`, `test_map`, `test_camera`, `test_units`.
- [ ] A failing assert makes the runner print `FAILED` and exit 1 (proved in Task 1).
- [ ] All unit, building and faction numbers match the spec, including the Crimson modifiers, and the counter triangle holds (soldier > rocket soldier > tank > soldier).
- [ ] `map01` has a navmesh path between the two bases, 4 ore fields worth $50,000 in total, and point-symmetric obstacles.
- [ ] A screenshot of `tests/visual_map.tscn` looks like `mockups/option3_3d_lowpoly.png`: low-poly, flat colors, shadows on.
- [ ] Soldier, rocket soldier and tank scenes exist with Azure and Crimson models. In the arena they obey move/attack/stop orders, auto-attack, leash back, deal splash damage, and dying targets cause no errors (Review Focus 2).
- [ ] One commit per task (5 commits).

**Not in this milestone:** buildings, harvesting, player mouse control, HUD, AI, menus, effects, sound. There's no playable scene yet.

---

### Task 1: Install Godot, scaffold the project, test runner

**Files:**
- Create: `project.godot`, `icon.svg`, `.gitignore`, `README.md` (stub: what it is + how to run tests), `tests/test_runner.tscn`, `tests/test_runner.gd`, `tests/test_case.gd`, `tests/test_sanity.gd`

**Interfaces:**
- Produces: `class_name TestCase extends Node` with `assert_eq(a, b, msg := "")`, `assert_true(cond, msg := "")`, `assert_almost(a: float, b: float, eps := 0.01, msg := "")`, `func wait_seconds(s: float) -> void` (awaits physics frames until `s` seconds of game time have passed), `var failures: Array[String]`. The runner discovers `tests/test_*.gd`, adds each as a child of the runner, awaits every `test_*` method via `await Callable(t, name).call()`, frees it, resets `Engine.time_scale = 1.0` and calls `Game.reset()` between files once Game exists (guard with `has_node("/root/Game")`). It honors `--only=<file stem>` from `OS.get_cmdline_user_args()`.

- [ ] **Step 1: Install Godot 4.8**

```bash
mkdir -p ~/.local/share/godot ~/.local/bin && cd ~/.local/share/godot
curl -fLO https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
unzip -o Godot_v4.8-stable_linux.x86_64.zip && ln -sf "$PWD/Godot_v4.8-stable_linux.x86_64" ~/.local/bin/godot
godot --version
```
Expected: `4.8.stable.official...`

- [ ] **Step 2: Create `project.godot`.** App name "Crystal Front", main scene `res://scenes/menus/main_menu.tscn` (doesn't exist yet), Forward+ renderer, window 1920×1080 with stretch mode `canvas_items`, the physics layer names above, and input actions `cam_left/right/up/down` (A/D/W/S + arrows), `stop` (X), `pause` (Esc), `add_select` (Shift). `.gitignore`: `.godot/`, `*.import` is **kept** (Godot 4 needs it), `export/`.

- [ ] **Step 3: Write `tests/test_sanity.gd`**

```gdscript
extends TestCase
func test_math() -> void:
    assert_eq(1 + 1, 2)
func test_await_works() -> void:
    await wait_seconds(0.1)
    assert_true(true)
```

- [ ] **Step 4: Implement the runner and `TestCase`, then run `godot --headless --path . --import` once and the test command.** Expected: `PASSED 2`, exit 0.

- [ ] **Step 5: Prove failure is reported.** Temporarily change `assert_eq(1 + 1, 2)` to `3`, run, expect `FAILED 1: test_sanity.test_math` and `echo $?` → `1`. Revert.

- [ ] **Step 6: Commit** `chore: scaffold Godot 4.8 project and headless test runner`

---

### Task 2: Data definitions, faction stats, combat rules

**Files:**
- Create: `data/unit_def.gd`, `data/building_def.gd`, `data/faction_def.gd`, `data/defs.gd`, `data/units/{soldier,rocket_soldier,tank,harvester}.tres`, `data/buildings/{hq,power_plant,barracks,refinery,war_factory}.tres`, `data/factions/{azure,crimson}.tres`, `scripts/core/combat_rules.gd`, `scripts/core/stats.gd`
- Test: `tests/test_combat.gd`, `tests/test_defs.gd`

**Interfaces:**
- Produces:
  - `class_name UnitDef extends Resource`: `id: StringName`, `display_name: String`, `description: String`, `cost: int`, `build_time: float`, `max_hp: float`, `armor: StringName` (`&"infantry"|&"vehicle"`), `speed: float`, `attack_range: float`, `weapon: StringName` (`&"bullets"|&"rocket"|&"cannon"|&""`), `damage: float`, `reload: float`, `splash_radius: float`, `produced_at: StringName`, `scene_path: String`.
  - `class_name BuildingDef extends Resource`: `id`, `display_name`, `description`, `cost: int`, `build_time: float`, `max_hp: float`, `power: int` (+produced / −used), `requires: StringName` (`&""` = none), `produces: Array[StringName]`, `footprint: Vector2` (meters, X×Z), `scene_path: String`, `buildable: bool` (false for HQ).
  - `class_name FactionDef extends Resource`: `id`, `display_name`, `color: Color`, `hp_mul`, `speed_mul`, `cost_mul`, `time_mul: float`.
  - `class_name Defs` (static): `unit(id) -> UnitDef`, `building(id) -> BuildingDef`, `faction(id) -> FactionDef`, `UNIT_IDS := [&"soldier", &"rocket_soldier", &"tank", &"harvester"]`, `BUILD_IDS := [&"power_plant", &"barracks", &"refinery", &"war_factory"]`, `def_of(id) -> Resource` (unit or building).
  - `class_name Stats` (static): `cost(def, f: FactionDef) -> int` (`snappedi(def.cost * f.cost_mul, 5)`), `build_time(def, f) -> float`, `max_hp(def, f) -> float`, `speed(def: UnitDef, f) -> float`.
  - `class_name CombatRules` (static): `MULT` table from the spec (rocket vs vehicle = **2.0**), `damage(weapon: StringName, armor: StringName, base: float) -> float`, `SPLASH_FRACTION := 0.5`.
- Footprints (plan decision): HQ 10×8, Power Plant 5×6, Barracks 7×5, Refinery 8×6, War Factory 9×7.

- [ ] **Step 1: Write the failing tests**

```gdscript
# tests/test_combat.gd
extends TestCase
func test_damage_table() -> void:
    assert_almost(CombatRules.damage(&"bullets", &"infantry", 10), 10.0)
    assert_almost(CombatRules.damage(&"bullets", &"vehicle", 10), 2.5)
    assert_almost(CombatRules.damage(&"bullets", &"building", 10), 2.0)
    assert_almost(CombatRules.damage(&"rocket", &"infantry", 50), 15.0)
    assert_almost(CombatRules.damage(&"rocket", &"vehicle", 50), 100.0)
    assert_almost(CombatRules.damage(&"cannon", &"infantry", 60), 75.0)
    assert_almost(CombatRules.damage(&"cannon", &"building", 60), 72.0)

# Lanchester strength per equal budget: dps(a->b) * hp_a / cost_a^2
func _strength(a: UnitDef, b: UnitDef) -> float:
    var dps := CombatRules.damage(a.weapon, b.armor, a.damage) / a.reload
    return dps * a.max_hp / float(a.cost * a.cost)
func test_counter_triangle_cost_efficiency() -> void:
    var s := Defs.unit(&"soldier"); var r := Defs.unit(&"rocket_soldier"); var t := Defs.unit(&"tank")
    assert_true(_strength(s, r) / _strength(r, s) >= 1.25, "soldier beats rocket")
    assert_true(_strength(r, t) / _strength(t, r) >= 1.25, "rocket beats tank")
    assert_true(_strength(t, s) / _strength(s, t) >= 1.25, "tank beats soldier")
```

```gdscript
# tests/test_defs.gd
extends TestCase
const UNITS := {  # cost, time, hp, armor, speed, range, weapon, dmg, reload
    &"soldier": [150, 5.0, 100.0, &"infantry", 4.0, 10.0, &"bullets", 10.0, 0.8],
    &"rocket_soldier": [300, 8.0, 90.0, &"infantry", 3.5, 14.0, &"rocket", 50.0, 2.5],
    &"tank": [800, 12.0, 500.0, &"vehicle", 6.0, 13.0, &"cannon", 60.0, 2.0],
    &"harvester": [1200, 15.0, 600.0, &"vehicle", 5.0, 0.0, &"", 0.0, 0.0],
}
const BUILDINGS := {  # cost, time, hp, power, requires
    &"hq": [0, 0.0, 3000.0, 0, &""],
    &"power_plant": [500, 10.0, 800.0, 100, &"hq"],
    &"barracks": [600, 12.0, 1000.0, -20, &"power_plant"],
    &"refinery": [1500, 15.0, 1200.0, -30, &"power_plant"],
    &"war_factory": [2000, 20.0, 1500.0, -40, &"refinery"],
}
func test_unit_values_match_spec() -> void: # assert each field of Defs.unit(id) equals UNITS[id]
func test_building_values_match_spec() -> void: # same for BUILDINGS; also produces: barracks [soldier, rocket_soldier], war_factory [tank, harvester]
func test_azure_is_base_values() -> void:
    var az := Defs.faction(&"azure"); var tank := Defs.unit(&"tank")
    assert_eq(Stats.cost(tank, az), 800); assert_almost(Stats.max_hp(tank, az), 500.0)
    assert_almost(Stats.speed(tank, az), 6.0); assert_almost(Stats.build_time(tank, az), 12.0)
func test_crimson_modifiers() -> void:
    var cr := Defs.faction(&"crimson")
    assert_eq(Stats.cost(Defs.unit(&"tank"), cr), 920)
    assert_almost(Stats.max_hp(Defs.unit(&"tank"), cr), 625.0)
    assert_almost(Stats.speed(Defs.unit(&"tank"), cr), 5.1)
    assert_almost(Stats.build_time(Defs.unit(&"tank"), cr), 13.2)
    assert_eq(Stats.cost(Defs.unit(&"soldier"), cr), 175)
    assert_eq(Stats.cost(Defs.building(&"war_factory"), cr), 2300)
    assert_almost(Stats.max_hp(Defs.building(&"war_factory"), cr), 1875.0)
```

- [ ] **Step 2: Run** `... -- --only=test_combat` and `--only=test_defs`. Expected: FAIL (unknown identifiers).
- [ ] **Step 3: Implement the three Resource classes, the `.tres` files with the spec values, `Defs`, `Stats`, `CombatRules`.** `scene_path` points at scenes made in Tasks 5–7 and isn't loaded yet. Descriptions are tooltip copy, e.g. Rocket Soldier: "Anti-tank infantry. Strong vs Tanks, weak vs Soldiers."
- [ ] **Step 4: Run both test files.** Expected: PASS.
- [ ] **Step 5: Commit** `feat: unit/building/faction data, faction stats and combat rules`

---

### Task 3: Side state, production queue, placement rules

**Files:**
- Create: `scripts/core/side_state.gd`, `scripts/core/production_queue.gd`, `scripts/core/placement_rules.gd`
- Test: `tests/test_side_state.gd`, `tests/test_production_queue.gd`, `tests/test_placement.gd`

**Interfaces:**
- Consumes: `Defs`, `Stats`, `BuildingDef`.
- Produces:
  - `class_name SideState extends RefCounted`: `index: int`, `faction: FactionDef`, `money: int`, `power_produced: int`, `power_used: int`, `building_counts: Dictionary`, `build_slot: ProductionQueue` (= `ProductionQueue.new(1, true)`), counters `units_built`, `units_lost`, `buildings_destroyed`, `total_income`, `total_spent: int`; signals `money_changed(money: int)`, `power_changed()`. Methods: `_init(index: int, faction: FactionDef, money: int)`, `can_afford(amount: int) -> bool`, `spend(amount: int) -> bool`, `refund(amount: int)`, `add_income(amount: int)`, `add_building(def: BuildingDef)`, `remove_building(def: BuildingDef)`, `count(id: StringName) -> int`, `meets_requirement(def) -> bool` (for a UnitDef: the `produced_at` building exists; for a BuildingDef: `requires` exists or is `&""`), `is_low_power() -> bool`, `production_speed() -> float`, `has_any_building() -> bool`. `refund` doesn't count toward `total_income`, and `spend` adds to `total_spent` (refund subtracts).
  - `class_name ProductionQueue extends RefCounted`: `_init(max_size: int, hold_finished: bool)`, `enqueue(def: Resource, cost: int, time: float) -> bool`, `cancel(i: int) -> int` (returns refund), `tick(delta: float, speed: float) -> Array[Resource]` (finished defs; in hold mode the finished item stays at the front and `tick` returns it only once), `is_ready() -> bool`, `take_ready() -> Resource`, `size() -> int`, `front_progress() -> float` (0..1), `count_of(id: StringName) -> int`, `index_of_last(id: StringName) -> int`, `front_def() -> Resource`.
  - `class_name PlacementRules` (static): `MAX_GAP := 20.0`, `edge_gap(a: Rect2, b: Rect2) -> float` (0 when touching or overlapping), `is_valid(r: Rect2, own: Array[Rect2], blockers: Array[Rect2], bounds: Rect2) -> bool`, `footprint_rect(center: Vector3, size: Vector2) -> Rect2` (XZ).

- [ ] **Step 1: Write the failing tests**

```gdscript
# tests/test_side_state.gd
extends TestCase
func _side() -> SideState: return SideState.new(0, Defs.faction(&"azure"), 5000)
func test_spend_and_refund() -> void:
    var s := _side()
    assert_true(s.spend(600)); assert_eq(s.money, 4400)
    assert_true(not s.spend(9999)); assert_eq(s.money, 4400)
    s.refund(600); assert_eq(s.money, 5000); assert_eq(s.total_spent, 0)
func test_power_and_slowdown() -> void:
    var s := _side()
    s.add_building(Defs.building(&"hq")); s.add_building(Defs.building(&"power_plant"))
    s.add_building(Defs.building(&"barracks"))
    assert_eq(s.power_produced, 100); assert_eq(s.power_used, 20)
    assert_almost(s.production_speed(), 1.0)
    s.add_building(Defs.building(&"refinery")); s.add_building(Defs.building(&"war_factory"))
    s.add_building(Defs.building(&"barracks"))   # used 110 > 100
    assert_true(s.is_low_power()); assert_almost(s.production_speed(), 0.5)
func test_requirements() -> void:
    var s := _side(); s.add_building(Defs.building(&"hq"))
    assert_true(not s.meets_requirement(Defs.building(&"barracks")))
    s.add_building(Defs.building(&"power_plant"))
    assert_true(s.meets_requirement(Defs.building(&"barracks")))
    assert_true(not s.meets_requirement(Defs.building(&"war_factory")))
    assert_true(not s.meets_requirement(Defs.unit(&"tank")))
func test_has_any_building() -> void:
    var s := _side(); assert_true(not s.has_any_building())
    s.add_building(Defs.building(&"hq")); assert_true(s.has_any_building())
    s.remove_building(Defs.building(&"hq")); assert_true(not s.has_any_building())
```

```gdscript
# tests/test_production_queue.gd
extends TestCase
var soldier := Defs.unit(&"soldier")
func test_max_five() -> void:
    var q := ProductionQueue.new(5, false)
    for i in 5: assert_true(q.enqueue(soldier, 150, 5.0))
    assert_true(not q.enqueue(soldier, 150, 5.0))
func test_tick_finishes_in_order_and_respects_speed() -> void:
    var q := ProductionQueue.new(5, false); q.enqueue(soldier, 150, 5.0); q.enqueue(soldier, 150, 5.0)
    assert_eq(q.tick(5.0, 0.5).size(), 0); assert_almost(q.front_progress(), 0.5)
    assert_eq(q.tick(5.0, 0.5), [soldier]); assert_eq(q.size(), 1)
func test_cancel_refunds_full_cost() -> void:
    var q := ProductionQueue.new(5, false); q.enqueue(soldier, 150, 5.0); q.tick(3.0, 1.0)
    assert_eq(q.cancel(0), 150); assert_eq(q.size(), 0)
func test_hold_mode_keeps_ready_item() -> void:
    var q := ProductionQueue.new(1, true); var pp := Defs.building(&"power_plant")
    assert_true(q.enqueue(pp, 500, 10.0)); assert_true(not q.enqueue(pp, 500, 10.0))
    assert_eq(q.tick(10.0, 1.0), [pp]); assert_true(q.is_ready())
    assert_eq(q.tick(10.0, 1.0).size(), 0)   # reported once
    assert_eq(q.take_ready(), pp); assert_eq(q.size(), 0)
```

```gdscript
# tests/test_placement.gd
extends TestCase
const B := Rect2(-80, -80, 160, 160)
func test_edge_gap() -> void:
    assert_almost(PlacementRules.edge_gap(Rect2(0, 0, 5, 5), Rect2(15, 0, 5, 5)), 10.0)
    assert_almost(PlacementRules.edge_gap(Rect2(0, 0, 5, 5), Rect2(3, 3, 5, 5)), 0.0)
func test_valid_near_own_building() -> void:
    var own: Array[Rect2] = [Rect2(0, 0, 10, 8)]
    assert_true(PlacementRules.is_valid(Rect2(25, 0, 5, 6), own, own, B))    # gap 15
    assert_true(not PlacementRules.is_valid(Rect2(35, 0, 5, 6), own, own, B)) # gap 25
func test_invalid_overlap_bounds_and_no_own() -> void:
    var own: Array[Rect2] = [Rect2(0, 0, 10, 8)]
    var unit_rect: Array[Rect2] = [Rect2(0, 0, 10, 8), Rect2(14, 1, 1, 1)]  # a unit standing there
    assert_true(not PlacementRules.is_valid(Rect2(12, 0, 5, 6), own, unit_rect, B))
    assert_true(not PlacementRules.is_valid(Rect2(78, 0, 5, 6), [Rect2(70, 0, 5, 5)], [], B))
    assert_true(not PlacementRules.is_valid(Rect2(12, 0, 5, 6), [], [], B))
```

- [ ] **Step 2: Run the three files.** Expected: FAIL.
- [ ] **Step 3: Implement `SideState`, `ProductionQueue`, `PlacementRules`.** Inside the queue, items are `{def, cost, time, progress}` dictionaries.
- [ ] **Step 4: Run.** Expected: PASS (plus all earlier tests).
- [ ] **Step 5: Commit** `feat: side economy/power state, production queue, placement rules`

---

### Task 4: Map, navigation, RTS camera, screenshot tool

**Files:**
- Create: `scenes/map/game_map.gd`, `scenes/map/map01.tscn`, `scenes/map/obstacle.gd`, `scenes/ore/ore_field.gd`, `scenes/ore/ore_field.tscn`, `scenes/camera/rts_camera.gd`, `scenes/camera/rts_camera.tscn`, `scripts/autoload/debug_tools.gd` (registered as autoload `DebugTools`)
- Test: `tests/test_map.gd`, `tests/test_camera.gd`

**Interfaces:**
- Produces:
  - `class_name GameMap extends Node3D`: `const BOUNDS := Rect2(-80, -80, 160, 160)`, `@onready var nav: NavigationRegion3D`, `signal nav_ready`, `func bake() -> void` (async; threaded `nav.bake_navigation_mesh(true)`, emits `nav_ready` once baked), `func request_rebake()` (coalesces calls within 0.3 s), `func start_position(side: int) -> Vector3` (0 → `(-55,0,55)`, 1 → `(55,0,-55)`), `func ore_fields() -> Array[OreField]`, `func blocker_rects() -> Array[Rect2]` (obstacles + ore fields). The navmesh source is static colliders in group `navmesh_source`, agent radius 0.8, cell size 0.25.
  - `class_name Obstacle extends StaticBody3D` (layer 5, group `navmesh_source`): `@export var size: Vector2`, `func footprint() -> Rect2`. Trees, rocks, pond and ridges are Obstacle instances whose child meshes are primitive meshes.
  - `class_name OreField extends Node3D` (group `ore_fields`, layer-4 `StaticBody3D` hitbox): `@export var amount: int`, `var initial: int`, `const RADIUS := 6.0`, `func take(max_amount: int) -> int`, `func is_empty() -> bool`, `func footprint() -> Rect2`. Crystals (8-sided yellow `PrismMesh`/`CylinderMesh` instances) scale down and hide as `amount/initial` drops.
  - `class_name RTSCamera extends Node3D` (Camera3D child, 55° pitch, zoom distance 25–70 m): `static func clamp_focus(p: Vector2, bounds: Rect2) -> Vector2`, `func focus_on(world: Vector3)`, `func ground_point(screen: Vector2) -> Vector3` (ray ∩ plane y=0), `func view_ground_corners() -> PackedVector3Array` (4 points), `var input_enabled := true`.
  - `DebugTools`: when user args contain `--shot=<path>`, waits 3 s of real time, saves a viewport PNG to `<path>` and quits. Used for visual checks in later tasks (needs a display, so not headless).
- Map layout (builder's choice within the spec rules): grass ground plane (layer 1, `navmesh_source`) with dirt-tinted vertex colors or decal quads for roads and base pads, tree clusters, rock groups, a pond, two low ridges. Middle and flank routes stay open. Ore: `(-38, 0, 64)` & `(38, 0, -64)` $10,000; `(-22, 0, -18)` & `(22, 0, 18)` $15,000. Mirror every obstacle through the origin.

- [ ] **Step 1: Write the failing tests**

```gdscript
# tests/test_map.gd
extends TestCase
var map: GameMap
func before_each() -> void:   # runner calls before_each/after_each if defined
    map = load("res://scenes/map/map01.tscn").instantiate(); add_child(map)
    map.bake(); await map.nav_ready
func after_each() -> void: map.queue_free()
func test_start_positions() -> void:
    assert_eq(map.start_position(0), Vector3(-55, 0, 55)); assert_eq(map.start_position(1), Vector3(55, 0, -55))
func test_path_between_bases() -> void:
    var rid := map.nav.get_navigation_map()
    var path := NavigationServer3D.map_get_path(rid, Vector3(-50, 0, 45), Vector3(50, 0, -45), true)
    assert_true(path.size() > 1); assert_true(path[-1].distance_to(Vector3(50, 0, -45)) < 3.0)
func test_ore_amounts_and_symmetry() -> void:
    var fields := map.ore_fields(); assert_eq(fields.size(), 4)
    var total := 0
    for f in fields:
        total += f.amount
        assert_true(fields.any(func(o): return o.global_position.distance_to(-f.global_position) < 1.0))
    assert_eq(total, 50000)
func test_obstacles_are_point_symmetric() -> void:
    # for every Obstacle there is one whose footprint center is the negation (±1 m)
```

```gdscript
# tests/test_camera.gd
extends TestCase
func test_clamp_focus() -> void:
    var b := GameMap.BOUNDS
    assert_eq(RTSCamera.clamp_focus(Vector2(500, 0), b), Vector2(80, 0))
    assert_eq(RTSCamera.clamp_focus(Vector2(-10, -300), b), Vector2(-10, -80))
func test_ground_point_center_hits_focus() -> void:
    var cam: RTSCamera = load("res://scenes/camera/rts_camera.tscn").instantiate(); add_child(cam)
    cam.focus_on(Vector3(10, 0, 20)); await get_tree().process_frame
    var vp := get_viewport().get_visible_rect().size
    assert_true(cam.ground_point(vp / 2).distance_to(Vector3(10, 0, 20)) < 1.0)
    cam.queue_free()
```

- [ ] **Step 2: Run.** Expected: FAIL. Add `before_each`/`after_each` support to the runner if it isn't there yet.
- [ ] **Step 3: Implement the map scene, Obstacle, OreField, RTSCamera, DebugTools.** Camera pan speed scales with zoom distance, and the focus is clamped by `clamp_focus` every frame. Edge scroll is only active when the window has focus.
- [ ] **Step 4: Run tests.** Expected: PASS.
- [ ] **Step 5: Visual check.** Make a temporary `tests/visual_map.tscn` (map + camera + sun with shadows + WorldEnvironment). Run `godot --path . tests/visual_map.tscn -- --shot=/tmp/claude-shot-map.png`, open the PNG, and compare it with `mockups/option3_3d_lowpoly.png`: low-poly, flat colors, readable, shadows on. Keep the scene for later visual checks.
- [ ] **Step 6: Commit** `feat: map01 with navmesh, ore fields, obstacles, RTS camera`

---

### Task 5: Game registry, entities, combat units

**Files:**
- Create: `scripts/autoload/game.gd` (autoload `Game`), `scenes/entities/entity.gd`, `scenes/units/unit.gd`, `scenes/units/soldier.tscn`, `scenes/units/rocket_soldier.tscn`, `scenes/units/tank.tscn`, `tests/arena.tscn` (60×60 flat ground, `GameMap`-compatible script `tests/arena.gd` exposing the same `nav`, `bake()`, `nav_ready`, `request_rebake()`, `blocker_rects()`, `BOUNDS = Rect2(-30,-30,60,60)`)
- Test: `tests/test_units.gd`

**Interfaces:**
- Consumes: `SideState`, `Defs`, `Stats`, `CombatRules`, `GameMap` API.
- Produces:
  - `Game` autoload: `var sides: Array[SideState]`, `var map: Node` (GameMap or arena), `var world: Node3D` (entity container), `signal entity_died(e: Entity)`, `signal building_attacked(side: int, attacker: Entity)`, `signal message(text: String, side: int)`, `func reset()`, `func setup_sides(player_faction: StringName, money := 5000)` (side 0 = player with that faction, side 1 = AI with the other), `func register(e)`, `func unregister(e)`, `func entities_of(side: int) -> Array[Entity]`, `func units_of(side) -> Array[Unit]`, `func buildings_of(side) -> Array[Building]`, `func enemies_of(side) -> Array[Entity]`, `func is_visible_to(side: int, e: Entity) -> bool` (always `true`), `func spawn_unit(id: StringName, side: int, pos: Vector3) -> Unit`. `Building` is a forward reference filled in by Task 6. Until then, `buildings_of` filters on `e is Building` once that class exists.
  - `class_name Entity extends Node3D`: `var side: int`, `var def: Resource`, `var hp: float`, `var max_hp: float`, `var radius: float`, `var selected: bool`, `signal died(e: Entity)`, `signal damaged(e: Entity, attacker: Entity)`, `func setup(side: int, def: Resource)` (call before adding to the tree; applies `Stats` with the side's faction and sets the team color on every `MeshInstance3D` in group `team_color` with a `StandardMaterial3D` override), `func armor() -> StringName` (buildings return `&"building"`), `func take_damage(amount: float, attacker: Entity)`, `func is_alive() -> bool`. Death: emit `died`, `Game.entity_died`, `Game.unregister`, `queue_free`. Each entity scene has a `Hitbox` `StaticBody3D` child (layer 2 for units, 3 for buildings).
  - `class_name Unit extends Entity`: children `Agent: NavigationAgent3D` (avoidance on, radius = `radius`), `ModelAzure`, `ModelCrimson` (only the side's faction model is visible), `Muzzle: Marker3D`. `enum Order { IDLE, MOVE, ATTACK }`, `var order: Order`, `var target: Entity`, `var guard_pos: Vector3`, `const LEASH := 15.0`, `const SCAN_INTERVAL := 0.25`, `signal fired(u: Unit, at: Vector3, weapon: StringName)`, `func order_move(pos: Vector3)`, `func order_attack(t: Entity)`, `func order_stop()`, `func in_range(t: Entity) -> bool` (center distance − `t.radius` ≤ `attack_range`). Movement: set `Agent.target_position` and move by `velocity_computed`. The unit faces its move direction, and turret/body turns toward the target when firing. The first shot fires as soon as the target is in range, then every `reload` seconds.
  - Unit radii (plan decision): soldier 0.4, rocket soldier 0.4, tank 1.3, harvester 1.5.
- Models (spec §5.2 and §6): Azure tank has a sleek body and single barrel, Crimson tank a wider body and twin barrel. Soldiers are a hexagonal-prism body plus a helmet box (Crimson: a taller, squarer helmet), and rocket soldiers add a launcher tube.

- [ ] **Step 1: Write the failing tests.** Every test spawns into the arena: `before_each` instantiates `tests/arena.tscn`, sets `Game.map` and `Game.world`, calls `Game.setup_sides(&"azure")`, `await` bake, and sets `Engine.time_scale = 4.0`.

```gdscript
func test_move_order_arrives() -> void:
    var u := Game.spawn_unit(&"soldier", 0, Vector3.ZERO); u.order_move(Vector3(10, 0, 0))
    await wait_seconds(5.0)
    assert_true(u.global_position.distance_to(Vector3(10, 0, 0)) < 1.0)
func test_idle_auto_attack_soldier_beats_rocket_soldier() -> void:
    var s := Game.spawn_unit(&"soldier", 0, Vector3.ZERO)
    var r := Game.spawn_unit(&"rocket_soldier", 1, Vector3(8, 0, 0))
    await wait_seconds(15.0)
    assert_true(not is_instance_valid(r)); assert_true(is_instance_valid(s))
func test_move_order_ignores_enemies() -> void:
    var u := Game.spawn_unit(&"soldier", 0, Vector3(0, 0, -5))
    var e := Game.spawn_unit(&"tank", 1, Vector3(4, 0, 0)); e.order_stop(); e.set_physics_process(false)
    u.order_move(Vector3(0, 0, 20)); await wait_seconds(2.0)
    assert_almost(e.hp, e.max_hp)
func test_attack_order_chases_out_of_range_target() -> void:
    var u := Game.spawn_unit(&"tank", 0, Vector3(-20, 0, 0))
    var t := Game.spawn_unit(&"soldier", 1, Vector3(20, 0, 0)); t.set_physics_process(false)
    u.order_attack(t); await wait_seconds(10.0)
    assert_true(not is_instance_valid(t) or t.hp < t.max_hp)
func test_idle_unit_returns_after_leash() -> void:
    var u := Game.spawn_unit(&"soldier", 0, Vector3.ZERO)
    var e := Game.spawn_unit(&"tank", 1, Vector3(9, 0, 0)); e.set_physics_process(false)
    await wait_seconds(0.5); e.global_position = Vector3(28, 0, 0)
    await wait_seconds(8.0)
    assert_true(u.global_position.distance_to(Vector3.ZERO) < 2.0)
func test_cannon_splash_hits_enemies_only() -> void:
    var t := Game.spawn_unit(&"tank", 0, Vector3.ZERO)
    var a := Game.spawn_unit(&"soldier", 1, Vector3(10, 0, 0))
    var b := Game.spawn_unit(&"soldier", 1, Vector3(10, 0, 1.5))
    var f := Game.spawn_unit(&"soldier", 0, Vector3(10, 0, -1.5))
    for x in [a, b, f]: x.set_physics_process(false)
    t.order_attack(a); await wait_seconds(0.5)
    assert_almost(b.hp, 100.0 - 75.0 * 0.5); assert_almost(f.hp, 100.0)
func test_shared_target_death_is_safe() -> void:  # Review Focus 2
    var t := Game.spawn_unit(&"soldier", 1, Vector3(8, 0, 0)); t.set_physics_process(false)
    var us := [Game.spawn_unit(&"soldier", 0, Vector3(0, 0, -1)), Game.spawn_unit(&"soldier", 0, Vector3(0, 0, 1))]
    for u in us: u.order_attack(t)
    var t2 := Game.spawn_unit(&"soldier", 1, Vector3(7, 0, 4)); t2.set_physics_process(false)
    await wait_seconds(8.0)
    assert_true(not is_instance_valid(t)); assert_true(us.all(func(u): return u.order == Unit.Order.IDLE or u.target == t2))
func test_death_unregisters() -> void:
    var u := Game.spawn_unit(&"soldier", 1, Vector3.ZERO); u.take_damage(1000, null)
    await get_tree().process_frame
    assert_eq(Game.units_of(1).size(), 0)
func test_faction_model_and_crimson_stats() -> void:
    var u := Game.spawn_unit(&"tank", 1, Vector3.ZERO)   # side 1 = crimson
    assert_true(u.get_node("ModelCrimson").visible and not u.get_node("ModelAzure").visible)
    assert_almost(u.max_hp, 625.0)
```

- [ ] **Step 2: Run** `--only=test_units`. Expected: FAIL.
- [ ] **Step 3: Implement `Game`, `Entity`, `Unit`, the three unit scenes and the arena.** Target scanning uses `Game.enemies_of(side)` filtered by `Game.is_visible_to`, picking the nearest in range. Splash applies `CombatRules.damage(...) * CombatRules.SPLASH_FRACTION` to *other enemies* within `splash_radius` of the target. Every use of `target` is guarded with `is_instance_valid(target) and target.is_alive()`.
- [ ] **Step 4: Run all tests.** Expected: PASS.
- [ ] **Step 5: Commit** `feat: game registry, entities and combat units with orders and auto-targeting`

