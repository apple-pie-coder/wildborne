class_name Wildlife
extends Node3D
## The animals around the player. The whole island is only numbers (Population). This gives
## bodies to those near enough to be seen and takes them back when they are far away.
## It knows the player only as a Presence and reports through signals.

signal called(sound: StringName, at: Vector3, volume_db: float)
## Whoever hears it writes into the bite what became of it.
signal person_bitten(bite: Bite)
signal died(animal: Animal, by_person: bool)
## A hunter found someone who sleeps without fire or walls.
signal sleeper_found(kind: SpeciesDefinition)
## Something throws itself against a door. `is_barred` holds against anything.
signal door_pushed(at: Vector3, is_barred: bool, is_first: bool)
## They cross the way of somebody who travels. `meet_hunters` brings them there.
signal traveller_met(kind: SpeciesDefinition)

const MOST_BODIES := 36
const LOOK_SECONDS := 0.25
## Nobody appears closer than this, or closer than half of it behind the player's back.
const OUT_OF_SIGHT := 60.0
const LEAVES_BEYOND := 28.0
## In-game minutes until nothing is left of the dead.
const GONE_AFTER := 36.0 * 60.0
## Seconds of pushing that a door without a bar holds, and how quickly it is firm again.
const DOOR_HOLDS := 7.0
const DOOR_RECOVERS := 0.25
const FIRE_KEEPS_AWAY := 9.0
const PERSON_RADIUS := 0.28
## Share of its height that still lies in the way of the living.
const FALLEN_HEIGHT := 0.45
## The young of the year: from which part of it on there are some, by when they are grown, and
## how many of a herd, leaving out the first.
const YOUNG_FROM := 0.04
const GROWN_BY := 0.74
const YOUNG_SHARE := 0.42

var world: GameWorld
var buildings: BuildingField
var stations: StationField
var trails: TrailField
var habitat: Habitat
var population: Population
var footing: Footing
var presence := Presence.new()
## Looks after those that know the player.
var livestock: Livestock
## What the player sees through. Without it everything counts as seen.
var viewer: Camera3D
var animals: Array[Animal] = []
var carcasses: Array[Animal] = []
var herds: Array[Herd] = []

var _plans: Dictionary[Vector2i, HerdPlan] = {}
## The next look may put animals anywhere, because the screen was dark.
var _is_fresh: bool = true
## Seconds that something has been pushing against a door.
var _pushed: Dictionary[PlacedPart, float] = {}
var _attention: float = 0.0
var _look_wait: float = 0.0
var _turn: int = 0
var _task: int = -1
var _random := RandomNumberGenerator.new()


## The herds of one species in one square: how many heads each has, and where they stay today.
class HerdPlan:
	var day: int = -1
	var count: int = -1
	var sizes := PackedInt32Array()
	## Only those that were asked for. Null where no place was found.
	var homes: Dictionary[int, Variant] = {}


## Await this. Looks over the whole island for places to live.
func setup(p_world: GameWorld, p_buildings: BuildingField, p_stations: StationField) -> void:
	world = p_world
	buildings = p_buildings
	stations = p_stations
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	footing = Footing.new(world, buildings, stations)
	# What stands beside an animal is looked up now and then only, and has just changed.
	buildings.built.connect(func(_placed: PlacedPart, at: Vector3) -> void: _look_again(at))
	stations.child_entered_tree.connect(func(_station: Node) -> void: _look_again.call_deferred(presence.at))
	trails = TrailField.new()
	add_child(trails)
	trails.setup(world)
	habitat = Habitat.new(Habitat.load_species(), world.sampler.half_size)
	_task = WorkerThreadPool.add_task(habitat.measure.bind(world.sampler), true, "Find homes for animals")
	while not WorkerThreadPool.is_task_completed(_task):
		await get_tree().process_frame
	_end_task()
	population = Population.new(habitat)
	population.season_days = world.clock.season_days
	population.day = world.clock.lived_day()
	world.clock.hour_lived.connect(_on_hour)


func _exit_tree() -> void:
	_end_task()


