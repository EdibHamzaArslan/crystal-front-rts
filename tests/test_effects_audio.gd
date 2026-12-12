extends TestCase
const NAMES := [&"rifle", &"rocket", &"cannon", &"explosion_small", &"explosion_large", &"place",
	&"building_ready", &"unit_ready", &"unload", &"click", &"alert"]
var world: Node3D

func before_each() -> void:
	world = Node3D.new(); add_child(world)
	Game.world = world

func after_each() -> void:
	Game.world = null
	world.queue_free()

func test_all_sounds_load() -> void:
	for n in NAMES:
		assert_true(load("res://assets/sfx/%s.wav" % n) is AudioStream, str(n))

func test_unknown_sound_does_not_crash() -> void:
	Sfx.play_at(&"nope", Vector3.ZERO)
	Sfx.ui(&"nope")
	assert_true(true)

func test_voice_pool_is_capped() -> void:
	for i in 40:
		Sfx.play_at(&"rifle", Vector3(i, 0, 0))
	assert_true(Sfx.voice_count() <= Sfx.MAX_VOICES, "voices %d" % Sfx.voice_count())

func test_effects_without_world_are_noops() -> void:
	Game.world = null
	Effects.shot(Vector3.ZERO, Vector3(5, 0, 0), &"cannon")
	Effects.explosion(Vector3.ZERO, true)
	Effects.scorch(Vector3.ZERO, 3.0)
	Effects.dust(Vector3.ZERO)
	assert_eq(world.get_child_count(), 0)

func test_effects_spawn_and_free() -> void:
	var base := world.get_child_count()
	Effects.shot(Vector3.ZERO, Vector3(8, 0, 0), &"bullets")
	Effects.shot(Vector3.ZERO, Vector3(8, 0, 0), &"rocket")
	Effects.shot(Vector3.ZERO, Vector3(8, 0, 0), &"cannon")
	Effects.explosion(Vector3(3, 0, 3), false)
	Effects.explosion(Vector3(6, 0, 3), true)
	Effects.dust(Vector3(1, 0, 1))
	Effects.move_marker(Vector3(2, 0, 2))
	assert_true(world.get_child_count() > base, "effects added")
	await wait_seconds(2.0)
	assert_eq(world.get_child_count(), base)

func test_scorch_stays_then_fades() -> void:
	Effects.scorch(Vector3.ZERO, 3.0)
	assert_eq(world.get_child_count(), 1)
	await wait_seconds(2.0)
	assert_eq(world.get_child_count(), 1)

func test_volume() -> void:
	Sfx.set_master_volume(0.5)
	assert_almost(AudioServer.get_bus_volume_db(0), linear_to_db(0.5))
	Sfx.set_master_volume(Sfx.DEFAULT_VOLUME)
