class_name Livestock
extends Node
## The animals that know the player: wins them over, lets them live hour by hour, wherever the
## player is, and gives them bodies when they are near.

signal notified(text: String)
signal called(sound: StringName, at: Vector3, volume_db: float)
## One more belongs to the player, whether won over or born.
signal gained(animal: KeptAnimal, is_born: bool)
## One is gone. `why` is "died", "taken", "wild" or "let_go".
signal lost(animal: KeptAnimal, why: StringName)
signal fed(animal: KeptAnimal, counts: bool)
signal harvested(animal: KeptAnimal, product: AnimalProduct)

## More than this nobody can look after, and a computer does not like it either.
const MOST := 24
const LOOK_SECONDS := 0.25
const LEAVES_BEYOND := 28.0
## Bodies that a frame may bring at most, because each has to be built.
const BODIES_AT_ONCE := 1
## How far away they find a trough, a nest, or water in the ground.
const FINDS_WITHIN := 16.0
const SCENTS_WATER := 28.0
## Who comes along and falls behind this far catches up while nobody looks.
const LEFT_BEHIND := 58.0
const CATCHES_UP_AT := Vector2(20.0, 34.0)
## Cells of a pasture looked at in a frame.
const CELLS_A_FRAME := 36
## Share of the grass there is in winter, and where snow lies.
const WINTER_GRASS := 0.25
const SNOW_GRASS := 0.0
## Chance in an hour of the night that hunters take one that nobody guards, where they live.
const TAKEN_AN_HOUR := 0.02
const FIRE_GUARDS := 14.0
const MATES_WITHIN := 24.0
const MATES_AN_HOUR := 0.028
const MOST_EGGS := 8
const LOOSE_EGGS := 3
## Lived hours before the same thing is said again.
const SAYS_AGAIN := 8.0

var kept: Array[KeptAnimal] = []

var _world: GameWorld
var _wildlife: Wildlife
var _stations: StationField
var _buildings: BuildingField
var _pickups: PickupField
var _herds: Dictionary[StringName, Herd] = {}
var _pastures: Dictionary[KeptAnimal, Pasture] = {}
## Pastures that have to be looked at again.
var _to_measure: Array[KeptAnimal] = []
var _measuring: Pasture
var _look_wait: float = 0.0
var _call_wait: float = 6.0
var _crowed: bool = false
var _said: Dictionary[String, float] = {}
var _random := RandomNumberGenerator.new()


func setup(world: GameWorld, wildlife: Wildlife, stations: StationField, buildings: BuildingField, pickups: PickupField) -> void:
	_world = world
	_wildlife = wildlife
	_stations = stations
	_buildings = buildings
	_pickups = pickups
	wildlife.livestock = self
	wildlife.died.connect(_on_death)
	world.clock.hour_lived.connect(_on_hour)
	buildings.built.connect(func(_placed: PlacedPart, at: Vector3) -> void: _measure_around(at))
	buildings.taken_down.connect(func(_fallen: Array[PlacedPart], at: Vector3) -> void: _measure_around(at))
	buildings.door_moved.connect(func(_door: PlacedPart, at: Vector3) -> void: _measure_around(at))
	buildings.door_forced.connect(func(_door: PlacedPart, at: Vector3) -> void: _measure_around(at))


## Those that belong to the player.
func own() -> Array[KeptAnimal]:
	return kept.filter(func(animal: KeptAnimal) -> bool: return animal.is_own)


func followers() -> Array[KeptAnimal]:
	return kept.filter(func(animal: KeptAnimal) -> bool: return animal.is_own and animal.order == KeptAnimal.Order.FOLLOW)


## Call every frame, after the wild ones.
func advance(delta: float) -> void:
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = LOOK_SECONDS
		_remember_places()
		_show_and_hide()
	_measure()
	_make_themselves_heard(delta)


# Winning over.


## Living animals within reach that one can do something with.
func at_hand(at: Vector3, reach: float) -> Array[Animal]:
	var found: Array[Animal] = []
	for animal in _wildlife.animals:
		if animal.gap_to(at) < reach + animal.kind.length_m * 0.3 and absf(animal.global_position.y - at.y) < 2.0 and (animal.kept != null or animal.state == AnimalMind.State.COME):
			found.append(animal)
	return found