func _end_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Call every frame.
func advance(delta: float) -> void:
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = LOOK_SECONDS
		_send_away()
		_bring_near()
		_is_fresh = false
	footing.person = Vector3.ZERO if presence.is_dead or presence.is_travelling or presence.is_riding else Vector3(presence.at.x, presence.at.z, PERSON_RADIUS)
	for herd in herds:
		_guide(herd, delta)
	for list: Array[Animal] in [animals.duplicate(), carcasses]:
		for animal: Animal in list:
			var distance := presence.at.distance_to(animal.global_position)
			var is_seen := viewer == null or distance < 6.0 or viewer.is_position_in_frustum(animal.global_position + Vector3.UP * animal.kind.height_m * 0.5)
			animal.tick(delta, distance, is_seen)
	trails.advance()
	for door: PlacedPart in _pushed.keys():
		_pushed[door] -= delta * DOOR_RECOVERS
		if _pushed[door] <= 0.0:
			_pushed.erase(door)
	var attention := move_toward(_attention, 1.0 if presence.is_crouching else 0.0, delta * 2.0)
	if attention != _attention:
		_attention = attention
		trails.set_attention(attention)


func _look_again(at: Vector3) -> void:
	for animal in animals:
		if animal.global_position.distance_to(at) < Footing.KEPT_WITHIN * 2.0:
			look_around(animal)


## How far somebody standing at `at` has to go to be out of every animal, living or dead.
func way_out(at: Vector3) -> Vector3:
	var out := Vector2.ZERO
	for list: Array[Animal] in [animals, carcasses]:
		for animal: Animal in list:
			var kind := animal.kind
			var there := animal.global_position
			var high := kind.height_m * (FALLEN_HEIGHT if animal.is_dead() else 1.0)
			if kind.lives_in_water() or absf(there.x - at.x) + absf(there.z - at.z) > 3.0 or at.y > there.y + high or at.y + 1.7 < there.y:
				continue
			# From nose to tail it is a line with a thickness.
			var half := maxf(kind.length_m * 0.42 - kind.radius_m, 0.0)
			var along := Vector2(animal.ahead().x, animal.ahead().z)
			var gap := Vector2(at.x - there.x, at.z - there.z) + out
			var side := gap - along * clampf(gap.dot(along), -half, half)
			var need := PERSON_RADIUS + kind.radius_m * 0.85
			if side.length_squared() < need * need:
				var way := side.normalized() if side.length() > 0.01 else along.orthogonal()
				out += way * (need - side.length())
	return Vector3(out.x, 0.0, out.y)


## Everyone goes, and at the next look others may stand there. For sleep and long jumps.
func start_afresh() -> void:
	for herd in herds.duplicate():
		_hide(herd)
	_is_fresh = true
	_look_wait = 0.0


## Hunters of this kind stand around, not far off.
func meet_hunters(kind: SpeciesDefinition) -> void:
	_come(habitat.index_of(kind.id), habitat.square_at(presence.at.x, presence.at.z))


## The animals that go for the person at this moment, or wait for their turn.
func attackers() -> Array[Animal]:
	return animals.filter(func(animal: Animal) -> bool: return animal.is_after_person() and not animal.is_dead())


## Something is after the player right now.
func is_person_hunted() -> bool:
	return animals.any(func(animal: Animal) -> bool:
		return animal.hunts_person and (animal.state == AnimalMind.State.STALK or animal.state == AnimalMind.State.ATTACK))


## How far away bodies of a kind are shown.
static func shown_within(kind: SpeciesDefinition) -> float:
	return 38.0 if kind.medium == SpeciesDefinition.Medium.UNDERWATER else clampf(70.0 + kind.height_m * 70.0, 80.0, 150.0)


## Living animals and dead ones that lie within reach.
## How near the closest wakeful hunter of people is: 0 far away, 1 right here.
func danger_at(at: Vector3) -> float:
	var most := 0.0
	for animal in animals:
		if animal.kind.temper == SpeciesDefinition.Temper.HUNTER and not animal.is_dead():
			most = maxf(most, 1.0 - smoothstep(45.0, 110.0, animal.global_position.distance_to(at)))
	return most


## Whether something is after the person: 1 it attacks, 0.7 it stalks, less when a hunter is only close.
func threat() -> float:
	var most := 0.5 * danger_at(presence.at)
	for animal in animals:
		if animal.hunts_person and animal.state == AnimalMind.State.ATTACK:
			return 1.0
		if animal.hunts_person and animal.state == AnimalMind.State.STALK:
			most = maxf(most, 0.7)
	return most


