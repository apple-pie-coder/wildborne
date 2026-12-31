class_name Daylight
extends RefCounted
## How much of the light of the sky reaches every spot inside a house. Each spot is lit by the
## windows, doorways and gaps that it sees, and by what the walls around it throw back.
## 1 is an ordinary room, near a window it is a little more, and far from all of them almost
## nothing. Nothing here touches the scene, so spread() may run on another thread.

## Spots along one side of a cell.
const FINE := 3
const SPACING := BuildingGrid.CELL / FINE
## Size of the hole in the models: width, lower and upper end above the floor. Those of windows
## are written down in their parts.
const DOORWAY := Vector3(1.0, 0.0, 2.06)
## The hole of a window in a roof, and what opens where a whole piece of roof is gone.
const HATCH_AREA := 0.60
const HOLE_AREA := 2.6
## What still comes in around a closed door or shutters.
const CHINK := 0.03
## Height of the eyes' work: where the light is reckoned.
const DESK := 1.0
## The share of sky that makes an ordinary room.
const ORDINARY := 0.21
const BRIGHTEST := 1.75
## Eyes that got used to the dark still make out this much.
const DARKEST := 0.055
## How far light creeps around corners: the lower, the farther.
const SOAKS_UP := 0.05
const ROUNDS := 48
## Nobody builds so large a house that this would take long, but a file may say so.
const MOST_CELLS := 700


## One floor of the house.
class Storey:
	## In steps of the grid.
	var level: int
	## Cell to the height of what is above it, in metres over the floor.
	var tops: Dictionary[Vector2i, float] = {}
	## Cell to the form of the roof over it, or -1 for a flat ceiling.
	var forms: Dictionary[Vector2i, int] = {}
	## Cell to how many steps that roof rises.
	var rises: Dictionary[Vector2i, int] = {}
	## Cell to the square metres of sky over it, through a window in the roof or a hole.
	var holes: Dictionary[Vector2i, float] = {}
	## Edge (x, z, side) to what is open there: width, lower and upper end. Closed ones are missing.
	var gaps: Dictionary[Vector3i, Vector3] = {}
	## Cell to how well its room is closed. An open porch is no room.
	var closed: Dictionary[Vector2i, float] = {}
	var light: PackedFloat32Array = []
	## Where most of the light comes from, seen from above. The longer, the more it comes from
	## that one side; the shortest is light from everywhere.
	var from: PackedVector2Array = []


var storeys: Array[Storey] = []
## The lowest cell, and how many there are along x and z, with one empty row around them.
var corner := Vector2i.ZERO
var cells := Vector2i.ZERO


## Reads what matters off a building.
static func survey(building: Building) -> Daylight:
	var light := Daylight.new()
	var by_level: Dictionary[int, Storey] = {}
	var low := Vector2i.MAX
	var high := Vector2i.MIN
	var count := 0
	for placed in building.parts():
		if placed.part.layer != BuildingPart.Layer.FLOOR:
			continue
		var cell := placed.cell()
		var up := Shelter.roof_above(building, cell)
		if up < 0 or count >= MOST_CELLS:
			continue
		count += 1
		if not by_level.has(cell.y):
			by_level[cell.y] = Storey.new()
			by_level[cell.y].level = cell.y
		var storey := by_level[cell.y]
		var at := Vector2i(cell.x, cell.z)
		var roof := building.roof_at(cell + Vector3i(0, up, 0))
		storey.tops[at] = up * BuildingGrid.STEP
		storey.forms[at] = roof.form() if roof != null and roof.part.covers else -1
		storey.rises[at] = roof.part.rise if roof != null else 1
		var hole := _hole(building, cell + Vector3i(0, up, 0), roof)
		if hole > 0.0:
			storey.holes[at] = hole
		low = low.min(at)
		high = high.max(at)
	if by_level.is_empty():
		return light
	light.corner = low - Vector2i.ONE
	light.cells = high - low + Vector2i.ONE * 3
	var levels := by_level.keys()
	levels.sort()
	for level: int in levels:
		var storey := by_level[level]
		light.storeys.append(storey)
		for at in storey.tops:
			for way in 4:
				var edge := BuildingGrid.edge(Vector3i(at.x, level, at.y), way)
				var key := Vector3i(edge.x, edge.z, edge.w)
				if not storey.gaps.has(key):
					var gap := _gap(building, edge, storey.tops[at])
					if gap.x > 0.0:
						storey.gaps[key] = gap
		light._judge_rooms(storey)
	return light


