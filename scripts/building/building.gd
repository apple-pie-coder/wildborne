class_name Building
extends RefCounted
## Everything that stands on one grid. Knows what carries what, without any scene, so
## that nothing can float, double or vanish.

signal changed
## Parts have aged or were mended. `matters` when they do less or more than before.
signal worn(matters: bool)

## Goes up with every change, so that others know when what they worked out is old.
var revision: int = 0

## Farther than anything can hold.
const FALLS := 1000
## In squares from the first part. No house grows that large.
const FARTHEST_CELL := 2000.0
## In metres above or below the first part. A fence may run down a whole hill.
const FARTHEST_GROUND := 1000.0

## From the grid to the world. Never leans.
var frame := Transform3D.IDENTITY

var _parts: Dictionary[Vector4i, PlacedPart] = {}
## Distance of every part from what carries it.
var _costs: Dictionary[Vector4i, int] = {}
## The same parts by the column of cells they belong to.
var _columns: Dictionary[Vector2i, Array] = {}
## They reach over many cells, so they are looked through one by one.
var _bridges: Array[PlacedPart] = []


func _init(at: Vector3 = Vector3.ZERO, turn: float = 0.0) -> void:
	frame = Transform3D(Basis(Vector3.UP, turn), at)


func parts() -> Array[PlacedPart]:
	return _parts.values()


func size() -> int:
	return _parts.size()


## Call after the soundness of parts has changed.
func show_wear(matters: bool) -> void:
	if matters:
		revision += 1
	worn.emit(matters)


func find(layer: BuildingPart.Layer, at: Vector4i) -> PlacedPart:
	return _parts.get(PlacedPart.key_of(layer, at))


func floor_at(cell: Vector3i) -> PlacedPart:
	return find(BuildingPart.Layer.FLOOR, Vector4i(cell.x, cell.y, cell.z, 0))


func roof_at(cell: Vector3i) -> PlacedPart:
	return find(BuildingPart.Layer.ROOF, Vector4i(cell.x, cell.y, cell.z, 0))


## Why a part cannot stand at its place, or nothing when it can. The ground is checked
## by whoever knows the world.
func problem_with(wanted: PlacedPart) -> String:
	var there: PlacedPart = _parts.get(wanted.key())
	if there != null and there.part == wanted.part and there.turn == wanted.turn and there.shape == wanted.shape:
		return "That is already there"
	if there != null and not can_replace(there, wanted):
		return "Something else depends on what is there"
	if there != null and wanted.part.layer == BuildingPart.Layer.ROOF and there.part.rise != wanted.part.rise and falls_with(there).size() > 1:
		return "Take down the old roof here first"
	if wanted.part.layer == BuildingPart.Layer.EDGE:
		var overlap := _wall_across(wanted, there)
		if overlap != null and overlap != sunk_under(wanted):
			return "Another wall is in the way"
		if overlap != null and falls_with(overlap).size() > 1:
			return "Take down the sunken wall here first"
	var crossed := _bridge_across(wanted)
	if not crossed.is_empty():
		return crossed
	if not _holds(wanted):
		return missing_below(wanted.part)
	if wanted.part.layer == BuildingPart.Layer.ROOF:
		for other in roofs_across(wanted):
			if falls_with(other).size() > 1:
				return "Take down the old roof here first"
	return ""


## What a part cannot do without.
static func missing_below(part: BuildingPart) -> String:
	if part.is_gable:
		return "Put a low wall under it first"
	match part.layer:
		BuildingPart.Layer.DOOR:
			return "It needs a window" if part.is_shutter else "It needs a doorway"
		BuildingPart.Layer.PANE:
			return "It needs a window"
		BuildingPart.Layer.HATCH:
			return "It needs a piece of roof that slopes one way"
	return "It needs something to rest on"


