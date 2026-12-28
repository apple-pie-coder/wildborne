class_name StationField
extends Node3D
## All stations the player built. They keep working while the player is away, because
## they follow the clock and not the player.

signal work_finished(station: Station, recipe: RecipeDefinition)
signal went_out(station: Station)

const FOLDER := "res://data/stations"
## How far below water something may stand: not at all.
const DRY := 0.12

var world: GameWorld
var book: RecipeBook

var _definitions: Dictionary[StringName, StationDefinition] = {}
var _last_minute: float = -1.0


static func load_definitions() -> Array[StationDefinition]:
	var found: Array[StationDefinition] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			found.append(load(FOLDER.path_join(file)) as StationDefinition)
	return found


func setup(p_world: GameWorld, p_book: RecipeBook) -> void:
	world = p_world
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
func problem_at(definition: StationDefinition, at: Vector3) -> String:
	if world.water_level_at(at.x, at.z) > at.y - DRY:
		return "The ground is too wet"
	if world.sampler.normal(at.x, at.z).y < definition.min_flatness:
		return "The ground is too steep"
	for station in all():
		if station.global_position.distance_to(at) < station.state.definition.room + definition.room:
			return "Something stands in the way"
	for resource in world.solid_resources_near(at, 4.0):
		var gap := Vector2(resource.transform.origin.x - at.x, resource.transform.origin.z - at.z).length()
		if gap < definition.collider_radius + resource.definition.footprint * resource.scale * (1.0 if resource.definition.collides_as_mesh else 0.35):
			return "Something stands in the way"
	return ""


func place(definition: StationDefinition, at: Vector3, turn: float) -> Station:
	return _add(StationState.new(definition, book), at, turn)


func remove(station: Station) -> void:
	station.queue_free()


## Degrees gained from every fire around.
func heat_at(at: Vector3) -> float:
	var most := 0.0
	for station in all():
		most = maxf(most, station.heat_at(at))
	return most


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
