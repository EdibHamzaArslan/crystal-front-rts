extends Node
## Audio entry point. For now only the master volume; sound playback is added later.

const DEFAULT_VOLUME := 0.8

var volume := DEFAULT_VOLUME  # last value set; menus read it so they never drift from the bus

func _ready() -> void:
	set_master_volume(DEFAULT_VOLUME)

## `v` is 0..1 (linear). 0 mutes the Master bus.
func set_master_volume(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	volume = v
	AudioServer.set_bus_volume_db(0, linear_to_db(v))
	AudioServer.set_bus_mute(0, v <= 0.0)
