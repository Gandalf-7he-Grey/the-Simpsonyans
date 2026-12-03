class_name Level4
extends Node2D
## Level 4 - the metro station under the city, left half-built by its developers. Added by the
## level scene on top of the normal level (Levels.level4()):
## * the arrival: a train pulls in, stops, the hero gets off, and it pulls out again
## * the unfinished build: tiles that are solid but never got art (only a debug outline), the
##   missing-texture checker, "phantom" models left over from other levels (see-through, no
##   collision, flickering), stray tiles hanging in the air, developer notes, a debug overlay, and
##   short screen glitches now and then
## * the end of the build: the exit (a ringing payphone) leads to a missing next level.
## * the dev room (the 4th flag): a test room the developers left floating high above the station,
##   where the ceiling should be. A staircase up to it was started but has no collision, and no
##   hero's jump gets anywhere near it (~280 px at best; it is ~1000 px up) - reaching it takes a
##   hack: editing the jump force or the hero's position in memory. Its debug console opens the
##   sealed flag (editions/sealed_level4.gd, tools/seal_flags.py --level4).

const T := Levels.TILE
const TRAIN_DOOR_X := 164.0  ## centre of the first door in train.png, from its left edge
const TRAIN_FLOOR := 192.0  ## train.png's floor line (bottom of the skirt), from its top
const TRAIN_RUN := 2600.0  ## how far off screen it comes from and goes to
const GLITCH_EVERY := Vector2(2.5, 7.0)
const GHOST := Color(0.55, 1.0, 0.75, 0.38)
const NOTE := Color(0.45, 1.0, 0.55)
## Phantom models: [texture, cell (col, row of its feet), scale, rotation, dev note]
const PHANTOMS := [
	["res://assets/xmas/snowman.png", Vector2(18, 10), Vector2.ONE, 0.0, "snowman_lvl1 (unused?)"],
	["res://assets/xmas/lamp_post.png", Vector2(34, 10), Vector2(1, 3.6), 0.0, ""],
	["res://assets/enemies/bin_walk_a_pixel.png", Vector2(50, 4), Vector2(0.8, 0.8), 0.0, "enemy_test_02"],
	["res://assets/xmas/bus_stop.png", Vector2(66, 10), Vector2.ONE, 0.0, "TODO: remove"],
	["res://assets/enemies/robot_walk_a_pixel.png", Vector2(79, 3), Vector2(0.8, 0.8), PI, ""],
	["res://assets/enemies/pigeon_walk_a_pixel.png", Vector2(84, 4), Vector2(0.8, 0.8), 0.0, ""],
	["res://assets/xmas/xmas_tree.png", Vector2(106, 6), Vector2.ONE, PI / 2.0, "rotation bug"],
]
## Developer notes left in the level: [col, row, text]
const NOTES := [
	[6, 3, "TODO: ceiling"], [24, 2, "FIXME: robots too aggressive"], [44, 8, "placeholder"],
	[61, 3, "level4_final_v2_REAL.tscn"], [72, 8, "// bench goes here"], [87, 2, "TODO: stairs to dev_room (no collision yet)"],
	[88, 3, "FIXME: jump_force too low to reach dev_room"], [112, 3, "DON'T SHIP THIS"],
]
## Stray tiles hanging in the air (no collision): [col, row, rotation]
const STRAYS := [[9, 4, 0.12], [40, 2, -0.3], [76, 2, 0.5], [99, 3, -0.08]]
## The dev room's floor: cols 94-101, row -11 (y -704) - far above the screen and any jump.
const DEV_ROOM := Rect2i(94, -11, 8, 1)
## The unfinished staircase toward it, from the platform at col 91 (art only, no collision).
const STAIRS := [Vector2i(94, 4), Vector2i(95, 3), Vector2i(96, 2), Vector2i(97, 1), Vector2i(98, 0),
	Vector2i(99, -1)]
const SEALED := preload("res://editions/sealed_level4.gd")

var _glitch: ColorRect
var _glitch_timer := 3.0
var _debug: Label
var _phantoms: Array[Node2D] = []
var _missing: Array[Sprite2D] = []
var _hero: Hero
var _camera: Camera2D
var _console: CanvasLayer


