class_name Assembling
extends MeshInstance3D
## Puts a model together piece by piece. Logs, boards and stones of a model are separate
## bodies in its mesh, so each can fly in by itself, from the lowest to the highest.

signal done

const SHADER := preload("res://shaders/assembling.gdshader")
const SECONDS := 1.15
## Vertices closer than this belong together.
const WELD := 0.0005
## Bigger models would take too long to take apart. They come up as one.
const MOST_VERTICES := 16000

static var _meshes: Dictionary[Mesh, Mesh] = {}
static var _skins: Dictionary[Material, ShaderMaterial] = {}

var _share: float = 0.0
var _seconds: float = SECONDS


static func create(source: Mesh, at: Transform3D, seconds: float = SECONDS) -> Assembling:
	var node := Assembling.new()
	node.mesh = of(source)
	node.transform = at
	node._seconds = seconds
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.set_instance_shader_parameter(&"share", 0.0)
	# Its pieces leave the outline of the model.
	node.extra_cull_margin = 2.0
	return node


func _process(delta: float) -> void:
	_share = minf(_share + delta / _seconds, 1.0)
	set_instance_shader_parameter(&"share", _share)
	if _share >= 1.0:
		set_process(false)
		done.emit()
		queue_free()


## The same model with every piece marked. Made once.
static func of(source: Mesh) -> Mesh:
	if not _meshes.has(source):
		_meshes[source] = _mark(source)
	return _meshes[source]


static func _mark(source: Mesh) -> Mesh:
	var surfaces: Array[Array] = []
	var all := PackedVector3Array()
	for i in source.get_surface_count():
		surfaces.append(source.surface_get_arrays(i))
		all.append_array(surfaces[i][Mesh.ARRAY_VERTEX])
	var piece := pieces_of(surfaces)
	# Middle of every piece, and its place in the order from the ground up.
	var low: Dictionary[int, Vector3] = {}
	var high: Dictionary[int, Vector3] = {}
	for i in all.size():
		var id := piece[i]
		low[id] = all[i].min(low.get(id, all[i]))
		high[id] = all[i].max(high.get(id, all[i]))
	var order := low.keys()
	order.sort_custom(func(a: int, b: int) -> bool:
		var one := (low[a] + high[a]) * 0.5
		var two := (low[b] + high[b]) * 0.5
		return one.y + one.x * 0.08 < two.y + two.x * 0.08)
	var turn: Dictionary[int, float] = {}
	for i in order.size():
		turn[order[i]] = float(i) / maxi(order.size() - 1, 1)
	var result := ArrayMesh.new()
	var from := 0
	for i in surfaces.size():
		var count := (surfaces[i][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var marks := PackedFloat32Array()
		marks.resize(count * 4)
		for v in count:
			var id := piece[from + v]
			var middle := (low[id] + high[id]) * 0.5
			marks[v * 4] = middle.x
			marks[v * 4 + 1] = middle.y
			marks[v * 4 + 2] = middle.z
			marks[v * 4 + 3] = turn[id]
		from += count
		var arrays := surfaces[i].duplicate()
		for unused: int in [Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			arrays[unused] = null
		arrays[Mesh.ARRAY_CUSTOM0] = marks
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		result.surface_set_material(i, _skin(source.surface_get_material(i)))
	return result


## The number of the piece every vertex belongs to, over all surfaces one after the other.
static func pieces_of(surfaces: Array[Array]) -> PackedInt32Array:
	var total := 0
	for arrays in surfaces:
		total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var parent := PackedInt32Array()
	parent.resize(total)
	if total > MOST_VERTICES:
		return parent
	for i in total:
		parent[i] = i
	var seen: Dictionary[Vector3i, int] = {}
	var from := 0
	for arrays in surfaces:
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in points.size():
			var key := Vector3i((points[v] / WELD).round())
			if seen.has(key):
				_join(parent, from + v, seen[key])
			else:
				seen[key] = from + v
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
		for t in range(0, indices.size() - 2, 3):
			_join(parent, from + indices[t], from + indices[t + 1])
			_join(parent, from + indices[t], from + indices[t + 2])
		from += points.size()
	for i in total:
		parent[i] = _root(parent, i)
	return parent


static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		i = parent[i]
	return i


static func _join(parent: PackedInt32Array, a: int, b: int) -> void:
	var one := _root(parent, a)
	var two := _root(parent, b)
	if one != two:
		parent[maxi(one, two)] = mini(one, two)
	# Keeps the way to the root short.
	parent[a] = mini(one, two)
	parent[b] = mini(one, two)


static func _skin(material: Material) -> Material:
	var plain := material as BaseMaterial3D
	if plain == null:
		return material
	if not _skins.has(plain):
		var skin := ShaderMaterial.new()
		skin.shader = SHADER
		skin.set_shader_parameter(&"albedo", plain.albedo_color)
		skin.set_shader_parameter(&"albedo_picture", plain.albedo_texture)
		skin.set_shader_parameter(&"normal_picture", plain.normal_texture if plain.normal_enabled else null)
		skin.set_shader_parameter(&"normal_depth", plain.normal_scale if plain.normal_enabled else 0.0)
		skin.set_shader_parameter(&"roughness", plain.roughness)
		skin.set_shader_parameter(&"specular", plain.metallic_specular)
		_skins[plain] = skin
	return _skins[plain]
