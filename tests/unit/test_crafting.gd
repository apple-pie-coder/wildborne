extends TestCase
## Rules of crafting without a scene: nothing may ever be doubled or lost.

var catalogue := ItemCatalogue.load_default()
var book := RecipeBook.load_default(catalogue)
var pack := Inventory.new(12)
var queue := CraftingQueue.new(book)


func _give(id: StringName, amount: int) -> void:
	equal(pack.add(catalogue.find(id), amount), 0, "room for %s" % id)


## Raw materials that everything in the pack and the queue is worth.
func _count(id: StringName) -> int:
	var total := pack.count_of(id)
	for job in queue.jobs:
		total += job.paid.get(id, 0) * job.count
	return total


func test_all_recipes_are_complete_and_unique() -> void:
	var files := Array(ResourceLoader.list_directory(RecipeBook.FOLDER)).filter(func(file: String) -> bool: return file.ends_with(".tres"))
	equal(book.all().size(), files.size(), "every file was accepted")
	var stations := StationField.load_definitions()
	for recipe in book.all():
		check(recipe.station == &"" or stations.any(func(place: StationDefinition) -> bool: return place.id == recipe.station), "%s has a station" % recipe.id)
		check(recipe.station == &"" or recipe.tool == &"", "%s needs no tool at a station" % recipe.id)
	for place in stations:
		equal(place.validation_errors(), PackedStringArray(), "station %s" % place.id)


func test_items_point_at_things_that_exist() -> void:
	for id in catalogue.ids():
		var item := catalogue.find(id)
		check(item.icon != null, "%s has a picture" % id)
		check(item.visual != null and item.visual.get_mesh() != null, "%s has a model" % id)
		for other: StringName in [item.leaves_behind, item.fills_into, item.fills_clean_into, item.fills_salt_into, item.counts_as]:
			check(other == &"" or catalogue.has(other), "%s leads to %s" % [id, other])


## Starts with bare hands and only uses what the island gives.
func test_everything_can_be_reached_from_nothing() -> void:
	var known: Dictionary[StringName, bool] = {}
	var tools: Dictionary[StringName, bool] = {&"": true}
	var stations: Dictionary[StringName, bool] = {&"": true}
	var grew := true
	while grew:
		var before := known.size()
		for resource in GameWorld.load_definitions():
			if resource.is_harvestable() and tools.has(resource.required_tool):
				for given in resource.yields:
					known[given.item.id] = true
		for recipe in book.all():
			if tools.has(recipe.tool) and stations.has(recipe.station) and recipe.ingredients.keys().all(func(id: StringName) -> bool: return known.has(id)):
				for id in recipe.results:
					known[id] = true
		# Whoever has something an animal likes can win it over, and then has what it gives.
		for kind in Habitat.load_species():
			if kind.can_be_kept() and kind.likes.keys().any(func(id: StringName) -> bool: return known.has(id)):
				for product in kind.products:
					if tools.has(product.tool) and (product.vessel == &"" or known.has(product.vessel)):
						known[product.item.id] = true
		for id: StringName in known.keys():
			var item := catalogue.find(id)
			tools[item.tool_tag] = true
			if item.leaves_behind != &"":
				known[item.leaves_behind] = true
			if item.spoils_into != null:
				known[item.spoils_into.id] = true
			if item.places != null:
				stations[item.places.id] = true
			if item.fills_into != &"":
				known[item.fills_into] = true
			if item.fills_salt_into != &"":
				known[item.fills_salt_into] = true
			if item.fills_clean_into != &"" and (stations.has(&"rain_barrel") or stations.has(&"well") or known.has(&"hot_water")):
				known[item.fills_clean_into] = true
			if item.places != null:
				for kind in item.places.catches:
					_learn_from(kind, known)
			if PlayerWeapons.handles(item) and (item.shoots == &"" or known.has(item.shoots)):
				for kind in Habitat.load_species():
					if not kind.lives_in_water() or kind.medium == SpeciesDefinition.Medium.SURFACE:
						_learn_from(kind.id, known)
			if PlayerAngler.handles(item):
				_learn_from(&"pike", known)
			if item.tool_tag == &"knife":
				known[Meadow.GIVES] = true
			if item.tool_tag in PlayerActions.ICE_TOOLS:
				known[&"ice"] = true
			if item.places != null and item.places.grows:
				for find: Array in Digging.FINDS:
					known[find[0]] = true
				for crop in CropDefinition.all():
					if known.has(crop.seed_item):
						for given in crop.yields:
							known[given.item.id] = true
		grew = known.size() > before
	check(known.has(&"hearty_stew"), "a stew without anything from the pack at the start")
	for recipe in book.all():
		check(tools.has(recipe.tool) and stations.has(recipe.station), "%s has its tool and place" % recipe.id)
		for id in recipe.ingredients:
			check(known.has(id), "%s for %s can be found or made" % [id, recipe.id])


