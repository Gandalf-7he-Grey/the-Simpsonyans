class_name LevelBuilder
extends RefCounted
## Turns a level spec into terrain (Kenney tiles + collision), one-way platforms, spikes, donuts,
## decorations and the goal flag.

const T := Levels.TILE
const TILESETS := {"snow": "psnow", "mall": "pmall", "track": "ptrack", "matrix": "pstation"}


static func build(spec: Dictionary, root: Node2D) -> Dictionary:
	var theme: String = TILESETS.get(spec["theme"], spec["theme"])
	var cols: int = spec["cols"]
	var layer := Node2D.new()
	layer.name = "Terrain"
	root.add_child(layer)
	var open := Levels.open_columns(spec)
	var c := 0
	while c < cols:
		if open.has(c):
			c += 1
			continue
		var first := c
		while c < cols and not open.has(c):
			c += 1
		_ground(layer, theme, first, c - 1, cols)
	for side in [-T * 0.5, cols * T + T * 0.5]:
		_wall(layer, side)
	for p in spec["platforms"]:
		_platform(layer, theme, p)
	for d in spec["decor"]:
		_decor(layer, d[0], d[1])
	var spikes: Array[Area2D] = []
	for cell in spec["spikes"]:
		spikes.append(_spike(layer, cell))
	var donuts: Array[Area2D] = []
	for cell in spec["donuts"]:
		donuts.append(_donut(layer, cell))
	var terminals: Array[Area2D] = []
	for col in spec.get("bus_stops", []):
		terminals.append(_bus_stop(layer, col))
	for m in spec.get("movers", []):
		var p: Vector3i = m[0]
		var to: Vector2i = m[1]
		layer.add_child(MovingPlatform.make(spec["theme"], p.z, Vector2(p.x, p.y) * T,
			Vector2(p.x + to.x, p.y + to.y) * T, m[2]))
	var goal: Area2D = null if spec["theme"] == "track" or not spec.get("show_goal", true) else _goal(layer, spec["goal"], spec["theme"] == "matrix")
	for cell in Levels.ice_cells(spec):  # glossy ice over the floor / platform tiles
		var ice := Sprite2D.new()
		ice.texture = load("res://assets/tiles/ice_top.png")
		ice.centered = false
		ice.position = Vector2(cell.x * Levels.TILE, cell.y * Levels.TILE - 6)
		layer.add_child(ice)
	return {"spikes": spikes, "donuts": donuts, "goal": goal, "terminals": terminals, "terrain": layer}


