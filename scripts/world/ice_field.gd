class_name IceField
extends Node3D
## The ice around the player as something to stand on, to fall through and to look at. How
## thick it is where is a matter for Ice.

## Thin ice gives way under the player.
signal cracked(at: Vector3, strain: float)
signal broke(at: Vector3)

## The body reaches this far around the player, in metres and whole cells.
const REACH := 8
## Cells at a hole are cut this fine.
const PARTS := 4
const MOVES_AFTER := 2.5
## Seconds that ice lasts which just does not carry somebody.
const LASTS := 1.7
const BREAK_RADIUS := 0.85
const THICK := 0.12
## Holes are drawn this near.
const SEEN_TO := 70.0

## Metres of ice under the feet, zero where there is none.
var under_feet: float = 0.0
## How far it has given in, 0 to 1.
var strain: float = 0.0

var _world: GameWorld
var _player: Player
var _body := StaticBody3D.new()
var _shape := CollisionShape3D.new()
var _faces := ConcavePolygonShape3D.new()
var _centre := Vector3(INF, 0.0, INF)
var _hour: int = -1
var _views: Dictionary[Ice.Hole, Node3D] = {}
var _cracks: MeshInstance3D
var _next_crack: float = 0.0


func setup(world: GameWorld, player: Player) -> void:
	_world = world
	_player = player
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_faces.backface_collision = true
	_body.collision_layer = GameLayers.SCENERY
	_body.collision_mask = 0
	_body.set_meta(&"is_ice", true)
	_shape.shape = _faces
	_shape.disabled = true
	_body.add_child(_shape)
	add_child(_body)
	world.ice.changed.connect(_on_changed)
	_on_changed()


## Before the player moves.
func _physics_process(delta: float) -> void:
	if _world == null:
		return
	var hour := floori(_world.clock.total_minutes / WorldClock.MINUTES_PER_HOUR)
	var at := _player.global_position
	if hour != _hour:
		_hour = hour
		_world.ice.advance()
		_centre = Vector3(INF, 0.0, INF)
	if Vector2(at.x - _centre.x, at.z - _centre.z).length() > MOVES_AFTER:
		rebuild(at)
	_bear(delta)


## Makes the ice around a point solid.
func rebuild(at: Vector3) -> void:
	_centre = at
	var faces := _measure(at) if _world.ice.is_about() else PackedVector3Array()
	_shape.set_deferred(&"disabled", faces.is_empty())
	if faces.is_empty():
		return
	_faces.set_faces(faces)
	_shape.disabled = false


func _measure(at: Vector3) -> PackedVector3Array:
	var ice := _world.ice
	var corner := Vector2(floorf(at.x) - REACH, floorf(at.z) - REACH)
	var side := REACH * 2 + 1
	# Height of the top at each corner of a cell, or INF where nothing holds.
	var tops := PackedFloat32Array()
	tops.resize(side * side)
	var is_any := false
	for i in side * side:
		var x := corner.x + i % side
		var z := corner.y + floorf(float(i) / side)
		var level := _world.water_level_at(x, z)
		tops[i] = level + Ice.TOP if ice.thickness_of(x, z, level) >= Ice.SKIN else INF
		is_any = is_any or is_finite(tops[i])
	var faces := PackedVector3Array()
	if not is_any:
		return faces
	var near := ice.holes.filter(func(hole: Ice.Hole) -> bool: return hole.at.distance_to(Vector2(at.x, at.z)) < REACH * 1.5 + hole.radius)
	for row in side - 1:
		for column in side - 1:
			var i := row * side + column
			var heights: Array[float] = [tops[i], tops[i + 1], tops[i + side], tops[i + side + 1]]
			var known := heights.filter(func(top: float) -> bool: return is_finite(top))
			if known.is_empty():
				continue
			# The shore goes through a cell: under the ground it does no harm.
			for k in 4:
				if not is_finite(heights[k]):
					heights[k] = known[0]
			var from := corner + Vector2(column, row)
			var middle := from + Vector2(0.5, 0.5)
			if near.any(func(hole: Ice.Hole) -> bool: return hole.at.distance_to(middle) < hole.radius + 0.75):
				for part in PARTS * PARTS:
					var u := float(part % PARTS) / PARTS
					var v := floorf(float(part) / PARTS) / PARTS
					var step := 1.0 / PARTS
					var piece := from + Vector2(u + step * 0.5, v + step * 0.5)
					if ice.hole_at(piece.x, piece.y) == null:
						_add_cell(faces, from + Vector2(u, v), step, lerpf(lerpf(heights[0], heights[1], u), lerpf(heights[2], heights[3], u), v))
			else:
				_add_quad(faces, from, 1.0, heights)
	return faces