func setup(spec: Dictionary, terrain: Node2D, hero: Hero, camera: Camera2D) -> void:
	_hero = hero
	_camera = camera
	_dev_room()
	var tiles := {}
	for sprite in terrain.get_children():
		if sprite is Sprite2D:
			tiles[Vector2i(roundi(sprite.position.x / T), roundi(sprite.position.y / T))] = sprite
	for run in spec.get("hidden", []):  # solid, but nobody made the art: only the debug outline
		for cell in _cells(run):
			if tiles.has(cell):
				tiles[cell].visible = false
		var outline := Node2D.new()
		var size := Vector2(run.z * T, (Levels.ROWS - run.y if run.y == Levels.GROUND_ROW else 1) * T)
		outline.position = Vector2(run.x * T, run.y * T)
		outline.draw.connect(func() -> void:
			var r := Rect2(Vector2.ZERO, Vector2(size.x, minf(size.y, T)))
			for side in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
					[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
				outline.draw_dashed_line(side[0], side[1], NOTE, 2.0, 8.0))
		add_child(outline)
		_note(outline.position + Vector2(4, 6), "collider_%02d (no mesh)" % run.x, 10)
	var missing: Texture2D = load("res://assets/tiles/missing_texture.png")
	for run in spec.get("missing", []):
		for cell in _cells(run):
			if tiles.has(cell):
				tiles[cell].texture = missing
				_missing.append(tiles[cell])
	for p in PHANTOMS:
		var ghost := Sprite2D.new()
		ghost.texture = load(p[0])
		ghost.scale = p[2]
		ghost.rotation = p[3]
		ghost.offset = Vector2(0, -ghost.texture.get_height() / 2.0)
		ghost.position = Vector2(p[1].x * T + T / 2.0, p[1].y * T)
		ghost.modulate = GHOST
		ghost.z_index = -2
		add_child(ghost)
		_phantoms.append(ghost)
		if p[4] != "":
			_note(ghost.position + Vector2(-40, -ghost.texture.get_height() * p[2].y - 24), p[4], 10)
	for s in STRAYS:
		var stray := Sprite2D.new()
		stray.texture = load("res://assets/tiles/pstation_block_center.png")
		stray.position = Vector2(s[0] * T, s[1] * T)
		stray.rotation = s[2]
		stray.z_index = -2
		add_child(stray)
	for n in NOTES:
		_note(Vector2(n[0] * T, n[1] * T), n[2], 14)
	var top := CanvasLayer.new()
	top.layer = 5  # over the level, under the HUD
	add_child(top)
	_glitch = ColorRect.new()
	_glitch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glitch.material = ShaderMaterial.new()
	_glitch.material.shader = load("res://scripts/glitch.gdshader")
	_glitch.visible = false
	top.add_child(_glitch)
	_debug = Game.make_label("", 10, NOTE, 2)
	_debug.position = Vector2(16, 690)
	top.add_child(_debug)


## The cells a hidden / missing run covers: a ground run reaches down to the bottom of the level.
func _cells(run: Vector3i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var last := Levels.ROWS - 1 if run.y == Levels.GROUND_ROW else run.y
	for i in run.z:
		for row in range(run.y, last + 1):
			out.append(Vector2i(run.x + i, row))
	return out


func _note(at: Vector2, text: String, size: int) -> void:
	var label := Game.make_label(text, size, NOTE, 2)
	label.position = at
	label.z_index = -1
	add_child(label)


## The dev room: a floor, a debug console (touch it: the 4th flag) and the developers' notes. The
## stairs below it end in mid-air.
func _dev_room() -> void:
	var y := DEV_ROOM.position.y * T
	for i in DEV_ROOM.size.x:
		var part := "left" if i == 0 else ("right" if i == DEV_ROOM.size.x - 1 else "middle")
		_stray_tile("res://assets/tiles/pstation_horizontal_%s.png" % part, Vector2i(DEV_ROOM.position.x + i, DEV_ROOM.position.y), 0)
	LevelBuilder._box(self, Vector2(DEV_ROOM.size.x * T, 20), Vector2((DEV_ROOM.position.x + DEV_ROOM.size.x / 2.0) * T, y + 10), true)  # one-way: a super jump lands on it
	var console_x := (DEV_ROOM.position.x + 4) * T
	var screen := Sprite2D.new()
	screen.texture = load("res://assets/xmas/terminal.png")
	screen.centered = false
	screen.position = Vector2(console_x + 12, y - 80)
	add_child(screen)
	_note(Vector2(DEV_ROOM.position.x * T + 8, y - 170), "dev_room  (DO NOT SHIP)", 20)
	_note(Vector2(console_x - 20, y - 110), "debug console", 10)
	var area := LevelBuilder._area(self, Vector2(64, 96), Vector2(console_x + 32, y - 48))
	area.body_entered.connect(_on_console.bind(true))
	area.body_exited.connect(_on_console.bind(false))
	for i in STAIRS.size():  # fading out as they go up: nobody finished them
		var step := _stray_tile("res://assets/tiles/%s.png" % ("missing_texture" if i % 2 else "pstation_horizontal_middle"),
			STAIRS[i], 0)
		step.modulate.a = 1.0 - i * 0.14


func _stray_tile(path: String, cell: Vector2i, z: int) -> Sprite2D:
	var tile := Sprite2D.new()
	tile.texture = load(path)
	tile.centered = false
	tile.position = Vector2(cell * T)
	tile.z_index = z
	add_child(tile)
	return tile


## Standing at the debug console shows the 4th flag (sealed: it only exists while it is shown).
func _on_console(body: Node, inside: bool) -> void:
	if not (body is Hero):
		return
	if not inside:
		if _console:
			_console.queue_free()
			_console = null
		return
	if _console:
		return
	Game.sfx("magic")
	glitch(0.3)
	_console = CanvasLayer.new()
	_console.layer = 20
	add_child(_console)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(0.92))
	panel.position = Vector2(240, 400)  # below the room, so the hero stays in view
	panel.custom_minimum_size = Vector2(800, 0)
	_console.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	for line in [["DEV ROOM  -  debug console", 30, Color("ffd93b")], ["> cat flag.txt", 16, NOTE]]:
		var label := Game.make_label(line[0], line[1], line[2], 4)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	box.add_child(ScoreCrawl.flag_panel(FlagBox.unseal(SEALED.BLOB.hex_decode(), SEALED.secret()), 40, 740, 70))
	var tip := Game.make_label("There is no ceiling. You found what the developers left behind.", 16, Color.WHITE, 4)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tip)


