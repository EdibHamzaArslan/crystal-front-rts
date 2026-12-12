extends Node3D
## Visual check: both factions' building models side by side on map01.

func _ready() -> void:
	Game.setup_sides(&"azure")
	Game.map = $VisualMap/Map01
	Game.world = self
	var ids := [&"hq", &"power_plant", &"barracks", &"refinery", &"war_factory"]
	var x := -66.0
	for i in ids.size():
		var fp: Vector2 = Defs.building(ids[i]).footprint
		x += fp.x / 2.0
		for side in 2:
			Game.spawn_building(ids[i], side, Vector3(x, 0, 36 + side * 12))
		x += fp.x / 2.0 + 3.0
	$VisualMap/RTSCamera.distance = 45.0
	$VisualMap/RTSCamera.focus_on(Vector3(-42, 0, 42))
	if "--shot" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1])
		get_tree().quit()
