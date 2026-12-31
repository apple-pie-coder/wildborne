extends TestCase
## The rules by which houses wear out and are mended, see Wear and Weathering.


func _sky(wind: float, falling: float = 0.0) -> SkyState:
	var sky := SkyState.new()
	sky.wind = wind
	sky.falling = falling
	return sky


func test_better_material_lasts_longer() -> void:
	for steep: String in ["", "steep_"]:
		var straw := Huts.part(StringName(steep + "roof"))
		var shingles := Huts.part(StringName(steep + "shingle_roof"))
		var slabs := Huts.part(StringName(steep + "slab_roof"))
		check(straw.lasts_days < shingles.lasts_days and shingles.lasts_days < slabs.lasts_days, "%sroofs: straw, shingles, slabs" % steep)
		check(straw.holds < shingles.holds and shingles.holds < slabs.holds, "and in a storm")
	check(Huts.part(&"steep_roof").lasts_days > Huts.part(&"roof").lasts_days, "water runs off a steep roof faster")
	check(Huts.part(&"wall").lasts_days < Huts.part(&"stone_wall").lasts_days, "stone walls outlast boards")
	for part in Huts.book().values() as Array:
		check(part.lasts_days <= 0.0 or part.lasts_days >= 40.0, "%s lasts a year at least: %.0f days" % [part.id, part.lasts_days])
		check(part.lasts_days <= 0.0 or not part.cost.is_empty(), "%s can be mended with something" % part.id)


func test_a_worn_part_does_its_work_until_it_is_damaged() -> void:
	equal([Wear.duty(1.0), Wear.duty(Wear.WORN), Wear.duty(Wear.DAMAGED)], [1.0, 1.0, 1.0], "all of it")
	equal(Wear.duty(0.0), Wear.LEAST_DUTY, "and little in the end")
	var last := 1.0
	for i in 41:
		var now := Wear.duty(1.0 - i / 40.0)
		check(now <= last + 0.0001, "never more than before")
		last = now
	equal([Wear.words(1.0), Wear.words(0.8), Wear.words(0.5), Wear.words(0.2), Wear.words(0.0)], ["as good as new", "a little worn", "worn", "damaged", "broken"], "in words")


func test_rain_wears_more_than_sunshine_and_a_year_of_both_is_a_year() -> void:
	check(Wear.weather_of(_sky(0.2, 0.8)) > Wear.weather_of(_sky(0.2)) * 3.0, "an hour of rain")
	var plan := WeatherPlan.new(1234)
	var total := 0.0
	var hours := Calendar.USUAL_SEASON_DAYS * 4 * 24 * 3
	for hour in hours:
		total += Wear.weather_of(plan.at(hour + 0.5, fposmod(hour / 960.0, 1.0), hour % 24))
	near(total / hours, 1.0, "an average hour of three years", 0.25)


func test_a_storm_hits_the_side_it_comes_from() -> void:
	var sky := _sky(0.95)
	sky.wind_angle = 0.0
	var hits := {-1: 0, 1: 0}
	var straw := Huts.part(&"roof")
	for hour in 4000:
		for side: int in hits:
			# The wind blows towards +X, so what looks to -X gets it.
			hits[side] += int(Wear.blow(straw, sky, Vector2(side, 0.0), Wear.dice(7, hour, Vector3i(1, 2, 3), Vector4i(side, 0, 0, 0))) > 0.0)
	check(hits[-1] > hits[1] * 3, "windward %d, leeward %d" % [hits[-1], hits[1]])
	equal(Wear.blow(straw, _sky(0.55), Vector2.ZERO, Vector2.ZERO), 0.0, "a fresh wind does nothing")
	equal(Wear.blow(Huts.part(&"stone_wall"), sky, Vector2.ZERO, Vector2.ZERO), 0.0, "nor does a gale to stone")
	var blow := Wear.blow(straw, sky, Vector2.ZERO, Vector2(0.0, 1.0))
	check(blow > 0.4 and blow < 0.7, "a hit never takes a whole new roof: %.2f" % blow)


func test_the_dice_of_an_hour_stay_the_same() -> void:
	var one := Wear.dice(1234, 500, Vector3i(4, 5, 6), Vector4i(1, 2, 3, 4))
	equal(one, Wear.dice(1234, 500, Vector3i(4, 5, 6), Vector4i(1, 2, 3, 4)), "asked twice")
	check(one != Wear.dice(1234, 501, Vector3i(4, 5, 6), Vector4i(1, 2, 3, 4)), "another hour")
	var sum := Vector2.ZERO
	for i in 4000:
		sum += Wear.dice(99, i, Vector3i(1, 1, 1), Vector4i(0, 1, i % 7, 0))
	near(sum.x / 4000.0, 0.5, "even", 0.03)
	near(sum.y / 4000.0, 0.5, "even", 0.03)


