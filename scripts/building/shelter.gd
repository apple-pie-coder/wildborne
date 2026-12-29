class_name Shelter
extends RefCounted
## How well a room keeps out wind and cold. Follows floors from where someone stands to
## the walls around them, and looks for a roof above.

const LARGEST_ROOM := 80
## How high above the floor a roof still counts.
const HIGHEST_ROOF := 8
## An open gable lets in less than an open wall.
const GABLE_WEIGHT := 0.4

## Share of the room with a roof over it, and share of its walls that are closed.
var cover: float = 0.0
var closed: float = 0.0
var cells: Dictionary[Vector3i, bool] = {}


## A cave has rock on all sides. What hunts outside does not follow into it.
static func cave() -> Shelter:
	var room := Shelter.new()
	room.cover = 1.0
	room.closed = 1.0
	return room


## 0 in the open, 1 in a sound room. One missing wall costs more than its share.
func value() -> float:
	return cover * closed * closed


func holds(cell: Vector3i) -> bool:
	return cells.has(cell)


static func cell_of(building: Building, point: Vector3) -> Vector3i:
	var height := building.surface_below(point)
	if height == -INF or point.y - height > BuildingGrid.STEP * 1.5:
		return Vector3i.MAX
	var where := BuildingGrid.cell_at(point)
	return Vector3i(where.x, roundi(height / BuildingGrid.STEP), where.y)


## `point` is in the building's own grid.
static func measure(building: Building, point: Vector3) -> Shelter:
	var room := Shelter.new()
	var start := cell_of(building, point)
	if start == Vector3i.MAX:
		return room
	var open: Array[Vector3i] = [start]
	room.cells[start] = true
	var roofed := 0
	var around := 0.0
	var kept := 0.0
	while not open.is_empty():
		var cell: Vector3i = open.pop_back()
		var roof_height := _roof_above(building, cell)
		roofed += int(roof_height >= 0)
		for way in 4:
			var beyond := BuildingGrid.ahead(cell, way)
			var edge := BuildingGrid.edge(cell, way)
			var wall := _closing(building, edge)
			if wall < 0.05 and building.floor_at(beyond) != null and room.cells.size() < LARGEST_ROOM:
				if not room.cells.has(beyond):
					room.cells[beyond] = true
					open.append(beyond)
				continue
			if room.cells.has(beyond) and wall < 0.05:
				continue
			around += 1.0
			kept += wall
			var gap := _open_gable(building, cell, way, roof_height) if roof_height > 0 else Vector2.ZERO
			around += gap.x * GABLE_WEIGHT
			kept += gap.y * GABLE_WEIGHT
	room.cover = float(roofed) / room.cells.size()
	room.closed = kept / around if around > 0.0 else 0.0
	return room


## What lies between the top of the walls and the side of a roof: how much there is to close,
## and how much of that is closed.
static func _open_gable(building: Building, cell: Vector3i, way: int, roof_height: int) -> Vector2:
	var roof := building.roof_at(cell + Vector3i.UP * roof_height)
	if roof == null:
		return Vector2.ZERO
	var edge := BuildingGrid.edge(cell, way)
	var look := RoofForm.edge(roof.form(), way)
	var beside := building.roof_at(BuildingGrid.ahead(roof.cell(), way))
	if beside != null and RoofForm.meets(roof.form(), way, beside.form()):
		return Vector2.ZERO
	var gap := Vector2.ZERO
	# Low walls under the gable of a wide house.
	for up in range(2, roof_height + (1 if look == RoofForm.Edge.HIGH else 0)):
		var wall := building.find(BuildingPart.Layer.EDGE, edge + Vector4i(0, up, 0, 0))
		var below := building.find(BuildingPart.Layer.EDGE, edge + Vector4i(0, up - 1, 0, 0))
		if wall == null and below != null and below.part.steps_high == 2:
			wall = below
		gap += Vector2(1.0, wall.part.closes if wall != null else 0.0)
	if look not in [RoofForm.Edge.LOW, RoofForm.Edge.HIGH]:
		var gable := building.find(BuildingPart.Layer.EDGE, edge + Vector4i(0, roof_height, 0, 0))
		gap += Vector2(1.0, gable.part.closes if gable != null else 0.0)
	return gap


## Steps up to what covers a cell, or -1 under the open sky.
static func _roof_above(building: Building, cell: Vector3i) -> int:
	for up in range(1, HIGHEST_ROOF):
		var above := cell + Vector3i(0, up, 0)
		var roof := building.roof_at(above)
		var ceiling := building.floor_at(above)
		if (roof != null and roof.part.covers) or (ceiling != null and ceiling.part.covers):
			return up
	return -1


## What an edge keeps out from floor to ceiling: one tall wall, or low ones on each other.
static func _closing(building: Building, at: Vector4i) -> float:
	var wall := building.find(BuildingPart.Layer.EDGE, at)
	if wall == null:
		return 0.0
	if wall.part.steps_high == 1:
		var upper := building.find(BuildingPart.Layer.EDGE, at + Vector4i(0, 1, 0, 0))
		return wall.part.closes * (0.35 if upper == null else 1.0)
	if wall.part.has_window:
		var shutters := building.find(BuildingPart.Layer.DOOR, at)
		return 1.0 if shutters != null and not shutters.is_open else wall.part.closes
	if wall.part.has_opening:
		var door := building.find(BuildingPart.Layer.DOOR, at)
		return wall.part.closes * (0.35 if door == null or door.is_open else 1.0)
	return wall.part.closes