static func _add_cell(faces: PackedVector3Array, from: Vector2, size: float, top: float) -> void:
	_add_quad(faces, from, size, [top, top, top, top])


static func _add_quad(faces: PackedVector3Array, from: Vector2, size: float, tops: Array[float]) -> void:
	var a := Vector3(from.x, tops[0], from.y)
	var b := Vector3(from.x + size, tops[1], from.y)
	var c := Vector3(from.x, tops[2], from.y + size)
	var d := Vector3(from.x + size, tops[3], from.y + size)
	faces.append_array([a, b, c, b, d, c])


## What stands on it at this moment, and whether it holds.
func _bear(delta: float) -> void:
	under_feet = 0.0
	if not _world.ice.is_about() or _player.mode != PlayerMovement.Mode.GROUND or _player.can_fly or _player.is_asleep:
		_relax(delta)
		return
	var at := _player.global_position
	var level := _world.water_level_at(at.x, at.z)
	if absf(at.y - level - Ice.TOP) > 0.2:
		_relax(delta)
		return
	var thick := _world.ice.thickness_at(at.x, at.z)
	if thick < Ice.SKIN:
		_relax(delta)
		return
	under_feet = thick
	var weight := Ice.PERSON_KG + _player.burden_kg()
	if _player.rider.is_riding():
		weight += PlayerRider.HORSE_KG
	var needs := Ice.needed(weight)
	if thick >= needs * 1.4:
		_relax(delta)
		return
	_next_crack -= delta
	if thick < needs:
		strain += delta / LASTS * clampf(needs / thick, 1.0, 2.5)
	else:
		strain = move_toward(strain, 0.35, delta * 0.3)
	if _next_crack <= 0.0 and (thick < needs or Vector2(_player.velocity.x, _player.velocity.z).length() > 0.4):
		_next_crack = 0.7 if thick < needs else 3.5
		cracked.emit(at, strain)
		_show_cracks(Vector3(at.x, level + Ice.TOP + 0.004, at.z))
	if strain >= 1.0:
		strain = 0.0
		_break_at(at)


func _break_at(at: Vector3) -> void:
	_player.rider.stop()
	if _cracks != null:
		_cracks.visible = false
	_world.ice.open(Vector2(at.x, at.z), BREAK_RADIUS)
	broke.emit(at)


func _relax(delta: float) -> void:
	strain = maxf(strain - delta * 0.25, 0.0)


func _on_changed() -> void:
	if _player != null and _centre.x < INF:
		rebuild(_player.global_position)
	for hole: Ice.Hole in _views.keys():
		if not _world.ice.holes.has(hole):
			_views[hole].queue_free()
			_views.erase(hole)
	if DisplayServer.get_name() == "headless":
		return
	for hole in _world.ice.holes:
		if not _views.has(hole):
			_views[hole] = HoleView.new()
			add_child(_views[hole])
		(_views[hole] as HoleView).show_hole(hole, _world.water_level_at(hole.at.x, hole.at.y))


