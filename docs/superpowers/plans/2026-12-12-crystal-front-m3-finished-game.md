# Crystal Front — Milestone 3: Finished Game

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the sandbox into the finished game: a computer opponent, menus and match flow, effects and sound, performance, docs and an exported build.

**Read first:** the overview `docs/superpowers/plans/2026-12-12-crystal-front-rts.md` (Global Constraints, Review Focus, File Structure, test command) and the spec `docs/superpowers/specs/2026-12-12-rts-game-design.md`. Task numbers are shared across all three milestones, so "Task 12" means the same task everywhere.

**Starts from:** Milestone 2 finished (all its tests pass, and `scenes/match.tscn` is playable by hand).

## Done when

- [ ] All tests pass, the earlier ones plus: `test_ai_brain`, `test_ai_smoke`, `test_match_flow`, `test_effects_audio`.
- [ ] The AI plays by the same rules as the player (only through `Orders`, no free money): it follows its build order, keeps 2 harvesters per refinery, picks counter units, defends its base, and sends growing attack waves (the first one by about 5:30).
- [ ] `godot --path .` opens the main menu → pick Azure or Crimson → the match starts → Esc pauses (Resume, Restart, Main Menu, Quit, volume) → destroying all enemy buildings shows VICTORY, losing all yours shows DEFEAT, with time, units built, units lost and buildings destroyed → Play Again / Main Menu work, with no leftover units.
- [ ] Shots, rockets, explosions, scorch marks, dust and move markers are visible. Every sound plays, and the volume slider works. `CREDITS.md` lists the generated assets.
- [ ] `godot --path . -- --bench` reports `avg_fps >= 60` with ~150 units at 1920×1080, and the result is written in the README.
- [ ] `README.md` (how to play, controls, tests, export, screenshot) and `docs/PLAYTEST.md` (every spec §8 item) are written.
- [ ] The Linux export in `export/` runs and shows the main menu.
- [ ] One commit per task (4 commits). Then the owner plays using `docs/PLAYTEST.md`, and any problems found become follow-up tasks.

---

### Task 10: Computer opponent

**Files:**
- Create: `scripts/core/ai_brain.gd`, `scripts/game/ai_controller.gd`
- Modify: `scenes/match.tscn` (AI node uses `ai_controller.gd`, `side = 1`)
- Test: `tests/test_ai_brain.gd`, `tests/test_ai_smoke.gd`

