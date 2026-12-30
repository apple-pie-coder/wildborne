class_name FireView
extends Node3D
## Flames, sparks, smoke, light and sound of a fire.

const GROUP := &"fires"
const FLAME := preload("res://materials/flame.tres")
const SMOKE := preload("res://materials/smoke.tres")
const SPARK := preload("res://materials/spark.tres")
const EMBERS := preload("res://materials/embers.tres")
const LIGHT_ENERGY := 5.0
## Smoke so close to the light that it would glow like a lamp is not lit by it.
const UNLIT_LAYER := 1 << 18

var is_burning: bool = false:
	set(value):
		is_burning = value
		for part: GPUParticles3D in [_flames, _smoke, _sparks]:
			part.emitting = value
		if is_inside_tree():
			_update_sound()
var strength: float = 1.0
## A torch tilts with the hand, its flame does not.
var keeps_upright: bool = false
## Behind glass or hide: only the light of it is seen.
var is_enclosed: bool = false
## Smaller when it is carried right before the eyes.
var closeness: float = 1.0
## How strong its light is for its size.
var brightness: float = 1.0
## Mostly smoke, with a few low tongues of flame.
var smoulders: bool = false
## Where the light comes from, seen from the flames. A hearth lights the room from its front.
var light_at := Vector3.ZERO
## The light on a wall does not sway, so its shadows are drawn once and kept.
var is_steady: bool = false

var _flames := GPUParticles3D.new()
var _smoke := GPUParticles3D.new()
var _sparks := GPUParticles3D.new()
var _light := OmniLight3D.new()
var _sound := AudioStreamPlayer3D.new()
var _time: float = randf() * 50.0
static var has_shadows: bool = true

var _glow: float = 0.0
var _size: float
var _embers: MeshInstance3D
var _ember_look := StandardMaterial3D.new()


## Without shadows the light of a fire also falls through walls, but costs a phone much less.
static func show_shadows(are_shown: bool, tree: SceneTree) -> void:
	has_shadows = are_shown
	for fire: FireView in tree.get_nodes_in_group(GROUP):
		fire._light.shadow_enabled = are_shown


func _init(p_size: float = 1.0, light_range: float = 14.0) -> void:
	_size = p_size
	_make(_flames, FLAME, Vector2(0.42, 0.62), 30, 0.8, _motion(0.15, Vector2(0.25, 0.75), 6.0, _size_curve(0.75, 1.0, 0.12)), 0.27)
	_make(_smoke, SMOKE, Vector2(0.7, 0.7), 18, 4.2, _motion(0.08, Vector2(0.55, 0.85), 9.0, _size_curve(0.35, 1.3, 2.2)), 0.55)
	_make(_sparks, SPARK, Vector2(0.014, 0.014), 10, 1.5, _motion(0.14, Vector2(0.9, 2.0), 22.0, _size_curve(1.0, 1.0, 0.2)), 0.2)
	_light.light_color = Color(1.0, 0.58, 0.24)
	_light.omni_range = light_range
	_light.omni_attenuation = 1.25
	_light.shadow_enabled = has_shadows
	add_to_group(GROUP)
	_light.light_size = 0.25
	_light.shadow_blur = 2.0
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 60.0
	_light.distance_fade_length = 20.0
	_light.distance_fade_shadow = 28.0
	_light.position.y = 0.62 * _size
	_light.visible = false
	add_child(_light)
	_sound.bus = &"Effects"
	_sound.unit_size = 3.0
	_sound.max_distance = 32.0
	_sound.position.y = 0.3
	_sound.volume_db = linear_to_db(clampf(_size, 0.1, 1.0)) * 1.4
	add_child(_sound)
	if _size >= 0.7:
		_embers = MeshInstance3D.new()
		_embers.scale = Vector3.ONE * _size
		_ember_look.albedo_color = Color(0.03, 0.02, 0.018)
		_ember_look.emission_enabled = true
		_ember_look.emission = Color(1.0, 0.24, 0.04)
		_ember_look.emission_energy_multiplier = 0.0
		_embers.mesh = EMBERS.get_mesh()
		_embers.material_override = _ember_look
		_embers.visibility_range_end = 60.0
		add_child(_embers)


