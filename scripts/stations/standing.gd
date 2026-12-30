class_name Standing
extends StaticBody3D
## Something solid that the player set up: a station that works, or the site where one is
## still being built. Knows its outline, so that people, animals and houses keep off it.

const SEEN_TO := 120.0

var definition: StationDefinition


## How far somebody is from it.
func gap_to(at: Vector3) -> float:
	return global_position.distance_to(at)


func focus_point() -> Vector3:
	return global_position + Vector3.UP * maxf(definition.collider_height * 0.6, 0.2)


## The spot on its outline that is nearest to somebody, at the height of its foot.
func nearest_to(at: Vector3) -> Vector3:
	var local := global_transform.affine_inverse() * at
	if definition.collider_box == Vector3.ZERO:
		var out := Vector2(local.x, local.z).limit_length(definition.collider_radius)
		return global_transform * Vector3(out.x, 0.0, out.y)
	var half := definition.footprint() * 0.5
	return global_transform * Vector3(clampf(local.x, -half.x, half.x), 0.0, clampf(local.z, -half.y, half.y))


## Metres between somebody's middle and its outline. Zero for whoever stands in it.
func outline_gap(at: Vector3) -> float:
	var side := nearest_to(at)
	return Vector2(side.x - at.x, side.z - at.z).length()


## The space it takes up, as circles for animals to go round: x and z of the middle, and the
## radius. Something long is a row of them.
func rounds() -> PackedVector3Array:
	if definition.hangs_on_wall:
		return PackedVector3Array()
	var size := definition.footprint()
	var narrow := minf(size.x, size.y)
	var rest := maxf(size.x, size.y) - narrow
	var many := ceili(rest / maxf(narrow, 0.3)) + 1
	var found := PackedVector3Array()
	for i in many:
		var along := 0.0 if many == 1 else (float(i) / (many - 1) - 0.5) * rest
		var at := global_transform * (Vector3(along, 0.0, 0.0) if size.x > size.y else Vector3(0.0, 0.0, along))
		found.append(Vector3(at.x, at.z, narrow * 0.5))
	return found


## Everything one bumps into.
func _make_solid() -> void:
	collision_layer = GameLayers.SCENERY
	collision_mask = 0
	# What hangs on a wall is in nobody's way.
	if not definition.hangs_on_wall and not definition.spans_water:
		var shape := CollisionShape3D.new()
		shape.shape = definition.make_shape()
		shape.position.y = definition.solid_height() * 0.5
		add_child(shape)
	for i in range(0, definition.solids.size(), 2):
		var side := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = definition.solids[i + 1]
		side.shape = box
		side.position = definition.solids[i]
		add_child(side)
	if definition.stands_in_the_way():
		var barrier := Barrier.body()
		var outline := CollisionShape3D.new()
		outline.shape = Barrier.over_box(definition.footprint(), definition.top()) if definition.collider_box != Vector3.ZERO else Barrier.over_round(definition.collider_radius, definition.top())
		barrier.add_child(outline)
		add_child(barrier)