func _learn_from(id: StringName, known: Dictionary[StringName, bool]) -> void:
	for kind in Habitat.load_species():
		if kind.id == id:
			for part in kind.yields:
				known[part.item.id] = true


func test_everything_gathered_has_a_use() -> void:
	for resource in GameWorld.load_definitions():
		for given in resource.yields:
			var item := given.item
			check(item.is_consumable() or item.fuel_minutes > 0.0 or book.all().any(func(recipe: RecipeDefinition) -> bool: return recipe.ingredients.has(item.id)), "%s is good for something" % item.id)


func test_no_recipe_makes_something_out_of_nothing() -> void:
	# If a chain of recipes led back to its own start with more than it took, it would be endless.
	for recipe in book.all():
		for id in recipe.results:
			check(not recipe.ingredients.has(id), "%s does not feed itself" % recipe.id)
			for other in book.all():
				if other.ingredients.has(id):
					for back in other.results:
						check(not recipe.ingredients.has(back), "%s and %s do not go in circles" % [recipe.id, other.id])


func test_ingredients_leave_when_a_job_starts() -> void:
	_give(&"plant_fibre", 10)
	equal(queue.possible(book.find(&"cord"), pack), 3, "three cords' worth")
	equal(queue.add(book.find(&"cord"), 2, pack), "", "accepted")
	equal(pack.count_of(&"plant_fibre"), 4, "six are used")
	queue.advance(3.0, pack, pack)
	equal(pack.count_of(&"cord"), 1, "one after its time")
	queue.advance(2.9, pack, pack)
	equal(pack.count_of(&"cord"), 1, "the second is not early")
	queue.advance(0.1, pack, pack)
	equal(pack.count_of(&"cord"), 2, "both")
	check(queue.jobs.is_empty(), "nothing left to do")
	check(not queue.add(book.find(&"cord"), 2, pack).is_empty(), "too little fibre for two")
	equal(pack.count_of(&"plant_fibre"), 4, "and nothing was taken")


func test_cancelling_gives_back_exactly_what_was_paid() -> void:
	_give(&"plant_fibre", 12)
	queue.add(book.find(&"cord"), 4, pack)
	queue.advance(7.0, pack, pack)
	equal(pack.count_of(&"cord"), 2, "two are finished")
	for stack in queue.cancel(0):
		equal(pack.add(stack.item, stack.count), 0, "fits")
	equal(pack.count_of(&"plant_fibre"), 6, "the other two are paid back")
	equal(queue.cancel(0).size() + queue.cancel(-1).size(), 0, "nothing more to cancel")


func test_a_full_pack_waits_instead_of_losing_the_result() -> void:
	pack = Inventory.new(1)
	_give(&"plant_fibre", 6)
	queue.add(book.find(&"cord"), 1, pack)
	queue.advance(60.0, pack, pack)
	equal(pack.count_of(&"cord"), 0, "no room")
	equal(queue.jobs.size(), 1, "still there")
	check(not queue.waiting_for.is_empty(), "says why")
	pack.remove(&"plant_fibre", 3)
	queue.advance(0.01, pack, pack)
	equal(pack.count_of(&"cord"), 1, "comes out as soon as there is room")


