class_name Levels
extends RefCounted
## Level specs (64 px tiles, 12 rows, ground on rows 10-11) and their validation.
## Platforms are one-way (you can jump up through them), rows 3-7. Pits are at most 3 tiles wide.
## Cells are Vector2i(col, row); platforms are Vector3i(col, row, length).
## Enemies: "enemies" (the level's default kind), "cars", "cart_guys", "cleaners" (cells they stand in).
## "ice": Vector3i(col, row, length) - slippery surface on floor / platform tiles at that row.

const TILE := 64
const ROWS := 12
const GROUND_ROW := 10
const MAX_GAP := 3
const PLATFORM_ROWS := Vector2i(3, 7)
const SPIKE_PIT_CLEARANCE := 3  ## ground tiles needed between a spike and a pit edge
const ENEMY_LISTS := ["enemies", "cars", "cart_guys", "cleaners"]


static func all_levels() -> Array:
	return [park(), plant()]


static func park() -> Dictionary:
	var spec := {
		"name": "Snowy Street", "cols": 96, "theme": "snow", "start": Vector2i(2, 9), "goal": Vector2i(93, 9),
		"gaps": [Vector2i(16, 18), Vector2i(33, 35), Vector2i(52, 53), Vector2i(70, 72), Vector2i(84, 86)],
		"platforms": [Vector3i(8, 7, 3), Vector3i(13, 5, 3), Vector3i(20, 7, 4), Vector3i(25, 5, 3),
			Vector3i(31, 7, 3), Vector3i(38, 6, 3), Vector3i(44, 7, 4), Vector3i(48, 5, 3), Vector3i(57, 7, 3),
			Vector3i(61, 5, 4), Vector3i(66, 7, 3), Vector3i(75, 7, 3), Vector3i(79, 5, 3), Vector3i(88, 7, 3)],
		"spikes": [Vector2i(11, 9), Vector2i(23, 9), Vector2i(28, 9), Vector2i(29, 9), Vector2i(39, 9),
			Vector2i(41, 9), Vector2i(47, 9), Vector2i(58, 9), Vector2i(64, 9), Vector2i(65, 9), Vector2i(77, 9),
			Vector2i(90, 9)],
		"enemies": [Vector2i(12, 9), Vector2i(14, 4), Vector2i(32, 6), Vector2i(37, 9), Vector2i(45, 6),
			Vector2i(55, 9), Vector2i(62, 4), Vector2i(68, 9), Vector2i(89, 9)],
		"cars": [Vector2i(44, 9), Vector2i(61, 9), Vector2i(80, 9)],  # each patrols a short stretch
		"cart_guys": [Vector2i(6, 9), Vector2i(22, 9), Vector2i(74, 9)],
		"decor": [["snowman", 5], ["lamp_post", 9], ["gift_red", 19], ["xmas_tree", 26], ["candy_cane", 36],
			["snowman", 43], ["lamp_post", 50], ["gift_green", 56], ["xmas_tree", 60], ["candy_cane", 74],
			["snowman", 82], ["lamp_post", 87], ["sign_exit", 91]],
	}
	spec["donuts"] = _donuts_for(spec)
	return spec


static func plant() -> Dictionary:
	var spec := {
		"name": "Christmas Mall", "cols": 104, "theme": "mall", "start": Vector2i(2, 9), "goal": Vector2i(101, 9),
		"gaps": [Vector2i(14, 16), Vector2i(27, 29), Vector2i(43, 45), Vector2i(58, 60), Vector2i(74, 75), Vector2i(89, 91)],
		"platforms": [Vector3i(7, 7, 3), Vector3i(18, 7, 3), Vector3i(22, 5, 3), Vector3i(27, 6, 3), Vector3i(34, 7, 4),
			Vector3i(39, 5, 3), Vector3i(47, 7, 3), Vector3i(51, 5, 4), Vector3i(58, 7, 3), Vector3i(64, 7, 3),
			Vector3i(68, 5, 3), Vector3i(79, 7, 4), Vector3i(84, 5, 3), Vector3i(89, 6, 3), Vector3i(95, 7, 3)],
		"spikes": [Vector2i(5, 9), Vector2i(9, 9), Vector2i(20, 9), Vector2i(21, 9), Vector2i(33, 9), Vector2i(35, 9),
			Vector2i(37, 9), Vector2i(38, 9), Vector2i(48, 9), Vector2i(53, 9), Vector2i(66, 9), Vector2i(67, 9),
			Vector2i(82, 9), Vector2i(84, 9), Vector2i(96, 9)],
		"enemies": [Vector2i(10, 9), Vector2i(35, 6), Vector2i(49, 9), Vector2i(65, 6), Vector2i(80, 6), Vector2i(97, 9)],
		"cleaners": [Vector2i(19, 6), Vector2i(23, 9), Vector2i(40, 9), Vector2i(55, 9), Vector2i(64, 9),
			Vector2i(85, 9), Vector2i(94, 9)],  # each walks a short stretch, clear of the pit edges
		## slippery ice: Vector3i(col, row of the floor / platform it covers, length)
		"ice": [Vector3i(22, 10, 4), Vector3i(68, 10, 4), Vector3i(98, 10, 3), Vector3i(34, 7, 4), Vector3i(89, 6, 3)],
		"decor": [["gift_red", 5], ["lamp_post", 12], ["xmas_tree", 17], ["gift_green", 25], ["grotto", 31],
			["candy_cane", 46], ["gift_red", 57], ["xmas_tree", 62], ["gift_green", 70], ["lamp_post", 78],
			["xmas_tree", 93], ["sign_exit", 99]],
	}
	spec["donuts"] = _donuts_for(spec)
	return spec


