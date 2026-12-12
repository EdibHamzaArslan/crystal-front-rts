class_name HudOverlay
extends Control
## Full-screen layer over the 3D view: health bars over selected and damaged entities, and the
## selection drag box. Never takes the mouse.

const BAR_H := 4.0
const SIDE := 0

var player_input: PlayerInput

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if Game.sides.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var selected: Array[Entity] = []
		if is_instance_valid(player_input):
			selected = player_input.get_selection()
		for s in Game.sides.size():
			for e in Game.entities_of(s):
				if e.is_alive() and (e.hp < e.max_hp or selected.has(e)) and Game.is_visible_to(SIDE, e):
					_health_bar(cam, e)
	if is_instance_valid(player_input) and player_input.drag_rect.has_area():
		var r := player_input.drag_rect.abs()
		draw_rect(r, Color(0.45, 1.0, 0.45, 0.12))
		draw_rect(r, Color(0.45, 1.0, 0.45, 0.9), false, 1.0)

func _health_bar(cam: Camera3D, e: Entity) -> void:
	var building := e is Building
	var top := e.global_position + Vector3(0, 4.5 if building else 1.4 + e.radius * 0.6, 0)
	if cam.is_position_behind(top):
		return
	var p := cam.unproject_position(top)
	var w := 60.0 if building else clampf(16.0 + e.radius * 14.0, 20.0, 40.0)
	var frac := clampf(e.hp / e.max_hp, 0.0, 1.0)
	var col := Color(0.3, 0.9, 0.3) if frac > 0.6 else (Color(0.95, 0.8, 0.2) if frac > 0.3 else Color(0.95, 0.25, 0.2))
	var r := Rect2(p - Vector2(w / 2.0, BAR_H / 2.0), Vector2(w, BAR_H))
	draw_rect(r.grow(1.0), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(r.position, Vector2(w * frac, BAR_H)), col)
