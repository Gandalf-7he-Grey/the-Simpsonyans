class_name MovingPlatform
extends AnimatableBody2D
## A one-way platform that glides back and forth with an eased motion; the hero rides along.

const T := Levels.TILE

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _period := 4.0
var _time := 0.0


## `from`/`to` are the top-left corners of the two end positions; `period` is one full round trip.
static func make(theme: String, tiles: int, from: Vector2, to: Vector2, period: float) -> MovingPlatform:
	var platform := MovingPlatform.new()
	platform.collision_layer = 1
	platform.collision_mask = 0
	platform._from = from
	platform._to = to
	platform._period = period
	platform.position = from
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(tiles * T, 20)
	shape.shape = rect
	shape.position = Vector2(tiles * T / 2.0, 10)
	shape.one_way_collision = true
	platform.add_child(shape)
	var tileset: String = LevelBuilder.TILESETS.get(theme, theme)
	for i in tiles:
		var part := "left" if i == 0 else ("right" if i == tiles - 1 else "middle")
		var sprite := Sprite2D.new()
		sprite.texture = load("res://assets/tiles/%s_horizontal_%s.png" % [tileset, part])
		sprite.centered = false
		sprite.position = Vector2(i * T, 0)
		platform.add_child(sprite)
	var glow := PointLight2D.new()  # little hover glow underneath
	glow.texture = load("res://assets/particles/light_02.png")
	glow.texture_scale = 1.6
	glow.color = Color(0.5, 0.8, 1.0)
	glow.energy = 0.7
	glow.position = Vector2(tiles * T / 2.0, 40)
	platform.add_child(glow)
	return platform


func _physics_process(delta: float) -> void:
	_time += delta
	position = _from.lerp(_to, 0.5 - 0.5 * cos(_time * TAU / _period))
