class_name StationField
extends Node3D
## All stations the player built. They keep working while the player is away, because
## they follow the clock and not the player.

signal work_finished(station: Station, recipe: RecipeDefinition)
signal went_out(station: Station)
## The player took it away again.
signal packed_up(kind: StationDefinition)
## The same, because of rain.
signal rained_out(station: Station)
## Food will burn soon unless somebody takes it off the fire, and then it has.
signal food_at_risk(station: Station)
signal food_burnt(station: Station)

const FOLDER := "res://data/stations"
## How far below water something may stand: not at all.
const DRY := 0.12
## Side of the squares in which grass gives way to a station.
const BARE_SQUARE := 0.27
## How far a well can be dug down, and how far the water of a lake or river reaches underground.
const WELL_DEPTH := 6.0
const WELL_REACH := 70.0
## In-game minutes that count as one piece of time.
const LONGEST_STEP := 12.0
## Water that a fish trap needs.
const TRAP_DEPTH := Vector2(0.12, 1.1)
## Heights over the foot of a wall between which a light hangs, and how much wall it needs.
const LIGHT_HEIGHTS := Vector2(1.15, 1.95)
const LIGHT_NEEDS := 0.24
## Lights are at least this far from each other.
const LIGHT_GAP := 0.5
## How far a wall may be for a light to be hung on it, and for a hearth to move against it.
const WALL_REACH := 2.6
const HEARTH_REACH := 3.0
const HEARTH_ROOM := 0.45
## A chimney ends this far above the roof it goes through.
const CHIMNEY_CLEAR := 0.75
## How far out from the shore a raft is launched.
const LAUNCH_REACH := Vector2(1.7, 7.0)
## How far a net is put out, the depth it hangs in, and the current it stands.
const NET_REACH := Vector2(1.8, 4.8)
const NET_DEPTH := Vector2(1.0, 9.0)
const NET_CURRENT := 1.3
const NETS_APART := 5.0
## Wind from here on presses down what grows in a bed, a gale in little more than an hour.
const FLATTENS_FROM := 0.68
const FLATTENS_PER_HOUR := 0.8
## How far a fence or a wall keeps the wind off, and how much of it.
const LEE := 6.5
const LEE_OF_FENCE := 0.75
const LEE_OF_WALL := 0.95
const SECTORS := 8

var world: GameWorld
var buildings: BuildingField
var book: RecipeBook

var _definitions: Dictionary[StringName, StationDefinition] = {}
var _last_lived: float = 0.0
var _last_minute: float = -1.0
## Share of the sky over each station that is open.
var _open_sky: Dictionary[Station, float] = {}
var _warmth: Dictionary[Station, float] = {}
## Bed to how much of the wind from each side something keeps off, see `lee_at`.
var _lee: Dictionary[Station, PackedFloat32Array] = {}
## How much harm storms do to beds of soil.
var storm_factor: float = 1.0


static func load_definitions() -> Array[StationDefinition]:
	var found: Array[StationDefinition] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			found.append(load(FOLDER.path_join(file)) as StationDefinition)
	return found


func setup(p_world: GameWorld, p_book: RecipeBook, p_buildings: BuildingField) -> void:
	world = p_world
	buildings = p_buildings
	book = p_book
	for definition in load_definitions():
		_definitions[definition.id] = definition
	_remember_time()
	buildings.built.connect(func(_placed: PlacedPart, _at: Vector3) -> void:
		_look_up()
		_tie_rafts())
	buildings.weakened.connect(func(_building: Building) -> void: _look_up())
	buildings.taken_down.connect(func(_fallen: Array[PlacedPart], _at: Vector3) -> void:
		_look_up()
		_tie_rafts())


## Follows the clock, however far it has moved since the last call.
func advance() -> void:
	var minutes := world.clock.total_minutes - _last_minute
	var lived := world.clock.lived_minutes() - _last_lived
	_remember_time()
	for raft in rafts():
		raft.wind = world.weather.now.wind
	if minutes <= 0.0:
		return
	# A long jump is taken in pieces, each with the weather of its time.
	var pieces := ceili(maxf(minutes, lived) / LONGEST_STEP)
	for i in pieces:
		var step := minutes / pieces
		var at := world.clock.total_minutes - minutes + step * (i + 0.5)
		_advance_all(step, world.weather.now if pieces == 1 else world.weather.sky_at(at), at, lived / pieces)


