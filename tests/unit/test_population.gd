extends TestCase
## The animals of an island as numbers, without any scene.

const SEEDS: Array[int] = [1234, 77, 90210]

static var _lands: Dictionary[int, Habitat] = {}


func _habitat(world_seed: int) -> Habitat:
	if not _lands.has(world_seed):
		var land := LandGenerators.create(LandGenerators.CURRENT, world_seed)
		_lands[world_seed] = Habitat.new(Habitat.load_species(), land.half_size)
		_lands[world_seed].measure(land)
	return _lands[world_seed]


func test_every_species_is_sound() -> void:
	var species := Habitat.load_species()
	check(species.size() >= 7, "there are seven species")
	for kind in species:
		equal(kind.validation_errors(), PackedStringArray(), String(kind.id))
		for id in kind.prey:
			check(species.any(func(other: SpeciesDefinition) -> bool: return other.id == id), "%s hunts something that exists" % kind.id)
		for hour in 24:
			check(kind.wakefulness(hour) >= 0.0 and kind.wakefulness(hour) <= 1.0, "%s is awake within reason" % kind.id)


func test_every_species_has_a_home() -> void:
	var habitat := _habitat(1234)
	var numbers := Population.new(habitat)
	for i in habitat.species.size():
		check(numbers.total(i) > 20.0, "there are %s on the island, %d" % [habitat.species[i].id, numbers.total(i)])


func test_animals_live_where_they_should() -> void:
	var land := LandGenerators.create(LandGenerators.CURRENT, 1234)
	var species := Habitat.load_species()
	for step in 600:
		var at := Vector2(fposmod(step * 131.7, 6000.0) - 3000.0, fposmod(step * 977.3, 6000.0) - 3000.0)
		var here := land.sample(at.x, at.y)
		for kind in species:
			if Habitat.suits(kind, land, at, here) > 0.0:
				check((here.x < here.y) == kind.lives_in_water(), "%s lives on the right side of the shore" % kind.id)


func test_a_hundred_years_stay_within_bounds() -> void:
	var numbers := Population.new(_habitat(1234))
	var species := numbers.habitat.species
	var lowest := PackedFloat32Array()
	var highest := PackedFloat32Array()
	var limit := PackedFloat32Array()
	for i in species.size():
		var room := 0.0
		for amount in numbers.habitat.room[i]:
			room += amount
		limit.append(room)
		lowest.append(INF)
		highest.append(0.0)
	for year in 100:
		for step in Population.YEAR_DAYS:
			numbers.step()
		for i in species.size():
			var total := numbers.total(i)
			lowest[i] = minf(lowest[i], total)
			highest[i] = maxf(highest[i], total)
	for i in species.size():
		print("    %s: room %d, between %d and %d in a hundred years" % [species[i].id, limit[i], lowest[i], highest[i]])
		check(is_finite(highest[i]) and highest[i] < limit[i] * 1.25, "%s never outgrow the land" % species[i].id)
		check(lowest[i] > limit[i] * 0.1, "%s never come near dying out" % species[i].id)


func test_an_emptied_region_fills_again() -> void:
	var numbers := Population.new(_habitat(1234))
	for id: StringName in [&"deer", &"hare", &"boar", &"pike", &"duck"]:
		var kind := numbers.habitat.index_of(id)
		var best := 0
		for square in numbers.numbers[kind].size():
			if numbers.numbers[kind][square] > numbers.numbers[kind][best]:
				best = square
		var before := numbers.count(kind, best)
		while numbers.count(kind, best) > 0:
			numbers.take_one(kind, best)
		equal(numbers.count(kind, best), 0, "%s can be hunted empty" % id)
		for step in 3:
			numbers.step()
		check(numbers.count(kind, best) < before * 0.6, "%s are missed for a while" % id)
		for step in Population.YEAR_DAYS:
			numbers.step()
		check(numbers.count(kind, best) > before * 0.5, "%s come back within a year, %d of %d" % [id, numbers.count(kind, best), before])


func test_even_a_lost_species_finds_its_way_back() -> void:
	var numbers := Population.new(_habitat(1234))
	var kind := numbers.habitat.index_of(&"deer")
	numbers.numbers[kind].fill(0.0)
	for step in Population.YEAR_DAYS * 8:
		numbers.step()
	check(numbers.total(kind) > 50.0, "strays found new herds, %d" % numbers.total(kind))


func test_kills_in_sight_are_not_counted_twice() -> void:
	var habitat := _habitat(1234)
	var seen := Population.new(habitat)
	var unseen := Population.new(habitat)
	var deer := habitat.index_of(&"deer")
	var wolf := habitat.index_of(&"wolf")
	var best := 0
	for square in habitat.room[wolf].size():
		if minf(seen.numbers[wolf][square], 3.0) * seen.numbers[deer][square] > minf(seen.numbers[wolf][best], 3.0) * seen.numbers[deer][best]:
			best = square
	seen.take_one(deer, best, true)
	for step in Population.YEAR_DAYS * 3:
		seen.step()
		unseen.step()
	near(seen.numbers[deer][best], unseen.numbers[deer][best], "the same number in the end", 0.5)


func test_numbers_survive_saving() -> void:
	var numbers := Population.new(_habitat(1234))
	for step in 30:
		numbers.step()
	numbers.take_one(0, numbers.habitat.square_at(0.0, 0.0))
	var text := JSON.stringify(numbers.to_data())
	var copy := Population.new(_habitat(1234))
	copy.load_data(JSON.parse_string(text))
	equal(copy.day, 30, "day")
	for i in numbers.numbers.size():
		near(copy.total(i), numbers.total(i), String(numbers.habitat.species[i].id), 0.05)
	check(text.length() < 60000, "the numbers take little space, %d" % text.length())
	copy.load_data({"day": "x", "numbers": {"deer": {"5": "many", "6": -4, "7": 1e30}}})
	check(is_finite(copy.total(numbers.habitat.index_of(&"deer"))), "nonsense does no harm")


func test_two_islands_with_one_seed_agree() -> void:
	var one := Population.new(_habitat(77))
	var two := Population.new(_habitat(77))
	two.load_data(one.to_data())
	one.advance_to(50)
	for step in 50:
		two.step()
	for i in one.numbers.size():
		near(one.total(i), two.total(i), "the same history", 0.1)
