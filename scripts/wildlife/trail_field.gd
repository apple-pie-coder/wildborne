class_name TrailField
extends MultiMeshInstance3D
## Footprints and blood on the ground. A fixed number of marks: the oldest give way to new
## ones, and all of them fade over a few in-game hours.

const MOST := 700
const LAID_WITHIN := 55.0
const LASTS_MINUTES := 300.0
## A downpour washes marks away this much faster, falling snow covers them, and in snow that
## lies still they last longer.
const RAIN_WASHES := 6.0
const SNOW_COVERS := 9.0
const SNOW_KEEPS := 0.45
const LIFT := 0.018
const SHADER := preload("res://shaders/trail.gdshader")
const PICTURE := preload("res://assets/nature/tracks.png")
const BLOOD := 3
## Width of the whole mark for a print that is one long. They are drawn a little larger than
## life, or nobody would find them from a camera behind the shoulder.
const SPREAD := 2.5
## How well each kind of ground keeps a print.
const HOLDS: Dictionary[String, float] = {"grass": 0.75, "forest": 0.9, "shore": 1.0, "mud": 1.0, "snow": 1.0, "stone": 0.0}

var world: GameWorld

## Minutes that marks have aged since the beginning, faster in rain. Theirs count from here.
var _age: float = 0.0
var _last_lived: float = 0.0
var _next: int = 0
var _checked: int = 0
var _born := PackedFloat32Array()
var _strength := PackedFloat32Array()
var _kind := PackedInt32Array()
var _places := PackedVector3Array()


func setup(p_world: GameWorld) -> void:
	world = p_world
	_last_lived = world.clock.lived_minutes()
	_born.resize(MOST)
	_born.fill(-INF)
	_strength.resize(MOST)
	_kind.resize(MOST)
	_places.resize(MOST)
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter(&"marks", PICTURE)
	look.render_priority = -1
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = plane
	multimesh.instance_count = MOST
	for i in MOST:
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Marks lie anywhere, so the box around them would always be out of date.
	custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## A print of one foot. `age` is in in-game minutes.
func add(kind: int, at: Vector3, yaw: float, size: float, age: float = 0.0) -> void:
	var holds := _holds(at)
	if holds > 0.0:
		_put(kind, at, yaw, size * SPREAD, holds, age)


func bleed(at: Vector3, amount: float) -> void:
	if _holds(at) >= 0.0:
		_put(BLOOD, at + Vector3(randf_range(-0.15, 0.15), 0.0, randf_range(-0.15, 0.15)), randf() * TAU, lerpf(0.14, 0.34, amount) * randf_range(0.7, 1.3), 1.0, 0.0)


## Somebody who crouches down sees more, 0 to 1.
func set_attention(share: float) -> void:
	(multimesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"attention", share)


## Lets a few marks fade per call, so that no single frame has to do them all.
func advance() -> void:
	var lived := world.clock.lived_minutes()
	_age += maxf(lived - _last_lived, 0.0) * weathering(world.weather.now, _places[posmod(_next - 1, MOST)])
	_last_lived = lived
	for i in 6:
		_checked = (_checked + 1) % MOST
		if _strength[_checked] <= 0.0:
			continue
		var left := 1.0 - (_age - _born[_checked]) / LASTS_MINUTES
		if left <= 0.0:
			_strength[_checked] = 0.0
			multimesh.set_instance_transform(_checked, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		else:
			_color(_checked, left)


## Ground that was dug over keeps no tracks.
func wipe(middle: Vector3, reach: float) -> void:
	for i in MOST:
		if _strength[i] > 0.0 and Vector2(_places[i].x - middle.x, _places[i].z - middle.z).length() < reach:
			_strength[i] = 0.0
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## How much faster than on a dry day marks fade at a place under this sky.
func weathering(sky: SkyState, at: Vector3) -> float:
	var warmth := world.weather.warmth_of(at)
	if sky.falling > 0.0:
		var air := Climate.air_c(warmth, world.clock.year(), world.clock.sun_hour(), sky)
		return 1.0 + sky.rain_at(air) * RAIN_WASHES + sky.snow_at(air) * SNOW_COVERS
	return SNOW_KEEPS if world.weather.ground.snow_at(warmth) > 0.12 else 1.0


## Marks of a kind that can still be seen near a place.
func near(at: Vector3, reach: float, kind: int = -1) -> int:
	var found := 0
	for i in MOST:
		if _strength[i] > 0.0 and (kind < 0 or _kind[i] == kind) and _places[i].distance_to(at) < reach:
			found += 1
	return found


## Below zero in water, zero where nothing can be seen.
func _holds(at: Vector3) -> float:
	if world.is_underground(at):
		return 0.0
	if world.water_depth(at.x, at.z) > 0.02:
		return -1.0
	return HOLDS.get(String(TerrainSampler.SURFACE_NAMES[world.surface_at(at.x, at.z)]), 0.6)


func _put(kind: int, at: Vector3, yaw: float, size: float, strength: float, age: float) -> void:
	var i := _next
	_next = (_next + 1) % MOST
	_born[i] = _age - age
	_strength[i] = strength
	_kind[i] = kind
	_places[i] = at
	var up := world.normal_at(at.x, at.z)
	var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
	ahead = (ahead - up * ahead.dot(up)).normalized()
	multimesh.set_instance_transform(i, Transform3D(Basis(up.cross(ahead * -1.0), up, -ahead).scaled_local(Vector3.ONE * size), Vector3(at.x, world.height_at(at.x, at.z) + LIFT, at.z)))
	_color(i, 1.0 - age / LASTS_MINUTES)


func _color(i: int, left: float) -> void:
	multimesh.set_instance_custom_data(i, Color(float(_kind[i]), _strength[i] * smoothstep(0.0, 0.35, left), 1.0 - left, 0.0))
