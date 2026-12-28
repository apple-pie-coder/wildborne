class_name BuildPreview
extends Node3D
## Shows the planned part, pale where it fits and red where not, and marks in red what
## would come down.

const DOOMED := Color(0.62, 0.10, 0.06, 0.34)
const FITS := Color(0.62, 0.74, 0.52, 0.36)
const BLOCKED := Color(0.62, 0.12, 0.07, 0.36)

@export var player: Player

var _part := MeshInstance3D.new()
var _look := StandardMaterial3D.new()
var _shown: BuildingPart
var _marks: Array[MeshInstance3D] = []
var _mark_look := StandardMaterial3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for look: StandardMaterial3D in [_look, _mark_look]:
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	# A little larger than the part, so that one lies over the other.
	_look.grow = true
	_look.grow_amount = 0.004
	_mark_look.grow = true
	_mark_look.grow_amount = 0.012
	_mark_look.albedo_color = DOOMED
	_part.material_override = _look
	_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_part)
	player.builder.view_changed.connect(_refresh)
	_part.visible = false


func _refresh() -> void:
	var builder := player.builder
	_part.visible = builder.plan != null and builder.doomed.is_empty()
	if _part.visible:
		var placed := builder.plan.placed
		if placed.part != _shown:
			_shown = placed.part
			_part.mesh = _shown.visual.get_mesh()
		_part.global_transform = builder.plan.place() * _hung(placed) * _shown.visual.local_transform()
		var fits := builder.plan.problem.is_empty() and builder.missing().is_empty()
		_look.albedo_color = FITS if fits else BLOCKED
		# Over a part that would be exchanged a hint is enough.
		if builder.plan.building != null and builder.plan.building.find(placed.part.layer, placed.at) != null:
			_look.albedo_color.a *= 0.55
	_mark(builder.doomed, builder.doomed_building)


func _mark(parts: Array[PlacedPart], building: Building) -> void:
	while _marks.size() < parts.size():
		var mark := MeshInstance3D.new()
		mark.material_override = _mark_look
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mark)
		_marks.append(mark)
	for i in _marks.size():
		_marks[i].visible = i < parts.size()
		if _marks[i].visible:
			_marks[i].mesh = parts[i].part.visual.get_mesh()
			_marks[i].global_transform = building.frame * parts[i].transform() * _hung(parts[i]) * parts[i].part.visual.local_transform()


## Door models begin at their hinge.
func _hung(placed: PlacedPart) -> Transform3D:
	return Transform3D(Basis.IDENTITY, BuildingView.HINGE if placed.part.layer == BuildingPart.Layer.DOOR else Vector3.ZERO)
