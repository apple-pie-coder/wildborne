class_name Raft
extends Station
## A raft on the water. It lies still at its anchor or its rope until somebody paddles it.
## Its bow looks to -Z, and the water is at its own height 0.

## Width and length of the trunks, and how high one stands on the deck.
const SIZE := Vector2(2.5, 3.76)
const DECK := 0.235
## The trunks need this much water below them.
const DRAUGHT := 0.24
## Whoever stands on it needs this much room above the deck.
const HEADROOM := 1.8
## Where one stands to paddle, close to the left side, and where the crate is.
const PLACE := Vector3(-0.74, DECK, 0.45)
const CRATE := Vector3(0.0, 0.52, -0.98)
## Where the feet go that come aboard: clear of the crate, and not at the very edge.
const DECK_ROOM := Rect2(-0.8, -0.45, 1.6, 1.75)
## Ends of the cross beams, for the rope to a jetty, and how long that is.
const BEAM_ENDS: Array[Vector3] = [Vector3(-1.22, 0.16, -1.34), Vector3(1.22, 0.16, -1.34), Vector3(-1.22, 0.16, 1.34), Vector3(1.22, 0.16, 1.34)]
const ROPE := 3.4
## Which ways it slips along a shore that it runs into.
const SLIPS: PackedFloat32Array = [0.0, 0.5, -0.5, 1.05, -1.05]
## How it rides on the swell: metres up and down, and radians to the sides.
const HEAVE := 0.012
const SWAY := 0.009

var world: GameWorld
## Wind makes the water rougher, 0 to 1.
var wind: float = 0.0
## Somebody paddles it.
var is_steered: bool = false

var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rope: MeshInstance3D
var _time: float = 0.0


func setup(p_state: StationState, warmth: float = 0.56) -> void:
	super(p_state, warmth)
	# It moves, and whoever stands on it with it.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shape_query.shape = _room_shape()
	_shape_query.collision_mask = GameLayers.SCENERY
	_shape_query.exclude = [get_rid()]
	_time = fposmod(global_position.x * 0.37 + global_position.z * 0.61, TAU)
	reset_physics_interpolation()


## The trunks and everybody on them.
static func _room_shape() -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE.x, DECK + HEADROOM, SIZE.y)
	return box


## Why a raft cannot lie here, or nothing.
static func problem_at(p_world: GameWorld, at: Transform3D) -> String:
	if p_world.is_underground(at.origin):
		return "Not inside a cave"
	if not _has_water(p_world, at):
		return "It needs deeper water, about up to the knee"
	if is_iced_in(p_world, at.origin):
		return "The water is frozen"
	return ""


## Ice all around holds it fast.
static func is_iced_in(p_world: GameWorld, at: Vector3) -> bool:
	return p_world.ice.thickness_at(at.x, at.z) >= Ice.SKIN


## Whether there is enough water under all of it.
static func _has_water(p_world: GameWorld, at: Transform3D) -> bool:
	var level := p_world.water_level_at(at.origin.x, at.origin.z)
	var half := SIZE * 0.5
	for z: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for x: float in [-1.0, 0.0, 1.0]:
			var spot := at * Vector3(half.x * x, 0.0, half.y * z)
			if level - p_world.height_at(spot.x, spot.z) < DRAUGHT:
				return false
	return absf(at.origin.x) < p_world.sampler.half_size - 8.0 and absf(at.origin.z) < p_world.sampler.half_size - 8.0


## Whether it could lie there: enough water, and nothing solid in the way.
func fits(at: Transform3D) -> bool:
	if not _has_water(world, at):
		return false
	_shape_query.transform = at.translated_local(Vector3.UP * ((DECK + HEADROOM) * 0.5 - 0.1))
	return get_world_3d().direct_space_state.intersect_shape(_shape_query, 1).is_empty()


## Moves it over the water and turns it, as far as there is room. A shore makes it slip along.
## Returns how much of the way it got, 0 to 1.
func glide(by: Vector3, turn: float) -> float:
	if is_iced_in(world, global_position):
		return 0.0
	var turned := global_transform
	turned.basis = Basis(Vector3.UP, rotation.y + turn)
	if not is_zero_approx(turn) and not fits(turned):
		turned.basis = global_basis
	for slip in SLIPS:
		if by.length_squared() < 0.0000001:
			break
		var way := by.rotated(Vector3.UP, slip) * cos(slip)
		if fits(turned.translated(way)):
			_float_to(turned.translated(way))
			return cos(slip)
	_float_to(turned)
	return 0.0