## "hay, grass or turnips", what it likes best first.
static func favourites(kind: SpeciesDefinition, most: int = 3) -> String:
	var ids := kind.likes.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return kind.likes[a] > kind.likes[b])
	var names := PackedStringArray(ids.slice(0, most).map(func(id: StringName) -> String: return Session.catalogue.find(id).display_name.to_lower()))
	return names[0] if names.size() == 1 else "%s or %s" % [", ".join(names.slice(0, -1)), names[-1]]


## Whether an animal would come for what the person holds out to it.
func is_lured(animal: Animal) -> bool:
	var person := _wildlife.presence
	if person.offers == &"" or person.is_dead or person.is_riding or person.is_hidden or not animal.kind.likes.has(person.offers) or animal.is_ridden:
		return false
	var knows := animal.kept
	if knows != null and knows.is_own:
		return knows.has_room() and animal.gap_to(person.at) < 24.0
	if knows != null and knows.minutes_until_fed(_world.clock.lived_minutes()) > 0.0:
		return false
	if knows == null and own().size() >= MOST:
		return false
	var gap := animal.gap_to(person.at)
	# Who hurries does not get near them.
	var speed := Vector2(person.velocity.x, person.velocity.z).length()
	return gap < animal.kind.sight_m * 0.55 + 4.0 and speed < (1.5 if gap < 10.0 else 2.6)


## Why it does not take what is held out to it, or nothing.
func feeding_problem(animal: Animal, id: StringName) -> String:
	if not animal.kind.likes.has(id):
		return "it does not eat that"
	var knows := animal.kept
	if knows == null:
		return "you cannot look after more animals" if own().size() >= MOST else ""
	if not knows.is_own and knows.minutes_until_fed(_world.clock.lived_minutes()) > 0.0:
		return "it has had enough for now. Come back in a while"
	return "" if knows.has_room() else "it is full"


## It eats out of the hand. Returns the one it is from now on.
func feed(animal: Animal, id: StringName) -> KeptAnimal:
	var knows := animal.kept
	if knows == null:
		knows = _take_in(animal)
	var was_own := knows.is_own
	var counts := knows.be_fed(id, _world.clock.lived_minutes())
	animal.eat_from_hand()
	fed.emit(knows, counts)
	if knows.is_own and not was_own:
		_make_own(knows)
		gained.emit(knows, false)
	return knows


func _make_own(knows: KeptAnimal) -> void:
	var taken := PackedStringArray(kept.map(func(other: KeptAnimal) -> String: return other.given_name))
	if knows.given_name.is_empty():
		knows.given_name = KeptAnimal.name_for(hash([_world.sampler.world_seed, roundi(knows.at.x), kept.size()]), taken)
	knows.home = knows.at
	_measure_again(knows)


func _take_in(animal: Animal) -> KeptAnimal:
	var knows := KeptAnimal.new(animal.kind, animal.look)
	knows.grown = animal.grown
	knows.health = animal.health / animal.full_health()
	knows.food = 0.2
	knows.at = animal.global_position
	knows.home = knows.at
	knows.yaw = animal.yaw()
	knows.body = animal
	kept.append(knows)
	_wildlife.hand_over(animal, _herd_of(animal.kind))
	animal.kept = knows
	return knows


## Makes a wild animal the player's without a single meal. For the console.
func win(animal: Animal) -> KeptAnimal:
	var knows := animal.kept if animal.kept != null else _take_in(animal)
	if not knows.is_own:
		knows.trust = 1.0
		knows.is_own = true
		knows.food = maxf(knows.food, 1.0)
		knows.water = maxf(knows.water, 1.0)
		_make_own(knows)
		gained.emit(knows, false)
	return knows


## Sends one of the own back to where it came from.
func let_go(knows: KeptAnimal) -> void:
	_leave(knows, &"let_go")


