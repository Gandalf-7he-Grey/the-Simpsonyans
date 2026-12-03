extends "res://tests/test_case.gd"
## Developer mode (title screen cheat code): unlimited lives and the snowball damage overrides.


func test_unlimited_lives_keep_the_count() -> void:
	var game: Node = load("res://scripts/game.gd").new()
	game.lives = 2
	check(game.lose_life(), "a life left after dying")
	check_eq(game.lives, 1, "normal play spends a life")
	game.dev_lives = true
	check(game.lose_life(), "unlimited lives always go back to the checkpoint")
	check_eq(game.lives, 1, "unlimited lives spend none")
	game.free()


func test_damage_override_only_when_set() -> void:
	var game: Node = load("res://scripts/game.gd").new()
	check_eq(game.dev_hit(false, 20), 20, "no override: the normal snowball")
	check_eq(game.dev_hit(true, 60), 60, "no override: the normal big snowball")
	game.dev_small_hit = 500
	check_eq(game.dev_hit(false, 20), 500, "small override")
	check_eq(game.dev_hit(true, 60), 60, "the small override leaves big snowballs alone")
	game.dev_big_hit = 9000
	check_eq(game.dev_hit(true, 60), 9000, "big override")
	game.free()
