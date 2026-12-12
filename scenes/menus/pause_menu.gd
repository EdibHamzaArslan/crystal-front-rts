class_name PauseMenu
extends CanvasLayer
## Esc menu: Resume, Restart, Main Menu, Quit and the master volume. Pauses the tree while open.

var player_input: PlayerInput
var volume_slider: HSlider
var blocked := false  # set while the end screen is up

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	var box := MenuUI.centered_panel(self)
	box.add_child(MenuUI.label("PAUSED", 36))
	box.add_child(MenuUI.button("Resume", close))
	box.add_child(MenuUI.button("Restart", _restart))
	box.add_child(MenuUI.button("Main Menu", _main_menu))
	box.add_child(MenuUI.button("Quit", func(): get_tree().quit()))
	box.add_child(MenuUI.label("Master volume", 14, Color(0.7, 0.75, 0.85)))
	volume_slider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.01
	volume_slider.value = Sfx.volume
	volume_slider.value_changed.connect(Sfx.set_master_volume)
	box.add_child(volume_slider)

## PauseMenu is added to the Match after PlayerInput, so it sees Esc first (later siblings get
## unhandled input first). While placing it steps aside so PlayerInput cancels the placement.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause") or blocked:
		return
	if not visible and player_input != null and player_input.placing != &"":
		return  # Esc cancels placement first
	toggle()
	get_viewport().set_input_as_handled()

func toggle() -> void:
	if visible:
		close()
	else:
		visible = true
		get_tree().paused = true

func close() -> void:
	visible = false
	get_tree().paused = false

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _main_menu() -> void:
	MenuUI.goto(get_tree(), "res://scenes/menus/main_menu.tscn")