## What keeps a bridge from beginning at an edge, or something else from closing the way onto one.
func _bridge_across(wanted: PlacedPart) -> String:
	match wanted.part.layer:
		BuildingPart.Layer.BRIDGE:
			if not BridgePlanner.is_possible(wanted.span):
				return "A bridge has to lead somewhere"
			var wall := find(BuildingPart.Layer.EDGE, wanted.at)
			if wall != null and not wall.part.has_opening:
				return "A wall is in the way"
			if floor_at(BuildingGrid.cells_beside(wanted.at)[1 - wanted.turn]) != null:
				return "The floor goes on here"
		BuildingPart.Layer.EDGE:
			if not wanted.part.has_opening and find(BuildingPart.Layer.BRIDGE, wanted.at) != null:
				return "A bridge begins here"
		BuildingPart.Layer.FLOOR:
			for way in 4:
				var bridge := find(BuildingPart.Layer.BRIDGE, BuildingGrid.edge(wanted.cell(), way))
				if bridge != null and BuildingGrid.cells_beside(bridge.at)[1 - bridge.turn] == wanted.cell():
					return "A bridge is in the way"
	return ""


## Whether a wall at an edge would stand with its lower half in the side of a foundation that
## is one step higher.
func is_sunk(at: Vector4i) -> bool:
	return BuildingGrid.cells_beside(at).any(func(cell: Vector3i) -> bool:
		var higher := floor_at(cell + Vector3i.UP)
		return higher != null and higher.part.on_ground and not higher.part.over_water and not higher.part.on_posts)


## The sunken wall that makes way for one on the foundation it hides in, or null.
func sunk_under(wanted: PlacedPart) -> PlacedPart:
	if wanted.part.layer != BuildingPart.Layer.EDGE or wanted.part.on_ground:
		return null
	var below := wanted.at - Vector4i(0, 1, 0, 0)
	var other := find(BuildingPart.Layer.EDGE, below)
	return other if other != null and other.part.steps_high == 2 and is_sunk(below) else null


## Roofs over the same cell at another height. There is only one between two floors, so they
## make way for a new one.
func roofs_across(wanted: PlacedPart) -> Array[PlacedPart]:
	var found: Array[PlacedPart] = []
	for side: int in [-1, 1]:
		for up in range(1, RoofPlan.HIGHEST * 2):
			var cell := wanted.cell() + Vector3i.UP * up * side
			if _is_floored_between(wanted.cell(), side, up):
				break
			var other := roof_at(cell)
			if other != null:
				found.append(other)
	return found


func _is_floored_between(cell: Vector3i, side: int, up: int) -> bool:
	return floor_at(cell + Vector3i.UP * (up if side > 0 else 1 - up)) != null


## Whether the top of a wall lies along an edge.
func wall_top_at(at: Vector4i) -> bool:
	return _wall_top(at) < FALLS


## Whether one part can take the place of another without anything coming down.
func can_replace(old: PlacedPart, new: PlacedPart) -> bool:
	if old.part.layer != new.part.layer:
		return false
	_parts[old.key()] = new
	var fallen := _settle(old.key(), true)
	_parts[old.key()] = old
	return fallen.is_empty()


## Puts a part in. Returns what stood there before, or null.
func put(new: PlacedPart) -> PlacedPart:
	var key := new.key()
	var old: PlacedPart = _parts.get(key)
	_add(new)
	if old != null:
		_column_of(old).erase(old)
		_bridges.erase(old)
		_settle(key, false)
	else:
		_relax([new])
	revision += 1
	changed.emit()
	return old


## What would come down with a part, itself first.
func falls_with(taken: PlacedPart) -> Array[PlacedPart]:
	if _parts.get(taken.key()) != taken:
		return []
	_parts.erase(taken.key())
	var fallen: Array[PlacedPart] = [taken]
	fallen.append_array(_settle(taken.key(), true))
	_parts[taken.key()] = taken
	return fallen


## Takes a part out together with everything that rested on it.
func take(taken: PlacedPart) -> Array[PlacedPart]:
	if _parts.get(taken.key()) != taken:
		return []
	_remove(taken)
	var fallen: Array[PlacedPart] = [taken]
	fallen.append_array(_settle(taken.key(), false))
	for gone in fallen.slice(1):
		_remove(gone)
	revision += 1
	changed.emit()
	return fallen


## `way` is the side it swings to, 1 or -1. A bar falls behind a door that is shut from inside.
func toggle_door(door: PlacedPart, way: int = 1, is_inside: bool = false) -> void:
	door.swing = 0 if door.is_open else way
	door.is_barred = not door.is_open and is_inside and door.part.bar != null
	revision += 1
	changed.emit()


func _add(part: PlacedPart) -> void:
	_parts[part.key()] = part
	_match_windows(part.at)
	var column := Vector2i(part.at.x, part.at.z)
	if not _columns.has(column):
		_columns[column] = []
	_columns[column].append(part)
	if part.part.layer == BuildingPart.Layer.BRIDGE:
		_bridges.append(part)


