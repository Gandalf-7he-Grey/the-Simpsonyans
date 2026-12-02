class_name PauseOverlay
extends CanvasLayer
## P / Esc pauses the whole game (everything stops, which is handy for memory scanners).

const TIPS := [
	"TIP: every number in a game lives in memory.",
	"Find the boss's HP with a memory scanner",
	"(Cheat Engine, scanmem / GameConqueror, GDB)...",
	"...change it, resume, and win.",
]

var _root: Control
var _master_bus_index := -1
var _volume_value: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = ColorRect.new()
	(_root as ColorRect).color = Color(0.04, 0.02, 0.09, 0.78)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 10)
	_root.add_child(box)
	var lines := [["PAUSED", 96, Color("ffd93b")], ["P / Esc  resume        Q  quit", 28, Color.WHITE], ["", 20, Color.WHITE]]
	if Game.edition.hints:
		for tip in TIPS:
			lines.append([tip, 24, Color("ffe9a6")])
	else:
		lines.append(["The game is frozen while paused.", 24, Color.WHITE])
	for spec in lines:
		var label := Game.make_label(spec[0], spec[1], spec[2], 10 if spec[1] > 60 else 6)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	box.add_child(_make_volume_control())
	box.add_child(_make_button("RESTART LEVEL  (-1 LIFE)", _restart_run))
	box.add_child(_make_button("MAIN MENU", _main_menu))
	_root.visible = false


func _make_volume_control() -> Control:
	_master_bus_index = AudioServer.get_bus_index("Master")
	var container := VBoxContainer.new()
	container.alignment = BoxContainer.ALIGNMENT_CENTER
	container.add_theme_constant_override("separation", 2)
	container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := Game.make_label("MASTER VOLUME", 20, Color("ffe9a6"), 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	container.add_child(label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	container.add_child(row)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(280, 28)
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	var current_value := 0.0
	if not AudioServer.is_bus_mute(_master_bus_index):
		current_value = db_to_linear(AudioServer.get_bus_volume_db(_master_bus_index)) * 100.0
	slider.value = current_value
	row.add_child(slider)
	_volume_value = Game.make_label("", 18, Color.WHITE, 4)
	_volume_value.custom_minimum_size = Vector2(64, 28)
	_volume_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_volume_value)
	slider.value_changed.connect(_set_master_volume)
	_update_volume_label(current_value)
	return container


func _set_master_volume(value: float) -> void:
	AudioServer.set_bus_mute(_master_bus_index, value <= 0.0)
	if value > 0.0:
		AudioServer.set_bus_volume_db(_master_bus_index, linear_to_db(value / 100.0))
	_update_volume_label(value)


func _update_volume_label(value: float) -> void:
	_volume_value.text = "MUTED" if value <= 0.0 else "%d%%" % roundi(value)


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(280, 56)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", Game.text_size(22))
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color("ffd93b"))
	button.add_theme_color_override("font_pressed_color", Color("ffe9a6"))
	var normal := Hud.panel_style(0.9)
	normal.border_color = Color(1, 1, 1, 0.35)
	var hover := Hud.panel_style(0.95)
	hover.border_color = Color("ffd93b")
	hover.set_border_width_all(4)
	var pressed := Hud.panel_style(1.0)
	pressed.bg_color = Color("44345c")
	pressed.border_color = Color("ffd93b")
	pressed.set_border_width_all(4)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.pressed.connect(action)
	return button


## Restarting costs a life: back to the checkpoint, or the scoreboard when it was the last one.
func _restart_run() -> void:
	_root.visible = false
	if Game.lose_life():
		Game.retry_checkpoint()
	else:  # that was the last life: the scoreboard with the run's total score
		Game.change("scores")


func _main_menu() -> void:
	_root.visible = false
	Game.change("title")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not Game.changing:
		_root.visible = not _root.visible
		get_tree().paused = _root.visible
		get_viewport().set_input_as_handled()
	elif _root.visible and event.is_action_pressed("quit"):
		get_tree().quit()


func is_paused() -> bool:
	return _root.visible
