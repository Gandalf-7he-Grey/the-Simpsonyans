extends "res://tests/test_case.gd"
## Boss HP stores: the beginner's plain number and the intermediate's XOR shield.


func test_plain_starts_full_and_floors_at_zero() -> void:
	var h := PlainHealth.new(1000)
	check_eq(h.hp(), 1000)
	h.damage(3)
	check_eq(h.hp(), 997)
	h.damage(5000)
	check_eq(h.hp(), 0)
	check(h.is_defeated(), "defeated at 0")


func test_plain_heal_caps_and_dead_stays_dead() -> void:
	var h := PlainHealth.new(10)
	h.damage(4)
	h.heal(100)
	check_eq(h.hp(), 10)
	h.damage(10)
	h.heal(5)
	check_eq(h.hp(), 0, "a defeated boss cannot be healed")


func test_plain_memory_edit_to_zero_defeats() -> void:
	var h := PlainHealth.new(99999)
	h.current = 0  # what a memory scanner does
	check(h.is_defeated(), "editing the value wins")
	check_eq(h.fraction(), 0.0)


func test_plain_reset_and_negative_damage() -> void:
	var h := PlainHealth.new(10)
	h.damage(-5)
	check_eq(h.hp(), 10)
	h.damage(7)
	h.reset()
	check_eq(h.hp(), 10)
	check_eq(h.heartbeat(), BossHealth.Integrity.OK)
	check_eq(h.shield_code(), -1)


func test_xor_hides_the_hp() -> void:
	var h := XorHealth.new(1_000_000, 7)
	check_eq(h.hp(), 1_000_000)
	check(h.enc != 1_000_000 and h.key != 1_000_000, "stored values are not the plain HP")
	check_eq(h.enc ^ h.key, 1_000_000)
	check_eq(h.shield_code(), h.enc & 0xFFFFFFFF)
	check(h.enc < (1 << 31) and h.enc >= 0, "fits a 4-byte scan")


func test_xor_damage_heal_and_rekey() -> void:
	var h := XorHealth.new(1_000_000, 7)
	h.damage(1)
	check_eq(h.hp(), 999_999)
	h.heal(50)
	check_eq(h.hp(), 1_000_000)
	var before := [h.enc, h.key]
	h.rekey()
	check(before != [h.enc, h.key], "rekey changes the pair")
	check_eq(h.hp(), 1_000_000)
	check_eq(h.heartbeat(), BossHealth.Integrity.OK)


func test_xor_intended_solution_wins_and_is_not_repaired() -> void:
	var h := XorHealth.new(2_000_000_000, 3)
	h.enc = h.key
	check(h.is_defeated(), "enc == key means HP 0")
	check_eq(h.heartbeat(), BossHealth.Integrity.OK)
	check(h.is_defeated(), "still defeated after the heartbeat")
	h.heal(500)
	check_eq(h.hp(), 0, "no healing after defeat")


func test_xor_garbage_is_repaired_at_the_shipped_max_hp() -> void:
	for garbage in [0, 1, 123456]:
		var h := XorHealth.new(2_000_000_000, 11)
		h.enc = garbage
		check_eq(h.heartbeat(), BossHealth.Integrity.BAD_SHIELD, "garbage %d" % garbage)
		check_eq(h.hp(), 2_000_000_000)


func test_xor_stale_key_is_repaired() -> void:
	var h := XorHealth.new(1_000_000, 5)
	var stale := h.key
	h.rekey()
	h.enc = stale
	check_eq(h.heartbeat(), BossHealth.Integrity.BAD_SHIELD)
	check_eq(h.hp(), 1_000_000)


func test_xor_bar_is_a_coarse_decoy() -> void:
	var h := XorHealth.new(2_000_000_000, 9)
	check_eq(h.bar, 1000)
	check((h.enc ^ h.bar) != h.key, "the bar cannot reveal the key")
	h.bar = 0
	check_eq(h.fraction(), 0.0)
	check(not h.is_defeated(), "editing the bar does not win")
	check_eq(h.heartbeat(), BossHealth.Integrity.FAKE_BAR)
	check_eq(h.fraction(), 1.0)


func test_xor_reset_keeps_working() -> void:
	var h := XorHealth.new(1_000_000, 2)
	h.damage(500)
	h.reset()
	check_eq(h.hp(), 1_000_000)
	check_eq(h.heartbeat(), BossHealth.Integrity.OK)