## Roofs have come or gone.
func _look_up() -> void:
	_open_sky.clear()
	_lee.clear()
	for station in all():
		station.stand_outside(open_sky(station) > 0.5)
		station.raise_chimney(chimney_top(station))


## How high above its floor the chimney of a station has to end: clear of every ceiling and
## roof over it.
func chimney_top(station: Station) -> float:
	var definition := station.state.definition
	if definition.chimney == null:
		return 0.0
	var foot := definition.solid_height()
	var most := foot + StationDefinition.CHIMNEY_PIECE
	var flue := station.to_global(Vector3(0.0, foot, definition.chimney_box.z))
	for building in buildings.near(flue, 0.5):
		var over := building.frame.origin.y + building.top_over(building.frame.affine_inverse() * flue)
		most = maxf(most, over - station.global_position.y + CHIMNEY_CLEAR)
	return most


func _remember_time() -> void:
	_last_minute = world.clock.total_minutes
	_last_lived = world.clock.lived_minutes()


func _advance_all(minutes: float, sky: SkyState, at: float, lived: float) -> void:
	for station in all():
		var burned := station.state.is_lit
		var fuel := station.state.fuel_minutes
		var air_c := world.weather.air_c_at(_warmth_of(station), at) if station.state.garden != null else 15.0
		var pressed := 0.0
		if station.state.garden != null and sky.wind > FLATTENS_FROM:
			pressed = (sky.wind - FLATTENS_FROM) / (1.0 - FLATTENS_FROM) * FLATTENS_PER_HOUR * minutes / WorldClock.MINUTES_PER_HOUR * open_sky(station) * (1.0 - _lee_of(station, sky)) * storm_factor
		station.state.advance(minutes, sky.falling * open_sky(station) if sky.falling > 0.0 else 0.0, air_c, lived, pressed)
		if burned and not station.state.is_lit:
			(rained_out if fuel > minutes * 2.5 else went_out).emit(station)


## What falls on a station right now, snow included, 0 to 1. Nothing does under a roof.
func rain_on(station: Station) -> float:
	var falling := world.weather.now.falling
	return falling * open_sky(station) if falling > 0.0 else 0.0


func open_sky(station: Station) -> float:
	if not _open_sky.has(station):
		_open_sky[station] = 1.0 - buildings.room_at(station.global_position).cover
	return _open_sky[station]


func _lee_of(station: Station, sky: SkyState) -> float:
	if not _lee.has(station):
		_lee[station] = lee_at(station.global_position)
	# The side it comes from.
	return _lee[station][posmod(roundi((sky.wind_angle + PI) / TAU * SECTORS), SECTORS)]


## How much of the wind fences and walls around a place keep off, for each side it can come from.
func lee_at(at: Vector3) -> PackedFloat32Array:
	var found: PackedFloat32Array = []
	found.resize(SECTORS)
	for building in buildings.near(at, LEE):
		for placed in building.parts():
			if placed.part.layer != BuildingPart.Layer.EDGE or placed.part.is_gable or placed.part.stands_open:
				continue
			var way := building.frame * placed.transform().origin - at
			var gap := Vector2(way.x, way.z).length()
			if gap > LEE or absf(way.y) > 1.5:
				continue
			var keeps := LEE_OF_FENCE if placed.part.follows_ground or placed.part.steps_high == 1 else LEE_OF_WALL
			var sector := Vector2(way.x, way.z).angle() / TAU * SECTORS
			for i in SECTORS:
				# Nearby a wall covers more than its own side.
				var off := absf(wrapf(sector - i, -SECTORS * 0.5, SECTORS * 0.5))
				if off < clampf(0.5 + 2.0 / maxf(gap, 0.5), 0.6, 1.6):
					found[i] = maxf(found[i], keeps)
	return found


func _warmth_of(station: Station) -> float:
	if not _warmth.has(station):
		_warmth[station] = world.weather.warmth_of(station.global_position)
	return _warmth[station]


