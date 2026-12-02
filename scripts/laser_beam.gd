class_name LaserBeam
extends Area2D
## The battle cruiser's side turret: a blinking warning line across the arena at one height, then a short
## blast. Low beams: jump or stand on a ledge. High beams: get down to the ground.

const WARN_TIME := 1.0
const FIRE_TIME := 0.45
const THICKNESS := 26.0

var damage := 14
var _from_x := 0.0  ## the beam runs from x = 0 to here (the cannon)
var _time := 0.0
var _fired := false


static func make(y: float, from_x: float, hurt: int) -> LaserBeam:
	var beam := LaserBeam.new()
	beam.position = Vector2(0, y)
	beam._from_x = from_x
	beam.damage = hurt
	beam.collision_layer = 0
	beam.collision_mask = 2
	beam.monitoring = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(from_x, THICKNESS)
	shape.shape = rect
	shape.position = Vector2(from_x / 2.0, 0)
	beam.add_child(shape)
	return beam


func _ready() -> void:
	Game.sfx("glitch", -10.0, 1.4)


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if not _fired and _time >= WARN_TIME:
		_fired = true
		monitoring = true
		Game.sfx("magic", -3.0, 0.55)
	if _fired:
		for body in get_overlapping_bodies():
			if body is Hero:
				body.hurt(damage, _from_x)
	if _time >= WARN_TIME + FIRE_TIME:
		queue_free()


func _draw() -> void:
	if not _fired:  # warning: a thin dashed line that blinks faster as the shot nears
		var blink := 0.35 + 0.65 * absf(sin(_time * (8.0 + _time * 14.0)))
		var x := 0.0
		while x < _from_x:
			draw_rect(Rect2(x, -2, 22, 4), Color(1.0, 0.25, 0.3, blink))
			x += 34.0
		draw_circle(Vector2(_from_x, 0), 10.0 + _time * 8.0, Color(1.0, 0.3, 0.35, 0.5 * blink))
		return
	var fade := 1.0 - (_time - WARN_TIME) / FIRE_TIME
	draw_rect(Rect2(0, -THICKNESS, _from_x, THICKNESS * 2.0), Color(1.0, 0.2, 0.3, 0.22 * fade))
	draw_rect(Rect2(0, -THICKNESS / 2.0, _from_x, THICKNESS), Color(1.0, 0.25, 0.35, 0.9 * fade))
	draw_rect(Rect2(0, -THICKNESS / 6.0, _from_x, THICKNESS / 3.0), Color(1.0, 0.92, 0.95, fade))
	draw_circle(Vector2(_from_x, 0), THICKNESS, Color(1.0, 0.6, 0.65, 0.8 * fade))
