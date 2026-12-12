class_name Match
extends Node
## A match on map01: sets up both sides, bakes the navmesh, spawns the HQs and hands control over.

signal ready_to_play

const PAUSE_MENU := preload("res://scenes/menus/pause_menu.tscn")
const END_SCREEN := preload("res://scenes/menus/end_screen.tscn")

static var player_faction: StringName = &"azure"  # set by the main menu

@onready var map: GameMap = $Map
@onready var world: Node3D = $World
@onready var camera: RTSCamera = $Camera
@onready var player_input: PlayerInput = $PlayerInput
@onready var hud: Hud = $HUD

var _over := false
var _pause_menu: PauseMenu
var _end_screen: EndScreen

func _ready() -> void:
	Game.reset()
	Game.setup_sides(player_faction)
	_pause_menu = PAUSE_MENU.instantiate()
	_pause_menu.name = "PauseMenu"
	_pause_menu.player_input = player_input
	add_child(_pause_menu)
	_end_screen = END_SCREEN.instantiate()
	_end_screen.name = "EndScreen"
	add_child(_end_screen)
	Game.entity_died.connect(_on_entity_died)
	Game.map = map
	Game.world = world
	player_input.camera = camera
	hud.setup(map, camera, player_input)
	await map.bake()
	for s in 2:
		Game.spawn_building(&"hq", s, map.start_position(s))
	camera.focus_on(map.start_position(0))
	ready_to_play.emit()

func _exit_tree() -> void:
	if Game.entity_died.is_connected(_on_entity_died):
		Game.entity_died.disconnect(_on_entity_died)

func _on_entity_died(e: Entity) -> void:
	if _over or Game.sides.size() < 2:
		return
	if e is Unit:
		Game.sides[e.side].units_lost += 1
	elif e is Building:
		var winner := -1
		if not Game.sides[0].has_any_building():
			winner = 1
		elif not Game.sides[1].has_any_building():
			winner = 0
		if winner >= 0:
			_end_match(winner)

func _end_match(winner: int) -> void:
	_over = true
	_pause_menu.blocked = true
	_pause_menu.visible = false
	Game.match_over.emit(winner)
	_end_screen.show_result(winner)
	get_tree().paused = true
