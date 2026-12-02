class_name SnowballShot
extends Area2D
## A thrown snowball. Hits anything whose parent has `hit_by_donut(shot)` (the hit API kept its
## old name from when the hero threw donuts); bursts into snow on walls and targets.

const SPEED := 780.0
const LIFETIME := 1.6

var direction := 1
var power := 1  ## damage multiplier against the boss (BigSnowball uses more)
var enemy_power := 1  ## hits against ordinary enemies: the hero's strength
var _life := LIFETIME


func setup(dir: int) -> void:
	direction = dir
	collision_layer = 0
	collision_mask = 1 | 8
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 13.0
	shape.shape = circle
	add_child(shape)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/snowball.png")
	sprite.scale = Vector2(0.75, 0.75)
	add_child(sprite)
	body_entered.connect(func(_body: Node) -> void: pop())
	area_entered.connect(_on_area)


func _physics_process(delta: float) -> void:
	position.x += direction * SPEED * delta
	rotation += direction * 10.0 * delta
	_life -= delta
	if _life <= 0.0:
		queue_free()


func _on_area(area: Area2D) -> void:
	# a bit bullet is its own target; hurtboxes report to their owner (boss, enemy)
	var target: Node = area if area.has_method("hit_by_donut") else area.get_parent()
	if target and target.has_method("hit_by_donut"):
		target.hit_by_donut(self)
		pop()


func pop() -> void:
	if is_queued_for_deletion():
		return
	Fx.burst(get_parent(), position, "circle_05", Color(0.93, 0.97, 1.0), 10, 200.0, 0.1, 0.45, 600.0)
	Game.sfx("snow_hit", -7.0, randf_range(0.9, 1.15))
	set_deferred("monitoring", false)
	queue_free()
