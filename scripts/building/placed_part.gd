class_name PlacedPart
extends RefCounted
## One part standing somewhere in a building's grid.

var part: BuildingPart
## x, height step, z and, for walls and doors, the side of the cell.
var at: Vector4i
var turn: int = 0
## Which of its looks a part has: the form of a roof, see RoofForm, or 1 for a gable with its
## top in the middle.
var shape: int = 0
## The plan a roof was built by, see RoofPlan, or -1.
var style: int = -1
## What was really paid. Costs may change between versions.
var paid: Dictionary[StringName, int] = {}
## Which way a door stands open: 1, -1, or 0 when it is closed.
var swing: int = 0
## Shut from inside, with a bar behind it.
var is_barred: bool = false
var is_open: bool:
	get:
		return swing != 0
## Height of the ground at both ends, for parts that follow it.
var ends := Vector2.ZERO


func _init(p_part: BuildingPart, p_at: Vector4i, p_turn: int = 0, p_shape: int = -1) -> void:
	part = p_part
	at = p_at
	turn = posmod(p_turn, p_part.turns)
	shape = p_shape if p_shape >= 0 else (RoofForm.SLOPE if p_part.layer == BuildingPart.Layer.ROOF else 0)
	paid = p_part.cost.duplicate()


## Two parts with the same key would be in the same place.
static func key_of(layer: BuildingPart.Layer, where: Vector4i) -> Vector4i:
	return Vector4i(where.x, where.y, where.z, layer * 2 + where.w)


func key() -> Vector4i:
	return key_of(part.layer, at)


func cell() -> Vector3i:
	return Vector3i(at.x, at.y, at.z)


func is_on_edge() -> bool:
	return part.layer == BuildingPart.Layer.EDGE or part.layer == BuildingPart.Layer.DOOR


## Where it stands inside its building.
func transform() -> Transform3D:
	if not is_on_edge():
		return Transform3D(Basis(Vector3.UP, turn * PI * 0.5), BuildingGrid.cell_centre(cell()))
	var basis := Basis(Vector3.UP, (-PI * 0.5 if at.w == 1 else 0.0) + turn * PI)
	var spot := BuildingGrid.edge_centre(at)
	if part.follows_ground:
		spot.y += (ends.x + ends.y) * 0.5
		var lean := Basis.IDENTITY
		lean.x = Vector3(1.0, (ends.y - ends.x) / BuildingGrid.CELL, 0.0)
		basis = basis * lean
	return Transform3D(basis, spot)


func visual() -> VisualSource:
	return part.looks.get(shape, part.visual)


## The form of a roof as it lies in the building.
func form() -> int:
	return RoofForm.turned(shape, turn)


func centre() -> Vector3:
	return transform() * Vector3(0.0, maxf(part.steps_high, 1.0 if part.is_slope else 0.0) * BuildingGrid.STEP * 0.5, 0.0)


func to_data() -> Dictionary:
	var cost := {}
	for id in paid:
		cost[String(id)] = paid[id]
	var data := {"part": String(part.id), "at": [at.x, at.y, at.z, at.w], "turn": turn, "paid": cost}
	if is_open:
		data["open"] = swing
	elif is_barred:
		data["barred"] = true
	if part.looks.has(shape):
		data["shape"] = shape
	if style >= 0:
		data["style"] = style
	if part.follows_ground:
		data["ends"] = [ends.x, ends.y]
	return data
