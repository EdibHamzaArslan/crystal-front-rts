extends TestCase
func _side() -> SideState: return SideState.new(0, Defs.faction(&"azure"), 5000)
func test_spend_and_refund() -> void:
	var s := _side()
	assert_true(s.spend(600)); assert_eq(s.money, 4400)
	assert_true(not s.spend(9999)); assert_eq(s.money, 4400)
	s.refund(600); assert_eq(s.money, 5000); assert_eq(s.total_spent, 0)
func test_income_counts_but_refund_does_not() -> void:
	var s := _side(); var seen := []
	s.money_changed.connect(func(m): seen.append(m))
	s.add_income(300); s.spend(100); s.refund(100)
	assert_eq(s.total_income, 300); assert_eq(seen, [5300, 5200, 5300])
	assert_true(s.can_afford(5300)); assert_true(not s.can_afford(5301))
func test_power_and_slowdown() -> void:
	var s := _side()
	s.add_building(Defs.building(&"hq")); s.add_building(Defs.building(&"power_plant"))
	s.add_building(Defs.building(&"barracks"))
	assert_eq(s.power_produced, 100); assert_eq(s.power_used, 20)
	assert_almost(s.production_speed(), 1.0)
	s.add_building(Defs.building(&"refinery")); s.add_building(Defs.building(&"war_factory"))
	s.add_building(Defs.building(&"barracks"))   # used 110 > 100
	assert_true(s.is_low_power()); assert_almost(s.production_speed(), 0.5)
	s.remove_building(Defs.building(&"barracks"))
	assert_eq(s.power_used, 90); assert_true(not s.is_low_power()); assert_eq(s.count(&"barracks"), 1)
func test_requirements() -> void:
	var s := _side(); s.add_building(Defs.building(&"hq"))
	assert_true(not s.meets_requirement(Defs.building(&"barracks")))
	s.add_building(Defs.building(&"power_plant"))
	assert_true(s.meets_requirement(Defs.building(&"barracks")))
	assert_true(not s.meets_requirement(Defs.building(&"war_factory")))
	assert_true(not s.meets_requirement(Defs.unit(&"tank")))
	s.add_building(Defs.building(&"barracks"))
	assert_true(s.meets_requirement(Defs.unit(&"soldier")))
func test_has_any_building() -> void:
	var s := _side(); assert_true(not s.has_any_building())
	s.add_building(Defs.building(&"hq")); assert_true(s.has_any_building())
	s.remove_building(Defs.building(&"hq")); assert_true(not s.has_any_building())
