class_name TerrainChunk
extends StaticBody3D
## One square of ground: mesh, collision and the heights both are made from.

const SIZE := 64
const POINTS := SIZE + 1
const SKIRT := 3.0

var coordinates: Vector2i
var heights: PackedFloat32Array


## Everything slow, safe to run on a worker thread.
static func compute(sampler: TerrainSampler, at: Vector2i) -> Dictionary:
	var origin := Vector2(at * SIZE)
	# One extra row on every side gives normals that match the neighbouring chunk.
	var wide := POINTS + 2
	var samples := PackedFloat32Array()
	samples.resize(wide * wide)
	for z in wide:
		for x in wide:
			samples[z * wide + x] = sampler.height(origin.x + x - 1, origin.y + z - 1)
	var chunk_heights := PackedFloat32Array()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for z in POINTS:
		for x in POINTS:
			var i := (z + 1) * wide + x + 1
			chunk_heights.append(samples[i])
			vertices.append(Vector3(x, samples[i], z))
			normals.append(Vector3(samples[i - 1] - samples[i + 1], 2.0, samples[i - wide] - samples[i + wide]).normalized())
			colours.append(Color(sampler.forest_density(origin.x + x, origin.y + z), 0.0, 0.0))
	var rim := _rim()
	for i in rim:
		vertices.append(vertices[i] - Vector3(0.0, SKIRT, 0.0))
		normals.append(normals[i])
		colours.append(colours[i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = _indices(1, rim)
	return {"arrays": arrays, "lods": {0.35: _indices(2, rim), 1.1: _indices(4, rim), 3.0: _indices(8, rim)}, "heights": chunk_heights}


func setup(at: Vector2i, data: Dictionary, material: Material) -> void:
	coordinates = at
	heights = data["heights"]
	name = "Terrain_%d_%d" % [at.x, at.y]
	position = Vector3(at.x * SIZE, 0.0, at.y * SIZE)
	collision_layer = GameLayers.TERRAIN
	collision_mask = 0
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data["arrays"], [], data["lods"])
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	add_child(instance)
	var shape := HeightMapShape3D.new()
	shape.map_width = POINTS
	shape.map_depth = POINTS
	shape.map_data = heights
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(SIZE * 0.5, 0.0, SIZE * 0.5)
	add_child(collision)


## Ground height at a position inside this chunk, from its own data.
func height_at(local_x: float, local_z: float) -> float:
	var x := clampi(floori(local_x), 0, SIZE - 1)
	var z := clampi(floori(local_z), 0, SIZE - 1)
	var fx := clampf(local_x - x, 0.0, 1.0)
	var fz := clampf(local_z - z, 0.0, 1.0)
	var i := z * POINTS + x
	return lerpf(lerpf(heights[i], heights[i + 1], fx), lerpf(heights[i + POINTS], heights[i + POINTS + 1], fx), fz)


## The outer points in order, repeated below as a skirt that hides gaps between
## neighbours drawn at different detail.
static func _rim() -> PackedInt32Array:
	var rim := PackedInt32Array()
	for x in SIZE:
		rim.append(x)
	for z in SIZE:
		rim.append(z * POINTS + SIZE)
	for x in range(SIZE, 0, -1):
		rim.append(SIZE * POINTS + x)
	for z in range(SIZE, 0, -1):
		rim.append(z * POINTS)
	return rim


static func _indices(step: int, rim: PackedInt32Array) -> PackedInt32Array:
	var result := PackedInt32Array()
	for z in range(0, SIZE, step):
		for x in range(0, SIZE, step):
			var a := z * POINTS + x
			var b := a + step
			var c := a + step * POINTS
			var d := c + step
			result.append_array([a, b, c, b, d, c])
	var below := POINTS * POINTS
	for i in range(0, rim.size(), step):
		var next := (i + step) % rim.size()
		result.append_array([rim[i], below + i, rim[next], rim[next], below + i, below + next])
	return result
