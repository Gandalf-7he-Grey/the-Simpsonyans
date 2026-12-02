extends Node2D
## The opening "video" after PRESS ENTER: a slow camera move over a snowy city at dusk, seen from a
## stone terrace on high ground - twin-peaked mountain, TV tower, church domes - while the story
## line pops in, letter by letter, in the title card's hand lettering. Layers move at different speeds for parallax. Any key skips;
## then the hero select screen.

const LINES := ["OUR PINK FRIEND (YOU KNOW WHO)...", "A FEW WEEKS FROM NOW..."]
const LINE_COLORS := [Color("eaf6ff"), Color("ffd23f")]  ## icy white, then warm gold
const GLOW_COLORS := [Color(0.62, 0.84, 1.0, 0.22), Color(1.0, 0.78, 0.32, 0.26)]  ## soft halo behind each line
const ORNAMENT := Color("e8c25a")
const INK := Color("0d0c33")  ## the title's rim colour
const LETTER_HEIGHT := 34.0
const LETTER_STROKE := 5.5
const LINE_Y := [598.0, 652.0]  ## top of each line of the story
const SHADE_HEIGHT := 210.0  ## the bottom of the screen fades to black behind the text
const PAN_TIME := 10.0
const TEXT_START := 2.2
const LINE_PAUSE := 0.6
const END_AT := 13.6
const BAR_TOP := 64.0
const BAR_BOTTOM := 132.0
## layer: [texture, start position, end position] - nearer layers travel further
const LAYERS := [
	["res://assets/intro/mountain.png", Vector2(-60, 170), Vector2(-40, 30)],
	["res://assets/intro/city_far.png", Vector2(-90, 700), Vector2(-40, 262)],
	["res://assets/intro/city_near.png", Vector2(-120, 840), Vector2(-40, 318)],
	["res://assets/intro/terrace.png", Vector2(-160, 1000), Vector2(-40, 346)],
]

var _time := 0.0
var _sprites: Array[Sprite2D] = []
var _line_starts: Array[float] = []
var _line_letters: Array[int] = []
var _typed := 0
var _words: Array[HandLettering] = []
var _word_scale: Array[float] = []
var _ornament: Node2D
var _skip_hint: Label
var _fade: ColorRect
var _leaving := false


func _ready() -> void:
	Game.play_music("intro", -8.0)
	Backdrop._sky(self, [Color("1b1f4a"), Color("e9a7a0")])
	for layer in LAYERS:
		var sprite := Sprite2D.new()
		sprite.texture = load(layer[0])
		sprite.centered = false
		sprite.position = layer[1]
		add_child(sprite)
		_sprites.append(sprite)
	Backdrop._snowfall(self)
	var bars := CanvasLayer.new()
	bars.layer = 5
	add_child(bars)
	var top_bar := ColorRect.new()  # cinematic bar at the top...
	top_bar.color = Color.BLACK
	top_bar.size = Vector2(1280, BAR_TOP)
	bars.add_child(top_bar)
	var shade := TextureRect.new()  # ...and a soft fade to black at the bottom, behind the story
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.01, 0.01, 0.04, 0.86), Color(0, 0, 0, 1)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	shade.texture = texture
	shade.position = Vector2(0, 720 - SHADE_HEIGHT)
	shade.size = Vector2(1280, SHADE_HEIGHT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	bars.add_child(shade)
	_ornament = _make_ornament(Vector2(640, LINE_Y[0] - 18.0))
	bars.add_child(_ornament)
	var start := TEXT_START
	for i in LINES.size():
		# a wide, faint copy of the same lettering (same seed, so the same wobble) is the glow
		var glow := HandLettering.make(LINES[i], LETTER_HEIGHT, LETTER_STROKE * 2.8, GLOW_COLORS[i], Color(0, 0, 0, 0), 11 + i)
		var word := HandLettering.make(LINES[i], LETTER_HEIGHT, LETTER_STROKE, LINE_COLORS[i], INK, 11 + i)
		var fit := minf(1.0, 1180.0 / word.width)
		for w in [glow, word]:
			w.scale = Vector2.ONE * fit
			w.position = Vector2((1280.0 - word.width * fit) / 2.0, LINE_Y[i])
			w.start_delay = start
			bars.add_child(w)
		word.set_meta("glow", glow)
		_words.append(word)
		_word_scale.append(fit)
		_line_starts.append(start)
		_line_letters.append(word._letters.size())
		start += word._letters.size() * HandLettering.POP_STEP + LINE_PAUSE
	_skip_hint = Game.make_label("ENTER - skip", 16, Color(1, 1, 1, 0.5), 0)
	_skip_hint.position = Vector2(1140, 22)
	bars.add_child(_skip_hint)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.size = Vector2(1280, 720)
	bars.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 1.4)


