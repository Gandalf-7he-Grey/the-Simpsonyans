class_name HandLettering
extends Node2D
## Original hand-lettered capitals for the title card. Each letter is a few thick, round-capped
## marker strokes with a dark rim, tilted and jittered (seeded) so the word looks written by hand.
## Capitals A-Z, digits and , . ' - ! ? : ( ) are drawn; anything else becomes a space.

const GAP := 0.2  ## space between letters, in cap heights
const SPACE := 0.5  ## width of a space, in cap heights
const JITTER := 0.014  ## vertex wobble, in cap heights
const BOUNCE := 0.05  ## baseline wobble, in cap heights
const TILT := 0.08  ## max letter tilt, radians
const RIM := 0.5  ## rim width added around a stroke, as a fraction of the stroke
const POP_STEP := 0.06  ## seconds between letters popping in
const POP_TIME := 0.35

var width := 0.0  ## pixel width of the whole word
var start_delay := 0.0  ## seconds before the first letter pops in
var _letters: Array[Node2D] = []


## Builds `text` with its top-left corner at (0, 0) and capitals `height` px tall.
static func make(text: String, height: float, stroke: float, fill: Color, rim: Color, seed_value: int) -> HandLettering:
	var word := HandLettering.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var x := 0.0
	for ch in text:
		var glyph := _glyph(ch)
		var w: float = glyph["w"] * height
		if glyph["strokes"].is_empty():
			x += w
			continue
		var letter := Node2D.new()
		letter.position = Vector2(x + w / 2.0, height / 2.0 + rng.randf_range(-BOUNCE, BOUNCE) * height)
		letter.rotation = rng.randf_range(-TILT, TILT)
		var center := Vector2(w / 2.0, height / 2.0)
		var lines: Array[PackedVector2Array] = []
		for points in glyph["strokes"]:
			var line := PackedVector2Array()
			for p in points:
				var wobble := Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER))
				line.append((p + wobble) * height - center)
			lines.append(line)
		for line in lines:  # rims first, so the yellow strokes sit on top
			letter.add_child(_stroke(line, stroke * (1.0 + RIM), rim))
		for line in lines:
			letter.add_child(_stroke(line, stroke, fill))
		word.add_child(letter)
		word._letters.append(letter)
		x += w + GAP * height
	word.width = maxf(0.0, x - GAP * height)
	return word


func _ready() -> void:
	for i in _letters.size():
		var letter := _letters[i]
		letter.scale = Vector2.ZERO
		var tween := create_tween()
		tween.tween_interval(start_delay + i * POP_STEP)
		tween.tween_property(letter, "scale", Vector2.ONE, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _stroke(points: PackedVector2Array, width_px: float, color: Color) -> Line2D:
	var line := Line2D.new()
	line.points = points
	line.width = width_px
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	var taper := Curve.new()  # a marker presses harder in the middle of a stroke
	taper.add_point(Vector2(0.0, 0.82))
	taper.add_point(Vector2(0.5, 1.0))
	taper.add_point(Vector2(1.0, 0.88))
	line.width_curve = taper
	return line


static func _arc(center: Vector2, radius: Vector2, from_deg: float, to_deg: float, steps := 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / steps))
		out.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return out


