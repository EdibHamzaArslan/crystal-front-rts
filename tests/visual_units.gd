extends Node3D
## Visual check: both factions' unit models next to each other on map01.

func _ready() -> void:
	Game.setup_sides(&"azure")
	Game.map = $VisualMap/Map01
	Game.world = self
	var ids := [&"soldier", &"rocket_soldier", &"tank", &"harvester"]
	for side in 2:
		for i in ids.size():
			for k in (1 if ids[i] in [&"tank", &"harvester"] else 3):
				var u := Game.spawn_unit(ids[i], side, Vector3(-52 + i * 5 + k * 1.2, 0, 40 + side * 7))
				u.set_physics_process(false)
				if u is Harvester and side == 0:  # Azure loaded (ore cubes shown), Crimson empty
					u.load = Harvester.LOAD
					u._update_cargo()
	$VisualMap/RTSCamera.distance = 25.0
	$VisualMap/RTSCamera.focus_on(Vector3(-46, 0, 42))
