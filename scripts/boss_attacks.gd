class_name BossAttacks
extends Node
## Mr. Antranig's attack patterns. Calm (HP above ANGRY_AT): bits, aimed bit fans and Xorowats'
## skewer rain. Angry (HP at or below ANGRY_AT): attacks come faster and the cruiser fires side
## lasers - low ones to jump over (or dodge on a ledge), high ones to get down to the ground for.

signal angry_changed(on: bool)

const ANGRY_AT := 600
const ANGRY_SPEED := 0.7  ## attack interval multiplier while angry
const POSE_TIME := 0.6
const BULLET_HEIGHTS := [604.0, 515.0, 400.0]  # jump it / stay low / get off the ledge
const LASER_LOW := 600.0  ## hits a hero standing on the ground
const LASER_HIGH := 420.0  ## hits a hero on the low ledge or mid-jump
const CANNON_OFFSET := -250.0  ## the left turret's cannon
const FAN_BITS := 5
const FAN_SPREAD := 0.18  ## radians between fan bits
const FAN_SPEED := 300.0
const CALM := {"bits1": 40, "bits3": 25, "fan": 20, "skewers": 15}
const ANGRY := {"bits3": 20, "fan": 25, "skewers": 20, "laser_low": 20, "laser_high": 15}

var angry := false
var posing := false  ## the boss shows his attack face
var _scene: Node2D
var _boss: BossRig
var _hero: Hero
var _rng: RandomNumberGenerator
var _timer := 1.6
var _pose := 0.0


func setup(scene: Node2D, boss: BossRig, hero: Hero, rng: RandomNumberGenerator) -> void:
	_scene = scene
	_boss = boss
	_hero = hero
	_rng = rng


func tick(delta: float, health: BossHealth) -> void:
	var now_angry := not health.is_defeated() and health.hp() <= ANGRY_AT
	if now_angry != angry:
		angry = now_angry
		_boss.set_angry(angry)
		angry_changed.emit(angry)
	_pose = maxf(0.0, _pose - delta)
	posing = _pose > 0.0
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = Game.edition.attack_interval * (ANGRY_SPEED if angry else 1.0) * _rng.randf_range(0.8, 1.25)
	_pose = POSE_TIME
	match _pick(ANGRY if angry else CALM):
		"bits1":
			_fire_bits(1)
		"bits3":
			_fire_bits(3)
		"fan":
			_fire_fan()
		"skewers":
			_skewer_rain()
		"laser_low":
			_laser(LASER_LOW)
		"laser_high":
			_laser(LASER_HIGH)


func _pick(weights: Dictionary) -> String:
	var total := 0
	for w in weights.values():
		total += w
	var roll := _rng.randi_range(1, total)
	for attack in weights:
		roll -= weights[attack]
		if roll <= 0:
			return attack
	return weights.keys()[0]


func _fire_bits(count: int) -> void:
	for i in count:
		var height: float = BULLET_HEIGHTS[_rng.randi() % 3] if count == 1 else BULLET_HEIGHTS[i % 3]
		_bit(Vector2(_boss.position.x - 90.0 + i * 120.0, height), Vector2(-340, 0))
	Game.sfx("throw", -8.0, 0.7)


## Five bits sprayed from the cockpit towards wherever the hero is.
func _fire_fan() -> void:
	var origin := _boss.head_position() + Vector2(-70, 60)
	var aim := (_hero.global_position + Vector2(0, -42) - origin).angle()
	for i in FAN_BITS:
		var angle := aim + (i - (FAN_BITS - 1) / 2.0) * FAN_SPREAD
		_bit(origin, Vector2.from_angle(angle) * FAN_SPEED)
	Game.sfx("throw", -6.0, 0.55)


func _bit(at: Vector2, move: Vector2) -> void:
	var bullet := BitBullet.new()
	bullet.setup("01"[_rng.randi() % 2], Game.edition.bullet_damage, move)
	bullet.position = at
	_scene.add_child(bullet)


func _skewer_rain() -> void:
	for i in 3:
		var skewer := Skewer.new()
		var x := clampf(_hero.position.x + [0.0, -170.0, 170.0][i], 40.0, 1240.0)
		skewer.setup(x, 0.9 + 0.25 * i, Game.edition.skewer_damage)
		_scene.add_child(skewer)


func _laser(y: float) -> void:
	_scene.add_child(LaserBeam.make(y, _boss.position.x + CANNON_OFFSET, Game.edition.bullet_damage + 6))
	_timer += LaserBeam.WARN_TIME  # one thing at a time: no new attack while the warning blinks
