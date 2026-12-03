class_name Levels
extends RefCounted
## Level specs (64 px tiles, 12 rows, ground on rows 10-11) and their validation.
## Platforms are one-way (you can jump up through them), rows 3-7. Pits are at most 3 tiles wide.
## Cells are Vector2i(col, row); platforms are Vector3i(col, row, length).
## Enemies: "enemies" (the level's default kind), "cars", "cart_guys", "cleaners" (cells they stand in).
## "ice": Vector3i(col, row, length) - slippery surface on floor / platform tiles at that row.
## "pigeons": cells of flying enemies (no ground needed). "movers": [Vector3i(col, row, length),
## Vector2i(travel cols, travel rows), seconds per round trip] - floating platforms that glide.
## "bus_stops": the left column of each bus stop (BUS_STOP_W wide, 3 tall, orange terminal inside).

const TILE := 64
const ROWS := 12
const GROUND_ROW := 10
const MAX_GAP := 3
const PLATFORM_ROWS := Vector2i(3, 7)
const SPIKE_PIT_CLEARANCE := 3  ## ground tiles needed between a spike and a pit edge
const ENEMY_LISTS := ["enemies", "cars", "cart_guys", "cleaners"]
const BUS_STOP_W := 4


## Game.level_index of Level 4 - under construction, so never in all_levels() (normal play never
## reaches it): only developer mode's "Level 4" switch, after the victory screen, leads there.
const LEVEL4 := 3


static func all_levels() -> Array:
	return [park(), plant()]


static func spec_for(index: int) -> Dictionary:
	return level4() if index == LEVEL4 else all_levels()[index]


static func level4() -> Dictionary:
	## The metro station under the city, abandoned mid-build: AI combat robots ("enemies"), and the
	## half-made bits Level4 dresses it with - "hidden" Vector3i(col, row, length) tiles that are
	## solid but never got art, "missing" ones with the missing-texture checker. The exit is a
	## ringing payphone. The first 20 columns stay clear: the train drops the hero off there.
	var spec := {
		"name": "Level 4", "cols": 120, "theme": "matrix", "start": Vector2i(2, 9), "goal": Vector2i(117, 9),
		"gaps": [Vector2i(30, 32), Vector2i(47, 49), Vector2i(63, 64), Vector2i(80, 82), Vector2i(96, 98),
			Vector2i(108, 110)],
		"platforms": [Vector3i(22, 7, 3), Vector3i(27, 5, 3), Vector3i(36, 7, 4), Vector3i(42, 5, 3),
			Vector3i(52, 7, 3), Vector3i(57, 5, 3), Vector3i(68, 7, 3), Vector3i(73, 5, 4), Vector3i(86, 7, 3),
			Vector3i(91, 5, 3), Vector3i(101, 7, 3), Vector3i(112, 6, 3)],
		"spikes": [Vector2i(38, 9), Vector2i(56, 9), Vector2i(70, 9), Vector2i(89, 9), Vector2i(104, 9)],
		"enemies": [Vector2i(26, 9), Vector2i(35, 9), Vector2i(37, 6), Vector2i(44, 9), Vector2i(53, 9),
			Vector2i(60, 9), Vector2i(74, 4), Vector2i(77, 9), Vector2i(88, 9), Vector2i(93, 9), Vector2i(102, 9),
			Vector2i(114, 9)],
		"hidden": [Vector3i(13, 10, 3), Vector3i(52, 7, 3), Vector3i(84, 10, 2)],
		"missing": [Vector3i(42, 5, 3), Vector3i(58, 10, 4), Vector3i(91, 5, 3), Vector3i(105, 10, 2)],
		"decor": [],
	}
	spec["donuts"] = _donuts_for(spec)
	return spec