## Shutters and panes are as large as the window they belong to, also when that is exchanged.
func _match_windows(at: Vector4i) -> void:
	var wall := find(BuildingPart.Layer.EDGE, at)
	if wall == null or not wall.part.has_window:
		return
	for layer: BuildingPart.Layer in [BuildingPart.Layer.DOOR, BuildingPart.Layer.PANE]:
		var inside := find(layer, at)
		if inside != null and inside.part.looks.has(int(wall.part.window_size)):
			inside.shape = wall.part.window_size
		elif inside != null:
			inside.shape = 0


func _remove(part: PlacedPart) -> void:
	_parts.erase(part.key())
	_costs.erase(part.key())
	_column_of(part).erase(part)
	_bridges.erase(part)


func _column_of(part: PlacedPart) -> Array:
	return _columns.get(Vector2i(part.at.x, part.at.z), [])


## Works out what happens after the part at `key` was taken or exchanged, and returns what
## nothing holds up any more. Only parts that hung on it are looked at. A trial leaves
## everything as it was.
func _settle(key: Vector4i, is_trial: bool) -> Array[PlacedPart]:
	var before: Dictionary[Vector4i, int] = {}
	var doubtful: Array[PlacedPart] = []
	var here: PlacedPart = _parts.get(key)
	before[key] = _costs.get(key, FALLS)
	_costs.erase(key)
	if here != null:
		doubtful.append(here)
	var waiting := _around(Vector3i(key.x, key.y, key.z))
	while not waiting.is_empty():
		var part: PlacedPart = waiting.pop_back()
		var own := part.key()
		if _parts.get(own) == part and _costs.has(own) and _best_support(part) > _costs[own]:
			before[own] = _costs[own]
			_costs.erase(own)
			doubtful.append(part)
			waiting.append_array(_around(part.cell()))
	_relax(doubtful, before)
	var fallen: Array[PlacedPart] = []
	for part in doubtful:
		if not _costs.has(part.key()):
			fallen.append(part)
	if is_trial:
		for own in before:
			if before[own] < FALLS:
				_costs[own] = before[own]
			else:
				_costs.erase(own)
	return fallen


## Gives parts their distance from what carries them: 0 on the ground or on a wall, one
## more for each part it hangs on. What is beyond its reach gets none.
func _relax(some: Array[PlacedPart], before: Dictionary[Vector4i, int] = {}) -> void:
	var waiting := some.duplicate()
	var next := 0
	while next < waiting.size():
		var part: PlacedPart = waiting[next]
		next += 1
		var own := part.key()
		if _parts.get(own) != part:
			continue
		var best := _best_support(part)
		if best <= part.part.reach and best < _costs.get(own, FALLS):
			if not before.has(own):
				before[own] = _costs.get(own, FALLS)
			_costs[own] = best
			waiting.append_array(_around(part.cell()))


## Parts close enough to rest on something in this cell.
func _around(cell: Vector3i) -> Array[PlacedPart]:
	var found: Array[PlacedPart] = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for part: PlacedPart in _columns.get(Vector2i(cell.x + dx, cell.z + dz), []):
				if part.at.y >= cell.y - 2 and part.at.y <= cell.y + 2 and not part.part.on_ground:
					found.append(part)
	return found


func _holds(wanted: PlacedPart) -> bool:
	return _best_support(wanted) <= wanted.part.reach


