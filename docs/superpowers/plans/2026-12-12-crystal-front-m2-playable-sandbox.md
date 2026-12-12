# Crystal Front — Milestone 2: Playable Sandbox

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the rules into something you can play with the mouse. Buildings, production, the ore economy, the match scene, selection and orders, building placement and the full HUD.

**Read first:** the overview `docs/superpowers/plans/2026-12-12-crystal-front-rts.md` (Global Constraints, Review Focus, File Structure, test command) and the spec `docs/superpowers/specs/2026-12-12-rts-game-design.md`. Task numbers are shared across all three milestones, so "Task 12" means the same task everywhere.

**Starts from:** Milestone 1 finished (all its tests pass). Uses `Game`, `Entity`, `Unit`, `SideState`, `ProductionQueue`, `PlacementRules`, `GameMap`, `RTSCamera` and `tests/arena.tscn` from it.

## Done when

- [ ] All tests pass, the Milestone 1 ones plus: `test_buildings` (refinery test no longer skipped), `test_harvester`, `test_selection_rules`, `test_match_setup`, `test_hud_rules`.
- [ ] `godot --path . scenes/match.tscn` starts a match: both sides have an HQ and $5,000, and the camera is on the player's HQ.
- [ ] In that scene you can, using only the mouse, keyboard and HUD:
  - build Power Plant → Barracks → Refinery → War Factory, with a green/red placement ghost and the 20 m rule;
  - see the refinery's free harvester collect ore and the money go up by $300 per trip;
  - train all 4 units (queue up to 5, right-click cancels with a full refund);
  - box-select, Shift-add, move, attack, stop (X) and set rally points;
  - see low power slow production to half speed, and the power bar turn red;
  - use the minimap (dots, camera box, click to move the camera);
  - read messages ("Not enough money", "Unit ready", "Building ready", "Low power", "Base under attack");
  - drive your units to the enemy HQ and destroy it (it doesn't fight back yet).
- [ ] Review Focus 1, 3, 4 and 5 are covered by passing tests.
- [ ] Generated icons are in `assets/icons/{azure,crimson}/`, and a mid-production screenshot matches the mockup layout.
- [ ] One commit per task (4 commits).

**Not in this milestone:** the enemy AI (side 1 just sits there), main menu, pause menu, victory/defeat screen, effects and sound (`Effects.move_marker` is a stub). Destroying all enemy buildings does nothing yet.

---

### Task 6: Buildings, Orders API, production, navmesh updates

**Files:**
- Create: `scenes/buildings/building.gd`, `scenes/buildings/{hq,power_plant,barracks,refinery,war_factory}.tscn`, `scripts/game/orders.gd`
- Modify: `scripts/autoload/game.gd` (add `spawn_building`, tick build slots, `building_ready` signal)
- Test: `tests/test_buildings.gd`

**Interfaces:**
- Consumes: `Entity`, `ProductionQueue`, `SideState`, `PlacementRules`, `Game.map.request_rebake()`, `Game.map.blocker_rects()`.
- Produces:
  - `class_name Building extends Entity`: the Hitbox is in group `navmesh_source`, with `var queue: ProductionQueue` (non-null if `def.produces` isn't empty, `ProductionQueue.new(5, false)`), `var rally_point: Vector3`, children `Exit: Marker3D`, and `Dock: Marker3D` (refinery). `func footprint() -> Rect2`, `func set_rally(p: Vector3)`. On `_ready`: `Game.sides[side].add_building(def)`, `Game.map.request_rebake()`, and a refinery spawns 1 free harvester at `Dock` (uses `Game.spawn_unit(&"harvester", ...)`, which Task 7 provides; until then guard with `ResourceLoader.exists`). `_process` ticks `queue` with the side's `production_speed()`. A finished unit spawns at `NavigationServer3D.map_get_closest_point(map_rid, Exit.global_position)`, gets `order_move(rally_point)`, and increments `units_built`. On death: `remove_building`, `request_rebake`, and the killer's side `buildings_destroyed += 1`. Taking damage emits `Game.building_attacked(side, attacker)`.
  - `Game.spawn_building(id: StringName, side: int, pos: Vector3) -> Building` (free, for HQ setup and placement), `signal building_ready(side: int)`, `Game._process` ticks every side's `build_slot` with `production_speed()` and emits `building_ready` when it reports a finish.
  - `class_name Orders` (static; the only path for player and AI to spend money): `order_unit(side: int, id: StringName) -> bool` (needs requirement + money, picks the factory of type `produced_at` with the smallest `queue.size()` that isn't full, spends `Stats.cost`, enqueues with `Stats.build_time`), `cancel_unit(side: int, id: StringName) -> bool` (removes the most recently queued item of that id across factories, refunds), `order_building(side: int, id: StringName) -> bool`, `cancel_building(side: int) -> bool`, `can_place(side: int, id: StringName, pos: Vector3) -> bool`, `place_building(side: int, pos: Vector3) -> bool` (needs `build_slot.is_ready()` and `can_place`; then `take_ready` + `spawn_building`), `queued_count(side: int, id: StringName) -> int`. Failing orders emit `Game.message` with "Not enough money" or "Requires <Building>" for side 0 only. `can_place` builds `own` from the side's building footprints, and `blockers` from all buildings, `Game.map.blocker_rects()` and every unit's 1×1 m rect.
- Building models: grey concrete boxes with team-color roof/stripe meshes (group `team_color`), modeled on the mockup. Power Plant has cooling-tower cylinders, Barracks a gable roof (`PrismMesh`), War Factory a dark door quad, Refinery a cylinder tank, HQ a raised block, antenna and dish.

- [ ] **Step 1: Write the failing tests** (arena setup as in Task 5; `_base()` spawns an HQ for side 0 at `(-20,0,0)` via `Game.spawn_building`)

```gdscript
func test_power_plant_power_and_destruction() -> void:
    _base(); var pp := Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 0))
    assert_eq(Game.sides[0].power_produced, 100)
    pp.take_damage(99999, null); await get_tree().process_frame
    assert_eq(Game.sides[0].power_produced, 0); assert_true(not is_instance_valid(pp))
func test_order_unit_spends_and_spawns_at_rally() -> void:
    _base(); Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 8))
    var b := Game.spawn_building(&"barracks", 0, Vector3(-10, 0, -8)); b.set_rally(Vector3(0, 0, -8))
    assert_true(Orders.order_unit(0, &"soldier")); assert_eq(Game.sides[0].money, 4850)
    await wait_seconds(5.5)
    assert_eq(Game.units_of(0).size(), 1); assert_eq(Game.sides[0].units_built, 1)
    await wait_seconds(4.0)
    assert_true(Game.units_of(0)[0].global_position.distance_to(Vector3(0, 0, -8)) < 1.5)
func test_orders_fail_without_factory_or_money() -> void:
    _base(); assert_true(not Orders.order_unit(0, &"soldier")); assert_eq(Game.sides[0].money, 5000)
    # add power plant + barracks, set money to 100 -> order_unit false, money 100
func test_orders_split_across_two_barracks() -> void:
    # power plant + 2 barracks; order 2 soldiers -> each barracks queue.size() == 1
func test_building_slot_flow_and_refund() -> void:
    _base()
    assert_true(not Orders.order_building(0, &"barracks"))
    assert_true(Orders.order_building(0, &"power_plant")); assert_eq(Game.sides[0].money, 4500)
    assert_true(not Orders.order_building(0, &"power_plant"))
    await wait_seconds(10.5); assert_true(Game.sides[0].build_slot.is_ready())
    assert_true(not Orders.place_building(0, Vector3(25, 0, 25)))     # too far
    assert_true(Game.sides[0].build_slot.is_ready())
    assert_true(Orders.place_building(0, Vector3(-8, 0, 0)))
    assert_eq(Game.sides[0].count(&"power_plant"), 1)
    assert_true(Orders.order_building(0, &"barracks")); assert_true(Orders.cancel_building(0))
    assert_eq(Game.sides[0].money, 4500)
func test_cannot_place_on_units() -> void:  # Review Focus 1
    _base(); Game.spawn_unit(&"soldier", 0, Vector3(-8, 0, 0))
    assert_true(not Orders.can_place(0, &"power_plant", Vector3(-8, 0, 0)))
func test_low_power_halves_speed() -> void:
    # power plant, barracks, refinery, war factory -> used 90; add 2nd barracks -> 110 > 100
    # order soldier: not finished at 6 s, finished by 10.5 s
func test_refinery_spawns_free_harvester() -> void:  # enabled in Task 7 (skip with a guard until harvester scene exists)
func test_building_blocks_navmesh() -> void:
    _base(); var wf := Game.spawn_building(&"war_factory", 0, Vector3(0, 0, 0))
    await Game.map.nav_ready
    var path := NavigationServer3D.map_get_path(Game.map.nav.get_navigation_map(), Vector3(-10, 0, 0), Vector3(10, 0, 0), true)
    assert_true(path.size() > 2)
    for p in path: assert_true(not wf.footprint().grow(-0.5).has_point(Vector2(p.x, p.z)))
func test_boxed_in_exit_spawns_on_navmesh() -> void:  # Review Focus 5
    # place war factory, surround its Exit with power plants (spawn_building directly), order tank,
    # after build time: the tank's position is within 0.5 m of map_get_closest_point(tank position)
```

- [ ] **Step 2: Run** `--only=test_buildings`. Expected: FAIL.
- [ ] **Step 3: Implement `Building`, the five scenes, `Orders`, and the `Game` additions.**
- [ ] **Step 4: Run all tests.** Expected: PASS. The harvester test is skipped by its guard.
- [ ] **Step 5: Commit** `feat: buildings, production, Orders API and runtime navmesh rebake`

---

### Task 7: Harvester and ore economy

**Files:**
- Create: `scenes/units/harvester.gd`, `scenes/units/harvester.tscn`
- Modify: `tests/test_buildings.gd` (remove the skip guard)
- Test: `tests/test_harvester.gd`

**Interfaces:**
- Consumes: `Unit`, `OreField`, `Building` (refinery `Dock`), `SideState.add_income`.
- Produces: `class_name Harvester extends Unit`: `enum HState { SEEK, TO_FIELD, COLLECTING, TO_REFINERY, UNLOADING, WAITING }`, `var hstate`, `var load: int`, `var field: OreField`, `const LOAD := 300`, `const COLLECT_TIME := 6.0`, `const UNLOAD_TIME := 2.0`, `func order_harvest(f: OreField)`. A manual `order_move` pauses the loop until the next `order_harvest`, and `order_stop` resumes `SEEK`. It picks the nearest non-empty field and the nearest own refinery (the Dock). With no refinery it goes to `WAITING` and keeps its load. Units scene: an Azure/Crimson model each, a grey ore bin with yellow cubes that show only when loaded. Ore fields are added to an arena test via `tests/arena.gd` helper `add_ore(pos: Vector3, amount: int) -> OreField`, and `Game.map.ore_fields()` must include them.

- [ ] **Step 1: Write the failing tests** (arena; HQ + power plant + refinery for side 0; `Engine.time_scale = 8.0`)

```gdscript
func test_take_ore() -> void:
    var f := Game.map.add_ore(Vector3(10, 0, 10), 400)
    assert_eq(f.take(300), 300); assert_eq(f.take(300), 100); assert_true(f.is_empty())
func test_harvest_loop_pays_300_per_trip() -> void:
    var f := Game.map.add_ore(Vector3(12, 0, 0), 10000); var start := Game.sides[0].money
    await wait_seconds(40.0)
    var earned := Game.sides[0].money - start
    assert_true(earned >= 600 and earned % 300 == 0); assert_eq(10000 - f.amount - earned, Game.units_of(0)[0].load)
func test_switches_field_when_empty() -> void:
    var a := Game.map.add_ore(Vector3(10, 0, 0), 300); var b := Game.map.add_ore(Vector3(-10, 0, 15), 3000)
    await wait_seconds(40.0)
    assert_true(a.is_empty()); assert_true(b.amount < 3000)
func test_waits_without_refinery_and_resumes() -> void:  # Review Focus 3
    var f := Game.map.add_ore(Vector3(12, 0, 0), 10000)
    var h: Harvester = Game.units_of(0)[0]
    await wait_seconds(9.0)   # loaded, heading back
    Game.buildings_of(0).filter(func(b): return b.def.id == &"refinery")[0].take_damage(99999, null)
    var money := Game.sides[0].money
    await wait_seconds(10.0)
    assert_eq(h.hstate, Harvester.HState.WAITING); assert_eq(h.load, 300); assert_eq(Game.sides[0].money, money)
    Game.spawn_building(&"refinery", 0, Vector3(-10, 0, -10))
    await wait_seconds(15.0)
    assert_true(Game.sides[0].money > money)
```

- [ ] **Step 2: Run** `--only=test_harvester`. Expected: FAIL.
- [ ] **Step 3: Implement `Harvester` and its scene. Set `scene_path` in `harvester.tres`.**
- [ ] **Step 4: Run all tests, including the now-enabled refinery test** (`Game.units_of(0)` has exactly 1 Harvester after placing a refinery). Expected: PASS.
- [ ] **Step 5: Commit** `feat: harvester ore loop and refinery free harvester`

---

### Task 8: Match scene, player input, selection, placement ghost

**Files:**
- Create: `scenes/match.tscn`, `scripts/game/match.gd`, `scripts/game/player_input.gd`, `scripts/core/selection_rules.gd`
- Test: `tests/test_selection_rules.gd`, `tests/test_match_setup.gd`

**Interfaces:**
- Consumes: `Game`, `GameMap`, `RTSCamera`, `Orders`, `Unit`, `Harvester`, `Building`, `OreField`.
- Produces:
  - `match.tscn`: `Map` (map01), `World` (Node3D), `Camera` (RTSCamera), `Sun` (DirectionalLight3D, shadows), `WorldEnvironment`, `PlayerInput`, `AI` (placeholder Node until Task 10), `HUD` (placeholder until Task 9). `class_name Match extends Node` in `match.gd`: `static var player_faction: StringName = &"azure"` (set by the main menu), `signal ready_to_play`. `_ready`: `Game.reset()`, `Game.setup_sides(player_faction)`, set `Game.map/world`, bake and await, spawn each HQ at `start_position(side)`, focus the camera on the player HQ, emit `ready_to_play`.
  - `class_name SelectionRules` (static): `box_select(rect: Rect2, candidates: Array[Dictionary], side: int) -> Array` (each candidate is `{entity, screen: Vector2, side: int, is_unit: bool}`; returns the entities of `side` that are units and inside `rect`), `right_click_action(selection: Array, hit: Object, side: int) -> StringName`, which returns one of `&"none"`, `&"move"`, `&"attack"`, `&"harvest"`, `&"rally"`.
  - `class_name PlayerInput extends Node`: `var selection: Array[Entity]` (it drops freed or dead entities whenever read, via `get_selection()`), `signal selection_changed(sel: Array)`, `func get_selection() -> Array[Entity]`, `func begin_placement(id: StringName)`, `var drag_rect: Rect2` (read by the HUD overlay), `var placing: StringName`. Picking: physics ray from the camera with mask layers 2, 3, 4, then ground. Shift adds, and a click on empty ground clears. Right-click on ground/enemy/ore runs `right_click_action` and then calls the order on each selected unit, spreading move targets in a grid with 1.5 m spacing. A move order shows a marker ring for 0.6 s (`Effects.move_marker`, stubbed until Task 12). X sends `order_stop`, and Esc cancels placement or toggles pause. Placement ghost: the def's scene is instanced with collisions off and a transparent material, green/red by `Orders.can_place`, snapped to a 1 m grid. LMB calls `Orders.place_building(0, pos)`, and RMB/Esc cancels. While placing, other clicks don't select.

- [ ] **Step 1: Write the failing tests**

```gdscript
# tests/test_selection_rules.gd  (uses lightweight real nodes from the arena)
func test_box_select_own_units_only() -> void:
    # candidates: own unit inside, own unit outside, enemy unit inside, own building inside
    # -> result == [own unit inside]
func test_right_click_actions() -> void:
    # tanks + ground -> &"move"; tanks + enemy unit -> &"attack"; tanks + enemy building -> &"attack"
    # harvester + OreField -> &"harvest"; tanks + OreField -> &"move"
    # [own barracks] + ground -> &"rally"; [] + ground -> &"none"; tanks + own building -> &"move"
func test_selection_drops_dead_entities() -> void:  # Review Focus 4
    # PlayerInput.selection = [u1, u2]; u1.take_damage(9999); await frame
    # get_selection() == [u2]; selection_changed emitted
```

```gdscript
# tests/test_match_setup.gd
func test_match_starts_with_hqs_and_money() -> void:
    Match.player_faction = &"crimson"
    var m = load("res://scenes/match.tscn").instantiate(); add_child(m); await m.ready_to_play
    assert_eq(Game.sides[0].faction.id, &"crimson"); assert_eq(Game.sides[1].faction.id, &"azure")
    for s in 2:
        assert_eq(Game.sides[s].money, 5000); assert_eq(Game.buildings_of(s).size(), 1)
        assert_eq(Game.buildings_of(s)[0].def.id, &"hq")
    m.queue_free()
```

- [ ] **Step 2: Run both files.** Expected: FAIL.
- [ ] **Step 3: Implement `SelectionRules`, `Match`, `PlayerInput`, `match.tscn`.**
- [ ] **Step 4: Run all tests.** Expected: PASS.
- [ ] **Step 5: Manual check.** Run `godot --path . scenes/match.tscn`. Box-select nothing (only the HQ exists), then place nothing. Use the debug console or a temporary key to spawn 4 tanks, select them, move them and stop them. Take a screenshot with `-- --shot=...` and look at it. Remove the temporary key.
- [ ] **Step 6: Commit** `feat: match scene, selection, orders input and placement ghost`

---

### Task 9: HUD: sidebar, minimap, overlays, messages, icons

**Files:**
- Create: `tools/make_icons.py`, `assets/icons/{azure,crimson}/{power_plant,barracks,refinery,war_factory,soldier,rocket_soldier,tank,harvester}.png`, `scenes/hud/hud.tscn`, `hud.gd`, `build_button.tscn`, `build_button.gd`, `minimap.gd`, `overlay.gd`, `scripts/core/hud_rules.gd`
- Modify: `scenes/match.tscn` (replace the HUD placeholder)
- Test: `tests/test_hud_rules.gd`

**Interfaces:**
- Consumes: `Game`, `Orders`, `PlayerInput`, `RTSCamera.view_ground_corners()`, `Defs`, `Stats`.
- Produces:
  - `tools/make_icons.py`: imports the 2D sprite functions from `tools/mockup_art.py` (`building2d`, `tank2d`, `soldier2d`, `harvester2d`). It writes 96×64 PNGs per faction color on a dark-green tile, like the mockup's sidebar. Run: `python3 tools/make_icons.py`.
  - `class_name HudRules` (static): `enum BtnState { LOCKED, UNAFFORDABLE, AVAILABLE, BUSY, READY }`, `button_state(id: StringName, side: SideState) -> BtnState`. LOCKED = requirement missing. For buildings: READY if `build_slot` holds this id and it's ready, BUSY if the slot is occupied by anything else (or by this id still in progress, where the button shows its progress). UNAFFORDABLE = can't pay `Stats.cost`. Also `world_to_minimap(p: Vector3, bounds: Rect2, size: Vector2) -> Vector2` and `minimap_to_world(p: Vector2, bounds: Rect2, size: Vector2) -> Vector3`.
  - HUD layout per spec §5.8 and the mockup: right sidebar 240 px (it scales with the window), faction name, minimap 220×150 (terrain colors, unit/building dots via `Game.is_visible_to`, white camera quad; LMB/drag focuses the camera), money, power bar (red when low), BUILD/UNITS tabs, 2×2 grid of `BuildButton` per tab (icon, name, cost, state shading, progress fill, queue count badge, tooltip = `description` + cost + build time). LMB on a building button: order, or start placement if READY. LMB on a unit button: order. RMB: cancel the last of that id or the building. A selection panel ("4 Tanks", HP for a single selection), and a message feed (last 3 lines, 4 s each) from `Game.message` plus: "Unit ready", "Building ready", "Low power", "Base under attack" (throttled to once per 10 s). `overlay.gd` (full-screen `Control`, mouse ignore) draws health bars for selected and damaged entities via `Camera3D.unproject_position`, plus the drag box. `Unit`/`Building` show a selection ring child mesh when `selected`.

- [ ] **Step 1: Write the failing tests**

```gdscript
# tests/test_hud_rules.gd
func _s() -> SideState:
    var s := SideState.new(0, Defs.faction(&"azure"), 5000); s.add_building(Defs.building(&"hq")); return s
func test_locked_and_available() -> void:
    var s := _s()
    assert_eq(HudRules.button_state(&"barracks", s), HudRules.BtnState.LOCKED)
    assert_eq(HudRules.button_state(&"power_plant", s), HudRules.BtnState.AVAILABLE)
    assert_eq(HudRules.button_state(&"soldier", s), HudRules.BtnState.LOCKED)
func test_unaffordable() -> void:
    var s := _s(); s.money = 400
    assert_eq(HudRules.button_state(&"power_plant", s), HudRules.BtnState.UNAFFORDABLE)
func test_busy_and_ready() -> void:
    var s := _s(); s.add_building(Defs.building(&"power_plant"))
    s.build_slot.enqueue(Defs.building(&"power_plant"), 500, 10.0)
    assert_eq(HudRules.button_state(&"barracks", s), HudRules.BtnState.BUSY)
    s.build_slot.tick(10.0, 1.0)
    assert_eq(HudRules.button_state(&"power_plant", s), HudRules.BtnState.READY)
func test_minimap_mapping_round_trip() -> void:
    var b := Rect2(-80, -80, 160, 160); var size := Vector2(220, 150)
    assert_eq(HudRules.world_to_minimap(Vector3(-80, 0, -80), b, size), Vector2.ZERO)
    assert_eq(HudRules.world_to_minimap(Vector3(80, 0, 80), b, size), size)
    assert_true(HudRules.minimap_to_world(Vector2(110, 75), b, size).distance_to(Vector3.ZERO) < 0.01)
```

- [ ] **Step 2: Run** `--only=test_hud_rules`. Expected: FAIL.
- [ ] **Step 3: Write and run `tools/make_icons.py`**, then look at 2 of the PNGs to confirm they're readable at 96×64.
- [ ] **Step 4: Implement `HudRules` and the HUD scenes/scripts, and wire them into `match.tscn`.**
- [ ] **Step 5: Run all tests.** Expected: PASS.
- [ ] **Step 6: Visual check.** Play `scenes/match.tscn`: build a power plant, then barracks, then queue 3 soldiers. Take a screenshot mid-production and compare the layout with `mockups/option3_3d_lowpoly.png`.
- [ ] **Step 7: Commit** `feat: HUD sidebar, minimap, overlays, messages and generated icons`

