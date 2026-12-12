class_name GameMap
extends Node3D
## The battlefield: ground, obstacles, ore fields and the navigation mesh.

signal nav_ready

@export var bounds := Rect2(-80, -80, 160, 160)  # playable area (XZ)

@onready var nav: NavigationRegion3D = $NavRegion

var _rebake_pending := false
var _bakes := 0  # bakes started and not yet reported by nav_ready

## Bakes the navmesh on a thread. Emits nav_ready once the navigation map has synced.
func bake() -> void:
	_bakes += 1
	if nav.is_baking():
		await nav.bake_finished
	var since := NavigationServer3D.map_get_iteration_id(nav.get_navigation_map())
	nav.bake_navigation_mesh(true)
	await nav.bake_finished
	await wait_nav_synced(nav, since)
	_bakes -= 1
	nav_ready.emit()

## Waits until the navigation map has synced past iteration `since` (read before the bake, so a
## rebake isn't reported ready while the old mesh is still in use) and contains the region's polygons.
## Observed in Godot 4.8 (cause unconfirmed): sometimes the map never picks up a freshly baked mesh,
## so the mesh is handed to the server again if it stays missing.
static func wait_nav_synced(region: NavigationRegion3D, since: int) -> void:
	var rid := region.get_navigation_map()
	var tree := region.get_tree()
	var frames := 0
	await tree.physics_frame
	while NavigationServer3D.map_get_iteration_id(rid) <= since \
			or not NavigationServer3D.map_get_closest_point_owner(rid, region.global_position).is_valid():
		await tree.physics_frame
		frames += 1
		if frames % 30 == 0:
			print_verbose("nav mesh missing from map after %d frames; re-sending it" % frames)
			NavigationServer3D.region_set_navigation_mesh(region.get_rid(), region.navigation_mesh)

## Asks for a rebake; calls within 0.3 s are merged into one bake.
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
