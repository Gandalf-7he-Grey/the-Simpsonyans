class_name BossRig
extends Node2D
## Mr. Antranig Vartanian flies a big pixel-art battle cruiser (original design): only his yellow
## head shows, inside the horned glass cockpit dome. A FreeBSD sticker sits on the front armour. A tractor beam
## reaches down to the floor so standing snowball throws (and rolling big snowballs) still land.
## Snowballs that hit the hurtbox (ship or beam) emit `donut_hit` with their power.

signal donut_hit(power: int)

const SHIP_FRAMES := 3
const LIGHT_STEP := 0.12  ## seconds per thruster-flicker frame
const FACE_OFFSET := Vector2(0, -78)  ## head centre inside the dome
const FACE_SCALE := 0.62
const SHIP_BOX := Vector2(480, 300)  ## dome + hull, wing tip to wing tip
const SHIP_BOX_AT := Vector2(0, -16)
const BEAM_TOP := 140.0  ## the emitter under the hull
const BEAM_BOTTOM := 256.0  ## the floor, when the ship is at its home height
const BEAM_BOX := Vector2(160, 116)
const STICKER_AT := Vector2(-60, 20)  ## top-left of the sticker on the front armour plate
const ENGINE_AT := Vector2(0, 150)  ## orange glow of the hover thrusters
## Where speech bubbles hang: above the dome.
const SPEECH_ANCHOR := Vector2(0, -190)

const CHEW_STEP := 0.12  ## seconds per mouth frame while eating khorovats
const ANGRY_TINT := Color(1.35, 0.6, 0.6)

var hurtbox: Area2D
var defeated := false
var chewing := false  ## set by BossRescue while he eats
var in_space := false  ## set before adding: no tractor beam, no floor glow (the end-game scoreboard)
var _attacking := false
var _face: Sprite2D
var _material: ShaderMaterial
var _idle_tex: Texture2D
var _attack_tex: Texture2D
var _front: Sprite2D
var _sticker: Sprite2D  ## the FreeBSD sticker, in higher resolution than the ship art
var _frames: Array[Texture2D] = []
var _beam: Polygon2D
var _engine: PointLight2D
var _time := 0.0


func _ready() -> void:
	_beam = Polygon2D.new()
	_beam.polygon = PackedVector2Array([Vector2(-40, BEAM_TOP), Vector2(40, BEAM_TOP),
		Vector2(110, BEAM_BOTTOM), Vector2(-110, BEAM_BOTTOM)])
	var top := Color(1.0, 0.62, 0.3, 0.42)
	var bottom := Color(1.0, 0.62, 0.3, 0.06)
	_beam.vertex_colors = PackedColorArray([top, top, bottom, bottom])
	_beam.visible = not in_space
	add_child(_beam)
	var back := Sprite2D.new()
	back.texture = load("res://assets/boss/ship_back.png")
	add_child(back)
	_idle_tex = load("res://assets/faces/boss_a_yellow_pixel.png")
	_attack_tex = load("res://assets/faces/boss_b_yellow_pixel.png")
	_face = Sprite2D.new()
	_face.texture = _idle_tex
	_face.position = FACE_OFFSET
	_face.scale = Vector2.ONE * FACE_SCALE
	_material = ShaderMaterial.new()
	_material.shader = load("res://scripts/toon.gdshader")
	_face.material = _material
	add_child(_face)
	for i in SHIP_FRAMES:
		_frames.append(load("res://assets/boss/ship_front_%d.png" % i))
	_front = Sprite2D.new()
	_front.texture = _frames[0]
	add_child(_front)
	_sticker = Sprite2D.new()
	_sticker.texture = load("res://assets/boss/bsd_sticker.png")
	_sticker.centered = false
	_sticker.position = STICKER_AT
	add_child(_sticker)
	var glow := PointLight2D.new()
	glow.texture = load("res://assets/particles/light_02.png")
	glow.texture_scale = 5.0
	glow.color = Color(1.0, 0.6, 0.3)
	glow.energy = 0.8
	glow.position = Vector2(0, BEAM_BOTTOM - 40.0)
	glow.visible = not in_space
	add_child(glow)
	_engine = PointLight2D.new()
	_engine.texture = load("res://assets/particles/light_02.png")
	_engine.texture_scale = 3.0
	_engine.color = Color(1.0, 0.55, 0.25)
	_engine.energy = 1.2
	_engine.position = ENGINE_AT
	add_child(_engine)
	hurtbox = Area2D.new()
	hurtbox.collision_layer = 8
	hurtbox.collision_mask = 2
	hurtbox.add_child(_box(SHIP_BOX, SHIP_BOX_AT))
	hurtbox.add_child(_box(BEAM_BOX, Vector2(0, (BEAM_TOP + BEAM_BOTTOM) / 2.0)))
	add_child(hurtbox)


