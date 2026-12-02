extends "res://tests/test_case.gd"
## The end-of-game scoreboard: messages per score range, the 3rd (score) flag threshold, the board.


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _lines_from(low: int) -> Array:
	for entry in ScoreBoard.MESSAGES:
		if entry[0] == low:
			return entry[1]
	return []


func test_messages_match_the_score_range() -> void:
	var cases := {0: 0, 999: 0, 1000: 1000, 1500: 1000, 2999: 2000, 3000: 3000, 4999: 4000, 5000: 5000,
		123456: 5000, ScoreBoard.SCORE_FLAG_ABOVE + 1: 5000}
	for score in cases:
		for seed_value in 5:
			var line := ScoreBoard.message_for(score, _rng(seed_value))
			check(_lines_from(cases[score]).has(line), "%d -> a line from the %d+ range (got %s)" % [score, cases[score], line])


func test_every_range_has_lines() -> void:
	check_eq(ScoreBoard.MESSAGES.size(), 6)
	for entry in ScoreBoard.MESSAGES:
		check(entry[1].size() >= 8, "%d+ has at least 8 lines" % entry[0])


func test_score_flag_only_above_the_threshold() -> void:
	var e := Edition.load_by_key("beginner")
	check_eq(ScoreBoard.score_flag(5000, e), "", "a normal score gets no flag")
	check_eq(ScoreBoard.score_flag(ScoreBoard.SCORE_FLAG_ABOVE, e), "", "exactly the threshold is not above it")
	var flag := ScoreBoard.score_flag(ScoreBoard.SCORE_FLAG_ABOVE + 1, e)
	check(flag.contains("{") and flag.ends_with("}"), "above the threshold the sealed score flag opens")
	check_eq(flag, e.reveal_score_flag())
	check(not e.sealed_score_flag.get_string_from_utf8().contains(flag), "score flag is not plain text")
	check(flag != e.reveal_flag(), "the score flag is its own flag")


func test_format_score() -> void:
	check_eq(ScoreBoard.format_score(0), "0")
	check_eq(ScoreBoard.format_score(999), "999")
	check_eq(ScoreBoard.format_score(1500), "1,500")
	check_eq(ScoreBoard.format_score(1000000000000001), "1,000,000,000,000,001")
	check_eq(ScoreBoard.format_score(-12345), "-12,345")


func test_board_has_ten_rows_and_ranks_the_player() -> void:
	for seed_value in 20:
		for score in [0, 800, 4000, 20000, ScoreBoard.SCORE_FLAG_ABOVE + 1]:
			var board := ScoreBoard.make_board("YOU - LOMER", score, _rng(seed_value))
			var rows: Array = board["rows"]
			check_eq(rows.size(), ScoreBoard.TOP_ROWS, "10 lines on the board")
			var you := rows.filter(func(r: Dictionary) -> bool: return r.get("you", false))
			check_eq(you.size(), 1, "the player is on the board once")
			check_eq(you[0]["score"], score)
			check_eq(you[0]["rank"], board["rank"])
			check(board["rank"] >= 1 and board["rank"] <= board["players"], "rank within the player count")
			if score >= 20000:
				check_eq(board["rank"], 1, "%d tops the board" % score)
			var last := 1 << 62
			for r in rows:
				if not r.get("gap", false):
					check(r["score"] <= last, "scores go down the board")
					last = r["score"]
