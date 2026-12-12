class_name Hud
extends CanvasLayer
## The player's HUD: right sidebar (faction, minimap, money, power, BUILD/UNITS tabs, selection
## panel), a message feed, and the world overlay (health bars, drag box). Call setup() once the
## sides exist. Clicks on the sidebar never reach the world: the Sidebar panel stops the mouse.

const SIDE := 0
const MSG_TIME := 4.0
const MSG_MAX := 3
const ATTACK_MSG_EVERY := 10.0
const BUTTON_SCENE := preload("res://scenes/hud/build_button.tscn")

var player_input: PlayerInput
var camera: RTSCamera
var map: GameMap

@onready var overlay: HudOverlay = $Overlay
@onready var messages: VBoxContainer = $Messages
@onready var sidebar: PanelContainer = $Sidebar
@onready var faction_label: Label = %Faction
@onready var minimap: Minimap = %Minimap
@onready var money_panel: PanelContainer = %MoneyPanel
@onready var money_label: Label = %Money
@onready var power_bar: ProgressBar = %PowerBar
@onready var power_label: Label = %PowerText
@onready var build_tab: Button = %BuildTab
@onready var units_tab: Button = %UnitsTab
@onready var grid: GridContainer = %Grid
@onready var selection_panel: PanelContainer = %SelectionPanel
@onready var sel_title: Label = %SelTitle
@onready var sel_detail: Label = %SelDetail
@onready var sel_hint: Label = %SelHint

var _buttons := {}  # StringName -> BuildButton
var _feed: Array[Dictionary] = []  # {text, left}
var _units_built := 0
var _low_power := false
var _since_attack_msg := ATTACK_MSG_EVERY
var _active := false
var _power_ok_style: StyleBoxFlat
var _power_low_style: StyleBoxFlat

func _ready() -> void:
	sidebar.mouse_filter = Control.MOUSE_FILTER_STOP
	messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.message.connect(_on_message)
	Game.building_ready.connect(_on_building_ready)
	Game.building_attacked.connect(_on_building_attacked)
	build_tab.pressed.connect(Sfx.ui.bind(&"click"))
	units_tab.pressed.connect(Sfx.ui.bind(&"click"))
	build_tab.pressed.connect(_show_tab.bind(0))
	units_tab.pressed.connect(_show_tab.bind(1))

## Wires the HUD to the match. Call after Game.setup_sides().
func setup(p_map: GameMap, p_camera: RTSCamera, p_input: PlayerInput) -> void:
	map = p_map
	camera = p_camera
	player_input = p_input
	minimap.map = map
	minimap.camera = camera
	overlay.player_input = player_input
	var s := Game.sides[SIDE]
	_style(s.faction.color)
	faction_label.text = s.faction.display_name.to_upper()
	for id in Defs.BUILD_IDS + Defs.UNIT_IDS:
		var b: BuildButton = BUTTON_SCENE.instantiate()
		grid.add_child(b)
		b.setup(id, s.faction)
		b.clicked.connect(_on_button_clicked)
		_buttons[id] = b
	_units_built = s.units_built
	_low_power = s.is_low_power()
	_set_power_fill(_low_power)
	player_input.selection_changed.connect(_on_selection_changed)
	_show_tab(0)
	_active = true

func _process(delta: float) -> void:
	if not _active or Game.sides.size() <= SIDE:
		return
	var s := Game.sides[SIDE]
	money_label.text = _thousands(s.money)
	var low := s.is_low_power()
	power_bar.max_value = maxi(s.power_produced, 1)
	power_bar.value = power_bar.max_value if low else float(s.power_used)  # used / produced; full red when low
	power_label.text = "%d / %d" % [s.power_used, s.power_produced]
	if low != _low_power:
		_set_power_fill(low)
		if low:
			_push("Low power")
	_low_power = low
	if s.units_built > _units_built:
		_push("Unit ready")
	_units_built = s.units_built
	_since_attack_msg += delta
	for id in _buttons:
		var count := Orders.queued_count(SIDE, id) if id in Defs.UNIT_IDS else 0
		_buttons[id].show_state(HudRules.button_state(id, s), HudRules.progress_of(id, s), count)
	_tick_feed(delta)
	_update_selection()

func _set_power_fill(low: bool) -> void:
	power_bar.add_theme_stylebox_override(&"fill", _power_low_style if low else _power_ok_style)

# --- sidebar buttons ---

func _show_tab(tab: int) -> void:
	build_tab.button_pressed = tab == 0
	units_tab.button_pressed = tab == 1
	for id in _buttons:
		_buttons[id].visible = (id in Defs.BUILD_IDS) == (tab == 0)

