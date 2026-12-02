extends Node2D
## Boss level, stage 1: the Yerevan metro. You walk forward through two carriages packed with
## passengers shouting at each other while the tunnel rushes past the windows. Near the front the
## train bursts out into the snowy night, Mr. Antranig's battle cruiser and Mr. Xorowats float up
## alongside, and the blaster tears a hole in the roof. Jump up through it: the fight continues on
## top of the moving train (the boss scene).

enum State { WALKING, ARRIVAL, HOLE, ESCAPE }

const CAR_W := 1536.0
const GANGWAY_W := 48.0
const LEVEL_W := CAR_W * 2.0 + GANGWAY_W
const CAR_Y := 300.0  ## top of the carriage strips (the roof)
const FLOOR_Y := 640.0  ## where the passengers stand
## The hero walks along the front edge of the floor, in front of the crowd (still on the floor).
const HERO_FLOOR_Y := 658.0
const CEILING_Y := 368.0  ## underside of the ceiling
const START := Vector2(180, HERO_FLOOR_Y)
const CUTSCENE_X := 2300.0  ## walking past here brings the boss
const HOLE_X := 2756.0  ## centre of the hole the blaster tears in the roof
const HOLE_HALF := 70.0
const TRAIN_SPEED := 1100.0  ## px/s the tunnel and rails rush past
const BOSS_AT := Vector2(3020, 190)
const XORO_AT := Vector2(2390, 175)
## Rush hour: detailed pixel-art passengers (tools/make_metro_people.py) shown at 2x - 2-px pixels,
## close to the hero's own - in two standing rows, and nearly every bench seat taken.
const PEOPLE_SCALE := 2.0
const STANDING_VARIANTS := 14
const BACK_ROW_STEP := 64.0  ## spacing of the back row (dimmer, a little further away)
const FRONT_ROW_STEP := 100.0
const BACK_ROW_FEET := 628.0
const SEATED_FEET_Y := 638.0
const SEAT_STEP := 46.0
## Bench sections between the doors, in carriage art pixels (x 4 = world px; see make_backdrops.py).
const BENCHES := [Vector2(4, 34), Vector2(72, 130), Vector2(168, 226), Vector2(264, 322), Vector2(360, 379)]
const CROWD_FROM := 110.0
const CROWD_TO := 3040.0

var state := State.WALKING
var hero: Hero
var hole_open := false
var _camera: Camera2D
var _cam_target := -1.0
var _crowd: ShoutCrowd
var _tunnel: Parallax2D
var _boss: BossRig
var _xoro: Node2D
var _hole_sprite: Sprite2D
var _hole_shape: CollisionShape2D
var _hint: Label
var _flash: ColorRect
var _rumble: AudioStreamPlayer
var _shake := 0.0
var _time := 0.0


