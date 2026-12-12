class_name EndScreen
extends CanvasLayer
## Victory / Defeat summary with Play Again and Main Menu.

var title_label: Label
var stats_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	visible = false
	var box := MenuUI.centered_panel(self, 0.65)
	title_label = MenuUI.label("", 56)
	box.add_child(title_label)
	stats_label = MenuUI.label("", 20)
	box.add_child(stats_label)
	box.add_child(MenuUI.button("Play Again", _play_again))
	box.add_child(MenuUI.button("Main Menu", _main_menu))

static func format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%02d:%02d" % [s / 60, s % 60]

## `winner` is the winning side; side 0 is the player.
func show_result(winner: int) -> void:
	var me: SideState = Game.sides[0]
	title_label.text = "VICTORY" if winner == 0 else "DEFEAT"
	title_label.add_theme_color_override(&"font_color", Color("6fd36f") if winner == 0 else Color("e5564b"))
	stats_label.text = "Match time: %s\nUnits built: %d\nUnits lost: %d\nEnemy buildings destroyed: %d" % [
		format_time(Game.match_time), me.units_built, me.units_lost, me.buildings_destroyed]
	visible = true

func _play_again() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _main_menu() -> void:
	MenuUI.goto(get_tree(), "res://scenes/menus/main_menu.tscn")
