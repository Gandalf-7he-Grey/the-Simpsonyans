class_name ShoutCrowd
extends Node2D
## Angry people who shake their fists, point and shout at each other in comic speech bubbles.
## Used by the level 1 traffic jam (TrafficJam) and the metro carriages of the boss level. Fill
## `people` before adding the node: [kind, x, y] - "person": feet position, "driver": top-left -
## with an optional 4th value: true = back row (a little smaller and dimmer, drawn behind).

## The decoy flag: plain text on purpose, shouted only in the level 1 traffic jam - once, at a
## random point in the middle of the level (TrafficJam).
const DECOY := "cyhub{g()n3_$te_ha$anq}"
const SHOUTS := ["Qshi ARAA!!", "Vay hors arev es ova", "Vay es qo prava tvoxi ....",
	"Sra rulin hastat blandzinkaya", "Es um hor posna ste ?!", DECOY]
const SHORT_SHOUTS := ["#@!", "?!", "!!!"]  ## now and then, between the real lines
const PERSON_FEET := Vector2(28, 84)  ## feet inside a person frame (56x88)
const PERSON_VARIANTS := 14  ## assets/traffic/person_0..13.png
const BACK_ROW_TINT := Color(0.78, 0.8, 0.9)
const INK := Color("1a1424")
## Comic-book lettering for the bubbles (SIL OFL - assets/fonts/ComicNeue-LICENSE.txt).
const COMIC_FONT := "res://assets/fonts/ComicNeue-Bold.ttf"
const TEXT_SIZE := 20

var people: Array = []
var shouts: Array = SHOUTS  ## the lines this crowd shouts
## Standing people's art: sheets of 2 frames, the feet position inside one frame, and whether the
## art is smooth (cartoon - linear filtering) or pixel art (the project's nearest filtering).
var person_texture := "res://assets/traffic/person_%d.png"
var person_variants := PERSON_VARIANTS
var person_feet := PERSON_FEET
var smooth := false
## "seated" people: cartoon passengers on a bench, facing you (feet position given).
var seated_texture := "res://assets/metro/people/seated_%d.png"
var seated_variants := 8
var seated_feet := Vector2(40, 136)
var seated_scale := 1.0
## Sprite scale of the people. The art is drawn with 4-px pixels, so 1.25 / 1.5 keep them crisp
## (5-px / 6-px pixels); 1.5 makes a front-row person about as tall as the hero.
var person_scale := 1.0
var back_row_scale := 0.88
var bubble_z := 5  ## z of the bubbles relative to this node
var bubble_tint := Color.WHITE  ## e.g. a light fog tint for bubbles far in the background
var repeat_w := 0.0  ## > 0 when the crowd repeats (a parallax strip): bubbles also avoid the repeats
var shout_every := Vector2(0.9, 1.8)
var max_bubbles := 3
var shouting := true
var last_bubble: Node2D  ## the bubble the last successful bubble() call made

var _sprites: Array[Sprite2D] = []
var _flip_timers: Array[float] = []
var _shout := 0.6
var _bubbles := 0
var _active: Array[Rect2] = []  ## bubbles on screen, so new ones never cover them
var _font: Font


func _ready() -> void:
	_font = load(COMIC_FONT)
	for i in people.size():
		var p: Array = people[i]
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.hframes = 2
		if smooth:
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if p[0] == "person":
			sprite.texture = load(person_texture % ((i * 5 + i / person_variants) % person_variants))
			var back: bool = p.size() > 3 and p[3]  # back row: further away
			var scale_by := back_row_scale if back else person_scale
			sprite.scale = Vector2.ONE * scale_by
			sprite.position = Vector2(p[1], p[2]) - person_feet * scale_by
			sprite.flip_h = i % 2 == 1  # neighbours face each other and argue
			if back:
				sprite.modulate = BACK_ROW_TINT
				sprite.z_index = -1
		elif p[0] == "seated":
			sprite.texture = load(seated_texture % (i % seated_variants))
			sprite.scale = Vector2.ONE * seated_scale
			sprite.position = Vector2(p[1], p[2]) - seated_feet * seated_scale
			sprite.modulate = BACK_ROW_TINT.lerp(Color.WHITE, 0.5)
			sprite.z_index = -2  # on the benches, against the wall: behind everybody standing
		else:
			sprite.texture = load("res://assets/traffic/driver_%d.png" % (i % 3))
			sprite.position = Vector2(p[1], p[2])
		sprite.frame = randi() % 2
		add_child(sprite)
		_sprites.append(sprite)
		_flip_timers.append(randf() * 0.3)


