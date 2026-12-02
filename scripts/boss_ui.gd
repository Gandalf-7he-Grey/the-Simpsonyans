class_name BossUi
extends CanvasLayer
## Boss fight HUD: player panel, the boss HP bar (number or "???"), Xorowats' shield code,
## speech bubbles and the big K.O. text.

var _bar: ProgressBar
var _value: Label
var _code: Label
var _bubble: PanelContainer
var _bubble_text: Label
var _bubble_owner := ""
var _bubble_time := 0.0
var _big: VBoxContainer


func _ready() -> void:
	layer = 10
	add_child(Hud.new())
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style())
	panel.position = Vector2(830, 14)
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_child(Game.make_label("MR. ANTRANIG VARTANIAN", 22, Color("ffd93b"), 6))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(400, 28)
	column.add_child(holder)
	_bar = Hud.make_bar(Color("e8413a"), 400, 28)
	holder.add_child(_bar)
	_value = Game.make_label("", 18, Color.WHITE, 5)
	_value.size = Vector2(400, 28)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(_value)
	if Game.edition.show_shield_code:
		column.add_child(Game.make_label("XOROWATS' SHIELD CODE", 16, Color("c8ffd0"), 4))
		_code = Game.make_label("", 40, Color("4dff8a"), 8)
		column.add_child(_code)
	var help := Game.make_label("Arrows/WASD move    Space jump    Down drop/fall fast    X throw (hold 3s: BIG)    P pause", 18, Color(1, 1, 1, 0.85), 5)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.size = Vector2(1280, 30)
	help.position = Vector2(0, 688)
	add_child(help)
	_bubble = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.set_corner_radius_all(16)
	style.set_border_width_all(4)
	style.border_color = Color("1c0d24")
	style.set_content_margin_all(12)
	_bubble.add_theme_stylebox_override("panel", style)
	_bubble_text = Game.make_label("", 22, Color("1c0d24"), 0)
	_bubble.add_child(_bubble_text)
	_bubble.visible = false
	add_child(_bubble)


func refresh(health: BossHealth, edition: Edition, boss_pos: Vector2, xoro_pos: Vector2) -> void:
	_bar.max_value = 1.0
	_bar.step = 0.0001
	_bar.value = health.fraction()
	_value.text = "%d / %d" % [health.hp(), health.max_hp] if edition.show_hp_number else "HP  ???"
	if _code:
		_code.text = "%08X" % health.shield_code()
	if _bubble.visible:
		_bubble_time -= get_process_delta_time()
		var anchor := boss_pos + BossRig.SPEECH_ANCHOR if _bubble_owner == "boss" else xoro_pos + Vector2(0, -150)
		_bubble.position = (anchor - Vector2(_bubble.size.x / 2.0, _bubble.size.y)).clamp(Vector2(10, 120), Vector2(1270 - _bubble.size.x, 700))
		if _bubble_time <= 0.0:
			_bubble.visible = false


func is_speaking() -> bool:
	return _bubble.visible


func say(who: String, text: String, seconds: float) -> void:
	_bubble_owner = who
	_bubble_text.text = text
	_bubble.size = Vector2.ZERO
	_bubble.visible = true
	_bubble_time = seconds
	_bubble.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_bubble, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)


func big_text(text: String, color: Color, subtitle: String) -> void:
	if _big:
		_big.queue_free()
	_big = VBoxContainer.new()
	_big.alignment = BoxContainer.ALIGNMENT_CENTER
	_big.position = Vector2(0, 200)
	_big.size = Vector2(1280, 220)
	add_child(_big)
	for spec in [[text, 140, color, 22], [subtitle, 34, Color.WHITE, 10]]:
		if spec[0].is_empty():
			continue
		var label := Game.make_label(spec[0], spec[1], spec[2], spec[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_big.add_child(label)
	_big.pivot_offset = Vector2(640, 110)
	_big.scale = Vector2(2.2, 2.2)
	_big.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_big, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_big, "modulate:a", 1.0, 0.2)
