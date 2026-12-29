extends TestCase
## Soil, crops and digging as numbers.

var catalogue := ItemCatalogue.load_default()


func _bed(crop: StringName, water: float = 0.6) -> GardenState:
	var bed := GardenState.new()
	bed.crop = CropDefinition.find(crop)
	bed.moisture = water
	return bed


func test_every_crop_is_complete_and_can_be_found() -> void:
	check(CropDefinition.all().size() >= 4, "crops were found")
	for crop in CropDefinition.all():
		equal(crop.validation_errors(catalogue), PackedStringArray(), "%s" % crop.id)
		equal(CropDefinition.grown_from(crop.seed_item), crop, "%s grows from its seed" % crop.id)
	for find: Array in Digging.FINDS:
		check(CropDefinition.grown_from(find[0]) != null, "%s from the ground can be sown" % find[0])


func test_a_harvest_gives_more_seed_than_was_sown() -> void:
	for crop in CropDefinition.all():
		for dice in 30:
			var bed := _bed(crop.id)
			bed.growth = 1.0
			bed.fertility = 0.3
			var given := bed.harvest(dice)
			var seeds := given.get(catalogue.find(crop.seed_item), 0) as int
			check(seeds >= crop.seeds_needed, "%s keeps going even on poor soil: %d" % [crop.id, seeds])


func test_growth_needs_water_and_warmth() -> void:
	var good := _bed(&"turnip")
	var dry := _bed(&"turnip", 0.0)
	var cold := _bed(&"turnip")
	good.advance(600.0, 0.0, 14.0)
	dry.advance(600.0, 0.0, 14.0)
	cold.advance(600.0, 0.0, -2.0)
	check(good.growth > 0.15, "it grows: %.2f" % good.growth)
	equal(dry.growth, 0.0, "not without water")
	equal(cold.growth, 0.0, "not in the cold")


func test_time_in_one_piece_or_in_many_comes_to_the_same() -> void:
	var one := _bed(&"beans", 0.9)
	var many := _bed(&"beans", 0.9)
	for i in 60:
		one.advance(12.0, 0.0, 16.0)
	for i in 7200:
		many.advance(0.1, 0.0, 16.0)
	near(one.growth, many.growth, "growth", 0.003)
	near(one.moisture, many.moisture, "water", 0.001)


func test_thirst_and_frost_kill_and_the_bed_can_be_used_again() -> void:
	var bed := _bed(&"beans", 0.0)
	for i in 200:
		bed.advance(12.0, 0.0, 15.0)
	check(bed.is_dead(), "dried up")
	check(not bed.is_ripe() and bed.harvest(1).is_empty(), "nothing to harvest")
	bed.clear()
	check(bed.is_empty() and bed.health == 1.0, "ready again")
	var frozen := _bed(&"beans")
	for i in 120:
		frozen.advance(12.0, 0.0, -6.0)
	check(frozen.is_dead(), "beans do not survive hard frost")
	var bush := _bed(&"berry_bush", 1.0)
	for i in 120:
		bush.advance(12.0, 0.1, -12.0)
	check(not bush.is_dead(), "a berry bush does")


func test_rain_waters_and_compost_feeds() -> void:
	var bed := _bed(&"barley", 0.1)
	bed.advance(60.0, 1.0, 12.0)
	check(bed.moisture > 0.4, "an hour of downpour soaks the bed")
	var before := bed.fertility
	check(bed.feed() and bed.fertility > before, "compost makes it richer")
	bed.fertility = 1.0
	check(not bed.feed(), "none is wasted")
	bed.moisture = 1.0
	check(not bed.water(0.3), "nor water")


func test_a_bush_bears_again_and_other_crops_are_gone() -> void:
	var bush := _bed(&"berry_bush")
	bush.growth = 1.0
	check(not bush.harvest(3).is_empty(), "berries")
	check(not bush.is_empty() and not bush.is_ripe(), "the bush stays")
	var row := _bed(&"turnip")
	row.growth = 1.0
	row.harvest(3)
	check(row.is_empty(), "turnips are pulled out")


func test_sowing_takes_seeds_and_the_state_survives_saving() -> void:
	var pack := Inventory.new(10)
	pack.add(catalogue.find(&"barley_grain"), 5)
	var bed := GardenState.new()
	equal(bed.sow(CropDefinition.find(&"barley"), pack), "", "sown")
	equal(pack.count_of(&"barley_grain"), 1, "four are used")
	check(not bed.sow(CropDefinition.find(&"barley"), pack).is_empty(), "not twice")
	bed.advance(500.0, 0.0, 14.0)
	var copy := GardenState.new()
	copy.load_data(JSON.parse_string(JSON.stringify(bed.to_data())))
	equal(copy.crop, bed.crop, "crop")
	near(copy.growth, bed.growth, "growth", 0.000001)
	near(copy.moisture, bed.moisture, "water", 0.000001)
	for bad: Variant in [null, 7, {"crop": "stone", "growth": "x", "moisture": NAN, "borne": true}]:
		var odd := GardenState.new()
		odd.load_data(bad)
		check(odd.is_empty() and is_finite(odd.moisture) and odd.growth == 0.0, "damaged data gives an empty bed")


func test_the_first_beds_give_every_kind_of_seed() -> void:
	for world_seed: int in [1, 1234, 99]:
		var kinds: Dictionary[StringName, bool] = {}
		for beds in 3:
			for id in Digging.finds(world_seed, beds):
				kinds[id] = true
				check(Digging.finds(world_seed, beds)[id] >= CropDefinition.grown_from(id).seeds_needed, "enough for a bed")
		equal(kinds.size(), 3, "barley, turnips and beans")
	for beds in 40:
		check(not Digging.finds(5, beds).is_empty(), "a bed always gives something")
