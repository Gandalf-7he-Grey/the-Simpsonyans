extends "res://tests/test_case.gd"
## FlagBox must open blobs sealed by tools/seal_flags.py (same scheme as the Python version).

const VECTOR_BLOB := "00010203040506075980762f36047389b5ee7b838779155cf3375a769c3cc1ff"
const VECTOR_SECRET := "756e69742d736563726574"


func test_unseals_the_python_test_vector() -> void:
	check_eq(FlagBox.unseal(VECTOR_BLOB.hex_decode(), VECTOR_SECRET.hex_decode()), "FLAG{godot_vector}")


func test_wrong_secret_gives_empty() -> void:
	check_eq(FlagBox.unseal(VECTOR_BLOB.hex_decode(), "nope".to_utf8_buffer()), "")


func test_tampered_or_short_blob_gives_empty() -> void:
	var blob := VECTOR_BLOB.hex_decode()
	blob[10] = blob[10] ^ 1
	check_eq(FlagBox.unseal(blob, VECTOR_SECRET.hex_decode()), "")
	check_eq(FlagBox.unseal(PackedByteArray([1, 2, 3]), VECTOR_SECRET.hex_decode()), "")


func test_shipped_editions_reveal_a_flag() -> void:
	for key in ["beginner", "intermediate"]:
		var edition := Edition.load_by_key(key)
		var flag := edition.reveal_flag()
		check(flag.contains("{") and flag.ends_with("}"), "%s flag unseals" % key)
		check(not edition.sealed_flag.get_string_from_utf8().contains(flag), "%s flag is not plain text" % key)


func test_level4_dev_room_flag_is_sealed() -> void:
	var sealed: GDScript = load("res://editions/sealed_level4.gd")
	var flag := FlagBox.unseal(sealed.BLOB.hex_decode(), sealed.secret())
	check(flag.begins_with("cyhub{") and flag.ends_with("}"), "the level 4 flag unseals")
	check(not FileAccess.get_file_as_string("res://editions/sealed_level4.gd").contains("cyhub"), "it is not plain text")


func test_decoy_flag_is_sealed_but_shouted() -> void:
	check(ShoutCrowd.DECOY.begins_with("cyhub{") and ShoutCrowd.DECOY.ends_with("}"), "the decoy unseals")
	check(ShoutCrowd.DECOY in ShoutCrowd.SHOUTS, "the traffic jam can shout it")
	for path in ["res://scripts/shout_crowd.gd", "res://editions/sealed_decoy.gd"]:
		check(not FileAccess.get_file_as_string(path).contains("cyhub"), "%s has no plain text flag" % path)


func test_level4_dev_room_is_out_of_jump_reach() -> void:
	var best := 0.0
	for hero in Game.HEROES:
		best = maxf(best, hero["jump"])
	var reach := best * best / (2.0 * Hero.GRAVITY)  # the highest a full jump lifts the feet
	var highest_floor := Levels.PLATFORM_ROWS.x * Levels.TILE  # the highest platform tops in any level
	check(highest_floor - reach * 1.5 > (Level4.DEV_ROOM.position.y + 1) * Levels.TILE,
		"even a stomp bounce from the top platform cannot reach the dev room")


func test_boss_is_unbeatable_by_normal_play() -> void:
	for key in ["beginner", "intermediate"]:
		var e := Edition.load_by_key(key)
		var per_donut := e.effective_damage(e.player_damage)
		# while Xorowats grills and throws, a perfect thrower lands only a few more donuts...
		var wait := BossRescue.COOK_TIME + BossRescue.FLIGHT_TIME
		var hits := ceili(wait / Edition.THROW_COOLDOWN) + 1
		check(e.rescue_at > hits * per_donut, "%s: the khorovats lands before a K.O." % key)
		# ...and while the boss eats he heals much faster than donuts hurt
		var heal_rate := BossRescue.HEAL_STEP / BossRescue.HEAL_TICK
		check(heal_rate > per_donut / Edition.THROW_COOLDOWN, "%s: eating outheals any thrower" % key)
		check(e.rescue_at < e.boss_max_hp, "%s: the rescue line is below full HP" % key)


func test_no_hero_can_finish_the_boss_by_normal_play() -> void:
	var scene: GDScript = load("res://scripts/boss_scene.gd")
	for key in ["beginner", "intermediate"]:
		var e := Edition.load_by_key(key)
		for hero in Game.HEROES:
			var biggest: int = scene.boss_damage(hero["boss_hit"], 4, hero, e)
			# from above the rescue line, no single hit (not even a big snowball) reaches 0...
			check(biggest <= e.rescue_at, "%s/%s: one hit cannot jump past the rescue" % [key, hero["name"]])
			# ...and below it the boss is shielded until Xorowats has healed him (boss_scene)
		if e.damage_cap >= 0:
			var lomer: Dictionary = Game.HEROES[0]
			check_eq(scene.boss_damage(99999, 1, lomer, e), lomer["boss_hit"], "%s: edited damage is capped" % key)


func test_hero_damage_table() -> void:
	var e := Edition.load_by_key("beginner")
	var scene: GDScript = load("res://scripts/boss_scene.gd")
	var want := {"Lomer": [25, 70], "Margo": [20, 60], "Brat": [20, 60], "Silvik": [8, 32]}
	for hero in Game.HEROES:
		var hit: int = hero["boss_hit"]
		check_eq([scene.boss_damage(hit, 1, hero, e), scene.boss_damage(hit, 4, hero, e)], want[hero["name"]], hero["name"])


func test_fight_numbers() -> void:
	for key in ["beginner", "intermediate"]:
		var e := Edition.load_by_key(key)
		check_eq(e.boss_max_hp, 1000, "%s boss HP" % key)
		check_eq(e.effective_damage(e.player_damage), 10, "%s donut damage" % key)
		check_eq(e.rescue_at, 320, "%s rescue line" % key)


func test_victory_screen_only_reveals_the_flag_for_a_defeated_boss() -> void:
	var victory: GDScript = load("res://scripts/victory_scene.gd")
	var e := Edition.load_by_key("beginner")
	var health := PlainHealth.new(e.boss_max_hp)
	check_eq(victory.flag_for(health, e), "", "boss alive -> no flag (e.g. --start=victory)")
	check_eq(victory.flag_for(null, e), "", "no fight at all -> no flag")
	health.current = 0
	check_eq(victory.flag_for(health, e), e.reveal_flag())


func test_intermediate_caps_damage() -> void:
	var e := Edition.load_by_key("intermediate")
	check_eq(e.effective_damage(2_000_000_000), e.damage_cap)
	var b := Edition.load_by_key("beginner")
	check_eq(b.effective_damage(99999), 99999)
	check_eq(b.effective_damage(-3), 0)
