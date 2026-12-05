class_name ScoreBoard
extends RefCounted
## The end-of-game "online" scoreboard. There is no server: the other players' names and scores are
## made up fresh every time, so the board looks alive. The player's real score is slotted in, and a
## message picked at random for their score range is shown under it.
##
## The 3rd flag: a score above SCORE_FLAG_ABOVE (impossible by playing - only by editing the score
## in memory, e.g. with Cheat Engine as an 8-byte value) shows the sealed score flag on the board.

const SCORE_FLAG_ABOVE := 150000
const TOP_ROWS := 10

## Messages for each score range: [lowest score of the range, lines].
const MESSAGES := [
	[0, ["A quiet little adventure. Nothing wrong with that.",
		"You came, you played, you survived. Mostly.",
		"Every legend starts somewhere. This might be somewhere.",
		"Not bad for a warm-up.",
		"The city remembers your visit. Probably.",
		"You earned yourself a little break.",
		"Some things are better enjoyed without rushing.",
		"The journey was more important than the score. We hope."]],
	[1000, ["You made yourself a playful day.",
		"A little effort, a little fun. Nicely done.",
		"Not a bad way to spend your time.",
		"You found your rhythm. Keep it.",
		"Small victories count, too.",
		"You made this adventure worthwhile.",
		"A pretty decent day in the pixel city.",
		"You collected a few memories along the way."]],
	[2000, ["You're getting the hang of this.",
		"Your dedication is starting to show.",
		"Not bad. Not bad at all.",
		"The city wasn't ready for you.",
		"You clearly didn't come here just to look around.",
		"A respectable score. A suspiciously respectable score.",
		"You're making progress. The pixels are impressed.",
		"Keep this up and someone might notice."]],
	[3000, ["Now we're talking!",
		"You're clearly putting in the work.",
		"The city has a new legend.",
		"Your persistence paid off.",
		"You weren't messing around, were you?",
		"That's some serious dedication.",
		"You made this look easier than it was.",
		"A remarkable little adventure."]],
	[4000, ["Impressive. You really committed to this.",
		"The pixels salute you.",
		"You're getting dangerously good at this.",
		"Almost too good. We might need to investigate.",
		"A champion in the making.",
		"You certainly made your mark.",
		"The city will tell stories about this.",
		"Skill, patience, and probably a questionable amount of time."]],
	[5000, ["Hard work, nice.",
		"Okay, we get it. You're good.",
		"You absolutely crushed it.",
		"This score deserves a moment of silence.",
		"You didn't just play. You conquered.",
		"A masterpiece of persistence.",
		"The boss might need therapy after this.",
		"You have officially made the pixels nervous.",
		"Respect. That's all we have to say.",
		"Someone clearly took this personally.",
		"You turned a game into a statement.",
		"Legendary performance. No further comments."]],
]

## Made-up player handles (an optional number is added now and then).
const NAMES := ["KhorovatsKing", "dolma_dev", "SevanSniper", "ZeroDayTigran", "lavash_lord", "Ararat_Ace",
	"nullbyte_nare", "Gor1337", "anahit.exe", "xor_queen", "byte_bandit", "DudukDrop", "root_of_yerevan",
	"pixel_papik", "tolma_tester", "MetroMamikon", "gata_gatekeeper", "sudo_sargis", "HexHayk",
	"segfault_sona", "chmod777_mher", "KototKraken", "frostbyte", "jingle_hacker", "SantaSegfault",
	"elf_on_the_shellcode", "candycane_crypt", "SnowCrash", "glitch_goblin", "ice_ice_bytey",
	"R00tReindeer", "packet_penguin", "heap_spray_hero", "NopSledRudolph", "cookie_monster_xss",
	"BlueScreenBerd", "Ishkhan_0x", "mulled_whine", "GingerBreadOverflow", "lambda_lilit",
	"cyberzatik", "aperitivo_aper", "NivaNinja", "MallCopMkrtich", "shaurma_shell", "bitflip_bella",
	"Garnik404", "kernel_karen", "tonir_toaster", "SnowyShant", "qr_queen_arpi", "cache_me_ousside",
	"sql_injection_samvel", "brute_force_babken", "salted_hash_srbuhi", "YerevanByNight",
	"hayastan_hax", "the_real_lomer", "brat_was_here", "margo_fan_99"]


## A random message for the score's range.
static func message_for(score: int, rng: RandomNumberGenerator) -> String:
	var lines: Array = MESSAGES[0][1]
	for entry in MESSAGES:
		if score >= entry[0]:
			lines = entry[1]
	return lines[rng.randi() % lines.size()]


## The 3rd flag, but only for a score of SCORE_FLAG_ABOVE (150,000) or more; "" otherwise.
static func score_flag(score: int, edition: Edition) -> String:
	if score < SCORE_FLAG_ABOVE or edition == null:  # 150,000 itself counts
		return ""
	return edition.reveal_score_flag()


## 1234567 -> "1,234,567"
static func format_score(score: int) -> String:
	var digits := str(absi(score))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if score < 0 else "") + digits + out


## Builds the board: {"rows": [{rank, name, score, you}], "players": N, "rank": the player's rank}.
## Shows the top TOP_ROWS; a player below them gets their own row at the end (after a gap).
static func make_board(player_name: String, player_score: int, rng: RandomNumberGenerator) -> Dictionary:
	var players := rng.randi_range(200, 400)
	var names := NAMES.duplicate()
	names.shuffle()
	var top: Array = []
	var value := float(rng.randi_range(9000, 14500))
	for i in TOP_ROWS:
		var name: String = names[i]
		if rng.randf() < 0.3:
			name += str(rng.randi_range(2, 99))
		top.append({"name": name, "score": int(value / 10.0) * 10, "you": false})
		value *= rng.randf_range(0.8, 0.95)
	var you := {"name": player_name, "score": player_score, "you": true}
	var rank := TOP_ROWS + 1
	for i in top.size():
		if player_score > top[i]["score"]:
			rank = i + 1
			break
	var rows: Array = []
	if rank <= TOP_ROWS:
		top.insert(rank - 1, you)
		top.resize(TOP_ROWS)
		rows = top
	else:
		# somewhere in the long tail: the lower the score, the closer to the bottom
		var tenth: int = top[TOP_ROWS - 1]["score"]
		var below := 1.0 - clampf(float(player_score) / float(tenth), 0.0, 1.0)
		rank = mini(players, TOP_ROWS + 1 + int(pow(below, 1.4) * (players - TOP_ROWS - 1)) + rng.randi_range(0, 9))
		rows = top.slice(0, TOP_ROWS - 2)
		rows.append({"gap": true})
		rows.append(you)
	for i in rows.size():
		if not rows[i].get("gap", false):
			rows[i]["rank"] = rank if rows[i]["you"] else i + 1
	return {"rows": rows, "players": players, "rank": rank}
