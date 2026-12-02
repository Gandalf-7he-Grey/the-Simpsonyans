extends "res://tests/test_case.gd"
## Level specs are validated so a typo can never ship an impossible level.


func _flat(changes: Dictionary = {}) -> Dictionary:
	var spec := {"name": "flat", "cols": 40, "theme": "grass", "start": Vector2i(2, 9), "goal": Vector2i(38, 9),
		"gaps": [], "platforms": [], "spikes": [], "enemies": [], "donuts": [], "decor": []}
	spec.merge(changes, true)
	return spec


func test_shipped_levels_are_valid() -> void:
	for spec in Levels.all_levels() + [Levels.arena()]:
		check_eq(Levels.validate(spec), "", spec["name"])


func test_levels_have_content() -> void:
	for spec in Levels.all_levels():
		check(spec["donuts"].size() >= 10, "%s has donuts" % spec["name"])
		check(spec["enemies"].size() >= 4, "%s has enemies" % spec["name"])
		check(spec["spikes"].size() >= 2, "%s has spikes" % spec["name"])


func test_solid_grid() -> void:
	var spec := _flat({"gaps": [Vector2i(10, 11)], "platforms": [Vector3i(5, 7, 3)]})
	var solid := Levels.solid_cells(spec)
	check(solid.has(Vector2i(9, Levels.GROUND_ROW)), "ground left of the gap")
	check(not solid.has(Vector2i(10, Levels.GROUND_ROW)), "gap is open")
	check(solid.has(Vector2i(7, 7)), "platform tile")
	check(not solid.has(Vector2i(8, 7)), "platform ends")


func test_bad_specs_are_rejected() -> void:
	var bad := [
		{"gaps": [Vector2i(5, 8)]},                       # 4 wide
		{"gaps": [Vector2i(10, 11), Vector2i(12, 13)]},   # merges into 4
		{"enemies": [Vector2i(5, 3)]},                    # floating
		{"spikes": [Vector2i(5, 2)]},
		{"donuts": [Vector2i(60, 3)]},                    # outside
		{"donuts": [Vector2i(39, 5)]},                    # behind the goal
		{"platforms": [Vector3i(3, 9, 3)]},               # in the ground
		{"platforms": [Vector3i(3, 1, 3)]},               # too high
		{"gaps": [Vector2i(1, 3)]},                       # start over a pit
		{"goal": Vector2i(38, 3)},
		{"gaps": [Vector2i(20, 21)], "spikes": [Vector2i(18, 9)]},  # spike jump would land in the pit
		{"gaps": [Vector2i(20, 21)], "spikes": [Vector2i(23, 9)]},  # no room to land before the spike
		{"gaps": [Vector2i(10, 11)], "ice": [Vector3i(9, 10, 3)]},  # ice over a pit
		{"ice": [Vector3i(5, 7, 2)]},                     # ice in mid-air (no platform there)
		{"cars": [Vector2i(5, 3)]},                       # a floating car
	]
	for changes in bad:
		check(Levels.validate(_flat(changes)) != "", "rejected: %s" % str(changes))


func test_platforms_count_as_ground_for_enemies() -> void:
	var spec := _flat({"platforms": [Vector3i(5, 7, 3)], "enemies": [Vector2i(6, 6)]})
	check_eq(Levels.validate(spec), "")
