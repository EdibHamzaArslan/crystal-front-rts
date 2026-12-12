class_name PlayerInput
extends Node
## The player's (side 0) mouse and keyboard: selection, right-click orders, stop, and the
## building placement ghost.

signal selection_changed(sel: Array)

const SIDE := 0
const DRAG_PX := 6.0  # a left press that moves farther than this is a box drag
const PICK_MASK := (1 << 1) | (1 << 2) | (1 << 3)  # layers 2 units, 3 buildings, 4 ore
const GHOST_OK := Color(0.2, 1.0, 0.3, 0.45)
const GHOST_BAD := Color(1.0, 0.2, 0.2, 0.45)

var camera: RTSCamera
## Assign to replace the selection; read through get_selection(), which drops freed or dead entities.
var selection: Array[Entity] = []:
	set = _set_selection
var drag_rect := Rect2()  # screen-space drag box while dragging, else zero size (HUD overlay draws it)
var placing: StringName = &""
var ghost: Node3D

var _press_pos := Vector2.ZERO
var _pressing := false
var _dragging := false
var _ok_mat := _ghost_mat(GHOST_OK)
var _bad_mat := _ghost_mat(GHOST_BAD)
var _ghost_valid := false

func _ready() -> void:
	if camera == null:
		camera = get_node_or_null(^"../Camera") as RTSCamera

func get_selection() -> Array[Entity]:
	_prune()
	var out: Array[Entity] = []
	out.assign(selection)  # a copy, so callers can't change the selection behind our back
	return out

func _set_selection(v: Array[Entity]) -> void:
	for i in selection.size():
		var e: Variant = selection[i]
		if is_instance_valid(e):
			e.selected = false
			if e.died.is_connected(_on_selected_died):
				e.died.disconnect(_on_selected_died)
	var out: Array[Entity] = []
	for i in v.size():
		var e: Variant = v[i]
		if is_instance_valid(e) and e.is_alive() and not out.has(e):
			out.append(e)
			e.selected = true
			e.died.connect(_on_selected_died)
	selection = out
	selection_changed.emit(selection)

func _on_selected_died(_e: Entity) -> void:
	_prune()

func _prune() -> void:
	for i in selection.size():
		var e: Variant = selection[i]
		if not (is_instance_valid(e) and e.is_alive()):
			var kept: Array[Entity] = []
			for k in selection.size():
				var x: Variant = selection[k]
				if is_instance_valid(x) and x.is_alive():
					kept.append(x)
			selection = kept
			return

# --- placement ---

## Shows the ghost of the side's READY building `id`; does nothing if it isn't READY.
func begin_placement(id: StringName) -> void:
	var slot := Game.sides[SIDE].build_slot
	if not slot.is_ready() or slot.front_def().id != id:
		return
	cancel_placement()
	placing = id
	ghost = load(Defs.building(id).scene_path).instantiate()
	# The ghost must not carve the navmesh or catch picking rays: drop every collider.
	for n in ghost.find_children("*", "CollisionObject3D", true, false):
		n.remove_from_group(&"navmesh_source")
		n.get_parent().remove_child(n)
		n.free()
	for m in ghost.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)
	_ghost_valid = false
	_paint_ghost(true)
	_update_ghost()

func cancel_placement() -> void:
	placing = &""
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null

func _paint_ghost(valid: bool) -> void:
	if _ghost_valid == valid and ghost.has_meta(&"painted"):
		return
	_ghost_valid = valid
	ghost.set_meta(&"painted", true)
	for m in ghost.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _ok_mat if valid else _bad_mat

## Grid-snapped ground point under `screen` (default: the current mouse position).
func _ghost_pos(screen: Variant = null) -> Vector3:
	if camera == null:
		return Vector3.ZERO
	var p := camera.ground_point(screen if screen != null else camera.get_viewport().get_mouse_position())
	return Vector3(roundf(p.x), 0, roundf(p.z))

func _update_ghost(screen: Variant = null) -> void:
	if ghost == null:
		return
	var p := _ghost_pos(screen)
	ghost.global_position = p
	_paint_ghost(Orders.can_place(SIDE, placing, p))