## An animal of the player's, without winning it over. For the console and for tests.
func add(kind: SpeciesDefinition, look: int, at: Vector3, grown: float = 1.0) -> KeptAnimal:
	var knows := KeptAnimal.new(kind, look)
	knows.grown = grown
	knows.trust = 1.0
	knows.is_own = true
	knows.food = 1.0
	knows.at = at
	kept.append(knows)
	_make_own(knows)
	return knows


# What they give.


## What can be had from it with something in the hand, or null. `held` may be nothing.
func product_for(knows: KeptAnimal, held: ItemDefinition) -> AnimalProduct:
	for product in knows.kind.products:
		if product.is_laid or not knows.gives(product) or not knows.is_ready(product):
			continue
		if product.tool != &"" and (held == null or held.tool_tag != product.tool):
			continue
		if product.vessel != &"" and (held == null or held.id != product.vessel):
			continue
		return product
	return null


## Takes it. Whoever does this gives the item.
func harvest(knows: KeptAnimal, product: AnimalProduct) -> void:
	knows.take(product)
	harvested.emit(knows, product)


# Where they stand.


func pasture_of(knows: KeptAnimal) -> Pasture:
	return _pastures.get(knows)


## Whether nothing can get at it, wherever it is.
func is_safe(knows: KeptAnimal) -> bool:
	var pasture := pasture_of(knows)
	return pasture != null and pasture.is_done and pasture.is_closed and pasture.holds(knows.at)


## How much of the grass that all of them eat grows where it stands, 0 to 1.
func grazing(knows: KeptAnimal) -> float:
	if knows.kind.pasture_m2 <= 0.0:
		return 0.0
	var share := 1.0
	var pasture := pasture_of(knows)
	if pasture != null and pasture.is_closed:
		var need := 0.0
		for other in kept:
			if pasture.holds(other.at):
				need += other.kind.pasture_m2 * other.kind.size_at(other.grown)
		share = clampf(pasture.area() / maxf(need, 1.0), 0.0, 1.0)
	if _world.weather.ground.snow_at(_world.weather.warmth_of(knows.at)) > 0.05:
		return share * SNOW_GRASS
	return share * (WINTER_GRASS if _world.clock.season() == Calendar.Season.WINTER else 1.0)


## A trough or a nest that it can walk to.
func _station_near(knows: KeptAnimal, fits: Callable) -> Station:
	var best: Station
	var least := FINDS_WITHIN
	var pasture := pasture_of(knows)
	for station in _stations.all():
		var gap := station.global_position.distance_to(knows.at)
		if gap < least and fits.call(station) and (pasture == null or not pasture.is_closed or pasture.holds(station.global_position)):
			least = gap
			best = station
	return best


func _measure_around(at: Vector3) -> void:
	for knows in kept:
		if knows.at.distance_to(at) < Pasture.CELL * sqrt(Pasture.MOST_CELLS):
			_measure_again(knows)


func _measure_again(knows: KeptAnimal) -> void:
	if not _to_measure.has(knows):
		_to_measure.append(knows)


## A little of it in every frame. Those that stand in one pen share what is found.
func _measure() -> void:
	if _measuring == null:
		if _to_measure.is_empty():
			return
		_measuring = Pasture.new()
		_measuring.begin(_to_measure[0].at, _world, _buildings)
	_measuring.look_on(CELLS_A_FRAME)
	if not _measuring.is_done:
		return
	var first := true
	for knows: KeptAnimal in _to_measure.duplicate():
		if first or (_measuring.is_closed and _measuring.holds(knows.at)):
			_pastures[knows] = _measuring
			knows.pasture = _measuring
			_to_measure.erase(knows)
		first = false
	_measuring = null


## Knows all pastures now. For loading and for tests.
func measure_all() -> void:
	while not _to_measure.is_empty() or _measuring != null:
		_measure()


# Hour by hour.


func _on_hour(_day: int, _hour: int, _clock_hour: int) -> void:
	live(1.0)


