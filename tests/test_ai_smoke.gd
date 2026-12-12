extends TestCase
## Slow (about a minute of real time): full match scene against a passive player.

func test_ai_builds_economy_and_attacks() -> void:
	Match.player_faction = &"azure"
	var m = load("res://scenes/match.tscn").instantiate()
	add_child(m)
	await m.ready_to_play
	m.get_node("PlayerInput").set_process_unhandled_input(false)
	Engine.time_scale = 8.0
	var player_hq: Building = Game.buildings_of(0)[0]
	var hq_hp := player_hq.hp
	await wait_seconds(480.0)
	var ai := Game.sides[1]
	for id in [&"refinery", &"barracks", &"war_factory"]:
		assert_true(ai.count(id) >= 1, str(id))
	assert_true(Game.units_of(1).filter(func(u): return u is Harvester).size() >= 2)
	assert_true(not is_instance_valid(player_hq) or player_hq.hp < hq_hp, "a wave reached the player")
	assert_true(ai.money >= 0)
	assert_eq(ai.total_spent, 5000 + ai.total_income - ai.money)
	m.queue_free()
