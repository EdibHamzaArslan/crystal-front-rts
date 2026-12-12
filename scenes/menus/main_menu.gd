class_name MainMenu
extends Control
## Title screen: pick a faction (the AI gets the other one), Start, Quit.

const MATCH_SCENE := "res://scenes/match.tscn"
const FACTIONS := [
	{"id": &"azure", "name": "Azure Coalition", "color": Color("3c78e1"), "style": "Fast, cheaper, lighter units."},
	{"id": &"crimson", "name": "Crimson Front", "color": Color("d73c32"), "style": "Slow, tough, pricier units."},
]

var selected: StringName = &"azure"
var _cards := {}  # StringName -> PanelContainer

func _ready() -> void:
	get_tree().paused = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = MenuUI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 24)
	center.add_child(box)
	box.add_child(MenuUI.label("CRYSTAL FRONT", 64))
	box.add_child(MenuUI.label("Choose your faction", 20, Color(0.7, 0.75, 0.85)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	for f in FACTIONS:
		var card := _make_card(f)
		_cards[f.id] = card
		row.add_child(card)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(buttons)
	var start := MenuUI.button("Start", start_match)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buttons.add_child(start)
	var quit := MenuUI.button("Quit", func(): get_tree().quit())
	quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buttons.add_child(quit)
	select(Match.player_faction)

func _make_card(f: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(260, 190)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	card.add_child(v)
	var swatch := ColorRect.new()
	swatch.color = f.color
	swatch.custom_minimum_size = Vector2(0, 36)
	v.add_child(swatch)
	v.add_child(MenuUI.label(f.name, 22))
	var style := MenuUI.label(f.style, 15, Color(0.75, 0.8, 0.88))
	style.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(style)
	var pick := MenuUI.button("Select", func(): select(f.id))
	pick.custom_minimum_size = Vector2(0, 36)
	v.add_child(pick)
	return card

func select(id: StringName) -> void:
	selected = id
	for f in FACTIONS:
		var on: bool = f.id == id
		_cards[f.id].add_theme_stylebox_override(&"panel", MenuUI.panel_style(MenuUI.PANEL, f.color if on else MenuUI.BORDER.darkened(0.4)))

func start_match() -> void:
	Match.player_faction = selected
	MenuUI.goto(get_tree(), MATCH_SCENE)
