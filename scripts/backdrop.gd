class_name Backdrop
extends RefCounted
## Christmas scenery: sky gradient, parallax hills and a scenery strip (traffic jam / mall / dog
## track), falling snow, sparkles and a CanvasModulate mood.
## The "snow" theme (level 1) adds TrafficJam: animated angry people, speech bubbles and honks.

const THEMES := {
	"snow": {"sky": [Color("0f1a40"), Color("5a7fc0")], "hills": Color(0.82, 0.9, 1.0), "strip": "traffic_strip",
		"strip_size": Vector2(1024, 332), "scroll": 0.45, "snow": true, "traffic": true,
		"fog": [Color(0.86, 0.91, 1.0), 0.06, 0.5], "mood": Color(0.92, 0.95, 1.05),
		"sparkles": Color(0, 0, 0, 0)},
	"mall": {"sky": [Color("3a1d14"), Color("7a4a32")], "hills": null, "strip": "mall_strip",
		"strip_size": Vector2(1024, 420), "scroll": 0.6, "snow": false,
		"fog": [Color(1.0, 0.9, 0.78), 0.05, 0.4], "mood": Color(1.0, 0.93, 0.84),
		"sparkles": Color(1.0, 0.85, 0.35, 0.8)},
	"track": {"sky": [Color("040818"), Color("1b2a58")], "hills": null, "strip": "track_strip",
		"strip_size": Vector2(1280, 420), "scroll": 0.0, "snow": true, "mood": Color(0.62, 0.66, 0.88),
		"sparkles": Color(0, 0, 0, 0)},
	## Level 4: the metro station under the city, never finished - no ceiling (code rain above)
	## and holes in the wall where the rain shows through.
	"matrix": {"sky": [Color("020604"), Color("06140c")], "hills": null, "strip": "res://assets/level4/station_strip.png",
		"strip_size": Vector2(1024, 420), "scroll": 0.6, "snow": false, "rain": true,
		"fog": [Color(0.55, 1.0, 0.7), 0.0, 0.18], "mood": Color(0.84, 1.0, 0.88),
		"sparkles": Color(0, 0, 0, 0)},
}


## `shouts` = false keeps the traffic-jam crowd quiet (no bubbles or honks), e.g. behind menus.
static func add_to(root: Node, theme: String, width: float, autoscroll := 0.0, shouts := true) -> void:
	var cfg: Dictionary = THEMES.get(theme, THEMES["snow"])
	var sky := _sky(root, cfg["sky"])
	if cfg.get("rain", false):
		var rain := ColorRect.new()
		rain.set_anchors_preset(Control.PRESET_FULL_RECT)
		rain.material = ShaderMaterial.new()
		rain.material.shader = load("res://scripts/code_rain.gdshader")
		rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky.add_child(rain)
	if cfg["hills"] != null:
		var hills := _parallax(root, "res://assets/backgrounds/background_fade_hills.png", Vector2(3, 3),
			Vector2(0, -90), 0.2, 768.0, autoscroll * 0.5, -20)
		hills.get_child(0).modulate = cfg["hills"]
	var strip_size: Vector2 = cfg["strip_size"]
	var strip_pos := Vector2(0, Levels.GROUND_ROW * Levels.TILE - strip_size.y + 10)
	var strip_path: String = cfg["strip"] if cfg["strip"].begins_with("res://") else "res://assets/xmas/%s.png" % cfg["strip"]
	var strip := _parallax(root, strip_path, Vector2.ONE, strip_pos, cfg["scroll"],
		strip_size.x if cfg["scroll"] > 0.0 else 0.0, autoscroll, -15)
	if cfg.get("traffic", false):
		strip.modulate = Color(0.86, 0.9, 1.0)  # cool tint: the jam reads as background, not gameplay
		var jam := TrafficJam.new()
		jam.shouting = shouts
		jam.level_width = width  # the decoy flag is shouted once, somewhere in the middle of the level
		jam.position = strip_pos
		strip.add_child(jam)
	if cfg.has("fog"):
		_fog(root, width, cfg["fog"][0], cfg["fog"][1], cfg["fog"][2])
	var mood := CanvasModulate.new()
	mood.color = cfg["mood"]
	root.add_child(mood)
	if cfg["snow"]:
		_snowfall(root)
	if cfg["sparkles"].a > 0.0:
		_sparkles(root, width, cfg["sparkles"])


static func _sky(root: Node, colors: Array) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = -10
	root.add_child(layer)
	var gradient := Gradient.new()
	gradient.set_color(0, colors[0])
	gradient.set_color(1, colors[1])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	var sky := TextureRect.new()
	sky.texture = texture
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	layer.add_child(sky)
	return layer


static func _parallax(root: Node, path: String, scale: Vector2, pos: Vector2, scroll: float, repeat: float,
		autoscroll: float, z: int) -> Parallax2D:
	var layer := Parallax2D.new()
	layer.scroll_scale = Vector2(scroll, 1.0)
	if repeat > 0.0:
		layer.repeat_size = Vector2(repeat, 0)
		layer.repeat_times = 3
	layer.autoscroll = Vector2(autoscroll, 0)
	layer.z_index = z
	var sprite := Sprite2D.new()
	sprite.texture = load(path)
	sprite.centered = false
	sprite.scale = scale
	sprite.position = pos
	layer.add_child(sprite)
	root.add_child(layer)
	return layer