func test_jobs_survive_saving_at_any_moment() -> void:
	for moment in 20:
		pack = Inventory.new(12)
		queue = CraftingQueue.new(book)
		_give(&"plant_fibre", 9)
		_give(&"stone", 2)
		queue.add(book.find(&"cord"), 3, pack)
		queue.add(book.find(&"stone_flake"), 2, pack)
		queue.advance(moment * 1.1, pack, pack)
		var text := JSON.stringify([pack.to_data(), queue.to_data()])
		var data: Array = JSON.parse_string(text)
		var pack_again := Inventory.new(12)
		var queue_again := CraftingQueue.new(book)
		equal(pack_again.load_data(data[0], catalogue), PackedStringArray(), "pack read at %d" % moment)
		equal(queue_again.load_data(data[1]).size(), 0, "no loose ends at %d" % moment)
		queue_again.advance(100.0, pack_again, pack_again)
		equal([pack_again.count_of(&"cord"), pack_again.count_of(&"stone_flake"), pack_again.count_of(&"plant_fibre")], [3, 4, 0], "same end from moment %d" % moment)


func test_a_removed_recipe_pays_back_what_it_cost() -> void:
	var returned := queue.load_data([{"recipe": "forgotten", "count": 2, "progress": 1.0, "paid": {"stick": 20, "nothing": 3}}, "rubbish", {"recipe": "cord"}])
	equal(queue.jobs.size(), 0, "no job")
	equal(returned.map(func(stack: ItemStack) -> int: return stack.count), [30, 10], "40 sticks, in stacks that are allowed")


func test_random_use_never_creates_or_loses_anything() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	pack = Inventory.new(5)
	_give(&"plant_fibre", 60)
	var cord := book.find(&"cord")
	for step in 600:
		match random.randi() % 4:
			0: queue.add(cord, random.randi_range(1, 4), pack)
			1: queue.advance(random.randf() * 6.0, pack, pack)
			2:
				for stack in queue.cancel(random.randi() % CraftingQueue.JOB_LIMIT):
					equal(pack.add(stack.item, stack.count), 0, "room")
			3: queue.load_data(JSON.parse_string(JSON.stringify(queue.to_data())))
		equal(_count(&"plant_fibre") + pack.count_of(&"cord") * 3, 60, "fibre is conserved at step %d" % step)


func test_tools_are_needed_and_wear_out() -> void:
	_give(&"log", 3)
	check(not queue.add(book.find(&"wooden_bowl"), 1, pack).is_empty(), "not with bare hands")
	pack.add(catalogue.find(&"stone_knife"), 1, 1)
	var broken: Array[StringName] = []
	queue.tool_broke.connect(func(item: ItemDefinition) -> void: broken.append(item.id))
	equal(queue.add(book.find(&"wooden_bowl"), 2, pack), "", "with a knife")
	queue.advance(100.0, pack, pack)
	equal(pack.count_of(&"wooden_bowl"), 2, "one log carved")
	equal(broken, [&"stone_knife"] as Array[StringName], "the knife broke once")
	check("knife" in queue.waiting_for, "the rest waits for a new knife")
	pack.add(catalogue.find(&"stone_knife"), 1)
	queue.advance(100.0, pack, pack)
	equal(pack.count_of(&"wooden_bowl"), 4, "and goes on with it")


func test_a_fire_cooks_only_while_it_burns() -> void:
	var fire := StationState.new(load("res://data/stations/campfire.tres"), book)
	_give(&"stick", 5)
	_give(&"reed_root", 4)
	_give(&"plant_fibre", 1)
	check(not fire.kindle(pack).is_empty(), "no wood yet")
	equal(pack.count_of(&"plant_fibre"), 1, "tinder is not wasted")
	equal(fire.add_fuel(&"stick", pack, catalogue), "", "one stick")
	fire.queue.add(book.find(&"roasted_root"), 4, pack)
	fire.advance(60.0)
	check(fire.output.is_empty(), "cold food stays raw")
	equal(fire.kindle(pack), "", "lit")
	equal(pack.count_of(&"plant_fibre"), 0, "the tinder is gone")
	fire.advance(500.0)
	equal(fire.output.count_of(&"roasted_root"), 1, "nine minutes of fire roast one")
	check(not fire.is_lit and fire.fuel_minutes == 0.0, "burned out")
	var again := StationState.new(fire.definition, book)
	equal(again.load_data(JSON.parse_string(JSON.stringify(fire.to_data())), catalogue).size(), 0, "read back")
	equal([again.output.count_of(&"roasted_root"), again.queue.jobs[0].count], [1, 3], "food and work are kept")
	pack = Inventory.new(1)
	_give(&"log", 5)
	equal(again.collect(pack).size(), 0, "a full pack takes nothing")
	equal(again.output.count_of(&"roasted_root"), 1, "and it stays at the fire")