## The shortest way down for one part, given the ways of the others.
func _best_support(wanted: PlacedPart) -> int:
	if wanted.part.on_ground:
		return 0
	var cell := wanted.cell()
	var best := FALLS
	match wanted.part.layer:
		BuildingPart.Layer.EDGE:
			best = _edge_support(wanted.at)
		BuildingPart.Layer.DOOR:
			var frame_part := find(BuildingPart.Layer.EDGE, wanted.at)
			if frame_part != null and (frame_part.part.has_window if wanted.part.is_shutter else frame_part.part.has_opening):
				best = _costs.get(frame_part.key(), FALLS)
		BuildingPart.Layer.PANE:
			var window := find(BuildingPart.Layer.EDGE, wanted.at)
			if window != null and window.part.has_window:
				best = _costs.get(window.key(), FALLS)
		BuildingPart.Layer.HATCH:
			var roof := roof_at(cell)
			if roof != null and roof.part.covers and roof.shape == RoofForm.SLOPE and roof.turn == wanted.turn and roof.part.rise == wanted.shape + 1:
				best = _costs.get(roof.key(), FALLS)
		BuildingPart.Layer.FLOOR:
			for way in 4:
				best = mini(best, _wall_top(BuildingGrid.edge(cell, way)))
				best = mini(best, _cost_of(floor_at(BuildingGrid.ahead(cell, way))) + 1)
		BuildingPart.Layer.ROOF:
			best = _roof_support(wanted)
		BuildingPart.Layer.STAIRS:
			best = _cost_of(floor_at(cell))
			var top := BuildingGrid.ahead(cell, wanted.turn, 1)
			best = mini(best, _cost_of(floor_at(top)))
			best = mini(best, _wall_top(BuildingGrid.edge(cell + Vector3i.UP, wanted.turn)))
			var below := BuildingGrid.ahead(cell, wanted.turn + 2, -1)
			best = mini(best, _turned_cost(BuildingPart.Layer.STAIRS, below, wanted.turn) + 1)
			# A flight goes on downwards from the one above, on posts of its own.
			best = mini(best, _turned_cost(BuildingPart.Layer.STAIRS, top, wanted.turn) + 1)
		BuildingPart.Layer.BRIDGE:
			best = _cost_of(floor_at(BuildingGrid.cells_beside(wanted.at)[wanted.turn]))
	return best


func _roof_support(wanted: PlacedPart) -> int:
	var cell := wanted.cell()
	var form := wanted.form()
	var best := FALLS
	for way in 4:
		var is_high := RoofForm.edge(form, way) == RoofForm.Edge.HIGH
		# Walls under the eaves and the sides, or a higher one at the top.
		best = mini(best, _wall_top(BuildingGrid.edge(cell + Vector3i.UP * wanted.part.rise * int(is_high), way)))
		# Other roofs: beside it or leaning against it, the course above, and the one below.
		var beside := roof_at(BuildingGrid.ahead(cell, way))
		if wanted.meets(way, beside):
			best = mini(best, _cost_of(beside) + 1)
		if is_high:
			var above := roof_at(BuildingGrid.ahead(cell, way, wanted.part.rise))
			if above != null and RoofForm.edge(above.form(), way + 2) == RoofForm.Edge.LOW:
				best = mini(best, _cost_of(above) + 1)
		elif RoofForm.edge(form, way) == RoofForm.Edge.LOW:
			for down: int in [1, 2]:
				var below := roof_at(BuildingGrid.ahead(cell, way, -down))
				if below != null and below.part.rise == down and RoofForm.edge(below.form(), way + 2) == RoofForm.Edge.HIGH:
					best = mini(best, _cost_of(below) + 1)
	return best


## A wall stands on a floor beside it or on the wall below.
func _edge_support(at: Vector4i) -> int:
	var best := _wall_top(at)
	for cell in BuildingGrid.cells_beside(at):
		best = mini(best, _cost_of(floor_at(cell)))
	return best


## The cost of a wall whose top ends at this edge.
func _wall_top(at: Vector4i) -> int:
	var best := FALLS
	for high in [1, 2]:
		var wall := find(BuildingPart.Layer.EDGE, at - Vector4i(0, high, 0, 0))
		if wall != null and wall.part.carries and wall.part.steps_high == high:
			best = mini(best, _cost_of(wall))
	return best


## A wall of two steps blocks the edge half way up as well.
func _wall_across(wanted: PlacedPart, replaced: PlacedPart) -> PlacedPart:
	for dy in range(-1, wanted.part.steps_high):
		if dy == 0:
			continue
		var other := find(BuildingPart.Layer.EDGE, wanted.at + Vector4i(0, dy, 0, 0))
		if other != null and other != replaced and (dy > 0 or other.part.steps_high > 1):
			return other
	return null


func _turned_cost(layer: BuildingPart.Layer, cell: Vector3i, turn: int) -> int:
	var other := find(layer, Vector4i(cell.x, cell.y, cell.z, 0))
	return _cost_of(other) if other != null and other.turn == posmod(turn, 4) else FALLS


func _cost_of(other: PlacedPart) -> int:
	return _costs.get(other.key(), FALLS) if other != null and other.part.carries else FALLS


