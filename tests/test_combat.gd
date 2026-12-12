extends TestCase
func test_damage_table() -> void:
	assert_almost(CombatRules.damage(&"bullets", &"infantry", 10), 10.0)
	assert_almost(CombatRules.damage(&"bullets", &"vehicle", 10), 2.5)
	assert_almost(CombatRules.damage(&"bullets", &"building", 10), 2.0)
	assert_almost(CombatRules.damage(&"rocket", &"infantry", 50), 15.0)
	assert_almost(CombatRules.damage(&"rocket", &"vehicle", 50), 100.0)
	assert_almost(CombatRules.damage(&"rocket", &"building", 50), 50.0)
	assert_almost(CombatRules.damage(&"cannon", &"infantry", 60), 75.0)
	assert_almost(CombatRules.damage(&"cannon", &"vehicle", 60), 48.0)
	assert_almost(CombatRules.damage(&"cannon", &"building", 60), 72.0)

# Lanchester strength per equal budget: dps(a->b) * hp_a / cost_a^2
func _strength(a: UnitDef, b: UnitDef) -> float:
	var dps := CombatRules.damage(a.weapon, b.armor, a.damage) / a.reload
	return dps * a.max_hp / float(a.cost * a.cost)

func test_counter_triangle_cost_efficiency() -> void:
	var s := Defs.unit(&"soldier"); var r := Defs.unit(&"rocket_soldier"); var t := Defs.unit(&"tank")
	assert_true(_strength(s, r) / _strength(r, s) >= 1.25, "soldier beats rocket")
	assert_true(_strength(r, t) / _strength(t, r) >= 1.25, "rocket beats tank")
	assert_true(_strength(t, s) / _strength(s, t) >= 1.25, "tank beats soldier")