func _float_to(at: Transform3D) -> void:
	# Rivers fall, and so does what swims on them.
	at.origin.y = lerpf(at.origin.y, world.water_level_at(at.origin.x, at.origin.z), 0.2)
	global_transform = at


## Whether these feet stand on it.
func carries(feet: Vector3) -> bool:
	var local := to_local(feet)
	return absf(local.x) < SIZE.x * 0.5 + 0.15 and absf(local.z) < SIZE.y * 0.5 + 0.15 and local.y > 0.02 and local.y < 1.2


func gap_to(at: Vector3) -> float:
	return at.distance_to(nearest_to(at))


## The point of its deck that is closest to somebody.
func nearest_to(at: Vector3) -> Vector3:
	var local := to_local(at)
	return to_global(Vector3(clampf(local.x, -SIZE.x * 0.5, SIZE.x * 0.5), DECK, clampf(local.z, -SIZE.y * 0.5, SIZE.y * 0.5)))


## Where somebody who comes from there gets to stand.
func boarding_spot(from: Vector3) -> Vector3:
	var local := to_local(from)
	return to_global(Vector3(clampf(local.x, DECK_ROOM.position.x, DECK_ROOM.end.x), DECK, clampf(local.z, DECK_ROOM.position.y, DECK_ROOM.end.y)))


## A point in the water beside it, for what falls overboard.
func beside(at: Vector3) -> Vector3:
	var local := to_local(at)
	var side := -1.0 if local.x < 0.0 else 1.0
	return to_global(Vector3(side * (SIZE.x * 0.5 + 0.3), 0.0, clampf(local.z, -SIZE.y * 0.4, SIZE.y * 0.4)))


func focus_point() -> Vector3:
	return to_global(CRATE)


## Ties it to a post. INF takes the rope away.
func tie_to(post: Vector3) -> void:
	if _rope != null:
		_rope.queue_free()
		_rope = null
	if not post.is_finite():
		return
	var from := to_global(BEAM_ENDS[0])
	for end in BEAM_ENDS:
		if to_global(end).distance_to(post) < from.distance_to(post):
			from = to_global(end)
	if from.distance_to(post) > ROPE or DisplayServer.get_name() == "headless":
		return
	_rope = MeshInstance3D.new()
	_rope.mesh = _rope_between(Vector3.ZERO, to_local(post) - to_local(from))
	_rope.position = to_local(from)
	_rope.visibility_range_end = SEEN_TO
	add_child(_rope)


func is_tied() -> bool:
	return _rope != null


## A rope that sags, with a turn around each end.
static func _rope_between(from: Vector3, to: Vector3) -> Mesh:
	const SIDES := 6
	const PIECES := 14
	const THICK := 0.015
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sag := 0.10 + from.distance_to(to) * 0.08
	var way := (to - from).normalized()
	var across := way.cross(Vector3.UP).normalized() if absf(way.y) < 0.98 else Vector3.RIGHT
	for i in PIECES + 1:
		var share := float(i) / PIECES
		var at := from.lerp(to, share) - Vector3.UP * sag * 4.0 * share * (1.0 - share)
		for k in SIDES:
			var out := across.rotated(way, TAU * k / SIDES)
			tool.set_normal(out)
			tool.set_uv(Vector2(float(k) / SIDES, share))
			tool.add_vertex(at + out * THICK)
	for i in PIECES:
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			for corner: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
				tool.add_index(corner)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.45, 0.38, 0.26)
	look.roughness = 0.95
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(look)
	return tool.commit()


## The water never lies quite still.
func _process(delta: float) -> void:
	_time += delta
	var rough := 0.6 + wind * 1.6
	var look := state.definition.visual.local_transform()
	look.origin.y += sin(_time * 1.35) * HEAVE * rough
	look.basis = Basis(Vector3.RIGHT, sin(_time * 1.1 + 0.8) * SWAY * 0.6 * rough) * Basis(Vector3.BACK, sin(_time * 0.9) * SWAY * rough) * look.basis
	_model.transform = look
