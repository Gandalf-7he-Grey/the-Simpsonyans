class_name BossHealth
extends RefCounted
## Base class for the boss HP stores.
##
## Subclasses keep their numbers in plain `int` members. A script instance stores members at a
## fixed address for its whole life, which is exactly what a memory scanner needs. (Godot ints are
## 64-bit; every value stays below 2^31, so 4-byte scans find them too.)

enum Integrity { OK, FAKE_BAR, BAD_SHIELD }

var max_hp: int = 1


func hp() -> int:
	return 0


func fraction() -> float:
	return 0.0


func is_defeated() -> bool:
	return hp() <= 0


func shield_code() -> int:
	return -1


func damage(_amount: int) -> void:
	pass


func heal(_amount: int) -> void:
	pass


func reset() -> void:
	pass


func heartbeat() -> Integrity:
	return Integrity.OK
