class_name PlainHealth
extends BossHealth
## Beginner edition: the boss HP is one plain number. Find it, set it to 0, win.

var current: int = 0


func _init(max_value: int) -> void:
	max_hp = max_value
	current = max_value


func hp() -> int:
	return current


func fraction() -> float:
	return clampf(float(current) / float(max_hp), 0.0, 1.0)


func damage(amount: int) -> void:
	if amount > 0:
		current = maxi(0, current - amount)


func heal(amount: int) -> void:
	if amount > 0 and not is_defeated():
		current = mini(max_hp, current + amount)


func reset() -> void:
	current = max_hp
