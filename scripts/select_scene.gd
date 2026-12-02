extends Node2D
## Character select: four cards, left/right to choose, Enter to start.

const CARD_SIZE := Vector2(250, 470)

var _index := 0
var _cards: Array[PanelContainer] = []
var _portraits: Array[TextureRect] = []
var _time := 0.0


func _ready() -> void:
	Backdrop.add_to(self, "snow", 1280, -15.0, false)  # quiet crowd: no bubbles over the cards
	var ui := CanvasLayer.new()
	add_child(ui)
	var title := Game.make_label("CHOOSE YOUR HERO", 64, Color("ffd93b"), 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1280, 80)
	title.position = Vector2(0, 14)
	ui.add_child(title)
	if Game.after_select != "":  # between levels: say what comes next, keep the current hero highlighted
		_index = maxi(0, Game.HEROES.find(Game.hero))
		var next := "THE BOSS FIGHT ON THE TRAIN ROOF"
		if Game.after_select == "metro":
			next = "THE BOSS LEVEL: YEREVAN METRO"
		elif Game.after_select == "level":
			next = "LEVEL %d: %s" % [Game.level_index + 1, Levels.all_levels()[Game.level_index]["name"].to_upper()]
		var sub := Game.make_label("NEXT  -  %s      LIVES  %d" % [next, Game.lives], 20, Color.WHITE, 6)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.size = Vector2(1280, 30)
		sub.position = Vector2(0, 88)
		ui.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.position = Vector2((1280 - 4 * CARD_SIZE.x - 3 * 24) / 2.0, 128)
	ui.add_child(row)
	for hero in Game.HEROES:
		row.add_child(_make_card(hero))
	_controls(ui)
	var hint := Game.make_label("<  >  choose        ENTER  start        ESC  back", 26, Color.WHITE, 8)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(1280, 40)
	hint.position = Vector2(0, 664)
	ui.add_child(hint)
	_highlight()


## How to play, under the cards: a dark panel so it reads over the busy street behind.
func _controls(ui: CanvasLayer) -> void:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(0.72))
	panel.position = Vector2(110, 612)
	panel.size = Vector2(1060, 98)
	ui.add_child(panel)
	var controls := Game.make_label(
		"ARROWS / WASD  move      SPACE  jump      DOWN  drop / fall fast      X  throw (hold 3 s: BIG)      P  pause",
		20, Color("ffe9a0"), 6)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.size = Vector2(1280, 32)
	controls.position = Vector2(0, 624)
	ui.add_child(controls)


func _make_card(hero: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.pivot_offset = CARD_SIZE / 2.0
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var portrait := TextureRect.new()
	portrait.texture = Game.hero_texture(hero, "idle")
	portrait.custom_minimum_size = Vector2(0, 220)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.material = load("res://scripts/title_scene.gd").toon_material(hero["skin"])
	box.add_child(portrait)
	var name_label := Game.make_label(hero["name"], 40, Color.WHITE, 10)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	for stat in [["SPEED", hero["speed"] / 460.0], ["JUMP", hero["jump"] / 1250.0], ["HEALTH", hero["max_hp"] / 170.0],
			["POWER", hero.get("strength", 1) / 2.0]]:
		var line := HBoxContainer.new()
		var label := Game.make_label(stat[0], 16, Color.WHITE, 4)
		label.custom_minimum_size = Vector2(80, 0)
		line.add_child(label)
		var bar := Hud.make_bar(Color("ffd93b"), 140, 16)
		bar.max_value = 1.0
		bar.step = 0.01
		bar.value = stat[1]
		line.add_child(bar)
		box.add_child(line)
	var blurb := Game.make_label(hero["blurb"], 18, Color("fff2c2"), 4)
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(blurb)
	_cards.append(card)
	_portraits.append(portrait)
	return card


func _highlight() -> void:
	for i in _cards.size():
		var selected := i == _index
		var style := Hud.panel_style(0.85 if selected else 0.55)
		if selected:
			style.border_color = Color("ffd93b")
			style.set_border_width_all(6)
		_cards[i].add_theme_stylebox_override("panel", style)
		_cards[i].self_modulate = Color.WHITE if selected else Color(0.8, 0.8, 0.85)  # not the portrait: keeps the yellow shader exact
		create_tween().tween_property(_cards[i], "scale", Vector2.ONE * (1.06 if selected else 0.96), 0.15)
		if not selected:
			_portraits[i].texture = Game.hero_texture(Game.HEROES[i], "idle")


func _process(delta: float) -> void:
	_time += delta
	var frame := "cheer%d" % (int(_time * 4.0) % 2)
	_portraits[_index].texture = Game.hero_texture(Game.HEROES[_index], frame)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("left") or event.is_action_pressed("right"):
		_index = (_index + (1 if event.is_action_pressed("right") else 3)) % 4
		Game.sfx("select", -6.0)
		_highlight()
	elif event.is_action_pressed("accept") or event.is_action_pressed("jump"):
		confirm()
	elif event.is_action_pressed("pause"):
		Game.change("title")


## Start with the highlighted hero: a new run, or the next level of the run that is going.
func confirm() -> void:
	Game.sfx("magic")
	if Game.after_select == "":
		Game.start_run(Game.HEROES[_index])
		Game.change("level")
	else:
		Game.choose_hero(Game.HEROES[_index])
		Game.change(Game.after_select)