static func park() -> Dictionary:
	## cols 0-93: the original street; cols 94-177: the long stretch with bus stops, floating
	## platforms and more pigeons.
	var spec := {
		"name": "Snowy Street", "cols": 178, "theme": "snow", "start": Vector2i(2, 9), "goal": Vector2i(175, 9),
		"gaps": [Vector2i(16, 18), Vector2i(33, 35), Vector2i(52, 53), Vector2i(70, 72), Vector2i(84, 86),
			Vector2i(108, 110), Vector2i(122, 124), Vector2i(143, 145), Vector2i(160, 162)],
		"platforms": [Vector3i(8, 7, 3), Vector3i(13, 5, 3), Vector3i(20, 7, 4), Vector3i(25, 5, 3),
			Vector3i(31, 7, 3), Vector3i(38, 6, 3), Vector3i(44, 7, 4), Vector3i(48, 5, 3), Vector3i(57, 7, 3),
			Vector3i(61, 5, 4), Vector3i(66, 7, 3), Vector3i(75, 7, 3), Vector3i(79, 5, 3), Vector3i(88, 7, 3),
			Vector3i(106, 6, 3), Vector3i(112, 7, 3), Vector3i(122, 6, 3), Vector3i(134, 7, 3), Vector3i(139, 5, 3),
			Vector3i(149, 4, 3), Vector3i(155, 7, 3), Vector3i(160, 5, 3)],
		"movers": [[Vector3i(97, 4, 2), Vector2i(5, 0), 4.0],   # above bus stop 1: hop on from its roof
			[Vector3i(113, 4, 2), Vector2i(5, 0), 5.0],          # from the platform at col 112
			[Vector3i(146, 7, 2), Vector2i(0, -3), 4.0]],        # a lift up to the high ledge at col 149
		"bus_stops": [98, 128, 166],
		"spikes": [Vector2i(11, 9), Vector2i(23, 9), Vector2i(28, 9), Vector2i(29, 9), Vector2i(39, 9),
			Vector2i(41, 9), Vector2i(47, 9), Vector2i(58, 9), Vector2i(64, 9), Vector2i(65, 9), Vector2i(77, 9),
			Vector2i(90, 9), Vector2i(116, 9), Vector2i(137, 9), Vector2i(152, 9), Vector2i(173, 9)],
		"enemies": [Vector2i(12, 9), Vector2i(14, 4), Vector2i(32, 6), Vector2i(37, 9), Vector2i(45, 6),
			Vector2i(55, 9), Vector2i(62, 4), Vector2i(68, 9), Vector2i(89, 9), Vector2i(107, 5), Vector2i(113, 6)],
		"cars": [Vector2i(44, 9), Vector2i(61, 9), Vector2i(80, 9), Vector2i(136, 9)],  # each patrols a short stretch
		"cart_guys": [Vector2i(6, 9), Vector2i(22, 9), Vector2i(74, 9), Vector2i(151, 9)],
		"pigeons": [Vector2i(27, 6), Vector2i(55, 5), Vector2i(78, 6), Vector2i(92, 6), Vector2i(104, 6),
			Vector2i(121, 5), Vector2i(133, 5), Vector2i(141, 6), Vector2i(157, 5), Vector2i(170, 5)],
		"decor": [["snowman", 5], ["lamp_post", 9], ["gift_red", 19], ["xmas_tree", 26], ["candy_cane", 36],
			["snowman", 43], ["lamp_post", 50], ["gift_green", 56], ["xmas_tree", 60], ["candy_cane", 74],
			["snowman", 82], ["lamp_post", 87], ["gift_red", 92], ["lamp_post", 95], ["gift_red", 106],
			["xmas_tree", 113], ["snowman", 126], ["candy_cane", 135], ["lamp_post", 141], ["xmas_tree", 148],
			["gift_green", 156], ["snowman", 164], ["lamp_post", 171], ["sign_exit", 173]],
	}
	spec["donuts"] = _donuts_for(spec)
	return spec


