extends TestCase

func test_match_starts_with_hqs_and_money() -> void:
	Match.player_faction = &"crimson"
	var m = load("res://scenes/match.tscn").instantiate(); add_child(m); await m.ready_to_play
	assert_eq(Game.sides[0].faction.id, &"crimson"); assert_eq(Game.sides[1].faction.id, &"azure")
	for s in 2:
		assert_eq(Game.sides[s].money, 5000); assert_eq(Game.buildings_of(s).size(), 1)
		assert_eq(Game.buildings_of(s)[0].def.id, &"hq")
	var cam: RTSCamera = m.get_node("Camera")
	var hq_pos: Vector3 = m.get_node("Map").start_position(0)
	assert_true(Vector2(cam.global_position.x - hq_pos.x, cam.global_position.z - hq_pos.z).length() < 1.0,
			"camera on player HQ")
	Match.player_faction = &"azure"
	while Game.map.is_rebaking():  # don't free the map under a pending rebake
		await Game.map.nav_ready
	m.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
	Game.reset()