func _show_cracks(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _cracks == null:
		_cracks = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 4.0
		_cracks.mesh = plane
		_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/ice_cracks.gdshader")
		_cracks.material_override = look
		add_child(_cracks)
	if _cracks.global_position.distance_to(at) > 0.8:
		_cracks.global_position = at
		_cracks.rotation.y = randf() * TAU
	(_cracks.material_override as ShaderMaterial).set_shader_parameter(&"amount", clampf(0.35 + strain * 0.65, 0.0, 1.0))
	_cracks.visible = true
	var tween := _cracks.create_tween()
	tween.tween_interval(6.0)
	tween.tween_callback(func() -> void: _cracks.visible = false)


## Dark water with a broken rim and a few loose pieces that float in it.
class HoleView:
	extends Node3D
	const SIDES := 22
	const LOOK := preload("res://materials/broken_ice.tres")

	func show_hole(hole: Ice.Hole, level: float) -> void:
		LOOK.set_shader_parameter(&"ripples", preload("res://materials/water.tres").get_shader_parameter(&"ripples"))
		for child in get_children():
			child.queue_free()
		position = Vector3(hole.at.x, level, hole.at.y)
		var random := RandomNumberGenerator.new()
		random.seed = hash(hole.at)
		var rim := PackedVector2Array()
		for i in SIDES:
			rim.append(Vector2.from_angle(TAU * i / SIDES) * hole.radius * random.randf_range(0.93, 1.12))
		_add(_disc(rim, Ice.TOP + 0.003), preload("res://materials/ice_water.tres"))
		_add(_edge(rim), LOOK)
		for i in clampi(roundi(hole.radius * 6.0), 2, 8):
			var piece := PackedVector2Array()
			var size := random.randf_range(0.07, 0.17) * minf(hole.radius * 1.6, 1.2)
			for k in 5:
				piece.append(Vector2.from_angle(TAU * k / 5.0 + random.randf() * 0.6) * size * random.randf_range(0.75, 1.2))
			var body := _add(_slab(piece, 0.035), LOOK)
			var out := Vector2.from_angle(random.randf() * TAU) * hole.radius * sqrt(random.randf()) * 0.75
			body.position = Vector3(out.x, Ice.TOP + 0.012, out.y)
			body.rotation = Vector3(random.randf_range(-0.08, 0.08), random.randf() * TAU, random.randf_range(-0.08, 0.08))

	func _add(mesh: Mesh, look: Material) -> MeshInstance3D:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = look
		part.visibility_range_end = SEEN_TO
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		return part

	static func _disc(rim: PackedVector2Array, height: float) -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in rim.size():
			var next := rim[(i + 1) % rim.size()]
			for at: Vector2 in [Vector2.ZERO, rim[i], next]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(at)
				tool.add_vertex(Vector3(at.x, height, at.y))
		return tool.commit()

	## The broken side of the ice, seen above the water, and a pale line around it.
	static func _edge(rim: PackedVector2Array) -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in rim.size():
			var a := rim[i]
			var b := rim[(i + 1) % rim.size()]
			for strip: Array in [[1.0, Ice.TOP - 0.02, 1.02, Ice.TOP + 0.010, 1.0, 1.0], [1.02, Ice.TOP + 0.010, 1.10, Ice.TOP + 0.014, 1.0, 0.8], [1.10, Ice.TOP + 0.014, 1.34, Ice.TOP + 0.004, 0.8, 0.0]]:
				var one := Vector3(a.x * strip[0], strip[1], a.y * strip[0])
				var two := Vector3(b.x * strip[0], strip[1], b.y * strip[0])
				var three := Vector3(a.x * strip[2], strip[3], a.y * strip[2])
				var four := Vector3(b.x * strip[2], strip[3], b.y * strip[2])
				for at: Vector3 in [one, three, two, two, three, four]:
					tool.set_normal(Vector3.UP if strip[0] > 1.0 else Vector3(-at.x, 0.0, -at.z).normalized())
					tool.set_color(Color(1.0, 1.0, 1.0, strip[4] if at == one or at == two else strip[5]))
					tool.set_uv(Vector2(at.x, at.z))
					tool.add_vertex(at)
		return tool.commit()

	static func _slab(outline: PackedVector2Array, thick: float) -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		tool.set_color(Color.WHITE)
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			for at: Vector3 in [Vector3(0, thick, 0), Vector3(a.x, thick, a.y), Vector3(b.x, thick, b.y), Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(a.x, thick, a.y), Vector3(a.x, thick, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, thick, b.y)]:
				tool.set_uv(Vector2(at.x, at.z))
				tool.add_vertex(at)
		tool.generate_normals()
		return tool.commit()