## Everything that happens to them in so many hours.
func live(hours: float) -> void:
	var is_winter := _world.clock.season() == Calendar.Season.WINTER
	for knows: KeptAnimal in kept.duplicate():
		_eat_and_drink(knows, hours)
		if knows.live(hours, is_winter):
			_leave(knows, &"wild")
			continue
		if knows.body != null and is_instance_valid(knows.body):
			knows.body.grow_to(knows.grown)
			knows.body.health = maxf(knows.health * knows.body.full_health(), 1.0)
		if knows.is_own:
			_lay(knows)
			_have_young(knows, hours)
			_tell_of_need(knows)
		if _is_taken(knows, hours):
			_leave(knows, &"taken")


func _eat_and_drink(knows: KeptAnimal, hours: float) -> void:
	var days := hours / 24.0
	if knows.food < KeptAnimal.CONTENT:
		knows.food = minf(knows.food + days * 1.7 * grazing(knows), KeptAnimal.CONTENT)
	if _finds_water(knows):
		knows.water = maxf(knows.water, KeptAnimal.CONTENT)
	if knows.food >= 1.0 and knows.water >= 1.0:
		return
	var trough := _station_near(knows, func(station: Station) -> bool:
		return station.state.definition.is_for_animals and ((knows.water < 1.0 and station.state.water > 0.2) or (knows.food < 1.0 and _feed_in(station, knows) != Inventory.NO_SLOT)))
	if trough == null:
		return
	if knows.water < 1.0:
		var need := knows.kind.drinks_a_day * knows.kind.size_at(knows.grown)
		knows.water += trough.state.lap((KeptAnimal.CONTENT - knows.water) * need) / maxf(need, 0.01)
	var slot := _feed_in(trough, knows)
	while knows.food < 1.0 and slot != Inventory.NO_SLOT:
		var stack := trough.state.storage.take(slot, 1)
		knows.food = minf(knows.food + knows.kind.likes[stack.item.id] / knows.kind.size_at(knows.grown), KeptAnimal.MOST)
		slot = _feed_in(trough, knows)
	if knows.body != null and is_instance_valid(knows.body):
		knows.body.go_to(trough.global_position)


## The slot with what it likes best of all that lies in a trough.
func _feed_in(trough: Station, knows: KeptAnimal) -> int:
	var best := Inventory.NO_SLOT
	var most := 0.0
	for slot in trough.state.storage.size():
		var stack := trough.state.storage.stack_at(slot)
		if stack != null and knows.kind.likes.get(stack.item.id, 0.0) > most:
			most = knows.kind.likes[stack.item.id]
			best = slot
	return best


## Rain, snow, or a shore that it can walk to.
func _finds_water(knows: KeptAnimal) -> bool:
	if _world.weather.now.falling > 0.15:
		return true
	if _world.weather.ground.snow_at(_world.weather.warmth_of(knows.at)) > 0.05:
		return true
	var pasture := pasture_of(knows)
	var is_pen := pasture != null and pasture.is_closed
	for far: float in ([2.0, 5.0, 9.0] if is_pen else [6.0, 14.0, SCENTS_WATER]):
		for i in 8:
			var way := Vector2.from_angle(i * TAU / 8.0) * far
			var spot := Vector3(knows.at.x + way.x, knows.at.y, knows.at.z + way.y)
			if _world.water_depth(spot.x, spot.z) > 0.03 and not _world.sampler.is_salt_water(spot.x, spot.z) and (not is_pen or pasture.holds(spot)):
				return true
	return false


func _lay(knows: KeptAnimal) -> void:
	for product in knows.kind.products:
		if not product.is_laid or not knows.gives(product) or not knows.is_ready(product):
			continue
		var nest := _nest_near(knows)
		if nest != null and nest.state.output.count_of(product.item.id) < MOST_EGGS:
			if nest.state.output.add(product.item, product.amount) == 0:
				knows.take(product)
			continue
		var lying := _pickups.near(knows.at, 6.0).filter(func(pickup: ItemPickup) -> bool: return pickup.stack.item == product.item)
		if lying.size() < LOOSE_EGGS:
			_pickups.drop(ItemStack.new(product.item, product.amount), knows.at + Vector3.UP * 0.05, knows.yaw)
			knows.take(product)


func _nest_near(knows: KeptAnimal) -> Station:
	return _station_near(knows, func(station: Station) -> bool: return station.state.definition.is_nest)


