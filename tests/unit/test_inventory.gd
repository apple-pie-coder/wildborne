extends TestCase

var wood := SampleItems.make(&"wood", 10, 2.0)
var stone := SampleItems.make(&"stone", 5, 1.0)
var axe := SampleItems.tool(&"axe", &"axe", 3)
var bag := Inventory.new(4)


func test_add_fills_stacks_before_new_slots() -> void:
	equal(bag.add(wood, 7), 0, "leftover")
	equal(bag.add(wood, 6), 0, "leftover of the second add")
	equal(bag.stack_at(0).count, 10, "first stack")
	equal(bag.stack_at(1).count, 3, "second stack")
	near(bag.total_weight(), 26.0, "weight")


func test_add_returns_what_does_not_fit() -> void:
	equal(bag.add(stone, 23), 3, "leftover")
	equal(bag.count_of(&"stone"), 20, "stored")
	equal(bag.space_for(stone), 0, "space")
	equal(bag.add(stone, -4), 0, "negative amounts add nothing")
	equal(bag.count_of(&"stone"), 20, "unchanged")


func test_remove_is_all_or_nothing() -> void:
	bag.add(wood, 12)
	check(not bag.remove(&"wood", 13), "removing too much must fail")
	equal(bag.count_of(&"wood"), 12, "nothing taken")
	check(not bag.remove(&"wood", -1), "removing a negative amount must fail")
	check(bag.remove(&"wood", 11), "removing 11 works")
	equal(bag.count_of(&"wood"), 1, "one left")


func test_exchange_changes_nothing_when_it_fails() -> void:
	bag.add(wood, 40)
	check(not bag.exchange({wood: 5}, {stone: 6}), "no room for the result")
	equal(bag.count_of(&"wood"), 40, "ingredients kept")
	check(not bag.exchange({stone: 1}, {wood: 1}), "ingredient missing")
	check(not bag.exchange({wood: -5}, {stone: 1}), "negative ingredients rejected")
	check(bag.exchange({wood: 10}, {stone: 5}), "fits once a slot is freed")
	equal([bag.count_of(&"wood"), bag.count_of(&"stone")], [30, 5], "exchanged")


func test_move_merges_swaps_and_never_duplicates() -> void:
	bag.add(wood, 14)
	bag.add(stone, 2)
	check(bag.move(1, 0), "moving onto a full stack swaps")
	equal([bag.stack_at(0).count, bag.stack_at(1).count], [4, 10], "swapped")
	check(bag.move(0, 2), "different items swap")
	equal(bag.stack_at(0).item, stone, "stone moved")
	check(not bag.move(3, 0), "an empty slot has nothing to move")
	check(not bag.move(0, 0), "moving onto itself does nothing")
	check(not bag.move(0, 99), "outside the bag")
	equal([bag.count_of(&"wood"), bag.count_of(&"stone")], [14, 2], "totals")


func test_moving_to_another_inventory_keeps_the_sum() -> void:
	var one := Inventory.new(3)
	var other := Inventory.new(2)
	var catalogue := ItemCatalogue.load_default()
	one.add(catalogue.find(&"stone"), 45)
	other.add(catalogue.find(&"stone"), 15)
	other.add(catalogue.find(&"stone_axe"), 1, 40)
	check(one.move_to(0, other, 0), "tops up")
	equal([one.count_of(&"stone"), other.count_of(&"stone")], [40, 20], "as far as it goes")
	check(one.move_to(0, other, 1), "or changes places")
	equal(one.stack_at(0).durability, 40, "with its wear")
	equal(one.send_to(1, other, 20), 5, "only what fits")
	equal(one.send_to(1, other, 20), 0, "a full one takes nothing")
	equal(other.send_to(0, one, 7), 7, "and only as many as asked for")
	equal(one.count_of(&"stone") + other.count_of(&"stone"), 60, "nothing lost")
	check(not one.move_to(0, one, 1) and not one.move_to(9, other, 0), "nonsense is refused")


func test_split() -> void:
	bag.add(wood, 9)
	check(bag.split(0, 4), "split works")
	equal([bag.stack_at(0).count, bag.stack_at(1).count], [5, 4], "halves")
	check(not bag.split(0, 5), "splitting off everything is a move, not a split")
	check(not bag.split(0, 2, 1), "the target must be empty")
	check(not bag.split(0, -2), "negative split rejected")
	equal(bag.count_of(&"wood"), 9, "total")


func test_sort_keeps_the_quick_bar_and_totals() -> void:
	bag = Inventory.new(8)
	bag.add(axe, 1)
	bag.add(wood, 3)
	bag.add(stone, 5)
	bag.split(1, 1, 7)
	bag.sort_from(1)
	equal(bag.stack_at(0).item, axe, "quick bar untouched")
	equal([bag.count_of(&"wood"), bag.count_of(&"stone")], [3, 5], "totals")
	equal(bag.stack_at(1).item, stone, "alphabetical")
	equal(bag.stack_at(2).count, 3, "loose wood merged")
	check(bag.stack_at(3) == null, "no gaps")