func test_wood_taken_from_a_fire_is_the_wood_put_in() -> void:
	var fire := StationState.new(load("res://data/stations/campfire.tres"), book)
	_give(&"firewood", 4)
	_give(&"stick", 3)
	for id: StringName in [&"firewood", &"firewood", &"firewood", &"firewood", &"stick", &"stick"]:
		equal(fire.add_fuel(id, pack, catalogue), "", "laid on")
	equal(fire.unburnt(catalogue).size(), 6, "all of it before it burns")
	fire.light()
	fire.advance(50.0)
	var left := fire.unburnt(catalogue)
	equal([left.count(&"firewood"), left.count(&"stick")], [2, 2], "one burned, one begun")
	fire.add_fuel(&"stick", pack, catalogue)
	equal(fire.unburnt(catalogue).size(), 5, "and one more")
	fire.advance(1000.0)
	equal(fire.unburnt(catalogue).size(), 0, "only ash")


func test_a_fire_takes_the_same_steps_large_or_small() -> void:
	var results: Array = []
	for step: float in [0.25, 7.0, 400.0]:
		var fire := StationState.new(load("res://data/stations/campfire.tres"), book)
		pack = Inventory.new(12)
		_give(&"firewood", 1)
		_give(&"reed_root", 10)
		_give(&"plant_fibre", 1)
		fire.add_fuel(&"firewood", pack, catalogue)
		fire.queue.add(book.find(&"roasted_root"), 10, pack)
		fire.kindle(pack)
		for i in ceili(400.0 / step):
			fire.advance(step)
		results.append(fire.output.count_of(&"roasted_root"))
	equal(results, [5, 5, 5], "45 minutes roast five roots")


func test_clothes_go_on_and_off_without_loss() -> void:
	var worn := Equipment.new()
	_give(&"reed_hat", 2)
	_give(&"stone", 1)
	check(not worn.put_on(pack, 2), "a stone is no hat")
	check(worn.put_on(pack, 0) and worn.worn_at(ItemDefinition.WearSlot.HEAD) != null, "on")
	check(worn.put_on(pack, 1), "swapped for the other one")
	equal(pack.count_of(&"reed_hat"), 1, "the first is back")
	near(worn.insulation_c(), 2.0, "keeps warm")
	var again := Equipment.new()
	equal(again.load_data(JSON.parse_string(JSON.stringify(worn.to_data())), catalogue).size(), 0, "saved")
	equal(again.worn_at(ItemDefinition.WearSlot.HEAD).item.id, &"reed_hat", "still worn")
	equal(again.load_data([{"item": "stone"}, 4], catalogue).size(), 2, "nonsense is reported")
	pack.add(catalogue.find(&"log"), 12 * 5)
	check(not worn.take_off(ItemDefinition.WearSlot.HEAD, pack), "no room in the pack")
	check(worn.worn_at(ItemDefinition.WearSlot.HEAD) != null, "so it stays on")


func test_cold_weakens_and_kills_and_fire_helps() -> void:
	var rules := SurvivalRules.new()
	var body := SurvivalState.new(rules)
	body.advance_needs(5.0, SurvivalState.Exertion.RESTING, -6.0)
	check(body.warmth < 60.0 and body.warmth > 5.0, "five hours in the snow: %.0f" % body.warmth)
	var wet := SurvivalState.new(rules)
	wet.soak(1.0)
	wet.advance_needs(3.0, SurvivalState.Exertion.RESTING, 5.0)
	var dry := SurvivalState.new(rules)
	dry.advance_needs(3.0, SurvivalState.Exertion.RESTING, 5.0)
	check(wet.warmth < dry.warmth, "wet clothes are colder")
	check(wet.wetness < 1.0, "and dry slowly")
	body.advance_needs(1.0, SurvivalState.Exertion.RESTING, 38.0)
	check(body.warmth > 75.0, "an hour at the fire: %.0f" % body.warmth)
	var frozen := SurvivalState.new(rules)
	frozen.hunger = 100.0
	for i in 60:
		frozen.thirst = 100.0
		frozen.hunger = 100.0
		frozen.advance_needs(0.5, SurvivalState.Exertion.RESTING, -14.0)
	equal(frozen.cause_of_death, "You froze to death", "cause")
	check(Climate.felt_c(5.0, 9.0, 1.0, 0.0) < Climate.felt_c(5.0, 9.0, 0.0, 0.0), "clothes help less when wet")


