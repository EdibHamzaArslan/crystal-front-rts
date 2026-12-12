extends TestCase
var arena: Node3D

func before_each() -> void:
	arena = load("res://tests/arena.tscn").instantiate(); add_child(arena)
	Game.map = arena; Game.world = arena
	Game.setup_sides(&"azure")
	arena.bake(); await arena.nav_ready
	Game.spawn_building(&"hq", 0, Vector3(-20, 0, 0))
	Game.spawn_building(&"power_plant", 0, Vector3(-20, 0, 10))
	Game.spawn_building(&"refinery", 0, Vector3(-8, 0, -8))  # Dock at (-5.6, 0, -3)
	while arena.is_rebaking():  # also lets the deferred free harvester spawn
		await arena.nav_ready
	Engine.time_scale = 8.0

func after_each() -> void:
	Engine.time_scale = 1.0
	while arena.is_rebaking():  # don't free the arena under a pending rebake
		await arena.nav_ready
	arena.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
	Game.reset()

func test_take_ore() -> void:
	var f: OreField = Game.map.add_ore(Vector3(10, 0, 10), 400)
	assert_eq(f.take(300), 300); assert_eq(f.take(300), 100); assert_true(f.is_empty())
	assert_true(Game.map.ore_fields().has(f))

func test_harvest_loop_pays_300_per_trip() -> void:
	var f: OreField = Game.map.add_ore(Vector3(12, 0, 0), 10000); var start := Game.sides[0].money
	await wait_seconds(40.0)
	var earned := Game.sides[0].money - start
	assert_true(earned >= 600 and earned % 300 == 0, "earned %d" % earned)
	assert_eq(10000 - f.amount - earned, Game.units_of(0)[0].load)

func test_switches_field_when_empty() -> void:
	var a: OreField = Game.map.add_ore(Vector3(10, 0, 0), 300); var b: OreField = Game.map.add_ore(Vector3(-10, 0, 15), 3000)
	await wait_seconds(40.0)
	assert_true(a.is_empty()); assert_true(b.amount < 3000, "b %d" % b.amount)

func test_waits_without_refinery_and_resumes() -> void:  # Review Focus 3
	var f: OreField = Game.map.add_ore(Vector3(12, 0, 0), 10000)
	var h: Harvester = Game.units_of(0)[0]
	await wait_seconds(9.0)   # loaded, heading back
	Game.buildings_of(0).filter(func(b): return b.def.id == &"refinery")[0].take_damage(99999, null)
	var money := Game.sides[0].money
	await wait_seconds(10.0)
	assert_eq(h.hstate, Harvester.HState.WAITING); assert_eq(h.load, 300); assert_eq(Game.sides[0].money, money)
	Game.spawn_building(&"refinery", 0, Vector3(-10, 0, -10))
	await wait_seconds(15.0)
	assert_true(Game.sides[0].money > money)
