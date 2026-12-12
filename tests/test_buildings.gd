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
	while arena.is_rebaking():  # don't free the arena under a pending rebake
		await arena.nav_ready
	arena.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
	Game.reset()

func _base() -> Building:
	return Game.spawn_building(&"hq", 0, Vector3(-20, 0, 0))

func _factories(id: StringName) -> Array[Building]:
	return Game.buildings_of(0).filter(func(b): return b.def.id == id)

func test_power_plant_power_and_destruction() -> void:
	_base(); var pp := Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 0))
	assert_eq(Game.sides[0].power_produced, 100)
	pp.take_damage(99999, null); await get_tree().process_frame
	assert_eq(Game.sides[0].power_produced, 0); assert_true(not is_instance_valid(pp))

func test_killer_side_counts_destroyed_building() -> void:
	_base(); var pp := Game.spawn_building(&"power_plant", 1, Vector3(-10, 0, 0))
	var t := Game.spawn_unit(&"tank", 0, Vector3(-10, 0, 15)); t.set_physics_process(false)
	var attacked := []
	Game.building_attacked.connect(func(s, a): attacked.append([s, a]))
	pp.take_damage(10, t)
	assert_eq(attacked.size(), 1); assert_true(attacked.size() == 1 and attacked[0][0] == 1 and attacked[0][1] == t)
	pp.take_damage(99999, t)
	assert_eq(Game.sides[0].buildings_destroyed, 1); assert_eq(Game.sides[1].buildings_destroyed, 0)

func test_order_unit_spends_and_spawns_at_rally() -> void:
	_base(); Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 8))
	var b := Game.spawn_building(&"barracks", 0, Vector3(-10, 0, -8)); b.set_rally(Vector3(0, 0, -8))
	assert_true(Orders.order_unit(0, &"soldier")); assert_eq(Game.sides[0].money, 4850)
	assert_eq(Orders.queued_count(0, &"soldier"), 1)
	await wait_seconds(5.5)
	assert_eq(Game.units_of(0).size(), 1); assert_eq(Game.sides[0].units_built, 1)
	await wait_seconds(4.0)
	assert_true(Game.units_of(0).size() == 1 and Game.units_of(0)[0].global_position.distance_to(Vector3(0, 0, -8)) < 1.5)

func test_orders_fail_without_factory_or_money() -> void:
	var msgs := []
	Game.message.connect(func(text, s): msgs.append([text, s]))
	_base(); assert_true(not Orders.order_unit(0, &"soldier")); assert_eq(Game.sides[0].money, 5000)
	assert_true(msgs.has(["Requires Barracks", 0]), str(msgs))
	Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 8))
	Game.spawn_building(&"barracks", 0, Vector3(-10, 0, -8))
	Game.sides[0].money = 100
	assert_true(not Orders.order_unit(0, &"soldier")); assert_eq(Game.sides[0].money, 100)
	assert_true(msgs.has(["Not enough money", 0]), str(msgs))
	assert_eq(Orders.queued_count(0, &"soldier"), 0)

func test_orders_split_across_two_barracks() -> void:
	_base(); Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 8))
	Game.spawn_building(&"barracks", 0, Vector3(-10, 0, -8))
	Game.spawn_building(&"barracks", 0, Vector3(-10, 0, -16))
	assert_true(Orders.order_unit(0, &"soldier")); assert_true(Orders.order_unit(0, &"soldier"))
	for b in _factories(&"barracks"):
		assert_eq(b.queue.size(), 1)
	assert_eq(Orders.queued_count(0, &"soldier"), 2)
	assert_true(Orders.cancel_unit(0, &"soldier")); assert_eq(Game.sides[0].money, 4850)
	assert_eq(Orders.queued_count(0, &"soldier"), 1)
	assert_true(not Orders.cancel_unit(0, &"rocket_soldier"))

