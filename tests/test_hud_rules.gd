extends TestCase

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

func test_unit_states() -> void:
	Game.setup_sides(&"azure")
	var s := Game.sides[0]; s.add_building(Defs.building(&"barracks"))
	var b: Building = load(Defs.building(&"barracks").scene_path).instantiate()
	b.setup(0, Defs.building(&"barracks")); Game.register(b)  # a factory without a scene tree
	assert_eq(HudRules.button_state(&"soldier", s), HudRules.BtnState.AVAILABLE)
	assert_eq(HudRules.button_state(&"tank", s), HudRules.BtnState.LOCKED)
	s.money = 100
	assert_eq(HudRules.button_state(&"soldier", s), HudRules.BtnState.UNAFFORDABLE)
	s.money = 5000
	for i in Building.QUEUE_MAX:
		b.queue.enqueue(Defs.unit(&"soldier"), 150, 5.0)
	assert_eq(HudRules.button_state(&"soldier", s), HudRules.BtnState.BUSY)
	Game.unregister(b); b.free(); Game.reset()
