extends Node
## Dev helper. With the user arg --shot=<path>, waits 3 s of real time, saves a screenshot PNG and quits.

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shoot(a.trim_prefix("--shot="))

func _shoot(path: String) -> void:
	await get_tree().create_timer(3.0, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("screenshot %s -> %s" % [path, error_string(err)])
	get_tree().quit()