func test_unit_queue_max_five_per_factory() -> void:
	_base(); Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 8))
	Game.spawn_building(&"barracks", 0, Vector3(-10, 0, -8))
	for i in 5:
		assert_true(Orders.order_unit(0, &"soldier"))
	var msgs := []
	Game.message.connect(func(text, s): msgs.append([text, s]))
	assert_true(not Orders.order_unit(0, &"soldier")); assert_eq(Game.sides[0].money, 5000 - 5 * 150)
	assert_true(msgs.has(["Queue full", 0]), str(msgs))

func test_building_slot_flow_and_refund() -> void:
	_base()
	assert_true(not Orders.order_building(0, &"barracks"))
	assert_true(Orders.order_building(0, &"power_plant")); assert_eq(Game.sides[0].money, 4500)
	assert_true(not Orders.order_building(0, &"power_plant"))
	var ready := []
	Game.building_ready.connect(func(s): ready.append(s))
	await wait_seconds(10.5); assert_true(Game.sides[0].build_slot.is_ready())
	assert_eq(ready, [0])
	assert_true(not Orders.place_building(0, Vector3(25, 0, 25)))     # too far
	assert_true(Game.sides[0].build_slot.is_ready())
	assert_true(Orders.place_building(0, Vector3(-8, 0, 0)))
	assert_eq(Game.sides[0].count(&"power_plant"), 1)
	assert_true(Orders.order_building(0, &"barracks")); assert_true(Orders.cancel_building(0))
	assert_eq(Game.sides[0].money, 4500)
	assert_true(not Orders.cancel_building(0))

func test_cannot_place_on_units() -> void:  # Review Focus 1
	_base(); Game.spawn_unit(&"soldier", 0, Vector3(-8, 0, 0))
	assert_true(not Orders.can_place(0, &"power_plant", Vector3(-8, 0, 0)))
	assert_true(Orders.can_place(0, &"power_plant", Vector3(-8, 0, 8)))

func test_unit_size_blocks_placement() -> void:
	_base(); var h := Game.spawn_unit(&"harvester", 0, Vector3(-8, 0, 14))
	h.set_physics_process(false)
	var pp := Defs.building(&"power_plant").footprint
	var edge_z := 8.0 - pp.y / 2.0  # planned plant at z=8: its near edge
	h.global_position = Vector3(-8, 0, edge_z - 1.0)
	assert_true(not Orders.can_place(0, &"power_plant", Vector3(-8, 0, 8)))
	h.global_position = Vector3(-8, 0, 20)
	assert_true(Orders.can_place(0, &"power_plant", Vector3(-8, 0, 8)))

func test_trained_units_do_not_stack() -> void:
	_base(); Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 8))
	Game.spawn_building(&"barracks", 0, Vector3(-10, 0, -8))
	for i in 3:
		assert_true(Orders.order_unit(0, &"soldier"))
	await wait_seconds(24.0)
	var us := Game.units_of(0)
	assert_eq(us.size(), 3)
	for i in us.size():
		for j in range(i + 1, us.size()):
			assert_true(us[i].global_position.distance_to(us[j].global_position) > 0.8)

func test_cannot_place_on_buildings_or_outside_bounds() -> void:
	_base()
	assert_true(not Orders.can_place(0, &"power_plant", Vector3(-18, 0, 0)))  # overlaps the HQ
	assert_true(not Orders.can_place(0, &"power_plant", Vector3(-28, 0, 0)))  # sticks out of the arena

func test_low_power_halves_speed() -> void:
	_base()
	Game.spawn_building(&"power_plant", 0, Vector3(-20, 0, 10))
	Game.spawn_building(&"barracks", 0, Vector3(-10, 0, 0))
	Game.spawn_building(&"refinery", 0, Vector3(-20, 0, -10))
	Game.spawn_building(&"war_factory", 0, Vector3(-8, 0, -12))
	assert_eq(Game.sides[0].power_used, 90); assert_true(not Game.sides[0].is_low_power())
	Game.spawn_building(&"barracks", 0, Vector3(-8, 0, 10))
	assert_eq(Game.sides[0].power_used, 110); assert_true(Game.sides[0].is_low_power())
	assert_true(Orders.order_unit(0, &"soldier"))
	await wait_seconds(6.0)
	assert_eq(Game.sides[0].units_built, 0)
	await wait_seconds(4.5)
	assert_eq(Game.sides[0].units_built, 1)

