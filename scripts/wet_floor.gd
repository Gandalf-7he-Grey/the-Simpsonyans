class_name WetFloor
extends Area2D
## A wet-floor puddle left behind by a mall cleaner, with a yellow caution sign. The hero slides on
## it like on ice (the level checks the "slippery" group). It dries up after LIFETIME seconds.

const LIFETIME := 6.0
const SIZE := Vector2(96, 18)

var _life := LIFETIME


static func make(at: Vector2) -> WetFloor:
	var wet := WetFloor.new()
	wet.position = at
	wet.collision_layer = 0
	wet.collision_mask = 2
	wet.add_to_group("slippery")
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = SIZE
	shape.shape = rect
	shape.position = Vector2(0, -SIZE.y / 2.0)
	wet.add_child(shape)
	var puddle := Sprite2D.new()
	puddle.texture = load("res://assets/enemies/puddle.png")
	puddle.scale = Vector2(0.92, 0.92)
	puddle.position = Vector2(0, -5)
	wet.add_child(puddle)
	var sign := Sprite2D.new()
	sign.texture = load("res://assets/enemies/wet_sign.png")
	sign.scale = Vector2(0.8, 0.8)
	sign.position = Vector2(-34, -20)
	wet.add_child(sign)
	wet.z_index = -1
	wet.modulate.a = 0.0
	wet.create_tween().tween_property(wet, "modulate:a", 1.0, 0.25)
	return wet


func _process(delta: float) -> void:
	_life -= delta
	if _life < 1.0:
		modulate.a = maxf(0.0, _life)  # drying up
	if _life <= 0.0:
		queue_free()
