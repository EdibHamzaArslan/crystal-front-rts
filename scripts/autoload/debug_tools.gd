extends Node
## Dev helpers, driven by user args (after `--`):
##   --shot=<path>  waits 3 s of real time, saves a screenshot PNG and quits.
##   --bench        loads the match, fights 75 vs 75 units, prints BENCH avg_fps=.. min_fps=.. units=.. and quits.
##                  Add --shot=<path> to save a mid-battle screenshot instead of the plain 3 s one.
## In a match, F9 (action `report`) saves a playtest report: reports/report_NNN.png + .txt with the game state.

const BENCH_PER_SIDE := 75
const BENCH_WARMUP := 3.0
const BENCH_DURATION := 20.0
const BENCH_TYPES: Array[StringName] = [&"tank", &"soldier", &"rocket_soldier"]
## Inside the project when run from source, so Claude can read them; user:// in an exported build (res:// is read-only).
var report_dir := "res://reports" if OS.has_feature("editor") else "user://reports"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # F9 also works in the pause menu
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

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"report") and not Game.sides.is_empty():
		save_report()

## Saves report_NNN.png and report_NNN.txt in report_dir and returns NNN.
func save_report() -> int:
	DirAccess.make_dir_recursive_absolute(report_dir)
	if not FileAccess.file_exists(report_dir.path_join(".gdignore")):  # keep the PNGs out of the Godot import
		FileAccess.open(report_dir.path_join(".gdignore"), FileAccess.WRITE)
	var n := next_report_number(report_dir)
	var base := report_dir.path_join("report_%03d" % n)
	var m := get_tree().current_scene as Match
	var sel: Array[Entity] = m.player_input.get_selection() if m else ([] as Array[Entity])
	var mouse: Variant = m.camera.ground_point(get_viewport().get_mouse_position()) if m else null
	FileAccess.open(base + ".txt", FileAccess.WRITE).store_string(report_text(n, sel, mouse))
	await _save_shot(base + ".png")
	Game.message.emit("Report %d saved" % n, 0)
	return n

static func next_report_number(dir: String) -> int:
	var top := 0
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("report_") and f.ends_with(".txt"):
			top = maxi(top, f.trim_prefix("report_").to_int())
	return top + 1

## Plain-text snapshot of the match: both sides, every building and unit, the selection and what is under the mouse.
## Entities get short numbers (#1, #2, ...) so targets can point at each other.
func report_text(n: int, selection: Array[Entity], mouse: Variant) -> String:
	var ids := {}
	for side in Game.sides.size():
		for e in Game.entities_of(side):
			ids[e] = ids.size() + 1
	var lines: PackedStringArray = [
		"Crystal Front report %d, saved %s" % [n, Time.get_datetime_string_from_system(false, true)],
		"Match time %s, paused %s, player faction %s" % [_clock(Game.match_time), get_tree().paused, Game.sides[0].faction.id],
	]
	if mouse != null:
		var near: Entity = null
		var best := INF
		for e: Entity in ids:
			var d := _flat(e.global_position, mouse)
			if d <= e.radius + 2.0 and d < best:
				near = e
				best = d
		lines.append("Mouse on ground at %s, under it: %s" % [_xz(mouse), "#%d" % ids[near] if near else "nothing"])
	lines.append("Selected: %s" % (", ".join(selection.map(func(e): return "#%d" % ids[e])) if not selection.is_empty() else "nothing"))
	for side in Game.sides.size():
		var s := Game.sides[side]
		lines.append("")
		lines.append("== Side %d (%s, %s) ==" % [side, "player" if side == 0 else "AI", s.faction.id])
		lines.append("Money %d, power %d/%d, build slot: %s, units built %d lost %d" % [s.money, s.power_used, s.power_produced, _queue(s.build_slot), s.units_built, s.units_lost])
		var ai := get_tree().current_scene.get_node_or_null("AI") if side == 1 and get_tree().current_scene is Match else null
		if ai:
			lines.append("AI: waves launched %d" % ai.wave)
		for e in Game.entities_of(side):
			lines.append(_entity_line(e, ids, selection.has(e)))
	return "\n".join(lines) + "\n"

func _entity_line(e: Entity, ids: Dictionary, selected: bool) -> String:
	var t := "#%d%s %s at %s hp %d/%d" % [ids[e], "*" if selected else "", e.def.id, _xz(e.global_position), ceili(e.hp), ceili(e.max_hp)]
	if e is Building:
		if e.queue:
			t += ", queue: %s, rally %s" % [_queue(e.queue), _xz(e.rally_point)]
	elif e is Harvester:
		t += ", %s, load %d%s" % [Harvester.HState.keys()[e.hstate], e.load, ", paused" if e.paused else ""]
	if e is Unit:
		t += ", order %s" % Unit.Order.keys()[e.order]
		if is_instance_valid(e.target):
			t += " -> #%d %s %.1f m away" % [ids.get(e.target, 0), e.target.def.id, _flat(e.global_position, e.target.global_position)]
		if e.order == Unit.Order.MOVE:
			t += " to %s" % _xz(e.agent.target_position)
	return t

static func _queue(q: ProductionQueue) -> String:
	if q.size() == 0:
		return "empty"
	return "%s %d%%%s" % [q.front_def().id, roundi(q.front_progress() * 100), " (+%d more)" % (q.size() - 1) if q.size() > 1 else ""]

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))

static func _xz(p: Vector3) -> String:
	return "(%.1f, %.1f)" % [p.x, p.z]

static func _clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]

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
