class_name BigSnowball
extends CharacterBody2D
## The charged snowball (hold throw for Hero.CHARGE_TIME seconds). It never flies: it ROLLS along
## the ground in the throw direction, and gravity pulls it off the edge when the ground ends. It
## plows through enemies and bits, and bursts on a wall or when it slams into the boss (worth
## POWER normal hits).

const RADIUS := 38.0
const ROLL_SPEED := 430.0
const GRAVITY := 2600.0
const MAX_FALL := 1500.0
const POWER := 4
const LIFETIME := 7.0
const DUST_EVERY := 0.12

var direction := 1
var power := POWER
var _life := LIFETIME
var _dust := 0.0
var _stuck := 0
var _sprite: Sprite2D
var _hitbox: Area2D
var _hit := {}  ## every target is hit only once


func setup(dir: int) -> void:
	direction = dir
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 12.0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/snowball_big.png")
	_sprite.scale = Vector2.ONE * sprite_scale(RADIUS)
	add_child(_sprite)
	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 8
	var hit_shape := CollisionShape2D.new()
	var hit_circle := CircleShape2D.new()
	hit_circle.radius = RADIUS + 4.0
	hit_shape.shape = hit_circle
	_hitbox.add_child(hit_shape)
	add_child(_hitbox)
	_hitbox.area_entered.connect(_on_area)


## Sprite scale that draws snowball_big.png (88 px, 2 px of outline each side) at this radius.
static func sprite_scale(radius: float) -> float:
	return (radius * 2.0 + 8.0) / 88.0


func _physics_process(delta: float) -> void:
	velocity.x = direction * ROLL_SPEED
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	move_and_slide()
	_sprite.rotation += direction * ROLL_SPEED / RADIUS * delta
	# a wall stops it: burst (two frames in a row, so tile seams don't count)
	_stuck = _stuck + 1 if is_on_wall() and absf(get_real_velocity().x) < ROLL_SPEED * 0.3 else 0
	if _stuck >= 2:
		burst()
		return
	if is_on_floor():
		_dust -= delta
		if _dust <= 0.0:
			_dust = DUST_EVERY
			Fx.burst(get_parent(), global_position + Vector2(-direction * RADIUS * 0.6, RADIUS - 4.0), "circle_05",
				Color(0.95, 0.98, 1.0, 0.8), 3, 90.0, 0.08, 0.35, 300.0)
	_life -= delta
	if _life <= 0.0 or global_position.y > Levels.ROWS * Levels.TILE + 200.0:
		queue_free()


func _on_area(area: Area2D) -> void:
	var target: Node = area if area.has_method("hit_by_donut") else area.get_parent()
	if target == null or not target.has_method("hit_by_donut") or _hit.has(target):
		return
	_hit[target] = true
	target.hit_by_donut(self)
	if target is BossRig:
		burst()


func burst() -> void:
	if is_queued_for_deletion():
		return
	Fx.burst(get_parent(), global_position, "circle_05", Color(0.93, 0.97, 1.0), 28, 420.0, 0.16, 0.7, 700.0)
	Fx.burst(get_parent(), global_position, "smoke_04", Color(1, 1, 1, 0.8), 8, 160.0, 0.3, 0.6, -40.0)
	Game.sfx("snow_hit", -1.0, 0.6)
	Game.sfx("bump", -6.0, 0.7)
	_hitbox.set_deferred("monitoring", false)
	queue_free()