## Square metres through which the sky shines in from above.
static func _hole(building: Building, cell: Vector3i, roof: PlacedPart) -> float:
	if roof == null or not roof.part.covers:
		return 0.0
	var hatch := building.find(BuildingPart.Layer.HATCH, Vector4i(cell.x, cell.y, cell.z, 0))
	var gone := 1.0 - roof.duty()
	return (HATCH_AREA * hatch.part.lets_light if hatch != null else 0.0) + (HOLE_AREA * gone if gone > 0.02 else 0.0)


## What is open in an edge under a ceiling of this height.
static func _gap(building: Building, edge: Vector4i, top: float) -> Vector3:
	var wall := building.find(BuildingPart.Layer.EDGE, edge)
	if wall == null or wall.part.follows_ground or wall.part.stands_open:
		return Vector3(BuildingGrid.CELL, 0.0, top)
	if wall.part.steps_high == 1:
		return Vector3(BuildingGrid.CELL, BuildingGrid.STEP, top) if building.find(BuildingPart.Layer.EDGE, edge + Vector4i(0, 1, 0, 0)) == null and top > BuildingGrid.STEP else Vector3.ZERO
	if not wall.part.has_window and not wall.part.has_opening:
		# Where boards are missing the light comes in between those that are left.
		var gone := 1.0 - wall.duty()
		return Vector3(BuildingGrid.CELL * gone * 0.4, 0.4, minf(2.0, top)) if gone > 0.02 else Vector3.ZERO
	var hole := wall.part.window if wall.part.has_window else DOORWAY
	var leaf := building.find(BuildingPart.Layer.DOOR, edge)
	var pane := building.find(BuildingPart.Layer.PANE, edge)
	if leaf != null and not leaf.is_open:
		hole.x *= CHINK
	elif pane != null:
		hole.x *= pane.part.lets_light
	return hole


## Finds the rooms of a storey and how much of what is around each is closed.
func _judge_rooms(storey: Storey) -> void:
	for start in storey.tops:
		if storey.closed.has(start):
			continue
		var room: Array[Vector2i] = [start]
		storey.closed[start] = 0.0
		var around := 0.0
		var kept := 0.0
		var next := 0
		while next < room.size():
			var at := room[next]
			next += 1
			for way in 4:
				var gap := gap_beside(storey, at, way)
				var beyond := at + BuildingGrid.DIRECTIONS[way]
				if gap.x >= BuildingGrid.CELL and storey.tops.has(beyond):
					if not storey.closed.has(beyond):
						storey.closed[beyond] = 0.0
						room.append(beyond)
					continue
				around += 1.0
				kept += 1.0 - gap.x * (gap.z - gap.y) / (BuildingGrid.CELL * maxf(storey.tops[at], 0.1))
		for at in room:
			storey.closed[at] = kept / maxf(around, 1.0)


static func gap_beside(storey: Storey, at: Vector2i, way: int) -> Vector3:
	var edge := BuildingGrid.edge(Vector3i(at.x, 0, at.y), way)
	return storey.gaps.get(Vector3i(edge.x, edge.z, edge.w), Vector3.ZERO)


## Works out the light on every floor.
func spread() -> void:
	for storey in storeys:
		_spread(storey)


