class_name TerrainChunk
extends StaticBody3D
## One square of ground near the player: what is seen, what is walked on, and
## quick answers about height and cover without asking the generator again.

const SIZE := 64
const POINTS := SIZE + 1
const SKIRT := 3.0
const WATER_STEP := 4
const COVER_SIDE := SIZE / LandMesh.COVER_STEP + 1

var coordinates: Vector2i
var heights: PackedFloat32Array

var _covers: PackedColorArray
var _dryness: PackedFloat32Array
var _above: PackedFloat32Array
## Both empty where nobody ever dug.
var _bare: PackedFloat32Array
var _rises: PackedFloat32Array
var _ground: MeshInstance3D
var _collision: CollisionShape3D
## A cave that opens in this ground, or null.
var _mouth: Place


## Everything slow, safe to run on a worker thread.
static func compute(sampler: TerrainSampler, at: Vector2i, earth: Earthwork = null) -> Dictionary:
	var origin := Vector2(at * SIZE)
	var land := survey(sampler, at)
	var data := build(land, earth.around(at), earth.now) if earth != null else LandMesh.build(land, SIZE, 1.0, SKIRT)
	# Nobody digs in the water, so it lies where it always did.
	@warning_ignore("integer_division")
	data["water"] = WaterBuilder.compute(LandMesh.thin_out(data, SIZE, WATER_STEP), SIZE / WATER_STEP + 1, WATER_STEP, origin, sampler, true)
	data.erase("samples")
	return data


## The part that digging does not change.
static func survey(sampler: TerrainSampler, at: Vector2i) -> Dictionary:
	return LandMesh.survey(sampler, Vector2(at * SIZE), SIZE, 1.0)


## The part that it does, see Earthwork.around().
static func build(land: Dictionary, worked: Dictionary, now: float) -> Dictionary:
	var data := LandMesh.build(land, SIZE, 1.0, SKIRT, worked["points"], now)
	data["revision"] = worked["revision"]
	return data


func setup(at: Vector2i, data: Dictionary, ground: Material, water: Material, mouth: Place = null) -> void:
	_mouth = mouth
	coordinates = at
	_covers = data["covers"]
	_dryness = data["dryness"]
	_take_shape(data)
	name = "Terrain_%d_%d" % [at.x, at.y]
	position = Vector3(at.x * SIZE, 0.0, at.y * SIZE)
	collision_layer = GameLayers.TERRAIN
	collision_mask = 0
	_ground = LandMesh.make(data, ground)
	add_child(_ground)
	if not (data["water"] as Array).is_empty():
		add_child(WaterBuilder.make(data["water"], water))


func _take_shape(data: Dictionary) -> void:
	heights = data["heights"]
	_above = data["above"]
	_bare = data["bare"]
	_rises = data["rises"]


## Takes the new shape of ground that was dug.
func reshape(data: Dictionary) -> void:
	_take_shape(data)
	_ground.mesh = LandMesh.make_mesh(data, _ground.mesh.surface_get_material(0))
	if is_solid():
		(_collision.shape as HeightMapShape3D).map_data = heights if _mouth == null else _heights_with_mouth()


## Whether anybody ever dug here.
func is_worked() -> bool:
	return not _rises.is_empty()


## How much higher than the natural land the ground is.
func rise_at(local_x: float, local_z: float) -> float:
	return _between(_rises, POINTS, local_x, local_z) if is_worked() else 0.0


## How bare the ground is, from 0 to 1.
func bare_at(local_x: float, local_z: float) -> float:
	return _between(_bare, POINTS, local_x, local_z) if is_worked() else 0.0


func is_solid() -> bool:
	return _collision != null


## Collision exists only around the player.
func set_solid(solid: bool) -> void:
	if solid == is_solid():
		return
	if not solid:
		_collision.queue_free()
		_collision = null
		return
	var shape := HeightMapShape3D.new()
	shape.map_width = POINTS
	shape.map_depth = POINTS
	shape.map_data = heights if _mouth == null else _heights_with_mouth()
	_collision = CollisionShape3D.new()
	_collision.shape = shape
	_collision.position = Vector3(SIZE * 0.5, 0.0, SIZE * 0.5)
	add_child(_collision)


## Where the way into a cave runs there is no ground: a square whose corner has no height is
## open. The rocks around the mouth take its place.
func _heights_with_mouth() -> PackedFloat32Array:
	var open := heights.duplicate()
	var cave := _mouth.definition.cave
	for z in POINTS:
		for x in POINTS:
			var at := _mouth.to_local * (position + Vector3(x, heights[z * POINTS + x], z))
			if at.z < CaveShape.THRESHOLD - 0.4 and at.z > -CaveShape.OUTCROP * 1.4 and absf(at.x) < 4.0 and cave.holds(at, 0.4):
				open[z * POINTS + x] = NAN
	return open


## Ground height at a position inside this chunk, from its own data.
func height_at(local_x: float, local_z: float) -> float:
	return _between(heights, POINTS, local_x, local_z)


## Height above the nearest water.
func above_water_at(local_x: float, local_z: float) -> float:
	return _between(_above, POINTS, local_x, local_z)


func dryness_at(local_x: float, local_z: float) -> float:
	return _between(_dryness, COVER_SIDE, local_x / LandMesh.COVER_STEP, local_z / LandMesh.COVER_STEP)


## See TerrainSampler.cover().
func cover_at(local_x: float, local_z: float) -> Color:
	var u := clampf(local_x / LandMesh.COVER_STEP, 0.0, COVER_SIDE - 1.001)
	var v := clampf(local_z / LandMesh.COVER_STEP, 0.0, COVER_SIDE - 1.001)
	var i := int(v) * COVER_SIDE + int(u)
	var fu := u - int(u)
	return _covers[i].lerp(_covers[i + 1], fu).lerp(_covers[i + COVER_SIDE].lerp(_covers[i + COVER_SIDE + 1], fu), v - int(v))


static func _between(values: PackedFloat32Array, side: int, u: float, v: float) -> float:
	var x := clampi(floori(u), 0, side - 2)
	var z := clampi(floori(v), 0, side - 2)
	var fx := clampf(u - x, 0.0, 1.0)
	var fz := clampf(v - z, 0.0, 1.0)
	var i := z * side + x
	return lerpf(lerpf(values[i], values[i + 1], fx), lerpf(values[i + side], values[i + side + 1], fx), fz)
