class_name Fx
extends RefCounted
## One-shot particle bursts and floating text.


static func burst(parent: Node, pos: Vector2, particle: String, color: Color, amount := 12,
		speed := 220.0, size := 0.25, life := 0.55, gravity := 500.0) -> void:
	var p := CPUParticles2D.new()
	p.texture = load("res://assets/particles/%s.png" % particle)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, gravity)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	p.position = pos
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


static func dust(parent: Node, pos: Vector2) -> void:
	burst(parent, pos, "smoke_04", Color(1, 1, 1, 0.7), 8, 120.0, 0.22, 0.45, -60.0)


static func popup(parent: Node, pos: Vector2, text: String, color: Color, size := 30) -> void:
	var label := Game.make_label(text, size, color, 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(160, 40)
	label.position = pos - Vector2(80, 20)
	label.z_index = 50
	parent.add_child(label)
	var tween := label.create_tween()
	tween.set_parallel()
	tween.tween_property(label, "position:y", label.position.y - 60.0, 0.9).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tween.chain().tween_callback(label.queue_free)
