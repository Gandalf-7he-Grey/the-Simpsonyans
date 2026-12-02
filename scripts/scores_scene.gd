extends Node2D
## After a game over (all lives lost): the "online" scoreboard crawl with the run's total score.
## No flag here. ENTER goes back to the main menu.

const ENTER_GUARD := 1.0  ## keys still held from the game must not skip this page at once

var _time := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var hero_name := String(Game.hero.get("name", "player")).to_upper()
	var board := ScoreBoard.make_board("YOU - %s" % hero_name, Game.score, _rng)
	var crawl := ScoreCrawl.new()
	crawl.setup(board, ScoreBoard.message_for(Game.score, _rng), "", true)
	add_child(crawl)
	crawl.play()


func _process(delta: float) -> void:
	_time += delta


func _unhandled_input(event: InputEvent) -> void:
	if _time < ENTER_GUARD:
		return
	if event.is_action_pressed("accept"):
		Game.sfx("select", -6.0)
		Game.change("title")
	elif event.is_action_pressed("quit") or event.is_action_pressed("pause"):
		get_tree().quit()
