extends Node
## Audio entry point: master volume plus pooled one-shot sounds (3D positional and UI).

const DEFAULT_VOLUME := 0.8
const MAX_VOICES := 16  # positional voices; when all are busy the oldest is reused
const UI_VOICES := 4
const DIR := "res://assets/sfx/"
const WEAPON_SOUND := {&"bullets": &"rifle", &"rocket": &"rocket", &"cannon": &"cannon"}

var volume := DEFAULT_VOLUME  # last value set; menus read it so they never drift from the bus

var _streams := {}  # StringName -> AudioStream (null = known missing, warned once)
var _voices: Array[AudioStreamPlayer3D] = []
var _ui_voices: Array[AudioStreamPlayer] = []
var _next_voice := 0  # round-robin cursor: the oldest-started voice when all are busy
var _next_ui := 0

func _ready() -> void:
	set_master_volume(DEFAULT_VOLUME)

## `v` is 0..1 (linear). 0 mutes the Master bus.
func set_master_volume(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	volume = v
	AudioServer.set_bus_volume_db(0, linear_to_db(v))
	AudioServer.set_bus_mute(0, v <= 0.0)

## Sound name for a weapon id (&"" for none or unknown).
func weapon_sound(weapon: StringName) -> StringName:
	return WEAPON_SOUND.get(weapon, &"")

## Plays `sound_name` at a world position. Unknown names only warn.
func play_at(sound_name: StringName, pos: Vector3) -> void:
	var stream := _stream(sound_name)
	if stream == null:
		return
	var p := _take_voice()
	p.stream = stream
	p.position = pos
	p.pitch_scale = randf_range(0.93, 1.07)
	p.play()

## Plays `sound_name` non-positionally (menus, ready chimes, alerts).
func ui(sound_name: StringName) -> void:
	var stream := _stream(sound_name)
	if stream == null:
		return
	if _ui_voices.is_empty():
		for i in UI_VOICES:
			var q := AudioStreamPlayer.new()
			q.process_mode = Node.PROCESS_MODE_ALWAYS  # pause menu clicks
			add_child(q)
			_ui_voices.append(q)
	var p := _ui_voices[_next_ui]
	_next_ui = (_next_ui + 1) % UI_VOICES
	p.stream = stream
	p.play()

func voice_count() -> int:
	return _voices.size()

func _take_voice() -> AudioStreamPlayer3D:
	for p in _voices:
		if not p.playing:
			return p
	if _voices.size() < MAX_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 80.0
		p.unit_size = 12.0
		add_child(p)
		_voices.append(p)
		return p
	var oldest := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % MAX_VOICES
	return oldest

func _stream(sound_name: StringName) -> AudioStream:
	if not _streams.has(sound_name):
		var path := DIR + String(sound_name) + ".wav"
		if ResourceLoader.exists(path):
			_streams[sound_name] = load(path)
		else:
			push_warning("Sfx: unknown sound '%s'" % sound_name)
			_streams[sound_name] = null
	return _streams[sound_name]
