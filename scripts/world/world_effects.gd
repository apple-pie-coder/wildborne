class_name WorldEffects
extends Node3D
## Short-lived effects: wood chips, leaves and falling trees.

const FALL_SECONDS := 1.75

@export var chips: GPUParticles3D
@export var leaves: GPUParticles3D
@export var shards: GPUParticles3D
@export var blood: GPUParticles3D


func show_hit(resource: PlacedResource, towards: Vector3) -> void:
	var burst := chips if resource.definition.falls_over else (shards if resource.definition.collides_as_mesh else leaves)
	var side := towards - resource.transform.origin
	side.y = 0.0
	burst.global_position = resource.focus_point() + side.normalized() * maxf(resource.definition.collider_radius, resource.bulk())
	burst.restart()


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
