class_name ScoreCrawl
extends CanvasLayer
## The end-game "online" scoreboard as a space-opera crawl: deep space full of twinkling stars, a
## ringed planet and the scores rolling up and away toward the horizon in tilted yellow lines
## (crawl.gdshader). Hold LEFT / RIGHT to slow down (to a stop) / speed up, SPACE for normal speed
## (or to replay at the end), DOWN to skip. Call setup() first.
## * Victory: the boss's wrecked ship, burning and spinning, tumbles across the screen again and
##   again, with Mr. Xorowats running after it (he never leaves the screen: he waits at the edge
##   until it comes back). Both pass behind or in front of the text. The ending video rides at the
##   end of the text (on the same tilted plane) and starts, with its sound, as it scrolls into view.
##   Once it has rolled away, an end card shows the flag, the score and its message (and the 3rd
##   flag above ScoreBoard.SCORE_FLAG_ABOVE), next to the same video, now looping for ever.
## * Game over (all lives lost): the ship cruises beside the text with Xorowats floating at its wing;
##   ENTER goes back to the main menu.

const TEX_W := 900  ## width of the text texture, in px
const GOLD := Color("ffdf3b")
const FLAG_GREEN := Color("6dff8e")
const CRAWL_FONT := "res://assets/fonts/NotoSerif-Black.ttf"  ## heavy and clear at a distance (SIL OFL)
## Unambiguous glyphs (5/S, 0/O, 1/l/I, {}/()) - DejaVu fonts licence: assets/fonts/DejaVu-LICENSE.txt
const FLAG_FONT := "res://assets/fonts/DejaVuSansMono-Bold.ttf"
const INTRO_TIME := 0.5  ## a beat of stars before the text and the ships come in
const SPEED := 60.0  ## texture px per second: the normal speed (SPACE goes back to it)
const MAX_SPEED := 360.0  ## holding RIGHT speeds up to this; holding LEFT slows down to a stop
const SPEED_CHANGE := 90.0  ## px/s gained or lost per second of holding LEFT / RIGHT
const CARD_AFTER := 620.0  ## px past the end of the text before the end card comes up
const STAR_COUNT := 260
const SHIP_AT := Vector2(1130, 300)
const XORO_AT := Vector2(-300, -40)  ## beside the ship's left wing, in the ship's own (scaled) space
const PLANET_AT := Vector2(178, 196)
const BACK_Z := -10  ## space, stars, planet: behind everything
const UI_Z := 10  ## card, hints and video: in front of everything
## Victory chase
const WRECK_SCALE := 0.55
const OFF_SCREEN := 260.0  ## how far past the edge a pass starts and ends
const PASS_TIME := Vector2(3.6, 5.4)  ## seconds to cross the screen
const COME_BACK := Vector2(1.8, 2.8)  ## seconds off screen before it comes back the same way
const XORO_SCALE := 0.55
const XORO_SPEED := 300.0  ## slower than the ship: he always lags behind
const XORO_AREA := Rect2(70, 90, 1140, 560)  ## he stays inside this
const VIDEO := "res://assets/video/ending.ogv"
const VIDEO_AT := Vector2(36, 146)  ## on the end screen
const VIDEO_ON_CRAWL := Vector2(640, 480)  ## its size on the crawl plane, in texture px
const VIDEO_GAP := 60.0  ## texture px between the end of the text and the video
const VIDEO_GONE := 840.0  ## the end screen comes up once the crawl has scrolled this far past the video