func test_old_saves_get_the_new_parts() -> void:
	var store := SaveStore.new("user://test_old_saves")
	DirAccess.make_dir_recursive_absolute("user://test_old_saves")
	for version: int in [1, 2]:
		DirAccess.copy_absolute("res://tests/fixtures/version_%d.save" % version, store.slot_path(version))
		var payload: Dictionary = store.read(version)["payload"]
		equal([payload["player"]["worn"], payload["player"]["crafting"], payload["world"]["stations"]], [[], [], []], "version %d has the new parts" % version)
		equal(payload["player"]["needs"]["warmth"], 100.0, "and starts warm")
		store.delete(version)
	DirAccess.copy_absolute("res://tests/fixtures/version_3.save", store.slot_path(3))
	var third: Dictionary = store.read(3)["payload"]
	equal([third["world"]["buildings"], third["player"]["needs"]["rest"], third["world"]["stations"].size()], [[], 100.0, 1], "version 3 has nothing built and is rested")
	store.delete(3)
	DirAccess.copy_absolute("res://tests/fixtures/version_4.save", store.slot_path(4))
	var fourth: Dictionary = store.read(4)["payload"]
	equal([fourth["world"]["buildings"].size(), fourth["world"]["stations"].size()], [1, 1], "version 4 keeps its hut and its chest")
	check(fourth["world"].has("wildlife"), "and has room for animals")
	store.delete(4)
	DirAccess.copy_absolute("res://tests/fixtures/version_5.save", store.slot_path(5))
	var fifth: Dictionary = store.read(5)["payload"]
	equal([int(fifth["world"]["season_days"]), fifth["world"]["weather"]], [Calendar.USUAL_SEASON_DAYS, {}], "version 5 gets seasons and weather")
	store.delete(5)
	DirAccess.copy_absolute("res://tests/fixtures/version_6.save", store.slot_path(1))
	var sixth: Dictionary = store.read(1)["payload"]
	equal([sixth["player"]["needs"]["injuries"], sixth["player"]["needs"]["taint"]], [[], 0.0], "version 6 gets a body that can be hurt")
	store.delete(1)


func test_a_plan_makes_the_parts_first() -> void:
	var pack := Inventory.new(20)
	var knife := book.find(&"stone_knife")
	var plan := CraftingPlan.of(knife, 1, pack, book)
	check(not plan.is_possible(), "nothing from nothing")
	equal(plan.missing, {&"stone": 1, &"stick": 1, &"plant_fibre": 3} as Dictionary[StringName, int], "tells the raw things that are lacking")
	for part: Array in [[&"stone", 1], [&"stick", 1], [&"plant_fibre", 3]]:
		pack.add(catalogue.find(part[0]), part[1])
	plan = CraftingPlan.of(knife, 1, pack, book)
	check(plan.is_possible(), "enough now")
	equal(plan.steps.map(func(step: Dictionary) -> StringName: return step["recipe"].id), [&"stone_flake", &"cord", &"stone_knife"], "flake, cord, knife")
	near(plan.minutes(), 15.0, "it takes as long as all of it")
	var queue := CraftingQueue.new(book)
	equal(queue.add_plan(plan, pack), "", "begun")
	check(pack.count_of(&"stone") == 0 and pack.count_of(&"plant_fibre") == 0, "raw things are paid at once")
	equal([queue.jobs[2].is_owed, pack.count_of(&"stick")], [true, 1], "the knife waits for its parts")
	check(not CraftingPlan.of(book.find(&"torch"), 1, pack, book, queue.reserved()).is_possible(), "its stick is spoken for")
	var kept := CraftingQueue.new(book)
	kept.load_data(JSON.parse_string(JSON.stringify(queue.to_data())))
	equal(kept.jobs.map(func(job: CraftingQueue.Job) -> bool: return job.is_owed), [false, false, true], "a save remembers what is not paid yet")
	kept.advance(20.0, pack, pack)
	equal([pack.count_of(&"stone_knife"), pack.count_of(&"stone_flake"), pack.count_of(&"cord"), pack.count_of(&"stick")], [1, 1, 0, 0], "one knife, and the second flake is left")