static func arena() -> Dictionary:
	return {
		"name": "Dog Track", "cols": 20, "theme": "track", "start": Vector2i(2, 9), "goal": Vector2i(19, 9),
		# a low ledge and a high perch; a moving platform between them is added by the boss scene
		"gaps": [], "platforms": [Vector3i(1, 7, 3), Vector3i(5, 4, 2)], "spikes": [], "enemies": [],
		"donuts": [], "decor": [],
	}


## Donuts are a reward, not a carpet: one above the middle of each platform, one over each pit
## (grab it mid-jump) and a few on the ground.
const GROUND_DONUT_EVERY := 18


static func _donuts_for(spec: Dictionary) -> Array:
	var cells := {}
	for p in spec["platforms"]:
		cells[Vector2i(p.x + p.z / 2, p.y - 1)] = true
	for g in spec["gaps"]:
		cells[Vector2i((g.x + g.y) / 2, 6)] = true
	for c in range(4, spec["goal"].x - 2, GROUND_DONUT_EVERY):
		cells[Vector2i(c, 9)] = true
	var solid := solid_cells(spec)
	var hazards := {}
	for s in spec["spikes"]:
		hazards[s] = true
	var donuts := []
	for cell in cells:
		if not solid.has(cell) and not hazards.has(cell) and cell.x <= spec["goal"].x:
			donuts.append(cell)
	return donuts


## The floor / platform cells covered in ice (stand on the cell above one to slide).
static func ice_cells(spec: Dictionary) -> Dictionary:
	var cells := {}
	for ice in spec.get("ice", []):
		for i in ice.z:
			cells[Vector2i(ice.x + i, ice.y)] = true
	return cells


static func open_columns(spec: Dictionary) -> Dictionary:
	var open := {}
	for g in spec["gaps"]:
		for c in range(g.x, g.y + 1):
			open[c] = true
	return open


static func solid_cells(spec: Dictionary) -> Dictionary:
	var solid := {}
	var open := open_columns(spec)
	for c in spec["cols"]:
		if not open.has(c):
			for r in range(GROUND_ROW, ROWS):
				solid[Vector2i(c, r)] = true
	for p in spec["platforms"]:
		for i in p.z:
			solid[Vector2i(p.x + i, p.y)] = true
	return solid


## "" when the spec is fine, otherwise a description of the first problem.
static func validate(spec: Dictionary) -> String:
	var cols: int = spec["cols"]
	var solid := solid_cells(spec)
	var inside := func(cell: Vector2i) -> bool: return cell.x >= 0 and cell.x < cols and cell.y >= 0 and cell.y < ROWS
	var stands := func(cell: Vector2i) -> bool:
		return inside.call(cell) and not solid.has(cell) and solid.has(cell + Vector2i(0, 1))
	for g in spec["gaps"]:
		if g.x < 0 or g.y >= cols or g.x > g.y:
			return "gap %s is outside the level" % g
	var run := 0
	var open := open_columns(spec)
	for c in cols:
		run = run + 1 if open.has(c) else 0
		if run > MAX_GAP:
			return "the pit ending at column %d is too wide to jump" % c
	for p in spec["platforms"]:
		if p.x < 0 or p.x + p.z > cols or p.z < 1 or p.y < PLATFORM_ROWS.x or p.y > PLATFORM_ROWS.y:
			return "platform %s is invalid" % p
	for label in ["start", "goal"]:
		if not stands.call(spec[label]):
			return "%s %s has no ground under it" % [label, spec[label]]
	for list in ENEMY_LISTS + ["spikes"]:
		for cell in spec.get(list, []):
			if not stands.call(cell):
				return "%s %s has no ground under it" % [list, cell]
	for ice in spec.get("ice", []):
		for i in ice.z:
			var cell := Vector2i(ice.x + i, ice.y)
			if not solid.has(cell) or solid.has(cell + Vector2i(0, -1)):
				return "ice %s is not on an open floor or platform" % ice
	for cell in spec["spikes"]:
		for g in spec["gaps"]:
			if cell.x > g.x - SPIKE_PIT_CLEARANCE and cell.x < g.y + SPIKE_PIT_CLEARANCE:
				return "spike %s is too close to the pit %s" % [cell, g]
	for cell in spec["donuts"]:
		if not inside.call(cell) or solid.has(cell):
			return "donut %s is outside or inside a wall" % cell
		if cell.x > spec["goal"].x:
			return "donut %s lies behind the goal" % cell
	return ""
