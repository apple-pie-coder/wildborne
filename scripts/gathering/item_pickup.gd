class_name ItemPickup
extends Node3D
## Items lying on the ground.

const SHOWN_AT_MOST := 3

var stack: ItemStack
## Stuck in the ground or in a tree at this angle, instead of lying flat.
var is_stuck: bool = false


func setup(p_stack: ItemStack) -> void:
	stack = p_stack
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if stack.item.visual == null:
		return
	var mesh := stack.item.visual.get_mesh()
	# Clothes lie flat and large things are shown smaller than they are.
	var pose := stack.item.visual.local_transform().basis
	var lift := -(Transform3D(pose, Vector3.ZERO) * mesh.get_aabb()).position.y
	for i in mini(stack.count, SHOWN_AT_MOST):
		var model := MeshInstance3D.new()
		model.mesh = mesh
		model.visibility_range_end = 60.0
		add_child(model)
		model.position = Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * 0.16 * float(i) + Vector3.UP * lift
		model.basis = Basis(Vector3.UP, i * 1.3) * pose
		if stack.item.is_tool():
			model.rotation = Vector3(PI * 0.5, 0.0, 0.4)
			model.position.y = 0.04


## Turns into what is left of it when it goes bad.
func age(minutes: float) -> void:
	if not stack.age(minutes):
		return
	for child in get_children():
		child.queue_free()
	setup(ItemStack.new(stack.item.spoils_into, stack.count))


## One thing, exactly as it came to rest.
func stick(p_stack: ItemStack, pose: Transform3D) -> void:
	stack = p_stack
	is_stuck = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look := stack.item.flies_as if stack.item.flies_as != null else stack.item.visual
	var model := MeshInstance3D.new()
	model.mesh = look.get_mesh()
	model.visibility_range_end = 60.0
	add_child(model)
	global_transform = pose


func to_data() -> Dictionary:
	var data := stack.to_data()
	if is_stuck:
		var pose := global_basis.get_rotation_quaternion()
		data["pose"] = [pose.x, pose.y, pose.z, pose.w]
	data["at"] = [global_position.x, global_position.y, global_position.z]
	data["turn"] = rotation.y
	return data
