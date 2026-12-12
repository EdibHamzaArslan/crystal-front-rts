class_name GameMap
extends Node3D
## The battlefield: ground, obstacles, ore fields and the navigation mesh.

signal nav_ready

const BOUNDS := Rect2(-80, -80, 160, 160)

@onready var nav: NavigationRegion3D = $NavRegion

var _rebake_pending := false

## Bakes the navmesh on a thread. Emits nav_ready once the navigation map has synced.
func bake() -> void:
	if nav.is_baking():
		await nav.bake_finished
	nav.bake_navigation_mesh(true)
	await nav.bake_finished
	# The navigation map syncs asynchronously; wait until it has picked up the new mesh.
	var rid := nav.get_navigation_map()
	while await NavigationServer3D.map_changed != rid:
		pass
	nav_ready.emit()

## Asks for a rebake; calls within 0.3 s are merged into one bake.
func request_rebake() -> void:
	if _rebake_pending:
		return
	_rebake_pending = true
	await get_tree().create_timer(0.3).timeout
	_rebake_pending = false
	bake()

func start_position(side: int) -> Vector3:
	return Vector3(-55, 0, 55) if side == 0 else Vector3(55, 0, -55)

func ore_fields() -> Array[OreField]:
	var out: Array[OreField] = []
	for f in get_tree().get_nodes_in_group("ore_fields"):
		if is_ancestor_of(f):
			out.append(f)
	return out

## Footprints that buildings may not overlap: obstacles and ore fields.
func blocker_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for o in get_tree().get_nodes_in_group("navmesh_source"):
		if o is Obstacle and is_ancestor_of(o):
			out.append(o.footprint())
	for f in ore_fields():
		out.append(f.footprint())
	return out
