extends TestCase
const UNITS := {  # cost, time, hp, armor, speed, range, weapon, dmg, reload, produced_at
	&"soldier": [150, 5.0, 100.0, &"infantry", 4.0, 10.0, &"bullets", 10.0, 0.8, &"barracks"],
	&"rocket_soldier": [300, 8.0, 90.0, &"infantry", 3.5, 14.0, &"rocket", 50.0, 2.5, &"barracks"],
	&"tank": [800, 12.0, 500.0, &"vehicle", 6.0, 13.0, &"cannon", 60.0, 2.0, &"war_factory"],
	&"harvester": [1200, 15.0, 600.0, &"vehicle", 5.0, 0.0, &"", 0.0, 0.0, &"war_factory"],
}
const BUILDINGS := {  # cost, time, hp, power, requires, footprint, buildable
	&"hq": [0, 0.0, 3000.0, 0, &"", Vector2(10, 8), false],
	&"power_plant": [500, 10.0, 800.0, 100, &"hq", Vector2(5, 6), true],
	&"barracks": [600, 12.0, 1000.0, -20, &"power_plant", Vector2(7, 5), true],
	&"refinery": [1500, 15.0, 1200.0, -30, &"power_plant", Vector2(8, 6), true],
	&"war_factory": [2000, 20.0, 1500.0, -40, &"refinery", Vector2(9, 7), true],
}

func test_unit_values_match_spec() -> void:
	for id in UNITS:
		var d := Defs.unit(id); var v: Array = UNITS[id]
		assert_true(d != null, str(id))
		if d == null: continue
		assert_eq(d.id, id)
		assert_eq(d.cost, v[0], str(id)); assert_almost(d.build_time, v[1], 0.01, str(id))
		assert_almost(d.max_hp, v[2], 0.01, str(id)); assert_eq(d.armor, v[3], str(id))
		assert_almost(d.speed, v[4], 0.01, str(id)); assert_almost(d.attack_range, v[5], 0.01, str(id))
		assert_eq(d.weapon, v[6], str(id)); assert_almost(d.damage, v[7], 0.01, str(id))
		assert_almost(d.reload, v[8], 0.01, str(id)); assert_eq(d.produced_at, v[9], str(id))
		assert_true(d.description != "" and d.display_name != "", str(id))
	assert_almost(Defs.unit(&"tank").splash_radius, 2.0)
	assert_almost(Defs.unit(&"soldier").splash_radius, 0.0)

func test_building_values_match_spec() -> void:
	for id in BUILDINGS:
		var d := Defs.building(id); var v: Array = BUILDINGS[id]
		assert_true(d != null, str(id))
		if d == null: continue
		assert_eq(d.id, id)
		assert_eq(d.cost, v[0], str(id)); assert_almost(d.build_time, v[1], 0.01, str(id))
		assert_almost(d.max_hp, v[2], 0.01, str(id)); assert_eq(d.power, v[3], str(id))
		assert_eq(d.requires, v[4], str(id)); assert_eq(d.footprint, v[5], str(id))
		assert_eq(d.buildable, v[6], str(id))
	assert_eq(Array(Defs.building(&"barracks").produces), [&"soldier", &"rocket_soldier"])
	assert_eq(Array(Defs.building(&"war_factory").produces), [&"tank", &"harvester"])

func test_registry_lists_and_def_of() -> void:
	for id in Defs.UNIT_IDS: assert_eq(Defs.def_of(id), Defs.unit(id))
	for id in Defs.BUILD_IDS: assert_eq(Defs.def_of(id), Defs.building(id))
	assert_eq(Defs.def_of(&"hq"), Defs.building(&"hq"))

func test_faction_colors() -> void:
	assert_eq(Defs.faction(&"azure").color.to_html(false), "3c78e1")
	assert_eq(Defs.faction(&"crimson").color.to_html(false), "d73c32")

func test_azure_is_base_values() -> void:
	var az := Defs.faction(&"azure"); var tank := Defs.unit(&"tank")
	assert_eq(Stats.cost(tank, az), 800); assert_almost(Stats.max_hp(tank, az), 500.0)
	assert_almost(Stats.speed(tank, az), 6.0); assert_almost(Stats.build_time(tank, az), 12.0)

func test_crimson_modifiers() -> void:
	var cr := Defs.faction(&"crimson")
	assert_eq(Stats.cost(Defs.unit(&"tank"), cr), 920)
	assert_almost(Stats.max_hp(Defs.unit(&"tank"), cr), 625.0)
	assert_almost(Stats.speed(Defs.unit(&"tank"), cr), 5.1)
	assert_almost(Stats.build_time(Defs.unit(&"tank"), cr), 13.2)
	assert_eq(Stats.cost(Defs.unit(&"soldier"), cr), 175)
	assert_eq(Stats.cost(Defs.building(&"war_factory"), cr), 2300)
	assert_almost(Stats.max_hp(Defs.building(&"war_factory"), cr), 1875.0)
