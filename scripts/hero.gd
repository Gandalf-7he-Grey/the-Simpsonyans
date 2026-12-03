class_name Hero
extends CharacterBody2D
## The player: run, variable-height jump with coyote time and jump buffering, snowball throwing
## (tap: a snowball; hold CHARGE_TIME seconds: a big snowball that rolls along the ground),
## knock-back and invulnerability, squash-and-stretch and an 8-frame walk cycle.

signal hurt_taken(amount: int)

const GRAVITY := 2600.0
const MAX_FALL := 1500.0
const COYOTE := 0.1
const JUMP_BUFFER := 0.12
const INVULNERABLE := 1.0
const STOMP_CONTACT_GRACE := 0.18
const STOMP_TOLERANCE := 30.0
const POSES := ["idle", "jump", "fall", "hurt", "cheer0", "cheer1", "attack1",
	"walk0", "walk1", "walk2", "walk3", "walk4", "walk5", "walk6", "walk7"]
const SPRITE_SCALE := 0.8
const CHARGE_TIME := 3.0  ## hold throw this long for a big rolling snowball
const CHARGE_SHOW := 0.3  ## the ball starts growing in front of him after this
const CHARGE_SPEED := 0.65  ## walking speed while pushing the growing ball
const PACK_EVERY := 0.45
const DROP_TIME := 0.3  ## Down on a one-way platform: ignore it this long, so the hero falls through
const FAST_FALL_GRAVITY := 3.0  ## Down in the air: gravity multiplier...
const FAST_FALL_MAX := 2100.0  ## ...and the faster top speed
const SLIDE_SPEED := 1.15  ## on ice / wet floor: sliding speed, as a fraction of walking speed

var stats: Dictionary
var facing := 1
var controls_enabled := true
var invuln := 0.0
var cheering := false
var _knock := 0.0
var _coyote := 0.0
var _buffer := 0.0
var _cooldown := 0.0
var _throw_pose := 0.0
var _anim := 0.0
var _was_on_floor := true
var _stomp_contact_grace := 0.0
var _previous_feet_y := 0.0
var _sprite: Sprite2D
var _material: ShaderMaterial
var _textures := {}
var _art_walk: Texture2D
var _art_jump: Texture2D
var _art_walk_frames := 0
var _art_jump_frames := 0
var _sprite_scale := SPRITE_SCALE
var _charge := -1.0  ## seconds the throw button has been held (-1: not charging)
var _charge_ready := false
var _charge_ball: Sprite2D
var _pack_timer := 0.0
var on_ice := false  ## set by the level every frame: standing on ice or a wet-floor puddle
var _slide_dir := 0  ## direction of the slide (0: not sliding); you cannot stop or turn on ice
var _slide_fx := 0.0
var _drop_timer := 0.0
var _fast_fall := false  ## Down was pressed in the air: dive until landing
## Set by level 1: nothing hurts him until the player first touches a control (an AFK start).
var afk_safe := false
var _dropped: Array[PhysicsBody2D] = []  ## platforms we are falling through right now


func setup(hero: Dictionary) -> void:
	stats = hero
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 10.0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 84)
	shape.shape = rect
	shape.position = Vector2(0, -42)
	add_child(shape)
	if hero.has("art_id"):
		var art_id: String = hero["art_id"]
		var sheet_info: Dictionary = Game.HERO_SHEETS[art_id]
		_sprite_scale = sheet_info["scale"]
		_textures["idle"] = Game.hero_texture(hero, "idle")
		_art_walk = load("res://assets/heroes/%s/%s_walk.png" % [art_id, art_id])
		_art_jump = load("res://assets/heroes/%s/%s_jump.png" % [art_id, art_id])
		_art_walk_frames = sheet_info["walk_frames"]
		_art_jump_frames = sheet_info["jump_frames"]
	else:
		for pose in POSES:
			_textures[pose] = load("res://assets/heroes/%s/%s.png" % [hero["id"], pose])
	_sprite = Sprite2D.new()
	_sprite.texture = _textures["idle"]
	_sprite.scale = Vector2.ONE * _sprite_scale
	_sprite.offset = Vector2(0, -_textures["idle"].get_height() / 2.0)  # feet at the body origin
	_material = ShaderMaterial.new()
	_material.shader = load("res://scripts/toon.gdshader")
	_material.set_shader_parameter("recolor_skin", true)
	_material.set_shader_parameter("skin_color", hero["skin"])
	_sprite.material = _material
	add_child(_sprite)