**Interfaces:**
- Consumes: `Orders` (its **only** way to act on the economy), `Game`, `PlacementRules` via `Orders.can_place`, `Unit.order_attack/order_move`, `Game.building_attacked`.
- Produces:
  - `class_name AIBrain extends RefCounted`: `const BUILD_ORDER := [&"power_plant", &"refinery", &"barracks", &"power_plant", &"war_factory", &"refinery"]`, `next_building(s: SideState) -> StringName` (first entry whose cumulative required count > `s.count(id)`; after the list, `&"power_plant"` if `power_produced - power_used < 40`, else `&""`; skips entries whose requirement is missing), `harvesters_wanted(s: SideState) -> int` (2 × refineries), `choose_unit(enemy_counts: Dictionary, s: SideState) -> StringName` (counter of the enemy's most numerous combat type: tank → rocket_soldier, rocket_soldier → soldier, soldier → tank; if that factory is missing, or the enemy has no combat units, cycle soldier → rocket_soldier → tank among the buildable ones; `&""` if nothing is buildable), `wave_threshold(wave: int) -> int` (`int(2500 * pow(1.25, wave))`), `should_attack(army_value: int, wave: int, elapsed: float) -> bool` (≥ threshold, or wave 0 with elapsed ≥ 330 s and army_value > 0).
  - `AIController extends Node` (`@export var side := 1`), thinking once per second. Order of steps: (1) building: if the slot is empty, `Orders.order_building(next_building)`; if it's ready, try `find_spot(id)`, which scans rings around its HQ (or any own building if the HQ is gone) in 4 m steps out to 40 m, prefers spots away from the enemy, and returns the first `Orders.can_place` position, then `place_building`; (2) harvesters below wanted → `order_unit(&"harvester")`; (3) keep each factory queue ≤ 2 with `choose_unit`, and only spend on army if the reserve after the next building's cost is ≥ 0, so the build order isn't starved; (4) army management: idle combat units not in the current wave gather at a rally point 15 m toward the map center from the HQ, and when `should_attack`, all of them become the wave and get `order_attack(nearest player building)`, re-targeted when it dies; `wave += 1` when a wave is launched; (5) defense: on `Game.building_attacked(side, attacker)`, idle units plus wave units within 40 m of the base get `order_attack(attacker)`. Enemy counts and targets only come from entities passing `Game.is_visible_to(side, e)`.

- [ ] **Step 1: Write the failing tests**

```gdscript
# tests/test_ai_brain.gd
func test_build_order_sequence() -> void:
    var s := SideState.new(1, Defs.faction(&"azure"), 5000); s.add_building(Defs.building(&"hq"))
    var brain := AIBrain.new(); var seen: Array[StringName] = []
    for i in 6:
        var id := brain.next_building(s); seen.append(id); s.add_building(Defs.building(id))
    assert_eq(seen, [&"power_plant", &"refinery", &"barracks", &"power_plant", &"war_factory", &"refinery"])
func test_extra_power_when_low_margin() -> void:
    # after the 6 above: produced 200, used 120 -> margin 80 -> &""
    # add a war_factory and a barracks (used 180, margin 20) -> &"power_plant"
func test_rebuilds_destroyed() -> void:
    # after the full order, remove one refinery -> next_building == &"refinery"
func test_counter_choice() -> void:
    # s with barracks + war_factory: {tank: 5, soldier: 1} -> rocket_soldier; {rocket_soldier: 3} -> soldier;
    # {soldier: 4} -> tank; without war_factory {soldier: 4} -> not tank (a barracks unit)
func test_wave_rules() -> void:
    var b := AIBrain.new()
    assert_eq(b.wave_threshold(0), 2500); assert_eq(b.wave_threshold(1), 3125)
    assert_true(not b.should_attack(2000, 0, 100.0)); assert_true(b.should_attack(2000, 0, 330.0))
    assert_true(b.should_attack(3125, 1, 10.0)); assert_true(not b.should_attack(0, 0, 400.0))
```

```gdscript
# tests/test_ai_smoke.gd  (slow: ~60 s real time; full match scene, passive player)
func test_ai_builds_economy_and_attacks() -> void:
    Match.player_faction = &"azure"
    var m = load("res://scenes/match.tscn").instantiate(); add_child(m); await m.ready_to_play
    m.get_node("PlayerInput").set_process_unhandled_input(false)
    Engine.time_scale = 8.0
    var player_hq: Building = Game.buildings_of(0)[0]; var hq_hp := player_hq.hp
    await wait_seconds(480.0)
    var ai := Game.sides[1]
    for id in [&"refinery", &"barracks", &"war_factory"]: assert_true(ai.count(id) >= 1, str(id))
    assert_true(Game.units_of(1).filter(func(u): return u is Harvester).size() >= 2)
    assert_true(not is_instance_valid(player_hq) or player_hq.hp < hq_hp, "a wave reached the player")
    assert_true(ai.money >= 0); assert_eq(ai.total_spent, 5000 + ai.total_income - ai.money)
    m.queue_free()
```

- [ ] **Step 2: Run both.** Expected: FAIL.
- [ ] **Step 3: Implement `AIBrain` and `AIController`, and wire them into `match.tscn`.**
- [ ] **Step 4: Run all tests.** Expected: PASS. If the smoke test is flaky because of pathing timing, raise its wait to 600 s of game time instead of loosening the assertions.
- [ ] **Step 5: Commit** `feat: rule-following AI opponent with build order, counters and attack waves`

---

### Task 11: Main menu, pause, end screen, match lifecycle

**Files:**
- Create: `scenes/menus/main_menu.tscn/.gd`, `pause_menu.tscn/.gd`, `end_screen.tscn/.gd`
- Modify: `scripts/game/match.gd` (victory/defeat detection, stats, restart), `scripts/autoload/game.gd` (`signal match_over(winner: int)`, `var match_time: float`)
- Test: `tests/test_match_flow.gd`

**Interfaces:**
- Consumes: `Match`, `Game`, `SideState` counters, `Sfx.set_master_volume` (stub returning nothing until Task 12).
- Produces: main menu (title "CRYSTAL FRONT", two faction cards with name, color swatch and one-line style, Start and Quit). Start sets `Match.player_faction` and changes scene to `match.tscn`. `Match` checks after every `Game.entity_died` that is a Building: if a side `not has_any_building()`, it emits `Game.match_over(winner)` once, pauses the game and shows the end screen ("VICTORY"/"DEFEAT", match time mm:ss, units built, units lost, enemy buildings destroyed from side 0's counters; Play Again reloads `match.tscn` with the same faction, Main Menu returns). `units_lost` increments on a unit's death for its side. Pause menu (process mode `ALWAYS`) has Resume, Restart, Main Menu, Quit and a master volume `HSlider` (0–1, default 0.8). Esc toggles it unless placing. `Game.match_time` accumulates only while unpaused.

- [ ] **Step 1: Write the failing tests**

```gdscript
func _start() -> Node:
    var m = load("res://scenes/match.tscn").instantiate(); add_child(m); await m.ready_to_play; return m
func test_victory_when_enemy_has_no_buildings() -> void:
    var m = await _start(); var winner := [-1]
    Game.match_over.connect(func(w): winner[0] = w)
    Game.buildings_of(1)[0].take_damage(99999, Game.buildings_of(0)[0]); await get_tree().process_frame
    assert_eq(winner[0], 0); assert_true(get_tree().paused); assert_eq(Game.sides[0].buildings_destroyed, 1)
    get_tree().paused = false; m.queue_free()
func test_defeat_when_player_has_no_buildings() -> void:
    # destroy side 0 HQ -> winner == 1
func test_units_lost_counter() -> void:
    # spawn soldier side 0, kill it -> sides[0].units_lost == 1
func test_restart_leaves_no_stale_entities() -> void:
    var m = await _start(); Game.spawn_unit(&"tank", 0, Vector3(-50, 0, 50)); m.queue_free()
    await get_tree().process_frame
    var m2 = await _start()
    assert_eq(Game.units_of(0).size(), 0); assert_eq(Game.buildings_of(0).size(), 1)
    m2.queue_free()
```

- [ ] **Step 2: Run** `--only=test_match_flow`. Expected: FAIL.
- [ ] **Step 3: Implement the menus and the lifecycle. Set `main_menu.tscn` as the main scene.**
- [ ] **Step 4: Run all tests.** Expected: PASS.
- [ ] **Step 5: Manual check.** Run `godot --path .`: main menu → pick Crimson → match starts with red HQ → Esc pauses with the volume slider → Main Menu → Quit.
- [ ] **Step 6: Commit** `feat: main menu, pause menu, end screen and victory/defeat flow`

---

### Task 12: Effects and sound

**Files:**
- Create: `scripts/autoload/effects.gd` (autoload `Effects`), `scenes/effects/{tracer,rocket_trail,explosion_small,explosion_large,muzzle_flash,scorch,dust,move_marker}.tscn`, `tools/make_sfx.py`, `assets/sfx/{rifle,rocket,cannon,explosion_small,explosion_large,place,building_ready,unit_ready,unload,click,alert}.wav`, `scripts/autoload/sfx.gd` (autoload `Sfx`), `CREDITS.md`
- Modify: `unit.gd` (on `fired` → `Effects.shot(...)` + `Sfx.play_at`), `entity.gd` (death effect + sound), `building.gd` (scorch + large explosion), `harvester.gd` (dust while moving, unload sound), `player_input.gd` (move marker, click), `hud.gd` (ready sounds, alert), `pause_menu.gd` (volume)
- Test: `tests/test_effects_audio.gd`

**Interfaces:**
- Produces: `Effects.shot(from: Vector3, to: Vector3, weapon: StringName)` (bullets → tracer 0.08 s; rocket → rocket trail; cannon → tracer + small explosion at impact; each with a muzzle flash at `from`), `Effects.explosion(pos: Vector3, large: bool)`, `Effects.scorch(pos: Vector3, size: float)` (fades after 30 s), `Effects.move_marker(pos: Vector3)`, `Effects.dust(pos: Vector3)`. All effects are one-shot GPUParticles3D or simple meshes that free themselves, added under `Game.world`, and are no-ops if `Game.world` is null. `Sfx.play_at(name: StringName, pos: Vector3)` (pooled AudioStreamPlayer3D, max 16 voices, an unknown name gives `push_warning` only), `Sfx.ui(name: StringName)` (non-positional), `Sfx.set_master_volume(v: float)` (0–1, sets the Master bus dB via `linear_to_db`). `tools/make_sfx.py` synthesizes short 16-bit mono 22 kHz WAVs with the standard-library `wave` module (noise bursts with envelopes for gunfire/explosions, a sine sweep for the rocket, two-tone chimes for ready/alert/click). No downloads. `CREDITS.md` says icons and sounds are generated by `tools/` scripts, original, CC0.

- [ ] **Step 1: Write the failing tests**

```gdscript
const NAMES := [&"rifle", &"rocket", &"cannon", &"explosion_small", &"explosion_large", &"place",
    &"building_ready", &"unit_ready", &"unload", &"click", &"alert"]
func test_all_sounds_load() -> void:
    for n in NAMES: assert_true(load("res://assets/sfx/%s.wav" % n) is AudioStream, str(n))
func test_unknown_sound_does_not_crash() -> void:
    Sfx.play_at(&"nope", Vector3.ZERO); assert_true(true)
func test_effects_spawn_and_free() -> void:
    # arena world; call each Effects function; child count of Game.world increases; after 2 s (time_scale 1) it's back to the original count, except scorch
func test_volume() -> void:
    Sfx.set_master_volume(0.5)
    assert_almost(AudioServer.get_bus_volume_db(0), linear_to_db(0.5))
```

- [ ] **Step 2: Run** `--only=test_effects_audio`. Expected: FAIL.
- [ ] **Step 3: Write and run `python3 tools/make_sfx.py`.** Listen to 2–3 sounds with `aplay assets/sfx/cannon.wav`, if it's available, or rely on the owner's playtest.
- [ ] **Step 4: Implement `Effects`, `Sfx`, the effect scenes and the hooks.**
- [ ] **Step 5: Run all tests.** Expected: PASS.
- [ ] **Step 6: Visual check.** Take a screenshot of a tank fight in the match and look at it: tracers, explosion and scorch visible.
- [ ] **Step 7: Commit** `feat: combat effects and generated sound effects`

---

### Task 13: Performance, docs, export, final playtest

**Files:**
- Modify: `scripts/autoload/debug_tools.gd` (add `--bench`), `README.md`, `export_presets.cfg` (create)
- Create: `docs/PLAYTEST.md`

**Interfaces:**
- Consumes: everything.
- Produces: `--bench` (user arg) loads `match.tscn`, spawns 75 tanks/soldiers/rocket soldiers per side in the middle, orders them at each other, measures the average FPS over 20 s of real time after a 3 s warm-up, prints `BENCH avg_fps=<n> min_fps=<n> units=<n>` and quits. Export presets: "Linux" (x86_64) and "Windows Desktop", output to `export/` (git-ignored).

- [ ] **Step 1: Run the bench** `godot --path . -- --bench` at 1920×1080 windowed. Expected: `avg_fps >= 60`. If not, profile in this order: shadow distance and cascades, particle counts, target-scan frequency, avoidance neighbor count. Re-run until it passes, and record the result in the README.
- [ ] **Step 2: Write `docs/PLAYTEST.md`**, a checklist covering every spec §8 item: a full match as Azure won, a full match as Crimson lost on purpose (AI wins), every unit/building built, cancel refunds, low power slowdown visible, harvester re-routes after refinery loss, minimap click, pause/volume, restart, the counter triangle felt in practice.
- [ ] **Step 3: Write `README.md`**: what the game is, installing Godot 4.8, `godot --path .` to play, the controls table, running tests, exporting (`godot --headless --path . --export-release "Linux" export/crystal-front.x86_64`; export templates are installed from the Godot editor's *Manage Export Templates*), the screenshot from Step 5, and credits.
- [ ] **Step 4: Export Linux** with the command above (install the 4.8 export templates first: download `Godot_v4.8-stable_export_templates.tpz` and unzip its `templates/` into `~/.local/share/godot/export_templates/4.8.stable/`). Run the exported binary and confirm the main menu appears.
- [ ] **Step 5: Run the full test suite one final time and take a match screenshot for the README** (`assets/screenshot.png`).
- [ ] **Step 6: Commit** `docs: README, playtest checklist, export presets, performance bench`
- [ ] **Step 7: Owner playtest.** Hand `docs/PLAYTEST.md` to the owner. Record any issues they find as follow-up tasks; balance numbers may change, but the counter-triangle test must keep passing.
