class_name LevelBuilder
extends RefCounted
## Turns a level spec into terrain (Kenney tiles + collision), one-way platforms, spikes, donuts,
## decorations and the goal flag.

const T := Levels.TILE
const TILESETS := {"snow": "psnow", "mall": "pmall", "track": "ptrack"}
const GLOWS := {"lamp_post": [0.18, Color(1.0, 0.82, 0.45), 3.0], "xmas_tree": [0.55, Color(1.0, 0.62, 0.35), 3.5],
	"grotto": [0.5, Color(1.0, 0.5, 0.45), 4.0]}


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
	var goal: Area2D = null if spec["theme"] == "track" or not spec.get("show_goal", true) else _goal(layer, spec["goal"])
	for cell in Levels.ice_cells(spec):  # glossy ice over the floor / platform tiles
		var ice := Sprite2D.new()
		ice.texture = load("res://assets/tiles/ice_top.png")
		ice.centered = false
		ice.position = Vector2(cell.x * Levels.TILE, cell.y * Levels.TILE - 6)
		layer.add_child(ice)
	return {"spikes": spikes, "donuts": donuts, "goal": goal}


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
		if GLOWS.has(decor_name):
			var light := PointLight2D.new()
			light.texture = load("res://assets/particles/light_02.png")
			light.color = GLOWS[decor_name][1]
			light.texture_scale = GLOWS[decor_name][2]
			light.position = Vector2(size.x / 2.0, size.y * GLOWS[decor_name][0])
			prop.add_child(light)
		return
	var sprite := _tile(layer, decor_name, col, Levels.GROUND_ROW - 1)
	sprite.z_index = -1
	if decor_name.begins_with("torch") or decor_name == "block_strong_danger":
		var light := PointLight2D.new()
		light.texture = load("res://assets/particles/light_02.png")
		light.texture_scale = 4.0
		light.energy = 1.1
		light.color = Color(1.0, 0.6, 0.2) if decor_name.begins_with("torch") else Color(1.0, 0.3, 0.2)
		light.position = Vector2(32, 24)
		sprite.add_child(light)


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


static func _goal(layer: Node, cell: Vector2i) -> Area2D:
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
