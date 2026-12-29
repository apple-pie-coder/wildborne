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

const FOLDER := "res://data/stations"
## How far below water something may stand: not at all.
const DRY := 0.12
## How far a well can be dug down, and how far the water of a lake or river reaches underground.
const WELL_DEPTH := 6.0
const WELL_REACH := 70.0
## In-game minutes that count as one piece of time.
const LONGEST_STEP := 12.0
## Water that a fish trap needs.
const TRAP_DEPTH := Vector2(0.12, 1.1)

var world: GameWorld
var buildings: BuildingField
var book: RecipeBook

var _definitions: Dictionary[StringName, StationDefinition] = {}
var _last_lived: float = 0.0
var _last_minute: float = -1.0
## Share of the sky over each station that is open.
var _open_sky: Dictionary[Station, float] = {}
var _warmth: Dictionary[Station, float] = {}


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
	buildings.built.connect(func(_placed: PlacedPart, _at: Vector3) -> void: _look_up())
	buildings.taken_down.connect(func(_fallen: Array[PlacedPart], _at: Vector3) -> void: _look_up())


## Follows the clock, however far it has moved since the last call.
func advance() -> void:
	var minutes := world.clock.total_minutes - _last_minute
	var lived := world.clock.lived_minutes() - _last_lived
	_remember_time()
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
	for station in all():
		station.stand_outside(open_sky(station) > 0.5)


func _remember_time() -> void:
	_last_minute = world.clock.total_minutes
	_last_lived = world.clock.lived_minutes()


func _advance_all(minutes: float, sky: SkyState, at: float, lived: float) -> void:
	for station in all():
		var burned := station.state.is_lit
		var fuel := station.state.fuel_minutes
		var air_c := world.weather.air_c_at(_warmth_of(station), at) if station.state.garden != null else 15.0
		station.state.advance(minutes, sky.falling * open_sky(station) if sky.falling > 0.0 else 0.0, air_c, lived)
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


func near(at: Vector3, reach: float) -> Array[Station]:
	return all().filter(func(station: Station) -> bool: return station.global_position.distance_to(at) < reach)


## Why something cannot stand here, or nothing when it can.
func problem_at(definition: StationDefinition, at: Vector3, turn: float = 0.0) -> String:
	var base := buildings.part_below(at)
	var depth := world.water_level_around(at) - at.y
	var is_deep := world.is_underground(at)
	if definition.needs_water:
		if base != null or depth < TRAP_DEPTH.x:
			return "It has to lie in the water"
		if depth > TRAP_DEPTH.y:
			return "The water is too deep"
	elif is_deep and (definition.grows or definition.seeps_minutes > 0.0):
		return "Not inside a cave"
	elif definition.grows and base != null:
		return "A bed needs open ground"
	elif definition.seeps_minutes > 0.0 and base != null:
		return "A well has to go into the ground"
	elif base != null:
		# On a floor the ground below does not matter any more.
		if definition.burns and not base.part.on_ground:
			return "A fire would burn through this floor"
	elif depth > -DRY:
		return "The ground is too wet"
	elif not is_deep and world.sampler.normal(at.x, at.z).y < definition.min_flatness:
		return "The ground is too steep"
	elif definition.grows and not Digging.problem_at(world, at).is_empty():
		return Digging.problem_at(world, at)
	elif definition.seeps_minutes > 0.0 and not _has_ground_water(at):
		return "No water under this ground. Try lower, near a lake or a river"
	for station in all():
		if station.global_position.distance_to(at) < station.state.definition.room + definition.room:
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
			var here := world.sampler.sample(x, z)
			if here.y > here.x + 0.1 and at.y - here.y < WELL_DEPTH and not world.sampler.is_salt_water(x, z):
				return true
	return false


## Whether a wall, a roof or anything else solid takes up its space.
func _is_blocked(definition: StationDefinition, at: Vector3, turn: float) -> bool:
	const FEET := 0.12
	var query := PhysicsShapeQueryParameters3D.new()
	var space := BoxShape3D.new()
	var size := definition.collider_box if definition.collider_box != Vector3.ZERO else Vector3(definition.collider_radius * 2.0, definition.collider_height, definition.collider_radius * 2.0)
	space.size = Vector3(size.x, maxf(size.y - FEET, 0.1), size.z)
	query.shape = space
	query.collision_mask = GameLayers.SCENERY
	query.transform = Transform3D(Basis(Vector3.UP, turn), at + Vector3.UP * (FEET + space.size.y * 0.5))
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func place(definition: StationDefinition, at: Vector3, turn: float) -> Station:
	var state := StationState.new(definition, book)
	if state.garden != null:
		state.garden.fertility = Digging.fertility_at(world, at)
	return _add(state, at, turn)