func is_dead() -> bool:
	return Game.player_hp <= 0


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	invuln = maxf(0.0, invuln - delta)
	_throw_pose = maxf(0.0, _throw_pose - delta)
	_stomp_contact_grace = maxf(0.0, _stomp_contact_grace - delta)
	if afk_safe:
		for action in ["left", "right", "jump", "down", "throw"]:
			if Input.is_action_pressed(action):
				afk_safe = false
	var dir := 0.0
	if controls_enabled and not is_dead():
		dir = Input.get_axis("left", "right")
	if dir != 0.0:
		facing = 1 if dir > 0.0 else -1
	_knock = move_toward(_knock, 0.0, 1800.0 * delta)
	var pushing := CHARGE_SPEED if _charge >= CHARGE_SHOW else 1.0
	if on_ice and is_on_floor():  # slippery: keep sliding the same way until the ice ends
		if _slide_dir == 0:
			_slide_dir = (1 if velocity.x > 0.0 else -1) if absf(velocity.x) > 20.0 else facing
			Game.sfx("snow_throw", -9.0, 0.55)
		facing = _slide_dir
		velocity.x = _slide_dir * _speed() * SLIDE_SPEED + _knock
		_slide_fx -= delta
		if _slide_fx <= 0.0:
			_slide_fx = 0.07
			Fx.burst(get_parent(), global_position + Vector2(-_slide_dir * 14.0, -2), "circle_05",
				Color(0.85, 0.95, 1.0, 0.85), 2, 70.0, 0.05, 0.3, 200.0)
	else:
		if is_on_floor():
			_slide_dir = 0
		velocity.x = dir * _speed() * pushing + _knock

	_coyote = COYOTE if is_on_floor() else _coyote - delta
	_buffer = JUMP_BUFFER if controls_enabled and Input.is_action_just_pressed("jump") else _buffer - delta
	if _buffer > 0.0 and _coyote > 0.0 and not is_dead():
		_jump()
	if not Input.is_action_pressed("jump") and velocity.y < -_jump_force() * 0.45:
		velocity.y = -_jump_force() * 0.45  # let go early -> shorter hop
	var down_press := controls_enabled and not is_dead() and Input.is_action_just_pressed("down")
	if is_on_floor():
		_fast_fall = false
		if down_press:
			_drop_through_platform()  # falls off at the normal speed...
	elif down_press:
		_fast_fall = true  # ...a press while already in the air dives fast, until he lands
	_tick_drop(delta)
	var fast_fall := _fast_fall
	if fast_fall:
		velocity.y = maxf(velocity.y, 200.0)  # Down mid-jump stops the rise at once
	var gravity := GRAVITY * (FAST_FALL_GRAVITY if fast_fall else 1.0)
	velocity.y = minf(velocity.y + gravity * delta, FAST_FALL_MAX if fast_fall else MAX_FALL)
	var previous_feet_y := global_position.y
	move_and_slide()
	_previous_feet_y = previous_feet_y

	if is_on_floor() and not _was_on_floor:
		_squash(Vector2(1.18, 0.82))
		Fx.dust(get_parent(), global_position)
	_was_on_floor = is_on_floor()
	_handle_throw(delta)
	_animate(delta)