func _ready() -> void:
	if smoulders:
		_smoke.scale = Vector3.ONE * 2.3
		var thick := SMOKE.duplicate() as ShaderMaterial
		thick.set_shader_parameter(&"thickness", 0.6)
		(_smoke.draw_pass_1 as QuadMesh).material = thick
		_smoke.layers = UNLIT_LAYER
		_light.light_cull_mask &= ~UNLIT_LAYER
	_light.position = light_at + Vector3.UP * 0.62 * _size
	if is_enclosed:
		for part: GPUParticles3D in [_flames, _smoke, _sparks]:
			part.queue_free()
		return
	_sound.stream = Sounds.loop_stream(&"fire_loop")
	_update_sound()


## How strongly it shines from afar, about 1 for a campfire.
func shine() -> float:
	return _light.light_energy / LIGHT_ENERGY * clampf(_size, 0.25, 1.2) if _light.visible else 0.0


func flame_at() -> Vector3:
	return _light.global_position


## Lets the smoke rise from somewhere else, such as the top of a chimney.
func smoke_from(at: Vector3) -> void:
	_smoke.position = at
	_smoke.visibility_range_end = 160.0


## Shows a fire that has been burning for a while, instead of one that just caught.
func settle() -> void:
	_glow = strength
	if is_enclosed:
		return
	for part: GPUParticles3D in [_flames, _smoke, _sparks]:
		part.preprocess = part.lifetime
		part.restart()
		part.emitting = is_burning


func _process(delta: float) -> void:
	_glow = move_toward(_glow, strength if is_burning else 0.0, delta * 0.9)
	_light.visible = _glow > 0.01
	if _embers != null:
		_embers.visible = _light.visible
	if keeps_upright:
		global_basis = Basis.IDENTITY
	if not _light.visible:
		return
	_time += delta
	var flicker := 0.86 + 0.09 * sin(_time * 11.3) * sin(_time * 4.1) + 0.07 * sin(_time * 23.7 + 1.3)
	if Settings.read(&"calm_light"):
		flicker = 0.9
	_light.light_energy = LIGHT_ENERGY * _glow * flicker * lerpf(0.75, 1.0, _size) * brightness
	_ember_look.emission_energy_multiplier = 2.6 * _glow * (0.75 + 0.25 * sin(_time * 2.3))
	if not is_steady:
		_light.position.x = light_at.x + 0.05 * _size * sin(_time * 7.9)
		_light.position.z = light_at.z + 0.05 * _size * sin(_time * 6.3 + 2.0)
	if is_enclosed:
		return
	_flames.amount_ratio = 0.12 if smoulders else 0.35 + 0.65 * _glow
	_flames.scale = Vector3.ONE * (0.62 + 0.38 * _glow) * closeness


func _update_sound() -> void:
	if is_burning and not _sound.playing:
		_sound.play()
	elif not is_burning:
		_sound.stop()


func _make(particles: GPUParticles3D, look: Material, size: Vector2, amount: int, lifetime: float, motion: ParticleProcessMaterial, height: float) -> void:
	var card := QuadMesh.new()
	card.size = size * _size
	card.material = look
	particles.draw_pass_1 = card
	particles.amount = amount
	particles.lifetime = lifetime
	particles.process_material = motion
	particles.position.y = height * _size
	particles.emitting = false
	particles.visibility_range_end = 90.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5, 7, 5))
	add_child(particles)


func _motion(radius: float, speed: Vector2, spread: float, size_over_life: CurveTexture) -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = radius * _size
	motion.direction = Vector3.UP
	motion.spread = spread
	motion.initial_velocity_min = speed.x * _size
	motion.initial_velocity_max = speed.y * _size
	motion.gravity = Vector3(0.10, 0.12, 0.04)
	motion.angle_min = -14.0
	motion.angle_max = 14.0
	motion.scale_min = 0.7
	motion.scale_max = 1.25
	motion.scale_curve = size_over_life
	# The materials read how old a particle is and how it differs from the others.
	motion.anim_offset_min = 0.0
	motion.anim_offset_max = 1.0
	motion.color = Color.WHITE
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	return motion


static func _size_curve(from: float, middle: float, to: float) -> CurveTexture:
	var most := maxf(maxf(from, middle), to)
	var curve := Curve.new()
	curve.max_value = most
	curve.add_point(Vector2(0.0, from))
	curve.add_point(Vector2(0.3, middle))
	curve.add_point(Vector2(1.0, to))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture
