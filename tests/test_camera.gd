extends TestCase
func test_clamp_focus() -> void:
	var b := Rect2(-80, -80, 160, 160)
	assert_eq(RTSCamera.clamp_focus(Vector2(500, 0), b), Vector2(80, 0))
	assert_eq(RTSCamera.clamp_focus(Vector2(-10, -300), b), Vector2(-10, -80))

func test_ground_point_center_hits_focus() -> void:
	var cam: RTSCamera = load("res://scenes/camera/rts_camera.tscn").instantiate(); add_child(cam)
	cam.focus_on(Vector3(10, 0, 20)); await get_tree().process_frame
	var vp := get_viewport().get_visible_rect().size
	assert_true(cam.ground_point(vp / 2).distance_to(Vector3(10, 0, 20)) < 1.0)
	var corners := cam.view_ground_corners()
	assert_eq(corners.size(), 4)
	assert_true(corners[0].z < corners[3].z, "top edge is farther (smaller z) than bottom")
	cam.queue_free()

func test_focus_is_clamped() -> void:
	var cam: RTSCamera = load("res://scenes/camera/rts_camera.tscn").instantiate(); add_child(cam)
	cam.focus_on(Vector3(500, 0, 0)); await get_tree().process_frame
	assert_almost(cam.global_position.x, 80.0)
	cam.queue_free()