## Fog between the scenery strip and the playfield: thin up in the sky, thick near the ground, with
## slow drifting wisps - the background stays readable but never competes with the platforms.
static func _fog(root: Node, width: float, color: Color, top_alpha: float, ground_alpha: float) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.4, 0.8, 1.0])
	gradient.colors = PackedColorArray([Color(color, top_alpha), Color(color, lerpf(top_alpha, ground_alpha, 0.5)),
		Color(color, ground_alpha), Color(color, ground_alpha)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 256
	var fog := Sprite2D.new()
	fog.texture = texture
	fog.centered = false
	fog.position = Vector2(-800, 0)
	fog.scale = Vector2((width + 1600.0) / 4.0, Levels.ROWS * Levels.TILE / 256.0)
	fog.z_index = -12  # above the strip (-15), below the decor (-1) and the playfield (0)
	root.add_child(fog)
	var wisps := CPUParticles2D.new()
	wisps.texture = load("res://assets/particles/smoke_04.png")
	wisps.amount = maxi(8, int(width / 110.0))
	wisps.lifetime = 16.0
	wisps.preprocess = 16.0
	wisps.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wisps.emission_rect_extents = Vector2(width / 2.0 + 400.0, 60)
	wisps.position = Vector2(width / 2.0, Levels.GROUND_ROW * Levels.TILE - 120)
	wisps.direction = Vector2(1, 0)
	wisps.spread = 8.0
	wisps.gravity = Vector2.ZERO
	wisps.initial_velocity_min = 8.0
	wisps.initial_velocity_max = 22.0
	wisps.scale_amount_min = 2.5
	wisps.scale_amount_max = 5.0
	var ramp := Gradient.new()  # fade each wisp in and out
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.16), Color(color, 0.16), Color(color, 0.0)])
	wisps.color_ramp = ramp
	wisps.z_index = -11
	root.add_child(wisps)


## The view from a speeding train at night (boss level): sky, the far twin peaks, snowy hills and
## the trackside embankment rushing past, and snow blowing sideways. `follow` is how much the
## layers follow a moving camera (0 for the fixed boss arena). Returns the scenery layers.
static func add_train_view(root: Node, follow := 0.0, snow := true) -> Array[Node]:
	_sky(root, [Color("070b22"), Color("2b3768")])
	var layers: Array[Node] = []
	var mountain := _parallax(root, "res://assets/intro/mountain.png", Vector2.ONE, Vector2(-40, 120),
		follow * 0.02, 0.0, 0.0, -19)
	mountain.modulate = Color(0.6, 0.64, 0.9)  # moonlit
	layers.append(mountain)
	layers.append(_parallax(root, "res://assets/metro/roof_far.png", Vector2.ONE, Vector2(0, 404),
		follow * 0.1, 1024.0, -45.0, -18))
	layers.append(_parallax(root, "res://assets/metro/roof_near.png", Vector2.ONE, Vector2(0, 512),
		follow * 0.5, 1024.0, -640.0, -17))
	if snow:
		_snowfall(root, -1.0)
	return layers


## Screen-space snowfall in front of the world, behind the HUD. `wind` < 0 blows it sideways to
## the left, like snow seen from a moving train.
static func _snowfall(root: Node, wind := 0.0) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	root.add_child(layer)
	var snow := CPUParticles2D.new()
	snow.texture = load("res://assets/particles/circle_05.png")
	snow.amount = 220
	snow.lifetime = 9.0
	snow.preprocess = 9.0
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.emission_rect_extents = Vector2(760, 10)
	snow.position = Vector2(640, -20)
	snow.direction = Vector2(0, 1)
	snow.spread = 18.0
	snow.gravity = Vector2(14, 22)
	snow.initial_velocity_min = 35.0
	snow.initial_velocity_max = 90.0
	snow.angular_velocity_min = -90.0
	snow.angular_velocity_max = 90.0
	snow.scale_amount_min = 0.04
	snow.scale_amount_max = 0.12
	snow.color = Color(1, 1, 1, 0.9)
	if wind != 0.0:  # streaming past the train: fast, nearly flat, entering from the right
		snow.amount = 260
		snow.lifetime = 3.0
		snow.preprocess = 3.0
		snow.emission_rect_extents = Vector2(900, 380)
		snow.position = Vector2(1100, 300)
		snow.direction = Vector2(signf(wind), 0.25)
		snow.spread = 6.0
		snow.gravity = Vector2(0, 40)
		snow.initial_velocity_min = 380.0 * absf(wind)
		snow.initial_velocity_max = 720.0 * absf(wind)
	layer.add_child(snow)


static func _sparkles(root: Node, width: float, color: Color) -> void:
	var motes := CPUParticles2D.new()
	motes.texture = load("res://assets/particles/star_06.png")
	motes.amount = int(width / 45.0)
	motes.lifetime = 5.0
	motes.preprocess = 5.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(width / 2.0, 160)
	motes.position = Vector2(width / 2.0, 260)
	motes.direction = Vector2(0, -1)
	motes.spread = 40.0
	motes.gravity = Vector2.ZERO
	motes.initial_velocity_min = 6.0
	motes.initial_velocity_max = 20.0
	motes.scale_amount_min = 0.04
	motes.scale_amount_max = 0.1
	motes.color = color
	motes.z_index = -5
	root.add_child(motes)