var _board: Dictionary
var _message := ""
var _score_flag := ""
var _flag := ""  ## victory: the flag, on the end card
var _chase := false  ## victory: the burning-ship chase instead of the cruising ship
var _t := -1.0  ## time since play() (-1: not started)
var _scroll := 0.0
var _speed := SPEED
var _tex_h := 0
var _mat: ShaderMaterial
var _ship: BossRig
var _xoro: Node2D
var _game_over := false
var _back := "back to your flag"  ## what ENTER does, for the key hints
var _card: Control
var _hint: Label
var _card_shown := false
var _font: Font
var _wreck: Node2D  ## chase: the ship and its fire
var _runner: Node2D  ## chase: where Xorowats is (_xoro hops and leans inside it)
var _side := 1  ## the side the next pass comes in from (1 = right)
var _from := Vector2.ZERO
var _mid := Vector2.ZERO
var _to := Vector2.ZERO
var _pass_t := 0.0
var _pass_len := 1.0
var _wait := 0.0  ## off screen, waiting to come back
var _spin := 0.0
var _boom := 0.0
var _face := -1
var _run := 0.0
var _video: VideoStreamPlayer
var _video_frame: Control
var _video_y := -1.0  ## top of the video on the crawl plane, in texture px (-1: not placed yet)
var _video_started := false


## game_over: shown after the last life was lost (no flags; ENTER goes to the main menu).
## Otherwise it is the victory crawl: `flag` and `score_flag` go on the end card.
func setup(board: Dictionary, message: String, score_flag: String, game_over := false, flag := "") -> void:
	_board = board
	_message = message
	_score_flag = "" if game_over else score_flag
	_flag = "" if game_over else flag
	_game_over = game_over
	_chase = not game_over
	_back = "main menu" if game_over else ""


