extends TestCase
## The weather and the seasons as numbers.


func _sky(world_seed: int, minutes: float, clock: WorldClock = WorldClock.new()) -> SkyState:
	return WeatherPlan.new(world_seed).at(minutes / 60.0, clock.year_at(minutes), clock.sun_hour_at(minutes))


func _facts(sky: SkyState) -> Array:
	return [sky.cloud, sky.falling, sky.storm, sky.fog, sky.wind, sky.wind_angle, sky.shift_c]


func test_the_same_seed_has_the_same_weather() -> void:
	var differs := 0
	for hour in 200:
		var minutes := hour * 377.0
		equal(_facts(_sky(77, minutes)), _facts(_sky(77, minutes)), "hour %d" % hour)
		differs += int(_facts(_sky(77, minutes)) != _facts(_sky(78, minutes)))
	check(differs > 190, "another seed has other weather")


func test_the_weather_of_a_year_is_mixed_and_never_wild() -> void:
	for world_seed: int in [1, 1234, 987654]:
		var rainy := 0
		var clear := 0
		var longest := 0
		var run := 0
		var before: SkyState
		var hours := 40 * 24
		for hour in hours:
			var sky := _sky(world_seed, hour * 60.0)
			for value: float in [sky.cloud, sky.falling, sky.storm, sky.fog, sky.wind]:
				check(value >= 0.0 and value <= 1.0, "within bounds")
			rainy += int(sky.falling > 0.05)
			clear += int(sky.cloud < 0.38)
			run = run + 1 if sky.falling > 0.05 else 0
			longest = maxi(longest, run)
			if before != null:
				check(absf(sky.shift_c - before.shift_c) < 3.5 and absf(sky.wind - before.wind) < 0.45, "no leaps from hour to hour")
			before = sky
		check(rainy > hours * 0.05 and rainy < hours * 0.35, "seed %d: it rains %d%% of the time" % [world_seed, 100 * rainy / hours])
		check(clear > hours * 0.25, "and is often clear: %d%%" % [100 * clear / hours])
		print("    seed %d: rain %d%%, clear %d%%, longest %d h" % [world_seed, 100 * rainy / hours, 100 * clear / hours, longest])
		check(longest < 60, "no rain without end: %d hours" % longest)
		for hour in 24:
			equal(_sky(world_seed, hour * 60.0).falling, 0.0, "the first day is dry")


func test_seasons_change_warmth_and_the_length_of_days() -> void:
	var clock := WorldClock.new()
	clock.season_days = 10
	clock.advance_minutes(15.0 * 1440.0)
	equal(clock.season(), Calendar.Season.SUMMER, "after ten days it is summer")
	var summer := [clock.sunset() - clock.sunrise(), Climate.air_c(0.56, clock.year(), 14.0, SkyState.new())]
	clock.advance_minutes(20.0 * 1440.0)
	equal(clock.season(), Calendar.Season.WINTER, "after thirty it is winter")
	var winter := [clock.sunset() - clock.sunrise(), Climate.air_c(0.56, clock.year(), 14.0, SkyState.new())]
	check(summer[0] > winter[0] + 4.0, "long and short days: %.1f and %.1f" % [summer[0], winter[0]])
	check(summer[1] > winter[1] + 12.0, "warm and cold: %.0f and %.0f" % [summer[1], winter[1]])
	clock.advance_minutes(10.0 * 1440.0)
	equal(clock.season(), Calendar.Season.SPRING, "and round again")
	for length in Calendar.LENGTHS:
		clock.season_days = length
		check(clock.year() >= 0.0 and clock.year() < 1.0 and clock.day_of_season() <= length, "with seasons of %d days" % length)


func test_snow_gathers_melts_and_wets_the_ground() -> void:
	var ground := GroundWeather.new()
	var snowing := SkyState.new()
	snowing.cloud = 1.0
	snowing.falling = 0.7
	for hour in 12:
		ground.step(snowing, 0.875, 12.0)
	check(ground.snow_at(0.5) > 0.5, "half a day of snow lies deep: %.2f" % ground.snow_at(0.5))
	check(ground.snow_at(0.1) >= ground.snow_at(0.9), "no less where it is colder")
	var before := ground.snow_at(0.6)
	for hour in 24:
		ground.step(SkyState.new(), 0.2, 14.0)
	check(ground.snow_at(0.6) < before * 0.5, "spring takes it away")
	var rain := GroundWeather.new()
	for hour in 3:
		rain.step(snowing, 0.4, 12.0)
	check(rain.wet_at(0.6) > 0.7 and rain.snow_at(0.6) == 0.0, "summer rain wets: %.2f" % rain.wet_at(0.6))
	for hour in 48:
		rain.step(SkyState.new(), 0.4, 14.0)
	check(rain.wet_at(0.6) < 0.1, "and dries")


func test_the_ground_is_the_same_whether_watched_or_not() -> void:
	var sampler := LandGenerators.create(1, 5)
	var watched := WorldClock.new()
	var left := WorldClock.new()
	var one := Weather.new(watched, sampler)
	var two := Weather.new(left, sampler)
	for step in 6 * 24 * 4:
		watched.advance_minutes(15.0)
		one.advance()
	left.advance_minutes(6 * 24 * 60.0)
	two.advance()
	equal(one.ground.snow, two.ground.snow, "snow")
	equal(one.ground.wet, two.ground.wet, "wet")
	var three := Weather.new(left, sampler)
	three.load_data(JSON.parse_string(JSON.stringify(two.to_data())))
	for band in GroundWeather.BANDS:
		near(three.ground.wet[band], two.ground.wet[band], "saved wet", 0.0001)
	for bad: Variant in [null, 3, {"hour": -4}, {"hour": 5, "snow": [1], "wet": "x"}, {"hour": 1e12, "snow": [], "wet": []}]:
		three.load_data(bad)
		equal(three.ground.hour, floori(left.total_minutes / 60.0), "damaged records are worked out again")