func carcasses_near(at: Vector3, reach: float) -> Array[Animal]:
	return carcasses.filter(func(animal: Animal) -> bool: return animal.global_position.distance_to(at) < reach + animal.kind.length_m * 0.4)


## The living animal that a line meets first, as {"animal", "share", "zone", "point"}, or empty.
func met_by(from: Vector3, to: Vector3) -> Dictionary:
	var best := {}
	var reach := from.distance_to(to)
	for animal in animals:
		if animal.global_position.distance_to(from) > reach + animal.kind.length_m + 1.0:
			continue
		var hit := animal.met_by(from, to)
		if not hit.is_empty() and (best.is_empty() or hit["share"] < best["share"]):
			best = hit
			best["animal"] = animal
	return best


## Something happened close by. They look, and those that are shy run.
func alarm_near(at: Vector3, reach: float, danger: Vector3) -> void:
	for animal in animals:
		if animal.kind.medium != SpeciesDefinition.Medium.UNDERWATER and animal.global_position.distance_to(at) < reach:
			animal.startle(danger, 0.1 + animal.global_position.distance_to(at) * 0.02)


## Cuts up a dead animal a little further. Returns what it gave once that is done.
func butcher(carcass: Animal, effort: float) -> Dictionary[ItemDefinition, int]:
	var given: Dictionary[ItemDefinition, int] = {}
	carcass.work_done += effort
	if carcass.work_done < carcass.kind.butcher_work:
		return given
	var random := RandomNumberGenerator.new()
	random.seed = hash([world.sampler.world_seed, String(carcass.kind.id), roundi(carcass.died_at * 10.0)])
	for part in roll_yields(carcass.kind, random, 1.0 - carcass.eaten, carcass.size()):
		given[part[0]] = given.get(part[0], 0) + part[1]
	for id in carcass.arrows:
		var item := Session.catalogue.find(id)
		given[item] = given.get(item, 0) + 1
	remove_carcass(carcass)
	return given


## [item, amount] pairs. `left` is the share of the meat that nobody ate yet, and `size` that of
## a young one beside a grown one.
static func roll_yields(kind: SpeciesDefinition, random: RandomNumberGenerator, left: float = 1.0, size: float = 1.0) -> Array[Array]:
	var found: Array[Array] = []
	for part in kind.yields:
		var amount := roundi(random.randi_range(part.minimum, part.maximum) * size)
		if part.item.is_consumable():
			amount = roundi(amount * left)
		if random.randf() < part.chance and amount > 0:
			found.append([part.item, amount])
	return found


func remove_carcass(carcass: Animal) -> void:
	carcasses.erase(carcass)
	carcass.queue_free()


## Puts a new herd somewhere, whatever the numbers say. For traps, hunters at night and tests.
func summon(id: StringName, at: Vector3, size: int = 1) -> Herd:
	var index := habitat.index_of(id)
	return _show(index, habitat.square_at(at.x, at.z), -1 - (_random.randi() & 0xffff), size, at) if index >= 0 else null


# Those that know the player.


## It leaves its wild herd for one that is looked after.
func hand_over(animal: Animal, to: Herd) -> void:
	population.take_one(animal.herd.index, animal.herd.square)
	var before := animal.herd
	before.remove(animal)
	if before.members.is_empty():
		herds.erase(before)
	animal.herd = to
	to.members.append(animal)


## It is wild again, and alone for now.
func let_loose(animal: Animal) -> void:
	var square := habitat.square_at(animal.global_position.x, animal.global_position.z)
	population.add_one(animal.herd.index, square)
	var kind := animal.herd.index
	animal.herd.remove(animal)
	var herd := _new_herd(kind, square, -1 - (_random.randi() & 0xffff), animal.global_position)
	animal.herd = herd
	herd.members.append(animal)
	animal.show_gear(false, false)


func new_body(herd: Herd, look: int, at: Vector3, yaw: float) -> Animal:
	return _give_body(herd, look, at, yaw)


func remove_body(animal: Animal) -> void:
	animal.herd.remove(animal)
	animals.erase(animal)
	animal.queue_free()


func is_good_place(kind: SpeciesDefinition, at: Vector3) -> bool:
	return _is_good_place(kind, at) and world.sampler.is_inside(at.x, at.z)


