class_name GameOverOverlay
extends CanvasLayer


const SCORES_AFTER := 2.5  ## seconds of "Game Over" before the scoreboard comes up

var _lives_left := true


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var background := ColorRect.new()
	background.color = Color(0.04, 0.02, 0.09, 0.88)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 14)
	background.add_child(box)
	_lives_left = Game.lose_life()
	var title := Game.make_label("Ouch!" if _lives_left else "Game Over", 96, Color("ffd93b"), 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var text := ("Lives left: %d" % Game.lives) if _lives_left else "Skill issue. Git Gud"
	var subtitle := Game.make_label(text, 64, Color.WHITE, 10)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	if _lives_left:
		box.add_child(_make_button("TRY AGAIN FROM CHECKPOINT", restart_run))
		box.add_child(_make_button("MAIN MENU", main_menu))
	else:  # all lives gone: on to the scoreboard with the run's total score
		box.add_child(_make_button("SEE YOUR SCORE", show_scores))
		get_tree().create_timer(SCORES_AFTER).timeout.connect(show_scores)


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(420, 56)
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


## Back to the start of this level while there are lives left, otherwise a whole new run.
func restart_run() -> void:
	if _lives_left:
		Game.retry_checkpoint()
	else:
		Game.restart_run()


func main_menu() -> void:
	Game.change("title")


## The scoreboard crawl with the run's total score (ENTER there goes to the main menu).
func show_scores() -> void:
	Game.change("scores")
