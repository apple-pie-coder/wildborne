class_name RoofForm
extends RefCounted
## The shape of one cell of a roof, as a small number. A roof rises one step per cell from
## the sides that end there (bits 0 to 3) and from corners where only the corner does (bits 4
## to 7, corner i lies between side i and i + 1). Sides are the directions of BuildingGrid.
## tools/assets/build_building.py makes the models from the same rule.

## The plain slope, with its low side at direction 2.
const SLOPE := 4
## What a side of a cell looks like from outside.
enum Edge { LOW, HIGH, RISING, FALLING, PEAK }

static var _usual: Dictionary[int, Vector2i] = {}


static func turned(form: int, turn: int) -> int:
	var made := 0
	for i in 4:
		if form & (1 << i):
			made |= 1 << posmod(i + turn, 4)
		if form & (16 << i):
			made |= 16 << posmod(i + turn, 4)
	return made


## The form that a model exists for, and how often it is turned.
static func usual(form: int) -> Vector2i:
	if not _usual.has(form):
		var best := Vector2i(form, 0)
		for turn in 4:
			var back := turned(form, -turn)
			if back == SLOPE:
				best = Vector2i(SLOPE, turn)
				break
			if back < best.x:
				best = Vector2i(back, turn)
		_usual[form] = best
	return _usual[form]


## Height in steps over a point of the cell, which goes from -1 to 1 along x and z.
static func height(form: int, at: Vector2) -> float:
	var gaps := PackedFloat32Array()
	for way in BuildingGrid.DIRECTIONS:
		gaps.append((1.0 - at.dot(Vector2(way))) * 0.5)
	var best := 1.0
	for i in 4:
		if form & (1 << i):
			best = minf(best, gaps[i])
		if form & (16 << i):
			best = minf(best, maxf(gaps[i], gaps[(i + 1) % 4]))
	return best


## How a side looks. RISING goes up towards the next direction, FALLING towards the one before.
static func edge(form: int, way: int) -> Edge:
	way = posmod(way, 4)
	var ahead := Vector2(BuildingGrid.DIRECTIONS[way])
	var left := Vector2(BuildingGrid.DIRECTIONS[(way + 1) % 4])
	var to := height(form, ahead + left)
	var from := height(form, ahead - left)
	if to > 0.5 and from > 0.5:
		return Edge.HIGH
	if to > 0.5:
		return Edge.RISING
	if from > 0.5:
		return Edge.FALLING
	return Edge.PEAK if height(form, ahead) > 0.25 else Edge.LOW


## Whether two roofs of the same height go on into each other over a side of the first.
static func meets(form: int, way: int, other: int) -> bool:
	var mine := edge(form, way)
	var theirs := edge(other, way + 2)
	match mine:
		Edge.RISING:
			return theirs == Edge.FALLING
		Edge.FALLING:
			return theirs == Edge.RISING
		Edge.LOW:
			return false
	return theirs == mine


## The flat pieces the roof is made of: outlines from -1 to 1, each convex.
static func facets(form: int) -> Array[PackedVector2Array]:
	var made: Array[PackedVector2Array] = []
	var slopes: Array[Vector2] = []
	for i in 8:
		# Eight triangles around the middle are flat for every form.
		var a := Vector2.UP.rotated(i * PI / 4.0).snapped(Vector2.ONE * 0.01).sign()
		var b := Vector2.UP.rotated((i + 1) * PI / 4.0).snapped(Vector2.ONE * 0.01).sign()
		var middle := height(form, Vector2.ZERO)
		var rise_a := height(form, a) - middle
		var rise_b := height(form, b) - middle
		var size := a.cross(b)
		var slope := Vector2(rise_a * b.y - rise_b * a.y, rise_b * a.x - rise_a * b.x) / size
		if not made.is_empty() and slopes[-1].is_equal_approx(slope):
			made[-1].append(b)
		else:
			made.append(PackedVector2Array([Vector2.ZERO, a, b]))
			slopes.append(slope)
	if made.size() > 1 and slopes[0].is_equal_approx(slopes[-1]):
		var last: PackedVector2Array = made.pop_back()
		last.append_array(made[0].slice(2))
		made[0] = last
	return made
