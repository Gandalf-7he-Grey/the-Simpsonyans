class_name XorHealth
extends BossHealth
## Intermediate edition ("Xorowats' XOR shield").
##
## HP = enc ^ key. The key is re-rolled on every change and twice a second (heartbeat), so an
## exact-value scan never finds the HP. `bar` drives the HP bar but holds only permille of full
## health: a decoy that cannot reveal the key. The game recognises the HP it last wrote through a
## one-way-looking digest (not the HP itself), so anything else that enc ^ key decodes to - except
## exactly 0, the intended win - is treated as tampering and the boss is healed to full.
## The way in: pause, find `enc` (shown on screen as the shield code), find its partner `key`,
## make them equal.

const BAR_SCALE := 1000
const DIGEST_MULTIPLIER := 2654435761

var enc: int = 0
var key: int = 0
var bar: int = BAR_SCALE
var _digest_of_hp: int = 0
var _rng := RandomNumberGenerator.new()


func _init(max_value: int, seed_value: int = -1) -> void:
	max_hp = max_value
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_store(max_value)


func hp() -> int:
	return enc ^ key


func fraction() -> float:
	return clampf(float(bar) / BAR_SCALE, 0.0, 1.0)


func is_defeated() -> bool:
	return hp() == 0


func shield_code() -> int:
	return enc & 0xFFFFFFFF


func damage(amount: int) -> void:
	if amount > 0 and _intact() and not is_defeated():
		_store(maxi(0, hp() - amount))


func heal(amount: int) -> void:
	if amount > 0 and _intact() and not is_defeated():
		_store(mini(max_hp, hp() + amount))


func reset() -> void:
	_store(max_hp)


func rekey() -> void:
	if _intact():
		var value := hp()
		key = _new_key()
		enc = value ^ key


func heartbeat() -> Integrity:
	var value := hp()
	if value == 0:  # the intended hack: a defeated boss is never "repaired"
		bar = 0
		return Integrity.OK
	if _digest(value) != _digest_of_hp:
		_store(max_hp)
		return Integrity.BAD_SHIELD
	if bar != _bar_for(value):
		bar = _bar_for(value)
		return Integrity.FAKE_BAR
	rekey()
	return Integrity.OK


func _store(value: int) -> void:
	key = _new_key()
	enc = value ^ key
	bar = _bar_for(value)
	_digest_of_hp = _digest(value)


func _intact() -> bool:
	return _digest(hp()) == _digest_of_hp


func _new_key() -> int:
	return _rng.randi_range(1, (1 << 30) - 1)


func _bar_for(value: int) -> int:
	return floori(float(value) * BAR_SCALE / float(max_hp))


static func _digest(value: int) -> int:
	return (value * DIGEST_MULTIPLIER) & 0xFFFFFFFF
