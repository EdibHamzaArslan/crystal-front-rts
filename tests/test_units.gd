extends TestCase
var arena: Node3D

func before_each() -> void:
	arena = load("res://tests/arena.tscn").instantiate(); add_child(arena)
	Game.map = arena; Game.world = arena
	Game.setup_sides(&"azure")
	arena.bake(); await arena.nav_ready
	Engine.time_scale = 4.0

func after_each() -> void:
	Engine.time_scale = 1.0
	arena.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
	Game.reset()

func test_move_order_arrives() -> void:
	var u := Game.spawn_unit(&"soldier", 0, Vector3.ZERO); u.order_move(Vector3(10, 0, 0))
	await wait_seconds(5.0)
	assert_true(u.global_position.distance_to(Vector3(10, 0, 0)) < 1.0, str(u.global_position))
	assert_eq(u.order, Unit.Order.IDLE)

func test_idle_auto_attack_soldier_beats_rocket_soldier() -> void:
	var s := Game.spawn_unit(&"soldier", 0, Vector3.ZERO)
	var r := Game.spawn_unit(&"rocket_soldier", 1, Vector3(8, 0, 0))
	await wait_seconds(15.0)
	assert_true(not is_instance_valid(r)); assert_true(is_instance_valid(s))

func test_move_order_ignores_enemies() -> void:
	var u := Game.spawn_unit(&"soldier", 0, Vector3(0, 0, -5))
	var e := Game.spawn_unit(&"tank", 1, Vector3(4, 0, 0)); e.order_stop(); e.set_physics_process(false)
	u.order_move(Vector3(0, 0, 20)); await wait_seconds(2.0)
	assert_almost(e.hp, e.max_hp); assert_true(u.global_position.z > 0.0, "moved: %s" % u.global_position)

func test_attack_order_chases_out_of_range_target() -> void:
	var u := Game.spawn_unit(&"tank", 0, Vector3(-20, 0, 0))
	var t := Game.spawn_unit(&"soldier", 1, Vector3(20, 0, 0)); t.set_physics_process(false)
	u.order_attack(t); await wait_seconds(10.0)
	assert_true(not is_instance_valid(t) or t.hp < t.max_hp)

func test_stop_order_cancels_attack() -> void:
	var u := Game.spawn_unit(&"tank", 0, Vector3(-20, 0, 0))
	var t := Game.spawn_unit(&"soldier", 1, Vector3(20, 0, 0)); t.set_physics_process(false)
	u.order_attack(t); await wait_seconds(1.0)
	u.order_stop(); var p := u.global_position
	await wait_seconds(1.0)
	assert_eq(u.order, Unit.Order.IDLE); assert_true(u.global_position.distance_to(p) < 0.5)

func test_idle_unit_returns_after_leash() -> void:
	var u := Game.spawn_unit(&"soldier", 0, Vector3.ZERO)
	var e := Game.spawn_unit(&"tank", 1, Vector3(9, 0, 0)); e.set_physics_process(false)
	await wait_seconds(0.5); e.global_position = Vector3(28, 0, 0)
	await wait_seconds(8.0)
	assert_true(u.global_position.distance_to(Vector3.ZERO) < 2.0, str(u.global_position))

func test_idle_unit_chases_within_leash() -> void:
	var u := Game.spawn_unit(&"soldier", 0, Vector3.ZERO)
	var e := Game.spawn_unit(&"tank", 1, Vector3(9, 0, 0)); e.set_physics_process(false)
	await wait_seconds(0.5); e.global_position = Vector3(16, 0, 0)  # out of range, inside leash
	await wait_seconds(3.0)
	assert_true(u.global_position.x > 2.0, "chased: %s" % u.global_position)

func test_cannon_splash_hits_enemies_only() -> void:
	var t := Game.spawn_unit(&"tank", 0, Vector3.ZERO)
	var a := Game.spawn_unit(&"soldier", 1, Vector3(10, 0, 0))
	var b := Game.spawn_unit(&"soldier", 1, Vector3(10, 0, 1.5))
	var f := Game.spawn_unit(&"soldier", 0, Vector3(10, 0, -1.5))
	for x in [a, b, f]: x.set_physics_process(false)
	t.order_attack(a); await wait_seconds(0.5)
	assert_almost(a.hp, a.max_hp - 75.0)
	assert_almost(b.hp, b.max_hp - 75.0 * 0.5); assert_almost(f.hp, f.max_hp)