## The highest floor under a point of the grid, or null. A little above the feet still counts.
func floor_below(point: Vector3) -> PlacedPart:
	var best: PlacedPart = null
	for placed: PlacedPart in _columns.get(BuildingGrid.cell_at(point), []):
		if placed.part.layer == BuildingPart.Layer.FLOOR and placed.at.y * BuildingGrid.STEP <= point.y + 0.3 and (best == null or placed.at.y > best.at.y):
			best = placed
	return best


## The bridge under a point, or null when a floor or nothing is nearer.
func bridge_below(point: Vector3) -> PlacedPart:
	if _bridges.is_empty():
		return null
	var under := floor_below(point)
	var top := under.at.y * BuildingGrid.STEP if under != null else -INF
	var best: PlacedPart = null
	for bridge in _bridges:
		var deck := bridge.deck_at(point)
		if deck > top and deck <= point.y + 0.3:
			top = deck
			best = bridge
	return best


## The highest walkable surface under a point of the grid, or -INF.
func surface_below(point: Vector3) -> float:
	var bridge := bridge_below(point)
	if bridge != null:
		return bridge.deck_at(point)
	var under := floor_below(point)
	return under.at.y * BuildingGrid.STEP if under != null else -INF


func bridges() -> Array[PlacedPart]:
	return _bridges


## The highest point of any ceiling or roof over a point of the grid, or -INF.
func top_over(point: Vector3) -> float:
	const ROOF_THICKNESS := 0.22
	var where := BuildingGrid.cell_at(point)
	var best := -INF
	for part: PlacedPart in _columns.get(where, []):
		var base := part.at.y * BuildingGrid.STEP
		if part.part.layer == BuildingPart.Layer.FLOOR and base > point.y - 0.1:
			best = maxf(best, base)
		elif part.part.layer == BuildingPart.Layer.ROOF and base > point.y - 0.6:
			var middle := BuildingGrid.cell_centre(part.cell())
			var spot := Vector2(point.x - middle.x, point.z - middle.z) / (BuildingGrid.CELL * 0.5)
			best = maxf(best, base + RoofForm.height(part.form(), spot) * part.part.rise * BuildingGrid.STEP + ROOF_THICKNESS)
	return best


## Whether a body as wide as `radius` is stopped by a wall, a closed door or the edge of a
## floor on its way between two points of the grid. For animals, which have no colliders.
## `as_if_shut` asks what it would be like with every door and gate shut.
func stops(from: Vector3, to: Vector3, radius: float, tall: float, as_if_shut: bool = false) -> bool:
	const STEP_UP := 0.5
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var low := BuildingGrid.cell_at(from.min(to) - Vector3.ONE * radius)
	var high := BuildingGrid.cell_at(from.max(to) + Vector3.ONE * radius)
	for z in range(low.y, high.y + 2):
		for x in range(low.x, high.x + 2):
			for placed: PlacedPart in _columns.get(Vector2i(x, z), []):
				var part := placed.part
				if part.layer == BuildingPart.Layer.EDGE:
					var base := placed.at.y * BuildingGrid.STEP
					var least := base + (minf(placed.ends.x, placed.ends.y) if part.follows_ground else 0.0)
					var most := base + (maxf(placed.ends.x, placed.ends.y) if part.follows_ground else 0.0)
					if most + part.tall() < from.y + 0.25 or least > from.y + tall + STEP_UP:
						continue
					var ends := BuildingGrid.ends(placed.at)
					var left := Vector2(ends[0].x, ends[0].z) * BuildingGrid.CELL
					var right := Vector2(ends[1].x, ends[1].z) * BuildingGrid.CELL
					if part.has_opening and not _is_shut(placed, as_if_shut):
						# The jambs still stand on both sides of the way through.
						var middle := (left + right) * 0.5
						var way := (right - left).normalized() * 0.5
						if _comes_near(a, b, left, middle - way, radius * 0.6) or _comes_near(a, b, middle + way, right, radius * 0.6):
							return true
					elif (part.stands_open and not part.is_railed) or (part.is_gate and placed.is_open and not as_if_shut):
						# Only the posts are left.
						if _comes_near(a, b, left, left, radius * 0.6) or _comes_near(a, b, right, right, radius * 0.6):
							return true
					elif _comes_near(a, b, left, right, radius):
						return true
				elif part.layer == BuildingPart.Layer.FLOOR or part.is_slope:
					var top := placed.at.y * BuildingGrid.STEP
					if top > from.y + STEP_UP and top < from.y + tall and BuildingGrid.cell_at(to) == Vector2i(x, z) and part.layer == BuildingPart.Layer.FLOOR:
						return true
	for bridge in _bridges:
		var deck := bridge.deck_at(to)
		if deck > from.y + STEP_UP and deck < from.y + tall:
			return true
	return false