func test_mending_costs_less_than_a_new_part_and_taking_down_is_no_way_around_it() -> void:
	for part in Huts.book().values() as Array:
		if part.lasts_days <= 0.0:
			continue
		var placed := PlacedPart.new(part, Vector4i.ZERO)
		equal(Wear.mending_cost(placed), {} as Dictionary[StringName, int], "%s is new" % part.id)
		equal(Wear.given_back(placed), placed.paid, "and all of it comes back")
		for sound: float in [0.9, 0.6, 0.3, 0.0]:
			placed.sound = sound
			var needs := Wear.mending_cost(placed)
			equal(needs.size(), 1, "%s needs one kind of material" % part.id)
			var id: StringName = needs.keys()[0]
			check(needs[id] >= 1 and needs[id] <= part.cost[id], "%s at %.1f: %d of %d" % [part.id, sound, needs[id], part.cost[id]])
			check(part.cost[id] == 1 or needs[id] < part.cost[id], "%s: mending is cheaper" % part.id)
			var back := Wear.given_back(placed)
			check(part.cost[id] - back.get(id, 0) >= needs[id], "%s at %.1f: nobody saves by building it anew" % [part.id, sound])


func test_only_what_the_weather_reaches_wears_out() -> void:
	var hut := Building.new()
	equal(Huts.hut(hut), PackedStringArray(), "a hut")
	var open := {}
	for placed in hut.parts():
		var way: Variant = Weathering._facing(hut, placed)
		if way != null:
			open[placed] = way
	for placed in hut.parts():
		match placed.part.layer:
			BuildingPart.Layer.ROOF:
				check(open.has(placed) and (open[placed] as Vector2).length() > 0.5, "the roof looks down its slope")
			BuildingPart.Layer.FLOOR:
				check(not open.has(placed), "the floor is dry")
			BuildingPart.Layer.EDGE:
				check(open.has(placed), "%s stands in the rain" % placed.part.id)
				var out := placed.centre() + Vector3(open[placed].x, 0.0, open[placed].y) * 0.6
				check(hut.floor_at(Vector3i(floori(out.x / BuildingGrid.CELL), 0, floori(out.z / BuildingGrid.CELL))) == null, "and looks outside: %s" % placed.at)
	var floor_alone := Building.new()
	Huts.add(floor_alone, &"foundation", 0, 0, 0)
	check(Weathering._facing(floor_alone, floor_alone.parts()[0]) != null, "a floor under the sky")
	var hall := Building.new()
	Huts.hall(hall, 60)
	check(hall.parts().any(func(placed: PlacedPart) -> bool: return Weathering._facing(hall, placed) == null), "a hall has dry parts")


func test_the_soundness_of_a_part_is_kept() -> void:
	var hut := Building.new()
	Huts.hut(hut)
	for placed in hut.parts():
		placed.sound = 0.25 if placed.part.layer == BuildingPart.Layer.ROOF else 1.0
	var copy := Building.new()
	copy.load_data(JSON.parse_string(JSON.stringify(hut.to_data()["parts"])), Huts.book())
	equal(copy.size(), hut.size(), "all parts")
	for placed in copy.parts():
		near(placed.sound, 0.25 if placed.part.layer == BuildingPart.Layer.ROOF else 1.0, "%s" % placed.part.id, 0.0001)
	check(not JSON.stringify(PlacedPart.new(Huts.part(&"wall"), Vector4i.ZERO).to_data()).contains("sound"), "nothing is written for a new one")


func test_storms_press_down_what_grows() -> void:
	var bed := GardenState.new()
	bed.crop = CropDefinition.find(&"barley") if CropDefinition.find(&"barley") != null else CropDefinition.all()[0]
	bed.growth = 0.05
	bed.moisture = 0.8
	bed.advance(60.0, 0.0, 18.0, 0.5)
	equal(bed.lodged, 0.0, "shoots only bend")
	bed.growth = 0.6
	var upright := bed.pace(18.0)
	bed.advance(60.0, 0.0, 18.0, 0.9)
	check(bed.is_flattened(), "tall plants lie down")
	check(bed.pace(18.0) < upright * 0.6, "and grow slowly")
	check("flattened" in bed.describe(18.0, 0.1)[1], "the bed says so: %s" % bed.describe(18.0, 0.1)[1])
	var copy := GardenState.new()
	copy.load_data(JSON.parse_string(JSON.stringify(bed.to_data())))
	near(copy.lodged, bed.lodged, "a save keeps it", 0.0001)
	bed.advance(WorldClock.MINUTES_PER_DAY * 2.6, 0.05, 18.0)
	equal(bed.lodged, 0.0, "after some days they stand again")
	check(bed.health > 0.9, "nothing has died")