static func plant() -> Dictionary:
	## cols 0-101: the original mall; cols 102-181: the long stretch with floor scrubbers, floating
	## platforms and pigeons that got in.
	var spec := {
		"name": "Christmas Mall", "cols": 182, "theme": "mall", "start": Vector2i(2, 9), "goal": Vector2i(179, 9),
		"gaps": [Vector2i(14, 16), Vector2i(27, 29), Vector2i(43, 45), Vector2i(58, 60), Vector2i(74, 75), Vector2i(89, 91),
			Vector2i(108, 110), Vector2i(122, 124), Vector2i(138, 140), Vector2i(152, 154), Vector2i(166, 168)],
		"platforms": [Vector3i(7, 7, 3), Vector3i(18, 7, 3), Vector3i(22, 5, 3), Vector3i(27, 6, 3), Vector3i(34, 7, 4),
			Vector3i(39, 5, 3), Vector3i(47, 7, 3), Vector3i(51, 5, 4), Vector3i(58, 7, 3), Vector3i(64, 7, 3),
			Vector3i(68, 5, 3), Vector3i(79, 7, 4), Vector3i(84, 5, 3), Vector3i(89, 6, 3), Vector3i(95, 7, 3),
			Vector3i(106, 7, 3), Vector3i(112, 5, 3), Vector3i(122, 6, 3), Vector3i(130, 7, 4), Vector3i(136, 5, 3),
			Vector3i(143, 7, 2), Vector3i(149, 4, 3), Vector3i(151, 6, 3), Vector3i(158, 7, 3), Vector3i(163, 5, 3),
			Vector3i(172, 7, 3)],
		"movers": [[Vector3i(115, 3, 2), Vector2i(5, 0), 5.0],  # from the platform at col 112
			[Vector3i(146, 7, 2), Vector2i(0, -3), 4.0]],        # a lift up to the high ledge at col 149
		"spikes": [Vector2i(5, 9), Vector2i(9, 9), Vector2i(20, 9), Vector2i(21, 9), Vector2i(33, 9), Vector2i(35, 9),
			Vector2i(37, 9), Vector2i(38, 9), Vector2i(48, 9), Vector2i(53, 9), Vector2i(66, 9), Vector2i(67, 9),
			Vector2i(82, 9), Vector2i(84, 9), Vector2i(96, 9), Vector2i(114, 9), Vector2i(128, 9),
			Vector2i(147, 9), Vector2i(174, 9)],
		"enemies": [Vector2i(10, 9), Vector2i(35, 6), Vector2i(49, 9), Vector2i(65, 6), Vector2i(80, 6), Vector2i(97, 9),
			Vector2i(112, 4), Vector2i(131, 6), Vector2i(150, 9)],
		"cleaners": [Vector2i(19, 6), Vector2i(23, 9), Vector2i(40, 9), Vector2i(55, 9), Vector2i(64, 9),
			Vector2i(85, 9), Vector2i(94, 9), Vector2i(104, 9), Vector2i(118, 9), Vector2i(176, 9)],  # each walks a short stretch, clear of the pit edges
		"cars": [Vector2i(52, 9), Vector2i(131, 9), Vector2i(160, 9)],  # floor scrubbers, each on a short stretch
		"pigeons": [Vector2i(12, 5), Vector2i(37, 6), Vector2i(66, 5), Vector2i(83, 6), Vector2i(106, 5),
			Vector2i(127, 5), Vector2i(142, 6), Vector2i(156, 5), Vector2i(175, 5)],
		## slippery ice: Vector3i(col, row of the floor / platform it covers, length)
		"ice": [Vector3i(22, 10, 4), Vector3i(68, 10, 4), Vector3i(98, 10, 3), Vector3i(34, 7, 4), Vector3i(89, 6, 3),
			Vector3i(117, 10, 3), Vector3i(158, 7, 3), Vector3i(176, 10, 2)],
		"decor": [["gift_red", 5], ["lamp_post", 12], ["xmas_tree", 17], ["gift_green", 25], ["grotto", 31],
			["candy_cane", 46], ["gift_red", 57], ["xmas_tree", 62], ["gift_green", 70], ["lamp_post", 78],
			["xmas_tree", 93], ["gift_green", 99], ["gift_red", 105], ["lamp_post", 113], ["xmas_tree", 119],
			["gift_green", 127], ["grotto", 133], ["candy_cane", 145], ["xmas_tree", 150], ["gift_red", 159],
			["lamp_post", 171], ["sign_exit", 177]],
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
	for m in spec.get("movers", []):  # above the middle of the ride, at its highest point
		cells[Vector2i(m[0].x + (m[0].z + m[1].x) / 2, mini(m[0].y, m[0].y + m[1].y) - 1)] = true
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
	for col in spec.get("bus_stops", []):  # the side panel and the roof
		for r in range(GROUND_ROW - 3, GROUND_ROW):
			solid[Vector2i(col, r)] = true
		for i in BUS_STOP_W:
			solid[Vector2i(col + i, GROUND_ROW - 3)] = true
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
	for cell in spec.get("pigeons", []):
		if not inside.call(cell) or solid.has(cell):
			return "pigeon %s is outside or inside a wall" % cell
	for m in spec.get("movers", []):
		for end in [Vector2i(m[0].x, m[0].y), Vector2i(m[0].x + m[1].x, m[0].y + m[1].y)]:
			if end.x < 0 or end.x + m[0].z > cols or end.y < PLATFORM_ROWS.x or end.y > PLATFORM_ROWS.y:
				return "moving platform %s goes out of range" % [m]
	for col in spec.get("bus_stops", []):
		for c in range(col, col + BUS_STOP_W + 2):  # its own ground, plus room to land on the right
			if open.has(c) or c >= cols:
				return "bus stop at %d needs ground under it and to its right" % col
		for list in ENEMY_LISTS + ["spikes"]:
			for cell in spec.get(list, []):
				if cell.x >= col and cell.x < col + BUS_STOP_W + 2 and cell.y >= GROUND_ROW - 3:
					return "%s %s is in the way of the bus stop at %d" % [list, cell, col]
		for p in spec["platforms"]:
			if p.y >= GROUND_ROW - 3 and p.x < col + BUS_STOP_W and p.x + p.z > col:
				return "platform %s runs into the bus stop at %d" % [p, col]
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