static func _box(size: Vector2, at: Vector2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = at
	return shape


func _process(delta: float) -> void:
	_time += delta
	if defeated:  # thrusters out, beam off, the ship rocks and the head spins dizzy
		_front.texture = _frames[0]
		_beam.visible = false
		_engine.visible = false
		rotation = sin(_time * 5.0) * 0.06
		_face.rotation = sin(_time * 30.0) * 0.15
		return
	_front.texture = _frames[int(_time / LIGHT_STEP) % SHIP_FRAMES]
	_engine.energy = 1.0 + 0.3 * sin(_time * 23.0)
	_beam.modulate.a = 0.75 + 0.25 * sin(_time * 9.0)
	if chewing:
		_face.texture = _attack_tex if int(_time / CHEW_STEP) % 2 == 0 else _idle_tex
	else:
		_face.texture = _attack_tex if _attacking else _idle_tex


func head_position() -> Vector2:
	return global_position + FACE_OFFSET


func hit_by_donut(shot: Node) -> void:
	donut_hit.emit(shot.power if "power" in shot else 1)


func set_attacking(on: bool) -> void:
	_attacking = on


## Angry phase: the hull glows red.
func set_angry(on: bool) -> void:
	_front.modulate = ANGRY_TINT if on else Color.WHITE
	_sticker.modulate = _front.modulate


## White flash on a hit; pass a colour for other effects (green when Xorowats heals him).
func flash(color := Color.WHITE) -> void:
	_material.set_shader_parameter("flash_color", color)
	_material.set_shader_parameter("flash", 0.8)
	create_tween().tween_method(func(v: float) -> void: _material.set_shader_parameter("flash", v), 0.8, 0.0, 0.25)
	_face.scale = Vector2(1.06, 0.94) * FACE_SCALE
	create_tween().tween_property(_face, "scale", Vector2.ONE * FACE_SCALE, 0.18).set_trans(Tween.TRANS_BACK)


## Mr. Xorowats: the plain photo as a sticker, with a chef hat and a khorovats skewer.
static func make_xorowats() -> Node2D:
	var root := Node2D.new()
	var skewer := Sprite2D.new()
	skewer.texture = load("res://assets/skewer.png")
	skewer.rotation = deg_to_rad(-55)
	skewer.position = Vector2(70, 40)
	root.add_child(skewer)
	var face := Sprite2D.new()
	face.texture = load("res://assets/faces/xorowats_sticker_pixel.png")
	face.scale = Vector2(0.62, 0.62)
	root.add_child(face)
	var hat := Sprite2D.new()
	hat.texture = load("res://assets/chef_hat.png")
	hat.scale = Vector2(0.7, 0.7)
	hat.position = Vector2(0, -88)
	root.add_child(hat)
	var name_label := Game.make_label("MR. XOROWATS", 18, Color("c8ffd0"), 6)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size = Vector2(200, 24)
	name_label.position = Vector2(-100, 78)
	root.add_child(name_label)
	return root