func _is_shut(doorway: PlacedPart, as_if_shut: bool = false) -> bool:
	var door := find(BuildingPart.Layer.DOOR, doorway.at)
	return door != null and (as_if_shut or not door.is_open)


static func _comes_near(a: Vector2, b: Vector2, c: Vector2, d: Vector2, gap: float) -> bool:
	var points := Geometry2D.get_closest_points_between_segments(a, b, c, d)
	return points[0].distance_squared_to(points[1]) < gap * gap


## Radius around the frame that holds every part.
func radius() -> float:
	var most := 0.0
	for key in _parts:
		most = maxf(most, Vector2((key.x + 0.5) * BuildingGrid.CELL, (key.z + 0.5) * BuildingGrid.CELL).length())
	for bridge in _bridges:
		var far := BuildingGrid.edge_centre(bridge.at) + bridge.span
		most = maxf(most, Vector2(far.x, far.z).length())
	return most + BuildingGrid.CELL


func to_data() -> Dictionary:
	return {"at": [frame.origin.x, frame.origin.y, frame.origin.z], "turn": frame.basis.get_euler().y,
		"parts": _parts.values().map(func(part: PlacedPart) -> Dictionary: return part.to_data())}


## Returns what was paid for parts that no longer exist or can no longer stand.
func load_data(data: Variant, book: Dictionary[StringName, BuildingPart]) -> Array[Dictionary]:
	_parts.clear()
	_costs.clear()
	_columns.clear()
	_bridges.clear()
	var returned: Array[Dictionary] = []
	if data is Array:
		for entry: Variant in data:
			var where := Saved.numbers(entry.get("at"), 4) if entry is Dictionary else PackedFloat64Array()
			# No house is so large that a part could lie that far from its first one.
			if where.is_empty() or maxf(maxf(absf(where[0]), absf(where[1])), absf(where[2])) > FARTHEST_CELL:
				continue
			var paid := Saved.amounts(entry.get("paid"))
			var kind: BuildingPart = book.get(Saved.name(entry, "part"))
			if kind == null:
				returned.append(paid)
				continue
			var part := PlacedPart.new(kind, Vector4i(int(where[0]), int(where[1]), int(where[2]), clampi(int(where[3]), 0, 1)), Saved.whole(entry, "turn", 0, -1000, 1000))
			# A form without a model comes from a newer version and becomes a plain one.
			if entry.has("shape") and kind.looks.has(Saved.whole(entry, "shape", -1)):
				part.shape = Saved.whole(entry, "shape")
			part.style = Saved.whole(entry, "style", -1, -1, 11)
			part.sound = Saved.number(entry, "sound", 1.0, 0.0, 1.0)
			part.paid = paid
			part.swing = Saved.whole(entry, "open", 0, -1, 1)
			part.is_barred = Saved.flag(entry, "barred") and not part.is_open and kind.bar != null
			var ends := Saved.numbers(entry.get("ends"), 2)
			if not ends.is_empty():
				part.ends = Vector2(ends[0], ends[1]).clampf(-FARTHEST_GROUND, FARTHEST_GROUND)
			if kind.layer == BuildingPart.Layer.BRIDGE:
				var span := Saved.numbers(entry.get("span"), 3)
				if span.is_empty() or not BridgePlanner.is_possible(Vector3(span[0], span[1], span[2])):
					returned.append(paid)
					continue
				part.span = Vector3(span[0], span[1], span[2])
				part.ends = part.ends.clampf(0.0, 1.0)
			if _parts.has(part.key()):
				returned.append(paid)
			else:
				_add(part)
	_relax(parts())
	for loose in parts().filter(func(part: PlacedPart) -> bool: return not _costs.has(part.key())):
		_remove(loose)
		returned.append(loose.paid)
	revision += 1
	changed.emit()
	return returned
