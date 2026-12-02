class_name Edition
extends RefCounted
## One edition of the challenge. Each lives in res://editions/<key>.gd together with its own sealed
## flag, so an export can ship exactly one edition (the other is excluded by the export preset).

const THROW_COOLDOWN := 0.4

var key := "beginner"
var title := ""
var subtitle := ""
var boss_max_hp := 1000
var player_damage := 10     ## starting value of the (memory-editable) damage number
var damage_cap := -1        ## hard limit applied to that number; -1 = trust it
var rescue_at := 320        ## at or below this HP Xorowats grills khorovats: back to full HP (BossRescue)
var attack_interval := 2.4
var bullet_damage := 8
var skewer_damage := 12
var show_hp_number := true
var show_shield_code := false
var hints := true
var xor_health := false
var secret := PackedByteArray()
var sealed_flag := PackedByteArray()
## The 3rd flag (editions/sealed_score.gd): shown at the end for a score above
## ScoreBoard.SCORE_FLAG_ABOVE - a score nobody gets without editing memory. Empty = none.
var score_secret := PackedByteArray()
var sealed_score_flag := PackedByteArray()


static func load_by_key(edition_key: String) -> Edition:
	var script: GDScript = load("res://editions/%s.gd" % edition_key)
	return script.make()


## The exported game knows its edition from a feature tag; `-- --edition=<key>` overrides it.
static func load_current() -> Edition:
	var edition_key := "intermediate" if OS.has_feature("intermediate") else "beginner"
	if OS.is_debug_build():  # exported builds contain exactly one edition
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--edition="):
				edition_key = arg.get_slice("=", 1)
	return load_by_key(edition_key)


func effective_damage(raw: int) -> int:
	var amount := maxi(0, raw)
	return amount if damage_cap < 0 else mini(amount, damage_cap)


func new_health() -> BossHealth:
	if xor_health:
		return XorHealth.new(boss_max_hp)
	return PlainHealth.new(boss_max_hp)


func reveal_flag() -> String:
	return FlagBox.unseal(sealed_flag, secret)


func reveal_score_flag() -> String:
	return FlagBox.unseal(sealed_score_flag, score_secret)
