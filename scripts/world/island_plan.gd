class_name IslandPlan
extends RefCounted
## The coarse plan of an island, worked out once when a world is opened: climate,
## where rain gathers into rivers, where lakes fill and how high their water stands.
##
## Everything lives on a grid of nodes 32 metres apart. IslandSampler turns the plan
## into land with every detail.

const STEP := 32.0
const SIDE := 257
const HALF := 4096.0
## Rain that has to come together before it shows as a river.
const RIVER_RAIN := 420.0
## A hollow has to be this deep somewhere to stay a lake. Others are drained.
const LAKE_DEPTH := 2.6
const DEPTH_KEPT := 2.2
const MIN_LAKE_NODES := 5
const MAX_LAKE_NODES := 320
const START_CLIMATE := Color(0.56, 0.52, 0.0, 1.0)
const NO_LAKE := -1
const SEA := TerrainSampler.SEA_LEVEL

## Islands off the coast: how far the shallows around the big one and the small ones reach, and
## how much deep sea stays between them and any other shallows. The beaches lie further apart.
const ISLET_REACHES: PackedFloat32Array = [640.0, 260.0, 210.0]
const DEEP_BETWEEN := 90.0
const ISLET_EDGE := 96.0

const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1),
]

## Numbers per river segment: from x, z, to x, z, water level and half width at both ends.
const SEGMENT_SIZE := 8
## How far a river shapes the land around it.
const RIVER_REACH := 66.0
## Side of the squares that rivers are looked up by.
const SQUARE := 64.0

## r: warmth, g: moisture, b: ruggedness, a: 1 on land, 0 in the open sea.
var climate: PackedColorArray = []
## r: how far the land sinks into a marsh, g: 1 around a lake, up to a
## node beyond its shore.
var wetness: PackedColorArray = []
var lake_of: PackedInt32Array = []
var lake_levels: PackedFloat32Array = []
## How far a river may drain each lake.
var _lowest_levels: PackedFloat32Array = []
## 1 for every node on land.
var is_dry: PackedByteArray = []
var start_lake: Vector2
## Islands off the coast, the big one first: x and z of the middle, and how far it reaches.
var islets: PackedVector3Array = []
var segments: PackedFloat32Array = []
## Square to the river segments that matter inside it.
var rivers_near: Dictionary[Vector2i, PackedInt32Array] = {}

var _seed: int
var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()
var _crags := FastNoiseLite.new()
var _ground: PackedFloat32Array = []
var _filled: PackedFloat32Array = []
## The node that water leaves to, or -1 at the edge of the map.
var _downstream: PackedInt32Array = []
## Nodes from the sea upwards.
var _order: PackedInt32Array = []


func _init(world_seed: int, setup_noise: Callable) -> void:
	_seed = world_seed
	setup_noise.call(_hills, 11, 0.0023, 4)
	setup_noise.call(_detail, 12, 0.031, 3)
	setup_noise.call(_ridges, 13, 0.0021, 5)
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	setup_noise.call(_crags, 16, 0.0125, 3)
	_crags.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_plan_climate(setup_noise)
	_flood()
	_plan_lakes()
	_plan_rivers()
	_raise_islets(setup_noise)
	is_dry.resize(_ground.size())
	for i in _ground.size():
		is_dry[i] = 1 if _ground[i] > SEA + 0.4 else 0
	_ground.clear()
	_filled.clear()
	_downstream.clear()
	_order.clear()


## Land before lakes and rivers shape it.
func raw_height(x: float, z: float, weather: Color, marsh: float) -> float:
	var hills := _hills.get_noise_2d(x, z)
	var detail := _detail.get_noise_2d(x, z)
	var plain := maxf(9.0 + hills * 15.0, 2.2) + detail * 0.8
	var away := Vector2(x - start_lake.x, z - start_lake.y).length()
	if away < 420.0:
		# High enough to hold a proper lake, whatever the seed.
		plain = lerpf(maxf(plain, 6.0), plain, smoothstep(160.0, 420.0, away))
	plain = lerpf(plain, 0.35 + detail * 1.5 + hills * 1.0, marsh)
	var ridge := _ridges.get_noise_2d(x, z) * 0.5 + 0.5
	var rugged := weather.b
	var land := plain
	if rugged > 0.0:
		# Broken rock grows with the mountain, so foothills stay soft.
		var crags := _crags.get_noise_2d(x + detail * 9.0, z - detail * 9.0)
		land += rugged * (16.0 + 235.0 * ridge * ridge + detail * 3.0 + crags * (4.0 + 24.0 * ridge))
	if away < 120.0:
		land -= 9.0 * smoothstep(118.0, 45.0, away)
	return lerpf(-20.0, land, weather.a)


