extends RefCounted
## Beginner edition: the boss HP is one visible number in memory.

const Sealed := preload("res://editions/sealed_beginner.gd")
const SealedScore := preload("res://editions/sealed_score.gd")
const BOSS_HP := 1000


static func make() -> Edition:
	var e := Edition.new()
	e.key = "beginner"
	e.title = "BEGINNER EDITION"
	e.subtitle = "Doh! The boss has %d HP..." % BOSS_HP
	e.boss_max_hp = BOSS_HP
	e.player_damage = 10
	e.damage_cap = -1
	e.rescue_at = 320
	e.attack_interval = 2.4
	e.bullet_damage = 8
	e.skewer_damage = 12
	e.show_hp_number = true
	e.show_shield_code = false
	e.hints = true
	e.xor_health = false
	e.secret = Sealed.secret()
	e.sealed_flag = Sealed.BLOB.hex_decode()
	e.score_secret = SealedScore.secret()
	e.sealed_score_flag = SealedScore.BLOB.hex_decode()
	return e
