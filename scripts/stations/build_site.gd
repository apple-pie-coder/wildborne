class_name BuildSite
extends Standing
## The place where something big is being built. It grows piece by piece while somebody works
## on it, with the material lying beside it, and waits when nobody does. When all the work
## is done, StationField.complete puts the finished thing in its place.

const RAISING := preload("res://shaders/raising.gdshader")
const STILL_TO_BUILD := preload("res://shaders/still_to_build.gdshader")
## The edges of what is missing are only for whoever is near.
const PLAN_SEEN_TO := 14.0
## Seconds in which a piece comes to its place.
const PIECE_SECONDS := 0.5
## What goes in sounds like this, and like wood when it is not here.
const SOUNDS: Dictionary[StringName, StringName] = {
	&"stone": &"build_stone", &"cut_stone": &"build_stone", &"clay": &"clay", &"sand": &"dig", &"charcoal": &"gather",
	&"cord": &"cloth", &"hide": &"cloth", &"reed": &"gather", &"plant_fibre": &"gather", &"resin": &"clay",
}
## Most things of one kind that lie beside it, however many there are.
const MOST_LYING := 5
const BETWEEN_KINDS := 0.36

var recipe: RecipeDefinition
## What was really paid. Empty when it cost nothing, and then it gives nothing back.
var paid: Dictionary[StringName, int] = {}
## Lived minutes of work already done.
var progress: float = 0.0
## Where the material lies, in the world.
var heap_at := Vector3.ZERO

var _source: Mesh
var _growing: MeshInstance3D
## The edges of what is still missing.
var _plan: MeshInstance3D
var _shown: float = 0.0
var _wanted: float = 0.0
var _pace: float = 1.0
## Everything lying beside it, those that are used first at the front.
var _lying: Array[MeshInstance3D] = []


func setup(p_recipe: RecipeDefinition, p_definition: StationDefinition, p_paid: Dictionary[StringName, int], p_progress: float = 0.0) -> void:
	recipe = p_recipe
	definition = p_definition
	paid = p_paid
	progress = clampf(p_progress, 0.0, recipe.minutes)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_make_solid()
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	_source = definition.visual.get_matt_mesh()
	_growing = _model(Assembling.skins_of(_source, RAISING), SEEN_TO)
	var edges := ShaderMaterial.new()
	edges.shader = STILL_TO_BUILD
	_plan = _model([edges], PLAN_SEEN_TO)
	_plan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shown = Assembling.standing(_source, share())
	_wanted = _shown
	_show_share()


func _model(skins: Array[Material], seen_to: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = Assembling.of(_source)
	for i in node.mesh.get_surface_count():
		node.set_surface_override_material(i, skins[mini(i, skins.size() - 1)])
	node.transform = definition.visual.local_transform()
	node.visibility_range_end = seen_to
	node.extra_cull_margin = 1.0
	add_child(node)
	return node


func _show_share() -> void:
	for node: MeshInstance3D in [_growing, _plan]:
		node.set_instance_shader_parameter(&"share", _shown)


## Lays the material down beside it. `ground` tells the height under a point.
func lay_out(at: Vector3, ground: Callable) -> void:
	if _growing == null:
		return
	var away := (at - global_position) * Vector3(1, 0, 1)
	var out := away.normalized() if away.length() > 0.05 else global_basis.x
	var along := out.cross(Vector3.UP)
	var kinds := paid.keys()
	for k in kinds.size():
		var item := Session.catalogue.find(kinds[k])
		if item == null or item.visual == null:
			continue
		var many := mini(paid[kinds[k]], MOST_LYING)
		for i in many:
			var thing := MeshInstance3D.new()
			thing.mesh = item.visual.get_matt_mesh()
			thing.visibility_range_end = 45.0
			add_child(thing)
			var stray := Vector2.from_angle(hash([k, i]) * 0.001) * 0.05
			var spot := at + along * ((k - (kinds.size() - 1) * 0.5) * BETWEEN_KINDS + stray.x) + out * ((i % 3) * 0.16 + stray.y)
			spot.y = float(ground.call(spot)) + 0.07 * floorf(i / 3.0)
			var turn := Basis(Vector3.UP, atan2(out.x, out.z) + (hash([i, k]) % 100) * 0.006 - 0.3)
			thing.global_transform = Transform3D(turn, spot) * _laid_down(thing.mesh, item.visual.local_transform().basis)
			_lying.append(thing)
	_show_lying()


## Flat on the ground with its long side to the front, whichever way the model stands.
static func _laid_down(mesh: Mesh, pose: Basis) -> Transform3D:
	for turn: Basis in [Basis(Vector3.RIGHT, PI * 0.5), Basis(Vector3.UP, PI * 0.5)]:
		var size := (Transform3D(pose, Vector3.ZERO) * mesh.get_aabb()).size
		if size[size.max_axis_index()] > size.z * 1.2 and (size.max_axis_index() == Vector3.AXIS_Y) == (turn.x == Vector3.RIGHT):
			pose = turn * pose
	var box := Transform3D(pose, Vector3.ZERO) * mesh.get_aabb()
	return Transform3D(pose, Vector3(-box.get_center().x, -box.position.y, -box.get_center().z))


func share() -> float:
	return clampf(progress / recipe.minutes, 0.0, 1.0)


func minutes_left() -> float:
	return maxf(recipe.minutes - progress, 0.0)


## Goes on with the work. Returns whether it is finished.
func add_work(minutes: float) -> bool:
	progress = recipe.minutes if CraftingQueue.is_instant else minf(progress + maxf(minutes, 0.0), recipe.minutes)
	return progress >= recipe.minutes - 0.0001


## Where a hand takes hold of the piece that goes in next, for somebody who stands somewhere.
func next_piece(from: Vector3) -> Vector3:
	var source := _source if _source != null else definition.visual.get_matt_mesh()
	var place := global_transform * definition.visual.local_transform()
	var box := Assembling.piece_at(source, share())
	var near := place.affine_inverse() * from
	# Not its far end, and not quite its surface, or fingers would go through.
	return place * near.clamp(box.position, box.end).lerp(box.get_center(), 0.25)


## Sets the next pieces, as many as belong to the work that was done. They come out of the hands
## that are at a place in the world.
func show_progress(hands: Vector3 = Vector3.INF) -> void:
	if _growing == null:
		return
	if hands.is_finite():
		_growing.set_instance_shader_parameter(&"hands", _growing.global_transform.affine_inverse() * hands)
	_wanted = Assembling.standing(_source, share())
	_pace = maxf(_wanted - _shown, 0.0001) / PIECE_SECONDS
	set_process(true)
	_show_lying()


func _process(delta: float) -> void:
	_shown = move_toward(_shown, _wanted, delta * _pace)
	_show_share()
	if _shown == _wanted:
		set_process(false)


func _show_lying() -> void:
	var gone := floori(share() * _lying.size())
	for i in _lying.size():
		_lying[i].visible = i >= gone


## Its name, and how much is still to be done.
func title() -> String:
	return "%s  ·  %d %%" % [definition.display_name, floori(share() * 100.0)]


func to_data() -> Dictionary:
	var cost := {}
	for id in paid:
		cost[String(id)] = paid[id]
	return {"kind": String(definition.id), "site": {"recipe": String(recipe.id), "progress": progress, "paid": cost, "heap": [heap_at.x, heap_at.y, heap_at.z]}}
