class_name Hud
extends CanvasLayer
## Player panel (portrait, HP bar, score) and the big level-title banner.

var _bar: ProgressBar
var _hp_label: Label
var _score_label: Label
var _hearts: Array[TextureRect] = []


static func panel_style(alpha := 0.62) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.05, 0.12, alpha)
	style.set_corner_radius_all(14)
	style.set_border_width_all(3)
	style.border_color = Color(1, 1, 1, 0.25)
	style.set_content_margin_all(10)
	return style


static func make_bar(fill: Color, width: float, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, height)
	bar.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.18, 0.1, 0.12, 0.9)
	back.set_corner_radius_all(int(height / 2))
	var front := StyleBoxFlat.new()
	front.bg_color = fill
	front.set_corner_radius_all(int(height / 2))
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", front)
	return bar


func _ready() -> void:
	layer = 10
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_style())
	panel.position = Vector2(16, 14)
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var portrait := TextureRect.new()
	portrait.texture = Game.hero_texture(Game.hero, "idle")
	portrait.custom_minimum_size = Vector2(54, 72)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/toon.gdshader")
	mat.set_shader_parameter("recolor_skin", true)
	mat.set_shader_parameter("skin_color", Game.hero["skin"])
	portrait.material = mat
	row.add_child(portrait)
	var column := VBoxContainer.new()
	row.add_child(column)
	column.add_child(Game.make_label(Game.hero["name"].to_upper(), 24, Color("ffd93b"), 6))
	var bar_box := Control.new()
	bar_box.custom_minimum_size = Vector2(230, 24)
	column.add_child(bar_box)
	_bar = make_bar(Color("5fd068"), 230, 24)
	bar_box.add_child(_bar)
	_hp_label = Game.make_label("", 16, Color.WHITE, 4)
	_hp_label.size = Vector2(230, 24)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar_box.add_child(_hp_label)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 18)
	column.add_child(bottom)
	_score_label = Game.make_label("", 20, Color.WHITE, 5)
	bottom.add_child(_score_label)
	var lives := HBoxContainer.new()  # one heart per life left; lost ones go dark
	lives.add_theme_constant_override("separation", 4)
	bottom.add_child(lives)
	for i in Game.MAX_LIVES:
		var heart := TextureRect.new()
		heart.texture = load("res://assets/heart.png")
		heart.custom_minimum_size = Vector2(22, 22)
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lives.add_child(heart)
		_hearts.append(heart)


func _process(_delta: float) -> void:
	var max_hp: int = Game.hero["max_hp"]
	_bar.max_value = max_hp
	_bar.value = clampi(Game.player_hp, 0, max_hp)
	_hp_label.text = "%d / %d" % [Game.player_hp, max_hp]
	_score_label.text = "SCORE  %d" % Game.score
	for i in _hearts.size():
		_hearts[i].modulate = Color.WHITE if i < Game.lives else Color(0.2, 0.2, 0.25, 0.6)


func banner(title: String, subtitle: String) -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.position = Vector2(0, 150)
	box.size = Vector2(1280, 140)
	add_child(box)
	for spec in [[title, 72, Color("ffd93b"), 14], [subtitle, 30, Color.WHITE, 8]]:
		var label := Game.make_label(spec[0], spec[1], spec[2], spec[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	box.modulate.a = 0.0
	box.scale = Vector2(0.8, 0.8)
	box.pivot_offset = Vector2(640, 70)
	var tween := create_tween()
	tween.tween_property(box, "modulate:a", 1.0, 0.3)
	tween.parallel().tween_property(box, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.6)
	tween.tween_property(box, "modulate:a", 0.0, 0.5)
	tween.tween_callback(box.queue_free)
