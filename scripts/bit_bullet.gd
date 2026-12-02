class_name BitBullet
extends Area2D
## A glowing '0' or '1' thrown by the boss. Jump the low ones, stay down for the middle ones,
## or pop them with a donut for points.

const RADIUS := 17.0
const POP_SCORE := 25
const ARENA := Rect2(-80, -80, 1440, 880)  ## gone once it leaves this

var velocity := Vector2(-340, 0)
var damage := 8
var label := "1"
var _time := 0.0


func setup(bit: String, hurt: int, move := Vector2(-340, 0)) -> void:
	label = bit
	damage = hurt
	velocity = move
	collision_layer = 8  # donuts look for layer 8, so they can pop bits
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS - 2.0
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	_time += delta
	position += velocity * delta
	queue_redraw()
	if not ARENA.has_point(position):
		queue_free()


func _draw() -> void:
	var pulse := 1.0 + sin(_time * 12.0) * 0.08
	draw_circle(Vector2.ZERO, RADIUS * 1.7 * pulse, Color(0.2, 1.0, 0.6, 0.18))
	draw_circle(Vector2.ZERO, RADIUS, Color("10291d"))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 32, Color("4dffa0"), 3.0)
	var size := Game.text_size(24)
	var width := Game.font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(Game.font, Vector2(-width / 2.0, size * 7.0 / 32.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
		Color("b4ffd6"))


func hit_by_donut(_shot: Node) -> void:
	if is_queued_for_deletion():
		return
	Game.score += POP_SCORE
	Fx.burst(get_parent(), position, "spark_05", Color(0.4, 1.0, 0.7), 8, 200.0, 0.14)
	Fx.popup(get_parent(), position + Vector2(0, -24), "+%d" % POP_SCORE, Color("b4ffd6"), 22)
	queue_free()


func _on_body(body: Node) -> void:
	if body is Hero and body.hurt(damage, global_position.x):
		queue_free()
