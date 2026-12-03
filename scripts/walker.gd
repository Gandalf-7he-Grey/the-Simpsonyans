class_name Walker
extends CharacterBody2D
## A patrolling enemy. Turns at walls and ledges, can be stomped or hit with snowballs.
## Kinds (KINDS):
## * Snowy Street: "bin" (an angry recycling bin), "cart_guy" (a scruffy guy pushing a shopping
##   cart - slow but sturdy) and "niva" / "niva_black" (a small 3-door 4x4, white or black: fast, hits hard, takes 3 hits; stomping it
##   only bounces you off the roof and dents it once, a big rolling snowball wrecks it). The car
##   drives back and forth within a short stretch ("patrol"), so it never waits at a pit edge -
##   the same goes for the mall's spitters and cleaners.
## * Christmas Mall: "aper" (the sunglasses guy - he spits water at you when you are in range) and
##   "cleaner" (a mall cleaner who leaves slippery wet-floor puddles behind).
##   "scrubber" (a ride-on floor-scrubbing machine with a cleaner driving it: like the car it
##   takes 3 hits and a stomp only dents it, and it leaves slippery wet floor behind).
## * Level 4 (the station): "robot" - an AI combat robot. Like the spitter it stops, turns and fires
##   at you in range - red laser bolts, dead straight ("laser") - and it takes 2 hits.
## * Flying ("flies"): "pigeon" - flaps back and forth within its patrol stretch, bobbing up and
##   down, through walls and platforms (no gravity). Stomp it or hit it with a snowball.

signal defeated(points: int)

const SPEED := 120.0
const CONTACT_DAMAGE := 14
## Per kind: body height (px, also the stomp line), width, sprite scale and behaviour. Pixel-art
## kinds use 0.8 like the heroes, so all characters share one pixel size.
const KINDS := {
	"aper": {"height": 58.0, "scale": 0.8, "smokes": true, "spits": true, "patrol": 120.0},
	"bin": {"height": 62.0, "scale": 0.8},
	"cart_guy": {"height": 70.0, "width": 84.0, "scale": 0.8, "speed": 70.0, "damage": 12, "hp": 2},
	"niva": {"height": 66.0, "width": 146.0, "scale": 0.8, "speed": 230.0, "damage": 22, "hp": 3,
		"stomp_kills": false, "honks": true, "patrol": 150.0},
	"niva_black": {"height": 66.0, "width": 146.0, "scale": 0.8, "speed": 230.0, "damage": 22, "hp": 3,
		"stomp_kills": false, "honks": true, "patrol": 150.0},
	"cleaner": {"height": 70.0, "scale": 0.8, "speed": 85.0, "damage": 12, "puddles": true, "patrol": 110.0},
	"scrubber": {"height": 70.0, "width": 118.0, "scale": 0.8, "speed": 150.0, "damage": 18, "hp": 3,
		"stomp_kills": false, "puddles": true, "patrol": 150.0},
	"robot": {"height": 86.0, "scale": 0.8, "speed": 95.0, "damage": 16, "hp": 2, "spits": true,
		"laser": true, "mouth": Vector2(-34, -50), "patrol": 160.0},
	"pigeon": {"height": 36.0, "width": 56.0, "scale": 0.8, "speed": 110.0, "damage": 10, "flies": true,
		"patrol": 170.0},
}
const BOB := 26.0  ## flyers: up/down swing (px)...
const BOB_SPEED := 3.2  ## ...and its speed (radians per second)
const DEFAULT_KIND := {"height": 40.0, "scale": 1.0}
const SMOKE_EVERY := 1.6
const CIGARETTE_TIP := Vector2(-31, -47)  ## facing left; mirrored when walking right
const SPIT_EVERY := 2.8
const SPIT_RANGE := 520.0  ## horizontal distance the spitter notices the hero at
const SPIT_HEIGHT := 110.0  ## ...and how far above / below
const SPIT_POSE := 0.5  ## he stops and holds the spitting face this long
const SPIT_DAMAGE := 8
const MOUTH := Vector2(-22, -44)  ## facing left (kinds can set their own "mouth")
const LASER_SPEED := 640.0
const PUDDLE_EVERY := 3.4
const HONK_EVERY := Vector2(2.5, 5.0)
const STOMP_REACH := 16.0  ## the hitbox reaches this far above the enemy and past each side: easier stomps
const HERO_HALF_W := 20.0  ## half the hero's body width (Hero's 40 px box)
const AFK_KEEP_AWAY := 90.0  ## an AFK hero (Hero.afk_safe) is never walked closer than this

var alive := true
var target: Hero  ## the hero (set by the level): the spitter aims at him, the car honks at him
var _info: Dictionary
var _direction := -1
var _speed := SPEED
var _hp := 1
var _max_hp := 1
var _half_w := 23.0
var _home_x := INF  ## where it started; kinds with "patrol" stay within that many px of it
var _frames: Array[Texture2D] = []
var _spit_texture: Texture2D
var _anim := 0.0
var _height := 40.0
var _smoke_timer := 0.0
var _spit_timer := 0.0
var _pose := 0.0
var _puddle_timer := 0.0
var _honk_timer := 0.0
var _fly_time := 0.0
var _sprite: Sprite2D
var _ledge: RayCast2D
var _hitbox: Area2D