## Whether the player has a place in view, however far away.
func is_seen(at: Vector3) -> bool:
	return viewer != null and viewer.is_position_in_frustum(at + Vector3.UP * 0.5)


func _wild_bodies() -> int:
	return animals.reduce(func(sum: int, animal: Animal) -> int: return sum + (1 if animal.kept == null else 0), 0)


# What an animal asks and tells.


func call_out(animal: Animal, sound: StringName, volume_db: float) -> void:
	if sound != &"":
		called.emit(sound, animal.global_position + Vector3.UP * animal.kind.height_m * 0.8, volume_db)


func on_death(animal: Animal, by_person: bool) -> void:
	if animal.kept == null:
		population.take_one(animal.herd.index, animal.herd.square, not by_person)
	animals.erase(animal)
	carcasses.append(animal)
	animal.died_at = world.clock.lived_minutes()
	animal.herd.remove(animal)
	if animal.herd.members.is_empty():
		herds.erase(animal.herd)
	died.emit(animal, by_person)


## Hunters come for people by night, when hungry, in numbers, and when someone is weak.
func is_person_tempting(animal: Animal) -> bool:
	if presence.is_dead or presence.is_spared or animal.herd.shyness > 0.0:
		return false
	var pack := animal.herd.members.size()
	return pack >= 2 and animal.facts.hunger * 0.5 + (1.0 - presence.light) * 0.5 + presence.weakness * 0.4 + (pack - 2) * 0.1 > 0.85


## One more push against a door that is not barred. It gives way in the end.
func push_door(building: Building, door: PlacedPart, from: Vector3, seconds: float) -> void:
	var done: float = _pushed.get(door, 0.0)
	_pushed[door] = done + seconds
	door_pushed.emit(building.frame * door.centre(), door.is_barred, done <= 0.0)
	if not door.is_barred and done + seconds >= DOOR_HOLDS and buildings.force_door(building, door, from):
		_pushed.erase(door)


## A fire near the place it wants to reach, or a torch in the hand of the person there.
func has_flame_near(place: Vector3, at: Vector3) -> bool:
	if presence.has_flame and place.distance_to(presence.at) < 6.0:
		return true
	for station in stations.all():
		if station.state.is_lit and station.state.definition.scares() and minf(station.global_position.distance_to(place), station.global_position.distance_to(at)) < FIRE_KEEPS_AWAY:
			return true
	return false


## A dead animal that this one would eat, or INF.
func meal_near(animal: Animal) -> Vector3:
	var best := Vector3.INF
	for carcass in carcasses:
		var gap := carcass.global_position.distance_to(animal.global_position)
		if animal.kind.prey.has(carcass.kind.id) and carcass.eaten < 1.0 and gap < 30.0 and (best == Vector3.INF or gap < best.distance_to(animal.global_position)):
			best = carcass.global_position
	return best


## A hunter eats from the dead animal beside it.
func eat(animal: Animal, share: float) -> void:
	for carcass in carcasses:
		if animal.kind.prey.has(carcass.kind.id) and carcass.global_position.distance_to(animal.global_position) < 2.5:
			carcass.eaten = minf(carcass.eaten + share, 1.0)
			return


func bite_person(animal: Animal) -> Bite:
	var bite := Bite.new(animal, animal.kind, animal.global_position)
	person_bitten.emit(bite)
	if bite.backfires > 0.0:
		animal.hurt(bite.backfires, presence.at, true)
	return bite


func look_around(animal: Animal) -> void:
	footing.look_around(animal.around, animal.global_position, animal.kind)


func leave_mark(animal: Animal, left: bool, distance: float) -> void:
	if distance < TrailField.LAID_WITHIN and animal.kind.track != SpeciesDefinition.Track.NONE:
		var side := animal.ahead().cross(Vector3.UP) * animal.kind.radius_m * (0.45 if left else -0.45)
		trails.add(animal.kind.track, animal.global_position + side, animal.yaw(), animal.kind.track_size_m)
	if animal.bleeding > 0.0 and distance < TrailField.LAID_WITHIN:
		trails.bleed(animal.global_position, clampf(animal.bleeding / Animal.BLEED_SECONDS, 0.3, 1.0))


