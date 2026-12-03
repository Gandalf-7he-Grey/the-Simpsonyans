extends Node2D
## Boss level, stage 2: the fight on the roof of the speeding metro train (stage 1 is the metro
## scene; you climb out of the hole the boss blasted). Mr. Antranig flies his battle cruiser and
## attacks (BossAttacks: bits, aimed fans, skewer rain, lasers when angry). Once he is down to
## `rescue_at` (320 HP) Xorowats grills him a khorovats that slowly heals him back to full
## (BossRescue). Every snowball takes 10 HP, but normal play can never win - only editing memory
## does. Metro debris (MetroDebris) rushes past: girders and lamps to jump on, some with hearts,
## and barriers sliding along the roof to jump over.

enum State { FIGHTING, VICTORY, PLAYER_DEAD }

const HEARTBEAT := 0.5
const BOSS_HOME := Vector2(995, 384)
const XORO_HOME := Vector2(640, 220)
const ROOF_Y := 640.0  ## top of the train roof (the floor of the fight)
const HERO_EXIT := Vector2(220, 600)  ## where the hero pops out of the roof hole
const HEART_EVERY := 11.0
const HEART_ROOF_XS := [180.0, 420.0, 640.0]  ## a heart lands here when no platform can carry one
const FAKE_BAR_LINE := "Ha! That bar is just a picture!"
const BAD_SHIELD_LINE := "Hey! Don't touch my XOR shield!"
const ANGRY_LINE := "Now you made me ANGRY!"
const BASE_LINES := [["boss", "You can't beat me!"], ["boss", "Is that all you've got?"],
	["boss", "Snowballs? Really?"], ["xoro", "Khorovats time!"], ["xoro", "Fresh skewers, piping hot!"]]
const HINT_LINES := [["boss", "%d HP. Nobody can change that..."], ["xoro", "Shhh! Don't mention memory scanners!"],
	["boss", "Please don't poke my numbers!"]]
const SHIELD_LINES := [["xoro", "My shield code changes every blink!"], ["boss", "Xorowats guards my HP. All XOR-ed!"]]

var state := State.FIGHTING
var time := 0.0
var health: BossHealth
var hero: Hero
var boss: BossRig
var xoro: Node2D
var _ui: BossUi
var _pause: PauseOverlay
var _attacks: BossAttacks
var _rescue: BossRescue
var _heart: HeartPickup
var _hero_hit := 10
var _debris: MetroDebris
var _lines: Array = []
var _rng := RandomNumberGenerator.new()
var _beat_timer := 0.0
var _taunt_timer := 2.5
var _heart_timer := 6.0
var _end_time := 0.0
var _leaving := false


static func speech_lines(edition: Edition) -> Array:
	var lines := BASE_LINES.duplicate()
	if edition.hints:
		for line in HINT_LINES:
			lines.append([line[0], line[1] % edition.boss_max_hp if line[1].contains("%d") else line[1]])
	if edition.show_shield_code:
		lines.append_array(SHIELD_LINES)
	return lines


func _ready() -> void:
	Game.play_music("boss", -7.0)
	Game.set_checkpoint("boss")
	_rng.randomize()
	health = Game.boss_health
	health.reset()  # same object on every retry: scanner addresses stay valid
	_hero_hit = Game.hero.get("boss_hit", Game.edition.player_damage)
	Game.damage_points = _hero_hit  # the memory-editable damage number starts at this hero's hit
	Game.player_hp = Game.hero["max_hp"]
	_lines = speech_lines(Game.edition)
	_build_train()
	boss = BossRig.new()
	boss.position = BOSS_HOME
	add_child(boss)
	boss.donut_hit.connect(_on_donut_hit)
	xoro = BossRig.make_xorowats()
	xoro.position = XORO_HOME
	add_child(xoro)
	hero = Hero.new()
	hero.setup(Game.hero)
	hero.position = HERO_EXIT
	add_child(hero)
	hero.velocity = Vector2(0, -820)  # climbing out of the hole in the roof
	_debris = MetroDebris.new()
	add_child(_debris)
	_debris.setup(hero, Game.edition.bullet_damage)
	_rescue = BossRescue.new()
	add_child(_rescue)
	_rescue.setup(health, boss, xoro, _say)
	_attacks = BossAttacks.new()
	add_child(_attacks)
	_attacks.setup(self, boss, hero, _rng)
	_attacks.angry_changed.connect(_on_angry)
	_ui = BossUi.new()
	add_child(_ui)
	_pause = PauseOverlay.new()
	add_child(_pause)