## Back into the pack, once it is empty and cold.
func pack_up(station: Station, player: Player) -> bool:
	if not is_instance_valid(station) or station.is_queued_for_deletion() or not station.state.is_empty():
		return false
	for id in station.state.definition.salvage:
		player.actions.give(Session.catalogue.find(id), station.state.definition.salvage[id])
	for id in station.state.unburnt(Session.catalogue):
		player.actions.give(Session.catalogue.find(id), 1)
	remove(station)
	Sounds.play_flat(&"place")
	packed_up.emit(station.state.definition)
	return true


func remove(station: Station) -> void:
	_open_sky.erase(station)
	_warmth.erase(station)
	if station.state.garden != null:
		world.cover.set_patch(_patch_of(station), Transform2D.IDENTITY, {}, 1.0)
	station.queue_free()


## Degrees gained from every fire around. A fire in the same room warms all of it.
func heat_at(at: Vector3, room: Shelter = null) -> float:
	var most := 0.0
	for station in all():
		most = maxf(most, station.heat_at(at))
		if room != null and station.state.is_lit and buildings.share_room(room, station.global_position):
			most = maxf(most, BuildingField.ROOM_FIRE_C * room.value())
	return most


## What stands on one floor or foundation of a building.
func standing_on(building: Building, placed: PlacedPart) -> Station:
	if placed.part.layer != BuildingPart.Layer.FLOOR:
		return null
	for station in all():
		var local := building.frame.affine_inverse() * station.global_position
		var cell := BuildingGrid.cell_at(local)
		if cell == Vector2i(placed.at.x, placed.at.z) and absf(local.y - placed.at.y * BuildingGrid.STEP) < 0.3:
			return station
	return null


func to_data() -> Array:
	return all().map(func(station: Station) -> Dictionary:
		var data := station.state.to_data()
		var at := station.global_position
		data["at"] = [at.x, at.y, at.z]
		data["turn"] = station.rotation.y
		return data)


## Returns stacks that have no place any more, with where they belong.
func load_data(data: Variant, catalogue: ItemCatalogue) -> Array[Dictionary]:
	var loose: Array[Dictionary] = []
	_open_sky.clear()
	_warmth.clear()
	for station in all():
		remove(station)
	_remember_time()
	if data is Array:
		for entry: Variant in data:
			if not entry is Dictionary or not entry.get("at") is Array or (entry["at"] as Array).size() != 3:
				continue
			var definition: StationDefinition = _definitions.get(StringName(str(entry.get("kind", ""))))
			if definition == null:
				push_warning("Loading: unknown station '%s'" % entry.get("kind", ""))
				continue
			var at := Vector3(entry["at"][0], entry["at"][1], entry["at"][2])
			var state := StationState.new(definition, book)
			for stack in state.load_data(entry, catalogue):
				loose.append({"stack": stack, "at": at})
			_add(state, at, float(entry.get("turn", 0.0))).settle()
	return loose


## Buildings count upwards from one, so beds count downwards.
func _patch_of(station: Station) -> int:
	return -absi(station.get_instance_id())


func _add(state: StationState, at: Vector3, turn: float) -> Station:
	var station := Station.new()
	add_child(station)
	station.global_position = at
	station.rotation.y = turn
	station.setup(state, world.weather.warmth_of(at))
	station.stand_outside(open_sky(station) > 0.5)
	if state.garden != null:
		state.garden.haste = float(Calendar.USUAL_SEASON_DAYS) / world.clock.season_days
		# No grass between the crops.
		var cells: Dictionary[Vector2i, bool] = {}
		for x in range(-4, 4):
			for z in range(-3, 3):
				cells[Vector2i(x, z)] = true
		var side := station.global_basis.x
		var ahead := station.global_basis.z
		world.cover.set_patch(_patch_of(station), Transform2D(Vector2(side.x, side.z), Vector2(ahead.x, ahead.z), Vector2(at.x, at.z)), cells, 0.27)
	state.queue.finished.connect(func(recipe: RecipeDefinition) -> void: work_finished.emit(station, recipe))
	return station