## Towards the shallower water.
func shore_way(animal: Animal) -> Vector2:
	var at := animal.global_position
	var best := Vector2.ZERO
	var least := INF
	for i in 8:
		var way := Vector2.from_angle(i * TAU / 8.0)
		for far: float in [4.0, 14.0]:
			var depth := world.water_depth(at.x + way.x * far, at.z + way.y * far) + far * 0.05
			if depth < least:
				least = depth
				best = way
	return best


# Saving.


func to_data() -> Dictionary:
	return {
		"population": population.to_data(),
		"herds": herds.map(func(herd: Herd) -> Dictionary: return herd.to_data()),
		"carcasses": carcasses.map(func(carcass: Animal) -> Dictionary: return carcass.to_data()),
	}


## Whatever makes no sense is left out. The animals that come instead are as good.
func load_data(data: Variant) -> void:
	start_afresh()
	for carcass in carcasses:
		carcass.queue_free()
	carcasses.clear()
	_plans.clear()
	population = Population.new(habitat)
	population.season_days = world.clock.season_days
	population.day = world.clock.lived_day()
	if not data is Dictionary:
		return
	if data.get("population") is Dictionary:
		population.load_data(data["population"])
	if data.get("herds") is Array:
		for entry: Variant in data["herds"]:
			_load_herd(entry)
	if data.get("carcasses") is Array:
		for entry: Variant in data["carcasses"]:
			_load_carcass(entry)


func _load_herd(entry: Variant) -> void:
	if not entry is Dictionary or not entry.get("members") is Array:
		return
	var index := habitat.index_of(Saved.name(entry, "kind"))
	var home: Variant = place_in(entry.get("home"))
	var members: Array = (entry["members"] as Array).filter(func(member: Variant) -> bool: return member is Dictionary and place_in(member.get("at")) is Vector3)
	if index < 0 or not home is Vector3 or members.is_empty():
		return
	var herd := _new_herd(index, Saved.whole(entry, "square", 0, 0, habitat.side * habitat.side - 1), Saved.whole(entry, "number"), home)
	for member: Dictionary in members:
		var animal := _give_body(herd, Saved.whole(member, "look", 0, 0), place_in(member["at"]), Saved.number(member, "turn"))
		animal.grow_to(Saved.number(member, "grown", 1.0, 0.0, 1.0))
		animal.health = Saved.number(member, "health", animal.full_health(), 1.0, animal.full_health())
		animal.facts.hunger = Saved.number(member, "hunger", animal.facts.hunger, 0.0, 1.0)


func _load_carcass(entry: Variant) -> void:
	if not entry is Dictionary:
		return
	var index := habitat.index_of(Saved.name(entry, "kind"))
	var at: Variant = place_in(entry.get("at"))
	if index < 0 or not at is Vector3:
		return
	var herd := Herd.new()
	herd.kind = habitat.species[index]
	herd.home = at
	var animal := Animal.new()
	animal.herd = herd
	add_child(animal)
	animal.setup(self, herd.kind, Saved.whole(entry, "look", 0, 0), at, Saved.number(entry, "turn"), 1)
	animal.grow_to(Saved.number(entry, "grown", 1.0, 0.0, 1.0))
	animal.lie_dead(Saved.number(entry, "died", world.clock.lived_minutes()))
	animal.work_done = Saved.number(entry, "work", 0.0, 0.0)
	animal.eaten = Saved.number(entry, "eaten", 0.0, 0.0, 1.0)
	if entry.get("arrows") is Array:
		for id: Variant in entry["arrows"]:
			if Session.catalogue.has(StringName(str(id))):
				animal.arrows.append(StringName(str(id)))
	look_around(animal)
	carcasses.append(animal)


static func place_in(at: Variant) -> Variant:
	return Saved.point(at)


# Coming and going.


func _send_away() -> void:
	for herd in herds.duplicate():
		if herd.centre().distance_to(presence.at) > shown_within(herd.kind) + LEAVES_BEYOND:
			_hide(herd)


func _hide(herd: Herd) -> void:
	var plan: HerdPlan = _plans.get(Vector2i(herd.index, herd.square))
	var centre := herd.centre()
	# Those who fled stay where they ran to until tomorrow.
	if plan != null and herd.number >= 0 and centre.distance_to(herd.home) > 40.0 and _suits(herd.kind, Vector2(centre.x, centre.z)) > 0.0:
		plan.homes[herd.number] = centre
	for animal in herd.members:
		animals.erase(animal)
		animal.queue_free()
	herds.erase(herd)


