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
## A gable is a triangle, its boxes are steps: the sheet stays this far under them.
const GABLE_STEP := 0.16
const SEEN_TO := 85.0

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
		if rising.has(placed) or part.follows_ground or part.solids.is_empty():
			continue
		if part.layer == BuildingPart.Layer.FLOOR and not part.over_water:
			var size := part.solids[1]
			sheets.append(placed.transform() * Transform3D(Basis.from_scale(Vector3(size.x - 0.01, SHEET, size.z - 0.01)), BOARDS))
		elif part.layer == BuildingPart.Layer.EDGE:
			_fill_wall(placed, shades, sheets)
	_place(_shade, shades)
	_place(_sheets, sheets)


func _fill_wall(placed: PlacedPart, shades: Array[Transform3D], sheets: Array[Transform3D]) -> void:
	var solids := placed.part.solids
	for i in range(0, solids.size(), 2):
		var size := solids[i + 1]
		# The pane of a window lets light through.
		if size.z < 0.1:
			continue
		var is_wooden := size.z < PLANKS_TO
		var middle := solids[i] + (PLANKS if is_wooden else Vector3.ZERO)
		if is_wooden:
			var high := size.y - (GABLE_STEP if placed.part.is_gable else 0.01)
			if high > 0.02:
				var lower := middle - Vector3.UP * (size.y - high) * 0.5
				sheets.append(placed.transform() * Transform3D(Basis.from_scale(Vector3(size.x - 0.01, high, SHEET)), lower))
		size = Vector3(size.x + OVER * 2.0, size.y + OVER, THICK)
		shades.append(placed.transform() * Transform3D(Basis.from_scale(size), middle))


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