func climate_at(x: float, z: float) -> Color:
	return _between(climate, x, z)


## The island off the coast that a point belongs to, its shallows included, or -1. 0 is the big one.
func islet_at(x: float, z: float) -> int:
	for i in islets.size():
		if Vector2(x - islets[i].x, z - islets[i].y).length_squared() < islets[i].z * islets[i].z:
			return i
	return -1


## The warmth of every node, for shaders.
func warmth_image() -> Image:
	var map := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
	for i in climate.size():
		@warning_ignore("integer_division")
		map.set_pixel(i % SIDE, i / SIDE, Color(climate[i].r, 0.0, 0.0))
	return map


func wetness_at(x: float, z: float) -> Color:
	return _between(wetness, x, z)


## The water level of the lake that touches this grid square, or -INF.
func lake_level(x: float, z: float) -> float:
	var corner := node_index(floori((x + HALF) / STEP), floori((z + HALF) / STEP))
	for i: int in [corner, corner + 1, corner + SIDE, corner + SIDE + 1]:
		if lake_of[i] != NO_LAKE:
			return lake_levels[lake_of[i]]
	return -INF


## Which nodes belong to the same land as a point: 1 where one can walk or wade to.
func mainland(from: Vector2) -> PackedByteArray:
	var reached := PackedByteArray()
	reached.resize(SIDE * SIDE)
	var start := nearest_node(from)
	var open := PackedInt32Array([start])
	reached[start] = 1
	while not open.is_empty():
		var i := open[-1]
		open.resize(open.size() - 1)
		for step: int in [-1, 1, -SIDE, SIDE]:
			var next := i + step
			if next >= 0 and next < is_dry.size() and reached[next] == 0 and is_dry[next] == 1:
				reached[next] = 1
				open.append(next)
	return reached


static func nearest_node(at: Vector2) -> int:
	var column := roundi((at.x + HALF) / STEP)
	var row := roundi((at.y + HALF) / STEP)
	return node_index(column, row) if column >= 0 and row >= 0 and column < SIDE and row < SIDE else -1


static func node_index(column: int, row: int) -> int:
	return clampi(row, 0, SIDE - 2) * SIDE + clampi(column, 0, SIDE - 2)