func test_shared_target_death_is_safe() -> void:  # Review Focus 2
	var t := Game.spawn_unit(&"soldier", 1, Vector3(8, 0, 0)); t.set_physics_process(false)
	var us := [Game.spawn_unit(&"soldier", 0, Vector3(0, 0, -1)), Game.spawn_unit(&"soldier", 0, Vector3(0, 0, 1))]
	for u in us: u.order_attack(t)
	var t2 := Game.spawn_unit(&"soldier", 1, Vector3(7, 0, 4)); t2.set_physics_process(false)
	await wait_seconds(8.0)
	assert_true(not is_instance_valid(t))
	assert_true(us.all(func(u): return u.order == Unit.Order.IDLE and (u.target == null or u.target == t2)))
	assert_true(not is_instance_valid(t2) or t2.hp < t2.max_hp, "attackers re-acquired t2")

func test_death_unregisters() -> void:
	var u := Game.spawn_unit(&"soldier", 1, Vector3.ZERO)
	var died := []
	Game.entity_died.connect(func(e): died.append(e), CONNECT_ONE_SHOT)
	u.take_damage(1000, null)
	await get_tree().process_frame
	assert_eq(Game.units_of(1).size(), 0); assert_eq(died.size(), 1)

func test_faction_model_and_crimson_stats() -> void:
	var u := Game.spawn_unit(&"tank", 1, Vector3.ZERO)   # side 1 = crimson
	assert_true(u.get_node("ModelCrimson").visible and not u.get_node("ModelAzure").visible)
	assert_almost(u.max_hp, 625.0)
	var a := Game.spawn_unit(&"tank", 0, Vector3(5, 0, 5))
	assert_true(a.get_node("ModelAzure").visible and not a.get_node("ModelCrimson").visible)
	assert_almost(a.max_hp, 500.0)

func test_team_color_applied() -> void:
	var u := Game.spawn_unit(&"soldier", 1, Vector3.ZERO)
	var team := u.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_in_group(&"team_color"))
	assert_true(team.size() > 0)
	for m in team: assert_eq(m.material_override.albedo_color, Defs.faction(&"crimson").color)

func test_registry_queries() -> void:
	Game.spawn_unit(&"soldier", 0, Vector3.ZERO); Game.spawn_unit(&"tank", 1, Vector3(5, 0, 0))
	assert_eq(Game.units_of(0).size(), 1); assert_eq(Game.enemies_of(0).size(), 1)
	assert_eq(Game.entities_of(1).size(), 1); assert_eq(Game.buildings_of(0).size(), 0)

func test_unit_spawned_at_navmesh_height_moves() -> void:  # review finding 1
	var u := Game.spawn_unit(&"soldier", 0, Vector3(0, 0.5, 0)); u.order_move(Vector3(10, 0, 0))
	await wait_seconds(5.0)
	assert_true(u.global_position.distance_to(Vector3(10, 0, 0)) < 1.0, str(u.global_position))

func test_crowded_move_order_ends() -> void:  # review finding 2
	var us: Array[Unit] = []
	for i in 5: us.append(Game.spawn_unit(&"soldier", 0, Vector3(-10, 0, -3 + i * 1.5)))
	for i in 4: us.append(Game.spawn_unit(&"tank", 0, Vector3(-20, 0, -6 + i * 4.0)))
	for u in us: u.order_move(Vector3(10, 0, 0))
	await wait_seconds(20.0)
	var stuck := us.filter(func(u): return u.order != Unit.Order.IDLE)
	assert_eq(stuck.size(), 0, "units still in MOVE")

func test_move_order_detours_around_wall() -> void:  # stall rule must not cancel a detour
	var wall := Obstacle.new(); wall.kind = Obstacle.Kind.RIDGE; wall.size = Vector2(3, 30)
	arena.add_child(wall)
	arena.bake(); await arena.nav_ready
	var u := Game.spawn_unit(&"rocket_soldier", 1, Vector3(-3, 0, 0))  # Crimson: slowest unit
	u.order_move(Vector3(4, 0, 0))
	await wait_seconds(20.0)
	assert_true(u.global_position.distance_to(Vector3(4, 0, 0)) < 1.0, str(u.global_position))
