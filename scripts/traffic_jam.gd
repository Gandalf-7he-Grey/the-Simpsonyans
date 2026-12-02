class_name TrafficJam
extends ShoutCrowd
## Level 1 backdrop life: in the traffic jam (assets/xmas/traffic_strip.png) angry people shake
## their fists, point and shout at each other, drivers lean out of their windows, speech bubbles
## pop up (ShoutCrowd) and somebody always honks. Lives in the backdrop strip's Parallax2D at the
## strip's top-left corner, so it scrolls (and repeats) with the strip.

## [kind, x, y] in strip pixels - printed by tools/make_backdrops.py (persons: feet; drivers: top-left).
const PEOPLE := [["driver", 72, 236], ["driver", 352, 236], ["driver", 728, 224], ["driver", 856, 236],
	["person", 120, 324], ["person", 264, 324], ["person", 392, 324], ["person", 472, 324],
	["person", 664, 324], ["person", 800, 324], ["person", 928, 324]]
const CAR_FRONTS := [124, 268, 392, 636, 760, 888, 1000]  ## x of each car's nose (for honks)
## The strip sits at z -15, so +5 puts bubbles at -10: in front of the fog (-12 / -11) but behind the
## level's objects (decor at -1: trees, snowman, lamps) and the playfield - part of the background.
const BUBBLE_Z := 5
const BUBBLE_TINT := Color(0.88, 0.92, 1.0, 0.8)  ## a little foggy, still readable
const STRIP_W := 1024.0  ## the strip repeats every STRIP_W px, and so do its bubbles
const HONK_EVERY := Vector2(2.5, 6.0)
## The decoy flag is shouted exactly once per attempt at level 1: when the hero first passes a random
## point in the middle of the level (never at the start, never near the finish), and it hangs a
## little longer than the other lines so it can be read.
const DECOY_ZONE := Vector2(0.3, 0.7)  ## the random point lies between 30% and 70% of the level
const DECOY_HOLD := 4.0
const DECOY_SCREEN_X := Vector2(300, 980)  ## shouted by somebody near the middle of the screen

var level_width := 0.0  ## set by Backdrop: the level's width in px
var _honk := 2.0
var _decoy_at := -1.0  ## hero x that sets off the decoy; -1 once it has been shouted (or no level)
## The strip's Parallax2D repeats everything in it (STRIP_W apart, closer than the screen is wide), so
## a bubble in it can show twice. The decoy goes into this twin layer instead: same scrolling, no
## repeats - it appears exactly once on screen.
var _solo: Parallax2D


func _init() -> void:
	people = PEOPLE
	bubble_z = BUBBLE_Z
	bubble_tint = BUBBLE_TINT
	repeat_w = STRIP_W
	shouts = SHOUTS.filter(func(line: String) -> bool: return line != DECOY)  # the decoy comes once, below


func _ready() -> void:
	super()
	var strip := get_parent() as Parallax2D
	if level_width > 0.0 and strip != null:
		_decoy_at = level_width * randf_range(DECOY_ZONE.x, DECOY_ZONE.y)
		_solo = Parallax2D.new()
		_solo.scroll_scale = strip.scroll_scale
		_solo.scroll_offset = strip.scroll_offset
		_solo.autoscroll = strip.autoscroll
		_solo.z_index = strip.z_index
		_solo.modulate = strip.modulate
		strip.add_sibling.call_deferred(_solo)


func _process(delta: float) -> void:
	super(delta)
	if shouting and _decoy_at >= 0.0:
		var hero = get_tree().current_scene.get("hero") if get_tree().current_scene else null
		if hero is Node2D and hero.global_position.x >= _decoy_at and _shout_decoy():
			_decoy_at = -1.0
	_honk -= delta
	if shouting and _honk <= 0.0:
		_honk = randf_range(HONK_EVERY.x, HONK_EVERY.y)
		var x: float = CAR_FRONTS[randi() % CAR_FRONTS.size()]
		if bubble("HONK!", Vector2(x, 236), Color("ffe36b")):
			Game.sfx("honk", -17.0, randf_range(0.85, 1.15))


## Somebody standing near the middle of the screen shouts the decoy flag. The strip repeats every
## STRIP_W px, so every person has a copy somewhere on screen; pick one whose copy is central.
## Returns false when there is no room right now (other bubbles up) - it is tried again next frame.
func _shout_decoy() -> bool:
	var to_screen := get_global_transform_with_canvas()
	var central: Array[int] = []
	for i in _sprites.size():
		if people[i][0] != "person":
			continue
		var x := fposmod((to_screen * head_of(i)).x, STRIP_W)
		if x >= DECOY_SCREEN_X.x and x <= DECOY_SCREEN_X.y:
			central.append(i)
	central.shuffle()
	for i in central:
		if bubble(DECOY, head_of(i), Color.WHITE, DECOY_HOLD):
			# move it into the non-repeating twin layer, onto the central copy of that person
			var screen := to_screen * head_of(i)
			screen.x = fposmod(screen.x, STRIP_W)
			last_bubble.reparent(_solo, false)
			last_bubble.position = _solo.get_global_transform_with_canvas().affine_inverse() * screen
			return true
	return false
