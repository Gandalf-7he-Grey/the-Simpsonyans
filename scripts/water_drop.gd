class_name WaterDrop
extends Area2D
## A gob of water spat by the sunglasses guy in the mall: flies nearly straight (drooping a little),
## hurts the hero and splashes on walls and floors. A robot's laser bolt (Level 4) reuses it: dead
## straight, red.

const LIFETIME := 1.5
const GRAVITY := 240.0

var velocity := Vector2.ZERO
var damage := 8
var fall := GRAVITY  ## downward pull (0 for a laser bolt)
var splash := Color(0.55, 0.8, 1.0, 0.9)
var _life := LIFETIME
var _sprite: Sprite2D


static func make(at: Vector2, dir_x: int, speed: float, hurt: int, laser := false) -> WaterDrop:
	var drop := WaterDrop.new()
	drop.position = at
	drop.velocity = Vector2(dir_x * speed, 0.0 if laser else -30.0)
	if laser:
		drop.fall = 0.0
		drop.splash = Color(1.0, 0.3, 0.25, 0.9)
	drop.damage = hurt
	drop.collision_layer = 0
	drop.collision_mask = 1 | 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	drop.add_child(shape)
	drop._sprite = Sprite2D.new()
	drop._sprite.texture = load("res://assets/enemies/%s.png" % ("laser_bolt" if laser else "water_drop"))
	drop._sprite.flip_h = dir_x > 0
	drop._sprite.scale = Vector2(0.9, 0.9)
	drop.add_child(drop._sprite)
	drop.body_entered.connect(drop._on_body)
	return drop


func _physics_process(delta: float) -> void:
	velocity.y += fall * delta
	position += velocity * delta
	_sprite.rotation = atan2(velocity.y, absf(velocity.x)) * signf(velocity.x)
	_life -= delta
	if _life <= 0.0:
		queue_free()


func _on_body(body: Node) -> void:
	if body is Hero:
		body.hurt(damage, position.x - signf(velocity.x) * 100.0)
	_splash()


func _splash() -> void:
	if is_queued_for_deletion():
		return
	Fx.burst(get_parent(), position, "circle_05", splash, 7, 150.0, 0.07, 0.35, 500.0)
	set_deferred("monitoring", false)
	queue_free()
