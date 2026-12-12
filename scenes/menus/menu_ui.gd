class_name MenuUI
extends RefCounted
## Small shared helpers so the three menus look alike.

const BG := Color(0.08, 0.10, 0.14, 1.0)
const PANEL := Color(0.13, 0.16, 0.22, 0.97)
const BORDER := Color(0.35, 0.42, 0.55)

static func panel_style(bg := PANEL, border := BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(18)
	return sb

static func button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 44)
	b.pressed.connect(func(): Sfx.ui(&"click"))
	b.pressed.connect(callback)
	return b

static func label(text: String, size := 18, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## A full-rect dim layer with a centered panel; returns the VBox to fill.
static func centered_panel(parent: Node, dim := 0.55) -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, dim)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", panel_style())
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 12)
	panel.add_child(box)
	return box

## Changes scene after making sure the tree is not left paused.
static func goto(tree: SceneTree, path: String) -> void:
	tree.paused = false
	tree.change_scene_to_file(path)