func _ready() -> void:
	Game.play_music("boss", -9.0)
	Game.set_checkpoint("metro")
	Backdrop.add_train_view(self, 0.6, false)  # no snow inside the tunnel (or the carriage)
	var mood := CanvasModulate.new()
	mood.color = Color(0.9, 0.9, 1.0)
	add_child(mood)
	_tunnel = Backdrop._parallax(self, "res://assets/metro/tunnel.png", Vector2.ONE, Vector2.ZERO, 1.0, 1024.0,
		-TRAIN_SPEED, -14)
	Backdrop._parallax(self, "res://assets/metro/track.png", Vector2.ONE, Vector2(0, 688), 1.0, 1024.0, -TRAIN_SPEED, -13)
	_add_sprite("res://assets/metro/car_rear.png", Vector2(0, CAR_Y), -10)
	_add_sprite("res://assets/metro/gangway.png", Vector2(CAR_W, CAR_Y), -10)
	_add_sprite("res://assets/metro/car_cab.png", Vector2(CAR_W + GANGWAY_W, CAR_Y), -10)
	_hole_sprite = _add_sprite("res://assets/metro/hole.png", Vector2(HOLE_X - 76.0, CAR_Y - 2.0), -9)
	_hole_sprite.visible = false
	_build_collision()
	_crowd = ShoutCrowd.new()
	_crowd.people = _seated_passengers() + _passengers()
	_crowd.shouts = ShoutCrowd.SHOUTS.filter(func(line: String) -> bool: return line != ShoutCrowd.DECOY)  # the decoy flag is level 1 only
	_crowd.person_texture = "res://assets/metro/people/stand_%d.png"
	_crowd.person_variants = STANDING_VARIANTS
	_crowd.person_feet = Vector2(16, 58)
	_crowd.person_scale = PEOPLE_SCALE
	_crowd.back_row_scale = PEOPLE_SCALE  # same pixel size; the back row is dimmer instead
	_crowd.seated_feet = Vector2(15, 56)
	_crowd.seated_scale = PEOPLE_SCALE
	_crowd.max_bubbles = 6
	_crowd.shout_every = Vector2(0.35, 0.8)
	_crowd.z_index = -5
	add_child(_crowd)
	hero = Hero.new()
	hero.setup(Game.hero)
	hero.position = START
	add_child(hero)
	_camera = Camera2D.new()
	_camera.limit_left = 0
	_camera.limit_right = int(LEVEL_W)
	_camera.limit_top = 0
	_camera.limit_bottom = 720
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 6.0
	_camera.position = Vector2(640, 360)
	add_child(_camera)
	_camera.make_current()
	_rumble = AudioStreamPlayer.new()
	var loop: AudioStreamOggVorbis = load("res://assets/sfx/train.ogg")
	loop.loop = true
	_rumble.stream = loop
	_rumble.volume_db = -9.0
	add_child(_rumble)
	_rumble.play()
	var hud := Hud.new()
	add_child(hud)
	hud.banner("Yerevan Metro", "Boss level  -  stage 1: get to the front!")
	var top := CanvasLayer.new()
	top.layer = 4
	add_child(top)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.size = Vector2(1280, 720)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_flash)
	add_child(PauseOverlay.new())


## Back row first (drawn behind), then the front row; a little random spacing so it looks natural.
## The same seed every time, so the carriages always look the same.
static func _passengers() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var people := []
	for row in [[BACK_ROW_STEP, BACK_ROW_FEET, true], [FRONT_ROW_STEP, FLOOR_Y, false]]:
		var x: float = CROWD_FROM + rng.randf_range(0.0, row[0])
		while x < CROWD_TO:
			if x < CAR_W - 20.0 or x > CAR_W + GANGWAY_W + 20.0:  # nobody stands in the gangway
				people.append(["person", x, row[1], row[2]])
			x += row[0] * rng.randf_range(0.75, 1.25)
	return people


## Nearly every seat on the benches is taken (same seed every time).
static func _seated_passengers() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var people := []
	for car_x in [0.0, CAR_W + GANGWAY_W]:
		for bench in BENCHES:
			var x: float = car_x + bench.x * 4.0 + SEAT_STEP / 2.0
			while x <= car_x + bench.y * 4.0 - SEAT_STEP / 2.0 + 1.0:
				if rng.randf() < 0.88:
					people.append(["seated", x, SEATED_FEET_Y])
				x += SEAT_STEP
	return people


func _passenger_near(x: float) -> int:
	var best := 0
	for i in _crowd.people.size():
		if absf(_crowd.people[i][1] - x) < absf(_crowd.people[best][1] - x):
			best = i
	return best