## Falls through the one-way platform under the feet. Solid ground is never one-way, so on the
## ground nothing happens.
func _drop_through_platform() -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var shape := hit.get_collider_shape() as CollisionShape2D
		var body := hit.get_collider() as PhysicsBody2D
		if shape == null or body == null or not shape.one_way_collision or hit.get_normal().y > -0.5:
			continue
		if not _dropped.has(body):
			add_collision_exception_with(body)
			_dropped.append(body)
		_drop_timer = DROP_TIME
	if not _dropped.is_empty():
		position.y += 2.0
		velocity.y = maxf(velocity.y, 120.0)


func _tick_drop(delta: float) -> void:
	if _dropped.is_empty():
		return
	_drop_timer -= delta
	if _drop_timer > 0.0:
		return
	for body in _dropped:
		if is_instance_valid(body):
			remove_collision_exception_with(body)
	_dropped.clear()


func _jump() -> void:
	velocity.y = -_jump_force()
	_buffer = 0.0
	_coyote = 0.0
	_squash(Vector2(0.82, 1.18))
	Game.sfx("jump", -6.0)


## Tap: throw a snowball at once. Keep holding: a big snowball grows; let go once it is ready
## (after CHARGE_TIME seconds) and it rolls away.
func _handle_throw(delta: float) -> void:
	if not controls_enabled or is_dead():
		_cancel_charge()
		return
	if Input.is_action_just_pressed("throw"):
		if _cooldown <= 0.0:
			_throw()
		_cancel_charge()
		_charge = 0.0
	elif _charge >= 0.0 and Input.is_action_pressed("throw"):
		_charge += delta
		_grow_charge(delta)
	elif _charge >= 0.0:
		if _charge_ready:
			_roll_big_snowball()
		_cancel_charge()


func _throw() -> void:
	_cooldown = Edition.THROW_COOLDOWN
	_throw_pose = 0.18
	var shot := SnowballShot.new()
	shot.setup(facing)
	shot.enemy_power = stats.get("strength", 1)
	shot.position = position + Vector2(facing * 34, -56)
	get_parent().add_child(shot)
	Game.sfx("snow_throw", -3.0, randf_range(0.92, 1.1))


func _grow_charge(delta: float) -> void:
	if _charge < CHARGE_SHOW:
		return
	if _charge_ball == null:
		_charge_ball = Sprite2D.new()
		_charge_ball.texture = load("res://assets/snowball_big.png")
		add_child(_charge_ball)
	var k := clampf((_charge - CHARGE_SHOW) / (CHARGE_TIME - CHARGE_SHOW), 0.0, 1.0)
	var radius := lerpf(8.0, BigSnowball.RADIUS, k)
	var pulse := 1.0 + (sin(_charge * 18.0) * 0.05 if _charge_ready else 0.0)
	_charge_ball.scale = Vector2.ONE * BigSnowball.sprite_scale(radius) * pulse
	_charge_ball.position = Vector2(facing * (radius + 14.0), -radius)
	_charge_ball.rotation += velocity.x / radius * delta  # it rolls as he pushes it
	_charge_ball.modulate = Color(1.15, 1.2, 1.35) if _charge_ready and int(_charge * 8.0) % 2 == 0 else Color.WHITE
	if _charge_ready:
		return
	_pack_timer -= delta
	if _pack_timer <= 0.0:
		_pack_timer = PACK_EVERY
		Game.sfx("snow_pack", -9.0, randf_range(0.9, 1.1))
	if k >= 1.0:
		_charge_ready = true
		Game.sfx("snow_ready", -5.0)
		Fx.burst(get_parent(), global_position + _charge_ball.position, "star_06", Color(0.8, 0.95, 1.0), 12, 220.0,
			0.14, 0.5, 0.0)


func _roll_big_snowball() -> void:
	var ball := BigSnowball.new()
	ball.setup(facing)
	ball.position = position + Vector2(facing * (BigSnowball.RADIUS + 14.0), -BigSnowball.RADIUS - 1.0)
	get_parent().add_child(ball)
	_throw_pose = 0.25
	_squash(Vector2(1.12, 0.88))
	Game.sfx("snow_big", -2.0)


