class_name PlacedPart
extends RefCounted
## One part standing somewhere in a building's grid.

var part: BuildingPart
## x, height step, z and, for walls and doors, the side of the cell.
var at: Vector4i
var turn: int = 0
## Which of its looks a part has: the form of a roof, see RoofForm. For a gable 1 with its top
## in the middle, and 2 more under a steep roof. For shutters and panes the size of their
## window, and for a window in a roof 1 where that is steep.
var shape: int = 0
## The plan a roof was built by, see RoofPlan, or -1.
var style: int = -1
## What was really paid. Costs may change between versions.
var paid: Dictionary[StringName, int] = {}
## 1 is as good as new, 0 worn out. See Wear.
var sound: float = 1.0
## Which way a door stands open: 1, -1, or 0 when it is closed.
var swing: int = 0
## Shut from inside, with a bar behind it.
var is_barred: bool = false
var is_open: bool:
	get:
		return swing != 0
## Height of the ground at both ends, for parts that follow it. For a bridge, how far it lies
## on what is there at both ends.
var ends := Vector2.ZERO
## From the middle of its edge to where a bridge ends, inside the building.
var span := Vector3.ZERO


func _init(p_part: BuildingPart, p_at: Vector4i, p_turn: int = 0, p_shape: int = -1) -> void:
	part = p_part
	at = p_at
	turn = posmod(p_turn, p_part.turns)
	shape = p_shape if p_shape >= 0 else (RoofForm.SLOPE if p_part.layer == BuildingPart.Layer.ROOF else 0)
	paid = p_part.cost.duplicate()


## Boards of a bridge lie on the floors at its ends.
const BRIDGE_LIFT := 0.03
const BRIDGE_WIDTH := 1.36
## Length of the model it is made of.
const BRIDGE_PIECE := 1.2


## Two parts with the same key would be in the same place.
static func key_of(layer: BuildingPart.Layer, where: Vector4i) -> Vector4i:
	return Vector4i(where.x, where.y, where.z, layer * 2 + where.w)


func key() -> Vector4i:
	return key_of(part.layer, at)


func cell() -> Vector3i:
	return Vector3i(at.x, at.y, at.z)


func is_on_edge() -> bool:
	return part.layer in [BuildingPart.Layer.EDGE, BuildingPart.Layer.DOOR, BuildingPart.Layer.PANE]


## Where it stands inside its building.
func transform() -> Transform3D:
	if part.layer == BuildingPart.Layer.BRIDGE:
		return _bridge()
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


## A bridge is one long along its own Z, which leans with it. -Z is its far end.
func _bridge() -> Transform3D:
	var long := maxf(Vector2(span.x, span.z).length(), 0.01)
	var ahead := Vector3(span.x, 0.0, span.z) / long
	var slope := Vector3(ahead.x, span.y / long, ahead.z)
	var basis := Basis(ahead.cross(Vector3.UP), Vector3.UP, -slope * (long + ends.x + ends.y))
	return Transform3D(basis, BuildingGrid.edge_centre(at) + slope * (long + ends.y - ends.x) * 0.5 + Vector3.UP * BRIDGE_LIFT)


## Where its model stands, more than once for a bridge.
func models() -> Array[Transform3D]:
	var place := transform()
	if part.layer == BuildingPart.Layer.HATCH:
		return [place * on_slope(shape + 1)]
	if part.layer != BuildingPart.Layer.BRIDGE:
		return [place]
	var found: Array[Transform3D] = []
	var count := maxi(roundi(place.basis.z.length() / BRIDGE_PIECE), 1)
	for i in count:
		found.append(place * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0 / (count * BRIDGE_PIECE))), Vector3(0.0, 0.0, (i + 0.5) / count - 0.5)))
	return found


## The middle of a roof that rises so many steps, lying in its slope.
static func on_slope(rise: int) -> Transform3D:
	var high := BuildingGrid.STEP * rise
	return Transform3D(Basis(Vector3.RIGHT, atan2(high, BuildingGrid.CELL)), Vector3.UP * high * 0.5)


## Where the far end of a bridge is closed.
func end_place() -> Transform3D:
	var place := transform()
	return Transform3D(Basis(place.basis.x, Vector3.UP, place.basis.x.cross(Vector3.UP)), place * Vector3(0.0, 0.0, -0.5))


## Where posts go down from it.
func legs() -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	if part.leg == null:
		return found
	match part.layer:
		BuildingPart.Layer.FLOOR:
			for corner: Vector3i in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1)]:
				found.append(Transform3D(Basis.IDENTITY, BuildingGrid.corner(cell() + corner)))
		BuildingPart.Layer.BRIDGE:
			# A little before the end, beside the floor that may be there.
			var far := end_place()
			var long := transform().basis.z
			far.origin += long.normalized() * (ends.y + 0.22)
			found.append(far)
		_:
			found.append(transform())
	return found


## Height of the boards of a bridge over a point of the grid, or -INF beside it.
func deck_at(point: Vector3) -> float:
	var place := transform()
	var inside := place.affine_inverse() * point
	if absf(inside.x) > BRIDGE_WIDTH * 0.5 or absf(inside.z) > 0.5:
		return -INF
	return (place * Vector3(inside.x, 0.0, inside.z)).y


func visual() -> VisualSource:
	return part.looks.get(shape, part.visual)


## The form of a roof as it lies in the building.
func form() -> int:
	return RoofForm.turned(shape, turn)


## Whether a roof goes on into another one over a side.
func meets(way: int, other: PlacedPart) -> bool:
	return other != null and other.part.rise == part.rise and RoofForm.meets(form(), way, other.form())


func centre() -> Vector3:
	return transform() * Vector3(0.0, maxf(part.steps_high, float(part.rise) if part.is_slope else 0.0) * BuildingGrid.STEP * 0.5, 0.0)


## The share of its work that it still does. Something worn does all of it, something broken
## hardly any.
func duty() -> float:
	return Wear.duty(sound)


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
	if sound < 1.0:
		data["sound"] = snappedf(sound, 0.0001)
	if part.follows_ground or part.layer == BuildingPart.Layer.BRIDGE:
		data["ends"] = [ends.x, ends.y]
	if part.layer == BuildingPart.Layer.BRIDGE:
		data["span"] = [span.x, span.y, span.z]
	return data
