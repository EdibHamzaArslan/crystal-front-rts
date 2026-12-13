extends TestCase
var arena: Node3D

func before_each() -> void:
	arena = load("res://tests/arena.tscn").instantiate(); add_child(arena)
	Game.map = arena; Game.world = arena
	Game.setup_sides(&"azure")
	arena.bake(); await arena.nav_ready

func after_each() -> void:
	arena.queue_free(); await get_tree().physics_frame; await get_tree().physics_frame
	Game.reset()

func test_report_text_lists_sides_entities_selection_and_mouse() -> void:
	Game.spawn_building(&"hq", 0, Vector3(-10, 0, 0))
	var tank := Game.spawn_unit(&"tank", 0, Vector3(5, 0, 0))
	var foe := Game.spawn_unit(&"soldier", 1, Vector3(9, 0, 0))
	tank.order_attack(foe)
	for u in [tank, foe]:
		u.set_physics_process(false)  # no firing: a cannon sound still playing at exit leaks
	var sel: Array[Entity] = [tank]
	var t := DebugTools.report_text(4, sel, Vector3(9.5, 0, 0))
	assert_true(t.begins_with("Crystal Front report 4"), t)
	assert_true("== Side 0 (player, azure) ==" in t, t)
	assert_true("== Side 1 (AI, crimson) ==" in t, t)
	assert_true("#1 hq at (-10.0, 0.0)" in t, t)
	assert_true("#2* tank at (5.0, 0.0)" in t, t)
	assert_true("order ATTACK -> #3 soldier 4.0 m away" in t, t)
	assert_true("Selected: #2" in t, t)
	assert_true("under it: #3" in t, t)

func test_next_report_number_counts_up_from_existing_files() -> void:
	var dir := "user://test_reports"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	assert_eq(DebugTools.next_report_number(dir), 1)
	FileAccess.open(dir.path_join("report_007.txt"), FileAccess.WRITE)
	FileAccess.open(dir.path_join("report_002.png"), FileAccess.WRITE)
	assert_eq(DebugTools.next_report_number(dir), 8)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