func all() -> Array[Station]:
	var found: Array[Station] = []
	for child in get_children():
		if child is Station and not child.is_queued_for_deletion():
			found.append(child as Station)
	return found


## What is still being built.
func sites() -> Array[BuildSite]:
	var found: Array[BuildSite] = []
	for child in get_children():
		if child is BuildSite and not child.is_queued_for_deletion():
			found.append(child as BuildSite)
	return found


## Stations and sites alike: all that one can bump into.
func things() -> Array[Standing]:
	var found: Array[Standing] = []
	found.assign(all())
	found.append_array(sites())
	return found


func things_near(at: Vector3, reach: float) -> Array[Standing]:
	return things().filter(func(thing: Standing) -> bool: return thing.gap_to(at) < reach)


func near(at: Vector3, reach: float) -> Array[Station]:
	return all().filter(func(station: Station) -> bool: return station.gap_to(at) < reach)


func rafts() -> Array[Raft]:
	var found: Array[Raft] = []
	for station in all():
		if station is Raft:
			found.append(station as Raft)
	return found


## The raft these feet stand on, or null.
func raft_under(feet: Vector3) -> Raft:
	for raft in rafts():
		if raft.carries(feet):
			return raft
	return null


## Ties a raft that lies still to a jetty close by. Returns whether there is one.
func tie_up(raft: Raft) -> bool:
	var post: Variant = buildings.mooring_near(raft.global_position, Raft.SIZE.y * 0.5 + Raft.ROPE)
	var reach := INF
	if post is Vector3:
		for end in Raft.BEAM_ENDS:
			reach = minf(reach, raft.to_global(end).distance_to(post))
	raft.tie_to(post if reach < Raft.ROPE else Vector3.INF)
	return reach < Raft.ROPE


func _tie_rafts() -> void:
	for raft in rafts():
		if not raft.is_steered:
			tie_up(raft)


## Where somebody at `body` who looks along `view` would set something up. `ahead` is the
## spot on the ground in front of them.
func spot_for(definition: StationDefinition, body: Vector3, eye: Vector3, view: Vector3, ahead: Vector3, facing: float, turned: float = 0.0) -> StationSpot:
	if definition.hangs_on_wall:
		return _spot_on_wall(definition, body, eye, view)
	if definition.floats:
		return _spot_on_water(definition, body, view, turned)
	if definition.spans_water:
		return _spot_for_net(definition, body, view, turned)
	var spot := StationSpot.new(ahead, facing)
	if definition.backs_to_wall:
		_move_to_wall(definition, spot, body)
	spot.problem = problem_at(definition, spot.at, spot.turn)
	if spot.fits() and definition.backs_to_wall:
		var gap := (Transform3D(Basis(Vector3.UP, spot.turn), spot.at).affine_inverse() * body).abs()
		if gap.x < definition.collider_box.x * 0.5 + 0.35 and gap.z < definition.collider_box.z * 0.5 + 0.35:
			spot.problem = "Step back a little, it needs room"
	return spot


## The part of a house that a line meets first, with where and how: "part", "building",
## "at" and "normal". Empty when it meets nothing upright.
func _wall_along(from: Vector3, to: Vector3) -> Dictionary:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, GameLayers.SCENERY))
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.2:
		return {}
	var found := buildings.part_hit(hit)
	if found == null or found.placed.part.layer != BuildingPart.Layer.EDGE or found.placed.part.follows_ground:
		return {}
	var flat := (hit["normal"] as Vector3) * Vector3(1, 0, 1)
	return {"part": found.placed, "building": found.building, "at": hit["position"], "normal": flat.normalized()}


