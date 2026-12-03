class_name DevPanel
extends CanvasLayer
## Developer (editor) mode, unlocked by the title screen's cheat code (title_scene.gd DEV_CODE).
## In every level a DEV tab sits at the top, right of the HUD; click it to open the editor bar
## (two thin rows, left to right): set HP or make it unlimited, unlimited lives, jump force and run speed, add score,
## snowball damage (small / big), jump to the start of a level, and switch on Level 4 - which the
## level menu cannot start: it only comes after the victory screen (beat the boss with it ON).
## It lives on the Game autoload, so the settings carry over from level to level.

const AT := Vector2(344, 8)  ## right of the HUD panel
const FONT_SIZE := 16  ## Kenney Pixel stays crisp at multiples of 16
const MAX := 999999
## The level menu: label, Game.jump_to key. "" = under construction: never reachable in play.
const LEVELS := [["1. Yerevan", "level1"], ["2. Mall", "level2"], ["3. Metro Boss", "metro"], ["4. Level 4", ""]]

var _body: Control
var _hp: SpinBox


func _ready() -> void:
	layer = 50  # above the HUD and the pause / game over overlays
	var box := HBoxContainer.new()
	box.position = AT
	box.theme = Theme.new()
	box.theme.default_font = Game.font
	box.theme.default_font_size = FONT_SIZE
	add_child(box)
	var tab := _button("DEV", func() -> void:
		_body.visible = not _body.visible
		_hp.value = Game.player_hp)
	tab.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box.add_child(tab)
	_body = PanelContainer.new()
	_body.add_theme_stylebox_override("panel", Hud.panel_style(0.85))
	_body.visible = false
	box.add_child(_body)
	var rows := VBoxContainer.new()
	_body.add_child(rows)
	var top := _row(rows)
	var bottom := _row(rows)
	_hp = _spin(1)
	_add(top, "HP", _hp, _button("SET", func() -> void: Game.player_hp = int(_hp.value)))
	_add(top, "Unlimited HP", _check(func(on: bool) -> void: Game.dev_god = on))
	_add(top, "Unlimited lives", _check(func(on: bool) -> void: Game.dev_lives = on))
	for field in [["Jump", "dev_jump", "0: the hero's own jump (1110-1200)"], ["Speed", "dev_speed", "0: the hero's own speed (270-460)"]]:
		var spin := _spin(0)
		spin.custom_minimum_size.x = 80
		spin.tooltip_text = field[2]
		spin.value_changed.connect(func(v: float) -> void: Game.set(field[1], int(v)))
		_add(top, field[0], spin)
	var score := _spin(0)
	_add(top, "Score", score, _button("ADD", func() -> void: Game.score += int(score.value)))
	var small := _spin(0)
	small.value_changed.connect(func(v: float) -> void: Game.dev_small_hit = int(v))
	small.tooltip_text = "0: normal damage"
	_add(bottom, "Snowball dmg", small)
	var big := _spin(0)
	big.value_changed.connect(func(v: float) -> void: Game.dev_big_hit = int(v))
	big.tooltip_text = "0: normal damage"
	_add(bottom, "Big snowball dmg", big)
	_add(bottom, "Level", _level_picker())
	var level4 := _check(func(on: bool) -> void: Game.dev_level4 = on)
	level4.tooltip_text = "Beat the boss: after the victory screen comes Level 4"
	_add(bottom, "Level 4", level4)


## The level menu and APPLY: a fade to black, then the chosen level from its start.
## Level 4 is under construction, so APPLY is disabled while it is picked.
func _level_picker() -> HBoxContainer:
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	for entry in LEVELS:
		pick.add_item(entry[0])
	var apply := _button("APPLY", func() -> void:
		var key: String = LEVELS[pick.selected][1]
		if key.is_empty() or Game.changing:
			return
		Game.player_hp = Game.hero["max_hp"]  # the metro keeps the HP it is given
		Game.jump_to(key))
	pick.item_selected.connect(func(i: int) -> void:
		apply.disabled = String(LEVELS[i][1]).is_empty()
		apply.tooltip_text = "Under construction" if apply.disabled else "")
	var group := HBoxContainer.new()
	group.add_child(pick)
	group.add_child(apply)
	return group


func _row(rows: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	rows.add_child(row)
	return row


## A label and its field (and button), with a gap before the next group.
func _add(row: HBoxContainer, text: String, field: Control, action: Control = null) -> void:
	var label := Label.new()
	label.text = text
	row.add_child(label)
	row.add_child(field)
	if action:
		row.add_child(action)
	var gap := Control.new()
	gap.custom_minimum_size.x = 10
	row.add_child(gap)


## Buttons never take keyboard focus: SPACE (jump) must not press them.
func _button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	return button


## An ON / OFF switch (a plain checkbox is hard to see on the dark panel).
func _check(toggled: Callable) -> Button:
	var button := _button("OFF", func() -> void: pass)
	button.toggle_mode = true
	button.toggled.connect(func(on: bool) -> void:
		button.text = "ON" if on else "OFF"
		toggled.call(on))
	return button


## A number field; ENTER applies the typed number and hands the keyboard back to the game.
func _spin(low: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = MAX
	spin.custom_minimum_size.x = 96
	spin.update_on_text_changed = true  # SET / ADD read what is typed, even before ENTER
	var edit := spin.get_line_edit()
	edit.text_submitted.connect(func(_text: String) -> void: edit.release_focus())
	return spin
