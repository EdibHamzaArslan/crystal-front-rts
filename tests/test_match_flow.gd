extends TestCase

func _start() -> Node:
	var m = load("res://scenes/match.tscn").instantiate()
	add_child(m)
	await m.ready_to_play
	return m

func _finish(m: Node) -> void:
	get_tree().paused = false
	m.queue_free()
	await get_tree().process_frame

func test_victory_when_enemy_has_no_buildings() -> void:
	var m = await _start()
	var winner := [-1]
	Game.match_over.connect(func(w): winner[0] = w)
	Game.buildings_of(1)[0].take_damage(99999, Game.buildings_of(0)[0])
	await get_tree().process_frame
	assert_eq(winner[0], 0)
	assert_true(get_tree().paused)
	assert_eq(Game.sides[0].buildings_destroyed, 1)
	await _finish(m)

func test_defeat_when_player_has_no_buildings() -> void:
	var m = await _start()
	var winner := [-1]
	Game.match_over.connect(func(w): winner[0] = w)
	Game.buildings_of(0)[0].take_damage(99999, Game.buildings_of(1)[0])
	await get_tree().process_frame
	assert_eq(winner[0], 1)
	assert_true(get_tree().paused)
	await _finish(m)

func test_match_over_emitted_once() -> void:
	var m = await _start()
	var count := [0]
	Game.match_over.connect(func(_w): count[0] += 1)
	Game.spawn_building(&"power_plant", 1, Vector3(40, 0, -40))
	for b in Game.buildings_of(1):
		b.take_damage(99999, Game.buildings_of(0)[0])
	await get_tree().process_frame
	assert_eq(count[0], 1)
	await _finish(m)

func test_units_lost_counter() -> void:
	var m = await _start()
	var u := Game.spawn_unit(&"soldier", 0, Vector3(-50, 0, 50))
	u.take_damage(99999, Game.buildings_of(1)[0])
	await get_tree().process_frame
	assert_eq(Game.sides[0].units_lost, 1)
	assert_eq(Game.sides[1].units_lost, 0)
	await _finish(m)

func test_end_screen_shows_stats() -> void:
	var m = await _start()
	Game.sides[0].units_built = 3
	Game.sides[0].units_lost = 2
	Game.buildings_of(1)[0].take_damage(99999, Game.buildings_of(0)[0])
	await get_tree().process_frame
	var es: Node = m.get_node("EndScreen")
	assert_true(es.visible)
	assert_eq(es.title_label.text, "VICTORY")
	assert_true(es.stats_label.text.contains("Units built: 3"))
	assert_true(es.stats_label.text.contains("Units lost: 2"))
	assert_true(es.stats_label.text.contains("Enemy buildings destroyed: 1"))
	await _finish(m)

func test_match_time_stops_while_paused() -> void:
	var m = await _start()
	await wait_seconds(0.3)
	get_tree().paused = true
	var t := Game.match_time
	await get_tree().create_timer(0.3, true).timeout
	assert_almost(Game.match_time, t, 0.001)
	assert_true(t > 0.1)
	await _finish(m)

func test_pause_menu_toggles_and_unpauses() -> void:
	var m = await _start()
	var pm: Node = m.get_node("PauseMenu")
	assert_true(not pm.visible)
	pm.toggle()
	assert_true(pm.visible)
	assert_true(get_tree().paused)
	pm.toggle()
	assert_true(not pm.visible)
	assert_true(not get_tree().paused)
	await _finish(m)

func test_volume_slider_sets_master_bus() -> void:
	var m = await _start()
	var pm: Node = m.get_node("PauseMenu")
	assert_almost(pm.volume_slider.value, 0.8, 0.001)
	pm.volume_slider.value = 0.5
	assert_almost(AudioServer.get_bus_volume_db(0), linear_to_db(0.5), 0.01)
	pm.volume_slider.value = 0.8
	await _finish(m)

func test_restart_leaves_no_stale_entities() -> void:
	var m = await _start()
	Game.spawn_unit(&"tank", 0, Vector3(-50, 0, 50))
	m.queue_free()
	await get_tree().process_frame
	var m2 = await _start()
	assert_eq(Game.units_of(0).size(), 0)
	assert_eq(Game.buildings_of(0).size(), 1)
	await _finish(m2)

func test_new_pause_menu_shows_current_volume() -> void:
	var m = await _start()
	m.get_node("PauseMenu").volume_slider.value = 0.3
	m.queue_free()
	await get_tree().process_frame
	var m2 = await _start()
	assert_almost(m2.get_node("PauseMenu").volume_slider.value, 0.3, 0.001)
	assert_almost(AudioServer.get_bus_volume_db(0), linear_to_db(0.3), 0.01)
	Sfx.set_master_volume(Sfx.DEFAULT_VOLUME)
	await _finish(m2)
