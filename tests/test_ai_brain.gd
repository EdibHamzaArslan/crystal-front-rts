extends TestCase

func _side() -> SideState:
	var s := SideState.new(1, Defs.faction(&"azure"), 5000)
	s.add_building(Defs.building(&"hq"))
	return s

func _full_order(s: SideState, brain: AIBrain) -> Array[StringName]:
	var seen: Array[StringName] = []
	for i in 6:
		var id := brain.next_building(s)
		seen.append(id)
		s.add_building(Defs.building(id))
	return seen

func test_build_order_sequence() -> void:
	var seen := _full_order(_side(), AIBrain.new())
	assert_eq(seen, [&"power_plant", &"refinery", &"barracks", &"power_plant", &"war_factory", &"refinery"] as Array[StringName])

func test_extra_power_when_low_margin() -> void:
	var s := _side()
	var brain := AIBrain.new()
	_full_order(s, brain)
	assert_eq(brain.next_building(s), &"")  # produced 200, used 120: margin 80
	s.add_building(Defs.building(&"war_factory"))
	s.add_building(Defs.building(&"barracks"))  # used 180: margin 20
	assert_eq(brain.next_building(s), &"power_plant")

func test_rebuilds_destroyed() -> void:
	var s := _side()
	var brain := AIBrain.new()
	_full_order(s, brain)
	s.remove_building(Defs.building(&"refinery"))
	assert_eq(brain.next_building(s), &"refinery")

func test_skips_entry_with_missing_requirement() -> void:
	var s := _side()
	var brain := AIBrain.new()
	assert_eq(brain.next_building(s), &"power_plant")
	s.add_building(Defs.building(&"power_plant"))
	s.add_building(Defs.building(&"barracks"))  # no refinery yet
	assert_eq(brain.next_building(s), &"refinery")
	s.remove_building(Defs.building(&"power_plant"))  # refinery now lacks its requirement
	assert_eq(brain.next_building(s), &"power_plant")

func test_harvesters_wanted() -> void:
	var s := _side()
	assert_eq(AIBrain.new().harvesters_wanted(s), 0)
	s.add_building(Defs.building(&"refinery"))
	s.add_building(Defs.building(&"refinery"))
	assert_eq(AIBrain.new().harvesters_wanted(s), 4)

func test_counter_choice() -> void:
	var s := _side()
	s.add_building(Defs.building(&"barracks"))
	s.add_building(Defs.building(&"war_factory"))
	var brain := AIBrain.new()
	assert_eq(brain.choose_unit({&"tank": 5, &"soldier": 1}, s), &"rocket_soldier")
	assert_eq(brain.choose_unit({&"rocket_soldier": 3}, s), &"soldier")
	assert_eq(brain.choose_unit({&"soldier": 4}, s), &"tank")
	var s2 := _side()
	s2.add_building(Defs.building(&"barracks"))
	assert_true(brain.choose_unit({&"soldier": 4}, s2) != &"tank")
	assert_eq(brain.choose_unit({&"soldier": 4}, s2) in [&"soldier", &"rocket_soldier"], true)
	assert_eq(brain.choose_unit({}, _side()), &"")

func test_cycle_without_enemy_army() -> void:
	var s := _side()
	s.add_building(Defs.building(&"barracks"))
	s.add_building(Defs.building(&"war_factory"))
	var brain := AIBrain.new()
	var seen := {}
	for i in 3:
		seen[brain.choose_unit({}, s)] = true
	assert_eq(seen.size(), 3)

func test_wave_rules() -> void:
	var b := AIBrain.new()
	assert_eq(b.wave_threshold(0), 2500)
	assert_eq(b.wave_threshold(1), 3125)
	assert_true(not b.should_attack(2000, 0, 100.0))
	assert_true(b.should_attack(2000, 0, 330.0))
	assert_true(b.should_attack(3125, 1, 10.0))
	assert_true(not b.should_attack(0, 0, 400.0))
	assert_true(not b.should_attack(2000, 1, 400.0))

func test_stalled_army_launches_wave() -> void:
	var b := AIBrain.new()
	# worth 4500 but the next wave needs 6103: it would wait forever once income is gone
	assert_true(not b.should_attack(4500, 5, 1500.0, 30.0))  # income stopped only 30 s ago
	assert_true(b.should_attack(4500, 5, 1500.0, 90.0))
	assert_true(not b.should_attack(0, 5, 1500.0, 500.0))  # nothing to send
	assert_true(not b.should_attack(4500, 5, 1500.0))  # default: income still growing
	# normal early play: income keeps coming, so a flat army is just saving money
	assert_true(not b.should_attack(695, 0, 157.0, 0.0))
	# no stall launch before the first-wave time, even if income reads flat
	assert_true(not b.should_attack(695, 0, 200.0, 120.0))
	assert_true(b.should_attack(695, 0, 335.0, 120.0))

func test_missing_harvester_is_reserved_first() -> void:
	var b := AIBrain.new()
	var s := _full_side()
	assert_true(b.needs_harvester(s, 1))  # 2 refineries want 4
	assert_true(not b.needs_harvester(s, 4))
	var bare := _side()
	assert_true(not b.needs_harvester(bare, 0))  # no refinery, none wanted
	var no_factory := _side()
	no_factory.add_building(Defs.building(&"power_plant"))
	no_factory.add_building(Defs.building(&"refinery"))
	no_factory.add_building(Defs.building(&"refinery"))
	assert_true(not b.needs_harvester(no_factory, 0))  # harvester not buildable yet

func _full_side() -> SideState:
	var s := _side()
	for id in [&"power_plant", &"refinery", &"barracks", &"power_plant", &"war_factory", &"refinery"]:
		s.add_building(Defs.building(id))
	return s
