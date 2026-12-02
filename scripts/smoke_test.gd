extends Node
## Debug-build end-to-end check (`-- --smoke`): a look-ahead bot plays both levels and the metro
## (boss level stage 1: walk forward, jump through the blasted roof), the boss must
## survive normal play, Xorowats must heal him back to full at the rescue line, then the boss HP is
## "edited in memory" and the flag screen must show the sealed flag. Prints SMOKE PASS / SMOKE FAIL
## and exits with 0 / 1.

const T := Levels.TILE
const PHASE_LIMIT := 120.0

var _phase_time := 0.0
var _scene_name := ""
var _jump_hold := 0.0
var _deaths := 0
var _boss_time := 0.0
enum Fight { THROWING, RESCUE, HACK, DONE }

const RESCUE_TIMEOUT := 12.0  ## grill + throw + slow eating

var _fight_stage := Fight.THROWING
var _rescue_wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.start_run(Game.hero)
	Game.level_index = 0
	Game.change.call_deferred("level")


func _physics_process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.name == "Level" and get_tree().paused:
		for child in scene.get_children():
			if child is GameOverOverlay:
				print("SMOKE game over in %s near column %d (%s)" % [_last_level, floori(_last_x / T), _last_cause])
				child.restart_run()
				return
	if scene.name != _scene_name or (scene.name == "Level" and scene.get_meta("seen", false) == false):
		if scene.name == "Level" and _scene_name == "Level" and scene.spec["name"] == _last_level:
			_deaths += 1
			print("SMOKE died near column %d (%s)" % [floori(_last_x / T), _last_cause])
		_scene_name = scene.name
		_phase_time = 0.0
		if scene.name == "Level":
			scene.set_meta("seen", true)
			_last_level = scene.spec["name"]
			print("SMOKE level: ", _last_level)
		else:
			print("SMOKE scene: ", scene.name)
	_phase_time += delta
	if _phase_time > PHASE_LIMIT:
		var where := ""
		if scene.name == "Level":
			var p: Vector2 = scene.hero.global_position
			where = " %s at col %d, y %d, on floor %s" % [scene.spec["name"], floori(p.x / T), int(p.y), scene.hero.is_on_floor()]
		_finish(false, "stuck in %s%s" % [scene.name, where])
		return
	match scene.name:
		"Level":
			_drive(scene, delta)
		"Metro":
			_metro(scene, delta)
		"Select":  # a hero choice between levels: keep the same hero
			_release_all()
			if _phase_time > 0.4 and not Game.changing:
				scene.confirm()
		"Boss":
			_fight(scene, delta)
		"Victory":
			_release_all()
			if _phase_time > 0.5:
				_finish(scene.flag == Game.edition.reveal_flag() and scene.flag.ends_with("}"), "flag: " + scene.flag)


var _last_level := ""
var _last_x := 0.0
var _last_cause := ""
var _last_hp := 0


func _drive(scene: Node, delta: float) -> void:
	var hero: Hero = scene.hero
	if not hero.is_dead():
		_last_x = hero.global_position.x
	if Game.player_hp < _last_hp:
		_last_cause = "hp %d->%d at col %d y %d" % [_last_hp, Game.player_hp, floori(hero.global_position.x / T), int(hero.global_position.y)]
	_last_hp = Game.player_hp
	if Game.player_hp < Game.hero["max_hp"] / 3:  # the bot can't dodge: it tests routes (pits, walls), not HP
		Game.player_hp = Game.hero["max_hp"]
		_last_hp = Game.player_hp
	var solid: Dictionary = Levels.solid_cells(scene.spec)
	var feet := hero.global_position
	var row := floori((feet.y + 4.0) / T)
	var ahead := func(dx: float) -> bool: return solid.has(Vector2i(floori((feet.x + dx) / T), row))
	var pit: bool = hero.is_on_floor() and not ahead.call(24.0) and not ahead.call(70.0)  # jump at the very edge
	if pit and row < Levels.GROUND_ROW:  # at the end of a platform: just step off if the ground below is safe
		var fall := float(Levels.GROUND_ROW * T) - feet.y
		var drift: float = hero.stats["speed"] * sqrt(2.0 * fall / Hero.GRAVITY)
		var safe := true
		for dx in range(40, int(drift) + 90, 24):
			if not solid.has(Vector2i(floori((feet.x + dx) / T), Levels.GROUND_ROW)):
				safe = false
		if safe:
			pit = false
	var wall := false  # a bus stop's side panel ahead: jump onto its roof
	for dx in [60.0, 120.0]:
		wall = wall or solid.has(Vector2i(floori((feet.x + dx) / T), row - 1))
	var spike := false
	for cell in scene.spec["spikes"]:
		var x: float = cell.x * T + 32.0
		if x - feet.x > 0.0 and x - feet.x < 110.0 and absf((cell.y + 1) * T - feet.y) < 40.0:
			spike = true
	var enemy_close := false
	var enemy_seen := false
	for node in scene.get_children():
		if node is Walker and node.alive and absf(node.global_position.y - feet.y) < 50.0:
			var dx: float = node.global_position.x - feet.x
			enemy_close = enemy_close or (dx > 0.0 and dx < 120.0)
			enemy_seen = enemy_seen or (dx > 0.0 and dx < 420.0)
	Input.action_press("right")
	if hero.is_on_floor() and (pit or spike or enemy_close or wall):
		Input.action_press("jump")
		_jump_hold = 0.3
	elif _jump_hold > 0.0:
		_jump_hold -= delta
	else:
		Input.action_release("jump")
	if enemy_seen and not Input.is_action_pressed("throw"):
		Input.action_press("throw")
	else:
		Input.action_release("throw")


