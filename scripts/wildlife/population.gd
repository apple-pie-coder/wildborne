class_name Population
extends RefCounted
## The animals of the whole island as numbers: born, eaten, hungry, moving on. It needs
## no scene and never looks at the player, so a place counts the same near or far.
## Bodies near the player are shown from these numbers; see Wildlife.

const YEAR_DAYS := 40
const DAY := 1.0 / YEAR_DAYS
## Numbers this small are gone.
const GONE := 0.05
## Now and then one wanders in where none are left, as a share of the room, per year.
const STRAYS := 0.03
## Share of its prey a hunter finds when half the room is filled. Prey that has become
## rare is hard to find, which keeps hunters from eating the last one.
const HALF_FOUND := 0.45

var habitat: Habitat
## One list per species, one number per square.
var numbers: Array[PackedFloat32Array] = []
## Days already counted.
var day: int = 0
## Days in each season of this world.
var season_days: int = Calendar.USUAL_SEASON_DAYS

## Killed by hunters in front of the player. The numbers count those deaths by themselves,
## so they are set off against the next ones.
var _seen_kills: Array[PackedFloat32Array] = []
## Squares where a species can live, and what lies beside each.
var _homes: Array[PackedInt32Array] = []
var _beside: Array[PackedInt32Array] = []


func _init(p_habitat: Habitat) -> void:
	habitat = p_habitat
	for square in habitat.side * habitat.side:
		_beside.append(habitat.beside(square))
	for i in habitat.species.size():
		var homes := PackedInt32Array()
		for square in habitat.room[i].size():
			if habitat.room[i][square] > 0.0:
				homes.append(square)
		_homes.append(homes)
		numbers.append(habitat.room[i].duplicate())
		var none := PackedFloat32Array()
		none.resize(habitat.room[i].size())
		_seen_kills.append(none)
	# Hunters begin with what the land can carry for them, prey a little below its best.
	for i in habitat.species.size():
		for square in _homes[i]:
			numbers[i][square] *= 0.8


func count(kind: int, square: int) -> int:
	return roundi(numbers[kind][square])


func total(kind: int) -> float:
	var sum := 0.0
	for square in _homes[kind]:
		sum += numbers[kind][square]
	return sum


## Someone took one. `by_hunter` means another animal did.
func take_one(kind: int, square: int, by_hunter: bool = false) -> void:
	numbers[kind][square] = maxf(numbers[kind][square] - 1.0, 0.0)
	if by_hunter:
		_seen_kills[kind][square] += 1.0


## One that lived with people comes back.
func add_one(kind: int, square: int) -> void:
	if kind >= 0 and habitat.room[kind][square] > 0.0:
		numbers[kind][square] += 1.0


## Catches up with the calendar.
func advance_to(today: int) -> void:
	while day < today:
		step()


func step() -> void:
	day += 1
	var season := floori(float(posmod(day - 1, season_days * 4)) / season_days)
	var eaten: Array[PackedFloat32Array] = []
	for i in numbers.size():
		var none := PackedFloat32Array()
		none.resize(numbers[i].size())
		eaten.append(none)
	for i in numbers.size():
		if habitat.species[i].prey.is_empty():
			continue
		_feed(i, season, eaten)
	for i in numbers.size():
		if habitat.species[i].prey.is_empty():
			_breed(i, season)
		_lose(i, eaten[i])
		_roam(i)


## Hunters take prey and live by how much they found.
func _feed(kind: int, season: int, eaten: Array[PackedFloat32Array]) -> void:
	var hunter := habitat.species[kind]
	var own := numbers[kind]
	var room := habitat.room[kind]
	var births := hunter.births_per_year * hunter.birth_seasons[season] * DAY
	var deaths := hunter.deaths_per_year * DAY
	for square in _homes[kind]:
		var pack := own[square]
		if pack <= 0.0:
			continue
		var meals := 0.0
		for id in hunter.prey:
			var j := habitat.index_of(id)
			var most := habitat.room[j][square] if j >= 0 else 0.0
			if most <= 0.0:
				continue
			var full := numbers[j][square] / most
			var found := full * full / (full * full + HALF_FOUND * HALF_FOUND)
			var taken := minf(pack * hunter.kills_per_year * hunter.prey[id] * found * DAY, numbers[j][square] * 0.2)
			eaten[j][square] += taken
			meals += hunter.prey[id] * found
		# Half of what they could eat is enough to live on.
		var fed := clampf(meals * 2.0, 0.0, 1.5)
		own[square] = maxf(pack + pack * (births * fed * maxf(1.0 - pack / room[square], -1.0) - deaths * maxf(2.0 - fed, 0.4)), 0.0)
	numbers[kind] = own


func _breed(kind: int, season: int) -> void:
	var life := habitat.species[kind]
	var own := numbers[kind]
	var room := habitat.room[kind]
	var births := life.births_per_year * life.birth_seasons[season] * DAY
	var deaths := life.deaths_per_year * DAY
	# At its room, exactly as many are born as die.
	for square in _homes[kind]:
		var here := own[square]
		var crowd := here / room[square]
		own[square] = maxf(here + here * (births * maxf(1.0 - crowd, 0.0) - deaths * crowd), 0.0)
	numbers[kind] = own


func _lose(kind: int, eaten: PackedFloat32Array) -> void:
	var own := numbers[kind]
	var seen := _seen_kills[kind]
	for square in _homes[kind]:
		var loss := eaten[square]
		if seen[square] > 0.0:
			var known := minf(seen[square], loss)
			seen[square] -= known
			loss -= known
		own[square] = maxf(own[square] - loss, 0.0)
	numbers[kind] = own
	_seen_kills[kind] = seen


## From crowded squares to emptier ones beside them.
func _roam(kind: int) -> void:
	var life := habitat.species[kind]
	var own := numbers[kind]
	var next := own.duplicate()
	var room := habitat.room[kind]
	for square in _homes[kind]:
		var fullness := own[square] / room[square]
		for other in _beside[square]:
			if room[other] <= 0.0:
				continue
			var gap := fullness - own[other] / room[other]
			if gap > 0.0:
				var moving := life.roams * gap * minf(room[square], room[other]) * 0.25
				next[square] -= moving
				next[other] += moving
		if next[square] < GONE:
			next[square] = 0.0
		if own[square] < 1.0:
			next[square] += STRAYS * room[square] * DAY + (GONE if next[square] <= 0.0 and posmod(hash(Vector3i(square, day, kind)), YEAR_DAYS) == 0 else 0.0)
	numbers[kind] = next


func to_data() -> Dictionary:
	var lists := {}
	for i in numbers.size():
		var kept := {}
		for square in _homes[i]:
			kept[str(square)] = snappedf(numbers[i][square], 0.0001)
		lists[String(habitat.species[i].id)] = kept
	return {"day": day, "numbers": lists}


## What is missing or makes no sense keeps the number the land would have.
func load_data(data: Dictionary) -> void:
	day = Saved.whole(data, "day", day, 0)
	var lists: Variant = data.get("numbers")
	if not lists is Dictionary:
		return
	for i in numbers.size():
		var kept: Variant = lists.get(String(habitat.species[i].id))
		if not kept is Dictionary:
			continue
		for square in _homes[i]:
			var value: Variant = kept.get(str(square))
			if (value is float or value is int) and is_finite(value):
				numbers[i][square] = clampf(value, 0.0, habitat.room[i][square] * 3.0)