func _process(_delta: float) -> void:
	if placing == &"":
		return
	var slot := Game.sides[SIDE].build_slot if Game.sides.size() > SIDE else null
	if slot == null or not slot.is_ready() or slot.front_def().id != placing:
		cancel_placement()  # cancelled or placed elsewhere (e.g. from the HUD)
		return
	_update_ghost()

static func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m

# --- input ---

func _unhandled_input(event: InputEvent) -> void:
	if camera == null or Game.sides.is_empty():
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_left_button(event)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if placing != &"":
				cancel_placement()
			else:
				_right_click(event.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pressing:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_end_drag()  # the release landed on a HUD control that stopped it
		elif _dragging or event.position.distance_to(_press_pos) > DRAG_PX:
			_dragging = true
			drag_rect = Rect2(_press_pos, event.position - _press_pos)
	elif event.is_action_pressed(&"stop"):
		for e in get_selection():
			if e is Unit:
				e.order_stop()
	elif event.is_action_pressed(&"pause"):
		if placing != &"":  # Esc cancels placement; otherwise PauseMenu (checked first, see its _unhandled_input) opens
			cancel_placement()
			get_viewport().set_input_as_handled()

func _left_button(event: InputEventMouseButton) -> void:
	if event.pressed:
		if placing != &"":
			_update_ghost(event.position)
			if Orders.place_building(SIDE, _ghost_pos(event.position)):
				Sfx.ui(&"place")
				cancel_placement()
			get_viewport().set_input_as_handled()
			return  # while placing, clicks don't select
		_pressing = true
		_dragging = false
		_press_pos = event.position
		return
	if not _pressing:
		return  # release of a press that placed a building
	var add: bool = event.shift_pressed
	var picked: Array = []
	if _dragging or event.position.distance_to(_press_pos) > DRAG_PX:
		var box := Rect2(_press_pos, event.position - _press_pos)
		picked = SelectionRules.box_select(box, _box_candidates(), SIDE)
	else:
		var hit := _pick(event.position)
		if hit is Entity and hit.side == SIDE:
			picked = [hit]
	_end_drag()
	var sel: Array[Entity] = []
	if add:
		sel.assign(get_selection())
	for e in picked:
		if not sel.has(e):
			sel.append(e)
	selection = sel

func _end_drag() -> void:
	_pressing = false
	_dragging = false
	drag_rect = Rect2()

func _box_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cam := camera.camera
	for e in Game.entities_of(SIDE):
		if e.is_alive() and not cam.is_position_behind(e.global_position):
			out.append({entity = e, screen = cam.unproject_position(e.global_position), side = e.side,
					is_unit = e is Unit})
	return out

## The Entity or OreField under the screen point, or null for ground.
func _pick(screen: Vector2) -> Object:
	var cam := camera.camera
	var from := cam.project_ray_origin(screen)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen) * 1000.0, PICK_MASK)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not is_instance_valid(hit.collider):
		return null
	var owner_node: Node = hit.collider.get_parent()
	if owner_node is Entity or owner_node is OreField:
		return owner_node
	return null

func _right_click(screen: Vector2) -> void:
	var sel := get_selection()
	var hit := _pick(screen)
	var ground := camera.ground_point(screen)
	var action := SelectionRules.right_click_action(sel, hit, SIDE)
	var units: Array[Unit] = []
	for e in sel:
		if e is Unit and e.side == SIDE:
			units.append(e)
	match action:
		&"rally":
			for e in sel:
				if e is Building and e.side == SIDE and e.queue != null:
					e.set_rally(ground)
		&"attack":
			var movers: Array[Unit] = []
			for u in units:
				if u is Harvester or u.def.attack_range <= 0.0:
					movers.append(u)  # unarmed units just drive there
				else:
					u.order_attack(hit)
			_move_group(movers, ground)
		&"harvest":
			var movers: Array[Unit] = []
			for u in units:
				if u is Harvester:
					u.order_harvest(hit)
				else:
					movers.append(u)
			_move_group(movers, ground)
		&"move":
			_move_group(units, ground)
			Effects.move_marker(ground)
			Sfx.ui(&"click")

func _move_group(units: Array[Unit], center: Vector3) -> void:
	var pts := SelectionRules.spread(center, units.size())
	for i in units.size():
		units[i].order_move(pts[i])