func _bring_near() -> void:
	var here := Vector2(presence.at.x, presence.at.z)
	for index in habitat.species.size():
		var kind := habitat.species[index]
		# One kind after the other, unless the screen is dark.
		if not _is_fresh and _turn % habitat.species.size() != index:
			continue
		var within := shown_within(kind)
		var squares := PackedInt32Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var square := habitat.square_at(here.x + corner.x * within, here.y + corner.y * within)
			if not squares.has(square):
				squares.append(square)
		for square in squares:
			var plan := _plan_for(index, square)
			for number in plan.sizes.size():
				if _is_shown(index, square, number):
					continue
				var home: Variant = _home_in(plan, index, square, number)
				if not home is Vector3 or not _may_appear(kind, home, within):
					continue
				if _wild_bodies() + plan.sizes[number] > MOST_BODIES:
					return
				_show(index, square, number, plan.sizes[number], home)
	_turn += 1


func _may_appear(kind: SpeciesDefinition, home: Vector3, within: float) -> bool:
	var gap := home.distance_to(presence.at)
	if gap > within or not buildings.near(home, 16.0).is_empty() or world.places.taken_by(Vector2(home.x, home.z), 3.0) != null:
		return false
	if kind.medium == SpeciesDefinition.Medium.UNDERWATER:
		return true
	if kind.medium == SpeciesDefinition.Medium.SURFACE and not world.ice.is_open(home.x, home.z):
		# They leave for the winter and are back when the ice has gone.
		return false
	if _is_fresh:
		return gap > 22.0
	return gap > OUT_OF_SIGHT or (gap > OUT_OF_SIGHT * 0.5 and viewer != null and not viewer.is_position_in_frustum(home))


func _is_shown(index: int, square: int, number: int) -> bool:
	return herds.any(func(herd: Herd) -> bool: return herd.index == index and herd.square == square and herd.number == number)


## Deals the animals of a square out to herds. The same numbers always give the same herds.
func _plan_for(index: int, square: int) -> HerdPlan:
	var key := Vector2i(index, square)
	if not _plans.has(key):
		_plans[key] = HerdPlan.new()
	var plan := _plans[key]
	var today := world.clock.lived_day()
	if plan.day != today:
		plan.day = today
		plan.homes.clear()
	var count := population.count(index, square)
	if plan.count != count:
		plan.count = count
		plan.sizes.clear()
		var random := RandomNumberGenerator.new()
		random.seed = hash([world.sampler.world_seed, index, square])
		var size := habitat.species[index].herd_size
		while count > 0:
			var heads := mini(random.randi_range(size.x, size.y), count)
			plan.sizes.append(heads)
			count -= heads
	return plan


func _home_in(plan: HerdPlan, index: int, square: int, number: int) -> Variant:
	if plan.homes.has(number):
		return plan.homes[number]
	var kind := habitat.species[index]
	var random := RandomNumberGenerator.new()
	random.seed = hash([world.sampler.world_seed, index, square, number, plan.day])
	var corner := habitat.corner_of(square)
	var size := minf(Habitat.SQUARE, world.sampler.half_size * 2.0)
	var home: Variant = null
	var best := 0.0
	# Water is small and has to be searched for longer.
	for i in (48 if kind.lives_in_water() else 14):
		var at := corner + Vector2(random.randf(), random.randf()) * size
		var worth := _suits(kind, at) * random.randf_range(0.4, 1.0)
		if worth > best:
			best = worth
			home = Vector3(at.x, world.sampler.height(at.x, at.y), at.y)
			if i >= 5 and kind.lives_in_water():
				break
	plan.homes[number] = home
	return home


func _suits(kind: SpeciesDefinition, at: Vector2) -> float:
	return Habitat.suits(kind, world.sampler, at, world.sampler.sample(at.x, at.y)) if world.sampler.is_inside(at.x, at.y) else 0.0