func _spread(storey: Storey) -> void:
	var wide := cells.x * FINE
	var direct: PackedFloat32Array = []
	direct.resize(wide * cells.y * FINE)
	storey.from.resize(direct.size())
	var openings: Array[Array] = []
	for at in storey.tops:
		for way in 4:
			var gap := gap_beside(storey, at, way)
			if gap.x > 0.0 and gap.z > gap.y and not storey.tops.has(at + BuildingGrid.DIRECTIONS[way]):
				var out := Vector2(BuildingGrid.DIRECTIONS[way])
				openings.append([(Vector2(at) + Vector2(0.5, 0.5) + out * 0.5) * BuildingGrid.CELL, -out, gap])
	# Middle, height over the floor and size of what is open above.
	var above: Array[Array] = []
	for at in storey.holes:
		above.append([(Vector2(at) + Vector2(0.5, 0.5)) * BuildingGrid.CELL, storey.tops[at] + BuildingGrid.STEP * 0.5 * storey.rises[at], storey.holes[at]])
	# Which spots pass light on to which, and how much of it.
	var near: PackedInt32Array = []
	var share: PackedFloat32Array = []
	var spots: PackedInt32Array = []
	for at in storey.tops:
		for i in FINE * FINE:
			@warning_ignore("integer_division")
			var fine := Vector2i(i % FINE, i / FINE)
			var spot := index_of(at, fine)
			var place := (Vector2(at) + (Vector2(fine) + Vector2(0.5, 0.5)) / FINE) * BuildingGrid.CELL
			for opening in openings:
				var seen := _seen(storey, place, opening[0], opening[1], opening[2])
				direct[spot] += seen
				storey.from[spot] += (opening[0] as Vector2 - place).normalized() * seen
			for hole in above:
				var seen := _seen_above(storey, place, hole[0], hole[1], hole[2])
				direct[spot] += seen
				storey.from[spot] += (hole[0] as Vector2 - place).limit_length(1.0) * 0.5 * seen
			spots.append(spot)
			for way in 4:
				var step := BuildingGrid.DIRECTIONS[way]
				var beside := fine + step
				var passes := 1.0
				if beside.x < 0 or beside.y < 0 or beside.x >= FINE or beside.y >= FINE:
					var gap := gap_beside(storey, at, way)
					passes = minf(gap.x * (gap.z - gap.y) / (BuildingGrid.CELL * 2.0 * BuildingGrid.STEP), 1.0) if storey.tops.has(at + step) else 0.0
				near.append(spot + step.x + step.y * wide)
				share.append(passes)
	var soft := direct.duplicate()
	for turn in ROUNDS:
		var before := soft.duplicate()
		for n in spots.size():
			var spot := spots[n]
			var sum := 0.0
			for way in 4:
				var passes := share[n * 4 + way]
				sum += before[near[n * 4 + way]] * passes + before[spot] * (1.0 - passes) if passes > 0.0 else before[spot]
			soft[spot] = lerpf(sum * 0.25, direct[spot], SOAKS_UP)
	storey.light = direct
	for n in spots.size():
		# What creeps around corners comes from where it is brighter.
		var spot := spots[n]
		var slope := Vector2.ZERO
		for way in 4:
			slope += Vector2(BuildingGrid.DIRECTIONS[way]) * (soft[near[n * 4 + way]] - soft[spot]) * share[n * 4 + way]
		var whole := direct[spot] * 0.8 + soft[spot] * 0.9
		storey.from[spot] = ((storey.from[spot] * 0.8 + slope * 1.5) / maxf(whole, 0.0001)).limit_length(1.0)
	for at in storey.tops:
		var strength := smoothstep(0.35, 0.75, storey.closed[at])
		for i in FINE * FINE:
			@warning_ignore("integer_division")
			var spot := index_of(at, Vector2i(i % FINE, i / FINE))
			# An open shelter is never lighter than the land around it.
			var felt := minf(_felt(direct[spot] * 0.8 + soft[spot] * 0.9), lerpf(1.0, BRIGHTEST + DARKEST, smoothstep(0.3, 1.0, strength)))
			storey.light[spot] = lerpf(1.0, felt, strength)
			storey.from[spot] *= strength


static func _felt(sky: float) -> float:
	return DARKEST + BRIGHTEST * (1.0 - exp(-sky / ORDINARY / BRIGHTEST))


## The part of the view from a spot that an opening fills, or 0 if a wall is in between.
func _seen(storey: Storey, from: Vector2, middle: Vector2, inwards: Vector2, gap: Vector3) -> float:
	var way := from - middle
	var ahead := way.dot(inwards)
	if ahead <= 0.0:
		return 0.0
	var rise := (gap.y + gap.z) * 0.5 - DESK
	var area := gap.x * (gap.z - gap.y)
	var far := way.length_squared() + rise * rise
	var part := area * ahead / sqrt(far) / (far + area)
	return part if part > 0.0005 and sees(storey, from, middle + inwards * 0.02) else 0.0


## The same for an opening overhead.
func _seen_above(storey: Storey, from: Vector2, middle: Vector2, high: float, area: float) -> float:
	var rise := maxf(high - DESK, 0.3)
	var far := from.distance_squared_to(middle) + rise * rise
	var part := area * rise / sqrt(far) / (far + area)
	return part if part > 0.0005 and sees(storey, from, middle) else 0.0