static func _tile(parent: Node, tile_name: String, col: int, row: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/tiles/%s.png" % tile_name)
	sprite.centered = false
	sprite.position = Vector2(col * T, row * T)
	parent.add_child(sprite)
	return sprite


static func _box(parent: Node, size: Vector2, center: Vector2, one_way := false) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = center
	shape.one_way_collision = one_way
	body.add_child(shape)
	parent.add_child(body)


static func _ground(layer: Node, theme: String, a: int, b: int, cols: int) -> void:
	_box(layer, Vector2((b - a + 1) * T, 3 * T), Vector2((a + b + 1) * T / 2.0, (Levels.GROUND_ROW + 1.5) * T))
	for col in range(a, b + 1):
		var edge := ""
		if col == a and a > 0:
			edge = "left"
		elif col == b and b < cols - 1:
			edge = "right"
		_tile(layer, "%s_block_top%s" % [theme, "" if edge.is_empty() else "_" + edge], col, Levels.GROUND_ROW)
		for row in [Levels.GROUND_ROW + 1, Levels.GROUND_ROW + 2]:
			_tile(layer, "%s_block_%s" % [theme, "center" if edge.is_empty() else edge], col, row)


static func _wall(layer: Node, x: float) -> void:
	_box(layer, Vector2(T, Levels.ROWS * T * 3), Vector2(x, 0))


static func _platform(layer: Node, theme: String, p: Vector3i) -> void:
	_box(layer, Vector2(p.z * T, 20), Vector2((p.x + p.z / 2.0) * T, p.y * T + 10), true)
	for i in p.z:
		var part := "middle"
		if p.z > 1 and i == 0:
			part = "left"
		elif p.z > 1 and i == p.z - 1:
			part = "right"
		_tile(layer, "%s_horizontal_%s" % [theme, part], p.x + i, p.y)


static func _decor(layer: Node, decor_name: String, col: int) -> void:
	var svg := "res://assets/xmas/%s.png" % decor_name
	if ResourceLoader.exists(svg):
		var prop := Sprite2D.new()
		prop.texture = load(svg)
		prop.centered = false
		var size := prop.texture.get_size()
		prop.position = Vector2(col * T + (T - size.x) / 2.0, Levels.GROUND_ROW * T - size.y + 2)
		prop.z_index = -1
		layer.add_child(prop)
		return
	var sprite := _tile(layer, decor_name, col, Levels.GROUND_ROW - 1)
	sprite.z_index = -1


## A bus stop (Levels.BUS_STOP_W tiles wide, 3 tall) with its left edge at `col`: a solid side panel
## on the left and a solid roof, so from the left you have to jump over it - and an open right side,
## so coming back from the right you can walk in to the orange terminal. Returns the terminal.
static func _bus_stop(layer: Node, col: int) -> Area2D:
	var x0 := col * T
	var top := (Levels.GROUND_ROW - 3) * T
	var shelter := Sprite2D.new()
	shelter.texture = load("res://assets/xmas/bus_stop.png")
	shelter.centered = false
	shelter.position = Vector2(x0, top)
	shelter.z_index = -1
	layer.add_child(shelter)
	_box(layer, Vector2(16, 3 * T), Vector2(x0 + 8, top + 1.5 * T))  # side panel
	_box(layer, Vector2(Levels.BUS_STOP_W * T, 20), Vector2(x0 + Levels.BUS_STOP_W * T / 2.0, top + 10))  # roof
	var screen := Sprite2D.new()
	screen.texture = load("res://assets/xmas/terminal.png")
	screen.centered = false
	screen.position = Vector2(x0 + 24, Levels.GROUND_ROW * T - 80)
	screen.z_index = -1
	layer.add_child(screen)
	_dollar(screen)  # level_scene frees the screen's children once the terminal is used
	var area := _area(layer, Vector2(40, 80), Vector2(x0 + 44, Levels.GROUND_ROW * T - 40))
	area.set_meta("screen", screen)
	return area


## A gold "$" bobbing above a terminal with a soft pulsing glow behind it: "come here".
static func _dollar(screen: Node2D) -> void:
	var root := Node2D.new()
	screen.add_child(root)
	root.position = Vector2(20, -34)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1.0, 0.75, 0.25, 0.7), Color(1.0, 0.6, 0.1, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 96
	tex.height = 96
	var glow := Sprite2D.new()
	glow.texture = tex
	root.add_child(glow)
	var label := Game.make_label("$", 40, Color(1.0, 0.85, 0.25), 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(60, 60)
	label.position = Vector2(-30, -30)
	root.add_child(label)
	var bob := root.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(root, "position:y", -46.0, 0.7)
	bob.tween_property(root, "position:y", -34.0, 0.7)
	var pulse := root.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(glow, "modulate:a", 0.35, 0.6)
	pulse.tween_property(glow, "modulate:a", 1.0, 0.6)


static func _area(parent: Node, size: Vector2, center: Vector2) -> Area2D:
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	area.add_child(shape)
	area.position = center
	parent.add_child(area)
	return area


static func _spike(layer: Node, cell: Vector2i) -> Area2D:
	_tile(layer, "spikes", cell.x, cell.y)
	return _area(layer, Vector2(48, 24), Vector2(cell.x * T + 32, cell.y * T + 50))


static func _donut(layer: Node, cell: Vector2i) -> Area2D:
	var area := _area(layer, Vector2(36, 36), Vector2(cell.x * T + 32, cell.y * T + 32))
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/donut.png")
	sprite.scale = Vector2(0.62, 0.62)
	area.add_child(sprite)
	var tween := sprite.create_tween().set_loops()
	tween.tween_property(sprite, "position:y", -6.0, 0.55).set_trans(Tween.TRANS_SINE).set_delay(fmod(cell.x * 0.13, 0.5))
	tween.tween_property(sprite, "position:y", 6.0, 0.55).set_trans(Tween.TRANS_SINE)
	return area


## The goal flag - or, in the station (Level 4), a ringing payphone: the way out.
static func _goal(layer: Node, cell: Vector2i, payphone := false) -> Area2D:
	if payphone:
		var phone := Sprite2D.new()
		phone.texture = load("res://assets/level4/payphone.png")
		phone.position = Vector2(cell.x * T + 32, (cell.y + 1) * T - 60)
		layer.add_child(phone)
		var ring := phone.create_tween().set_loops()  # it rings: a shake, then a pause
		for i in 6:
			ring.tween_property(phone, "rotation", 0.08 * (1 if i % 2 == 0 else -1), 0.05)
		ring.tween_property(phone, "rotation", 0.0, 0.05)
		ring.tween_interval(0.9)
		return _area(layer, Vector2(64, (cell.y + 1) * T), Vector2(cell.x * T + 32, (cell.y + 1) * T / 2.0))
	var frames := SpriteFrames.new()
	for frame in ["flag_green_a", "flag_green_b"]:
		frames.add_frame("default", load("res://assets/tiles/%s.png" % frame))
	frames.set_animation_speed("default", 3.0)
	var flag := AnimatedSprite2D.new()
	flag.sprite_frames = frames
	flag.scale = Vector2(2, 2)
	flag.position = Vector2(cell.x * T + 32, (cell.y + 1) * T - 64)
	layer.add_child(flag)
	flag.play()
	# full-height trigger: even the highest jumper cannot sail over the flag
	return _area(layer, Vector2(64, (cell.y + 1) * T), Vector2(cell.x * T + 32, (cell.y + 1) * T / 2.0))
