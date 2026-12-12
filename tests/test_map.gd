extends TestCase
var map: GameMap

func before_each() -> void:
	map = load("res://scenes/map/map01.tscn").instantiate(); add_child(map)
	map.bake(); await map.nav_ready

func after_each() -> void:
	map.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame

func test_start_positions() -> void:
	assert_eq(map.start_position(0), Vector3(-55, 0, 55)); assert_eq(map.start_position(1), Vector3(55, 0, -55))

func test_path_between_bases() -> void:
	var rid := map.nav.get_navigation_map()
	var path := NavigationServer3D.map_get_path(rid, Vector3(-50, 0, 45), Vector3(50, 0, -45), true)
	assert_true(path.size() > 1); assert_true(path.size() > 0 and path[-1].distance_to(Vector3(50, 0, -45)) < 3.0)

func test_obstacles_block_navmesh() -> void:
	var rid := map.nav.get_navigation_map()
	for o in map.find_children("*", "StaticBody3D", true, false):
		if o is Obstacle:
			var c: Vector2 = o.footprint().get_center()
			var p := NavigationServer3D.map_get_closest_point(rid, Vector3(c.x, 0, c.y))
			assert_true(Vector2(p.x, p.z).distance_to(c) > 1.0, "obstacle %s is walkable" % o.name)

func test_ore_amounts_and_symmetry() -> void:
	var fields := map.ore_fields(); assert_eq(fields.size(), 4)
	var total := 0
	for f in fields:
		total += f.amount
		assert_true(fields.any(func(o): return o.global_position.distance_to(-f.global_position) < 1.0))
	assert_eq(total, 50000)

func test_obstacles_are_point_symmetric() -> void:
	var centers: Array[Vector2] = []
	for o in map.find_children("*", "StaticBody3D", true, false):
		if o is Obstacle: centers.append(o.footprint().get_center())
	assert_true(centers.size() >= 8, "has obstacles")
	for c in centers:
		assert_true(centers.any(func(d): return d.distance_to(-c) < 1.0), "mirror of %s" % c)

func test_blockers_include_obstacles_and_ore() -> void:
	var n_obst := map.find_children("*", "StaticBody3D", true, false).filter(func(o): return o is Obstacle).size()
	assert_eq(map.blocker_rects().size(), n_obst + 4)

func test_bases_are_clear_of_obstacles() -> void:
	var rects: Array[Rect2] = []
	for o in map.find_children("*", "StaticBody3D", true, false):
		if o is Obstacle: rects.append(o.footprint())
	for side in 2:
		var p := map.start_position(side)
		var base := PlacementRules.footprint_rect(p, Vector2(30, 30))
		for r in rects: assert_true(not base.intersects(r), "base %d blocked by %s" % [side, r])

func test_ore_take_shrinks_field() -> void:
	var f: OreField = map.ore_fields()[0]
	var start := f.amount
	assert_eq(f.take(300), 300); assert_eq(f.amount, start - 300)
	f.amount = 100; assert_eq(f.take(300), 100); assert_true(f.is_empty())
	assert_eq(f.take(300), 0)

func test_nav_usable_right_after_nav_ready() -> void:  # review finding 3
	for i in 6:
		var a: Node3D = load("res://tests/arena.tscn").instantiate(); add_child(a)
		a.bake(); await a.nav_ready
		var path := NavigationServer3D.map_get_path(a.nav.get_navigation_map(), Vector3(-5, 0, 0), Vector3(5, 0, 0), true)
		assert_true(path.size() > 1, "arena %d: empty path right after nav_ready" % i)
		a.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
