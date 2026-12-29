extends TestCase
## Someone lives through a whole year on what grows wild, with the real plants, recipes,
## weather and rules: berries near the camp from spring to autumn, and in winter the roots
## of reeds from the nearest wetland. Shows that no season is a dead end, not even without
## hunting, fishing, a garden or a store.

## How warm the land around the start is, see TerrainSampler.
const WARMTH := 0.56
## Lived minutes to walk to a plant and pick it.
const PICKING := 9.0
## Metres in one lived minute, at an easy run.
const PACE := 4.0
## Clothes of reed, which take nothing but a lake shore.
const CLOTHES_C := 9.0

var catalogue := ItemCatalogue.load_default()
var book := RecipeBook.load_default(catalogue)
var clock := WorldClock.new()
var body: SurvivalState
var pack := Inventory.new(40)
var plan: WeatherPlan
var plants: Dictionary[StringName, ResourceDefinition] = {}
## Lived minutes at which picked plants have grown again.
var regrowing: Array[float] = []
var most_regrowing: int = 0
var picked: int = 0
var bushes_near: int = 0
var reeds_far: float = INF
## Lived minutes still to walk before anything else can be done.
var walking: float = 0.0
var is_picking: bool = false


## What the land offers: berry bushes near the first camp, and how far the reeds are.
func _look_around(world_seed: int) -> void:
	var sampler := LandGenerators.create(LandGenerators.CURRENT, world_seed)
	var start := Vector2(sampler.spawn_point.x, sampler.spawn_point.z)
	var kinds := GameWorld.load_definitions().filter(func(kind: ResourceDefinition) -> bool: return kind.id in [&"reeds", &"berry_bush"])
	var placer := ResourcePlacer.new(sampler, kinds)
	var corner := (start / 64.0).floor()
	for ring in 13:
		for x in range(-ring, ring + 1):
			for z in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) != ring:
					continue
				for placed in placer.place(Rect2((corner + Vector2(x, z)) * 64.0, Vector2(64, 64))):
					var far := start.distance_to(Vector2(placed.transform.origin.x, placed.transform.origin.z))
					if placed.definition.id == &"reeds":
						reeds_far = minf(reeds_far, far)
					elif far < 250.0:
						bushes_near += 1
		if reeds_far < INF and ring >= 4:
			return


func test_a_year_can_be_lived_through_on_wild_food() -> void:
	_look_around(1234)
	print("    %d berry bushes within 250 m, the first reeds after %d m" % [bushes_near, reeds_far])
	check(reeds_far < 900.0, "reeds are %d m away" % reeds_far)
	for rules: String in ["settler", "hardened"]:
		_live_a_year(load("res://data/rules/%s.tres" % rules) as SurvivalRules, 1234)


func _live_a_year(rules: SurvivalRules, world_seed: int) -> void:
	clock = WorldClock.new()
	body = SurvivalState.new(rules)
	pack = Inventory.new(40)
	plan = WeatherPlan.new(world_seed)
	regrowing.clear()
	most_regrowing = 0
	picked = 0
	walking = 0.0
	is_picking = false
	for definition in GameWorld.load_definitions():
		plants[definition.id] = definition
	var lowest: Dictionary[int, Array] = {}
	var was_ill := false
	for day in clock.season_days * 4:
		# Sixteen hours awake, five lived ones for each, and eight asleep.
		for hour in 88:
			var is_awake := hour < 80
			if is_awake:
				_work()
				clock.advance(60.0)
			else:
				clock.advance_minutes(60.0)
			_live(is_awake)
			was_ill = was_ill or body.is_ill()
			var seen: Array = lowest.get_or_add(int(clock.season()), [100.0, 100.0, 100.0])
			seen[0] = minf(seen[0], body.hunger)
			seen[1] = minf(seen[1], body.thirst)
			seen[2] = minf(seen[2], body.warmth)
			if body.is_dead:
				check(false, "%s: %s on day %d, in %s" % [rules.difficulty_name, body.cause_of_death, clock.day(), Calendar.NAMES[clock.season()]])
				return
	for season in lowest:
		check(lowest[season][0] > 15.0 and lowest[season][1] > 15.0 and lowest[season][2] > 15.0, "%s, %s: food never below %d, water %d, warmth %d" % [rules.difficulty_name, Calendar.NAMES[season], lowest[season][0], lowest[season][1], lowest[season][2]])
		print("    %s, %s: food never below %d, water %d, warmth %d" % [rules.difficulty_name, Calendar.NAMES[season], lowest[season][0], lowest[season][1], lowest[season][2]])
	check(not was_ill, "boiled water keeps healthy")
	check(body.health > 60.0, "in good health: %d" % roundi(body.health))
	check(most_regrowing < bushes_near / 2, "never more than %d bushes picked bare at a time, of %d" % [most_regrowing, bushes_near])
	print("    %s: %d plants in the year, at most %d bushes bare at a time" % [rules.difficulty_name, picked, most_regrowing])


