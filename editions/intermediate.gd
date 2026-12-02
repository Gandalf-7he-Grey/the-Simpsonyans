extends RefCounted
## Intermediate edition: "Xorowats' XOR Shield" - the HP hides behind a rotating XOR key.

const Sealed := preload("res://editions/sealed_intermediate.gd")


static func make() -> Edition:
	var e := Edition.new()
	e.key = "intermediate"
	e.title = "INTERMEDIATE EDITION"
	e.subtitle = "Xorowats' XOR Shield"
	e.boss_max_hp = 1000
	e.player_damage = 10
	e.damage_cap = 10  # editing the damage number cannot win
	e.rescue_at = 320
	e.attack_interval = 1.7
	e.bullet_damage = 10
	e.skewer_damage = 14
	e.show_hp_number = false
	e.show_shield_code = true
	e.hints = false
	e.xor_health = true
	e.secret = Sealed.secret()
	e.sealed_flag = Sealed.BLOB.hex_decode()
	return e