## Boss level stage 1: walk to the front, wait for the boss to blast the roof, jump through the hole.
func _metro(scene: Node, delta: float) -> void:
	Input.action_release("left")
	Input.action_release("right")
	var hero: Hero = scene.hero
	Game.player_hp = Game.hero["max_hp"]
	var dx: float = scene.HOLE_X - hero.global_position.x
	if not scene.hole_open or absf(dx) > 24.0:
		Input.action_release("jump")
		if not scene.hole_open and hero.global_position.x < scene.HOLE_X - 150.0:
			Input.action_press("right")
		elif scene.hole_open:
			Input.action_press("right" if dx > 0.0 else "left")
		return
	if _jump_hold > 0.0:  # hold it, like a player would: a full-height jump up into the hole
		_jump_hold -= delta
		Input.action_press("jump")
	elif hero.is_on_floor() and not Input.is_action_pressed("jump"):
		Input.action_press("jump")
		_jump_hold = 0.35
	else:
		Input.action_release("jump")  # let go between jumps, so the next press counts


func _fight(scene: Node, delta: float) -> void:
	_release_all()
	_boss_time += delta
	if _boss_time < 6.0:  # throw donuts for a while: normal play must not win
		if int(_boss_time * 3.0) % 2 == 0:
			Input.action_press("throw")
		Game.player_hp = Game.hero["max_hp"]
		return
	var health: BossHealth = Game.boss_health
	Game.player_hp = Game.hero["max_hp"]
	match _fight_stage:
		Fight.THROWING:  # donuts hurt, but nowhere near a K.O.; then jump ahead to the rescue line
			_fight_stage = Fight.RESCUE
			print("SMOKE boss HP after normal play: %d / %d" % [health.hp(), health.max_hp])
			if health.hp() <= Game.edition.rescue_at or health.hp() >= health.max_hp:
				_finish(false, "donuts should hurt the boss but not finish him (HP %d)" % health.hp())
				return
			health.damage(health.hp() - Game.edition.rescue_at)
		Fight.RESCUE:  # Xorowats must grill and throw a khorovats; eating heals him back to full
			_rescue_wait += delta
			if health.hp() == health.max_hp:
				print("SMOKE Xorowats healed the boss back to %d after %.1f s" % [health.max_hp, _rescue_wait])
				_fight_stage = Fight.HACK
			elif _rescue_wait > RESCUE_TIMEOUT:
				_finish(false, "no khorovats rescue (boss HP %d)" % health.hp())
		Fight.HACK:
			_fight_stage = Fight.DONE
			if health is PlainHealth:
				(health as PlainHealth).current = 0  # what a memory scanner does
			else:
				(health as XorHealth).enc = (health as XorHealth).key


func _release_all() -> void:
	for action in ["left", "right", "jump", "throw"]:
		Input.action_release(action)


func _finish(ok: bool, detail: String) -> void:
	set_physics_process(false)
	print("SMOKE %s (%s, %d deaths, edition %s)" % ["PASS" if ok else "FAIL", detail, _deaths, Game.edition.key])
	get_tree().quit(0 if ok else 1)
