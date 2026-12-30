class_name WorldEffects
extends Node3D
## Short-lived effects: wood chips, leaves, splashes and falling trees.

const FALL_SECONDS := 1.75

@export var chips: GPUParticles3D
@export var leaves: GPUParticles3D
@export var shards: GPUParticles3D
@export var blood: GPUParticles3D

const RING_SECONDS := 1.5
const FOAM := Color(0.86, 0.93, 0.95)
const SOIL := Color(0.105, 0.075, 0.048)
const SPLINTERS := Color(0.68, 0.80, 0.86)

var _drops := GPUParticles3D.new()
var _soil := GPUParticles3D.new()
var _ice := GPUParticles3D.new()
var _ring_mesh: ArrayMesh


func _ready() -> void:
	_make_drops()
	_make_soil()
	_make_ice()
	_ring_mesh = _ring()


func show_hit(resource: PlacedResource, towards: Vector3) -> void:
	var burst := chips if resource.definition.falls_over else (shards if resource.definition.collides_as_mesh else leaves)
	var side := towards - resource.transform.origin
	side.y = 0.0
	burst.global_position = resource.focus_point() + side.normalized() * maxf(resource.definition.collider_radius, resource.bulk())
	burst.restart()


## Where a paddle goes in: a few drops, and a ring that runs out over the water.
func show_splash(at: Vector3) -> void:
	_drops.global_position = at
	_drops.restart()
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.render_priority = 1
	ring.material_override = look
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = at + Vector3.UP * 0.02
	ring.scale = Vector3.ONE * 0.18
	var tween := create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3.ONE * 1.1, RING_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(look, "albedo_color:a", 0.0, RING_SECONDS).from(0.5)
	tween.chain().tween_callback(ring.queue_free)


## Crumbs that fly off a spade.
func show_soil(at: Vector3) -> void:
	(_soil.draw_pass_1.surface_get_material(0) as StandardMaterial3D).albedo_color = SOIL
	_soil.global_position = at + Vector3.UP * 0.12
	_soil.restart()


## Splinters of ice under a pickaxe.
func show_ice(at: Vector3) -> void:
	_ice.global_position = at + Vector3.UP * 0.05
	_ice.restart()


func _make_ice() -> void:
	var way := _soil.process_material.duplicate() as ParticleProcessMaterial
	way.scale_min = 0.25
	way.scale_max = 1.3
	var chip := PrismMesh.new()
	chip.size = Vector3(0.030, 0.034, 0.012)
	var look := StandardMaterial3D.new()
	look.albedo_color = SPLINTERS
	look.roughness = 0.25
	# Whoever breaks in has them right before the eyes.
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	look.distance_fade_min_distance = 0.35
	look.distance_fade_max_distance = 0.9
	chip.material = look
	_ice.process_material = way
	_ice.draw_pass_1 = chip
	_ice.amount = 40
	_ice.lifetime = _soil.lifetime
	_ice.one_shot = true
	_ice.explosiveness = 0.92
	_ice.emitting = false
	add_child(_ice)


func _make_soil() -> void:
	var way := ParticleProcessMaterial.new()
	way.direction = Vector3.UP
	way.spread = 55.0
	way.initial_velocity_min = 1.0
	way.initial_velocity_max = 2.9
	way.gravity = Vector3(0.0, -9.8, 0.0)
	way.angle_min = -180.0
	way.angle_max = 180.0
	way.scale_min = 0.35
	way.scale_max = 1.4
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 0.22
	var crumb := BoxMesh.new()
	crumb.size = Vector3(0.035, 0.028, 0.032)
	var look := StandardMaterial3D.new()
	look.albedo_color = SOIL
	look.roughness = 1.0
	crumb.material = look
	_soil.process_material = way
	_soil.draw_pass_1 = crumb
	_soil.amount = 44
	_soil.lifetime = 0.62
	_soil.one_shot = true
	_soil.explosiveness = 0.92
	_soil.emitting = false
	_soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_soil)


func _make_drops() -> void:
	var way := ParticleProcessMaterial.new()
	way.direction = Vector3.UP
	way.spread = 48.0
	way.initial_velocity_min = 0.7
	way.initial_velocity_max = 1.9
	way.gravity = Vector3(0.0, -9.8, 0.0)
	way.scale_min = 0.4
	way.scale_max = 1.0
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 0.07
	var drop := QuadMesh.new()
	drop.size = Vector2(0.026, 0.026)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(FOAM, 0.8)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.render_priority = 1
	look.albedo_texture = _round_drop()
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.4
	look.distance_fade_max_distance = 1.1
	drop.material = look
	_drops.process_material = way
	_drops.draw_pass_1 = drop
	_drops.amount = 18
	_drops.lifetime = 0.42
	_drops.one_shot = true
	_drops.explosiveness = 0.95
	_drops.emitting = false
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drops)


static func _round_drop() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_offset(0, 0.45)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fade.set_offset(1, 0.95)
	var picture := GradientTexture2D.new()
	picture.gradient = fade
	picture.width = 32
	picture.height = 32
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)
	return picture


## A flat ring of one metre that fades to both sides.
static func _ring() -> ArrayMesh:
	const PIECES := 28
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PIECES + 1:
		var out := Vector3(cos(TAU * i / PIECES), 0.0, sin(TAU * i / PIECES))
		for k in 3:
			tool.set_normal(Vector3.UP)
			tool.set_color(Color(FOAM, 1.0 if k == 1 else 0.0))
			tool.add_vertex(out * (0.86 + 0.07 * k))
	for i in PIECES:
		for k in 2:
			var a := i * 3 + k
			for corner: int in [a, a + 1, a + 3, a + 1, a + 4, a + 3]:
				tool.add_index(corner)
	return tool.commit()


func show_wound(at: Vector3) -> void:
	blood.global_position = at
	blood.restart()


## The tree tips away from the player, lands and then sinks into the undergrowth.
func fell(resource: PlacedResource, from: Vector3) -> void:
	var source := resource.definition.variants[resource.variant].near
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = resource.transform.origin + Vector3.UP * 0.4 * resource.scale
	var model := MeshInstance3D.new()
	model.mesh = source.get_mesh()
	pivot.add_child(model)
	model.global_transform = resource.transform * source.local_transform()
	var away := resource.transform.origin - from
	var axis := Vector3.UP.cross(Vector3(away.x, 0.0, away.z)).normalized()
	if axis.length() < 0.5:
		axis = Vector3.RIGHT
	var tween := create_tween()
	tween.tween_method(func(angle: float) -> void: pivot.basis = Basis(axis, angle), 0.0, deg_to_rad(86.0), FALL_SECONDS) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tween.tween_method(func(angle: float) -> void: pivot.basis = Basis(axis, angle), deg_to_rad(86.0), deg_to_rad(83.5), 0.14)
	tween.tween_method(func(angle: float) -> void: pivot.basis = Basis(axis, angle), deg_to_rad(83.5), deg_to_rad(87.0), 0.20)
	tween.tween_interval(3.0)
	tween.tween_property(pivot, "position:y", pivot.position.y - 3.5, 3.0).set_ease(Tween.EASE_IN)
	tween.tween_callback(pivot.queue_free)