func _ready() -> void:
	layer = 10
	_font = load(CRAWL_FONT)
	var space := ColorRect.new()
	space.color = Color(0.008, 0.008, 0.03)
	space.size = Vector2(1280, 720)
	for backdrop: CanvasItem in [space, StarField.new(), _make_planet()]:
		backdrop.z_index = BACK_Z
		add_child(backdrop)
	var crawl := ColorRect.new()
	crawl.size = Vector2(1280, 720)
	crawl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/crawl.gdshader")
	crawl.material = _mat
	add_child(crawl)
	_ship = BossRig.new()
	_ship.in_space = true
	_xoro = BossRig.make_xorowats()
	for child in _xoro.get_children():
		if child is Label:
			child.queue_free()  # his name tag would be tiny at this size
	if _chase:
		_make_chase()
	else:
		_ship.scale = Vector2.ONE * 0.55
		add_child(_ship)
		_xoro.position = XORO_AT  # no ship of his own: he floats right next to the boss's wing
		_xoro.scale = Vector2.ONE * 0.95
		_ship.add_child(_xoro)
		_place_ships(1.0)
	_card = _make_card()
	_card.modulate.a = 0.0
	_card.visible = false
	_card.z_index = UI_Z
	add_child(_card)
	if _chase:
		_make_video()
	_hint = Game.make_label("", 22, Color(1, 1, 1, 0.75), 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(1280, 30)
	_hint.position = Vector2(0, 14)  # at the top: the crawl owns the bottom of the screen
	_hint.z_index = UI_Z
	add_child(_hint)
	_bake_text()


## Starts the crawl (or carries on if it is already running / done).
func play() -> void:
	if _t >= 0.0:
		return
	_t = 0.0
	_scroll = 0.0
	_speed = SPEED
	_card_shown = false
	_card.visible = false
	_card.modulate.a = 0.0
	if _chase:
		_side = 1
		_wait = INTRO_TIME + 0.01  # the wreck comes in from the right as the text starts to roll
		_wreck.position = Vector2(1280 + OFF_SCREEN, 300)
		_runner.position = Vector2(1150, 430)
		if _video:
			_video.stop()
			_video_started = false
			_video_frame.visible = false
			_mat.set_shader_parameter("video_alpha", 1.0)
	else:
		_place_ships(1.0)
	_hint.text = "LEFT / RIGHT - slower / faster    SPACE - normal speed    DOWN - skip" + _enter_hint()
	Game.play_music("boss", -10.0)


func _enter_hint() -> String:
	return "" if _back.is_empty() else "    ENTER - %s" % _back


func is_card_shown() -> bool:
	return _card_shown


func _process(delta: float) -> void:
	if _t < 0.0 or not visible:
		return
	_t += delta
	if _t > INTRO_TIME:
		if Input.is_action_pressed("left"):
			_speed = maxf(0.0, _speed - SPEED_CHANGE * delta)
		elif Input.is_action_pressed("right"):
			_speed = minf(MAX_SPEED, _speed + SPEED_CHANGE * delta)
		_scroll += _speed * delta
		if not _chase:  # the ships glide in from the right as the text starts to roll
			_place_ships(1.0 - smoothstep(INTRO_TIME, INTRO_TIME + 1.5, _t))
	_mat.set_shader_parameter("scroll", _scroll)
	if _chase:
		_update_wreck(delta)
		_update_runner(delta)
	else:
		_cruise()
	if _video and not _video_started and _video_y >= 0.0 and _scroll >= _video_y:
		_start_video()  # it is just scrolling into view at the bottom of the screen
	if _video_started:
		_mat.set_shader_parameter("video_tex", _video.get_video_texture())
	if not _card_shown and _tex_h > 0 and _scroll > _end_at():
		_show_card()
	if _card_shown:
		_card.modulate.a = minf(1.0, _card.modulate.a + delta * 1.5)
		if _video_frame:  # the video moves from the far-away plane to the end screen
			_video_frame.modulate.a = _card.modulate.a
			_mat.set_shader_parameter("video_alpha", 1.0 - _card.modulate.a)


## How far the crawl scrolls before the end screen comes up.
func _end_at() -> float:
	if _video_y >= 0.0:
		return _video_y + VIDEO_ON_CRAWL.y + VIDEO_GONE
	return _tex_h + CARD_AFTER


## The ending video, with its own sound instead of the music.
func _start_video() -> void:
	_video_started = true
	_video.play()
	Game.stop_music(0.6)


## Game over: the ship bobs gently beside the text, Xorowats at its wing.
func _cruise() -> void:
	var bob := sin(_t * 1.3) * 10.0
	_ship.position.y = SHIP_AT.y + bob
	_ship.rotation = sin(_t * 0.9) * 0.03
	_xoro.position.y = XORO_AT.y + sin(_t * 1.9 + 1.0) * 12.0  # bobbing a little on his own
	_xoro.rotation = sin(_t * 1.1) * 0.08


## away = 0: in place beside the text; 1: off the right edge of the screen.
func _place_ships(away: float) -> void:
	_ship.position.x = SHIP_AT.x + away * 520.0


func _show_card() -> void:
	_card_shown = true
	_card.visible = true
	_hint.text = "SPACE - watch again" + _enter_hint() + "      Q / Esc - quit"
	if _video:  # the same video carries on here (skipped to the end: it starts here)
		if not _video_started:
			_start_video()
		_video_frame.visible = true
		_video_frame.modulate.a = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _t < 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		if _card_shown:
			_t = -1.0
			play()
		else:
			_speed = SPEED
	elif event.is_action_pressed("down") and not _card_shown:
		get_viewport().set_input_as_handled()  # skip: the text is already far away when the card comes up
		_t = maxf(_t, INTRO_TIME + 1.5)
		_scroll = maxf(_scroll, _end_at())
		if not _chase:
			_place_ships(0.0)


# ---------------------------------------------------------------------------- the text

func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return label


func _para(text: String, size := 36, color := GOLD, align := HORIZONTAL_ALIGNMENT_FILL) -> Label:
	var label := _label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = align
	label.custom_minimum_size = Vector2(TEX_W, 0)
	return label


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	return gap


func _row(entry: Dictionary) -> Control:
	if entry.get("gap", false):
		return _para(". . .", 32, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var you: bool = entry["you"]
	var color := Color.WHITE if you else GOLD
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(TEX_W, 0)
	var who := _label("#%s   %s" % [ScoreBoard.format_score(entry["rank"]), entry["name"]], 32, color)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.clip_text = true
	row.add_child(who)
	row.add_child(_label(ScoreBoard.format_score(entry["score"]), 32, color))
	return row


func _content() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(TEX_W, 0)
	box.add_theme_constant_override("separation", 12)
	box.add_child(_para("THE SIMPSONYANS", 30, GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_para("THE FINAL SCORES", 68, GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_gap(28))
	var opening := "The boss has fallen." if not _game_over else "Out of lives - this time the boss wins."
	box.add_child(_para("%s Somewhere above the snowy roofs of Yerevan, %s heroes fought their way to the end, each one hoping to see a name up among the stars. These are the brightest of them:"
		% [opening, ScoreBoard.format_score(_board.get("players", 0))]))
	box.add_child(_gap(18))
	for entry in _board.get("rows", []):
		box.add_child(_row(entry))
	box.add_child(_gap(28))
	box.add_child(_para("And the stars have a word for you: \"%s\"" % _message))
	box.add_child(_gap(18))
	if _game_over:
		box.add_child(_para("Laughing, the boss's ship sails off into the dark. But every hero gets another try...."))
	else:
		box.add_child(_para("Burning and spinning out of control, the boss's ship tumbles through the dark - and Mr. Xorowats runs after it, skewer in hand, shouting for it to come back...."))
		box.add_child(_gap(18))
		if _score_flag.is_empty():
			box.add_child(_para("But the battle is won, hero. Your flag waits for you at the end of this message...."))
		else:
			box.add_child(_para("A score this impossible did not go unnoticed: at the end of this message wait your flag - and one more...."))
	box.add_child(_gap(30))
	return box


## Renders the crawl text once (black background - the crawl is added on top of space) into a
## mipmapped texture, so the far-away lines stay smooth instead of shimmering.
func _bake_text() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.size = Vector2i(TEX_W, 64)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var black := ColorRect.new()
	black.color = Color.BLACK
	viewport.add_child(black)
	var box := _content()
	viewport.add_child(box)
	add_child(viewport)
	await get_tree().process_frame
	await get_tree().process_frame
	var height := int(ceil(box.get_combined_minimum_size().y)) + 8
	viewport.size = Vector2i(TEX_W, height)
	black.size = Vector2(TEX_W, height)
	box.size = Vector2(TEX_W, height - 8)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	if image == null or image.is_empty():
		return
	image.generate_mipmaps()
	_mat.set_shader_parameter("crawl_tex", ImageTexture.create_from_image(image))
	_mat.set_shader_parameter("tex_size", Vector2(TEX_W, height))
	_tex_h = height
	if _video:  # the video rides on the plane right after the text
		_video_y = height + VIDEO_GAP
		_mat.set_shader_parameter("video_rect", Vector4((TEX_W - VIDEO_ON_CRAWL.x) / 2.0, _video_y,
			VIDEO_ON_CRAWL.x, VIDEO_ON_CRAWL.y))


# ---------------------------------------------------------------------------- the end card

func _make_card() -> Control:
	var center := CenterContainer.new()
	center.position = Vector2(0, 205)  # clear of the boss's ship
	center.size = Vector2(1280, 500)
	var wide := 640.0
	if _chase:  # beside the video
		center.position = Vector2(610, 90)
		center.size = Vector2(660, 600)
		wide = 540.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.07, 0.86)
	style.border_color = GOLD
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	if not _flag.is_empty():
		var won := _label("BOSS DEFEATED!", 40, GOLD)
		won.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(won)
		var here := _label("Here is your flag:", 22, Color.WHITE)
		here.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(here)
		box.add_child(flag_panel(_flag, 40, wide, 64))
		box.add_child(_gap(6))
	var you: Dictionary = {}
	for entry in _board.get("rows", []):
		if entry.get("you", false):
			you = entry
	var points := _label("%s POINTS" % ScoreBoard.format_score(you.get("score", 0)), 28, Color.WHITE)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(points)
	var message := _label(_message, 26, Color("e9ecff"))
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size = Vector2(wide, 0)
	box.add_child(message)
	if not _score_flag.is_empty():
		box.add_child(_gap(6))
		var title := _label("SCORE FLAG", 22, GOLD)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
		box.add_child(flag_panel(_score_flag, 40, wide - 20, 60))
	return center


## A flag in a dark panel, in a clear monospace font (it has to be copied exactly).
static func flag_panel(text: String, biggest: int, max_width: float, height: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(0.9))
	panel.custom_minimum_size = Vector2(0, height)
	var mono: Font = load(FLAG_FONT)
	var size := biggest
	while size > 18 and mono.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_width:
		size -= 2
	var label := Game.make_label(text, 24, FLAG_GREEN)
	label.add_theme_font_override("font", mono)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(label)
	return panel


# ---------------------------------------------------------------------------- space scenery

## A node that draws with a callable - for the planet and the pod's layers.
class Painted extends Node2D:
	var painter: Callable
	var animate := false  ## redraw every frame

	func _process(_delta: float) -> void:
		if animate:
			queue_redraw()

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)


## Twinkling pixel stars, a few tinted blue or warm.
class StarField extends Node2D:
	var _stars: Array = []  ## [position, size, base brightness, twinkle speed, phase, colour]
	var _t := 0.0

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in ScoreCrawl.STAR_COUNT:
			var tint := Color.WHITE
			var roll := rng.randf()
			if roll < 0.15:
				tint = Color(0.7, 0.85, 1.0)
			elif roll < 0.25:
				tint = Color(1.0, 0.9, 0.7)
			var size := 1.0 if rng.randf() < 0.65 else (2.0 if rng.randf() < 0.8 else 3.0)
			_stars.append([Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)), size,
				rng.randf_range(0.35, 1.0), rng.randf_range(0.8, 3.2), rng.randf() * TAU, tint])

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for s in _stars:
			var a: float = s[2] * (0.65 + 0.35 * sin(_t * s[3] + s[4]))
			var c: Color = s[5]
			draw_rect(Rect2(s[0], Vector2(s[1], s[1])), Color(c, a))