func setup(kind: String) -> void:
	_info = KINDS.get(kind, DEFAULT_KIND)
	_height = _info["height"]
	var width: float = _info.get("width", 46.0)
	_half_w = width / 2.0
	_speed = _info.get("speed", SPEED)
	_max_hp = _info.get("hp", 1)
	_hp = _max_hp
	_smoke_timer = randf() * SMOKE_EVERY
	_spit_timer = randf_range(1.0, SPIT_EVERY)
	_puddle_timer = randf_range(0.8, PUDDLE_EVERY)
	_honk_timer = randf_range(HONK_EVERY.x, HONK_EVERY.y)
	collision_layer = 4
	collision_mask = 0 if _info.get("flies", false) else 1  # flyers pass through everything
	_fly_time = randf() * TAU
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, _height)
	shape.shape = rect
	shape.position = Vector2(0, -_height / 2.0)
	add_child(shape)
	_frames = [load("res://assets/enemies/%s_walk_a_pixel.png" % kind), load("res://assets/enemies/%s_walk_b_pixel.png" % kind)]
	if _info.get("spits", false):
		_spit_texture = load("res://assets/enemies/%s_spit_pixel.png" % kind)
	_sprite = Sprite2D.new()
	_sprite.texture = _frames[0]
	_sprite.scale = Vector2.ONE * _info["scale"]
	_sprite.offset = Vector2(0, -_frames[0].get_height() / 2.0 + 2.0)  # feet on the ground
	add_child(_sprite)
	_ledge = RayCast2D.new()
	_ledge.position = Vector2(_direction * (_half_w + 3.0), -4)
	_ledge.target_position = Vector2(0, 30)
	_ledge.collision_mask = 1
	add_child(_ledge)
	_hitbox = Area2D.new()
	_hitbox.collision_layer = 8
	_hitbox.collision_mask = 2
	var box := CollisionShape2D.new()
	var box_rect := RectangleShape2D.new()
	box_rect.size = Vector2(width + 2.0 * STOMP_REACH, _height + STOMP_REACH)
	box.shape = box_rect
	box.position = Vector2(0, -(_height + STOMP_REACH) / 2.0)
	_hitbox.add_child(box)
	add_child(_hitbox)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_pose = maxf(0.0, _pose - delta)
	velocity.x = 0.0 if _pose > 0.0 else _direction * _speed
	if _info.get("flies", false):  # no gravity: a gentle sine bob instead
		_fly_time += delta
		velocity.y = BOB * BOB_SPEED * cos(_fly_time * BOB_SPEED)
	else:
		velocity.y = minf(velocity.y + Hero.GRAVITY * delta, Hero.MAX_FALL)
	move_and_slide()
	_ledge.force_raycast_update()  # check the edge where we are now, not where we were a step ago
	if _home_x == INF:
		_home_x = global_position.x
	var patrol: float = _info.get("patrol", 0.0)
	var too_far := patrol > 0.0 and (global_position.x - _home_x) * _direction > patrol
	if _pose <= 0.0 and (is_on_wall() or too_far or (is_on_floor() and not _ledge.is_colliding()) or _afk_ahead()):
		_turn()
	_anim += delta * (6.0 if _speed < 200.0 else 10.0)
	_sprite.texture = _spit_texture if _pose > 0.0 and _spit_texture else _frames[int(_anim) % 2]
	_sprite.flip_h = _direction > 0
	if _info.get("smokes", false):
		_puff(delta)
	if _info.get("spits", false):
		_spit(delta)
	if _info.get("puddles", false):
		_puddles(delta)
	if _info.get("honks", false):
		_honk(delta)
	for body in _hitbox.get_overlapping_bodies():
		if body is Hero:
			_touch(body)


## A little cigarette smoke now and then.
func _puff(delta: float) -> void:
	_smoke_timer -= delta
	if _smoke_timer > 0.0:
		return
	_smoke_timer = SMOKE_EVERY
	var tip := Vector2(CIGARETTE_TIP.x * -_direction, CIGARETTE_TIP.y)
	Fx.burst(get_parent(), global_position + tip, "smoke_04", Color(1, 1, 1, 0.55), 3, 30.0, 0.1, 1.1, -70.0)