func _process(delta: float) -> void:
	for i in _sprites.size():  # fists shake, mouths flap
		_flip_timers[i] -= delta
		if _flip_timers[i] <= 0.0:
			_flip_timers[i] = randf_range(0.14, 0.32)
			_sprites[i].frame = 1 - _sprites[i].frame
	_shout -= delta
	if shouting and _shout <= 0.0:
		_shout = randf_range(shout_every.x, shout_every.y)
		if _bubbles < max_bubbles:
			var line: String = SHORT_SHOUTS[randi() % SHORT_SHOUTS.size()] if randf() < 0.2 else shouts[randi() % shouts.size()]
			shout_somebody(line)


## One random person shouts `text` (tries a few until one has room for the bubble).
func shout_somebody(text: String, fill := Color.WHITE) -> bool:
	for attempt in 6:
		var i := randi() % _sprites.size()
		if bubble(text, head_of(i), fill):
			return true
	return false


## Just above the top-centre of person i's sprite: where their speech bubble points.
func head_of(i: int) -> Vector2:
	var sprite := _sprites[i]
	var frame_w := sprite.texture.get_width() / float(sprite.hframes)
	return sprite.position + Vector2(frame_w * sprite.scale.x / 2.0, -4)


## A comic speech bubble that pops in, hangs a moment and fades away. Returns false (and shows
## nothing) when it would overlap a bubble that is already up. `hold` > 0 overrides how long it
## stays up (seconds); by default long lines stay up a little longer.
func bubble(text: String, at: Vector2, fill := Color.WHITE, hold := -1.0) -> bool:
	var text_w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	var line_h := _font.get_height(TEXT_SIZE)
	var size := Vector2(text_w + 24.0, line_h + 10.0)
	var area := Rect2(at - Vector2(size.x / 2.0, size.y + 10.0), size + Vector2(0, 10)).grow(8.0)
	var shifts := [-repeat_w, 0.0, repeat_w] if repeat_w > 0.0 else [0.0]
	for other in _active:
		for shift in shifts:
			if other.intersects(Rect2(area.position + Vector2(shift, 0), area.size)):
				return false
	_active.append(area)
	_bubbles += 1
	var root := Node2D.new()
	root.position = at
	root.z_index = bubble_z
	root.modulate = bubble_tint
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", TEXT_SIZE)
	label.add_theme_color_override("font_color", INK)
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # smooth comic lettering, not pixels
	var panel := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = INK
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)  # rounded, like a comic speech balloon
	panel.add_theme_stylebox_override("panel", style)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.size = size
	panel.position = Vector2(-size.x / 2.0, -size.y - 10.0)
	root.add_child(panel)
	var tail := Polygon2D.new()
	tail.polygon = PackedVector2Array([Vector2(-6, -12), Vector2(6, -12), Vector2(0, 0)])
	tail.color = INK
	root.add_child(tail)
	label.position = panel.position + Vector2(12, 5)
	label.size = Vector2(text_w, line_h)
	root.add_child(label)
	add_child(root)
	last_bubble = root
	root.scale = Vector2(0.2, 0.2)
	var tween := root.create_tween()
	tween.tween_property(root, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(hold if hold > 0.0 else 0.9 + text.length() * 0.06)  # long lines stay up long enough to read
	tween.tween_property(root, "modulate:a", 0.0, 0.25)
	tween.tween_callback(func() -> void:
		_bubbles -= 1
		_active.erase(area)
		root.queue_free())
	return true
