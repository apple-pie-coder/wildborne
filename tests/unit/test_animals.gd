extends TestCase
## What animals notice and decide, and the rules of cutting them up.

const State := AnimalMind.State

var kinds: Dictionary[StringName, SpeciesDefinition] = {}


func before_each() -> void:
	for kind in Habitat.load_species():
		kinds[kind.id] = kind


func _facts(alarm: float = 0.0, gap: float = 30.0) -> AnimalMind.Facts:
	var facts := AnimalMind.Facts.new()
	facts.alarm = alarm
	facts.gap = gap
	return facts


func test_calm_animals_pass_their_time() -> void:
	var deer := kinds[&"deer"]
	var facts := _facts()
	equal(AnimalMind.next(State.GRAZE, deer, facts), State.GRAZE, "nothing happens before the time is up")
	facts.spent = 20.0
	facts.dice = 0.3
	equal(AnimalMind.next(State.GRAZE, deer, facts), State.WANDER, "then it moves on")
	facts.dice = 0.05
	facts.knows_water = true
	equal(AnimalMind.next(State.GRAZE, deer, facts), State.DRINK, "or goes to drink")
	facts.wakefulness = 0.1
	facts.dice = 0.9
	equal(AnimalMind.next(State.GRAZE, deer, facts), State.REST, "or rests at its sleepy time of day")


func test_shy_animals_look_first_and_then_run() -> void:
	for id: StringName in [&"deer", &"hare", &"duck", &"fox"]:
		var kind := kinds[id]
		equal(AnimalMind.next(State.GRAZE, kind, _facts(0.5)), State.WATCH, "%s looks up" % id)
		equal(AnimalMind.next(State.WATCH, kind, _facts(1.0)), State.FLEE, "%s runs when it is sure" % id)
		var facts := _facts(1.0, 5.0)
		facts.spent = 100.0
		equal(AnimalMind.next(State.FLEE, kind, facts), State.FLEE, "%s does not stop beside the danger" % id)
		facts.gap = kind.sight_m
		equal(AnimalMind.next(State.FLEE, kind, facts), State.WATCH, "%s looks back from afar" % id)


func test_a_boar_warns_before_it_charges() -> void:
	var boar := kinds[&"boar"]
	var facts := _facts(1.0, boar.charge_distance_m * 0.5)
	equal(AnimalMind.next(State.GRAZE, boar, facts), State.WATCH, "first a warning")
	facts.spent = 0.5
	equal(AnimalMind.next(State.WATCH, boar, facts), State.WATCH, "with time to back off")
	facts.spent = 1.5
	equal(AnimalMind.next(State.WATCH, boar, facts), State.ATTACK, "then it charges")
	facts.gap = boar.charge_distance_m * 1.5
	equal(AnimalMind.next(State.WATCH, boar, facts), State.WATCH, "but not whoever keeps away")
	facts.fears_flame = true
	facts.gap = 3.0
	check(AnimalMind.next(State.ATTACK, boar, facts) == State.FLEE, "fire turns it away")


func test_wolves_avoid_people_until_they_dare() -> void:
	var wolf := kinds[&"wolf"]
	var facts := _facts(1.0, 15.0)
	equal(AnimalMind.next(State.WANDER, wolf, facts), State.FLEE, "by day they keep away")
	facts.is_bold = true
	equal(AnimalMind.next(State.WANDER, wolf, facts), State.STALK, "at night a hungry pack follows")
	equal(AnimalMind.next(State.STALK, wolf, facts), State.STALK, "without haste")
	facts.gap = 8.0
	equal(AnimalMind.next(State.STALK, wolf, facts), State.ATTACK, "and goes for it from close by")
	facts.stuck = 6.0
	equal(AnimalMind.next(State.ATTACK, wolf, facts), State.FLEE, "a wall makes them give up")
	facts.stuck = 0.0
	facts.fears_flame = true
	equal(AnimalMind.next(State.STALK, wolf, facts), State.FLEE, "fire stops the hunt")
	equal(AnimalMind.next(State.ATTACK, wolf, facts), State.FLEE, "and the attack")
	facts.fears_flame = false
	facts.health = 0.3
	equal(AnimalMind.next(State.ATTACK, wolf, facts), State.FLEE, "a bad wound does too")


func test_no_state_is_a_dead_end() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var seen: Dictionary[StringName, Dictionary] = {}
	for id in kinds:
		var kind := kinds[id]
		seen[id] = {}
		var state := State.GRAZE
		var facts := _facts()
		for i in 20000:
			facts.alarm = random.randf() if random.randf() < 0.05 else 0.0
			facts.gap = random.randf_range(1.0, 120.0)
			facts.is_hurt = random.randf() < 0.02
			facts.fears_flame = random.randf() < 0.1
			facts.hunger = random.randf()
			facts.sees_prey = not kind.prey.is_empty() and random.randf() < 0.2
			facts.has_meal = not kind.prey.is_empty() and random.randf() < 0.05
			facts.knows_water = true
			facts.dice = random.randf()
			facts.is_bold = kind.temper == SpeciesDefinition.Temper.HUNTER and random.randf() < 0.3
			facts.spent += 1.0
			var next := AnimalMind.next(state, kind, facts)
			if next != state:
				facts.spent = 0.0
				facts.planned = AnimalMind.seconds_for(next, random.randf())
			state = next
			seen[id][state] = seen[id].get(state, 0) + 1
		for usual: State in [State.GRAZE, State.WANDER, State.WATCH, State.FLEE, State.DRINK]:
			check(seen[id].get(usual, 0) > 20, "%s comes back to %s" % [id, State.keys()[usual]])
		if not kind.is_dangerous() and kind.prey.is_empty():
			check(not seen[id].has(State.ATTACK), "%s never attacks" % id)
	equal(AnimalMind.next(State.DEAD, kinds[&"deer"], _facts(1.0)), State.DEAD, "the dead stay dead")


