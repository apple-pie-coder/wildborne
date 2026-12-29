extends TestCase
## Rules of lights, hearths, filters, mending, salt and burnt food, without a world.

var catalogue := ItemCatalogue.load_default()
var book := RecipeBook.load_default(catalogue)
var pack: Inventory


func before_each() -> void:
	pack = Inventory.new(24)


func _state(id: String) -> StationState:
	return StationState.new(load("res://data/stations/%s.tres" % id) as StationDefinition, book)


func _burning(id: String = "campfire") -> StationState:
	var state := _state(id)
	state.fuel_minutes = 700.0
	state.light()
	return state


func test_food_burns_when_it_is_left_on_the_fire() -> void:
	var fire := _burning()
	var warned := [0]
	var burnt := [0]
	fire.food_at_risk.connect(func() -> void: warned[0] += 1)
	fire.food_burnt.connect(func() -> void: burnt[0] += 1)
	pack.add(catalogue.find(&"raw_meat"), 3)
	fire.queue.add(book.find(&"roasted_meat"), 3, pack)
	for i in 44:
		fire.advance(0.2, 0.0, 15.0, 1.0)
	equal(fire.left_on, 0.0, "nothing burns while more is being roasted")
	equal(fire.output.count_of(&"roasted_meat"), 2, "two pieces are ready")
	fire.advance(0.2, 0.0, 15.0, 1.0)
	equal(fire.output.count_of(&"roasted_meat"), 3, "then the last")
	for i in 112:
		fire.advance(0.2, 0.0, 15.0, 1.0)
	equal([warned[0], burnt[0]], [1, 0], "a warning comes in time")
	check(fire.is_scorching(), "and one can see it")
	for i in 75:
		fire.advance(0.2, 0.0, 15.0, 1.0)
	equal(burnt[0], 1, "then it is too late")
	equal(fire.output.count_of(&"roasted_meat"), 0, "no meat is left")
	equal(fire.output.stack_at(0).item.id, &"burnt_food", "only what is burnt")
	equal(fire.output.stack_at(0).count, 3, "as much as there was")
	for i in 400:
		fire.advance(0.2, 0.0, 15.0, 1.0)
	equal([warned[0], burnt[0]], [1, 1], "and it does not burn twice")


func test_food_is_safe_where_nothing_burns() -> void:
	var fire := _burning()
	fire.output.add(catalogue.find(&"roasted_fish"), 2)
	fire.advance(20.0, 0.0, 15.0, 100.0)
	check(fire.left_on > 50.0, "it lies over the flames")
	fire.put_out()
	fire.advance(200.0, 0.0, 15.0, 1000.0)
	equal(fire.output.count_of(&"roasted_fish"), 2, "not when the fire is out")
	for kind: String in ["roasted_meat", "roasted_fish", "roasted_root", "roasted_turnip", "flatbread"]:
		check(catalogue.find(StringName(kind)).burns_into != null, "%s can burn" % kind)
	var smoke := _burning("smoke_rack")
	smoke.output.add(catalogue.find(&"smoked_meat"), 4)
	smoke.advance(300.0, 0.0, 15.0, 1500.0)
	equal(smoke.output.count_of(&"smoked_meat"), 4, "smoked meat hangs too high for that")
	var fire_with_soup := _burning()
	fire_with_soup.output.add(catalogue.find(&"nettle_soup"), 1)
	fire_with_soup.advance(100.0, 0.0, 15.0, 500.0)
	equal(fire_with_soup.output.count_of(&"nettle_soup"), 1, "soup stays in its bowl")


func test_burnt_food_does_for_charcoal() -> void:
	pack.add(catalogue.find(&"burnt_food"), 2)
	equal(pack.count_of(&"charcoal"), 2, "it counts as charcoal")


func test_water_drips_through_sand() -> void:
	var filter := _state("sand_filter")
	equal(filter.pour_raw(4), 4, "a pot goes in")
	filter.advance(1.0, 0.0, 15.0, 11.0)
	equal(filter.drinks(), 0, "it takes its time")
	filter.advance(1.0, 0.0, 15.0, 2.0)
	equal(filter.drinks(), 1, "a drink after a while")
	filter.advance(400.0, 1.0, 15.0, 400.0)
	equal(filter.drinks(), 4, "then all of it, and not more, rain or not")
	near(filter.raw_water, 0.0, "nothing is left in the sand")
	equal(filter.pour_raw(20), 8, "it holds eight drinks")
	filter.advance(400.0, 0.0, 15.0, 400.0)
	equal(filter.drinks(), 8, "the lower tub fills")
	near(filter.raw_water, 4.0, "and the rest waits above", 0.01)
	filter.draw_water(3)
	filter.advance(100.0, 0.0, 15.0, 100.0)
	equal(filter.drinks(), 8, "until there is room again")
	var copy := _state("sand_filter")
	copy.load_data(filter.to_data(), catalogue)
	near(copy.raw_water, filter.raw_water, "a save keeps both", 0.01)
	equal(copy.drinks(), 8, "clean water too")