func _make_planet() -> Node2D:
	var planet := Painted.new()
	planet.position = PLANET_AT
	planet.painter = func(n: Node2D) -> void:
		var r := 58.0
		_draw_ring(n, r, true)
		n.draw_circle(Vector2.ZERO, r, Color("3a2a5e"))
		n.draw_circle(Vector2(-0.12, -0.12) * r, r * 0.82, Color("553f86"))
		n.draw_circle(Vector2(-0.24, -0.24) * r, r * 0.6, Color("7457a8"))
		n.draw_circle(Vector2(-0.36, -0.36) * r, r * 0.3, Color(0.75, 0.62, 0.95, 0.5))
		_draw_ring(n, r, false)
	return planet


## Half of the planet's tilted ring: the far half is drawn before the planet, the near half after.
func _draw_ring(n: Node2D, r: float, far_half: bool) -> void:
	var points := PackedVector2Array()
	for i in 33:
		var a := PI * i / 32.0 + (PI if far_half else 0.0)
		points.append(Vector2(cos(a) * r * 1.85, sin(a) * r * 0.42).rotated(-0.32))
	n.draw_polyline(points, Color(0.92, 0.8, 0.58, 0.75 if not far_half else 0.45), 5.0, true)


# ---------------------------------------------------------------------------- victory: the chase

