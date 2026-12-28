class_name VisualSource
extends Resource
## Points at one mesh inside an imported model, so several definitions can share
## a scanned set without duplicating its data.

@export var scene: PackedScene
## Name of the MeshInstance3D to use. Empty takes the first one found.
@export var mesh_name: String = ""
@export var scale: float = 1.0
@export var rotation_degrees: Vector3 = Vector3.ZERO
@export var offset: Vector3 = Vector3.ZERO
## Replaces the imported materials, in surface order. Null keeps the original.
@export var surface_materials: Array[Material] = []

var _mesh: Mesh


## The mesh with material replacements applied. Cached after the first call.
func get_mesh() -> Mesh:
	if _mesh != null:
		return _mesh
	if scene == null:
		return null
	var root := scene.instantiate()
	var found := _find_mesh(root)
	if found != null:
		_mesh = found.mesh
		if not surface_materials.is_empty():
			_mesh = found.mesh.duplicate() as Mesh
			for i in mini(surface_materials.size(), _mesh.get_surface_count()):
				if surface_materials[i] != null:
					_mesh.surface_set_material(i, surface_materials[i])
	else:
		push_error("No mesh '%s' in %s" % [mesh_name, scene.resource_path])
	root.free()
	return _mesh


## For things that stand under a roof. The sky does not shine there, so they may not
## mirror it.
func get_matt_mesh() -> Mesh:
	var mesh := get_mesh()
	for i in mesh.get_surface_count():
		var look := mesh.surface_get_material(i) as BaseMaterial3D
		if look != null:
			look.metallic_specular = 0.12
	return mesh


func local_transform() -> Transform3D:
	var basis := Basis.from_euler(rotation_degrees * (PI / 180.0)).scaled(Vector3.ONE * scale)
	return Transform3D(basis, offset)


func _find_mesh(node: Node) -> MeshInstance3D:
	var instance := node as MeshInstance3D
	if instance != null and (mesh_name.is_empty() or instance.name == mesh_name):
		return instance
	for child in node.get_children():
		var found := _find_mesh(child)
		if found != null:
			return found
	return null
