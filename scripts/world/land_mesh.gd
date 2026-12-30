class_name LandMesh
extends RefCounted
## Turns heights into a square of ground with a skirt around it. Used for the ground
## underfoot and, with wider spacing, for the land in the distance.
##
## COLOR is TerrainSampler.cover(). UV2.x is the height above the nearest water, UV2.y
## how dry the grass is.

## Points along each side of a tile are COVER_STEP times fewer for cover than for height.
const COVER_STEP := 4

static var _index_cache: Dictionary[Vector2i, PackedInt32Array] = {}


## Works out the shared index lists. Call once before worker threads need them.
static func prepare(size: int) -> void:
	for step: int in [1, 2, 4, 8]:
		_indices(size, step)


## Everything slow, safe to run on a worker thread. `size` is the number of squares
## along one side and has to be a multiple of 8.
static func compute(sampler: TerrainSampler, origin: Vector2, size: int, spacing: float, skirt: float) -> Dictionary:
	return build(survey(sampler, origin, size, spacing), size, spacing, skirt)


## What only the generator knows, and by far the slower part.
static func survey(sampler: TerrainSampler, origin: Vector2, size: int, spacing: float) -> Dictionary:
	var points := size + 1
	# One extra row on every side gives normals that match the neighbouring tile.
	var wide := points + 2
	var samples := PackedVector3Array()
	samples.resize(wide * wide)
	for z in wide:
		for x in wide:
			samples[z * wide + x] = sampler.sample(origin.x + (x - 1) * spacing, origin.y + (z - 1) * spacing)
	@warning_ignore("integer_division")
	var cover_side := size / COVER_STEP + 1
	var covers := PackedColorArray()
	var dryness := PackedFloat32Array()
	for z in cover_side:
		for x in cover_side:
			var at := origin + Vector2(x, z) * COVER_STEP * spacing
			covers.append(sampler.cover(at.x, at.y, samples[(z * COVER_STEP + 1) * wide + x * COVER_STEP + 1].x))
			dryness.append(sampler.dryness(at.x, at.y))
	return {"samples": samples, "wide": wide, "covers": covers, "dryness": dryness}


## The ground itself. `worked` holds points that were dug, from the corner of the tile: their
## height and when that was. They lie bare until they are grown over at some time after `now`.
static func build(land: Dictionary, size: int, spacing: float, skirt: float, worked: Dictionary[Vector2i, Vector2] = {}, now: float = 0.0) -> Dictionary:
	var points := size + 1
	var wide: int = land["wide"]
	var samples: PackedVector3Array = land["samples"]
	var covers: PackedColorArray = land["covers"]
	var dryness: PackedFloat32Array = land["dryness"]
	@warning_ignore("integer_division")
	var cover_side := size / COVER_STEP + 1
	var bare := PackedFloat32Array()
	var rises := PackedFloat32Array()
	if not worked.is_empty():
		samples = samples.duplicate()
		bare.resize(points * points)
		rises.resize(points * points)
		for point in worked:
			var i := (point.y + 1) * wide + point.x + 1
			var is_own := point.x >= 0 and point.y >= 0 and point.x < points and point.y < points
			if is_own:
				bare[point.y * points + point.x] = Earthwork.bareness(now - worked[point].y)
				rises[point.y * points + point.x] = worked[point].x - samples[i].x
			samples[i].x = worked[point].x
	var heights := PackedFloat32Array()
	var above := PackedFloat32Array()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var details := PackedVector2Array()
	for z in points:
		for x in points:
			var i := (z + 1) * wide + x + 1
			var here := samples[i]
			heights.append(here.x)
			above.append(here.x - here.z)
			vertices.append(Vector3(x * spacing, here.x, z * spacing))
			normals.append(Vector3(samples[i - 1].x - samples[i + 1].x, 2.0 * spacing, samples[i - wide].x - samples[i + wide].x).normalized())
			@warning_ignore("integer_division")
			var cx := mini(x / COVER_STEP, cover_side - 2)
			@warning_ignore("integer_division")
			var cz := mini(z / COVER_STEP, cover_side - 2)
			var fx := x / float(COVER_STEP) - cx
			var fz := z / float(COVER_STEP) - cz
			var c := cz * cover_side + cx
			colours.append(covers[c].lerp(covers[c + 1], fx).lerp(covers[c + cover_side].lerp(covers[c + cover_side + 1], fx), fz))
			details.append(Vector2(here.x - here.z, lerpf(lerpf(dryness[c], dryness[c + 1], fx), lerpf(dryness[c + cover_side], dryness[c + cover_side + 1], fx), fz)))
	for i in bare.size():
		if bare[i] > 0.0:
			# Dark soil, see terrain.gdshaderinc.
			colours[i] = colours[i].lerp(Color(0.85, colours[i].g, 1.0, 0.0), bare[i])
	for i in _rim(size):
		vertices.append(vertices[i] - Vector3(0.0, skirt, 0.0))
		normals.append(normals[i])
		colours.append(colours[i])
		details.append(details[i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV2] = details
	arrays[Mesh.ARRAY_INDEX] = _indices(size, 1)
	return {
		"arrays": arrays, "lods": {0.35 * spacing: _indices(size, 2), 1.1 * spacing: _indices(size, 4), 3.0 * spacing: _indices(size, 8)},
		"heights": heights, "above": above, "covers": covers, "dryness": dryness, "samples": land["samples"], "wide": wide, "bare": bare, "rises": rises,
	}


static func make(data: Dictionary, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = make_mesh(data, material)
	return instance


static func make_mesh(data: Dictionary, material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data["arrays"], [], data["lods"])
	mesh.surface_set_material(0, material)
	return mesh


## Every `step`-th sample without the extra outer row, for WaterBuilder.
static func thin_out(data: Dictionary, size: int, step: int) -> PackedVector3Array:
	var samples: PackedVector3Array = data["samples"]
	var wide: int = data["wide"]
	var result := PackedVector3Array()
	for z in range(0, size + 1, step):
		for x in range(0, size + 1, step):
			result.append(samples[(z + 1) * wide + x + 1])
	return result


## The outer points in order, repeated below as a skirt that hides gaps between
## neighbours drawn at different detail.
static func _rim(size: int) -> PackedInt32Array:
	var points := size + 1
	var rim := PackedInt32Array()
	for x in size:
		rim.append(x)
	for z in size:
		rim.append(z * points + size)
	for x in range(size, 0, -1):
		rim.append(size * points + x)
	for z in range(size, 0, -1):
		rim.append(z * points)
	return rim


static func _indices(size: int, step: int) -> PackedInt32Array:
	var key := Vector2i(size, step)
	if _index_cache.has(key):
		return _index_cache[key]
	var points := size + 1
	var result := PackedInt32Array()
	for z in range(0, size, step):
		for x in range(0, size, step):
			var a := z * points + x
			var b := a + step
			var c := a + step * points
			var d := c + step
			result.append_array([a, b, c, b, d, c])
	var below := points * points
	var rim := _rim(size)
	for i in range(0, rim.size(), step):
		var next := (i + step) % rim.size()
		result.append_array([rim[i], below + i, rim[next], rim[next], below + i, below + next])
	_index_cache[key] = result
	return result