func _process(delta: float) -> void:
	_time += delta
	var t := clampf(_time / PAN_TIME, 0.0, 1.0)
	var eased := 0.5 - 0.5 * cos(t * PI)  # ease in and out
	for i in _sprites.size():
		_sprites[i].position = (LAYERS[i][1] as Vector2).lerp(LAYERS[i][2], eased)
	_type_text()
	for i in _words.size():  # once a line is complete it floats gently
		var done := _line_starts[i] + _line_letters[i] * HandLettering.POP_STEP + 0.4
		var bob := sin((_time - done) * 1.7 + i) * 2.5 if _time > done else 0.0
		_words[i].position.y = LINE_Y[i] + bob
		(_words[i].get_meta("glow") as Node2D).position.y = LINE_Y[i] + bob
	_skip_hint.modulate.a = 0.4 + 0.3 * sin(_time * 3.0)
	if _time >= END_AT:
		_finish()


## The letters pop in by themselves (HandLettering); this ticks the typing sound along with them and
## sprinkles a few sparkles on each new letter.
func _type_text() -> void:
	var chars := 0
	var newest := Vector2.ZERO
	for i in _line_starts.size():
		var shown := clampi(int((_time - _line_starts[i]) / HandLettering.POP_STEP) + 1, 0, _line_letters[i])
		if shown > 0:
			var letter: Node2D = _words[i]._letters[shown - 1]
			newest = _words[i].position + letter.position * _word_scale[i]
		chars += shown
	if chars > _typed:
		if chars % 2 == 0:
			Game.sfx("type", -14.0, randf_range(0.9, 1.15))
		Fx.burst(_ornament.get_parent(), newest, "star_06", Color(1.0, 0.92, 0.6), 4, 90.0, 0.07, 0.5, -30.0)
		_typed = chars
	_ornament.modulate.a = clampf((_time - TEXT_START + 0.6) / 0.8, 0.0, 1.0)


## A thin golden rule with a small diamond in the middle, over the story line.
func _make_ornament(centre: Vector2) -> Node2D:
	var root := Node2D.new()
	root.position = centre
	root.modulate.a = 0.0
	for side in [-1, 1]:
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(side * 14, 0), Vector2(side * 230, 0)])
		line.width = 2.0
		line.antialiased = true
		var fade := Gradient.new()  # bright near the diamond, fading towards the ends
		fade.colors = PackedColorArray([ORNAMENT, Color(ORNAMENT, 0.0)])
		line.gradient = fade
		root.add_child(line)
	var diamond := Polygon2D.new()
	diamond.polygon = PackedVector2Array([Vector2(0, -7), Vector2(7, 0), Vector2(0, 7), Vector2(-7, 0)])
	diamond.color = ORNAMENT
	root.add_child(diamond)
	return root


func _finish() -> void:
	if _leaving:
		return
	_leaving = true
	Game.change("select")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("accept") or event.is_action_pressed("jump") or event.is_action_pressed("pause") \
			or event.is_action_pressed("throw"):
		Game.sfx("select", -6.0)
		_finish()
