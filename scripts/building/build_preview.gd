class_name BuildPreview
extends Node3D
## Shows the planned part, pale where it fits and red where not, and marks in red what
## would come down.

const DOOMED := Color(0.62, 0.10, 0.06, 0.34)
const FITS := Color(0.62, 0.74, 0.52, 0.36)
## What still belongs to the same roof.
const REST := Color(0.62, 0.74, 0.52, 0.12)
const BLOCKED := Color(0.62, 0.12, 0.07, 0.36)

@export var player: Player

## The part itself, in as many pieces as it has, with its posts.
var _parts: Array[MeshInstance3D] = []
var _look := StandardMaterial3D.new()
var _marks: Array[MeshInstance3D] = []
var _mark_look := StandardMaterial3D.new()
var _rest: Array[MeshInstance3D] = []
var _rest_look := StandardMaterial3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for look: StandardMaterial3D in [_look, _mark_look, _rest_look]:
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	# A little larger than the part, so that one lies over the other.
	_look.grow = true
	_look.grow_amount = 0.004
	_mark_look.grow = true
	_mark_look.grow_amount = 0.012
	_mark_look.albedo_color = DOOMED
	_rest_look.albedo_color = REST
	player.builder.view_changed.connect(_refresh)
	player.actions.target_changed.connect(func(_target: ActionTarget) -> void: _refresh())


func _refresh() -> void:
	var builder := player.builder
	# Whoever looks at a worn part wants to mend it. What does not fit there is only in the way.
	var is_mending := player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.MEND
	var is_planning := builder.plan != null and builder.doomed.is_empty() and not (is_mending and not (builder.plan.problem.is_empty() and builder.missing().is_empty()))
	var planned: Array[Array] = []
	if is_planning:
		var placed := builder.plan.placed
		planned = _models_of(placed, builder.plan.building.frame if builder.plan.building != null else builder.plan.frame, true)
		var fits := builder.plan.problem.is_empty() and builder.missing().is_empty()
		_look.albedo_color = FITS if fits else BLOCKED
		# Over a part that would be exchanged a hint is enough.
		if builder.plan.building != null and builder.plan.building.find(placed.part.layer, placed.at) != null:
			_look.albedo_color.a *= 0.55
	_mark(_parts, _look, planned)
	var falling := _in_place(builder.doomed, builder.doomed_building)
	var removal := builder.removal
	if builder.is_removing and falling.is_empty() and removal != null and removal.is_there(builder.buildings):
		if removal.site != null:
			var plan := removal.site.definition.visual
			falling = [[plan.get_mesh(), removal.site.global_transform * plan.local_transform()]]
		elif removal.station != null:
			var model := removal.station.state.definition.visual
			falling = [[model.get_mesh(), removal.station.global_transform * model.local_transform()]]
		else:
			falling = _in_place(removal.falling, removal.building)
	_mark(_marks, _mark_look, falling)
	var others: Array[Array] = []
	if is_planning:
		others = _in_place(builder.plan.others, builder.plan.building)
	_mark(_rest, _rest_look, others)


## The models of parts with where each stands.
func _in_place(parts: Array[PlacedPart], building: Building) -> Array[Array]:
	var found: Array[Array] = []
	for placed in parts:
		found.append_array(_models_of(placed, building.frame, false))
	return found


func _models_of(placed: PlacedPart, frame: Transform3D, with_posts: bool) -> Array[Array]:
	var found: Array[Array] = []
	for place in placed.models():
		found.append([placed.visual().get_mesh(), frame * place * _hung(placed) * placed.visual().local_transform()])
	if placed.part.end != null:
		found.append([placed.part.end.get_mesh(), frame * placed.end_place() * placed.part.end.local_transform()])
	# Stairs inside a house stand on its floor.
	if with_posts and placed.part.leg != null and placed.part.layer != BuildingPart.Layer.STAIRS:
		for at in placed.legs():
			found.append([placed.part.leg.get_mesh(), frame * at * placed.part.leg.local_transform()])
	return found


func _mark(marks: Array[MeshInstance3D], look: StandardMaterial3D, models: Array[Array]) -> void:
	while marks.size() < models.size():
		var mark := MeshInstance3D.new()
		mark.material_override = look
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mark)
		marks.append(mark)
	for i in marks.size():
		marks[i].visible = i < models.size()
		if marks[i].visible:
			marks[i].mesh = models[i][0]
			marks[i].global_transform = models[i][1]


## Door models begin at their hinge.
func _hung(placed: PlacedPart) -> Transform3D:
	if placed.part.is_shutter:
		return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, ShutterLeaves.BEFORE_WALL + _wall_depth(placed)))
	return Transform3D(Basis.IDENTITY, BuildingView.HINGE if placed.part.layer == BuildingPart.Layer.DOOR else Vector3.ZERO)


## Shutters hang before the wall that has the window, which may be of boards or of stone.
func _wall_depth(placed: PlacedPart) -> float:
	var building := player.builder.plan.building if player.builder.plan != null else null
	if building == null and player.builder.removal != null:
		building = player.builder.removal.building
	return ShutterLeaves.depth_of(building, placed.at) if building != null else 0.0
