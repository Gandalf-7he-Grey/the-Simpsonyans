class_name SnowDots
extends Node2D
## Big round snowflakes drifting down the 1280x720 screen, for the title card.

const AREA := Vector2(1280, 720)
const MARGIN := 24.0
const SWAY := 14.0  ## px/s of side-to-side drift

var _pos := PackedVector2Array()
var _radius := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _time := 0.0
var _rng := RandomNumberGenerator.new()


static func make(count: int, min_radius: float, max_radius: float, seed_value: int) -> SnowDots:
	var snow := SnowDots.new()
	snow._rng.seed = seed_value
	for i in count:
		var r := snow._rng.randf_range(min_radius, max_radius)
		snow._pos.append(Vector2(snow._rng.randf() * AREA.x, snow._rng.randf() * AREA.y))
		snow._radius.append(r)
		snow._speed.append(14.0 + r * 4.0 + snow._rng.randf() * 10.0)  # bigger flakes look closer: faster
		snow._phase.append(snow._rng.randf() * TAU)
	return snow


func _process(delta: float) -> void:
	_time += delta
	for i in _pos.size():
		var p := _pos[i]
		p.y += _speed[i] * delta
		p.x += sin(_time * 0.7 + _phase[i]) * SWAY * delta
		if p.y > AREA.y + MARGIN:
			p = Vector2(_rng.randf() * AREA.x, -MARGIN)
		_pos[i] = p
	queue_redraw()


func _draw() -> void:
	for i in _pos.size():
		var r := _radius[i]
		draw_circle(_pos[i], r * 1.6, Color(1, 1, 1, 0.1), true, -1.0, true)
		draw_circle(_pos[i], r, Color(1, 1, 1, 0.93), true, -1.0, true)