## The sunglasses guy: when the hero is in range and at about his height, he turns, stops and spits
## two gobs of water at him.
func _spit(delta: float) -> void:
	_spit_timer -= delta
	if _spit_timer > 0.0 or target == null or target.is_dead():
		return
	var to := target.global_position - global_position
	if absf(to.x) > SPIT_RANGE or absf(to.y) > SPIT_HEIGHT:
		_spit_timer = 0.3
		return
	_spit_timer = SPIT_EVERY * randf_range(0.85, 1.2)
	_direction = -1 if to.x < 0.0 else 1
	_ledge.position.x = _direction * (_half_w + 3.0)
	_pose = SPIT_POSE
	var at: Vector2 = _info.get("mouth", MOUTH)
	var mouth := global_position + Vector2(at.x * -_direction, at.y)
	if _info.get("laser", false):
		get_parent().add_child(WaterDrop.make(mouth, _direction, LASER_SPEED, SPIT_DAMAGE, true))
		Game.sfx("blast", -12.0, 1.8)
		Fx.burst(get_parent(), mouth, "circle_05", Color(1.0, 0.4, 0.3), 5, 90.0, 0.06, 0.25)
		if randf() < 0.35:
			Fx.popup(get_parent(), global_position + Vector2(-60, -130), "TARGET ACQUIRED", Color(1.0, 0.3, 0.25), 16)
		return
	for k in 2:
		get_parent().add_child(WaterDrop.make(mouth + Vector2(0, k * 6), _direction, 380.0 + k * 90.0, SPIT_DAMAGE))
	Game.sfx("snow_throw", -5.0, 1.6)
	Fx.burst(get_parent(), mouth, "circle_05", Color(0.6, 0.85, 1.0), 5, 90.0, 0.06, 0.3, 200.0)


## The cleaner leaves a slippery wet-floor puddle (with a caution sign) behind him.
func _puddles(delta: float) -> void:
	_puddle_timer -= delta
	if _puddle_timer > 0.0 or not is_on_floor():
		return
	_puddle_timer = PUDDLE_EVERY
	get_parent().add_child(WetFloor.make(global_position + Vector2(-_direction * 34.0, 0)))


func _honk(delta: float) -> void:
	_honk_timer -= delta
	if _honk_timer > 0.0:
		return
	_honk_timer = randf_range(HONK_EVERY.x, HONK_EVERY.y)
	if target and absf(target.global_position.x - global_position.x) < 700.0:
		Game.sfx("honk", -9.0, randf_range(0.9, 1.1))


## Level 1 before the player's first key press: an idle hero just ahead makes it turn back.
func _afk_ahead() -> bool:
	if target == null or not target.afk_safe:
		return false
	var to := target.global_position - global_position
	return to.x * _direction > 0.0 and absf(to.x) < _half_w + AFK_KEEP_AWAY and absf(to.y) < 120.0


func _turn() -> void:
	_direction = -_direction
	_ledge.position.x = _direction * (_half_w + 3.0)
	_ledge.force_raycast_update()


func _touch(hero: Hero) -> void:
	var enemy_top := global_position.y - _height
	if hero.is_stomping(enemy_top):
		hero.bounce()
		if _info.get("stomp_kills", true):
			_die(50)
		else:
			_damage(1, 50)  # the car: you bounce off the roof and dent it
	elif _in_body_reach(hero) and not hero.is_descending_toward_enemy(enemy_top) \
			and not hero.is_stomp_contact_protected():
		hero.hurt(_info.get("damage", CONTACT_DAMAGE), global_position.x)


## The extra STOMP_REACH margin only helps stomps: it hurts only when the hero touches the real body.
func _in_body_reach(hero: Hero) -> bool:
	return absf(hero.global_position.x - global_position.x) < _half_w + HERO_HALF_W \
		and hero.global_position.y > global_position.y - _height


func hit_by_donut(shot: Node) -> void:
	var amount: int = shot.enemy_power if "enemy_power" in shot else (shot.power if "power" in shot else 1)
	_damage(Game.dev_hit(shot is BigSnowball, amount), 25)


## Sturdy kinds take several hits: a white flash for each one, then down.
func _damage(amount: int, points: int) -> void:
	if not alive:
		return
	_hp -= amount
	if _hp <= 0:
		_die(points * _max_hp)
		return
	Game.sfx("bump", -6.0, 1.4)
	_sprite.modulate = Color(3, 3, 3)
	create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.2)


func _die(points: int) -> void:
	if not alive:
		return
	alive = false
	_hitbox.set_deferred("monitoring", false)
	_hitbox.set_deferred("monitorable", false)
	collision_layer = 0
	Game.sfx("bump", -3.0)
	Fx.burst(get_parent(), global_position + Vector2(0, -_height / 2.0), "star_06", Color(1, 0.9, 0.3), 10, 240.0, 0.16)
	if _max_hp > 2:  # the car goes out in a puff of smoke
		Fx.burst(get_parent(), global_position + Vector2(0, -_height / 2.0), "smoke_04", Color(0.5, 0.5, 0.55, 0.8), 12, 160.0, 0.35, 0.9, -60.0)
	defeated.emit(points)
	var tween := create_tween()
	tween.tween_property(_sprite, "scale", Vector2(1.3, 0.25) * _info["scale"], 0.12)
	tween.tween_property(_sprite, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)
