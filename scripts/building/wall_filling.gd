class_name WallFilling
extends Node3D
## Closes walls and floors against the light. Their models are single planks that only touch, so
## the sun would shine through every joint, and grass would show between the boards.

## How far the shade in a wall reaches over its edges, and how thick it is.
const OVER := 0.07
const THICK := 0.05
## The middle of the planks of a wall and of a floor, and the thin dark sheet in it that is seen
## in their slits. Walls that are thicker than this are of stone and need none.
const PLANKS := Vector3(0.0, 0.0, 0.031)
const BOARDS := Vector3(0.0, -0.012, 0.0)
const PLANKS_TO := 0.2
const SHEET := 0.008
## A gable is cut into so many upright strips, slanted along its slope at the top.
const STRIPS := 6
const SEEN_TO := 85.0
## A wall more worn than this has holes.
const TORN := 0.55

static var _dark_wood: StandardMaterial3D

## Boxes in the walls that only throw shadows.
var _shade := MultiMeshInstance3D.new()
var _sheets := MultiMeshInstance3D.new()


func _init() -> void:
	for one: MultiMeshInstance3D in [_shade, _sheets]:
		one.multimesh = MultiMesh.new()
		one.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		one.multimesh.mesh = BoxMesh.new()
		one.visibility_range_end = SEEN_TO
		add_child(one)
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_sheets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheets.material_override = dark_wood()


## Fills everything that stands, but nothing that is still being put up.
func fill(building: Building, rising: Dictionary[PlacedPart, Array]) -> void:
	var shades: Array[Transform3D] = []
	var sheets: Array[Transform3D] = []
	for placed in building.parts():
		var part := placed.part
		if rising.has(placed) or part.follows_ground or part.solids.is_empty() or part.stands_open or (part.layer == BuildingPart.Layer.EDGE and not part.carries and not part.is_gable):
			continue
		if part.layer == BuildingPart.Layer.FLOOR and not part.over_water:
			var size := part.solids[1]
			sheets.append(placed.transform() * Transform3D(Basis.from_scale(Vector3(size.x - 0.01, SHEET, size.z - 0.01)), BOARDS))
		elif part.is_gable:
			_fill_gable(placed, shades, sheets)
		elif part.layer == BuildingPart.Layer.EDGE:
			_fill_wall(placed, shades, sheets)
	_place(_shade, shades)
	_place(_sheets, sheets)


func _fill_wall(placed: PlacedPart, shades: Array[Transform3D], sheets: Array[Transform3D]) -> void:
	var solids := placed.part.solids
	# Where boards are missing one looks through.
	var is_torn := placed.sound < TORN
	for i in range(0, solids.size(), 2):
		var size := solids[i + 1]
		# The pane of a window lets light through.
		if size.z < 0.1:
			continue
		var is_wooden := size.z < PLANKS_TO
		var middle := solids[i] + (PLANKS if is_wooden else Vector3.ZERO)
		if is_wooden:
			if not is_torn:
				sheets.append(placed.transform() * Transform3D(Basis.from_scale(Vector3(size.x - 0.01, size.y - 0.01, SHEET)), middle))
		if is_torn and Wear.state_of(placed.sound) == Wear.State.BROKEN:
			continue
		# Over the ends and downwards, but not upwards, where a thin roof may lie.
		size = Vector3(size.x + OVER * 2.0, size.y + OVER * 0.5, THICK)
		shades.append(placed.transform() * Transform3D(Basis.from_scale(size), middle + Vector3.DOWN * OVER * 0.25))


## Nothing of it may reach above the slope: shingles are thin, and what stands out over them would
## throw shadows from nowhere.
func _fill_gable(placed: PlacedPart, shades: Array[Transform3D], sheets: Array[Transform3D]) -> void:
	var is_wooden := placed.part.solids[1].z < PLANKS_TO
	var is_torn := placed.sound < TORN
	var middle := PLANKS if is_wooden else Vector3.ZERO
	for i in STRIPS:
		if is_wooden and not is_torn:
			sheets.append(placed.transform() * gable_strip(placed.shape, i, SHEET, false).translated(middle))
		if not is_torn or Wear.state_of(placed.sound) != Wear.State.BROKEN:
			shades.append(placed.transform() * gable_strip(placed.shape, i, THICK).translated(middle))


## A box whose upper side lies in the slope of a gable. Its lower side slants as well: it reaches
## down into the wall below or, where that could be seen, ends at the foot of the gable. Two halves
## of a gable have their planks on different sides, so the strips reach a little over each other.
static func gable_strip(shape: int, number: int, thick: float, is_deep: bool = true) -> Transform3D:
	var top := PartShapes.gable_top(shape)
	var wide := BuildingGrid.CELL / STRIPS
	var x := (number + 0.5) * wide - BuildingGrid.CELL * 0.5
	var climb := top.y / (BuildingGrid.CELL * (0.5 if top.x == 0.0 else 1.0)) * signf(top.x - x)
	var high := top.y - absf(top.x - x) * absf(climb)
	wide += OVER
	var into := absf(climb) * wide * (0.5 if is_deep else -0.5)
	var basis := Basis(Vector3(wide, climb * wide, 0.0), Vector3(0.0, maxf(high + into, 0.01), 0.0), Vector3(0.0, 0.0, thick))
	return Transform3D(basis, Vector3(x, (high - into) * 0.5, 0.0))


func _place(boxes: MultiMeshInstance3D, places: Array[Transform3D]) -> void:
	boxes.multimesh.instance_count = places.size()
	for i in places.size():
		boxes.multimesh.set_instance_transform(i, places[i])


## What hardly any light gets to.
static func dark_wood() -> StandardMaterial3D:
	if _dark_wood == null:
		_dark_wood = StandardMaterial3D.new()
		_dark_wood.albedo_color = Color(0.05, 0.036, 0.026)
		_dark_wood.roughness = 1.0
		_dark_wood.metallic_specular = 0.1
	return _dark_wood