func _spot_on_wall(definition: StationDefinition, body: Vector3, eye: Vector3, view: Vector3) -> StationSpot:
	var wall := _wall_along(eye, eye + view * (WALL_REACH + 1.2))
	if wall.is_empty() or Vector2(wall["at"].x - body.x, wall["at"].z - body.z).length() > WALL_REACH:
		return StationSpot.new(eye + view * 1.6, atan2(-view.x, -view.z), "Look at a wall of a house, close by")
	var placed: PlacedPart = wall["part"]
	var building: Building = wall["building"]
	var out: Vector3 = wall["normal"]
	var frame := building.frame * placed.transform()
	var tall := placed.part.steps_high * BuildingGrid.STEP
	var spot := StationSpot.new(wall["at"], atan2(out.x, out.z))
	spot.at.y = clampf(spot.at.y, frame.origin.y + LIGHT_HEIGHTS.x, frame.origin.y + LIGHT_HEIGHTS.y)
	if tall < LIGHT_HEIGHTS.x + LIGHT_NEEDS:
		# On low walls the next one carries on above, or nothing does.
		spot.at.y = maxf(minf((wall["at"] as Vector3).y, frame.origin.y + tall - LIGHT_NEEDS), body.y + 0.7)
	# Behind it there has to be wall, not a window, a doorway or the end of it.
	var depth := absf((frame.affine_inverse() * spot.at).z)
	for corner: Vector3 in [Vector3.UP * LIGHT_NEEDS, Vector3.DOWN * LIGHT_NEEDS, spot_side(out) * 0.1, spot_side(out) * -0.1]:
		var from := spot.at + corner + out * 0.12
		var behind := _wall_along(from, from - out * 0.2)
		if behind.is_empty() or absf(absf((frame.affine_inverse() * (behind["at"] as Vector3)).z) - depth) > 0.03 or depth < 0.05:
			spot.problem = "It needs a piece of solid wall"
			return spot
	for station in near(spot.at, LIGHT_GAP):
		if station.state.definition.hangs_on_wall:
			spot.problem = "There is a light already"
	return spot


## The nearest water ahead that carries it, with its long side to the shore if possible.
func _spot_on_water(definition: StationDefinition, body: Vector3, view: Vector3, turned: float) -> StationSpot:
	var way := (view * Vector3(1, 0, 1)).normalized()
	var facing := atan2(-way.x, -way.z) + turned
	var worst := StationSpot.new(body + way * 3.0, facing, "Look at a lake, a river or the sea, from its edge")
	worst.at.y = world.surface_height_at(worst.at.x, worst.at.z)
	var out := LAUNCH_REACH.x
	while out <= LAUNCH_REACH.y:
		var at := body + way * out
		out += 0.35
		at.y = world.water_level_at(at.x, at.z)
		if at.y - world.height_at(at.x, at.z) < Raft.DRAUGHT or absf(at.y - body.y) > 2.0:
			continue
		for turn: float in [facing + PI * 0.5, facing]:
			var problem := problem_at(definition, at, turn)
			if problem.is_empty():
				return StationSpot.new(at, turn)
			worst = StationSpot.new(at, turn, problem)
	return worst


## Water ahead that is deep enough for it to hang in, across the view.
func _spot_for_net(definition: StationDefinition, body: Vector3, view: Vector3, turned: float) -> StationSpot:
	var way := (view * Vector3(1, 0, 1)).normalized()
	var facing := atan2(-way.x, -way.z) + turned
	var worst := StationSpot.new(body + way * 2.4, facing, "Look at deep water, from its edge, a jetty or a raft")
	worst.at.y = world.surface_height_at(worst.at.x, worst.at.z)
	var out := NET_REACH.x
	while out <= NET_REACH.y:
		var at := body + way * out
		out += 0.3
		at.y = world.water_level_at(at.x, at.z)
		if at.y <= world.height_at(at.x, at.z) or absf(at.y - body.y) > 2.6:
			continue
		var problem := problem_at(definition, at, facing)
		if problem.is_empty():
			return StationSpot.new(at, facing)
		worst = StationSpot.new(at, facing, problem)
	return worst


