class_name TrapKeeper
extends Node
## Snares and fish traps. Every in-game hour each empty one has a chance, which depends on
## how many animals live there and how awake they are. The dice come from the place and the
## hour, so loading a save does not reroll them.

signal caught(station: Station, kind: SpeciesDefinition)

## Chance per hour in a square that is full of animals that are wide awake.
const CHANCE := 0.075
## Nothing walks into a snare while somebody stands beside it.
const STAY_AWAY := 22.0
## A snare on the wrong ground still catches now and then.
const POOR_PLACE := 0.25

var _stations: StationField
var _wildlife: Wildlife


func setup(stations: StationField, wildlife: Wildlife) -> void:
	_stations = stations
	_wildlife = wildlife
	stations.world.clock.hour_lived.connect(_on_hour)


## Lets a catch be seen where it was caught. Call after loading.
func show_catches() -> void:
	for station in _stations.all():
		if not station.state.definition.catches.is_empty():
			_watch(station)


## What to expect of a trap here, in words: [text, whether it is worth it].
func outlook(station: Station) -> Array:
	var at := station.global_position
	var a_day := 0.0
	var comes: PackedStringArray = []
	for id in station.state.definition.catches:
		var before := a_day
		for hour in 24:
			a_day += chance(id, at, hour) * station.state.definition.catches_better
		if a_day > before:
			comes.append(_wildlife.habitat.species[_wildlife.habitat.index_of(id)].display_name.to_lower())
	if station.state.definition.catches.size() > 1:
		if comes.is_empty():
			return ["No fish comes here. Hang it out somewhere else.", false]
		var who := (", ".join(comes.slice(0, -1)) + " and " + comes[-1] if comes.size() > 1 else comes[0])
		return ["%s place. What swims here: %s." % ["A poor" if a_day < 0.7 else ("A fair" if a_day < 2.0 else "A good"), who], a_day >= 0.7]
	var kind := _wildlife.habitat.species[maxi(_wildlife.habitat.index_of(station.state.definition.catches[0]), 0)]
	var name_ := kind.display_name.to_lower()
	if a_day <= 0.0:
		return ["No %s comes here. Set it up somewhere else." % name_, false]
	if a_day < 0.25:
		return ["A poor place. A %s seldom comes by." % name_, false]
	if a_day < 0.6:
		return ["A fair place. A %s comes by now and then." % name_, true]
	return ["A good place. A %s should come by before long." % name_, true]


func _watch(station: Station) -> void:
	if not station.state.changed.is_connected(_show_catch):
		station.state.changed.connect(_show_catch.bind(station))
	_show_catch(station)


func _show_catch(station: Station) -> void:
	var shown := station.get_node_or_null(^"Catch") as AnimalView
	if shown != null and not station.has_catch():
		shown.free()
	elif shown == null and station.has_catch() and station.state.definition.catch_offset != Vector3.ZERO:
		var kind := _wildlife.habitat.species[_wildlife.habitat.index_of(station.state.definition.catches[0])]
		var body := AnimalView.new()
		body.name = "Catch"
		station.add_child(body)
		body.setup(kind, 0)
		body.lie_down()
		body.position = station.state.definition.catch_offset
		body.rotation.y = 1.2


func _on_hour(day: int, hour: int, clock_hour: int) -> void:
	for station in _stations.all():
		var catches := station.state.definition.catches
		if catches.is_empty() or station.state.catch_size() >= station.state.definition.most_catch:
			continue
		var at := station.global_position
		if at.distance_to(_wildlife.presence.at) < STAY_AWAY and not _wildlife.presence.is_asleep:
			continue
		var random := RandomNumberGenerator.new()
		random.seed = hash([_wildlife.world.sampler.world_seed, day, hour, roundi(at.x * 4.0), roundi(at.z * 4.0)])
		for id in catches:
			if random.randf() < chance(id, at, clock_hour) * station.state.definition.catches_better:
				_catch(station, id, random)
				break


## Chance that a trap at this place catches one of a kind in this hour.
func chance(id: StringName, at: Vector3, hour: int) -> float:
	var habitat := _wildlife.habitat
	var index := habitat.index_of(id)
	var square := habitat.square_at(at.x, at.z)
	if index < 0 or _wildlife.population.numbers[index][square] < 1.0:
		return 0.0
	var kind := habitat.species[index]
	var here := _wildlife.world.sample_at(at.x, at.z)
	# A fish trap lies at the edge of the deep, where the numbers were not counted.
	var fits := 1.0
	if not kind.lives_in_water():
		var best: float = kind.density.values().max()
		fits = clampf(Habitat.suits(kind, _wildlife.world.sampler, Vector2(at.x, at.z), here) / best * 1.5, POOR_PLACE, 1.0)
	elif _wildlife.world.sampler.is_salt_water(at.x, at.z) != kind.salt_water:
		return 0.0
	var fullness := clampf(_wildlife.population.numbers[index][square] / maxf(habitat.room[index][square], 1.0), 0.0, 1.2)
	return CHANCE * fullness * kind.wakefulness(float(hour)) * fits


func _catch(station: Station, id: StringName, random: RandomNumberGenerator) -> void:
	var habitat := _wildlife.habitat
	var index := habitat.index_of(id)
	_wildlife.population.take_one(index, habitat.square_at(station.global_position.x, station.global_position.z))
	for part in Wildlife.roll_yields(habitat.species[index], random):
		station.state.output.add(part[0], part[1])
	_watch(station)
	station.state.changed.emit()
	caught.emit(station, habitat.species[index])
