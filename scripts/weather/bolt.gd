class_name Bolt
extends MeshInstance3D
## One bolt of lightning from the clouds to where it hits, seen for less than half a second.

const SECONDS := 0.42
const CLOUDS_M := 260.0
## How often the way down is halved and bent, and how far, as a share of each
## piece: the long ones little, the short ones more.
const HALVINGS := 9
const CROOKED := Vector2(0.10, 0.30)
const BRANCHES := 9
## Width of the glow, as a share of how far away the eye is.
const WIDE := 0.020
const LIGHT_M := 45.0

var _look := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _age: float = 0.0


## `eye` is where it is seen from: the ribbons turn towards it.
static func create(at: Vector3, eye: Vector3, dice: int) -> Bolt:
	var bolt := Bolt.new()
	var random := RandomNumberGenerator.new()
	random.seed = dice
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := maxf(at.distance_to(eye), 8.0) * WIDE
	var trunk := _way(Vector3(random.randf_range(-60.0, 60.0), CLOUDS_M, random.randf_range(-60.0, 60.0)), Vector3.ZERO, HALVINGS, random)
	_ribbon(tool, trunk, eye - at, wide, 1.0, false)
	for i in BRANCHES:
		var from := trunk[roundi((trunk.size() - 1) * (1.0 - pow(random.randf_range(0.2, 0.85), 2.0)))]
		var side := Vector2.from_angle(random.randf() * TAU) * from.y * random.randf_range(0.2, 0.5)
		_ribbon(tool, _way(from, from + Vector3(side.x, -from.y * random.randf_range(0.25, 0.6), side.y), HALVINGS - 2, random), eye - at, wide * 0.6, 0.7, true)
	bolt.mesh = tool.commit()
	bolt._look.shader = preload("res://shaders/bolt.gdshader")
	bolt.material_override = bolt._look
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	bolt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	bolt.position = at
	bolt._light.position.y = 3.0
	bolt._light.omni_range = LIGHT_M
	bolt._light.light_color = Color(0.72, 0.80, 1.0)
	bolt.add_child(bolt._light)
	return bolt


func _process(delta: float) -> void:
	show_at(_age + delta)
	if _age >= SECONDS:
		queue_free()


## How it looks so long after it hit: bright, a flicker, and gone.
func show_at(age: float) -> void:
	_age = age
	var left := clampf(1.0 - age / SECONDS, 0.0, 1.0)
	# Nothing flickers for those who asked for that.
	var bright := left * left * (0.55 if Settings.read(&"calm_light") else 0.62 + 0.38 * cos(age * 62.0))
	_look.set_shader_parameter(&"strength", bright)
	_light.light_energy = 26.0 * bright


## A crooked line between two points, crooked at every scale: each half is bent once more.
static func _way(from: Vector3, to: Vector3, halvings: int, random: RandomNumberGenerator) -> PackedVector3Array:
	var way: PackedVector3Array = [from, to]
	for round_ in halvings:
		var finer: PackedVector3Array = []
		for i in way.size() - 1:
			var along := way[i + 1] - way[i]
			var side := along.cross(Vector3(random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0))).normalized()
			finer.append(way[i])
			finer.append(way[i].lerp(way[i + 1], random.randf_range(0.38, 0.62)) + side * along.length() * random.randf_range(0.3, 1.0) * lerpf(CROOKED.x, CROOKED.y, float(round_) / HALVINGS))
		finer.append(way[-1])
		way = finer
	return way


## One band along the whole way, turned towards the eye, thinner towards its end.
static func _ribbon(tool: SurfaceTool, way: PackedVector3Array, eye: Vector3, wide: float, bright: float, is_branch: bool) -> void:
	var sides: PackedVector3Array = []
	for i in way.size():
		var along := way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]
		var share := float(i) / (way.size() - 1)
		sides.append(along.cross(eye - way[i]).normalized() * wide * 0.5 * (1.0 - share * 0.8 if is_branch else 1.0))
	for i in way.size() - 1:
		for k: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1)]:
			var share := float(i + k.x) / (way.size() - 1)
			tool.set_color(Color(1.0, 1.0, 1.0, bright * (1.0 - share if is_branch else 1.0)))
			tool.set_uv(Vector2(k.y * 0.5 + 0.5, 0.5))
			tool.add_vertex(way[i + k.x] + sides[i + k.x] * k.y)