func _cancel_charge() -> void:
	_charge = -1.0
	_charge_ready = false
	_pack_timer = 0.0
	if _charge_ball:
		_charge_ball.queue_free()
		_charge_ball = null


## Developer mode can override the jump force and the run speed (0: the hero's own).
func _jump_force() -> float:
	return Game.dev_jump if Game.dev_jump > 0 else stats["jump"]


func _speed() -> float:
	return Game.dev_speed if Game.dev_speed > 0 else stats["speed"]


## Returns true when the hit landed (not invulnerable).
func hurt(amount: int, from_x: float) -> bool:
	if invuln > 0.0 or is_dead() or afk_safe or Game.dev_god:
		return false
	Game.player_hp = maxi(0, Game.player_hp - amount)
	invuln = INVULNERABLE
	_knock = 420.0 if global_position.x >= from_x else -420.0
	velocity.y = minf(velocity.y, -420.0)
	_material.set_shader_parameter("flash", 0.9)
	create_tween().tween_method(func(v: float) -> void: _material.set_shader_parameter("flash", v), 0.9, 0.0, 0.25)
	Game.sfx("hurt", -2.0)
	hurt_taken.emit(amount)
	return true


func bounce() -> void:
	velocity.y = -_jump_force() * 0.72
	_fast_fall = false  # a diving stomp still bounces up
	_stomp_contact_grace = STOMP_CONTACT_GRACE
	_squash(Vector2(0.85, 1.15))


func is_stomp_contact_protected() -> bool:
	return _stomp_contact_grace > 0.0


func is_descending_toward_enemy(enemy_top: float) -> bool:
	return velocity.y > 60.0 and _previous_feet_y <= enemy_top + STOMP_TOLERANCE


func is_stomping(enemy_top: float) -> bool:
	return is_descending_toward_enemy(enemy_top) and global_position.y >= enemy_top - STOMP_TOLERANCE


func _squash(target: Vector2) -> void:
	_sprite.scale = target * _sprite_scale
	create_tween().tween_property(_sprite, "scale", Vector2.ONE * _sprite_scale, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _animate(delta: float) -> void:
	var pose := "idle"
	if cheering:
		_anim += delta * 4.0
		pose = "cheer%d" % (int(_anim) % 2)
	elif is_dead() or invuln > 0.7:
		pose = "hurt"
	elif _throw_pose > 0.0:
		pose = "attack1"
	elif not is_on_floor():
		if stats.has("art_id"):
			_anim += delta * 8.0
		pose = "jump" if velocity.y < 0.0 else "fall"
	elif absf(velocity.x) > 10.0:
		_anim += delta * absf(velocity.x) / 26.0
		pose = "walk%d" % (int(_anim) % 8)
	if stats.has("art_id"):
		if pose == "jump" or pose == "fall":
			_sprite.texture = _art_jump
			_sprite.hframes = _art_jump_frames
			_sprite.frame = int(_anim) % _art_jump_frames
		elif pose.begins_with("cheer"):
			_sprite.texture = _art_walk
			_sprite.hframes = _art_walk_frames
			_sprite.frame = int(_anim * 2.0) % _art_walk_frames
		elif pose.begins_with("walk"):
			_sprite.texture = _art_walk
			_sprite.hframes = _art_walk_frames
			_sprite.frame = int(pose.trim_prefix("walk")) % _art_walk_frames
		else:
			_sprite.texture = _textures["idle"]
			_sprite.hframes = 1
			_sprite.frame = 0
	else:
		_sprite.texture = _textures[pose]
	_sprite.flip_h = facing < 0
	_sprite.rotation = -0.12 * _slide_dir if _slide_dir != 0 and is_on_floor() else 0.0  # leaning into a slide
	_sprite.modulate.a = 0.45 if invuln > 0.0 and int(invuln * 14.0) % 2 == 1 else 1.0
