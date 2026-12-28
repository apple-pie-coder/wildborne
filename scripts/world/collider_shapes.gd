class_name ColliderShapes
extends RefCounted
## Shares collision shapes between resources of about the same size.

const SCALE_STEP := 0.05

var _shapes: Dictionary[String, Shape3D] = {}
## Hull corners at scale 1. Finding them is slow, so it happens once per model.
var _hulls: Dictionary[ResourceVariant, PackedVector3Array] = {}


## Called while loading, so that no hull has to be worked out during play.
func prepare(definition: ResourceDefinition) -> void:
	if definition.collides_as_mesh:
		for variant in definition.variants:
			_hull(variant)


func shape_for(resource: PlacedResource) -> Shape3D:
	var definition := resource.definition
	var size := snappedf(resource.scale, SCALE_STEP)
	var key := "%s/%d/%.2f" % [definition.id, resource.variant if definition.collides_as_mesh else 0, size]
	if not _shapes.has(key):
		_shapes[key] = _convex(resource.definition.variants[resource.variant], size) if definition.collides_as_mesh else _cylinder(definition, size)
	return _shapes[key]


func offset_for(resource: PlacedResource) -> Vector3:
	return Vector3.ZERO if resource.definition.collides_as_mesh \
		else Vector3.UP * resource.definition.collider_height * 0.5 * resource.scale


func _cylinder(definition: ResourceDefinition, size: float) -> Shape3D:
	var shape := CylinderShape3D.new()
	shape.radius = definition.collider_radius * size
	shape.height = definition.collider_height * size
	return shape


func _convex(variant: ResourceVariant, size: float) -> Shape3D:
	var shape := ConvexPolygonShape3D.new()
	shape.points = Transform3D(Basis.from_scale(Vector3.ONE * size)) * _hull(variant)
	return shape


func _hull(variant: ResourceVariant) -> PackedVector3Array:
	if not _hulls.has(variant):
		var shape := variant.near.get_mesh().create_convex_shape(true, true) as ConvexPolygonShape3D
		_hulls[variant] = variant.near.local_transform() * shape.points
	return _hulls[variant]
