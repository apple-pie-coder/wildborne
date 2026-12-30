class_name DigPreview
extends Node3D
## Shows on the ground what the spade will do: where soil is cut away, where it is filled up,
## and how high it all comes to lie.

const CUT := Color(0.95, 0.62, 0.22)
const FILL := Color(0.52, 0.78, 0.42)
const SAME := Color(0.92, 0.90, 0.82)
const BLOCKED := Color(0.75, 0.14, 0.08)
const SHOWN := 0.34
## Ground that is right already is only hinted at.
const HINTED := 0.07
## Above the ground, so that it does not flicker.
const LIFT := 0.035

@export var player: Player

var _shape := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()
var _look := StandardMaterial3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_look.vertex_color_use_as_albedo = true
	_look.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shape.mesh = _mesh
	_shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shape)
	player.digger.view_changed.connect(_refresh)


func _refresh() -> void:
	_mesh.clear_surfaces()
	var plan := player.digger.plan
	if plan == null:
		return
	var side := ceili(Levelling.REACH) + 1
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _look)
	var lines: Array[Array] = []
	for dz in range(-side, side + 1):
		for dx in range(-side, side + 1):
			var corner := plan.centre + Vector2i(dx, dz)
			if dx < side and dz < side:
				for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					_add(plan, corner + step, 1.0)
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				lines.append([corner, corner + step])
	_mesh.surface_end()
	# The one-metre grid the ground is made of, and pegs up to where it will be.
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _look)
	for line in lines:
		_add(plan, line[0], 1.6)
		_add(plan, line[1], 1.6)
	for point in plan.points:
		if plan.goals[point] > plan.now[point]:
			_mesh.surface_set_color(Color(FILL, 0.8))
			_mesh.surface_add_vertex(Vector3(point.x, plan.now[point], point.y))
			_mesh.surface_set_color(Color(FILL, 0.8))
			_mesh.surface_add_vertex(Vector3(point.x, plan.goals[point] + LIFT, point.y))
	_mesh.surface_end()


## One corner. What will be cut away is shown on the ground as it is, what will be filled up as
## it is going to lie.
func _add(plan: Levelling, point: Vector2i, strength: float) -> void:
	var here: float = plan.now[point] if plan.now.has(point) else player.world.height_at(point.x, point.y)
	var goal: float = plan.goals.get(point, here)
	var change := goal - here
	var colour := Color(BLOCKED, SHOWN)
	if not plan.points.is_empty():
		var share := clampf(absf(change) / 0.2, 0.0, 1.0)
		colour = Color(SAME, HINTED).lerp(Color(CUT if change < 0.0 else FILL, SHOWN), share)
	colour.a *= strength * (1.0 - smoothstep(Levelling.REACH - 0.4, Levelling.REACH + 0.6, Vector2(point - plan.centre).length()))
	_mesh.surface_set_color(colour)
	_mesh.surface_add_vertex(Vector3(point.x, maxf(goal, here) + LIFT, point.y))
