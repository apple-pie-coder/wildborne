class_name RoofSurvey
extends RefCounted
## Remembers the roofs that fit on one building until it changes, because looking around with
## a piece of roof in mind asks for all of them many times a second.

var _building: Building
var _revision: int = -1
var _part: BuildingPart
var _turns: int = 0
var _plans: Array[RoofPlan] = []
## Cell and height to the plan that covers it.
var _by_cell: Dictionary[Vector3i, RoofPlan] = {}
var _barren: Dictionary[Vector3i, bool] = {}
var _open: Dictionary[RoofPlan, Array] = {}


func begin(building: Building, part: BuildingPart, turns: int) -> void:
	if building == _building and building.revision == _revision and part == _part and turns == _turns:
		return
	_building = building
	_revision = building.revision
	_part = part
	_turns = turns
	_plans.clear()
	_by_cell.clear()
	_barren.clear()
	_open.clear()


## The roof with its low edge at the height of a cell, or null.
func over(cell: Vector3i) -> RoofPlan:
	if _by_cell.has(cell):
		return _by_cell[cell]
	if _barren.has(cell):
		return null
	var plan := RoofPlan.over(_building, _part, cell, _turns, _barren)
	if plan != null:
		_plans.append(plan)
		for spot in plan.cells:
			_by_cell[Vector3i(spot.x, cell.y, spot.y)] = plan
	return plan


func open_pieces(plan: RoofPlan) -> Array[PlacedPart]:
	if not _open.has(plan):
		_open[plan] = plan.open_pieces(_building)
	var found: Array[PlacedPart] = []
	found.assign(_open[plan])
	return found
