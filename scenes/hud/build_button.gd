class_name BuildButton
extends Control
## One sidebar button: icon, name, cost, state shading, progress fill and queue count.
## Emits `clicked(id, button_index)` for a left or right press; the HUD decides what that means.

signal clicked(id: StringName, button_index: int)

const ICON_SIZE := Vector2(96, 64)
const BG := Color(0.13, 0.14, 0.16)
const BORDER := Color(0.32, 0.35, 0.40)
const BORDER_HOVER := Color(0.75, 0.80, 0.88)
const READY_COLOR := Color(0.45, 1.0, 0.45)
const PROGRESS_COLOR := Color(0.35, 0.85, 0.35)

var id: StringName
var icon: Texture2D
var title := ""
var cost := 0
var state := HudRules.BtnState.AVAILABLE
var progress := -1.0  # 0..1 while the front item of this id is building, else -1
var count := 0  # queued items of this id (units)
var _hover := false

func setup(p_id: StringName, faction: FactionDef) -> void:
	id = p_id
	var def := Defs.def_of(id)
	title = def.display_name
	cost = Stats.cost(def, faction)
	icon = load("res://assets/icons/%s/%s.png" % [faction.id, id])
	tooltip_text = "%s\n%s\nCost: $%d    Build time: %d s" % [def.display_name, def.description, cost,
			roundi(Stats.build_time(def, faction))]
	queue_redraw()

## Updates what the button shows; redraws only when something changed.
func show_state(p_state: HudRules.BtnState, p_progress: float, p_count: int) -> void:
	if p_state == state and is_equal_approx(p_progress, progress) and p_count == count:
		return
	state = p_state
	progress = p_progress
	count = p_count
	queue_redraw()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_NONE
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))

func _set_hover(on: bool) -> void:
	_hover = on
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		Sfx.ui(&"click")
		clicked.emit(id, event.button_index)
		accept_event()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var ready_now := state == HudRules.BtnState.READY
	draw_rect(r, BG)
	var font := get_theme_default_font()
	var icon_pos := Vector2((size.x - ICON_SIZE.x) / 2.0, 4)
	if icon:
		var tint := Color.WHITE
		match state:
			HudRules.BtnState.LOCKED: tint = Color(0.35, 0.35, 0.35)
			HudRules.BtnState.UNAFFORDABLE, HudRules.BtnState.BUSY: tint = Color(0.62, 0.62, 0.62)
		draw_texture_rect(icon, Rect2(icon_pos, ICON_SIZE), false, tint)
	var icon_rect := Rect2(icon_pos, ICON_SIZE)
	# Progress: darken the unfinished part of the icon and fill a bar under it.
	if progress >= 0.0:
		var done_w := ICON_SIZE.x * progress
		draw_rect(Rect2(icon_pos + Vector2(done_w, 0), Vector2(ICON_SIZE.x - done_w, ICON_SIZE.y)),
				Color(0, 0, 0, 0.45))
		draw_rect(Rect2(icon_pos + Vector2(0, ICON_SIZE.y - 4), Vector2(done_w, 4)), PROGRESS_COLOR)
	var banner := ""
	if ready_now:
		banner = "READY"
	elif progress >= 0.0:
		banner = "BUILDING %d%%" % floori(progress * 100.0)
	elif state == HudRules.BtnState.LOCKED:
		banner = "LOCKED"
	if banner != "":
		draw_rect(Rect2(icon_rect.position + Vector2(0, 2), Vector2(ICON_SIZE.x, 16)), Color(0, 0, 0, 0.6))
		draw_string(font, icon_rect.position + Vector2(0, 15), banner, HORIZONTAL_ALIGNMENT_CENTER,
				ICON_SIZE.x, 11, READY_COLOR if ready_now else Color.WHITE)
	if count > 0:
		var badge := Rect2(icon_rect.end.x - 20, icon_rect.position.y + icon_rect.size.y - 22, 18, 16)
		draw_rect(badge, Color(0.95, 0.75, 0.2))
		draw_string(font, badge.position + Vector2(0, 13), str(count), HORIZONTAL_ALIGNMENT_CENTER,
				badge.size.x, 12, Color.BLACK)
	var dim := state != HudRules.BtnState.AVAILABLE and not ready_now and progress < 0.0
	var name_col := Color(0.6, 0.6, 0.6) if dim else Color.WHITE
	draw_string(font, Vector2(0, icon_rect.end.y + 16), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12,
			name_col)
	var cost_col := Color(0.95, 0.4, 0.35) if state == HudRules.BtnState.UNAFFORDABLE else Color(0.95, 0.8, 0.3)
	draw_string(font, Vector2(0, icon_rect.end.y + 31), "$%d" % cost, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12,
			cost_col)
	var border := READY_COLOR if ready_now else (BORDER_HOVER if _hover else BORDER)
	draw_rect(r, border, false, 2.0 if ready_now or _hover else 1.0)
