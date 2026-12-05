extends Node2D
## Title card: a snowy night sky, hand-lettered "THE SIMPSONYANS", a red "Christmas Special",
## a twinkling star and Jingle Bells playing. No characters - just the card and "PRESS ENTER".

const YELLOW := Color("ffe12e")
const INK := Color("0d0c33")
const RED := Color("d8261c")
## Heavy serif for "Christmas Special" (SIL OFL - assets/fonts/NotoSerif-LICENSE.txt).
const SERIF := "res://assets/fonts/NotoSerif-Black.ttf"
const BIG_HEIGHT := 136.0
const SMALL_HEIGHT := 74.0
const TITLE_TOP := 128.0
const STAR_AT := Vector2(930, 520)
# =====================================================================================
# DEV NOTE (remove before release!): GAMEDEV MODE
# Type  lavashgold  on the main menu (the title screen) to enable gamedev / editor mode.
# A short sound plays and "DEV MODE ON" appears. In every level you then get the mouse and a
# DEV bar at the top: HP, unlimited HP and lives, jump, speed, snowball damage, score, levels.
# =====================================================================================
## No W, P or Q in the code: on this screen those keys start or quit the game.
## Exported builds lose their comments, so DEV_NOTE carries the same note as a string.
const DEV_CODE := "LAVASHGOLD"
const DEV_NOTE := "DEV NOTE: type lavashgold on the main menu to enable gamedev mode (DEV bar in every level)"
# flag3 - plain text, on purpose
const FLAG3 := "cyhub{l@v@_te$a}"

var _press: Label
var _star: Node2D
var _time := 0.0
var _typed := ""  ## the last letters typed, for DEV_CODE


static func toon_material(skin: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/toon.gdshader")
	mat.set_shader_parameter("recolor_skin", true)
	mat.set_shader_parameter("skin_color", skin)
	return mat


func _ready() -> void:
	Game.play_music("title", -8.0)  # Jingle Bells (tools/make_music.py); crossfades into the intro
	Game.after_select = ""  # from the title, the hero select starts a new run
	_sky()
	add_child(SnowDots.make(46, 3.0, 8.0, 11))  # behind the title
	_title()
	add_child(SnowDots.make(14, 6.0, 11.0, 29))  # a few big flakes in front
	_star = Node2D.new()
	_star.position = STAR_AT
	_star.draw.connect(_draw_star)
	add_child(_star)
	_footer()
	if Game.dev_mode:
		_dev_sign()


func _sky() -> void:
	var sky := ColorRect.new()
	sky.size = Vector2(1280, 720)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/title_sky.gdshader")
	sky.material = mat
	add_child(sky)


func _title() -> void:
	var big := HandLettering.make("SIMPSONYANS", BIG_HEIGHT, 19.0, YELLOW, INK, 7)
	var fit := minf(1.0, 1180.0 / big.width)  # a long word: shrink it to fit the screen
	big.scale = Vector2.ONE * fit
	var width := big.width * fit
	var left := (1280.0 - width) / 2.0
	big.position = Vector2(left, TITLE_TOP + SMALL_HEIGHT + 34.0)
	big.start_delay = 0.55
	var small := HandLettering.make("THE", SMALL_HEIGHT, 12.0, YELLOW, INK, 3)
	small.position = Vector2(left + 40.0, TITLE_TOP)
	add_child(small)
	add_child(big)
	var special := Label.new()
	special.text = "Christmas Special"
	special.add_theme_font_override("font", load(SERIF))
	special.add_theme_font_size_override("font_size", 58)
	special.add_theme_color_override("font_color", RED)
	special.add_theme_color_override("font_shadow_color", Color(0.18, 0.02, 0.04, 0.85))
	special.add_theme_constant_override("shadow_offset_x", 3)
	special.add_theme_constant_override("shadow_offset_y", 4)
	special.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	special.position = Vector2(left, big.position.y + BIG_HEIGHT * fit + 14.0)
	special.size = Vector2(width + 30.0, 80)
	special.modulate.a = 0.0
	add_child(special)
	var tween := create_tween()
	tween.tween_interval(1.2)
	tween.tween_property(special, "modulate:a", 1.0, 0.5)


func _footer() -> void:
	_press = Game.make_label("PRESS ENTER", 40, Color.WHITE, 8)
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press.position = Vector2(0, 560)
	_press.size = Vector2(1280, 60)
	add_child(_press)


## "DEV MODE ON" in the corner: developer mode is on (also shown when coming back to the title).
func _dev_sign() -> void:
	var sign := Game.make_label("DEV MODE ON", 20, Color(0.45, 1.0, 0.55), 4)
	sign.position = Vector2(20, 680)
	add_child(sign)


## A four-point twinkle star with a soft glow.
func _draw_star() -> void:
	_star.draw_circle(Vector2.ZERO, 16.0, Color(1, 1, 1, 0.12), true, -1.0, true)
	for ray in [[30.0, 3.5], [14.0, 2.0]]:  # long upright rays, short diagonal ones
		var length: float = ray[0]
		var half: float = ray[1]
		var points := PackedVector2Array()
		for i in 8:
			var a := i * PI / 4.0 + (0.0 if length > 20.0 else PI / 4.0)
			points.append(Vector2.from_angle(a) * (length if i % 2 == 0 else half))
		_star.draw_colored_polygon(points, Color(1, 1, 1, 0.95))


func _process(delta: float) -> void:
	_time += delta
	_star.scale = Vector2.ONE * (0.75 + 0.3 * absf(sin(_time * 2.2)))
	_star.rotation = sin(_time * 0.8) * 0.15
	_press.modulate.a = 0.35 + 0.65 * absf(sin(_time * 2.5))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		# the physical key, so it works on any keyboard layout (Armenian, Russian...)
		var key := OS.get_keycode_string(event.physical_keycode)
		if key.length() == 1:
			_typed = (_typed + key.to_upper()).right(DEV_CODE.length())
		if _typed == DEV_CODE and not Game.dev_mode:
			Game.enable_dev()
			Game.sfx("magic")
			_dev_sign()
	if event.is_action_pressed("accept") or event.is_action_pressed("jump"):
		Game.sfx("select")
		Game.change("intro")  # the opening "video", then hero select
	elif event.is_action_pressed("pause") or event.is_action_pressed("quit"):
		get_tree().quit()