func displayed_shield_code() -> int:
	return health.shield_code()


func _physics_process(delta: float) -> void:
	if state == State.PLAYER_DEAD and health.is_defeated():
		_win()  # a memory edit still counts after the K.O.
	if state != State.FIGHTING:
		_end_time += delta
		if state == State.VICTORY and _end_time > 1.6 and not _leaving:
			_leaving = true
			Game.change("victory")
		return
	time += delta
	boss.position = BOSS_HOME + Vector2(sin(time * 0.9) * 14.0, sin(time * 1.7) * 10.0)
	xoro.position = XORO_HOME + Vector2(sin(time * 1.1) * 70.0, sin(time * 2.0) * 10.0)
	_attacks.tick(delta, health)
	boss.set_attacking(_attacks.posing)
	_anti_cheat(delta)
	_chatter(delta)
	_hearts(delta)
	if boss.hurtbox.overlaps_body(hero):
		hero.hurt(Game.edition.bullet_damage, boss.position.x)
	if health.is_defeated():
		_win()
	elif hero.is_dead():
		_lose()
	elif not _rescue.is_active() and health.hp() <= Game.edition.rescue_at:
		_rescue.start()


func _process(_delta: float) -> void:
	_ui.refresh(health, Game.edition, boss.position, xoro.position)


## Damage to the boss: the hero's own hit (big rolling snowballs: the hero's big hit). The intermediate
## edition caps the memory-editable damage number at the hero's normal hit, so editing it cannot win.
static func boss_damage(points: int, power: int, chosen: Dictionary, edition: Edition) -> int:
	var hit: int = chosen.get("boss_hit", edition.player_damage)
	var base := maxi(0, points)
	if edition.damage_cap >= 0:
		base = mini(base, hit)
	if power > 1:
		return roundi(base * float(chosen.get("boss_big_hit", hit * power)) / float(hit))
	return base


func _on_donut_hit(power := 1) -> void:
	if state != State.FIGHTING:
		return
	if _rescue.is_active():  # Xorowats' rescue shields him: normal play can never finish him off
		boss.flash(Color("6dff8e"))
		Fx.popup(self, boss.head_position() + Vector2(-120, 0), "SHIELD", Color("6dff8e"), 28)
		return
	var damage := Game.dev_hit(power > 1, boss_damage(Game.damage_points, power, Game.hero, Game.edition))
	health.damage(damage)
	Game.score += damage  # every point of boss HP knocked off is a point of score
	boss.flash()
	Game.sfx("boss_hit", -6.0, _rng.randf_range(0.9, 1.1))
	Fx.popup(self, boss.head_position() + Vector2(-120, 0), "-%d" % damage, Color.WHITE, 34)


func _on_angry(on: bool) -> void:
	if on and state == State.FIGHTING and not _rescue.is_active():
		_say("boss", ANGRY_LINE, 2.2)
		Game.sfx("tamper", -6.0, 0.8)


## Every HEART_EVERY seconds a heart rides in on a debris platform (jump for it!) or, when none is
## coming, lands on the roof.
func _hearts(delta: float) -> void:
	_heart_timer -= delta
	if _heart_timer > 0.0 or is_instance_valid(_heart):
		return
	_heart_timer = HEART_EVERY
	if _debris.carry_heart():
		return
	_heart = HeartPickup.make(Vector2(HEART_ROOF_XS[_rng.randi() % HEART_ROOF_XS.size()], ROOF_Y - 44.0))
	add_child(_heart)