func _have_young(knows: KeptAnimal, hours: float) -> void:
	if not knows.is_grown() or knows.is_male():
		return
	if knows.carrying >= 1.0:
		_give_birth(knows)
	elif knows.carrying <= 0.0 and mating_problem(knows).is_empty() and _random.randf() < MATES_AN_HOUR * hours:
		if knows.kind.broods:
			_nest_near(knows).state.output.remove(_egg_of(knows.kind).id, knows.kind.litter.y)
		knows.carrying = 0.001


static func _egg_of(kind: SpeciesDefinition) -> ItemDefinition:
	for product in kind.products:
		if product.is_laid:
			return product.item
	return null


## Why it will not have young, or nothing. The panel says so as well.
func mating_problem(knows: KeptAnimal) -> String:
	if knows.wellbeing() < 1.0 or knows.food < 0.6:
		return "It has to be well fed first"
	if _world.clock.season() == Calendar.Season.WINTER:
		return "Not in winter"
	if own().size() >= MOST:
		return "You cannot look after more animals"
	var has_mate := kept.any(func(other: KeptAnimal) -> bool:
		return other.is_own and other.kind == knows.kind and other.is_male() and other.is_grown() and other.at.distance_to(knows.at) < MATES_WITHIN)
	if not has_mate:
		return "It needs a %s nearby" % knows.kind.male_name.to_lower()
	var pasture := pasture_of(knows)
	if pasture != null and pasture.is_closed:
		var heads := kept.filter(func(other: KeptAnimal) -> bool: return other.kind == knows.kind and pasture.holds(other.at)).size()
		if (heads + 1) * knows.kind.pasture_m2 * 0.35 > pasture.area():
			return "The pen is too small for more"
	if knows.kind.broods:
		var nest := _nest_near(knows)
		if nest == null:
			return "It needs a nest nearby"
		if nest.state.output.count_of(_egg_of(knows.kind).id) < knows.kind.litter.y:
			return "Leave %d eggs in the nest for it to sit on" % knows.kind.litter.y
	return ""


func _give_birth(knows: KeptAnimal) -> void:
	knows.carrying = 0.0
	var many := mini(_random.randi_range(knows.kind.litter.x, knows.kind.litter.y), MOST - own().size())
	var first: KeptAnimal
	for i in many:
		var models := knows.kind.models.size()
		var look := (_random.randi() % models) + models * floori(float(knows.look) / models)
		var way := Vector2.from_angle(_random.randf() * TAU) * knows.kind.length_m * 0.6
		var young := add(knows.kind, look, knows.at + Vector3(way.x, 0.0, way.y), 0.0)
		young.home = knows.home
		young.order = knows.order
		young.food = 1.0
		first = young if first == null else first
		gained.emit(young, true)
	if first != null:
		notified.emit("%s has %s" % [knows.display_name(), "a %s: %s" % [first.title().to_lower(), first.given_name] if many == 1 else "%d %ss" % [many, first.title().to_lower()]])


func _tell_of_need(knows: KeptAnimal) -> void:
	if knows.needs_care():
		_say("%s is %s" % [knows.display_name(), "thirsty" if knows.water <= 0.0 else "hungry"], "need %s" % knows.given_name)


func _say(text: String, about: String) -> void:
	var now := _world.clock.lived_minutes()
	if now - _said.get(about, -INF) > SAYS_AGAIN * 60.0:
		_said[about] = now
		notified.emit(text)


## By night hunters look for those that nobody guards. Near the player they do it in the open,
## as bodies; see Wildlife.
func _is_taken(knows: KeptAnimal, hours: float) -> bool:
	var person := _wildlife.presence
	if person.is_spared or (knows.body != null and not person.is_asleep) or not knows.is_own or DayNight.daylight(_world.clock.sun_hour()) > 0.3 or is_safe(knows):
		return false
	var around := 0.0
	var square := _wildlife.habitat.square_at(knows.at.x, knows.at.z)
	for index in _wildlife.habitat.species.size():
		if _wildlife.habitat.species[index].prey.has(knows.kind.id):
			around += _wildlife.population.numbers[index][square]
	if around < 0.5 or _random.randf() > TAKEN_AN_HOUR * hours * clampf(around / 2.0, 0.3, 2.0):
		return false
	for station in _stations.all():
		if station.state.is_lit and station.state.definition.scares() and station.global_position.distance_to(knows.at) < FIRE_GUARDS:
			return false
	return true