func _show(index: int, square: int, number: int, size: int, home: Vector3) -> Herd:
	var herd := _new_herd(index, square, number, home)
	var kind := herd.kind
	var spread := kind.length_m * 1.3 * sqrt(size) + 0.8
	for i in size:
		var at := home
		for attempt in 10:
			var beside := home + Vector3(_random.randf_range(-spread, spread), 0.0, _random.randf_range(-spread, spread)) * (0.0 if size == 1 and attempt == 0 else 1.0)
			if _is_good_place(kind, beside):
				at = beside
				break
		var born := _young_in(kind, square, number, i) if number >= 0 else 1.0
		# A fawn never has antlers.
		_give_body(herd, _look_of(kind, square, number, i, born < 1.0), at, _random.randf() * TAU).grow_to(born)
	if number >= 0 and kind.track != SpeciesDefinition.Track.NONE:
		_lay_old_trail(herd)
	return herd


## How far one of a herd has grown up. The young are born in spring and grown by the winter. The
## first of every herd is always grown, and the same one is always the same age.
func _young_in(kind: SpeciesDefinition, square: int, number: int, member: int) -> float:
	if kind.young_name.is_empty() or member == 0:
		return 1.0
	var luck := float(posmod(hash([world.sampler.world_seed, String(kind.id), square, number, member]), 1000)) / 1000.0
	var born := YOUNG_FROM + luck * 0.12
	var year := world.clock.year()
	if luck > YOUNG_SHARE or year < born:
		return 1.0
	return clampf((year - born) / (GROWN_BY - born), 0.0, 1.0)


## Members take the models in turn. Colours are dealt out once and for all.
func _look_of(kind: SpeciesDefinition, square: int, number: int, member: int, is_young: bool) -> int:
	var many := kind.models.size()
	var model := member % many
	if is_young:
		while kind.is_male(model) and model + 1 < many * 2:
			model += 1
	return model % many + many * (posmod(hash([square, number, member, "coat"]), kind.tints.size()) if kind.tints.size() > 1 else 0)


func _new_herd(index: int, square: int, number: int, home: Vector3) -> Herd:
	var herd := Herd.new()
	herd.kind = habitat.species[index]
	herd.index = index
	herd.square = square
	herd.number = number
	herd.home = home
	herd.goal = home
	herd.next_move = _random.randf_range(4.0, 25.0)
	if herd.kind.medium == SpeciesDefinition.Medium.LAND:
		herd.water = _water_near(home)
	herds.append(herd)
	return herd


func _give_body(herd: Herd, look: int, at: Vector3, yaw: float) -> Animal:
	var animal := Animal.new()
	animal.herd = herd
	herd.members.append(animal)
	add_child(animal)
	var level := world.water_level_at(at.x, at.z)
	var ground := world.height_at(at.x, at.z)
	match herd.kind.medium:
		SpeciesDefinition.Medium.LAND:
			at.y = ground
		SpeciesDefinition.Medium.SURFACE:
			at.y = maxf(level - 0.05, ground)
		SpeciesDefinition.Medium.UNDERWATER:
			at.y = ground + 0.07 if herd.kind.hugs_ground else lerpf(ground, level, 0.4)
	animal.setup(self, herd.kind, look, at, yaw, _random.randi())
	look_around(animal)
	animals.append(animal)
	return animal


func _is_good_place(kind: SpeciesDefinition, at: Vector3) -> bool:
	var depth := world.water_level_at(at.x, at.z) - world.height_at(at.x, at.z)
	if kind.lives_in_water():
		return depth > (0.7 if kind.medium == SpeciesDefinition.Medium.UNDERWATER else 0.3)
	if depth > 0.0 or world.normal_at(at.x, at.z, 1.0).y < 0.75:
		return false
	for resource in world.solid_resources_near(at, 2.5):
		var gap := Vector2(resource.transform.origin.x - at.x, resource.transform.origin.z - at.z).length()
		if gap < resource.definition.footprint * resource.scale * 0.8 + kind.radius_m:
			return false
	return true


func _water_near(at: Vector3) -> Variant:
	for far: float in [18.0, 40.0, 70.0, 110.0]:
		for i in 10:
			var way := Vector2.from_angle(i * TAU / 10.0) * far
			var here := world.sample_at(at.x + way.x, at.z + way.y)
			if here.y - here.x > 0.1 and not world.sampler.is_salt_water(at.x + way.x, at.z + way.y):
				# Up to the edge, not into the middle.
				var wet := 1.0
				for step in 10:
					var share := 1.0 - (step + 1) / 10.0
					var spot := world.sample_at(at.x + way.x * share, at.z + way.y * share)
					if spot.y - spot.x < 0.03:
						break
					wet = share
				return Vector3(at.x + way.x * wet, here.y, at.z + way.y * wet)
	return null


