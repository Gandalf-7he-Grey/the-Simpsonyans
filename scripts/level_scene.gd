extends Node2D
## A platformer level: reach the flag. Falling off the map ends the run.
## Level 4 (Levels.LEVEL4, under construction) adds Level4 on top: the train arrival, the
## half-built station and an exit that leads nowhere yet.

const T := Levels.TILE
const SPIKE_DAMAGE := 18
const TERMINAL_POINTS := Vector2i(300, 3000)

var spec: Dictionary
var hero: Hero
var _pause: PauseOverlay
var camera: Camera2D
var _built: Dictionary
var _leaving := false
var _game_over := false
var _shake := 0.0
var _ice := {}
var _level4: Level4


func _ready() -> void:
	# level 1 keeps the opening scene's music going (same track: play_music just lets it play on)
	if Game.level_index == 0:
		Game.play_music("intro", -8.0)
	elif Game.level_index == Levels.LEVEL4:
		Game.play_music("boss", -11.0)
	else:
		Game.play_music("level2")
	spec = Levels.spec_for(Game.level_index)
	Game.set_checkpoint("level")
	Game.player_hp = Game.hero["max_hp"]
	Backdrop.add_to(self, spec["theme"], spec["cols"] * T)
	_built = LevelBuilder.build(spec, self)
	hero = Hero.new()
	hero.setup(Game.hero)
	hero.afk_safe = Game.level_index == 0  # an AFK player is not hurt before they first move
	hero.position = cell_bottom(spec["start"])
	hero.hurt_taken.connect(func(_amount: int) -> void: _shake = 0.25)
	# recycling bins on the street, the water-spitting sunglasses guys in the mall, robots in the station
	var kinds := {"enemies": {"snow": "bin", "matrix": "robot"}.get(spec["theme"], "aper"), "cars": "niva" if spec["theme"] == "snow" else "scrubber", "cart_guys": "cart_guy",
		"cleaners": "cleaner", "pigeons": "pigeon"}
	for list in kinds:
		var cells: Array = spec.get(list, [])
		for i in cells.size():
			var cell: Vector2i = cells[i]
			var walker := Walker.new()
			var kind: String = kinds[list]
			if kind == "niva" and i % 2 == 1:
				kind = "niva_black"  # the cars alternate: cream-white, black, cream-white...
			walker.setup(kind)
			walker.position = cell_bottom(cell)
			walker.target = hero
			walker.defeated.connect(func(points: int) -> void: Game.score += points)
			add_child(walker)
	_ice = Levels.ice_cells(spec)
	add_child(hero)
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_right = spec["cols"] * T
	camera.limit_top = 0
	camera.limit_bottom = Levels.ROWS * T
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.position = Vector2(0, -80)
	hero.add_child(camera)
	for donut in _built["donuts"]:
		donut.body_entered.connect(_on_donut.bind(donut))
	for terminal in _built["terminals"]:
		terminal.body_entered.connect(_on_terminal.bind(terminal))
	_built["goal"].body_entered.connect(_on_goal)
	var hud := Hud.new()
	add_child(hud)
	hud.banner(spec["name"], "Under construction  -  find the way out" if Game.level_index == Levels.LEVEL4
		else "Level %d  -  reach the flag!" % (Game.level_index + 1))
	_pause = PauseOverlay.new()
	add_child(_pause)
	if Game.level_index == Levels.LEVEL4:
		_level4 = Level4.new()
		add_child(_level4)
		_level4.setup(spec, _built["terrain"], hero, camera)
		_level4.arrive(hero)


## Ice under the hero's feet, or a cleaner's wet-floor puddle: he slides and cannot stop.
func _on_slippery() -> bool:
	if not hero.is_on_floor():
		return false
	var feet := hero.global_position
	for dx in [-14.0, 14.0]:
		if _ice.has(Vector2i(floori((feet.x + dx) / T), floori((feet.y + 4.0) / T))):
			return true
	for wet in get_tree().get_nodes_in_group("slippery"):
		if (wet as Area2D).overlaps_body(hero):
			return true
	return false


func cell_bottom(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * T + T / 2.0, (cell.y + 1) * T)


func _physics_process(delta: float) -> void:
	_update_shake(delta)
	hero.on_ice = _on_slippery()
	if _game_over or hero.is_dead():
		_show_game_over()
		return
	for spike in _built["spikes"]:
		if spike.overlaps_body(hero):
			hero.hurt(SPIKE_DAMAGE, spike.global_position.x)
	if hero.is_dead():
		_show_game_over()
		return
	if hero.global_position.y > Levels.ROWS * T:
		_fall_in_pit()


func _fall_in_pit() -> void:
	Game.player_hp = 0
	hero.controls_enabled = false
	Game.sfx("hurt")
	_shake = 0.3
	_show_game_over()


func _show_game_over() -> void:
	if _game_over:
		return
	_game_over = true
	hero.controls_enabled = false
	_pause.set_process_unhandled_input(false)
	add_child(GameOverOverlay.new())


## The orange terminal in a bus stop: a one-off bonus of TERMINAL_POINTS (random).
func _on_terminal(body: Node, terminal: Area2D) -> void:
	if not (body is Hero) or terminal.get_meta("used", false):
		return
	terminal.set_meta("used", true)
	var points := randi_range(TERMINAL_POINTS.x, TERMINAL_POINTS.y)
	Game.score += points
	var screen: Sprite2D = terminal.get_meta("screen")
	screen.texture = load("res://assets/xmas/terminal_used.png")
	for light in screen.get_children():
		light.queue_free()
	Game.sfx("coin", -3.0)
	Fx.burst(self, terminal.position + Vector2(0, -30), "star_06", Color(1.0, 0.6, 0.2), 18, 260.0, 0.16, 0.6)
	Fx.popup(self, terminal.position + Vector2(0, -70), "+%s" % ScoreBoard.format_score(points), Color(1.0, 0.65, 0.2), 34)


func _on_donut(body: Node, donut: Area2D) -> void:
	if not (body is Hero) or donut.is_queued_for_deletion():
		return
	Game.score += 10
	Game.sfx("score", -6.0, randf_range(0.97, 1.06))
	Fx.burst(self, donut.position, "star_06", Color(1.0, 0.85, 0.3), 10, 200.0, 0.14, 0.45)
	donut.set_deferred("monitoring", false)
	donut.queue_free()


func _on_goal(body: Node) -> void:
	if not (body is Hero) or _leaving:
		return
	_leaving = true
	hero.controls_enabled = false
	hero.cheering = true
	Game.sfx("magic")
	for i in 3:
		Fx.burst(self, hero.position + Vector2(randf_range(-60, 60), -120), "star_06",
			Color.from_hsv(randf(), 0.6, 1.0), 16, 380.0, 0.2, 0.9, 300.0)
	if _level4:
		_level4.end_of_build()
		return
	await get_tree().create_timer(1.3).timeout
	Game.level_index += 1
	# pick a hero for the next level (or the boss level, stage 1: the metro)
	Game.after_select = "level" if Game.level_index < Levels.all_levels().size() else "metro"
	Game.change("select")


func _update_shake(delta: float) -> void:
	if _shake > 0.0:
		_shake -= delta
		camera.offset = Vector2(randf_range(-7, 7), randf_range(-7, 7))
	else:
		camera.offset = Vector2.ZERO
