class_name Skewer
extends Area2D
## A khorovats skewer from Xorowats: a warning marker on the ground, then it drops.

const FALL_SPEED := 760.0
const FLOOR_Y := 640.0

var damage := 12
var _warn := 0.9
var _marker: Label
var _sprite: Sprite2D
var _falling := false


func setup(x: float, warn: float, hurt: int) -> void:
	damage = hurt
	_warn = warn
	position = Vector2(x, -80)
	collision_layer = 0
	collision_mask = 2
	monitoring = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 100)
	shape.shape = rect
	add_child(shape)
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/skewer.png")
	add_child(_sprite)
	_marker = Game.make_label("!", 44, Color("ff4d4d"), 10)
	_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_marker.size = Vector2(60, 50)
	_marker.position = Vector2(-30, FLOOR_Y - 54 - position.y)
	add_child(_marker)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	if not _falling:
		_warn -= delta
		_marker.modulate.a = 0.4 + 0.6 * absf(sin(_warn * 14.0))
		if _warn <= 0.0:
			_falling = true
			monitoring = true
			_marker.queue_free()
		return
	position.y += FALL_SPEED * delta
	if position.y > FLOOR_Y - 50.0:
		set_physics_process(false)
		set_deferred("monitoring", false)
		Fx.dust(get_parent(), Vector2(position.x, FLOOR_Y))
		var tween := create_tween()
		tween.tween_interval(0.3)
		tween.tween_property(self, "modulate:a", 0.0, 0.3)
		tween.tween_callback(queue_free)


func _on_body(body: Node) -> void:
	if body is Hero and body.hurt(damage, global_position.x):
		queue_free()