func _leave(knows: KeptAnimal, why: StringName) -> void:
	_forget(knows)
	var name_ := knows.display_name()
	if knows.body != null and is_instance_valid(knows.body):
		if why == &"taken":
			_wildlife.remove_body(knows.body)
		else:
			knows.body.kept = null
			_wildlife.let_loose(knows.body)
	elif why != &"taken":
		_wildlife.population.add_one(_wildlife.habitat.index_of(knows.kind.id), _wildlife.habitat.square_at(knows.at.x, knows.at.z))
	knows.body = null
	if knows.is_own:
		match why:
			&"taken":
				notified.emit("%s is gone. Hunters came in the night" % name_)
			&"wild":
				notified.emit("%s went back to the wild. Nobody looked after it" % name_)
			&"let_go":
				notified.emit("%s is free again" % name_)
		_drop_gear(knows)
	lost.emit(knows, why)


func _forget(knows: KeptAnimal) -> void:
	kept.erase(knows)
	_pastures.erase(knows)
	_to_measure.erase(knows)


## Halter and bags stay behind, with all that was in them.
func _drop_gear(knows: KeptAnimal) -> void:
	var at := knows.at + Vector3.UP * 0.3
	if knows.has_halter:
		_pickups.drop(ItemStack.new(Session.catalogue.find(&"halter")), at, knows.yaw)
	if knows.bags != null:
		_pickups.drop(ItemStack.new(Session.catalogue.find(&"saddlebags")), at + Vector3(0.4, 0.0, 0.2), knows.yaw)
		for slot in knows.bags.size():
			var stack := knows.bags.take(slot)
			if stack != null:
				_pickups.drop(stack, at + Vector3(_random.randf_range(-0.7, 0.7), 0.0, _random.randf_range(-0.7, 0.7)))
	knows.has_halter = false
	knows.bags = null


func _on_death(animal: Animal, by_person: bool) -> void:
	var knows := animal.kept
	if knows == null:
		return
	animal.kept = null
	knows.at = animal.global_position
	knows.body = null
	animal.show_gear(false, false)
	_forget(knows)
	if knows.is_own:
		_drop_gear(knows)
		if not by_person:
			notified.emit("%s was killed" % knows.display_name())
	lost.emit(knows, &"died")


# Bodies.


func _herd_of(kind: SpeciesDefinition) -> Herd:
	if not _herds.has(kind.id):
		var herd := Herd.new()
		herd.kind = kind
		herd.index = _wildlife.habitat.index_of(kind.id)
		herd.number = -1
		_herds[kind.id] = herd
	return _herds[kind.id]


func _remember_places() -> void:
	for knows in kept:
		if knows.body == null or not is_instance_valid(knows.body):
			continue
		var before := Pasture.cell_of(knows.at)
		knows.at = knows.body.global_position
		knows.yaw = knows.body.yaw()
		knows.health = knows.body.health / knows.body.full_health()
		# Whoever left the pen it was in stands somewhere else now.
		var pasture := pasture_of(knows)
		if before != Pasture.cell_of(knows.at) and pasture != null and pasture.is_done and pasture.is_closed and not pasture.holds(knows.at):
			_measure_again(knows)
		elif pasture == null or (not pasture.is_closed and pasture.middle.distance_to(knows.at) > 12.0 and not _buildings.near(knows.at, 20.0).is_empty()):
			_measure_again(knows)


func _show_and_hide() -> void:
	var person := _wildlife.presence
	if person.is_travelling:
		return
	var brought := 0
	for knows in kept:
		var within := Wildlife.shown_within(knows.kind)
		var gap := knows.at.distance_to(person.at)
		if knows.is_own and knows.order == KeptAnimal.Order.FOLLOW and gap > LEFT_BEHIND:
			_catch_up(knows)
			gap = knows.at.distance_to(person.at)
		if knows.body == null and gap < within and brought < BODIES_AT_ONCE:
			brought += 1
			_give_body(knows)
		elif knows.body != null and gap > within + LEAVES_BEYOND:
			_wildlife.remove_body(knows.body)
			knows.body = null