static func _join(parts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for part in parts:
		out.append_array(PackedVector2Array(part))
	return out


## Strokes in cap-height units (x right, y down, 0..1 tall) and the letter's width.
static func _glyph(ch: String) -> Dictionary:
	var p_bowl := _join([[Vector2(0, 1), Vector2(0, 0)], _arc(Vector2(0.28, 0.25), Vector2(0.28, 0.25), -90, 90),
		[Vector2(0, 0.5)]])
	match ch:
		"S":
			return {"w": 0.62, "strokes": [_join([_arc(Vector2(0.31, 0.26), Vector2(0.27, 0.24), -25, -270),
				_arc(Vector2(0.31, 0.74), Vector2(0.3, 0.26), -90, 155)])]}
		"P":
			return {"w": 0.56, "strokes": [p_bowl]}
		"R":
			return {"w": 0.6, "strokes": [p_bowl, PackedVector2Array([Vector2(0.24, 0.5), Vector2(0.6, 1)])]}
		"I":
			return {"w": 0.3, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0.3, 0)]),
				PackedVector2Array([Vector2(0.15, 0), Vector2(0.15, 1)]), PackedVector2Array([Vector2(0, 1), Vector2(0.3, 1)])]}
		"N":
			return {"w": 0.6, "strokes": [PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(0.6, 1), Vector2(0.6, 0)])]}
		"G":
			return {"w": 0.76, "strokes": [_join([_arc(Vector2(0.38, 0.5), Vector2(0.38, 0.5), -40, -340, 26),
				[Vector2(0.75, 0.56), Vector2(0.46, 0.56)]])]}
		"F":
			return {"w": 0.5, "strokes": [PackedVector2Array([Vector2(0.5, 0), Vector2(0, 0), Vector2(0, 1)]),
				PackedVector2Array([Vector2(0, 0.48), Vector2(0.38, 0.48)])]}
		"E":
			return {"w": 0.52, "strokes": [PackedVector2Array([Vector2(0.52, 0), Vector2(0, 0), Vector2(0, 1), Vector2(0.52, 1)]),
				PackedVector2Array([Vector2(0, 0.5), Vector2(0.42, 0.5)])]}
		"L":
			return {"w": 0.48, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(0.48, 1)])]}
		"D":
			return {"w": 0.62, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0, 1)]),
				_join([[Vector2(0, 0)], _arc(Vector2(0.24, 0.5), Vector2(0.38, 0.5), -90, 90), [Vector2(0, 1)]])]}
		"H":
			return {"w": 0.58, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0, 1)]),
				PackedVector2Array([Vector2(0.58, 0), Vector2(0.58, 1)]), PackedVector2Array([Vector2(0, 0.5), Vector2(0.58, 0.5)])]}
		"O":
			return {"w": 0.74, "strokes": [_arc(Vector2(0.37, 0.5), Vector2(0.37, 0.5), -90, 272, 30)]}
		"W":
			return {"w": 0.84, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0.2, 1), Vector2(0.42, 0.32),
				Vector2(0.64, 1), Vector2(0.84, 0)])]}
		"A":
			return {"w": 0.66, "strokes": [PackedVector2Array([Vector2(0, 1), Vector2(0.33, 0), Vector2(0.66, 1)]),
				PackedVector2Array([Vector2(0.15, 0.62), Vector2(0.51, 0.62)])]}
		"B":
			return {"w": 0.58, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0, 1)]),
				_join([[Vector2(0, 0)], _arc(Vector2(0.25, 0.25), Vector2(0.27, 0.25), -90, 90), [Vector2(0, 0.5)]]),
				_join([[Vector2(0, 0.5)], _arc(Vector2(0.28, 0.75), Vector2(0.3, 0.25), -90, 90), [Vector2(0, 1)]])]}
		"C":
			return {"w": 0.66, "strokes": [_arc(Vector2(0.36, 0.5), Vector2(0.35, 0.5), -45, -315, 24)]}
		"J":
			return {"w": 0.5, "strokes": [_join([[Vector2(0.5, 0)], _arc(Vector2(0.25, 0.72), Vector2(0.25, 0.28), 0, 180)])]}
		"K":
			return {"w": 0.58, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0, 1)]),
				PackedVector2Array([Vector2(0.56, 0), Vector2(0, 0.58)]), PackedVector2Array([Vector2(0.18, 0.42), Vector2(0.6, 1)])]}
		"M":
			return {"w": 0.8, "strokes": [PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(0.4, 0.62),
				Vector2(0.8, 0), Vector2(0.8, 1)])]}
		"Q":
			return {"w": 0.76, "strokes": [_arc(Vector2(0.37, 0.5), Vector2(0.37, 0.5), -90, 272, 30),
				PackedVector2Array([Vector2(0.46, 0.7), Vector2(0.78, 1.02)])]}
		"T":
			return {"w": 0.6, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0.6, 0)]),
				PackedVector2Array([Vector2(0.3, 0), Vector2(0.3, 1)])]}
		"U":
			return {"w": 0.62, "strokes": [_join([[Vector2(0, 0)], _arc(Vector2(0.31, 0.68), Vector2(0.31, 0.32), 180, 0),
				[Vector2(0.62, 0)]])]}
		"V":
			return {"w": 0.64, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0.32, 1), Vector2(0.64, 0)])]}
		"X":
			return {"w": 0.6, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0.6, 1)]),
				PackedVector2Array([Vector2(0.6, 0), Vector2(0, 1)])]}
		"Y":
			return {"w": 0.62, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0.31, 0.5), Vector2(0.62, 0)]),
				PackedVector2Array([Vector2(0.31, 0.5), Vector2(0.31, 1)])]}
		"Z":
			return {"w": 0.56, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0.56, 0), Vector2(0, 1), Vector2(0.56, 1)])]}
		"0":
			return {"w": 0.6, "strokes": [_arc(Vector2(0.3, 0.5), Vector2(0.3, 0.5), -90, 272, 28)]}
		"1":
			return {"w": 0.4, "strokes": [PackedVector2Array([Vector2(0.04, 0.2), Vector2(0.24, 0), Vector2(0.24, 1)]),
				PackedVector2Array([Vector2(0.04, 1), Vector2(0.42, 1)])]}
		"2":
			return {"w": 0.58, "strokes": [_join([_arc(Vector2(0.29, 0.28), Vector2(0.27, 0.27), 190, 380),
				[Vector2(0, 1), Vector2(0.58, 1)]])]}
		"3":
			return {"w": 0.56, "strokes": [_join([_arc(Vector2(0.26, 0.26), Vector2(0.27, 0.24), 200, 450),
				_arc(Vector2(0.26, 0.74), Vector2(0.3, 0.26), -90, 160)])]}
		"4":
			return {"w": 0.6, "strokes": [PackedVector2Array([Vector2(0.44, 1), Vector2(0.44, 0), Vector2(0, 0.68),
				Vector2(0.6, 0.68)])]}
		"5":
			return {"w": 0.56, "strokes": [_join([[Vector2(0.52, 0), Vector2(0.06, 0), Vector2(0.02, 0.45)],
				_arc(Vector2(0.26, 0.71), Vector2(0.3, 0.29), -130, 160)])]}
		"6":
			return {"w": 0.6, "strokes": [_join([_arc(Vector2(0.32, 0.55), Vector2(0.3, 0.45), 300, 90),
				_arc(Vector2(0.32, 0.72), Vector2(0.28, 0.28), 90, 450, 24)])]}
		"7":
			return {"w": 0.56, "strokes": [PackedVector2Array([Vector2(0, 0), Vector2(0.56, 0), Vector2(0.2, 1)])]}
		"8":
			return {"w": 0.56, "strokes": [_arc(Vector2(0.28, 0.25), Vector2(0.23, 0.24), -90, 272, 22),
				_arc(Vector2(0.28, 0.74), Vector2(0.28, 0.26), -90, 272, 24)]}
		"9":
			return {"w": 0.58, "strokes": [_join([_arc(Vector2(0.28, 0.3), Vector2(0.28, 0.3), 0, 362, 24),
				[Vector2(0.54, 1)]])]}
		",":
			return {"w": 0.18, "strokes": [PackedVector2Array([Vector2(0.1, 0.88), Vector2(0.03, 1.08)])]}
		".":
			return {"w": 0.16, "strokes": [PackedVector2Array([Vector2(0.08, 0.95), Vector2(0.085, 0.96)])]}
		"'":
			return {"w": 0.14, "strokes": [PackedVector2Array([Vector2(0.07, 0), Vector2(0.06, 0.2)])]}
		"-":
			return {"w": 0.4, "strokes": [PackedVector2Array([Vector2(0.04, 0.55), Vector2(0.36, 0.55)])]}
		"!":
			return {"w": 0.16, "strokes": [PackedVector2Array([Vector2(0.08, 0), Vector2(0.08, 0.66)]),
				PackedVector2Array([Vector2(0.08, 0.95), Vector2(0.085, 0.96)])]}
		"?":
			return {"w": 0.5, "strokes": [_join([_arc(Vector2(0.25, 0.25), Vector2(0.24, 0.23), 200, 420), [Vector2(0.25, 0.64)]]),
				PackedVector2Array([Vector2(0.25, 0.95), Vector2(0.255, 0.96)])]}
		"(":
			return {"w": 0.32, "strokes": [_arc(Vector2(0.56, 0.5), Vector2(0.5, 0.67), 235, 125, 14)]}
		")":
			return {"w": 0.32, "strokes": [_arc(Vector2(-0.24, 0.5), Vector2(0.5, 0.67), -55, 55, 14)]}
		":":
			return {"w": 0.16, "strokes": [PackedVector2Array([Vector2(0.08, 0.35), Vector2(0.085, 0.36)]),
				PackedVector2Array([Vector2(0.08, 0.95), Vector2(0.085, 0.96)])]}
	return {"w": SPACE, "strokes": []}