## LMB on a building: order it, or start placement if READY. LMB on a unit: order it.
## RMB: cancel the newest of that unit, or the building if it is the one in the build slot.
func _on_button_clicked(id: StringName, button_index: int) -> void:
	var s := Game.sides[SIDE]
	if id in Defs.UNIT_IDS:
		if button_index == MOUSE_BUTTON_LEFT:
			Orders.order_unit(SIDE, id)
		else:
			Orders.cancel_unit(SIDE, id)
		return
	var front: Resource = s.build_slot.front_def()
	if button_index == MOUSE_BUTTON_RIGHT:
		if front != null and front.id == id:
			Orders.cancel_building(SIDE)
	elif HudRules.button_state(id, s) == HudRules.BtnState.READY:
		player_input.begin_placement(id)
	elif front == null:
		Orders.order_building(SIDE, id)  # tells the player why when it fails
	else:
		_push("Already building " + front.display_name)

# --- messages ---

func _on_message(text: String, side: int) -> void:
	if side == SIDE:
		_push(text)

func _on_building_ready(side: int) -> void:
	if side == SIDE:
		_push("Building ready")
		Sfx.ui(&"building_ready")

func _on_building_attacked(side: int, _attacker: Entity) -> void:
	if side == SIDE and _since_attack_msg >= ATTACK_MSG_EVERY:
		_since_attack_msg = 0.0
		_push("Base under attack")
		Sfx.ui(&"alert")

func _push(text: String) -> void:
	_feed.append({text = text, left = MSG_TIME})
	while _feed.size() > MSG_MAX:
		_feed.pop_front()
	_refresh_feed()

func _tick_feed(delta: float) -> void:
	var n := _feed.size()
	for m in _feed:
		m.left -= delta
	_feed = _feed.filter(func(m: Dictionary) -> bool: return m.left > 0.0)
	if _feed.size() != n:
		_refresh_feed()

func _refresh_feed() -> void:
	while messages.get_child_count() < MSG_MAX:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override(&"font_size", 20)
		l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override(&"outline_size", 5)
		messages.add_child(l)
	for i in MSG_MAX:
		var l: Label = messages.get_child(i)
		l.text = _feed[i].text if i < _feed.size() else ""

# --- selection panel ---

func _on_selection_changed(_sel: Array) -> void:
	_update_selection()

func _update_selection() -> void:
	var sel := player_input.get_selection()
	var title := "Nothing selected"
	var detail := ""
	var hint := "Click or drag to select units"
	if sel.size() == 1:
		var e := sel[0]
		title = e.def.display_name
		detail = "HP %d / %d" % [ceili(e.hp), roundi(e.max_hp)]
		if e is Unit:
			hint = "Right-click to move / attack"
		elif e is Building and e.queue != null:
			hint = "Right-click to set the rally point"
		else:
			hint = ""
	elif sel.size() > 1:
		var same := sel.all(func(e: Entity) -> bool: return e.def == sel[0].def)
		var plural: String = sel[0].def.display_name
		if not plural.ends_with("s"):
			plural += "s"
		title = "%d %s selected" % [sel.size(), plural] if same \
				else "%d units selected" % sel.size()
		hint = "Right-click to move / attack"
	sel_title.text = title
	sel_detail.text = detail
	sel_detail.visible = detail != ""
	sel_hint.text = hint

# --- look ---

static func _thousands(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out

static func _box(bg: Color, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	return sb

func _style(team: Color) -> void:
	var side_panel := _box(Color(0.11, 0.12, 0.14))
	side_panel.border_color = Color(0.3, 0.33, 0.38)
	side_panel.border_width_left = 2
	sidebar.add_theme_stylebox_override(&"panel", side_panel)
	faction_label.add_theme_color_override(&"font_color", team.lightened(0.35))
	var panel := _box(Color(0.08, 0.085, 0.10), Color(0.27, 0.30, 0.34), 1)
	panel.set_content_margin_all(8)
	money_panel.add_theme_stylebox_override(&"panel", panel)
	selection_panel.add_theme_stylebox_override(&"panel", panel)
	power_bar.add_theme_stylebox_override(&"background", _box(Color(0.08, 0.085, 0.10), Color(0.27, 0.30, 0.34), 1))
	_power_ok_style = _box(Color(0.33, 0.80, 0.33))
	_power_low_style = _box(Color(0.90, 0.25, 0.20))
	for t in [build_tab, units_tab]:
		t.add_theme_stylebox_override(&"normal", _box(Color(0.17, 0.18, 0.21)))
		t.add_theme_stylebox_override(&"hover", _box(Color(0.24, 0.26, 0.30)))
		t.add_theme_stylebox_override(&"pressed", _box(team.darkened(0.1)))
		t.add_theme_stylebox_override(&"hover_pressed", _box(team))
		t.add_theme_color_override(&"font_pressed_color", Color.WHITE)
		t.add_theme_color_override(&"font_hover_pressed_color", Color.WHITE)
		t.add_theme_color_override(&"font_color", Color(0.75, 0.77, 0.8))
