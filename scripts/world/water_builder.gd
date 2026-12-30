class_name WaterBuilder
extends RefCounted
## Builds the surface of lakes and rivers inside one tile. The sea is one big plane.

## Water further below the ground than this can never be seen.
const HIDDEN := 1.6


## `samples` holds TerrainSampler.sample() for a grid of points that are `step` apart.
## Returns mesh arrays, or an empty Array where there is no water.
static func compute(samples: PackedVector3Array, side: int, step: float, origin: Vector2, sampler: TerrainSampler, flows: bool) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var made: Dictionary[int, int] = {}
	for z in side - 1:
		for x in side - 1:
			var i := z * side + x
			var corners: PackedInt32Array = [i, i + 1, i + side, i + side + 1]
			var level := -INF
			var shows := false
			for corner in corners:
				if samples[corner].y > TerrainSampler.SEA_LEVEL + 0.01:
					level = maxf(level, samples[corner].y)
					shows = shows or samples[corner].x < samples[corner].y + HIDDEN
			if not shows:
				continue
			for corner in corners:
				if made.has(corner):
					continue
				made[corner] = vertices.size()
				var at := Vector2(corner % side, floori(corner / float(side))) * step
				var own := samples[corner].y
				vertices.append(Vector3(at.x, own if own > TerrainSampler.SEA_LEVEL + 0.01 else level, at.y))
				normals.append(Vector3.UP)
				var flow := sampler.current(origin.x + at.x, origin.y + at.y) if flows else Vector2.ZERO
				colours.append(Color(0.5 + flow.x / 6.0, 0.5 + flow.y / 6.0, clampf((vertices[-1].y - samples[corner].x) / Ice.DEEP, 0.0, 1.0)))
			indices.append_array([made[corners[0]], made[corners[1]], made[corners[2]], made[corners[1]], made[corners[3]], made[corners[2]]])
	if vertices.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


static func make(arrays: Array, material: Material) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