## Whether nothing but open edges lies between two points of a storey, seen from above.
static func sees(storey: Storey, from: Vector2, to: Vector2) -> bool:
	for axis in 2:
		var a := from[axis] / BuildingGrid.CELL
		var b := to[axis] / BuildingGrid.CELL
		for line in range(ceili(minf(a, b)), floori(maxf(a, b)) + 1):
			if is_equal_approx(a, b):
				break
			var at := from.lerp(to, (line - a) / (b - a))
			var along := at[1 - axis] / BuildingGrid.CELL
			var edge := Vector3i(line, floori(along), 1) if axis == 0 else Vector3i(floori(along), line, 0)
			var gap: Vector3 = storey.gaps.get(edge, Vector3.ZERO)
			if absf(along - floorf(along) - 0.5) * BuildingGrid.CELL > gap.x * 0.5:
				return false
	return true


func index_of(at: Vector2i, fine: Vector2i) -> int:
	var place := (at - corner) * FINE + fine
	return place.y * cells.x * FINE + place.x


## The light at a point of the house, or 1 outside. `point` is in the building's own grid.
func at_point(point: Vector3) -> float:
	for i in range(storeys.size() - 1, -1, -1):
		var storey := storeys[i]
		var high := point.y - storey.level * BuildingGrid.STEP
		var cell := BuildingGrid.cell_at(point)
		if high > -0.1 and storey.tops.has(cell) and high < storey.tops[cell] + BuildingGrid.STEP * storey.rises[cell]:
			var fine := ((Vector2(point.x, point.z) / BuildingGrid.CELL - Vector2(cell)) * FINE).floor()
			return storey.light[index_of(cell, Vector2i(fine))]
	return 1.0


## One picture for each floor: light (half of it), height of the roof (a sixteenth), and whether it
## is inside. Then one for each with the side that the light comes from.
func pictures() -> Array[Image]:
	var made: Array[Image] = []
	for storey in storeys:
		var picture := Image.create(cells.x * FINE, cells.y * FINE, false, Image.FORMAT_RGBA8)
		for at in storey.tops:
			for i in FINE * FINE:
				@warning_ignore("integer_division")
				var fine := Vector2i(i % FINE, i / FINE)
				var top := storey.tops[at]
				if storey.forms[at] >= 0:
					top += RoofForm.height(storey.forms[at], (Vector2(fine) + Vector2(0.5, 0.5)) / FINE * 2.0 - Vector2.ONE) * BuildingGrid.STEP * storey.rises[at]
				var is_room := storey.closed[at] > 0.35
				picture.set_pixelv((at - corner) * FINE + fine, Color(minf(storey.light[index_of(at, fine)] * 0.5, 1.0), minf(top / 16.0, 1.0), float(is_room), 1.0))
		_run_over(picture)
		made.append(picture)
	for storey in storeys:
		var picture := Image.create(cells.x * FINE, cells.y * FINE, false, Image.FORMAT_RGBA8)
		for at in storey.tops:
			for i in FINE * FINE:
				@warning_ignore("integer_division")
				var fine := Vector2i(i % FINE, i / FINE)
				var from := storey.from[index_of(at, fine)] * 0.5 + Vector2(0.5, 0.5)
				picture.set_pixelv((at - corner) * FINE + fine, Color(from.x, from.y, 1.0, 1.0))
		_run_over(picture)
		made.append(picture)
	return made


## The values go on for one spot beyond the walls, because the shader reads between spots.
static func _run_over(picture: Image) -> void:
	var before := picture.duplicate() as Image
	for y in picture.get_height():
		for x in picture.get_width():
			if before.get_pixel(x, y).a > 0.0:
				continue
			var sum := Color(0, 0, 0, 0)
			var count := 0
			for v in range(maxi(y - 1, 0), mini(y + 2, picture.get_height())):
				for u in range(maxi(x - 1, 0), mini(x + 2, picture.get_width())):
					var there := before.get_pixel(u, v)
					if there.a > 0.0:
						sum += there
						count += 1
			if count > 0:
				picture.set_pixel(x, y, Color(sum.r / count, sum.g / count, 0.0, 0.0))
