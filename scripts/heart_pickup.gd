class_name HeartPickup
extends Area2D
## A bobbing pixel heart in the boss arena: touch it for a little HP. Blinks out after LIFETIME.

const HEAL := 20
const LIFETIME := 8.0
const BLINK_FROM := 5.5

var _time := 0.0
var _sprite: Sprite2D


static func make(at: Vector2) -> HeartPickup:
	var heart := HeartPickup.new()
	heart.position = at
	heart.collision_layer = 0
	heart.collision_mask = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 22.0
	shape.shape = circle
	heart.add_child(shape)
	heart._sprite = Sprite2D.new()
	heart._sprite.texture = load("res://assets/heart.png")
	heart.add_child(heart._sprite)
	heart.body_entered.connect(heart._on_body)
	return heart


func _process(delta: float) -> void:
	_time += delta
	_sprite.position.y = sin(_time * 4.0) * 6.0
	if _time > BLINK_FROM:
		_sprite.visible = int(_time * 10.0) % 2 == 0
	if _time > LIFETIME:
		queue_free()


func _on_body(body: Node) -> void:
	if not body is Hero or body.is_dead():
		return
	Game.player_hp = mini(Game.hero["max_hp"], Game.player_hp + HEAL)
	Fx.popup(get_parent(), global_position + Vector2(0, -30), "+%d HP" % HEAL, Color("ff7a9a"), 28)
	Fx.burst(get_parent(), global_position, "star_06", Color(1.0, 0.5, 0.65), 10, 200.0, 0.14)
	Game.sfx("coin", -4.0, 1.3)
	queue_free()