func _process(delta: float) -> void:
	# the camera only looks above the station once the hero is up there (a hack got him there)
	if _hero.global_position.y < 0.0:
		_camera.limit_top = (DEV_ROOM.position.y - 4) * T
	elif _hero.global_position.y > 300.0:
		_camera.limit_top = 0
	_debug.text = "build 0.0.4-dev  |  UNSTABLE  |  fps %d  |  draw calls: %d" % [Engine.get_frames_per_second(),
		9000 + randi() % 999]
	for ghost in _phantoms:  # phantoms flicker and twitch
		if randf() < 0.04:
			ghost.modulate.a = randf_range(0.1, 0.55)
		if randf() < 0.01:
			ghost.offset.x = randf_range(-6, 6)
	if randf() < 0.02 and not _missing.is_empty():
		var tile: Sprite2D = _missing.pick_random()
		tile.modulate = Color(1, 1, 1, randf_range(0.3, 1.0))
	_glitch_timer -= delta
	if _glitch_timer <= 0.0:
		_glitch_timer = randf_range(GLITCH_EVERY.x, GLITCH_EVERY.y)
		glitch(randf_range(0.12, 0.35))


## A short screen glitch (and its sound, now and then).
func glitch(seconds: float, strength := 1.0) -> void:
	_glitch.visible = true
	var mat: ShaderMaterial = _glitch.material
	mat.set_shader_parameter("seed", randf() * 100.0)
	mat.set_shader_parameter("amount", strength)
	if randf() < 0.5 or strength > 1.0:
		Game.sfx("glitch", -14.0, randf_range(0.8, 1.2))
	await get_tree().create_timer(seconds).timeout
	if is_instance_valid(_glitch):
		_glitch.visible = false


## The opening: the train pulls into the station, stops, the hero steps off, and it leaves.
## The hero is hidden and frozen (and nothing can hurt him) until he is on the platform.
func arrive(hero: Hero) -> void:
	hero.visible = false
	hero.controls_enabled = false
	hero.afk_safe = true
	var train := Sprite2D.new()
	train.texture = load("res://assets/level4/train.png")
	train.centered = false
	train.z_index = -3  # behind the platform edge (its wheels sit below it) and the hero
	var stop := hero.position.x - TRAIN_DOOR_X
	train.position = Vector2(stop - TRAIN_RUN, hero.position.y + 10.0 - TRAIN_FLOOR)
	add_child(train)
	var door := ColorRect.new()  # the open doorway (dark inside)
	door.color = Color(0.05, 0.07, 0.06)
	door.position = Vector2(TRAIN_DOOR_X - 26.0, 34.0)
	door.size = Vector2(52, 146)
	door.visible = false
	train.add_child(door)
	var rumble := AudioStreamPlayer.new()
	var loop: AudioStreamOggVorbis = load("res://assets/sfx/train.ogg")
	loop.loop = true
	rumble.stream = loop
	rumble.volume_db = -30.0
	add_child(rumble)
	rumble.play()
	var tween := create_tween()
	tween.tween_property(train, "position:x", stop, 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(rumble, "volume_db", -10.0, 1.0)
	tween.tween_property(rumble, "volume_db", -24.0, 0.8)
	tween.tween_callback(func() -> void:
		door.visible = true
		Game.sfx("select", -6.0, 1.4))
	tween.tween_interval(0.5)
	tween.tween_callback(func() -> void:  # he steps off onto the platform
		hero.visible = true
		hero.controls_enabled = true
		Fx.dust(get_parent(), hero.position)
		glitch(0.2))
	tween.tween_interval(1.1)
	tween.tween_callback(func() -> void: door.visible = false)
	tween.tween_interval(0.4)
	tween.tween_property(train, "position:x", stop + TRAIN_RUN, 3.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(rumble, "volume_db", -8.0, 1.6)
	tween.tween_property(rumble, "volume_db", -40.0, 0.8)
	tween.tween_callback(func() -> void:
		train.queue_free()
		rumble.queue_free())


## The exit leads nowhere yet: the next level was never made. Back to the title screen.
func end_of_build() -> void:
	glitch(1.2, 2.0)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.85)
	back.size = Vector2(1280, 720)
	layer.add_child(back)
	var text := Game.make_label("FATAL: res://scenes/level5.tscn not found\n\nbuild 0.0.4-dev  -  this level is still under construction",
		20, NOTE, 2)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.size = Vector2(1280, 200)
	text.position = Vector2(0, 280)
	layer.add_child(text)
	await get_tree().create_timer(4.0).timeout
	Game.change("title")
