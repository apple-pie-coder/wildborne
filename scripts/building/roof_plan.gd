class_name RoofPlan
extends RefCounted
## One roof for a whole house, whatever its outline: which piece belongs over which cell.
## It is worked out from the walls each time, so that every piece fits the next one, in
## whatever order they are put up.

enum Style { GABLE, HIP, LEAN }

## No house is wider, and none has more rooms under one roof.
const LARGEST := 160
const HIGHEST := 8
## How far below the top of the walls a floor may lie.
const STOREY := 4

## Cells under the roof, as x and z.
var cells: Dictionary[Vector2i, bool] = {}
## Height of the walls it rests on, in steps.
var base: int = 0
var part: BuildingPart
## All ways to cover it, the most usual one first: style and direction.
var styles: Array[Vector2i] = []
## The one that is used.
var style := Vector2i.ZERO

## Its outline is a plain rectangle.
var _is_plain: bool = true
## Cells and what goes on beyond gables.
var _covered: Dictionary[Vector2i, bool] = {}
## Pieces that were worked out already.
var _pieces: Dictionary[Vector2i, PlacedPart] = {}


## The roof over a cell with its low edge at a height, or null where no walls carry one. All
## cells that share that fate are noted in `barren`, so that nobody has to ask for each.
static func over(building: Building, p_part: BuildingPart, cell: Vector3i, turns: int, barren: Dictionary[Vector3i, bool] = {}) -> RoofPlan:
	var plan := RoofPlan.new()
	plan.part = p_part
	plan.base = cell.y
	if not plan._find_cells(building, Vector2i(cell.x, cell.z)):
		barren[cell] = true
		for other in plan.cells:
			barren[Vector3i(other.x, cell.y, other.y)] = true
		return null
	plan._find_styles()
	plan.style = plan.styles[posmod(plan._style_so_far(building) + turns, plan.styles.size())]
	plan._cover()
	plan._pieces.clear()
	return plan


## What belongs over a cell.
func piece(cell: Vector2i) -> PlacedPart:
	if not _pieces.has(cell):
		_pieces[cell] = _work_out(cell)
	return _pieces[cell]


func _work_out(cell: Vector2i) -> PlacedPart:
	var rise := 0
	var form := RoofForm.SLOPE
	var turn := style.y
	if style.x == Style.LEAN:
		var down := BuildingGrid.DIRECTIONS[(turn + 2) % 4]
		while cells.has(cell + down * (rise + 1)):
			rise += 1
	else:
		var here := _depth(cell)
		rise = here - 1
		var made := 0
		var lower: Array[bool] = []
		for i in 4:
			lower.append(_depth(cell + BuildingGrid.DIRECTIONS[i]) < here)
			if lower[i]:
				made |= 1 << i
		for i in 4:
			if not lower[i] and not lower[(i + 1) % 4] and _depth(cell + BuildingGrid.DIRECTIONS[i] + BuildingGrid.DIRECTIONS[(i + 1) % 4]) < here:
				made |= 16 << i
		var usual := RoofForm.usual(made)
		form = usual.x
		turn = usual.y
	var placed := PlacedPart.new(part, Vector4i(cell.x, base + rise * part.rise, cell.y, 0), turn, form)
	placed.style = style.x * 4 + style.y
	return placed


## Everything that is still missing, or is another piece than it should be.
func open_pieces(building: Building) -> Array[PlacedPart]:
	var found: Array[PlacedPart] = []
	for cell in cells:
		var wanted := piece(cell)
		if not stands(building, wanted):
			found.append(wanted)
	return found


static func stands(building: Building, wanted: PlacedPart) -> bool:
	var there := building.roof_at(wanted.cell())
	return there != null and there.part == wanted.part and there.shape == wanted.shape and there.turn == wanted.turn


func title() -> String:
	match style.x:
		Style.GABLE:
			return "with gables"
		Style.HIP:
			return "sloping to all sides"
	return "sloping to one side"


## Cells from the rim, the outermost being 1. Beyond the roof it is 0.
func _depth(cell: Vector2i) -> int:
	if not _covered.has(cell):
		return 0
	for ring in range(1, HIGHEST + 1):
		for i in range(-ring, ring + 1):
			for spot: Vector2i in [Vector2i(i, -ring), Vector2i(i, ring), Vector2i(-ring, i), Vector2i(ring, i)]:
				if not _covered.has(cell + spot):
					return ring
	return HIGHEST


## Follows the floor to the walls. Rooms on the other side of a wall come along when they
## are closed, a terrace in front of the house does not.
func _find_cells(building: Building, start: Vector2i) -> bool:
	if not _has_floor(building, start) or _is_built_over(building, start):
		return false
	var room := _room(building, start)
	cells = room["cells"]
	if not room["is_carried"]:
		return false
	var tried: Dictionary[Vector2i, bool] = cells.duplicate()
	var beyond: Array[Vector2i] = room["beyond"]
	while not beyond.is_empty() and cells.size() < LARGEST:
		var next: Vector2i = beyond.pop_back()
		if tried.has(next) or not _has_floor(building, next) or _is_built_over(building, next):
			continue
		var other := _room(building, next)
		tried.merge(other["cells"])
		if other["is_closed"]:
			cells.merge(other["cells"])
			beyond.append_array(other["beyond"])
	return true