func test_salt_comes_from_the_sea() -> void:
	var pot := catalogue.find(&"clay_pot")
	equal(pot.fills_salt_into, &"pot_sea", "a pot takes sea water")
	check(not catalogue.find(&"pot_sea").is_consumable(), "nobody drinks it")
	check(catalogue.find(&"wooden_bowl").fills_salt_into == &"", "a bowl does not, it would burn over the fire")
	pack.add(catalogue.find(&"pot_sea"), 1)
	var fire := _burning()
	equal(fire.queue.add(book.find(&"salt"), 1, pack), "", "it goes on the fire")
	fire.advance(12.0, 0.0, 15.0, 50.0)
	fire.collect(pack)
	equal([pack.count_of(&"salt"), pack.count_of(&"clay_pot")], [3, 1], "salt stays, and the pot")


func test_salted_food_keeps_and_cooks_like_fresh() -> void:
	for pair: Array in [[&"raw_meat", &"salted_meat", &"smoked_meat", &"roasted_meat"], [&"raw_fish", &"salted_fish", &"smoked_fish", &"roasted_fish"]]:
		check(catalogue.find(pair[1]).keeps_days > catalogue.find(pair[0]).keeps_days * 8.0, "%s keeps far longer" % pair[1])
		check(catalogue.find(pair[2]).keeps_days > catalogue.find(pair[1]).keeps_days, "%s longest" % pair[2])
		pack.add(catalogue.find(pair[1]), 1)
		var queue := CraftingQueue.new(book)
		equal(queue.problem_with(book.find(pair[3]), 1, pack), "", "%s can be roasted" % pair[1])


func test_a_worn_tool_can_be_mended() -> void:
	for id: StringName in [&"worn_hatchet", &"stone_axe", &"stone_pickaxe", &"stone_knife", &"stone_hoe", &"mallet", &"spear", &"bow", &"fishing_rod", &"copper_axe", &"copper_pickaxe", &"copper_knife"]:
		var item := catalogue.find(id)
		check(not item.mends_with.is_empty(), "%s can be mended" % id)
		for part in item.mends_with:
			check(catalogue.has(part), "%s takes %s" % [id, part])
	pack.add(catalogue.find(&"stone_axe"), 1, 10)
	pack.mend(0, 60)
	equal(pack.stack_at(0).durability, 60, "it has uses again")
	pack.mend(0, 9999)
	equal(pack.stack_at(0).durability, catalogue.find(&"stone_axe").max_durability, "never more than new")
	pack.mend(0, 5)
	equal(pack.stack_at(0).durability, catalogue.find(&"stone_axe").max_durability, "and it gets no worse")


func test_lights_burn_what_they_are_made_for() -> void:
	var holder := _state("torch_holder")
	pack.add(catalogue.find(&"log"), 1)
	check(not holder.feed(pack, 0).is_empty(), "no logs in a torch holder")
	pack.take(0)
	pack.add(catalogue.find(&"torch"), 1, 120)
	equal(holder.feed(pack, 0), "", "a torch")
	near(holder.fuel_minutes, 240.0, "burns twice as long as in the hand")
	check(holder.is_lit, "from the start")
	pack.add(catalogue.find(&"torch"), 1)
	check(not holder.feed(pack, 0).is_empty(), "there is only room for one")
	equal(holder.leftovers(catalogue)[0].durability, 120, "it can be taken back")
	holder.advance(236.0)
	equal(holder.leftovers(catalogue).size(), 0, "but not when only a stump is left")
	holder.advance(10.0)
	check(not holder.is_lit and holder.fuel_minutes == 0.0, "in the end it is gone")
	equal(holder.feed(pack, 0), "", "and the next one fits")
	check(not holder.definition.heats() and holder.definition.scares(), "a torch does not warm, but animals keep away")
	check(not _state("clay_lamp").definition.scares(), "from a lamp they do not")


func test_wood_lasts_longer_in_a_hearth() -> void:
	var hearth := _state("hearth")
	pack.add(catalogue.find(&"firewood"), 2)
	hearth.add_fuel(&"firewood", pack, catalogue)
	hearth.add_fuel(&"firewood", pack, catalogue)
	near(hearth.fuel_minutes, catalogue.find(&"firewood").fuel_minutes * 3.2, "two pieces", 0.01)
	equal(hearth.unburnt(catalogue).size(), 2, "both are still whole")
	hearth.light()
	hearth.advance(catalogue.find(&"firewood").fuel_minutes * 1.5, 1.0)
	check(hearth.is_lit, "rain does not reach it")
	equal(hearth.unburnt(catalogue).size(), 1, "one has caught")
	equal(hearth.definition.work_kind(), &"campfire", "it does what a campfire does")


func test_a_named_chest_is_saved() -> void:
	var chest := _state("chest")
	chest.label = "Seeds"
	var copy := _state("chest")
	copy.load_data(chest.to_data(), catalogue)
	equal(copy.label, "Seeds", "the name comes back")
	equal(_state("chest").to_data().has("label"), false, "one without a name says nothing about it")


func test_saves_from_version_9_open() -> void:
	var made := SaveMigrator.new().migrate({"player": {}, "world": {"stations": []}}, 9)
	check(made.has("payload"), "a save of 0.9.0 is brought up to date")