func test_stopping_a_part_stops_what_waits_for_it() -> void:
	var pack := Inventory.new(20)
	for part: Array in [[&"stone", 3], [&"stick", 3], [&"plant_fibre", 8]]:
		pack.add(catalogue.find(part[0]), part[1])
	var before := pack.to_data()
	var queue := CraftingQueue.new(book)
	queue.add_plan(CraftingPlan.of(book.find(&"stone_axe"), 1, pack, book), pack)
	equal(queue.jobs.size(), 2, "cord and axe")
	equal(queue.jobs[0].count, 2, "both cords in one go")
	for stack in queue.cancel(0):
		pack.add(stack.item, stack.count)
	check(queue.jobs.is_empty(), "no axe without cord")
	equal(pack.to_data(), before, "and everything is back")


## However deep the parts go, nothing is made from nothing and nothing is lost.
func test_every_recipe_can_be_made_from_what_its_plan_asks_for() -> void:
	for recipe in book.all():
		var pack := Inventory.new(60)
		var tools: Array[StringName] = [&"stone_knife", &"stone_axe", &"mallet"]
		for tool_ in tools:
			pack.add(catalogue.find(tool_), 1)
		var plan := CraftingPlan.of(recipe, 2, pack, book)
		equal(plan.missing_tool, &"", "%s has its tool" % recipe.id)
		for id in plan.missing:
			pack.add(catalogue.find(id), plan.missing[id])
		plan = CraftingPlan.of(recipe, 2, pack, book)
		check(plan.is_possible(), "%s is possible with all that was asked for" % recipe.id)
		var queue := CraftingQueue.new(book)
		var is_big := book.raised_by(recipe) != null
		if is_big:
			check("where it will stand" in queue.add_plan(plan, pack) and queue.jobs.is_empty(), "%s is not made in the hands" % recipe.id)
			plan.steps.pop_back()
		equal(queue.add_plan(plan, pack), "", "%s fits into the queue" % recipe.id)
		queue.advance(100000.0, pack, pack)
		check(queue.jobs.is_empty(), "%s: all steps done, waits for '%s'" % [recipe.id, queue.waiting_for])
		if is_big:
			check(recipe.ingredients.keys().all(func(id: StringName) -> bool: return pack.count_of(id) >= recipe.ingredients[id] * 2), "all parts for two of %s" % recipe.id)
			continue
		check(pack.count_of(recipe.main_result()) >= recipe.results[recipe.main_result()] * 2, "%s is made" % recipe.id)


## Nobody carries a well about. What is taken apart gives back what went in, and never more.
func test_big_things_are_built_where_they_will_stand() -> void:
	var big: Array[StringName] = []
	for recipe in book.all():
		var definition := book.raised_by(recipe)
		if definition == null:
			continue
		big.append(definition.id)
		equal(recipe.results, {recipe.main_result(): 1} as Dictionary[StringName, int], "%s: one at a time" % recipe.id)
		check(not definition.hangs_on_wall and definition.catches.is_empty(), "%s stands on its own" % recipe.id)
		for id in definition.salvage:
			check(recipe.ingredients.get(id, 0) >= definition.salvage[id], "%s gives no more %s back than it took" % [recipe.id, id])
		for other in book.all():
			check(not other.ingredients.has(recipe.main_result()), "nothing is made out of %s" % recipe.id)
	big.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	equal(big, [&"bed", &"campfire", &"chest", &"compost_heap", &"drying_rack", &"hearth", &"kiln", &"raft", &"rain_barrel", &"sand_filter", &"smoke_rack", &"still", &"trough", &"well", &"workbench"] as Array[StringName], "all of them")
	for definition in StationField.load_definitions():
		check(definition.is_built_in_place == (definition.id in big), "%s has a recipe" % definition.id)
