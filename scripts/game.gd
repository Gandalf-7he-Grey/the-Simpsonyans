extends Node
## Autoload "Game": the edition, the current run (hero, HP, score), scene changes with a fade,
## sound effects and a few organiser/debug hooks.
##
## Memory-editable numbers live here as plain `int` members (fixed addresses for the whole run):
##   player_hp      your own HP (god mode)
##   damage_points  how hard a donut hits the boss (capped in the intermediate edition)
## The boss HP store (`boss_health`) also lives here, so a retry keeps the same addresses.

## Heroes keep their original IDs for saves and command-line selection; art_id selects their
## provided character spritesheets.
const HEROES := [
	## strength: how hard snowballs hit ordinary enemies. boss_hit / boss_big_hit: damage to the boss
	## per snowball / big rolling snowball (the boss is shielded while Xorowats rescues him, so no
	## hero can K.O. him by normal play - see tests/test_flagbox.gd)
	{"id": "gus", "art_id": "Homer", "name": "Lomer", "boss_hit": 25, "boss_big_hit": 70, "speed": 270.0, "jump": 1110.0, "max_hp": 170, "strength": 2,
		"skin": Color(1, 0, 1), "blurb": "The dad. Slow, but the strongest."},
	{"id": "rosa", "art_id": "Marge", "name": "Margo", "boss_hit": 20, "boss_big_hit": 60, "speed": 330.0, "jump": 1150.0, "max_hp": 115, "strength": 1,
		"skin": Color(1, 0, 1), "blurb": "The mom. Calm and steady."},
	{"id": "milo", "art_id": "Bart", "name": "Brat", "boss_hit": 20, "boss_big_hit": 60, "speed": 460.0, "jump": 1200.0, "max_hp": 85, "strength": 1,
		"skin": Color(1, 0, 1), "blurb": "The son. The fastest of all."},
	{"id": "ivy", "art_id": "Lisa", "name": "Silvik", "boss_hit": 8, "boss_big_hit": 32, "speed": 380.0, "jump": 1180.0, "max_hp": 100, "strength": 1,
		"skin": Color(1, 0, 1), "blurb": "The daughter. Agile and clever."},
]
const HERO_SHEETS := {
	"Homer": {"walk_frames": 8, "jump_frames": 4, "scale": 1.8},
	"Marge": {"walk_frames": 8, "jump_frames": 3, "scale": 1.95},
	"Bart": {"walk_frames": 7, "jump_frames": 3, "scale": 1.8},
	"Lisa": {"walk_frames": 8, "jump_frames": 3, "scale": 1.8},
}
const MUSIC_DB := -3.0  ## music sits under the sound effects
const MASTER_DB := -0.92  ## the whole game's starting volume: 90% on the pause menu's volume slider
const SCENES := {
	"title": "res://scenes/title.tscn", "intro": "res://scenes/intro.tscn", "select": "res://scenes/select.tscn", "level": "res://scenes/level.tscn", "metro": "res://scenes/metro.tscn",
	"boss": "res://scenes/boss.tscn", "victory": "res://scenes/victory.tscn",
	"scores": "res://scenes/scores.tscn",
}
const PLAY_SCENES := ["level", "metro", "boss"]  ## where the DEV panel shows (developer mode)
const BINDINGS := {
	"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D], "jump": [KEY_SPACE, KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S],
	"throw": [KEY_X, KEY_J, KEY_Z, KEY_CTRL], "pause": [KEY_P, KEY_ESCAPE], "accept": [KEY_ENTER, KEY_KP_ENTER],
	"quit": [KEY_Q],
}

## Shortcuts allowed in exported (release) builds; never "victory".
const RELEASE_STARTS := ["title", "intro", "select", "level1", "level2", "metro", "boss"]
## Kenney Pixel is drawn on a 16-unit grid: font sizes that are multiples of 16 stay crisp.
const FONT_GRID := 16
## Its capitals are ~60% the height of a regular font's at the same size.
const FONT_SCALE := 1.6

