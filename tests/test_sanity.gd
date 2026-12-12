extends TestCase
func test_math() -> void:
	assert_eq(1 + 1, 2)
func test_await_works() -> void:
	await wait_seconds(0.1)
	assert_true(true)
func test_wait_seconds_counts_game_time() -> void:
	Engine.time_scale = 4.0
	var start := Engine.get_physics_frames()
	await wait_seconds(1.0)
	var frames := Engine.get_physics_frames() - start
	Engine.time_scale = 1.0
	assert_true(frames >= 14 and frames <= 17, "1 s of game time at 4x ≈ 15 physics frames, got %d" % frames)
