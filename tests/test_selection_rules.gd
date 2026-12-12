extends TestCase
var arena: Node3D

func before_each() -> void:
	arena = load("res://tests/arena.tscn").instantiate(); add_child(arena)
	Game.map = arena; Game.world = arena
	Game.setup_sides(&"azure")
	arena.bake(); await arena.nav_ready

func after_each() -> void:
	while arena.is_rebaking():  # don't free the arena under a pending rebake
		await arena.nav_ready
	arena.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
	Game.reset()

func test_box_select_own_units_only() -> void:
	var a := Game.spawn_unit(&"tank", 0, Vector3(0, 0, 0))
	var b := Game.spawn_unit(&"tank", 0, Vector3(5, 0, 0))
	var e := Game.spawn_unit(&"tank", 1, Vector3(10, 0, 0))
	var hq := Game.spawn_building(&"hq", 0, Vector3(-15, 0, 0))
	var cands: Array[Dictionary] = [
		{entity = a, screen = Vector2(50, 50), side = 0, is_unit = true},
		{entity = b, screen = Vector2(500, 50), side = 0, is_unit = true},
		{entity = e, screen = Vector2(60, 60), side = 1, is_unit = true},
		{entity = hq, screen = Vector2(70, 70), side = 0, is_unit = false},
	]
	assert_eq(SelectionRules.box_select(Rect2(0, 0, 100, 100), cands, 0), [a])
	assert_eq(SelectionRules.box_select(Rect2(100, 100, -100, -100), cands, 0), [a])  # dragged up-left

func test_right_click_actions() -> void:
	var t1 := Game.spawn_unit(&"tank", 0, Vector3(0, 0, 0))
	var t2 := Game.spawn_unit(&"tank", 0, Vector3(2, 0, 0))
	var h := Game.spawn_unit(&"harvester", 0, Vector3(4, 0, 4))
	var enemy := Game.spawn_unit(&"tank", 1, Vector3(10, 0, 10))
	var hq := Game.spawn_building(&"hq", 0, Vector3(-20, 0, 0))
	var bar := Game.spawn_building(&"barracks", 0, Vector3(-20, 0, 12))
	var ehq := Game.spawn_building(&"hq", 1, Vector3(20, 0, -20))
	var ore: OreField = Game.map.add_ore(Vector3(15, 0, 15), 1000)
	var tanks := [t1, t2]
	assert_eq(SelectionRules.right_click_action(tanks, null, 0), &"move")
	assert_eq(SelectionRules.right_click_action(tanks, enemy, 0), &"attack")
	assert_eq(SelectionRules.right_click_action(tanks, ehq, 0), &"attack")
	assert_eq(SelectionRules.right_click_action([h], ore, 0), &"harvest")
	assert_eq(SelectionRules.right_click_action(tanks, ore, 0), &"move")
	assert_eq(SelectionRules.right_click_action([bar], null, 0), &"rally")
	assert_eq(SelectionRules.right_click_action([], null, 0), &"none")
	assert_eq(SelectionRules.right_click_action(tanks, hq, 0), &"move")
	assert_eq(SelectionRules.right_click_action([hq], null, 0), &"none")  # HQ isn't a factory

func test_spread_grid() -> void:
	var pts := SelectionRules.spread(Vector3(10, 0, 10), 4)
	assert_eq(pts.size(), 4)
	assert_true(pts[0].distance_to(pts[1]) > 1.49 and pts[0].distance_to(pts[1]) < 1.51)
	var c := Vector3.ZERO
	for p in pts: c += p
	assert_true((c / 4.0).distance_to(Vector3(10, 0, 10)) < 0.01, "grid centered on target")

func test_selection_drops_dead_entities() -> void:  # Review Focus 4
	var pi := PlayerInput.new(); add_child(pi)
	var u1 := Game.spawn_unit(&"tank", 0, Vector3(0, 0, 0))
	var u2 := Game.spawn_unit(&"tank", 0, Vector3(3, 0, 0))
	pi.selection = [u1, u2]
	assert_true(u1.selected and u2.selected)
	var emitted := []
	pi.selection_changed.connect(func(sel): emitted.append(sel.size()))
	u1.take_damage(9999, null); await get_tree().process_frame
	assert_eq(pi.get_selection(), [u2])
	assert_true(emitted.size() >= 1, "selection_changed emitted")
	pi.queue_free()

func test_placement_ghost_has_no_hitbox() -> void:
	Game.spawn_building(&"hq", 0, Vector3(-20, 0, 0))
	assert_true(Orders.order_building(0, &"power_plant"))
	Game.sides[0].build_slot.tick(9999.0, 1.0)
	var pi := PlayerInput.new(); add_child(pi)
	pi.begin_placement(&"power_plant")
	assert_eq(pi.placing, &"power_plant")
	assert_true(pi.ghost != null)
	for n in pi.ghost.find_children("*", "", true, false):
		assert_true(not n.is_in_group(&"navmesh_source"), "ghost node in navmesh_source: " + n.name)
		assert_true(not n is CollisionObject3D, "ghost has a collider: " + n.name)
	assert_eq(Game.buildings_of(0).size(), 1)  # the ghost isn't a building
	pi.cancel_placement()
	assert_eq(pi.placing, &"")
	assert_true(pi.ghost == null)
	assert_true(Game.sides[0].build_slot.is_ready())  # cancelling placement keeps it READY
	pi.queue_free()