## Why a net cannot hang here, from one end to the other.
func _net_problem(definition: StationDefinition, at: Vector3, turn: float) -> String:
	if world.is_underground(at):
		return "Nothing swims in here"
	var along := Basis(Vector3.UP, turn).x * definition.collider_box.x * 0.5
	for share: float in [-1.0, 0.0, 1.0]:
		var end := at + along * share
		var depth := world.water_level_at(end.x, end.z) - world.height_at(end.x, end.z)
		if depth < NET_DEPTH.x * (1.0 if share == 0.0 else 0.7):
			return "The water is too shallow for a net"
		if depth > NET_DEPTH.y:
			return "The water is too deep for a net"
	if world.sampler.current(at.x, at.z).length() > NET_CURRENT:
		return "The current would tear it away"
	if world.ice.is_about() and world.ice.thickness_of(at.x, at.z, at.y) >= Ice.SKIN * 0.5:
		var hole := world.ice.hole_at(at.x, at.z, 0.9)
		return "" if hole != null else "The ice is in the way. Cut a hole first"
	for thing in things():
		if thing.definition.spans_water and thing.global_position.distance_to(at) < NETS_APART:
			return "There is a net already"
	return "Something stands in the way" if _is_blocked(definition, at, turn) else ""


## Whether ice has closed over something that lies in the water. A hole at any part of it will do.
func is_iced_over(station: Station) -> bool:
	if not station.definition.needs_water or not world.ice.is_about():
		return false
	var at := station.global_position
	if world.ice.thickness_of(at.x, at.z, world.water_level_at(at.x, at.z)) < Ice.SKIN * 0.5:
		return false
	return not world.ice.holes.any(func(hole: Ice.Hole) -> bool: return station.outline_gap(Vector3(hole.at.x, at.y, hole.at.y)) < hole.radius + 0.5)


static func spot_side(out: Vector3) -> Vector3:
	return out.cross(Vector3.UP).normalized()


## Turns something to the wall behind it and pushes it there.
func _move_to_wall(definition: StationDefinition, spot: StationSpot, body: Vector3) -> void:
	var way := (spot.at - body) * Vector3(1, 0, 1)
	if way.length() < 0.1:
		return
	way = way.normalized()
	# From where the feet are: the point ahead may lie outside, behind the wall and lower down.
	var from := Vector3(body.x, body.y + 0.8, body.z)
	var wall := _wall_along(from, from + way * HEARTH_REACH)
	if wall.is_empty():
		return
	var out: Vector3 = wall["normal"]
	var at: Vector3 = wall["at"] + out * (definition.collider_box.z * 0.5 + 0.02)
	# Not into the corner.
	var side := spot_side(out)
	for way_out: Vector3 in [side, -side]:
		var corner := _wall_along(at, at + way_out * (definition.collider_box.x * 0.5 + 0.03))
		if not corner.is_empty():
			at -= way_out * (definition.collider_box.x * 0.5 + 0.03 - at.distance_to(corner["at"]))
	spot.at = Vector3(at.x, buildings.ground_at(Vector3(at.x, body.y + 0.3, at.z)), at.z)
	spot.turn = atan2(out.x, out.z)
	spot.is_at_wall = true


## Why something cannot stand here, or nothing when it can.
func problem_at(definition: StationDefinition, at: Vector3, turn: float = 0.0) -> String:
	if definition.floats:
		var shallow := Raft.problem_at(world, Transform3D(Basis(Vector3.UP, turn), at))
		return shallow if not shallow.is_empty() or not _is_blocked(definition, at, turn) else "There is not enough room"
	if definition.spans_water:
		return _net_problem(definition, at, turn)
	var base := buildings.part_below(at)
	var depth := world.water_level_around(at) - at.y
	var is_deep := world.is_underground(at)
	if definition.needs_water:
		if base != null or depth < TRAP_DEPTH.x:
			return "It has to lie in the water"
		if depth > TRAP_DEPTH.y:
			return "The water is too deep"
	elif is_deep and (definition.grows or definition.seeps_minutes > 0.0 or definition.chimney != null):
		return "Not inside a cave"
	elif definition.grows and base != null:
		return "A bed needs open ground"
	elif definition.seeps_minutes > 0.0 and base != null:
		return "A well has to go into the ground"
	elif base != null:
		# On a floor the ground below does not matter any more.
		if base.part.layer == BuildingPart.Layer.BRIDGE:
			return "A bridge has to stay free"
		if definition.burns and not definition.guards_floor and (not base.part.on_ground or base.part.over_water or base.part.on_posts):
			return "A fire would burn through this floor"
	elif depth > -DRY:
		return "Nothing keeps standing on ice" if world.ice.thickness_at(at.x, at.z) > Ice.SKIN else "The ground is too wet"
	elif not is_deep and world.normal_at(at.x, at.z).y < definition.min_flatness:
		return "The ground is too steep"
	elif definition.grows and not Digging.problem_at(world, at).is_empty():
		return Digging.problem_at(world, at)
	elif definition.seeps_minutes > 0.0 and not _has_ground_water(at):
		return "No water under this ground. Try lower, near a lake or a river"
	for thing in things():
		if not thing.definition.hangs_on_wall and thing.global_position.distance_to(at) < thing.definition.room + definition.room:
			return "Something stands in the way"
	if _is_blocked(definition, at, turn):
		return "There is not enough room"
	for resource in world.solid_resources_near(at, 4.0):
		var gap := Vector2(resource.transform.origin.x - at.x, resource.transform.origin.z - at.z).length()
		if gap < definition.collider_radius + resource.definition.footprint * resource.scale * (1.0 if resource.definition.collides_as_mesh else 0.35):
			return "Something stands in the way"
	return ""


