class_name BossRescue
extends Node2D
## Xorowats' rescue, in three slow, readable steps: he grills a khorovats (COOK_TIME), throws it on
## a high arc (FLIGHT_TIME), then the boss eats it and his HP climbs back HEAL_STEP at a time.
## Normal play still cannot win: during cooking + flight a perfect thrower lands only a few donuts,
## and while he eats he heals far faster than donuts hurt (tests/test_flagbox.gd checks both).

enum Step { IDLE, COOKING, FLYING, EATING }

const COOK_TIME := 1.8
const FLIGHT_TIME := 1.3
const HEAL_STEP := 10
const HEAL_TICK := 0.07  ## seconds per HEAL_STEP while eating (~143 HP/s)
const EAT_LIMIT := 12.0  ## give up eating after this long (only a tampered HP can stall it)
const POPUP_EVERY := 0.35
const COOK_LINE := "Hold on, boss! Grilling khorovats..."
const NIGHTMARE_LINE := "I am your worst nightmare XDDDD"

var step := Step.IDLE
var _health: BossHealth
var _boss: BossRig
var _xoro: Node2D
var _say: Callable
var _timer := 0.0
var _tick := 0.0
var _puff := 0.0
var _popup := 0.0
var _gained := 0
var _grill: Node2D
var _bar: ProgressBar
var _food: Sprite2D
var _start := Vector2.ZERO


func setup(health: BossHealth, boss: BossRig, xoro: Node2D, say: Callable) -> void:
	_health = health
	_boss = boss
	_xoro = xoro
	_say = say


func is_active() -> bool:
	return step != Step.IDLE


func start() -> void:
	step = Step.COOKING
	_timer = 0.0
	_say.call("xoro", COOK_LINE, COOK_TIME + 0.4)
	Game.sfx("magic", -6.0, 0.7)
	_grill = _make_grill()
	_xoro.add_child(_grill)


## Stops everything (the fight is over).
func cancel() -> void:
	_cleanup()
	step = Step.IDLE


func _process(delta: float) -> void:
	match step:
		Step.COOKING:
			_cook(delta)
		Step.FLYING:
			_fly(delta)
		Step.EATING:
			_eat(delta)


func _cook(delta: float) -> void:
	_timer += delta
	_bar.value = _timer / COOK_TIME
	_xoro.rotation = sin(_timer * 38.0) * 0.05  # busy chef
	_puff -= delta
	if _puff <= 0.0:
		_puff = 0.14
		var at := _grill.global_position + Vector2(randf_range(-30, 30), -8)
		Fx.burst(get_parent(), at, "flare_01", Color(1.0, 0.55, 0.15), 3, 60.0, 0.12, 0.4, -220.0)
		Fx.burst(get_parent(), at + Vector2(0, -16), "smoke_04", Color(1, 1, 1, 0.5), 2, 40.0, 0.2, 0.9, -90.0)
	if _timer >= COOK_TIME:
		_throw()


func _throw() -> void:
	_xoro.rotation = 0.0
	_grill.queue_free()
	_grill = null
	step = Step.FLYING
	_timer = 0.0
	_food = Sprite2D.new()
	_food.texture = load("res://assets/skewer.png")
	_food.scale = Vector2(1.4, 1.4)  # bigger than the falling attack skewers
	_food.modulate = Color(1.15, 1.15, 1.0)
	_start = _xoro.position + Vector2(60, 20)
	_food.position = _start
	get_parent().add_child(_food)
	Game.sfx("throw", -4.0, 0.8)


func _fly(delta: float) -> void:
	_timer += delta
	var t := minf(1.0, _timer / FLIGHT_TIME)
	var target := _boss.head_position()  # the ship moves, so aim at where the head is now
	var peak := (_start + target) / 2.0 + Vector2(0, -230)
	_food.position = _start.lerp(peak, t).lerp(peak.lerp(target, t), t)
	_food.rotation = t * TAU * 2.0
	if t >= 1.0:
		_arrive()


func _arrive() -> void:
	_food.queue_free()
	_food = null
	step = Step.EATING
	_timer = 0.0
	_tick = 0.0
	_popup = 0.0
	_gained = 0
	_boss.flash(Color("6dff8e"))
	_boss.chewing = true
	_say.call("boss", NIGHTMARE_LINE, 3.5)
	Game.sfx("coin", -2.0, 0.7)


func _eat(delta: float) -> void:
	_timer += delta
	_tick += delta
	while _tick >= HEAL_TICK:
		_tick -= HEAL_TICK
		var before := _health.hp()
		_health.heal(HEAL_STEP)
		_gained += maxi(0, _health.hp() - before)
	_popup -= delta
	if _popup <= 0.0 and _gained > 0:
		_popup = POPUP_EVERY
		var head := _boss.head_position()
		Fx.popup(get_parent(), head + Vector2(140, -30), "+%d" % _gained, Color("6dff8e"), 30)
		Fx.burst(get_parent(), head, "magic_02", Color(0.4, 1.0, 0.6), 6, 140.0, 0.16, 0.6, -120.0)
		_gained = 0
	if _health.hp() >= _health.max_hp or _health.is_defeated() or _timer > EAT_LIMIT:
		cancel()


func _cleanup() -> void:
	if _grill:
		_grill.queue_free()
		_grill = null
	if _food:
		_food.queue_free()
		_food = null
	if _xoro:
		_xoro.rotation = 0.0
	if _boss:
		_boss.chewing = false


## A little barbecue under Xorowats with a cooking-progress bar above his hat.
func _make_grill() -> Node2D:
	var grill := Node2D.new()
	grill.position = Vector2(0, 128)
	var box := Polygon2D.new()
	box.polygon = PackedVector2Array([Vector2(-46, -10), Vector2(46, -10), Vector2(38, 14), Vector2(-38, 14)])
	box.color = Color("2b2b33")
	grill.add_child(box)
	for x in [-30, 30]:
		var leg := Line2D.new()
		leg.points = PackedVector2Array([Vector2(x, 14), Vector2(x * 1.3, 40)])
		leg.width = 5.0
		leg.default_color = Color("2b2b33")
		grill.add_child(leg)
	var coals := Line2D.new()
	coals.points = PackedVector2Array([Vector2(-40, -10), Vector2(40, -10)])
	coals.width = 6.0
	coals.default_color = Color(1.0, 0.45, 0.1)
	grill.add_child(coals)
	_bar = Hud.make_bar(Color("ffb347"), 120, 14)
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.position = Vector2(-60, -300)
	grill.add_child(_bar)
	return grill
