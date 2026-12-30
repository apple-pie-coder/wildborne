class_name UnderWater
extends Node3D
## What there is to see and hear while the lens or the player is below the surface: thick
## water, specks that drift in it, and bubbles of air.

const LAKE := Color(0.155, 0.300, 0.235)
const SEA := Color(0.105, 0.330, 0.365)
## Light lost on each metre. The sea is clearer than a lake.
const BRIGHT := 2.1
const MURK_LAKE := 0.20
const MURK_SEA := 0.125
const SPECKS := 170
const SPECKS_REACH := 7.0
const FOAM := Color(0.80, 0.93, 0.96)

## The lens is below the surface.
var is_lens_under: bool = false

var _world: GameWorld
var _player: Player
var _day_night: DayNight
var _veil := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _specks := GPUParticles3D.new()
var _speck_look := StandardMaterial3D.new()
var _bubbles := GPUParticles3D.new()
var _next_breath: float = 2.0


func setup(world: GameWorld, player: Player, day_night: DayNight) -> void:
	_world = world
	_player = player
	_day_night = day_night
	_look.shader = preload("res://shaders/under_water.gdshader")
	_look.set_shader_parameter(&"ripples", preload("res://materials/water.tres").get_shader_parameter(&"ripples"))
	_look.render_priority = 100
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	_veil.mesh = sheet
	_veil.material_override = _look
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.extra_cull_margin = 16384.0
	_veil.visible = false
	add_child(_veil)
	_make_specks()
	_make_bubbles()
	player.diver.dived.connect(func(at: Vector3) -> void:
		_next_breath = 1.6
		blow(at + Vector3.UP * 0.3))


## After the camera has found its place.
func look(delta: float) -> void:
	var eye := _player.camera_rig.camera.global_position
	var level := _world.water_level_around(eye)
	is_lens_under = _player.diver.is_under and eye.y < level
	_veil.visible = is_lens_under
	_specks.visible = is_lens_under
	_specks.emitting = is_lens_under
	if _player.diver.is_under and not _player.survival.is_dead:
		_breathe(delta)
	if not is_lens_under:
		return
	var is_sea := _world.sampler.is_salt_water(eye.x, eye.z)
	var ice := _world.ice.thickness_at(eye.x, eye.z)
	var air := _day_night.air_light()
	# Water takes the blue of the sky and gives back its own colour.
	var light := air.lerp(Vector3.ONE * (air.x * 0.25 + air.y * 0.6 + air.z * 0.15), 0.6) * BRIGHT * exp(-ice * 6.0)
	_look.set_shader_parameter(&"level", level)
	_look.set_shader_parameter(&"light", light)
	_look.set_shader_parameter(&"tint", SEA if is_sea else LAKE)
	_look.set_shader_parameter(&"murk", MURK_SEA if is_sea else MURK_LAKE)
	_look.set_shader_parameter(&"play", clampf(_day_night.sun.light_energy / 2.9, 0.0, 1.0) * float(_day_night.sun.visible) * float(ice < Ice.SKIN))
	_specks.global_position = eye
	_speck_look.albedo_color = Color(light.x * 0.8, light.y * 0.95, light.z * 0.9, 0.34)


## Air leaves the mouth now and then, more often when there is little left.
func _breathe(delta: float) -> void:
	_next_breath -= delta
	if _next_breath > 0.0:
		return
	_next_breath = lerpf(2.2, 5.5, _player.diver.breath) * randf_range(0.8, 1.2)
	var ahead := Vector3(-sin(_player.facing()), 0.0, -cos(_player.facing()))
	blow(_player.global_position + ahead * 0.75 + Vector3.UP * 0.2)
	Sounds.play_at(&"bubbles", _player.global_position + ahead, -9.0)


func blow(at: Vector3) -> void:
	_bubbles.global_position = at
	_bubbles.restart()


func _make_specks() -> void:
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = SPECKS_REACH
	way.direction = Vector3(1.0, 0.15, 0.4)
	way.spread = 180.0
	way.initial_velocity_min = 0.01
	way.initial_velocity_max = 0.07
	way.gravity = Vector3(0.0, -0.004, 0.0)
	way.scale_min = 0.35
	way.scale_max = 1.3
	way.color_ramp = _fading()
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE * 0.018
	var round := GradientTexture2D.new()
	round.fill = GradientTexture2D.FILL_RADIAL
	round.fill_from = Vector2(0.5, 0.5)
	round.fill_to = Vector2(0.5, 0.0)
	round.width = 32
	round.height = 32
	round.gradient = Gradient.new()
	round.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_speck_look.albedo_texture = round
	_speck_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_speck_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_speck_look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_speck_look.vertex_color_use_as_albedo = true
	_speck_look.disable_fog = true
	_speck_look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	_speck_look.distance_fade_min_distance = SPECKS_REACH
	_speck_look.distance_fade_max_distance = SPECKS_REACH * 0.35
	_speck_look.render_priority = 101
	speck.material = _speck_look
	_specks.process_material = way
	_specks.draw_pass_1 = speck
	_specks.amount = SPECKS
	_specks.lifetime = 7.0
	_specks.preprocess = 6.0
	_specks.local_coords = false
	_specks.emitting = false
	_specks.visible = false
	_specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_specks.visibility_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	add_child(_specks)


func _make_bubbles() -> void:
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 0.06
	way.direction = Vector3.UP
	way.spread = 24.0
	way.initial_velocity_min = 0.35
	way.initial_velocity_max = 0.8
	way.gravity = Vector3(0.0, 0.5, 0.0)
	way.scale_min = 0.25
	way.scale_max = 1.2
	way.turbulence_enabled = true
	way.turbulence_noise_strength = 0.35
	way.turbulence_noise_scale = 1.4
	way.color_ramp = _fading()
	var bubble := SphereMesh.new()
	bubble.radius = 0.016
	bubble.height = 0.030
	bubble.radial_segments = 8
	bubble.rings = 4
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(FOAM, 0.32)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.rim_enabled = true
	look.rim = 1.0
	look.roughness = 0.12
	look.render_priority = 99
	bubble.material = look
	_bubbles.process_material = way
	_bubbles.draw_pass_1 = bubble
	_bubbles.amount = 22
	_bubbles.lifetime = 2.4
	_bubbles.one_shot = true
	_bubbles.explosiveness = 0.72
	_bubbles.local_coords = false
	_bubbles.emitting = false
	_bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bubbles)


## In and out again without a jump.
static func _fading() -> GradientTexture1D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var picture := GradientTexture1D.new()
	picture.gradient = ramp
	return picture
