class_name Larder
extends RefCounted
## Lets all food in the world grow older, wherever it is: in the pack, in chests, on racks
## and on the ground. Follows lived time and the air of each place.

## Food of the player has gone bad.
signal spoiled(item: ItemDefinition, count: int)

## Lived minutes that are saved up before anything is aged, so that it costs nothing.
const STEP := 5.0
## A long jump in time is taken in pieces, each with the air of its time.
const LONGEST_STEP := 60.0

var _world: GameWorld
var _player: Player
var _stations: StationField
var _pickups: PickupField
var _last_lived: float = 0.0
var _last_minute: float = 0.0


func _init(world: GameWorld, player: Player, stations: StationField, pickups: PickupField) -> void:
	_world = world
	_player = player
	_stations = stations
	_pickups = pickups
	_player.inventory.spoiled.connect(func(item: ItemDefinition, count: int) -> void: spoiled.emit(item, count))
	remember_time()


## Call after the clock was set, so that the jump does not count.
func remember_time() -> void:
	_last_lived = _world.clock.lived_minutes()
	_last_minute = _world.clock.total_minutes


func advance() -> void:
	var lived := _world.clock.lived_minutes() - _last_lived
	if lived < STEP:
		return
	var minutes := _world.clock.total_minutes - _last_minute
	var from := _last_minute
	remember_time()
	var pieces := ceili(lived / LONGEST_STEP)
	for i in pieces:
		_age_all(lived / pieces, from + minutes * (i + 0.5) / pieces)


func _age_all(lived: float, at: float) -> void:
	_player.inventory.age(lived * _pace(_player.global_position, at))
	for station in _stations.all():
		var state := station.state
		if state.storage != null and not state.storage.is_empty():
			state.storage.age(lived * _pace(station.global_position, at) * state.definition.food_ages)
		if not state.output.is_empty():
			state.output.age(lived * _pace(station.global_position, at))
	for pickup in _pickups.all():
		if pickup.stack.item.can_spoil():
			pickup.age(lived * _pace(pickup.global_position, at))


func _pace(at: Vector3, minute: float) -> float:
	return _player.survival.rules.spoiling_factor * Spoiling.pace(_world.weather.air_c_at(_world.weather.warmth_of(at), minute))