func test_refinery_spawns_free_harvester() -> void:
	_base(); Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 8))
	var r := Game.spawn_building(&"refinery", 0, Vector3(-10, 0, -8))
	await wait_seconds(0.5)
	var hs := Game.units_of(0).filter(func(u): return u.def.id == &"harvester")
	assert_eq(hs.size(), 1)
	assert_true(hs.size() == 1 and not r.footprint().has_point(Vector2(hs[0].global_position.x, hs[0].global_position.z)))

func test_building_blocks_navmesh() -> void:
	_base(); var wf := Game.spawn_building(&"war_factory", 0, Vector3(0, 0, 0))
	await Game.map.nav_ready
	var path := NavigationServer3D.map_get_path(Game.map.nav.get_navigation_map(), Vector3(-10, 0, 0), Vector3(10, 0, 0), true)
	assert_true(path.size() > 2)
	for p in path: assert_true(not wf.footprint().grow(-0.5).has_point(Vector2(p.x, p.z)))

func test_destroyed_building_unblocks_navmesh() -> void:
	_base(); var wf := Game.spawn_building(&"war_factory", 0, Vector3(0, 0, 0))
	await Game.map.nav_ready
	wf.take_damage(99999, null)
	await Game.map.nav_ready
	var rid: RID = Game.map.nav.get_navigation_map()
	var p := NavigationServer3D.map_get_closest_point(rid, Vector3.ZERO)
	assert_true(Vector2(p.x, p.z).length() < 0.5, "center walkable again: %s" % p)

func test_boxed_in_exit_spawns_on_navmesh() -> void:  # Review Focus 5
	_base(); var wf := Game.spawn_building(&"war_factory", 0, Vector3(0, 0, 0))
	var exit_pos: Vector3 = wf.get_node(^"Exit").global_position
	var blockers: Array[Building] = [wf]
	# Three power plants close the pocket in front of the Exit (the factory closes the fourth side).
	for p in [Vector3(-5.5, 0, 7.5), Vector3(5.5, 0, 7.5), Vector3(0, 0, 9.5)]:
		blockers.append(Game.spawn_building(&"power_plant", 0, p))
	await Game.map.nav_ready
	assert_true(Orders.order_unit(0, &"tank"))
	await wait_seconds(12.5)
	assert_eq(Game.units_of(0).size(), 1)
	if Game.units_of(0).size() != 1:
		return
	var t: Unit = Game.units_of(0)[0]
	var rid: RID = Game.map.nav.get_navigation_map()
	var p := NavigationServer3D.map_get_closest_point(rid, t.global_position)
	# XZ only: units live at y = 0 while the arena navmesh surface sits 0.5 m higher
	assert_true(Vector2(t.global_position.x, t.global_position.z).distance_to(Vector2(p.x, p.z)) < 0.5, "on navmesh: %s vs %s" % [t.global_position, p])
	assert_true(Vector2(t.global_position.x, t.global_position.z).distance_to(Vector2(exit_pos.x, exit_pos.z)) > 1.0, "not at the boxed-in exit")
	for b in blockers:
		assert_true(not b.footprint().has_point(Vector2(t.global_position.x, t.global_position.z)), "inside %s" % b.def.id)

func test_dying_factory_refunds_its_queue() -> void:
	_base(); Game.spawn_building(&"power_plant", 0, Vector3(-10, 0, 8))
	var b := Game.spawn_building(&"barracks", 0, Vector3(-10, 0, -8))
	assert_true(Orders.order_unit(0, &"soldier")); assert_true(Orders.order_unit(0, &"rocket_soldier"))
	var s := Game.sides[0]
	assert_eq(s.money, 5000 - 150 - 300)
	b.take_damage(99999, null); await get_tree().process_frame
	assert_eq(s.money, 5000); assert_eq(s.total_spent, 0)
