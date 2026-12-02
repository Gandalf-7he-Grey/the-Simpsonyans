class_name MetroDebris
extends Node2D
## Boss level, stage 2: the train rushes past metro junk while you fight on its roof.
## * Iron girders and tunnel lamps float by as short-lived platforms - jump on, ride a moment, jump
##   off before they leave the screen. Some carry a heart (`carry_heart`).
## * Low iron barriers slide along the roof after a warning: jump over them or take a hit.

const PLATFORM_SPEED := 250.0
const PLATFORM_EVERY := Vector2(2.2, 3.6)
const HEIGHTS := [520.0, 448.0, 376.0]  ## platform tops: low / middle / high
const BARRIER_EVERY := Vector2(7.5, 12.0)
const BARRIER_SPEED := 460.0
const WARN_TIME := 1.1
const ROOF_Y := 640.0
const SPAWN_X := 1320.0
const KINDS := {
	"girder": {"texture": "res://assets/metro/girder.png", "width": 192.0, "sprite_y": 0.0},
	"lamp": {"texture": "res://assets/metro/lamp.png", "width": 128.0, "sprite_y": -48.0},
}

var hero: Hero
var damage := 10
var platforms: Array[AnimatableBody2D] = []
var _platform_timer := 1.2
var _barrier_timer := 6.0
var _barriers: Array[Area2D] = []
var _last_height := -1


func setup(the_hero: Hero, hit_damage: int) -> void:
	hero = the_hero
	damage = hit_damage


func _physics_process(delta: float) -> void:
	_platform_timer -= delta
	if _platform_timer <= 0.0:
		_platform_timer = randf_range(PLATFORM_EVERY.x, PLATFORM_EVERY.y)
		_spawn_platform()
	_barrier_timer -= delta
	if _barrier_timer <= 0.0:
		_barrier_timer = randf_range(BARRIER_EVERY.x, BARRIER_EVERY.y)
		_warn_then_barrier()
	for platform in platforms.duplicate():
		platform.position.x -= PLATFORM_SPEED * delta  # AnimatableBody2D: the hero rides along
		if platform.position.x < -260.0:
			platforms.erase(platform)
			platform.queue_free()
	for barrier in _barriers.duplicate():
		barrier.position.x -= BARRIER_SPEED * delta
		if is_instance_valid(hero) and barrier.overlaps_body(hero):
			hero.hurt(damage, barrier.position.x + 60.0)
		if barrier.position.x < -80.0:
			_barriers.erase(barrier)
			barrier.queue_free()


func _spawn_platform() -> AnimatableBody2D:
	var kind := "girder" if randf() < 0.6 else "lamp"
	var info: Dictionary = KINDS[kind]
	var height := randi() % HEIGHTS.size()
	if height == _last_height:  # vary the heights so there is always somewhere new to jump
		height = (height + 1) % HEIGHTS.size()
	_last_height = height
	var body := AnimatableBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector2(SPAWN_X, HEIGHTS[height])
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(info["width"], 18)
	shape.shape = rect
	shape.position = Vector2(info["width"] / 2.0, 9)
	shape.one_way_collision = true
	body.add_child(shape)
	var sprite := Sprite2D.new()
	sprite.texture = load(info["texture"])
	sprite.centered = false
	sprite.position = Vector2(-4, info["sprite_y"] - 4)
	body.add_child(sprite)
	if kind == "lamp":
		var glow := PointLight2D.new()
		glow.texture = load("res://assets/particles/light_02.png")
		glow.texture_scale = 2.2
		glow.color = Color(1.0, 0.92, 0.7)
		glow.energy = 1.0
		glow.position = Vector2(info["width"] / 2.0, 30)
		body.add_child(glow)
	add_child(body)
	platforms.append(body)
	return body


## Puts a heart on a platform that is just coming in (so there is time to jump for it).
func carry_heart() -> bool:
	for platform in platforms:
		if platform.position.x > 900.0 and not platform.has_meta("heart"):
			platform.set_meta("heart", true)
			var width: float = 192.0 if platform.get_child(1).texture.resource_path.ends_with("girder.png") else 128.0
			platform.add_child(HeartPickup.make(Vector2(width / 2.0, -34)))
			return true
	return false


func _warn_then_barrier() -> void:
	var sign := Game.make_label("!", 48, Color("ff4d4d"), 8)
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.size = Vector2(60, 60)
	sign.position = Vector2(1200, ROOF_Y - 140.0)
	add_child(sign)
	Game.sfx("warn", -6.0)
	var blink := sign.create_tween().set_loops(5)
	blink.tween_property(sign, "modulate:a", 0.2, WARN_TIME / 10.0)
	blink.tween_property(sign, "modulate:a", 1.0, WARN_TIME / 10.0)
	await get_tree().create_timer(WARN_TIME).timeout
	sign.queue_free()
	var barrier := Area2D.new()
	barrier.collision_layer = 0
	barrier.collision_mask = 2
	barrier.position = Vector2(SPAWN_X, ROOF_Y)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(44, 72)
	shape.shape = rect
	shape.position = Vector2(0, -36)
	barrier.add_child(shape)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/metro/barrier.png")
	sprite.position = Vector2(0, -44)
	barrier.add_child(sprite)
	add_child(barrier)
	_barriers.append(barrier)
	Game.sfx("bump", -8.0, 0.6)