var edition: Edition
var hero: Dictionary = HEROES[0]
var changing := false  ## a scene change (fade) is in progress
var level_index := 0
var score := 0
const MAX_LIVES := 3
## Lives left in this run. Dying (or restarting from the pause menu) costs one and sends you back
## to the checkpoint: the start of the level you are on. With no lives left the whole run restarts.
var lives := MAX_LIVES
var checkpoint := "level"  ## scene key of the current level's start: "level", "metro" or "boss"
var _checkpoint_score := 0
## Where the hero select screen leads: "" starts a new run, otherwise the next level of this run.
var after_select := ""
var player_hp: int = 100
var damage_points: int = 1
var boss_health: BossHealth
var font: FontFile
var args := {}
## Developer (editor) mode, for this session: turned on by the title screen's cheat code
## (title_scene.gd DEV_CODE). DevPanel edits these; the game reads them.
var dev_mode := false
var dev_god := false  ## unlimited HP: nothing hurts the hero
var dev_lives := false  ## unlimited lives: dying costs none
var dev_small_hit := 0  ## damage of a snowball (0: the normal damage)
var dev_big_hit := 0  ## damage of a big rolling snowball (0: the normal damage)
var dev_jump := 0  ## jump force (0: the hero's own, 1110-1200)
var dev_speed := 0  ## run speed (0: the hero's own, 270-460)
var dev_level4 := false  ## after the victory screen, go on to Level 4 (under construction)
var _dev_panel: CanvasLayer

var _fade: ColorRect
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []  ## two players, so tracks can crossfade
var _music_track := ""
var _telemetry_path := ""
var _telemetry_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.set_bus_volume_db(0, MASTER_DB)
	_setup_input()
	edition = Edition.load_current()
	args = _parse_args()
	_setup_theme()
	_setup_fade()
	for i in 6:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	for i in 2:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_music.append(player)
	if args.has("hero"):
		hero = hero_by_id(args["hero"])
	start_run(hero)
	if OS.is_debug_build():
		_telemetry_path = args.get("telemetry", "")
		if args.has("screenshot"):
			_screenshot_later(args["screenshot"], float(args.get("screenshot-delay", "1.5")))
		if args.has("smoke"):
			add_child(load("res://scripts/smoke_test.gd").new())
	if args.has("start") and (OS.is_debug_build() or args["start"] in RELEASE_STARTS):
		jump_to.call_deferred(args["start"])


func _parse_args() -> Dictionary:
	var out := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var parts := arg.substr(2).split("=", true, 1)
			out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out


func _setup_input() -> void:
	for action in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code in BINDINGS[action]:
			var event := InputEventKey.new()
			event.keycode = code
			InputMap.action_add_event(action, event)


func _setup_theme() -> void:
	font = load("res://assets/fonts/Kenney_Pixel.ttf")
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE  # crisp pixel text
	# project.godot sets this font as gui/theme/custom_font, so labels under CanvasLayer/Node2D
	# parents (where Window themes do not reach) use it too.
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = text_size(24)
	get_tree().root.theme = theme


func _setup_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.03, 0.1, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)


func hero_by_id(id: String) -> Dictionary:
	for h in HEROES:
		if h["id"] == id:
			return h
	return HEROES[0]


func hero_texture(hero: Dictionary, pose: String) -> Texture2D:
	if hero.has("art_id"):
		var art_id: String = hero["art_id"]
		if pose == "idle":
			return load("res://assets/heroes/%s/%s.png" % [art_id, art_id])
		var is_jump := pose == "jump" or pose == "fall"
		var suffix := "_jump" if is_jump else "_walk"
		var sheet_path := "res://assets/heroes/%s/%s%s.png" % [art_id, art_id, suffix]
		var sheet: Texture2D = load(sheet_path)
		var frame_count: int = HERO_SHEETS[art_id]["jump_frames" if is_jump else "walk_frames"]
		var frame := 0
		if pose.begins_with("cheer"):
			frame = int(pose.trim_prefix("cheer")) * 2
		elif pose.begins_with("walk"):
			frame = int(pose.trim_prefix("walk"))
		var frame_size := Vector2(sheet.get_width() / frame_count, sheet.get_height())
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(Vector2(frame % frame_count, 0) * frame_size, frame_size)
		return atlas
	return load("res://assets/heroes/%s/%s.png" % [hero["id"], pose])


## A fresh run: full HP, the edition's starting damage, a new boss.
func start_run(chosen: Dictionary) -> void:
	hero = chosen
	score = 0
	level_index = 0
	lives = MAX_LIVES
	checkpoint = "level"
	_checkpoint_score = 0
	after_select = ""
	player_hp = chosen["max_hp"]
	damage_points = edition.player_damage
	boss_health = edition.new_health()


## Each level start is a checkpoint (the level calls this when it loads).
func set_checkpoint(scene_key: String) -> void:
	if checkpoint != scene_key or _checkpoint_score > score:
		_checkpoint_score = score
	checkpoint = scene_key


## The hero picked for the next level of a run that is already going.
func choose_hero(chosen: Dictionary) -> void:
	hero = chosen
	player_hp = chosen["max_hp"]


