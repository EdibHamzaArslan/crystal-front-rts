class_name RTSCamera
extends Node3D
## Fixed-angle RTS camera. This node sits on the ground at the focus point; the Camera3D child looks at it.

const PITCH_DEG := 55.0
const MIN_DIST := 25.0
const MAX_DIST := 70.0
const EDGE_PX := 12.0
const ZOOM_STEP := 4.0

@export var bounds := Rect2(-80, -80, 160, 160)
var input_enabled := true
var distance := 55.0:
	set(v):
		distance = clampf(v, MIN_DIST, MAX_DIST)
		_apply_distance()

@onready var camera: Camera3D = $Camera3D
var _dragging := false

func _ready() -> void:
	camera.current = true
	_apply_distance()

static func clamp_focus(p: Vector2, b: Rect2) -> Vector2:
	return Vector2(clampf(p.x, b.position.x, b.end.x), clampf(p.y, b.position.y, b.end.y))

func focus_on(world: Vector3) -> void:
	var p := clamp_focus(Vector2(world.x, world.z), bounds)
	global_position = Vector3(p.x, 0, p.y)

## Where a screen point's ray hits the ground plane (y = 0).
func ground_point(screen: Vector2) -> Vector3:
	var o := camera.project_ray_origin(screen)
	var n := camera.project_ray_normal(screen)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(o, n)
	return hit if hit != null else global_position

## Ground points under the viewport corners: top-left, top-right, bottom-right, bottom-left.
func view_ground_corners() -> PackedVector3Array:
	var s := get_viewport().get_visible_rect().size
	return PackedVector3Array([ground_point(Vector2.ZERO), ground_point(Vector2(s.x, 0)),
			ground_point(s), ground_point(Vector2(0, s.y))])

func _apply_distance() -> void:
	if camera == null:
		return
	var a := deg_to_rad(PITCH_DEG)
	camera.position = Vector3(0, sin(a), cos(a)) * distance
	camera.rotation = Vector3(-a, 0, 0)

func _process(delta: float) -> void:
	if input_enabled:
		var dir := Input.get_vector(&"cam_left", &"cam_right", &"cam_up", &"cam_down")
		if dir == Vector2.ZERO and DisplayServer.window_is_focused() and not _dragging:
			dir = _edge_dir()
		if dir != Vector2.ZERO:
			global_position += Vector3(dir.x, 0, dir.y) * distance * 0.9 * delta
	focus_on(global_position)

func _edge_dir() -> Vector2:
	var vp := get_viewport()
	var s := vp.get_visible_rect().size
	var m := vp.get_mouse_position()
	if m.x < 0 or m.y < 0 or m.x > s.x or m.y > s.y:
		return Vector2.ZERO
	var d := Vector2.ZERO
	if m.x <= EDGE_PX: d.x = -1
	elif m.x >= s.x - EDGE_PX: d.x = 1
	if m.y <= EDGE_PX: d.y = -1
	elif m.y >= s.y - EDGE_PX: d.y = 1
	return d

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: _zoom(-ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: _zoom(ZOOM_STEP)
			MOUSE_BUTTON_MIDDLE:
				_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		var before := ground_point(event.position - event.relative)
		var after := ground_point(event.position)
		global_position += before - after
		focus_on(global_position)

func _zoom(step: float) -> void:
	distance += step
