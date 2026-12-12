class_name Minimap
extends Control
## The sidebar minimap: terrain, ore, unit and building dots (only what side 0 can see), and the
## camera's view as a white quad. Left click or drag moves the camera there.

const GRASS := Color(0.30, 0.50, 0.24)
const KIND_COLORS := {
	Obstacle.Kind.TREES: Color(0.17, 0.33, 0.16),
	Obstacle.Kind.ROCKS: Color(0.50, 0.50, 0.48),
	Obstacle.Kind.POND: Color(0.24, 0.50, 0.72),
	Obstacle.Kind.RIDGE: Color(0.49, 0.48, 0.32),
}
const ORE := Color(0.95, 0.80, 0.25)
const SIDE := 0

var map: Node  # GameMap (needs BOUNDS)
var camera: RTSCamera
var _terrain: Array = []  # [Rect2 world footprint, Color], filled on first draw
var _ground: Array = []  # [PackedVector3Array world corners, Color]: roads and base pads
var _dragging := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

func _bounds() -> Rect2:
	return map.BOUNDS

func _to_mini(p: Vector3) -> Vector2:
	return HudRules.world_to_minimap(p, _bounds(), size)

func _rect_to_mini(r: Rect2) -> Rect2:
	var a := _to_mini(Vector3(r.position.x, 0, r.position.y))
	var b := _to_mini(Vector3(r.end.x, 0, r.end.y))
	return Rect2(a, b - a)

func _collect_terrain() -> void:
	_terrain.clear()
	_ground.clear()
	var decor := map.get_node_or_null(^"Decor")
	if decor:
		for m in decor.get_children():  # flat PlaneMesh decals: roads and base pads
			if m is MeshInstance3D and m.mesh is PlaneMesh:
				var h: Vector2 = m.mesh.size * 0.5
				var t: Transform3D = m.global_transform
				var corners := PackedVector3Array()
				for c in [Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, -h.y), Vector3(h.x, 0, h.y), Vector3(-h.x, 0, h.y)]:
					corners.append(t * c)
				var mat := m.mesh.material as StandardMaterial3D
				_ground.append([corners, mat.albedo_color if mat else Color(0.55, 0.43, 0.27)])
	for o in get_tree().get_nodes_in_group(&"navmesh_source"):
		if o is Obstacle and map.is_ancestor_of(o):
			_terrain.append([o.footprint(), KIND_COLORS.get(o.kind, Color.DIM_GRAY)])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), GRASS)
	if not is_instance_valid(map) or Game.sides.is_empty():
		return
	if _terrain.is_empty():
		_collect_terrain()
	for g in _ground:
		var pts := PackedVector2Array()
		for p in g[0]:
			pts.append(_to_mini(p))
		draw_colored_polygon(pts, g[1])
	for t in _terrain:
		draw_rect(_rect_to_mini(t[0]), t[1])
	if map.has_method(&"ore_fields"):
		for f in map.ore_fields():
			var c := ORE
			c.a = 0.25 + 0.75 * clampf(float(f.amount) / maxf(f.initial, 1.0), 0.0, 1.0)
			draw_rect(_rect_to_mini(f.footprint()), c)
	for s in Game.sides.size():
		var col := Game.sides[s].faction.color
		for b in Game.buildings_of(s):
			if Game.is_visible_to(SIDE, b):
				var r := _rect_to_mini(b.footprint())
				draw_rect(r, col)
				draw_rect(r, Color(0, 0, 0, 0.6), false, 1.0)
		for u in Game.units_of(s):
			if Game.is_visible_to(SIDE, u):
				draw_rect(Rect2(_to_mini(u.global_position) - Vector2(1.5, 1.5), Vector2(3, 3)),
						col.lightened(0.25))
	if is_instance_valid(camera):
		var pts := PackedVector2Array()
		for p in camera.view_ground_corners():
			pts.append(_to_mini(p))
		if pts.size() == 4:
			pts.append(pts[0])
			draw_polyline(pts, Color.WHITE, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.38, 0.44), false, 1.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_focus_at(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_dragging = false
		else:
			_focus_at(event.position)
		accept_event()

func _focus_at(local: Vector2) -> void:
	if is_instance_valid(camera) and is_instance_valid(map):
		var clamped := local.clamp(Vector2.ZERO, size)
		camera.focus_on(HudRules.minimap_to_world(clamped, _bounds(), size))
