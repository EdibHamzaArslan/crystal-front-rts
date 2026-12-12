class_name Match
extends Node
## A match on map01: sets up both sides, bakes the navmesh, spawns the HQs and hands control over.

signal ready_to_play

static var player_faction: StringName = &"azure"  # set by the main menu

@onready var map: GameMap = $Map
@onready var world: Node3D = $World
@onready var camera: RTSCamera = $Camera
@onready var player_input: PlayerInput = $PlayerInput
@onready var hud: Hud = $HUD

func _ready() -> void:
	Game.reset()
	Game.setup_sides(player_faction)
	Game.map = map
	Game.world = world
	player_input.camera = camera
	hud.setup(map, camera, player_input)
	await map.bake()
	for s in 2:
		Game.spawn_building(&"hq", s, map.start_position(s))
	camera.focus_on(map.start_position(0))
	ready_to_play.emit()