func _make_chase() -> void:
	_wreck = Node2D.new()
	_ship.defeated = true  # thrusters dead, the hull rocks and his head spins
	_ship.scale = Vector2.ONE * WRECK_SCALE
	_ship.modulate = Color(0.82, 0.72, 0.68)  # scorched
	_wreck.add_child(_ship)
	for at in [Vector2(-70, -20), Vector2(60, 10), Vector2(-10, -60)]:
		_wreck.add_child(_smoke(at))
		_wreck.add_child(_fire(at))
	add_child(_wreck)
	_runner = Node2D.new()
	_xoro.scale = Vector2.ONE * XORO_SCALE
	_runner.add_child(_xoro)
	add_child(_runner)


## The next pass: in from `_side`, out on the other side, on a random curve, spinning.
func _new_pass() -> void:
	var x_in := 1280.0 + OFF_SCREEN if _side > 0 else -OFF_SCREEN
	_from = Vector2(x_in, randf_range(110, 610))
	_to = Vector2(1280.0 - x_in, randf_range(110, 610))
	_mid = Vector2(randf_range(320, 960), randf_range(40, 680))
	_pass_t = 0.0
	_pass_len = randf_range(PASS_TIME.x, PASS_TIME.y)
	_spin = randf_range(1.2, 3.0) * (1.0 if randf() < 0.5 else -1.0)
	_wreck.z_index = 1 if randf() < 0.5 else -1  # in front of the text, or behind it
	_runner.z_index = 1 if randf() < 0.5 else -1