## Spends a life. True: go back to the checkpoint. False: no lives left - the run is over.
func lose_life() -> bool:
	if not dev_lives:
		lives = maxi(0, lives - 1)
	return lives > 0


## Developer mode's snowball damage, when set; otherwise the normal damage.
func dev_hit(big: bool, normal: int) -> int:
	var hit := dev_big_hit if big else dev_small_hit
	return hit if hit > 0 else normal


## Developer mode on: from now on the DEV panel shows in every level.
func enable_dev() -> void:
	dev_mode = true
	if _dev_panel == null:
		_dev_panel = DevPanel.new()
		_dev_panel.visible = false
		add_child(_dev_panel)


## While playing, the mouse is hidden - except in developer mode, where it works the DEV panel.
func _show_dev(playing: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if playing and not dev_mode else Input.MOUSE_MODE_VISIBLE
	if _dev_panel:
		_dev_panel.visible = playing


## Back to the start of this level - after picking a hero again on the select screen. The score
## is kept: everything collected before dying still counts, and the level's donuts and enemies
## can be collected again.
func retry_checkpoint() -> void:
	player_hp = hero["max_hp"]
	after_select = checkpoint
	change("select")


## A whole new run (no lives left): pick a hero, then level 1.
func restart_run() -> void:
	start_run(hero)
	change("select")


func change(scene_key: String) -> void:
	if changing:
		return  # ignore double presses while fading
	changing = true
	get_tree().paused = false
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.25)
	tween.tween_callback(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file(SCENES[scene_key])
		_show_dev(scene_key in PLAY_SCENES))
	tween.tween_property(_fade, "color:a", 0.0, 0.35)
	tween.tween_callback(func() -> void: changing = false)


func jump_to(start: String) -> void:
	match start:
		"level1", "level2":
			level_index = 0 if start == "level1" else 1
			change("level")
		_:
			if SCENES.has(start):
				change(start)


func sfx(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(sound):
		_streams[sound] = load("res://assets/sfx/%s.ogg" % sound)
	for player in _players:
		if not player.playing:
			player.stream = _streams[sound]
			player.volume_db = volume_db
			player.pitch_scale = pitch
			player.play()
			return


## Plays a looping music track from assets/music (crossfades from the current one).
## Calling it again with the track that is already playing does nothing, so retries keep the music.
func play_music(track: String, volume_db := MUSIC_DB) -> void:
	if track == _music_track:
		return
	_music_track = track
	var old := _music[0]
	var new := _music[1]
	_music.reverse()
	_fade_music(old, -40.0, 0.8, true)
	var stream: AudioStreamOggVorbis = load("res://assets/music/%s.ogg" % track)
	stream.loop = true
	new.stream = stream
	new.volume_db = -40.0
	new.play()
	_fade_music(new, volume_db, 0.8, false)


func stop_music(seconds := 0.8) -> void:
	_music_track = ""
	for player in _music:
		_fade_music(player, -40.0, seconds, true)


func _fade_music(player: AudioStreamPlayer, to_db: float, seconds: float, stop_after: bool) -> void:
	if not player.playing:
		return
	var tween := create_tween()
	tween.tween_property(player, "volume_db", to_db, seconds)
	if stop_after:
		tween.tween_callback(player.stop)


## Maps a regular-font size to the nearest crisp pixel-font size (a multiple of FONT_GRID).
static func text_size(size: int) -> int:
	return maxi(FONT_GRID, roundi(size * FONT_SCALE / FONT_GRID) * FONT_GRID)


func make_label(text: String, size: int, color := Color.WHITE, outline := 8) -> Label:
	var label := Label.new()
	var pixel_size := text_size(size)
	label.text = text
	label.add_theme_font_size_override("font_size", pixel_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.04))
	# at most two font pixels of outline, so small text stays readable
	label.add_theme_constant_override("outline_size", mini(outline, pixel_size / 8))
	return label


func _process(delta: float) -> void:
	if _telemetry_path.is_empty():
		return
	_telemetry_timer -= delta
	var scene := get_tree().current_scene
	if _telemetry_timer <= 0.0 and scene and scene.has_method("displayed_shield_code"):
		_telemetry_timer = 0.05
		var file := FileAccess.open(_telemetry_path, FileAccess.WRITE)
		if file:
			file.store_string(str(scene.displayed_shield_code()))


func _screenshot_later(path: String, delay: float) -> void:
	await get_tree().create_timer(delay, true, false, true).timeout
	get_viewport().get_texture().get_image().save_png(path)
	if args.has("quit-after-screenshot"):
		get_tree().quit()