## The roof of the moving train: night scenery rushing past, the roof sprite, its collision, walls
## at the screen edges and the rumble of the wheels.
func _build_train() -> void:
	Backdrop.add_train_view(self)
	var mood := CanvasModulate.new()
	mood.color = Color(0.82, 0.86, 1.0)
	add_child(mood)
	Backdrop._parallax(self, "res://assets/metro/track.png", Vector2.ONE, Vector2(0, 688), 0.0, 1024.0, -1100.0, -16)
	var roof := Sprite2D.new()
	roof.texture = load("res://assets/metro/train_roof.png")
	roof.centered = false
	roof.position = Vector2(0, ROOF_Y)
	roof.z_index = -2
	add_child(roof)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	add_child(body)
	for rect in [Rect2(-200, ROOF_Y, 1680, 200), Rect2(-60, -400, 60, 1200), Rect2(1280, -400, 60, 1200)]:
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		shape.position = rect.position + rect.size / 2.0
		body.add_child(shape)
	var smoke := CPUParticles2D.new()  # the hole you climbed out of is still smoking
	smoke.texture = load("res://assets/particles/smoke_04.png")
	smoke.position = Vector2(HERO_EXIT.x, ROOF_Y)
	smoke.amount = 8
	smoke.lifetime = 1.4
	smoke.direction = Vector2(-0.3, -1)
	smoke.gravity = Vector2(-260, -30)
	smoke.initial_velocity_min = 40.0
	smoke.initial_velocity_max = 80.0
	smoke.scale_amount_min = 0.2
	smoke.scale_amount_max = 0.4
	smoke.color = Color(0.6, 0.6, 0.65, 0.45)
	smoke.z_index = -3
	add_child(smoke)
	var rumble := AudioStreamPlayer.new()
	var loop: AudioStreamOggVorbis = load("res://assets/sfx/train.ogg")
	loop.loop = true
	rumble.stream = loop
	rumble.volume_db = -15.0
	add_child(rumble)
	rumble.play()


func _anti_cheat(delta: float) -> void:
	_beat_timer += delta
	if _beat_timer < HEARTBEAT:
		return
	_beat_timer -= HEARTBEAT
	match health.heartbeat():
		BossHealth.Integrity.FAKE_BAR:
			_say("xoro", FAKE_BAR_LINE, 3.0)
			Game.sfx("glitch")
		BossHealth.Integrity.BAD_SHIELD:
			_say("xoro", BAD_SHIELD_LINE, 3.0)
			Game.sfx("tamper")


func _chatter(delta: float) -> void:
	_taunt_timer -= delta
	if _taunt_timer <= 0.0 and not _ui.is_speaking() and not _rescue.is_active():
		_taunt_timer = _rng.randf_range(4.0, 6.5)
		var line: Array = _lines[_rng.randi() % _lines.size()]
		_say(line[0], line[1], 2.8)


func _say(who: String, text: String, seconds: float) -> void:
	_ui.say(who, text, seconds)


func _win() -> void:
	state = State.VICTORY
	_rescue.cancel()
	boss.defeated = true
	hero.controls_enabled = false
	hero.cheering = true
	_ui.big_text("K.O.!", Color("ffd93b"), "")
	for i in 5:
		Fx.burst(self, boss.position + Vector2(randf_range(-80, 80), randf_range(-100, 60)), "star_06",
			Color.from_hsv(randf(), 0.7, 1.0), 18, 420.0, 0.22, 1.0, 400.0)
	Game.sfx("ko")


func _lose() -> void:
	state = State.PLAYER_DEAD
	_rescue.cancel()
	hero.controls_enabled = false
	_pause.set_process_unhandled_input(false)
	add_child(GameOverOverlay.new())
	Game.sfx("ko", 0.0, 0.8)