static func node_position(index: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2((index % SIDE) * STEP - HALF, (index / SIDE) * STEP - HALF)


func _between(grid: PackedColorArray, x: float, z: float) -> Color:
	var u := clampf((x + HALF) / STEP, 0.0, SIDE - 1.001)
	var v := clampf((z + HALF) / STEP, 0.0, SIDE - 1.001)
	var i := int(v) * SIDE + int(u)
	var fu := u - int(u)
	var fv := v - int(v)
	fu = fu * fu * (3.0 - 2.0 * fu)
	fv = fv * fv * (3.0 - 2.0 * fv)
	return grid[i].lerp(grid[i + 1], fu).lerp(grid[i + SIDE].lerp(grid[i + SIDE + 1], fu), fv)


func _plan_climate(setup_noise: Callable) -> void:
	var warmth := FastNoiseLite.new()
	var rain := FastNoiseLite.new()
	var range_noise := FastNoiseLite.new()
	var coast := FastNoiseLite.new()
	setup_noise.call(warmth, 21, 0.00030, 2)
	setup_noise.call(rain, 22, 0.00052, 3)
	setup_noise.call(range_noise, 23, 0.00046, 3)
	setup_noise.call(coast, 24, 0.00075, 4)
	climate.resize(SIDE * SIDE)
	for i in climate.size():
		var at := node_position(i)
		var shore := at.length() / 3600.0 + coast.get_noise_2dv(at) * 0.30
		var land := 1.0 - smoothstep(0.74, 1.0, shore)
		climate[i] = Color(
			clampf(0.52 + at.y / HALF * 0.42 + warmth.get_noise_2dv(at) * 0.30, 0.0, 1.0),
			clampf(0.52 + rain.get_noise_2dv(at) * 0.85, 0.0, 1.0),
			smoothstep(0.02, 0.50, range_noise.get_noise_2dv(at) - at.y / HALF * 0.10) * smoothstep(0.35, 0.95, land),
			land)
	_choose_start()
	wetness.resize(climate.size())
	for i in climate.size():
		var here := climate[i]
		wetness[i] = Color(smoothstep(0.66, 0.76, here.g) * (1.0 - smoothstep(0.08, 0.25, here.b)) * smoothstep(0.16, 0.30, here.r), 0.0, 0.0, 1.0)


## Finds the friendliest place near the middle and makes sure it stays friendly.
func _choose_start() -> void:
	var best := node_index(SIDE / 2, SIDE / 2)
	var best_score := INF
	for i in climate.size():
		var at := node_position(i)
		if at.length() > 1500.0:
			continue
		var here := climate[i]
		var score := absf(here.r - START_CLIMATE.r) * 2.0 + absf(here.g - START_CLIMATE.g) * 2.0 + here.b * 4.0 \
			+ at.length() / 4000.0 + absf(_hills.get_noise_2dv(at)) * 0.6
		if score < best_score:
			best_score = score
			best = i
	start_lake = node_position(best)
	for i in climate.size():
		var away := node_position(i).distance_to(start_lake)
		if away < 900.0:
			climate[i] = climate[i].lerp(START_CLIMATE, smoothstep(900.0, 380.0, away))


## Fills the land with water from the sea upwards. The first path that reaches a node
## is the lowest way out of it, so every node learns where its rain runs to.
func _flood() -> void:
	var total := SIDE * SIDE
	_ground.resize(total)
	_filled.resize(total)
	_filled.fill(INF)
	_downstream.resize(total)
	_downstream.fill(-1)
	for i in total:
		var at := node_position(i)
		_ground[i] = maxf(raw_height(at.x, at.y, climate[i], wetness[i].r), SEA)
	var waiting := FloodQueue.new()
	for i in total:
		@warning_ignore("integer_division")
		var row := i / SIDE
		var column := i % SIDE
		if row == 0 or column == 0 or row == SIDE - 1 or column == SIDE - 1:
			_filled[i] = _ground[i]
			waiting.push(_filled[i], i)
	while not waiting.is_empty():
		var from := waiting.pop()
		_order.append(from)
		var column := from % SIDE
		@warning_ignore("integer_division")
		var row := from / SIDE
		for step in NEIGHBOURS:
			var c := column + step.x
			var r := row + step.y
			if c < 0 or r < 0 or c >= SIDE or r >= SIDE:
				continue
			var i := r * SIDE + c
			if _filled[i] < INF:
				continue
			_filled[i] = maxf(_ground[i], _filled[from])
			_downstream[i] = from
			waiting.push(_filled[i], i)


## Hollows that hold enough water become lakes. The rest drain through their rim.
func _plan_lakes() -> void:
	lake_of.resize(SIDE * SIDE)
	lake_of.fill(NO_LAKE)
	var seen: Dictionary[int, bool] = {}
	# The start lake comes first and is always kept, so others have to stay clear of it.
	var start := node_index(roundi((start_lake.x + HALF) / STEP), roundi((start_lake.y + HALF) / STEP))
	for first: int in PackedInt32Array([start]) + _order:
		if seen.has(first) or not _holds_water(first):
			continue
		var nodes := PackedInt32Array([first])
		seen[first] = true
		var next := 0
		var depth := 0.0
		var crowded := false
		while next < nodes.size():
			var here := nodes[next]
			next += 1
			depth = maxf(depth, _filled[here] - _ground[here])
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					var i := here + dz * SIDE + dx
					if lake_of[i] != NO_LAKE:
						crowded = true
					if absi(dx) <= 1 and absi(dz) <= 1 and not seen.has(i) and _holds_water(i):
						seen[i] = true
						nodes.append(i)
		if first != start and (crowded or depth < LAKE_DEPTH or nodes.size() < MIN_LAKE_NODES or nodes.size() > MAX_LAKE_NODES):
			continue
		var level := INF
		var bottom := INF
		for i in nodes:
			bottom = minf(bottom, _ground[i])
			level = minf(level, _filled[i])
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					lake_of[i + dz * SIDE + dx] = lake_levels.size()
					wetness[i + dz * SIDE + dx].g = 1.0
		lake_levels.append(level - 0.3)
		_lowest_levels.append(minf(level - 0.3, maxf(bottom + DEPTH_KEPT, SEA + 0.4)))


func _holds_water(i: int) -> bool:
	return _filled[i] - _ground[i] > 0.05 and wetness[i].r < 0.3 and climate[i].a > 0.9


func _plan_rivers() -> void:
	var total := SIDE * SIDE
	var rain := PackedFloat32Array()
	rain.resize(total)
	var levels := PackedFloat32Array()
	levels.resize(total)
	levels.fill(INF)
	var upstream: Dictionary[int, PackedInt32Array] = {}
	for step in range(_order.size() - 1, -1, -1):
		var i := _order[step]
		if climate[i].a > 0.5:
			rain[i] += 0.25 + climate[i].g * 1.1 + climate[i].b * 0.6
		var lake := lake_of[i] if _filled[i] - _ground[i] > 0.05 else NO_LAKE
		var level := minf(levels[i], _ground[i] - 0.8)
		if lake != NO_LAKE:
			lake_levels[lake] = maxf(minf(lake_levels[lake], levels[i]), _lowest_levels[lake])
			level = lake_levels[lake]
		levels[i] = maxf(level, SEA)
		var out := _downstream[i]
		if out < 0:
			continue
		rain[out] += rain[i]
		if rain[i] < RIVER_RAIN:
			continue
		levels[out] = minf(levels[out], levels[i])
		if _ground[i] > SEA or wetness[i].r > 0.3:
			if not upstream.has(out):
				upstream[out] = PackedInt32Array()
			upstream[out].append(i)
	# A lake only knows its final level after all its nodes were visited.
	for i in total:
		if lake_of[i] != NO_LAKE and _filled[i] - _ground[i] > 0.05:
			levels[i] = lake_levels[lake_of[i]]
	# Where a lake kept its water, the river above it cannot lie lower.
	for i in _order:
		if _downstream[i] >= 0 and rain[i] >= RIVER_RAIN:
			levels[i] = maxf(levels[i], levels[_downstream[i]])
	for i in total:
		if rain[i] < RIVER_RAIN or _downstream[i] < 0 or (_ground[i] <= SEA and wetness[i].r <= 0.3):
			continue
		var out := _downstream[i]
		var here := _bend(i)
		var end := (here + _bend(out)) * 0.5
		var end_level := (levels[i] + levels[out]) * 0.5
		var width := _half_width(rain[i])
		if not upstream.has(i):
			_add_curve(here, here.lerp(end, 0.5), end, levels[i], levels[i], end_level, 0.6, width)
			continue
		for source in upstream[i]:
			_add_curve((_bend(source) + here) * 0.5, here, end, (levels[source] + levels[i]) * 0.5, levels[i], end_level, _half_width(rain[source]), width)


## Puts islands into the open sea, long after everything on the main one is settled. Nothing
## there moves by it, so worlds that are older than these islands have them as well.
func _raise_islets(setup_noise: Callable) -> void:
	var coast := FastNoiseLite.new()
	setup_noise.call(coast, 25, 0.0042, 3)
	var shallows := PackedVector2Array()
	for i in climate.size():
		# Only the rim matters: nodes with open sea beside them.
		if climate[i].a > 0.0 and (climate[mini(i + 1, climate.size() - 1)].a <= 0.0 or climate[maxi(i - 1, 0)].a <= 0.0 or climate[mini(i + SIDE, climate.size() - 1)].a <= 0.0 or climate[maxi(i - SIDE, 0)].a <= 0.0):
			shallows.append(node_position(i))
	for reach in ISLET_REACHES:
		var middle: Variant = _open_sea(shallows, reach)
		if not middle is Vector2:
			continue
		var is_big := reach == ISLET_REACHES[0]
		islets.append(Vector3(middle.x, middle.y, reach))
		var nodes := ceili(reach / STEP)
		var centre := nearest_node(middle)
		for dz in range(-nodes, nodes + 1):
			for dx in range(-nodes, nodes + 1):
				var i := centre + dz * SIDE + dx
				var at := node_position(i)
				var out := at.distance_to(middle) / reach
				if out >= 1.0:
					continue
				var land := 1.0 - smoothstep(0.52, 0.97, out + coast.get_noise_2dv(at) * (0.34 if is_big else 0.22) * smoothstep(0.0, 0.5, out))
				land *= 1.0 - smoothstep(0.9, 1.0, out)
				climate[i].a = land
				climate[i].g = minf(climate[i].g, 0.6)
				# A hill in the middle of the big one, to be seen from the other side.
				climate[i].b = 0.36 * smoothstep(0.5, 0.05, out) if is_big else 0.05 * land
				wetness[i] = Color(0.0, 0.0, 0.0, 1.0)
				_ground[i] = maxf(raw_height(at.x, at.y, climate[i], 0.0), SEA)
		for i in 24:
			shallows.append(middle + Vector2.from_angle(i * TAU / 24.0) * reach)


## The middle of a stretch of open sea wide enough for an island, as near to the start as there
## is one, or null.
func _open_sea(shallows: PackedVector2Array, reach: float) -> Variant:
	var limit := HALF - ISLET_EDGE - reach
	var kept := (reach + DEEP_BETWEEN) * (reach + DEEP_BETWEEN)
	var best: Variant = null
	var nearest := INF
	for i in climate.size():
		if climate[i].a > 0.0 or i % 2 == 1:
			continue
		var at := node_position(i)
		if absf(at.x) > limit or absf(at.y) > limit:
			continue
		var gap := at.distance_squared_to(start_lake)
		if gap >= nearest:
			continue
		var is_open := true
		for rim in shallows:
			if rim.distance_squared_to(at) < kept:
				is_open = false
				break
		if is_open:
			nearest = gap
			best = at
	return best


## Rivers do not follow the grid, so each node is moved a little.
func _bend(i: int) -> Vector2:
	var random := RandomNumberGenerator.new()
	random.seed = hash([_seed, "river", i])
	return node_position(i) + Vector2(random.randf_range(-11.0, 11.0), random.randf_range(-11.0, 11.0))


static func _half_width(rain: float) -> float:
	return clampf(0.085 * sqrt(rain), 1.4, 9.5)


func _add_curve(a: Vector2, b: Vector2, c: Vector2, level_a: float, level_b: float, level_c: float, width_a: float, width_c: float) -> void:
	const PIECES := 3
	var from := a
	var from_level := level_a
	for piece in range(1, PIECES + 1):
		var t := piece / float(PIECES)
		var to := a.lerp(b, t).lerp(b.lerp(c, t), t)
		var to_level := lerpf(lerpf(level_a, level_b, t), lerpf(level_b, level_c, t), t)
		var index := segments.size() / SEGMENT_SIZE
		segments.append_array([from.x, from.y, to.x, to.y, from_level, to_level, lerpf(width_a, width_c, (piece - 1) / float(PIECES)), lerpf(width_a, width_c, t)])
		var low := ((from.min(to) - Vector2.ONE * RIVER_REACH) / SQUARE).floor()
		var high := ((from.max(to) + Vector2.ONE * RIVER_REACH) / SQUARE).floor()
		for z in range(int(low.y), int(high.y) + 1):
			for x in range(int(low.x), int(high.x) + 1):
				var square := Vector2i(x, z)
				if not rivers_near.has(square):
					rivers_near[square] = PackedInt32Array()
				rivers_near[square].append(index)
		from = to
		from_level = to_level


## A queue that always gives the lowest node first.
class FloodQueue:
	var _keys: PackedFloat32Array = []
	var _nodes: PackedInt32Array = []

	func is_empty() -> bool:
		return _nodes.is_empty()

	func push(key: float, node: int) -> void:
		var i := _nodes.size()
		_keys.append(key)
		_nodes.append(node)
		while i > 0:
			var parent := (i - 1) >> 1
			if _keys[parent] <= key:
				break
			_keys[i] = _keys[parent]
			_nodes[i] = _nodes[parent]
			i = parent
		_keys[i] = key
		_nodes[i] = node

	func pop() -> int:
		var top := _nodes[0]
		var last := _nodes.size() - 1
		var key := _keys[last]
		var node := _nodes[last]
		_keys.resize(last)
		_nodes.resize(last)
		var i := 0
		while last > 0:
			var child := i * 2 + 1
			if child >= last:
				break
			if child + 1 < last and _keys[child + 1] < _keys[child]:
				child += 1
			if _keys[child] >= key:
				break
			_keys[i] = _keys[child]
			_nodes[i] = _nodes[child]
			i = child
		if last > 0:
			_keys[i] = key
			_nodes[i] = node
		return top