## The cells around one that no wall of this height divides, whether walls go all around
## them, and what lies behind those.
func _room(building: Building, start: Vector2i) -> Dictionary:
	var found: Dictionary[Vector2i, bool] = {start: true}
	var beyond: Array[Vector2i] = []
	var is_closed := true
	var is_carried := false
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for way in 4:
			var next := cell + BuildingGrid.DIRECTIONS[way]
			if building.wall_top_at(BuildingGrid.edge(Vector3i(cell.x, base, cell.y), way)):
				is_carried = true
				beyond.append(next)
			elif _has_floor(building, next) and not _is_built_over(building, next) and found.size() < LARGEST:
				if not found.has(next):
					found[next] = true
					open.append(next)
			else:
				is_closed = false
	return {"cells": found, "beyond": beyond, "is_closed": is_closed, "is_carried": is_carried}


func _has_floor(building: Building, cell: Vector2i) -> bool:
	for down in range(0, STOREY + 1):
		if building.floor_at(Vector3i(cell.x, base - down, cell.y)) != null:
			return true
	return false


## Another storey stands here, so the roof goes on top of that one.
func _is_built_over(building: Building, cell: Vector2i) -> bool:
	if building.floor_at(Vector3i(cell.x, base, cell.y)) == null:
		return false
	for way in 4:
		var wall := building.find(BuildingPart.Layer.EDGE, BuildingGrid.edge(Vector3i(cell.x, base, cell.y), way))
		if wall != null and wall.part.steps_high > 1:
			return true
	return false


func _find_styles() -> void:
	var low := Vector2i(LARGEST, LARGEST) * 2
	var high := -low
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	var size := high - low + Vector2i.ONE
	_is_plain = size.x * size.y == cells.size()
	# The second number says which way the ridge runs: 0 along X, 1 along Z.
	var along := 0 if size.x >= size.y else 1
	styles.append(Vector2i(Style.GABLE, along))
	styles.append(Vector2i(Style.HIP, 0))
	if _is_plain:
		styles.append(Vector2i(Style.GABLE, 1 - along))
	for turn in 4:
		styles.append(Vector2i(Style.LEAN, turn))


## The style that most of what already lies there belongs to.
func _style_so_far(building: Building) -> int:
	var votes: Dictionary[int, int] = {}
	var unknown: Array[PlacedPart] = []
	for cell in cells:
		for up in HIGHEST * 2:
			var there := building.roof_at(Vector3i(cell.x, base + up, cell.y))
			if there == null:
				continue
			var known := styles.find(Vector2i(there.style >> 2, there.style & 3)) if there.style >= 0 else -1
			if known >= 0:
				votes[known] = votes.get(known, 0) + 1
			else:
				unknown.append(there)
	# Roofs from before there were styles: whatever they fit best.
	if votes.is_empty() and not unknown.is_empty():
		for i in styles.size():
			style = styles[i]
			_cover()
			_pieces.clear()
			for there in unknown:
				var wanted := piece(Vector2i(there.at.x, there.at.z))
				votes[i] = votes.get(i, 0) + int((wanted.at == there.at or part.rise != there.part.rise) and wanted.turn == there.turn and wanted.shape == there.shape)
	var best := 0
	for i in styles.size():
		if votes.get(i, 0) > votes.get(best, 0):
			best = i
	return best


func _cover() -> void:
	_covered = cells.duplicate()
	if style.x != Style.GABLE:
		return
	# Behind a gable the roof is thought to go on, so that it does not slope down to it.
	for run in _gables():
		for cell: Vector2i in run["cells"]:
			for i in range(1, HIGHEST + 1):
				_covered[cell + BuildingGrid.DIRECTIONS[run["way"]] * i] = true


## The ends of the house that get a gable: outer walls between two outer corners, no longer
## than the walls beside them. Of a square, two that face each other.
func _gables() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for way in 4:
		var out := BuildingGrid.DIRECTIONS[way]
		var on := BuildingGrid.DIRECTIONS[(way + 1) % 4]
		for cell in cells:
			# The first cell of every straight piece of the rim.
			if cells.has(cell + out) or (cells.has(cell - on) and not cells.has(cell - on + out)):
				continue
			var run: Array[Vector2i] = [cell]
			while cells.has(run[-1] + on) and not cells.has(run[-1] + on + out):
				run.append(run[-1] + on)
			if cells.has(cell - on) or cells.has(run[-1] + on):
				continue
			var sides := mini(_length(cell, -on, -out), _length(run[-1], on, -out))
			var runs_along := 0 if way % 2 == 1 else 1
			var is_wanted := runs_along == style.y
			if is_wanted if _is_plain else (run.size() < sides or (run.size() == sides and is_wanted)):
				found.append({"way": way, "cells": run})
	return found


## Cells of a straight piece of the rim that faces `out`, from a corner on.
func _length(from: Vector2i, out: Vector2i, on: Vector2i) -> int:
	var many := 1
	while cells.has(from + on * many) and not cells.has(from + on * many + out):
		many += 1
	return many