func test_tools_wear_out_and_never_stack() -> void:
	bag.add(axe, 2)
	equal(bag.stack_at(1).count, 1, "one per slot")
	check(not bag.wear(0, 2), "still usable")
	equal(bag.stack_at(0).durability, 1, "wear counted")
	check(bag.wear(0, 1), "breaks")
	check(bag.stack_at(0) == null, "broken tool is gone")
	equal(bag.find_tool(&"axe"), 1, "spare found")
	equal(bag.find_tool(&"pick"), Inventory.NO_SLOT, "no such tool")


func test_best_tool_is_chosen() -> void:
	bag.add(axe, 1)
	bag.add(SampleItems.tool(&"good_axe", &"axe", 9, 3.0), 1)
	equal(bag.find_tool(&"axe"), 1, "strongest wins")


func test_take_part_of_a_stack() -> void:
	bag.add(wood, 6)
	equal(bag.take(0, 2).count, 2, "taken")
	equal(bag.stack_at(0).count, 4, "left")
	equal(bag.take(0).count, 4, "take all")
	check(bag.is_empty(), "empty")
	check(bag.take(0) == null, "nothing to take")


func test_save_round_trip_and_bad_entries() -> void:
	var catalogue := ItemCatalogue.new()
	catalogue.register(wood)
	catalogue.register(axe)
	bag.add(axe, 1)
	bag.wear(0, 1)
	bag.add(wood, 13)
	var text := JSON.stringify(bag.to_data())
	var loaded := Inventory.new(4)
	equal(loaded.load_data(JSON.parse_string(text), catalogue).size(), 0, "no problems")
	equal(loaded.stack_at(0).durability, 2, "wear kept")
	equal(loaded.count_of(&"wood"), 13, "wood kept")
	var problems := loaded.load_data([
		{"item": "ghost", "count": 1, "slot": 0}, {"item": "wood", "count": -5, "slot": 1},
		{"item": "wood", "count": 999, "slot": 2}, {"item": "wood", "count": 1, "slot": 77}, "junk"], catalogue)
	equal(problems.size(), 5, "every bad entry reported")
	equal(loaded.count_of(&"wood"), 10, "clamped to one legal stack")


func test_food_ages_mixes_and_goes_bad() -> void:
	var rotten := SampleItems.make(&"rotten", 20, 0.1)
	var meat := SampleItems.make(&"meat", 10, 0.5)
	meat.keeps_days = 2.0
	meat.spoils_into = rotten
	bag.add(meat, 4)
	bag.add(wood, 3)
	var gone: Array[int] = []
	bag.spoiled.connect(func(_item: ItemDefinition, count: int) -> void: gone.append(count))
	bag.age(1440.0)
	near(bag.stack_at(0).staleness, 0.5, "half of two days")
	equal(bag.stack_at(0).freshness(), ItemStack.Freshness.OLD, "shows its age")
	bag.add(meat, 4)
	near(bag.stack_at(0).staleness, 0.25, "fresh meat on top of it")
	bag.split(0, 3)
	near(bag.stack_at(2).staleness, 0.25, "the same in both halves")
	var again := Inventory.new(4)
	var catalogue := ItemCatalogue.new()
	catalogue.register(meat)
	catalogue.register(wood)
	again.load_data(JSON.parse_string(JSON.stringify(bag.to_data())), catalogue)
	near(again.stack_at(0).staleness, 0.25, "kept in the save", 0.001)
	bag.age(2880.0)
	equal([bag.count_of(&"meat"), bag.count_of(&"rotten"), bag.count_of(&"wood")], [0, 8, 3], "all of it has gone bad, wood does not")
	equal(gone, [5, 3] as Array[int], "told once for each stack")


func test_what_stands_in_for_something_goes_last() -> void:
	var raw := SampleItems.make(&"raw", 5, 0.5)
	var clean := SampleItems.make(&"clean", 5, 0.5)
	clean.counts_as = &"raw"
	bag.add(raw, 1)
	bag.add(clean, 2)
	equal([bag.count_of(&"raw"), bag.count_of(&"clean")], [3, 2], "clean does as raw")
	check(bag.remove(&"raw", 2), "taken")
	equal([bag.stack_at(0), bag.count_of(&"clean")], [null, 1], "the raw one first")
	check(not bag.remove(&"raw", 2), "not more than there is")


func test_cold_air_keeps_food() -> void:
	check(Spoiling.pace(-10.0) < 0.2 and Spoiling.pace(4.0) < Spoiling.pace(10.0) and Spoiling.pace(10.0) < Spoiling.pace(25.0), "the colder the better")
	near(Spoiling.pace(10.0), 1.0, "ten degrees is the measure")