## They were here before the player came, and it shows on the ground.
func _lay_old_trail(herd: Herd) -> void:
	var way := Vector2.from_angle(_random.randf() * TAU)
	for i in mini(herd.members.size(), 2):
		var at := herd.home - Vector3(way.x, 0.0, way.y) * 46.0 + Vector3(way.y, 0.0, -way.x) * i * 1.6
		var bend := _random.randf_range(-0.02, 0.02)
		var turn := way
		for step in int(46.0 / (herd.kind.length_m * 0.6)):
			turn = turn.rotated(bend)
			at += Vector3(turn.x, 0.0, turn.y) * herd.kind.length_m * 0.6
			if step % 2 == 0 or herd.kind.length_m > 1.0:
				trails.add(herd.kind.track, at + Vector3(turn.y, 0.0, -turn.x) * herd.kind.radius_m * (0.45 if step % 2 == 0 else -0.45), atan2(-turn.x, -turn.y), herd.kind.track_size_m, _random.randf_range(30.0, 160.0))


## Gives the herd a new goal now and then.
func _guide(herd: Herd, delta: float) -> void:
	herd.pause -= delta
	herd.shyness -= delta
	herd.next_move -= delta
	if herd.next_move > 0.0 or herd.is_alarmed:
		return
	herd.next_move = _random.randf_range(22.0, 60.0)
	var hunts := herd.kind.temper == SpeciesDefinition.Temper.HUNTER
	var reach := 70.0 if hunts else 26.0 + herd.kind.length_m * 8.0
	var middle := herd.home
	var gap := herd.centre().distance_to(presence.at)
	if hunts and presence.light < 0.35 and not presence.is_spared and not presence.is_dead and gap < 170.0:
		# By night a pack comes closer to whoever is out there.
		middle = herd.centre().lerp(presence.at, 0.45)
		reach = 18.0
	for attempt in 6:
		var at := middle + Vector3(_random.randf_range(-reach, reach), 0.0, _random.randf_range(-reach, reach))
		if _is_good_place(herd.kind, at) and world.sampler.is_inside(at.x, at.z):
			herd.goal = at
			return


func _on_hour(day: int, hour: int, _clock_hour: int) -> void:
	if hour == 0:
		population.advance_to(day)
	for carcass in carcasses.duplicate():
		if world.clock.lived_minutes() - carcass.died_at > GONE_AFTER:
			remove_carcass(carcass)
	var sun_hour := world.clock.sun_hour()
	var light := DayNight.daylight(sun_hour)
	var square := habitat.square_at(presence.at.x, presence.at.z)
	for index in habitat.species.size():
		var kind := habitat.species[index]
		var here := population.numbers[index][square]
		if here < 1.0:
			continue
		var is_hunter := kind.temper == SpeciesDefinition.Temper.HUNTER
		if kind.call_sound != &"" and _random.randf() < 0.35 * kind.wakefulness(sun_hour) and (not is_hunter or light < 0.3) and not presence.is_asleep and not presence.is_travelling:
			var way := Vector2.from_angle(_random.randf() * TAU) * 45.0
			called.emit(kind.call_sound, presence.at + Vector3(way.x, 6.0, way.y), -7.0)
		if is_hunter and (presence.is_asleep or presence.is_travelling) and not presence.is_sheltered and light < 0.3 and not presence.is_spared \
				and not has_flame_near(presence.at, presence.at) and _random.randf() < clampf(here * 0.05, 0.0, 0.3):
			if presence.is_travelling:
				traveller_met.emit(kind)
				return
			if _come(index, square):
				sleeper_found.emit(kind)


## The pack stands at the edge of the dark. Returns whether it found a place there.
func _come(index: int, square: int) -> bool:
	var kind := habitat.species[index]
	var size := mini(population.count(index, square), kind.herd_size.y)
	if size < 2:
		return false
	for attempt in 24:
		var way := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(24.0, 30.0)
		var at := presence.at + Vector3(way.x, 0.0, way.y)
		if _is_good_place(kind, at):
			var herd := _show(index, square, -1 - attempt, size, at)
			for animal in herd.members:
				animal.facts.hunger = 1.0
			return true
	return false