func _update_wreck(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_new_pass()
		return
	_pass_t += delta
	var k := minf(1.0, _pass_t / _pass_len)
	_wreck.position = _from.lerp(_mid, k).lerp(_mid.lerp(_to, k), k)  # a quadratic curve
	_wreck.rotation += _spin * delta
	_boom -= delta
	if _boom <= 0.0:  # little explosions on the hull
		_boom = randf_range(0.35, 0.9)
		Fx.burst(_wreck, Vector2(randf_range(-110, 110), randf_range(-70, 50)), "spark_05",
			Color(1.0, randf_range(0.45, 0.8), 0.2), 12, 240.0, 0.12, 0.45, 0.0)
	if k >= 1.0:
		_side = -_side  # it comes back from the side it just left
		_wait = randf_range(COME_BACK.x, COME_BACK.y)


## Xorowats runs after the ship - but only as far as the edge of the screen.
func _update_runner(delta: float) -> void:
	var target := _wreck.position.clamp(XORO_AREA.position, XORO_AREA.end)
	var to := target - _runner.position
	if to.length() > 24.0:
		_runner.position += to.limit_length(XORO_SPEED * delta)
		_run += delta
		if absf(to.x) > 6.0:
			_face = 1 if to.x > 0.0 else -1
		_xoro.position.y = -absf(sin(_run * 11.0)) * 16.0  # hop, hop
		_xoro.rotation = 0.16 * _face + sin(_run * 11.0) * 0.06
	else:  # waiting for it to come back
		_xoro.position.y = sin(_t * 2.0) * 6.0
		_xoro.rotation = sin(_t * 1.1) * 0.05
	_xoro.scale.x = XORO_SCALE * _face  # the skewer leads the way


func _fire(at: Vector2) -> CPUParticles2D:
	var p := _trail(at, "light_02", 40, 0.6, Vector2(0, -170), 0.2, 0.45)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 0.95, 0.6), Color(1, 0.6, 0.15), Color(0.9, 0.2, 0.05, 0.6), Color(0.4, 0.05, 0, 0)])
	p.color_ramp = ramp
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = glow
	return p


func _smoke(at: Vector2) -> CPUParticles2D:
	var p := _trail(at, "smoke_04", 22, 1.8, Vector2(0, -40), 0.25, 0.55)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	ramp.colors = PackedColorArray([Color(0.45, 0.42, 0.4, 0.0), Color(0.45, 0.42, 0.4, 0.75), Color(0.2, 0.2, 0.22, 0.0)])
	p.color_ramp = ramp
	return p


## Particles left behind in space (not carried along), so the wreck draws a trail.
func _trail(at: Vector2, texture: String, amount: int, life: float, gravity: Vector2, small: float,
		big: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = load("res://assets/particles/%s.png" % texture)
	p.position = at
	p.local_coords = false
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 14.0
	p.direction = Vector2(0, -1)
	p.spread = 35.0
	p.gravity = gravity
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 80.0
	p.scale_amount_min = small
	p.scale_amount_max = big
	return p


func _make_video() -> void:
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.border_color = GOLD
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", style)
	frame.position = VIDEO_AT
	frame.z_index = UI_Z
	frame.visible = false
	_video = VideoStreamPlayer.new()
	_video.stream = load(VIDEO)
	_video.expand = true
	_video.loop = true  # on the end screen it plays for ever
	_video.custom_minimum_size = Vector2(560, 420)
	frame.add_child(_video)
	add_child(frame)
	_video_frame = frame
