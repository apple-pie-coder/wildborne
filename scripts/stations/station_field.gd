class_name StationField
extends Node3D
## All stations the player built. They keep working while the player is away, because
## they follow the clock and not the player.

signal work_finished(station: Station, recipe: RecipeDefinition)
signal went_out(station: Station)

const FOLDER := "res://data/stations"
## How far below water something may stand: not at all.
const DRY := 0.12
## Water that a fish trap needs.
const TRAP_DEPTH := Vector2(0.12, 1.1)

var world: GameWorld
var buildings: BuildingField
var book: RecipeBook

var _definitions: Dictionary[StringName, StationDefinition] = {}
var _last_minute: float = -1.0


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
	_last_minute = world.clock.total_minutes


## Follows the clock, however far it has moved since the last call.
func advance() -> void:
	var minutes := world.clock.total_minutes - _last_minute
	_last_minute = world.clock.total_minutes
	if minutes <= 0.0:
		return
	for station in all():
		var burned := station.state.is_lit
		station.state.advance(minutes)
		if burned and not station.state.is_lit:
			went_out.emit(station)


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
	var depth := world.water_level_at(at.x, at.z) - at.y
	if definition.needs_water:
		if base != null or depth < TRAP_DEPTH.x:
			return "It has to lie in the water"
		if depth > TRAP_DEPTH.y:
			return "The water is too deep"
	elif base != null:
		# On a floor the ground below does not matter any more.
		if definition.burns and not base.part.on_ground:
			return "A fire would burn through this floor"
	elif depth > -DRY:
		return "The ground is too wet"
	elif world.sampler.normal(at.x, at.z).y < definition.min_flatness:
		return "The ground is too steep"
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
	return _add(StationState.new(definition, book), at, turn)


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
	return true


func remove(station: Station) -> void:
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
	for station in all():
		station.queue_free()
	_last_minute = world.clock.total_minutes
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


func _add(state: StationState, at: Vector3, turn: float) -> Station:
	var station := Station.new()
	add_child(station)
	station.global_position = at
	station.rotation.y = turn
	station.setup(state)
	state.queue.finished.connect(func(recipe: RecipeDefinition) -> void: work_finished.emit(station, recipe))
	return station
