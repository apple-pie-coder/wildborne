class_name Reins
extends MeshInstance3D
## The two ropes between the halter of a horse and the hands of whoever sits on it. Both ends
## move with every frame, so they are drawn anew each time.

const THICK := 0.0075
const STEPS := 10
const SIDES := 5

var _strands := ImmediateMesh.new()


func _init() -> void:
	mesh = _strands
	top_level = true
	visible = false
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.40, 0.31, 0.17)
	rope.roughness = 0.95
	material_override = rope


## Each from its ring to its hand, `out` to the side of the neck and hanging a little.
func between(rings: PackedVector3Array, hands: PackedVector3Array, out: Vector3) -> void:
	_strands.clear_surfaces()
	global_transform = Transform3D(Basis.IDENTITY, rings[0])
	_strands.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 2:
		var side := out if i == 0 else -out
		var slack := (rings[i] + hands[i]) * 0.5 + side * 0.36 - Vector3.UP * 0.10
		var ring := PackedVector3Array()
		var ways := PackedVector3Array()
		for step in STEPS + 1:
			var share := step / float(STEPS)
			var at := rings[i].lerp(slack, share).lerp(slack.lerp(hands[i], share), share) - rings[0]
			var way := (slack.lerp(hands[i], share) - rings[i].lerp(slack, share)).normalized()
			var up := way.cross(side).normalized()
			var next := PackedVector3Array()
			var facing := PackedVector3Array()
			for corner in SIDES + 1:
				var turned := up.rotated(way, corner * TAU / SIDES)
				next.append(at + turned * THICK)
				facing.append(turned)
			if step > 0:
				for corner in SIDES:
					for which: Array in [[ring, ways, 0], [next, facing, 0], [next, facing, 1], [ring, ways, 0], [next, facing, 1], [ring, ways, 1]]:
						_strands.surface_set_normal((which[1] as PackedVector3Array)[corner + which[2]])
						_strands.surface_add_vertex((which[0] as PackedVector3Array)[corner + which[2]])
			ring = next
			ways = facing
	_strands.surface_end()