## One lived hour of gathering, cooking and eating.
func _work() -> void:
	var left := 60.0
	var season := int(clock.season())
	while body.thirst < 65.0 and left >= 8.0:
		left -= book.find(&"hot_water").minutes
		body.consume(catalogue.find(&"hot_water"))
	var is_winter := plants[&"berry_bush"].is_bare_in(season)
	if not is_picking and _food_in_pack() < 160.0:
		is_picking = true
		# There and back.
		walking = reeds_far * 2.0 / PACE if is_winter else 0.0
	var steps := minf(walking, left)
	walking -= steps
	left -= steps
	while is_picking and left >= PICKING:
		left -= PICKING
		_pick(season, plants[&"reeds"] if is_winter else plants[&"berry_bush"])
		is_picking = _food_in_pack() < (500.0 if is_winter else 200.0)
	var roast := book.find(&"roasted_root")
	while left >= roast.minutes and pack.count_of(&"reed_root") >= roast.ingredients[&"reed_root"]:
		left -= roast.minutes
		pack.remove(&"reed_root", roast.ingredients[&"reed_root"])
		pack.add(catalogue.find(&"roasted_root"), roast.results[&"roasted_root"])
	while body.hunger < 70.0:
		var slot := _best_food()
		if slot == Inventory.NO_SLOT:
			return
		var stack := pack.stack_at(slot)
		body.consume(stack.item, stack.freshness())
		pack.take(slot, 1)


func _pick(season: int, kind: ResourceDefinition) -> void:
	picked += 1
	var given := HarvestRules.roll(kind, StringName("plant_%d" % picked), 1, clock.lived_day(), season)
	for item in given:
		if item.food_kinds > 0:
			pack.add(item, given[item])
	if kind.id == &"berry_bush":
		regrowing.append(clock.lived_minutes() + kind.regrow_days * 1440.0)
	regrowing = regrowing.filter(func(until: float) -> bool: return until > clock.lived_minutes())
	most_regrowing = maxi(most_regrowing, regrowing.size())


func _food_in_pack() -> float:
	var sum := 0.0
	for slot in pack.size():
		var stack := pack.stack_at(slot)
		if stack != null and stack.freshness() != ItemStack.Freshness.TURNING:
			# Roots are eaten roasted, two or three times as filling.
			var is_root := stack.item.id == &"reed_root"
			sum += (catalogue.find(&"roasted_root") if is_root else stack.item).restores_hunger * stack.count
	return sum


## The oldest that is still good and does no harm raw.
func _best_food() -> int:
	var best := Inventory.NO_SLOT
	for slot in pack.size():
		var stack := pack.stack_at(slot)
		if stack == null or stack.item.restores_hunger <= 0.0 or stack.item.harms_health > 0.0 or stack.freshness() == ItemStack.Freshness.TURNING:
			continue
		if best == Inventory.NO_SLOT or stack.staleness > pack.stack_at(best).staleness:
			best = slot
	return best


func _live(is_awake: bool) -> void:
	var sky := plan.at(clock.total_minutes / 60.0, clock.year(), clock.sun_hour())
	var air := Climate.air_c(WARMTH, clock.year(), clock.sun_hour(), sky)
	pack.age(60.0 * Spoiling.pace(air))
	# Asleep in a hut with a fire. Awake at the fire for half of the time when it is cold.
	var outdoors := Climate.felt_c(air, CLOTHES_C, 0.0, 0.0, 0.0, sky.wind)
	var inside := Climate.felt_c(air, CLOTHES_C, 0.0, BuildingField.ROOM_FIRE_C * 0.8, 0.8, sky.wind)
	var clock_hours := 0.2 if is_awake else 1.0
	var exertion := SurvivalState.Exertion.WALKING if is_awake else SurvivalState.Exertion.SLEEPING
	if not is_awake or (body.warmth < 60.0 and outdoors < inside):
		body.advance_needs(clock_hours, exertion, inside, 0.0, 1.0)
	else:
		body.advance_needs(clock_hours, exertion, outdoors, 0.0, 1.0)


## The rain of every season, caught in one barrel.
func test_a_barrel_gives_water_in_every_season() -> void:
	var barrel := load("res://data/stations/rain_barrel.tres") as StationDefinition
	for world_seed: int in [1, 1234, 987654]:
		plan = WeatherPlan.new(world_seed)
		var state := StationState.new(barrel, book)
		var drinks: Array[int] = [0, 0, 0, 0]
		for hour in 24 * clock.season_days * 4:
			var minutes := hour * 60.0
			state.advance(60.0, plan.at(minutes / 60.0, clock.year_at(minutes), clock.sun_hour_at(minutes)).falling)
			if state.drinks() >= 4:
				drinks[int(Calendar.season_of(clock.year_at(minutes)))] += state.draw_water(4)
		print("    seed %d: %s drinks in spring, summer, autumn and winter" % [world_seed, drinks])
		check(drinks.min() >= 20, "seed %d: %s drinks" % [world_seed, drinks])