## Whether fresh water lies near enough and not too far below.
func _has_ground_water(at: Vector3) -> bool:
	for ring in range(1, 11):
		var reach := WELL_REACH * ring / 10.0
		for i in 12:
			var to := Vector2.from_angle(i * TAU / 12.0 + ring) * reach
			var x := at.x + to.x
			var z := at.z + to.y
			var here := world.sample_at(x, z)
			if here.y > here.x + 0.1 and at.y - here.y < WELL_DEPTH and not world.sampler.is_salt_water(x, z):
				return true
	return false


## Whether a wall, a roof or anything else solid takes up its space.
func _is_blocked(definition: StationDefinition, at: Vector3, turn: float) -> bool:
	const FEET := 0.12
	# A chimney goes through whatever is above.
	const ROOM_HEIGHT := 2.1
	var query := PhysicsShapeQueryParameters3D.new()
	var space := BoxShape3D.new()
	var size := definition.collider_box if definition.collider_box != Vector3.ZERO else Vector3(definition.collider_radius * 2.0, definition.collider_height, definition.collider_radius * 2.0)
	if definition.chimney != null:
		size.y = minf(size.y, ROOM_HEIGHT)
	if definition.floats:
		size.y = Raft.DECK + Raft.HEADROOM
	space.size = Vector3(size.x, maxf(size.y - FEET, 0.1), size.z)
	query.shape = space
	query.collision_mask = GameLayers.SCENERY
	query.transform = Transform3D(Basis(Vector3.UP, turn), at + Vector3.UP * (FEET + space.size.y * 0.5))
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Whether nothing solid is there, for things that somebody only lays down.
func is_free(at: Vector3, radius: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	query.shape = ball
	query.collision_mask = GameLayers.SCENERY
	query.transform.origin = at + Vector3.UP * (radius + 0.12)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func place(definition: StationDefinition, at: Vector3, turn: float) -> Station:
	var state := StationState.new(definition, book)
	if state.garden != null:
		state.garden.fertility = Digging.fertility_at(world, at)
	return _add(state, at, turn)


## Begins to build something big. `heap_at` is where its material is laid down.
func begin(recipe: RecipeDefinition, definition: StationDefinition, spot: StationSpot, paid: Dictionary[StringName, int], heap_at: Vector3) -> BuildSite:
	return _add_site(recipe, definition, spot.at, spot.turn, paid, 0.0, heap_at)


## All the work is done, and the thing itself stands where the site was.
func complete(site: BuildSite) -> Station:
	var at := site.global_position
	var turn := site.rotation.y
	_remove_site(site)
	var station := place(site.definition, at, turn)
	station.state.is_gift = site.paid.is_empty()
	return station


## Leaves it unbuilt. Everything it took comes back.
func give_up(site: BuildSite, player: Player) -> bool:
	if not is_instance_valid(site) or site.is_queued_for_deletion():
		return false
	for id in site.paid:
		if site.paid[id] > 0 and Session.catalogue.has(id):
			player.actions.give(Session.catalogue.find(id), site.paid[id])
	_remove_site(site)
	Sounds.play_flat(&"place")
	packed_up.emit(site.definition)
	return true


func _remove_site(site: BuildSite) -> void:
	world.cover.set_patch(_patch_of(site), Transform2D.IDENTITY, {}, 1.0)
	# At once, because what comes next needs the room.
	remove_child(site)
	site.queue_free()


func _add_site(recipe: RecipeDefinition, definition: StationDefinition, at: Vector3, turn: float, paid: Dictionary[StringName, int], progress: float, heap_at: Vector3) -> BuildSite:
	var site := BuildSite.new()
	add_child(site)
	site.global_position = at
	site.rotation.y = turn
	site.setup(recipe, definition, paid, progress)
	site.heap_at = heap_at
	var ground := func(spot: Vector3) -> float: return buildings.ground_at(spot + Vector3.UP * 0.4)
	if world.water_level_around(heap_at) < float(ground.call(heap_at)):
		site.lay_out(heap_at, ground)
	if not definition.floats:
		_bare_ground(site, Vector2i((definition.footprint() * 0.5 / BARE_SQUARE).ceil()))
	return site


## Back into the pack, once it is empty and cold.
func pack_up(station: Station, player: Player) -> bool:
	if not is_instance_valid(station) or station.is_queued_for_deletion() or not station.state.is_empty():
		return false
	for id in (station.state.definition.salvage if not station.state.is_gift else {}):
		player.actions.give(Session.catalogue.find(id), station.state.definition.salvage[id])
	for stack in station.state.leftovers(Session.catalogue):
		player.actions.give(stack.item, stack.count, stack.durability)
	remove(station)
	Sounds.play_flat(&"place")
	packed_up.emit(station.state.definition)
	return true


func remove(station: Station) -> void:
	_open_sky.erase(station)
	_warmth.erase(station)
	world.cover.set_patch(_patch_of(station), Transform2D.IDENTITY, {}, 1.0)
	station.queue_free()


## Degrees gained from every fire around. A fire in the same room warms all of it.
func heat_at(at: Vector3, room: Shelter = null) -> float:
	var most := 0.0
	for station in all():
		most = maxf(most, station.heat_at(at))
		if room != null and station.state.is_lit and station.state.definition.heats() and buildings.share_room(room, station.global_position):
			most = maxf(most, station.state.definition.room_warmth_c * room.value())
	return most


## What stands on one floor or foundation of a building, or hangs on one wall of it.
func standing_on(building: Building, placed: PlacedPart) -> Standing:
	if placed.part.layer == BuildingPart.Layer.EDGE:
		return _hanging_on(building, placed)
	if placed.part.layer != BuildingPart.Layer.FLOOR:
		return null
	for thing in things():
		if thing.definition.hangs_on_wall:
			continue
		var local := building.frame.affine_inverse() * thing.global_position
		var cell := BuildingGrid.cell_at(local)
		if cell == Vector2i(placed.at.x, placed.at.z) and absf(local.y - placed.at.y * BuildingGrid.STEP) < 0.3:
			return thing
	return null


func _hanging_on(building: Building, wall: PlacedPart) -> Station:
	var inside := (building.frame * wall.transform()).affine_inverse()
	for station in all():
		if not station.state.definition.hangs_on_wall:
			continue
		var at := inside * station.global_position
		if absf(at.x) < BuildingGrid.CELL * 0.5 and absf(at.z) < 0.25 and at.y > -0.05 and at.y < wall.part.steps_high * BuildingGrid.STEP + 0.05:
			return station
	return null


func to_data() -> Array:
	return things().map(func(thing: Standing) -> Dictionary:
		var data: Dictionary = (thing as Station).state.to_data() if thing is Station else (thing as BuildSite).to_data()
		var at := thing.global_position
		data["at"] = [at.x, at.y, at.z]
		data["turn"] = thing.rotation.y
		return data)


## Returns stacks that have no place any more, with where they belong.
func load_data(data: Variant, catalogue: ItemCatalogue) -> Array[Dictionary]:
	var loose: Array[Dictionary] = []
	_open_sky.clear()
	_lee.clear()
	_warmth.clear()
	for station in all():
		remove(station)
	for site in sites():
		_remove_site(site)
	_remember_time()
	if data is Array:
		for entry: Variant in data:
			var place: Variant = Saved.point(entry.get("at")) if entry is Dictionary else null
			if place == null:
				continue
			var definition: StationDefinition = _definitions.get(Saved.name(entry, "kind"))
			if definition == null:
				push_warning("Loading: unknown station '%s'" % Saved.name(entry, "kind"))
				continue
			var at: Vector3 = place
			if entry.get("site") is Dictionary:
				for stack in _load_site(entry["site"], definition, at, Saved.number(entry, "turn")):
					loose.append({"stack": stack, "at": at})
				continue
			var state := StationState.new(definition, book)
			for stack in state.load_data(entry, catalogue):
				loose.append({"stack": stack, "at": at})
			var turn := Saved.number(entry, "turn")
			if definition.floats:
				at = _afloat(at, turn)
			_add(state, at, turn).settle()
	return loose


## The nearest water that carries a raft. Islands came up where only sea was in older games.
func _afloat(at: Vector3, turn: float) -> Vector3:
	var facing := Basis(Vector3.UP, turn)
	if Raft._has_water(world, Transform3D(facing, at)):
		return at
	for i in 4000:
		var out := Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0
		var there := Vector3(at.x + out.x, 0.0, at.z + out.y)
		if not world.sampler.is_inside(there.x, there.z):
			continue
		there.y = world.water_level_at(there.x, there.z)
		if Raft._has_water(world, Transform3D(facing, there)):
			return there
	return at


## Returns what was paid for something that nobody can build any more.
func _load_site(data: Dictionary, definition: StationDefinition, at: Vector3, turn: float) -> Array[ItemStack]:
	var paid := Saved.amounts(data.get("paid"))
	var recipe := book.find(Saved.name(data, "recipe"))
	if recipe == null or not definition.is_built_in_place:
		return book.stacks_of(paid)
	var heap: Variant = Saved.point(data.get("heap"))
	_add_site(recipe, definition, at, turn, paid, Saved.number(data, "progress", 0.0, 0.0, recipe.minutes), heap if heap != null else at + Vector3(0.8, 0.0, 0.8))
	return []


## Grass gives way to a station, this many squares to each side of its middle.
func _bare_ground(station: Standing, reach: Vector2i) -> void:
	var cells: Dictionary[Vector2i, bool] = {}
	for x in range(-reach.x, reach.x):
		for z in range(-reach.y, reach.y):
			cells[Vector2i(x, z)] = true
	var side := station.global_basis.x
	var ahead := station.global_basis.z
	var at := station.global_position
	world.cover.set_patch(_patch_of(station), Transform2D(Vector2(side.x, side.z), Vector2(ahead.x, ahead.z), Vector2(at.x, at.z)), cells, BARE_SQUARE)


## Buildings count upwards from one, so stations count downwards.
func _patch_of(station: Standing) -> int:
	return -absi(station.get_instance_id())


func _add(state: StationState, at: Vector3, turn: float) -> Station:
	var station := Raft.new() if state.definition.floats else Station.new()
	add_child(station)
	station.global_position = at
	station.rotation.y = turn
	station.setup(state, world.weather.warmth_of(at))
	station.stand_outside(open_sky(station) > 0.5)
	station.raise_chimney(chimney_top(station))
	if state.garden != null:
		state.garden.haste = float(Calendar.USUAL_SEASON_DAYS) / world.clock.season_days
		# No grass between the crops.
		_bare_ground(station, Vector2i(4, 3))
	elif station is Raft:
		(station as Raft).world = world
		tie_up(station as Raft)
	elif not state.definition.hangs_on_wall and not state.definition.spans_water:
		# Nor through a tub or a fire.
		_bare_ground(station, Vector2i((state.definition.footprint() * 0.5 / BARE_SQUARE).ceil()))
	state.food_at_risk.connect(func() -> void: food_at_risk.emit(station))
	state.food_burnt.connect(func() -> void: food_burnt.emit(station))
	state.queue.finished.connect(func(recipe: RecipeDefinition) -> void: work_finished.emit(station, recipe))
	return station