func _add_sprite(path: String, at: Vector2, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(path)
	sprite.centered = false
	sprite.position = at
	sprite.z_index = z
	add_child(sprite)
	return sprite


## Floor, end walls and the ceiling - the ceiling has a separate piece where the hole will be.
func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	add_child(body)
	_box(body, Rect2(-100, HERO_FLOOR_Y, LEVEL_W + 200, 80))
	_box(body, Rect2(-40, 0, 40 + 24, 720))  # rear end wall
	_box(body, Rect2(LEVEL_W - 30, 0, 80, 720))  # driver's cab wall
	_box(body, Rect2(0, CAR_Y + 30, HOLE_X - HOLE_HALF, CEILING_Y - CAR_Y - 30))
	_box(body, Rect2(HOLE_X + HOLE_HALF, CAR_Y + 30, LEVEL_W - HOLE_X - HOLE_HALF, CEILING_Y - CAR_Y - 30))
	_hole_shape = _box(body, Rect2(HOLE_X - HOLE_HALF, CAR_Y + 30, HOLE_HALF * 2.0, CEILING_Y - CAR_Y - 30))
	var trigger := Area2D.new()  # jump up into the open hole to climb out
	trigger.collision_layer = 0
	trigger.collision_mask = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(HOLE_HALF * 2.0 - 20.0, 70)
	shape.shape = rect
	shape.position = Vector2(HOLE_X, CAR_Y + 36.0)
	trigger.add_child(shape)
	trigger.body_entered.connect(_on_hole)
	add_child(trigger)


static func _box(body: StaticBody2D, rect: Rect2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.position + rect.size / 2.0
	body.add_child(shape)
	return shape


func _process(delta: float) -> void:
	_time += delta
	var x := hero.global_position.x if _cam_target < 0.0 else _cam_target
	_camera.position = Vector2(clampf(x, 640.0, LEVEL_W - 640.0), 360.0)
	_shake = maxf(0.0, _shake - delta)
	var rattle := Vector2(0, sin(_time * 31.0) * 1.2)  # the carriage rattles along the rails
	if _shake > 0.0:
		rattle += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 14.0 * _shake
	_camera.offset = rattle
	if _hint:
		_hint.position.y = CAR_Y - 110.0 + sin(_time * 6.0) * 8.0
	if state == State.WALKING and hero.global_position.x > CUTSCENE_X:
		_arrival()


## Out of the tunnel, the boss arrives, says hello and blasts the roof open.
func _arrival() -> void:
	state = State.ARRIVAL
	hero.controls_enabled = false
	_cam_target = LEVEL_W - 640.0
	Game.sfx("snow_big", -2.0, 0.7)
	_flash_screen(0.7)
	create_tween().tween_property(_tunnel, "modulate:a", 0.0, 0.5)
	_outside_snow()
	_crowd.bubble("We're outside?!", _crowd.head_of(_passenger_near(hero.global_position.x + 260.0)))
	await get_tree().create_timer(0.7).timeout
	_boss = BossRig.new()
	_boss.position = BOSS_AT + Vector2(700, -260)
	_boss.z_index = -12
	add_child(_boss)
	_xoro = BossRig.make_xorowats()
	_xoro.position = XORO_AT + Vector2(-900, -300)
	_xoro.z_index = -12
	add_child(_xoro)
	Game.sfx("magic", -4.0, 0.55)
	var tween := create_tween().set_parallel()
	tween.tween_property(_boss, "position", BOSS_AT, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_xoro, "position", XORO_AT, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(1.8).timeout
	_crowd.bubble("Going somewhere, hero?", _boss.position + Vector2(-40, -200), Color("fff3c4"))
	await get_tree().create_timer(1.8).timeout
	_crowd.bubble("Khorovats is ready, boss!", _xoro.position + Vector2(0, -150), Color("d8ffe0"))
	_boss.set_attacking(true)
	await get_tree().create_timer(0.9).timeout
	_blast()
	await get_tree().create_timer(1.2).timeout
	_boss.set_attacking(false)
	_crowd.bubble("Come up here and fight me!", _boss.position + Vector2(-40, -200), Color("fff3c4"))
	_hint = Game.make_label("JUMP UP!", 32, Color("ffe12e"), 8)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(240, 40)
	_hint.position = Vector2(HOLE_X - 120.0, CAR_Y - 110.0)
	_hint.z_index = 20
	add_child(_hint)
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(-18, 0), Vector2(18, 0), Vector2(0, -26)])
	arrow.color = Color("ffe12e")
	arrow.position = Vector2(120, 60)
	_hint.add_child(arrow)
	hero.controls_enabled = true
	state = State.HOLE


## The blaster shot: a beam from the left turret to the roof, an explosion, and the hole.
func _blast() -> void:
	var from := _boss.position + Vector2(-200, 64)
	var to := Vector2(HOLE_X, CAR_Y + 10.0)
	for layer in [[26.0, Color(1.0, 0.45, 0.2, 0.85)], [9.0, Color(1.0, 0.95, 0.8)]]:
		var beam := Line2D.new()
		beam.points = PackedVector2Array([from, to])
		beam.width = layer[0]
		beam.default_color = layer[1]
		beam.begin_cap_mode = Line2D.LINE_CAP_ROUND
		beam.end_cap_mode = Line2D.LINE_CAP_ROUND
		beam.z_index = 15
		add_child(beam)
		var fade := beam.create_tween()
		fade.tween_interval(0.25)
		fade.tween_property(beam, "modulate:a", 0.0, 0.3)
		fade.tween_callback(beam.queue_free)
	Game.sfx("blast", 0.0)
	_shake = 0.6
	_flash_screen(0.5)
	Fx.burst(self, to, "spark_05", Color(1.0, 0.6, 0.25), 36, 520.0, 0.18, 0.8, 900.0)
	Fx.burst(self, to + Vector2(0, 30), "smoke_04", Color(0.5, 0.5, 0.55, 0.8), 14, 140.0, 0.4, 1.2, -80.0)
	_hole_sprite.visible = true
	_hole_shape.set_deferred("disabled", true)
	hole_open = true
	var smoke := CPUParticles2D.new()  # the hole keeps smoking
	smoke.texture = load("res://assets/particles/smoke_04.png")
	smoke.position = Vector2(HOLE_X, CAR_Y)
	smoke.amount = 10
	smoke.lifetime = 1.6
	smoke.direction = Vector2(-0.4, -1)
	smoke.spread = 25.0
	smoke.gravity = Vector2(-220, -40)
	smoke.initial_velocity_min = 40.0
	smoke.initial_velocity_max = 90.0
	smoke.scale_amount_min = 0.25
	smoke.scale_amount_max = 0.5
	smoke.color = Color(0.6, 0.6, 0.65, 0.5)
	smoke.z_index = -8
	add_child(smoke)
	for line in ["AAAH!!", "Vay es ova?!", "#@!"]:
		_crowd.shout_somebody(line)


func _on_hole(body: Node) -> void:
	if body != hero or not hole_open or state == State.ESCAPE:
		return
	state = State.ESCAPE
	hero.controls_enabled = false
	hero.velocity.y = -1200.0
	Game.sfx("jump", -2.0, 0.8)
	_flash_screen(0.4)
	await get_tree().create_timer(0.3).timeout
	Game.change("boss")


## Snow streaming past outside: behind the carriage, so it shows through the windows and above
## the roof but never falls inside. It rides along with the camera.
func _outside_snow() -> void:
	var snow := CPUParticles2D.new()
	snow.texture = load("res://assets/particles/circle_05.png")
	snow.amount = 220
	snow.lifetime = 2.6
	snow.preprocess = 2.6
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.emission_rect_extents = Vector2(700, 360)
	snow.position = Vector2(500, 0)
	snow.direction = Vector2(-1, 0.25)
	snow.spread = 6.0
	snow.gravity = Vector2(0, 40)
	snow.initial_velocity_min = 380.0
	snow.initial_velocity_max = 720.0
	snow.scale_amount_min = 0.04
	snow.scale_amount_max = 0.12
	snow.color = Color(1, 1, 1, 0.9)
	snow.z_index = -11
	_camera.add_child(snow)


func _flash_screen(alpha: float) -> void:
	_flash.color.a = alpha
	create_tween().tween_property(_flash, "color:a", 0.0, 0.45)