func _give_body(knows: KeptAnimal) -> void:
	knows.body = _wildlife.new_body(_herd_of(knows.kind), knows.look, knows.at, knows.yaw)
	knows.body.kept = knows
	knows.body.grow_to(knows.grown)
	knows.body.health = maxf(knows.health * knows.body.full_health(), 1.0)
	knows.body.show_gear(knows.has_halter, knows.bags != null)


## Comes after the player where nobody sees it.
func _catch_up(knows: KeptAnimal) -> void:
	var person := _wildlife.presence
	if knows.body != null and _wildlife.is_seen(knows.at):
		return
	for attempt in 10:
		var back := -person.facing.rotated(Vector3.UP, _random.randf_range(-1.1, 1.1)) * _random.randf_range(CATCHES_UP_AT.x, CATCHES_UP_AT.y)
		var spot := person.at + Vector3(back.x, 0.0, back.z)
		spot.y = _world.height_at(spot.x, spot.z)
		if _wildlife.is_good_place(knows.kind, spot) and not _wildlife.is_seen(spot) and _buildings.near(spot, 3.0).is_empty():
			knows.at = spot
			if knows.body != null:
				knows.body.be_at(spot)
			return


## The night or the way is over. Whoever comes along stands around the player again.
func gather() -> void:
	for knows in followers():
		if knows.at.distance_to(_wildlife.presence.at) > 14.0:
			for attempt in 12:
				var way := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(4.0, 9.0)
				var spot := _wildlife.presence.at + Vector3(way.x, 0.0, way.y)
				spot.y = _world.height_at(spot.x, spot.z)
				if _wildlife.is_good_place(knows.kind, spot):
					knows.at = spot
					if knows.body != null:
						knows.body.be_at(spot)
					break


func _make_themselves_heard(delta: float) -> void:
	var sun := _world.clock.sun_hour()
	var is_dawn := sun > 5.2 and sun < 7.0
	if not is_dawn:
		_crowed = false
	elif not _crowed:
		_crowed = true
		for knows in kept:
			if knows.is_own and knows.body != null and knows.kind.dawn_sound != &"" and knows.is_male() and knows.is_grown():
				knows.body.sing(&"crow")
				called.emit(knows.kind.dawn_sound, knows.at + Vector3.UP * 0.4, 0.0)
				break
	_call_wait -= delta
	if _call_wait > 0.0:
		return
	_call_wait = _random.randf_range(14.0, 40.0)
	var near := kept.filter(func(knows: KeptAnimal) -> bool: return knows.body != null and knows.at.distance_to(_wildlife.presence.at) < 30.0)
	if near.is_empty():
		return
	var one: KeptAnimal = near[_random.randi() % near.size()]
	if _random.randf() < one.kind.wakefulness(sun) or one.needs_care():
		called.emit(one.kind.call_sound if one.is_grown() or one.kind.young_sound == &"" else one.kind.young_sound, one.at + Vector3.UP * one.kind.height_m * 0.8, -4.0)


# Saving.


func to_data() -> Array:
	_remember_places()
	return kept.map(func(knows: KeptAnimal) -> Dictionary: return knows.to_data())


func load_data(data: Variant, catalogue: ItemCatalogue) -> PackedStringArray:
	var problems: PackedStringArray = []
	for knows in kept:
		if knows.body != null and is_instance_valid(knows.body):
			_wildlife.remove_body(knows.body)
	kept.clear()
	_pastures.clear()
	_to_measure.clear()
	_measuring = null
	_look_wait = 0.0
	if not data is Array:
		return problems
	for entry: Variant in data:
		if not entry is Dictionary or kept.size() >= MOST * 2:
			continue
		var knows := KeptAnimal.from_data(entry, _wildlife.habitat.species, catalogue, problems)
		if knows != null:
			kept.append(knows)
			_measure_again(knows)
	return problems
