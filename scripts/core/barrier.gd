class_name Barrier
extends RefCounted
## Outlines that only the player's body meets, over things that are lower than a jump: a
## chest, a well, a fire. Nobody runs over them or stands on them, while arrows, the camera
## and whoever aims at something still pass above.

## Higher than the feet get in a jump, with room for uneven ground.
const RIM := 1.15
## So steep that whoever drops onto it from a roof slides off.
const STEEPNESS := 1.8


## `top` is how high the thing itself is.
static func over_box(size: Vector2, top: float = 0.0) -> ConvexPolygonShape3D:
	var half := size * 0.5
	return _over(PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]), half, top)


static func over_round(radius: float, top: float = 0.0) -> ConvexPolygonShape3D:
	var ring := PackedVector2Array()
	for i in 14:
		ring.append(Vector2.from_angle(i * TAU / 14.0) * radius)
	return _over(ring, Vector2.ONE * radius, top)


## Straight walls with a steep ridge above, standing on the ground.
static func _over(ring: PackedVector2Array, half: Vector2, top: float) -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	var rim := maxf(RIM, top + 0.05)
	for spot in ring:
		points.append(Vector3(spot.x, 0.0, spot.y))
		points.append(Vector3(spot.x, rim, spot.y))
	var narrow := minf(half.x, half.y)
	for side: float in [-1.0, 1.0]:
		points.append(Vector3((half.x - narrow) * side, rim + narrow * STEEPNESS, (half.y - narrow) * side))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape


static func body() -> StaticBody3D:
	var made := StaticBody3D.new()
	made.collision_layer = GameLayers.BARRIER
	made.collision_mask = 0
	return made
