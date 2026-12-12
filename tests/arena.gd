extends Node3D
## 60×60 m flat test ground with the same navigation API as GameMap.

signal nav_ready

const BOUNDS := Rect2(-30, -30, 60, 60)

@onready var nav: NavigationRegion3D = $NavRegion

var _rebake_pending := false
var _bakes := 0  # bakes started and not yet reported by nav_ready

func bake() -> void:
	_bakes += 1
	if nav.is_baking():
		await nav.bake_finished
	var since := NavigationServer3D.map_get_iteration_id(nav.get_navigation_map())
	nav.bake_navigation_mesh(true)
	await nav.bake_finished
	await GameMap.wait_nav_synced(nav, since)
	_bakes -= 1
	nav_ready.emit()

func request_rebake() -> void:
	if _rebake_pending:
		return
	_rebake_pending = true
	await get_tree().create_timer(0.3).timeout
	_rebake_pending = false
	bake()

## True while a requested rebake hasn't been reported by nav_ready yet.
func is_rebaking() -> bool:
	return _rebake_pending or _bakes > 0

## Adds an ore field under the arena (so ore_fields() and Game.map see it).
func add_ore(pos: Vector3, amount: int) -> OreField:
	var f: OreField = load("res://scenes/ore/ore_field.tscn").instantiate()
	f.amount = amount
	f.position = pos
	add_child(f)
	return f

func ore_fields() -> Array[OreField]:
	var out: Array[OreField] = []
	for f in get_tree().get_nodes_in_group("ore_fields"):
		if is_ancestor_of(f):
			out.append(f)
	return out

## Footprints that buildings may not overlap: the arena's ore fields.
func blocker_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for f in ore_fields():
		out.append(f.footprint())
	return out