func test_senses_reward_care() -> void:
	var deer := kinds[&"deer"]
	var person := Presence.new()
	person.at = Vector3(0, 0, -deer.sight_m * 0.45)
	person.loudness_m = 13.0
	var toward := Vector3.FORWARD
	var open := person.noticed_by(deer, Vector3.ZERO, toward)
	check(open.x > 0.3, "somebody walking in front is seen")
	equal(person.noticed_by(deer, Vector3.ZERO, Vector3.BACK).x, 0.0, "nobody has eyes in the back")
	person.visibility = 0.35
	equal(person.noticed_by(deer, Vector3.ZERO, toward).x, 0.0, "crouching among trees hides at the same distance")
	person.visibility = 1.0
	person.light = 0.0
	check(person.noticed_by(deer, Vector3.ZERO, toward).x < open.x, "the dark helps")
	person.at = Vector3(0, 0, -8.0)
	var heard := person.noticed_by(deer, Vector3.ZERO, Vector3.BACK).y
	person.loudness_m = 4.5
	check(person.noticed_by(deer, Vector3.ZERO, Vector3.BACK).y < heard, "soft steps are heard less")
	person.loudness_m = 0.0
	person.noise_m = 60.0
	check(person.noticed_by(deer, Vector3.ZERO, Vector3.BACK).y > 0.5, "an axe is heard")


func test_scent_follows_the_wind() -> void:
	var deer := kinds[&"deer"]
	var person := Presence.new()
	var towards := Presence.new().wind
	var wind := Vector3(towards.x, 0.0, towards.y)
	person.at = -wind * 12.0
	var downwind := person.noticed_by(deer, Vector3.ZERO, wind).z
	person.at = wind * 12.0
	var upwind := person.noticed_by(deer, Vector3.ZERO, wind).z
	check(downwind > 0.1, "the wind carries the scent to it")
	equal(upwind, 0.0, "or away from it")


func test_cutting_up_needs_a_blade() -> void:
	var catalogue := ItemCatalogue.load_default()
	var pack := Inventory.new(8)
	var deer := kinds[&"deer"]
	check(not ButcherRules.check(deer, pack, 0)["allowed"], "bare hands do not cut a deer")
	check(ButcherRules.check(kinds[&"pike"], pack, 0)["allowed"] or kinds[&"pike"].butcher_work > 0.0, "a fish is whole already")
	pack.add(catalogue.find(&"stone_axe"), 1)
	var axe := ButcherRules.check(deer, pack, 3)
	check(axe["allowed"], "an axe will do")
	pack.add(catalogue.find(&"stone_knife"), 1)
	var knife := ButcherRules.check(deer, pack, 3)
	equal(pack.stack_at(knife["slot"]).item.id, &"stone_knife", "a knife is taken first")
	check(knife["power"] > axe["power"], "because it is faster")


func test_what_animals_give_stays_within_its_bounds() -> void:
	for id in kinds:
		var most: Dictionary[StringName, int] = {}
		for part in kinds[id].yields:
			most[part.item.id] = most.get(part.item.id, 0) + part.maximum
		check(not most.is_empty(), "%s is worth something" % id)
		for i in 200:
			var random := RandomNumberGenerator.new()
			random.seed = i
			var given: Dictionary[StringName, int] = {}
			for part in Wildlife.roll_yields(kinds[id], random):
				given[part[0].id] = given.get(part[0].id, 0) + part[1]
			for item in given:
				check(given[item] > 0 and given[item] <= most[item], "%s: %d %s" % [id, given[item], item])
			random.seed = i
			for part in Wildlife.roll_yields(kinds[id], random, 0.0):
				check(not part[0].is_consumable(), "%s: no meat left when it was eaten" % id)


func test_new_settlers_are_spared_for_a_while() -> void:
	var settler := load("res://data/rules/settler.tres") as SurvivalRules
	var hardened := load("res://data/rules/hardened.tres") as SurvivalRules
	var wanderer := load("res://data/rules/wanderer.tres") as SurvivalRules
	check(wanderer.bite_factor < settler.bite_factor and settler.bite_factor < hardened.bite_factor, "bites follow the chosen difficulty")
	check(wanderer.quiet_days > settler.quiet_days and settler.quiet_days > hardened.quiet_days, "and so does the time before wolves dare")
