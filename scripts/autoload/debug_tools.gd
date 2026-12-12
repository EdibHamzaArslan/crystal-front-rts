extends Node
## Dev helpers, driven by user args (after `--`):
##   --shot=<path>  waits 3 s of real time, saves a screenshot PNG and quits.
##   --bench        loads the match, fights 75 vs 75 units, prints BENCH avg_fps=.. min_fps=.. units=.. and quits.
##                  Add --shot=<path> to save a mid-battle screenshot instead of the plain 3 s one.

const BENCH_PER_SIDE := 75
const BENCH_WARMUP := 3.0
const BENCH_DURATION := 20.0
const BENCH_TYPES: Array[StringName] = [&"tank", &"soldier", &"rocket_soldier"]

func _ready() -> void:
	var shot := ""
	var bench := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
		elif a == "--bench":
			bench = true
	if bench:
		_bench(shot)
	elif shot != "":
		await get_tree().create_timer(3.0, true, false, true).timeout
		await _save_shot(shot)
		get_tree().quit()

func _save_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("screenshot %s -> %s" % [path, error_string(err)])

func _bench(shot: String) -> void:
	var win := get_window()
	win.mode = Window.MODE_WINDOWED
	win.size = Vector2i(1920, 1080)
	var vsync := "off" if "--vsync" not in OS.get_cmdline_user_args() else "on"
	if vsync == "off":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().process_frame  # autoload _ready cannot change scenes yet
	get_tree().change_scene_to_file("res://scenes/match.tscn")
	while get_tree().current_scene == null or not get_tree().current_scene is Match:
		await get_tree().process_frame
	var m: Match = get_tree().current_scene
	var ai := m.get_node_or_null("AI")  # the computer opponent would add its own orders
	if ai:
		ai.queue_free()
	await m.ready_to_play
	var groups: Array = [[], []]
	for s in 2:
		for i in BENCH_PER_SIDE:
			var pos := Vector3((-18.0 if s == 0 else 18.0) + (i % 10 - 4.5) * 2.6, 0.0, (i / 10 - 3.5) * 2.6)
			groups[s].append(Game.spawn_unit(BENCH_TYPES[i % 3], s, pos))
	m.camera.focus_on(Vector3.ZERO)  # watch the fight, so its units are drawn
	await get_tree().physics_frame
	for s in 2:
		for i in groups[s].size():
			var foe: Unit = groups[1 - s][(i * 7) % groups[1 - s].size()]
			groups[s][i].order_attack(foe)
	await get_tree().create_timer(BENCH_WARMUP, true, false, true).timeout
	if shot != "":
		await _save_shot(shot)
	var frames := 0
	var min_fps := INF
	var t0 := Time.get_ticks_usec()
	var last := t0
	while float(Time.get_ticks_usec() - t0) / 1e6 < BENCH_DURATION:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames += 1
		min_fps = minf(min_fps, 1e6 / float(maxi(now - last, 1)))
		last = now
	var secs := float(Time.get_ticks_usec() - t0) / 1e6
	var alive := Game.units_of(0).size() + Game.units_of(1).size()
	print("bench: vsync=%s alive_at_end=%d gpu=%s" % [vsync, alive, RenderingServer.get_video_adapter_name()])
	print("BENCH avg_fps=%d min_fps=%d units=%d" % [roundi(frames / secs), roundi(min_fps), BENCH_PER_SIDE * 2])
	get_tree().quit()
