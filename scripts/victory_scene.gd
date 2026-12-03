extends Node2D
## The reward: the space-opera crawl (ScoreCrawl) of made-up rivals and the player's real score.
## The boss's wrecked ship tumbles through space, burning, with Mr. Xorowats running after it; at
## the end a card shows the flag, the score's message (and the 3rd flag for a score above
## ScoreBoard.SCORE_FLAG_ABOVE), next to the ending video.
## Developer mode with "Level 4" ON: once the end card has been up for LEVEL4_AFTER seconds (or on
## ENTER), the game goes on to Level 4, which is otherwise unreachable.

const QUIT_GUARD := 2.0
const LEVEL4_AFTER := 16.0  ## about one play of the ending video

var flag := ""
var score_flag := ""
var _time := 0.0
var _card_time := 0.0
var _crawl: ScoreCrawl
var _rng := RandomNumberGenerator.new()


## The flag is only opened for a boss that is really down - reaching this screen is not enough.
static func flag_for(health: BossHealth, edition: Edition) -> String:
	if health == null or not health.is_defeated():
		return ""
	return edition.reveal_flag()


func _ready() -> void:
	_rng.randomize()
	flag = flag_for(Game.boss_health, Game.edition)
	if flag.is_empty():
		flag = "(no flag - the boss is still standing)"
	score_flag = ScoreBoard.score_flag(Game.score, Game.edition)
	var board := ScoreBoard.make_board("YOU - %s" % String(Game.hero["name"]).to_upper(), Game.score, _rng)
	_crawl = ScoreCrawl.new()
	_crawl.setup(board, ScoreBoard.message_for(Game.score, _rng), score_flag, false, flag)
	add_child(_crawl)
	_crawl.play()
	Game.sfx("victory")


func _process(delta: float) -> void:
	_time += delta
	if Game.dev_level4 and _crawl.is_card_shown():
		_card_time += delta
		if _card_time >= LEVEL4_AFTER:
			_to_level4()


func _to_level4() -> void:
	if Game.changing:
		return
	Game.level_index = Levels.LEVEL4
	Game.sfx("glitch", -4.0)
	Game.change("level")


func _unhandled_input(event: InputEvent) -> void:
	if Game.dev_level4 and _crawl.is_card_shown() and event.is_action_pressed("accept"):
		_to_level4()
	elif _time >= QUIT_GUARD and (event.is_action_pressed("quit") or event.is_action_pressed("pause")):
		get_tree().quit()
