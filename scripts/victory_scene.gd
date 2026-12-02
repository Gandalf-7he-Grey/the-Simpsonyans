extends Node2D
## The reward: confetti, a dizzy boss, a crying Xorowats, and the flag. ENTER flips to the "online"
## scoreboard (ScoreCrawl: a space-opera crawl of made-up rivals and the player's real score, a
## message for their score range, and the 3rd flag for a score no one reaches without editing
## memory) and back.

const QUIT_GUARD := 2.0
const PAGE_GUARD := 1.0  ## keys still held from the boss fight must not flip the page at once
const GOLD := Color("ffd93b")

var flag := ""
var score_flag := ""
var _time := 0.0
var _boss: Sprite2D
var _xoro: Node2D
var _hero: Sprite2D
var _cheer: Array[Texture2D] = []
var _flag_page: Control
var _crawl: ScoreCrawl
var _rng := RandomNumberGenerator.new()


## The flag is only opened for a boss that is really down - reaching this screen is not enough.
static func flag_for(health: BossHealth, edition: Edition) -> String:
	if health == null or not health.is_defeated():
		return ""
	return edition.reveal_flag()


func _ready() -> void:
	_rng.randomize()
	Game.stop_music(1.2)
	flag = flag_for(Game.boss_health, Game.edition)
	if flag.is_empty():
		flag = "(no flag - the boss is still standing)"
	score_flag = ScoreBoard.score_flag(Game.score, Game.edition)
	for i in 2:
		_cheer.append(Game.hero_texture(Game.hero, "cheer%d" % i))
	Backdrop.add_to(self, "track", 1280)
	_confetti()
	_boss = Sprite2D.new()
	_boss.texture = load("res://assets/faces/boss_b_yellow_pixel.png")
	_boss.position = Vector2(170, 520)
	_boss.scale = Vector2(0.8, 0.8)
	add_child(_boss)
	_xoro = BossRig.make_xorowats()
	_xoro.position = Vector2(1110, 540)
	add_child(_xoro)
	_hero = Sprite2D.new()
	_hero.material = load("res://scripts/title_scene.gd").toon_material(Game.hero["skin"])
	_hero.position = Vector2(640, 600)
	add_child(_hero)
	var ui := CanvasLayer.new()
	add_child(ui)
	_flag_page = Control.new()
	_flag_page.size = Vector2(1280, 720)
	_flag_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_flag_page)
	_build_flag_page()
	var board := ScoreBoard.make_board("YOU - %s" % String(Game.hero["name"]).to_upper(), Game.score, _rng)
	_crawl = ScoreCrawl.new()
	_crawl.setup(board, ScoreBoard.message_for(Game.score, _rng), score_flag)
	_crawl.visible = false
	add_child(_crawl)
	Game.sfx("victory")


func _confetti() -> void:
	var p := CPUParticles2D.new()
	p.texture = load("res://assets/particles/star_06.png")
	p.amount = 140
	p.lifetime = 5.0
	p.preprocess = 3.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(660, 10)
	p.position = Vector2(640, -20)
	p.direction = Vector2(0, 1)
	p.spread = 25.0
	p.gravity = Vector2(0, 90)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 140.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.18
	var colors := Gradient.new()
	colors.set_color(0, Color("ff6fb1"))
	colors.add_point(0.33, GOLD)
	colors.add_point(0.66, Color("5ad1ff"))
	colors.set_color(colors.get_point_count() - 1, Color("7cf08c"))
	p.color_initial_ramp = colors
	add_child(p)


func _build_flag_page() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(0, 40)
	box.size = Vector2(1280, 330)
	box.add_theme_constant_override("separation", 14)
	_flag_page.add_child(box)
	for spec in [["BOSS DEFEATED!", 92, GOLD, 18],
			["You hacked Mr. Antranig Vartanian. Here is your flag:", 28, Color.WHITE, 8]]:
		var label := Game.make_label(spec[0], spec[1], spec[2], spec[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	box.add_child(ScoreCrawl.flag_panel(flag, 56, 1120, 110))
	var hint := Game.make_label("ENTER - online scoreboard      Q / Esc - quit", 24, Color(1, 1, 1, 0.8), 6)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(1280, 30)
	hint.position = Vector2(0, 680)
	_flag_page.add_child(hint)


func _process(delta: float) -> void:
	_time += delta
	_boss.rotation = sin(_time * 2.0) * 0.4
	_boss.position.y = 520 + sin(_time * 3.0) * 12.0
	_xoro.position.y = 540 - absf(sin(_time * 4.0)) * 16.0
	_hero.texture = _cheer[int(_time * 4.0) % 2]


func show_board(on: bool) -> void:
	_crawl.visible = on
	_flag_page.visible = not on
	if on:
		_crawl.play()


func _unhandled_input(event: InputEvent) -> void:
	if _time >= PAGE_GUARD and event.is_action_pressed("accept"):
		Game.sfx("select", -6.0)
		show_board(not _crawl.visible)
	elif _time >= QUIT_GUARD and (event.is_action_pressed("quit") or event.is_action_pressed("pause")):
		get_tree().quit()
