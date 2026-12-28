extends TestCase
## What the player has seen, the marks on the map, and the ways between them.


func test_land_is_known_only_after_somebody_was_near() -> void:
	var land := ExploredLand.new(8192.0)
	check(not land.knows(Vector2.ZERO), "nothing is known at first")
	equal(land.share(), 0.0, "share")
	land.look_from(Vector2(100, -300), 0.0)
	check(land.knows(Vector2(100, -300)), "the place itself")
	check(land.knows(Vector2(160, -300)), "and what is in sight")
	check(not land.knows(Vector2(500, -300)), "but not what is far off")
	var low := land.share()
	land.look_from(Vector2(-2000, 1000), 200.0)
	check(land.knows(Vector2(-1740, 1000)), "from a mountain one sees farther")
	check(land.share() > low * 3.0, "much farther")
	var version := land.version
	land.look_from(Vector2(-2001, 1000), 200.0)
	equal(land.version, version, "standing still changes nothing")


func test_places_at_the_edge_of_the_world_are_safe() -> void:
	var land := ExploredLand.new(512.0)
	for at: Vector2 in [Vector2(-256, -256), Vector2(256, 256), Vector2(9000, -9000)]:
		land.look_from(at, 50.0)
		check(land.knows(at), "%s" % at)
	land.reveal(Vector2.ZERO, 9000.0)
	equal(land.share(), 1.0, "everything can be known")


func test_known_land_survives_saving() -> void:
	var land := ExploredLand.new(8192.0)
	for i in 60:
		land.look_from(Vector2(i * 40.0 - 900.0, sin(i * 0.2) * 700.0), 20.0)
	var text: String = JSON.parse_string(JSON.stringify(land.to_data()))
	check(text.length() < 4000, "it takes little room: %d letters" % text.length())
	var again := ExploredLand.new(8192.0)
	check(again.load_data(text), "it can be read")
	equal(again.picture().get_data(), land.picture().get_data(), "and is the same")


func test_broken_map_data_means_nothing_is_known() -> void:
	var good := ExploredLand.new(8192.0)
	good.look_from(Vector2.ZERO, 0.0)
	for data: Variant in [null, 5, "", "AAAA", "not base64 at all!", good.to_data().left(12), Marshalls.raw_to_base64(PackedByteArray([1, 2, 3]).compress(FileAccess.COMPRESSION_ZSTD)), {}, "A".repeat(100000)]:
		var land := ExploredLand.new(8192.0)
		land.look_from(Vector2.ZERO, 0.0)
		check(not land.load_data(data), "'%s' is refused" % str(data).left(20))
		equal(land.share(), 0.0, "and nothing is left over")


func test_marks_get_names_and_can_be_changed() -> void:
	var marks := MapMarkers.new(8192.0)
	var first := marks.add(Vector2(10, 20))
	var second := marks.add(Vector2(30, 40))
	equal([first.title, second.title], ["Marker 1", "Marker 2"], "they are numbered")
	marks.remove(first)
	equal(marks.add(Vector2.ZERO).title, "Marker 1", "a free number is used again")
	marks.rename(second, "  Berries by\nthe river  ")
	equal(second.title, "Berries by the river", "names are tidied")
	marks.rename(second, "   ")
	equal(second.title, "Berries by the river", "an empty name keeps the old one")
	marks.rename(second, "x".repeat(300))
	equal(second.title.length(), MapMarker.LONGEST_TITLE, "long names are cut")
	marks.move(second, Vector2(99999, -5))
	equal(second.at, Vector2(4096, -5), "they stay in the world")
	marks.dress(second, &"fish", 3)
	equal(marks.find(second.id).icon, &"fish", "the icon")
	equal(marks.near(Vector2(4090, 0), 20.0), second, "found by place")
	equal(marks.near(Vector2(2000, 0), 20.0), null, "none there")


func test_there_is_room_for_many_marks_but_not_endless() -> void:
	var marks := MapMarkers.new(8192.0)
	for i in MapMarkers.MOST:
		check(marks.add(Vector2(i, 0)) != null, "mark %d" % i)
	equal(marks.add(Vector2.ZERO), null, "one too many")


func test_the_followed_mark_is_forgotten_with_the_mark() -> void:
	var marks := MapMarkers.new(8192.0)
	var told: Array[int] = [0]
	marks.followed_changed.connect(func() -> void: told[0] += 1)
	var mark := marks.add(Vector2(5, 5))
	marks.followed = mark
	marks.followed = mark
	equal(told[0], 1, "told once")
	marks.remove(mark)
	equal(marks.followed, null, "nothing is followed")
	equal(told[0], 2, "told again")


func test_marks_survive_saving() -> void:
	var marks := MapMarkers.new(8192.0)
	marks.add(Vector2(1.5, -2.25), "Home", &"home", 2)
	marks.remove(marks.add(Vector2(7, 7)))
	marks.followed = marks.add(Vector2(-800, 90), "Wölfe & \"Bären\"", &"danger", 1)
	var again := MapMarkers.new(8192.0)
	again.load_data(JSON.parse_string(JSON.stringify(marks.to_data())))
	equal(again.all.map(func(mark: MapMarker) -> Array: return [mark.at, mark.title, mark.icon, mark.colour]),
		[[Vector2(1.5, -2.25), "Home", &"home", 2], [Vector2(-800, 90), "Wölfe & \"Bären\"", &"danger", 1]], "all of them")
	equal(again.followed.title, "Wölfe & \"Bären\"", "the followed one too")


func test_nonsense_in_saved_marks_is_left_out() -> void:
	var marks := MapMarkers.new(8192.0)
	marks.load_data({"followed": "x", "markers": [5, null, {}, {"at": "here"}, {"at": [1]}, {"at": [1, "b"]}, {"at": [NAN, 2]}, {"at": [3.0, 4.0], "icon": "dragon", "colour": 99, "title": 12}]})
	equal(marks.all.size(), 1, "one could be read")
	equal([marks.all[0].at, marks.all[0].icon, marks.all[0].colour, marks.all[0].title], [Vector2(3, 4), &"pin", MapMarker.COLOURS.size() - 1, "12"], "with something sensible")
	marks.load_data({"markers": "none"})
	check(marks.all.is_empty(), "or nothing at all")


func test_every_kind_of_mark_has_a_picture_and_a_name() -> void:
	equal(MapMarker.COLOURS.size(), MapMarker.COLOUR_NAMES.size(), "colours")
	for kind in MapMarker.ICONS:
		check(MapMarker.picture_of(kind) != null, "%s has a picture" % kind)
		check(MapMarker.ICON_NAMES.has(kind), "%s has a name" % kind)


## A square world with a lake across the middle that can only be passed in the east.
func _effort_with_lake() -> PackedByteArray:
	var effort := PackedByteArray()
	effort.resize(ExploredLand.SIDE * ExploredLand.SIDE)
	effort.fill(10)
	for row in range(120, 136):
		for column in 200:
			effort[column + row * ExploredLand.SIDE] = 0
	return effort


func test_ways_lead_around_water_and_only_over_known_land() -> void:
	var size := 2560.0
	var known := ExploredLand.new(size)
	var ways := RouteFinder.new(size, _effort_with_lake(), known)
	var from := Vector2(-900, -400)
	var to := Vector2(-900, 400)
	check(ways.find(from, to).is_empty(), "no way over unknown land")
	known.reveal(Vector2.ZERO, 9000.0)
	var way := ways.find(from, to)
	equal([way[0], way[way.size() - 1]], [from, to], "from here to there")
	var east := -INF
	for i in way.size() - 1:
		for part in 40:
			var spot := way[i].lerp(way[i + 1], part / 39.0)
			east = maxf(east, spot.x)
			var cell := known.cell_at(spot)
			check(cell.y < 120 or cell.y >= 136 or cell.x >= 200, "never through the lake at %s" % spot)
	check(east > 710.0, "around it in the east")
	check(way.size() < 14, "without needless corners: %d points" % way.size())
	check(ways.effort_of(way) > 3200.0, "and that is a long walk")


func test_a_straight_way_stays_straight_and_steep_ground_costs_more() -> void:
	var size := 2560.0
	var known := ExploredLand.new(size)
	known.reveal(Vector2.ZERO, 9000.0)
	var effort := PackedByteArray()
	effort.resize(ExploredLand.SIDE * ExploredLand.SIDE)
	effort.fill(10)
	var flat := RouteFinder.new(size, effort, known)
	var way := flat.find(Vector2(-500, -300), Vector2(600, 410))
	equal(way.size() <= 20, true, "few points: %d" % way.size())
	check(absf(flat.effort_of(PackedVector2Array([Vector2(-100, 0), Vector2(100, 0)])) - 200.0) < 0.5, "a metre is a metre")
	effort.fill(25)
	var steep := RouteFinder.new(size, effort, known)
	check(absf(steep.effort_of(PackedVector2Array([Vector2(-100, 0), Vector2(100, 0)])) - 500.0) < 0.5, "but not uphill")
	equal(flat.find(Vector2(5, 5), Vector2(6, 6)).size(), 2, "even the shortest way has two ends")


func test_the_survey_knows_land_and_water_and_is_kept() -> void:
	# The old valley is small and quick to measure.
	var sampler := LandGenerators.create(1, 4711)
	var survey := MapSurvey.new(sampler)
	var path := survey._path()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	survey.begin()
	check(not survey.is_done, "measuring takes a while")
	survey.wait()
	check(survey.is_done, "done")
	var step := sampler.half_size * 2.0 / MapSurvey.PIXELS
	for spot: Vector2 in [Vector2(sampler.spawn_point.x, sampler.spawn_point.z), sampler.lake_centre, Vector2(-100, 80)]:
		var pixel := Vector2i(((spot + Vector2.ONE * sampler.half_size) / step).floor())
		var there := (Vector2(pixel) + Vector2.ONE * 0.5) * step - Vector2.ONE * sampler.half_size
		var here := sampler.sample(there.x, there.y)
		check(absf(survey.land.get_pixelv(pixel).r - here.x) < 0.1, "height at %s" % spot)
		equal(survey.water.get_pixelv(pixel).r > 0.5, here.y - here.x > 0.01, "water at %s" % spot)
	var again := MapSurvey.new(sampler)
	again.begin()
	check(again.is_done, "the second time it comes from the disk")
	equal(again.effort, survey.effort, "unchanged")
	equal(again.land.get_data(), survey.land.get_data(), "unchanged land")
	# Something cut the file short.
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("rubbish")
	file.close()
	var third := MapSurvey.new(sampler)
	third.begin()
	check(not third.is_done, "a broken file is measured anew")
	third.wait()
	equal(third.effort, survey.effort, "with the same result")


func test_directions_have_the_right_names() -> void:
	for pair: Array in [[Vector2(0, -5), "north"], [Vector2(5, 0), "east"], [Vector2(0, 5), "south"], [Vector2(-5, 0), "west"], [Vector2(4, -4), "north-east"], [Vector2(-0.3, -5), "north"]]:
		equal(CompassBar.direction_name(CompassBar.heading_to(pair[0])), pair[1], "%s" % pair[0])


func test_distances_and_times_read_well() -> void:
	equal([MapPanel.distance_text(7.4), MapPanel.distance_text(123.0), MapPanel.distance_text(996.0), MapPanel.distance_text(2340.0)], ["7 m", "120 m", "1.0 km", "2.3 km"], "distances")
	equal([MapPanel.hours_text(2.0), MapPanel.hours_text(41.0), MapPanel.hours_text(60.0), MapPanel.hours_text(100.0), MapPanel.hours_text(240.0)], ["5 minutes", "40 minutes", "1 hour", "1.5 hours", "4 hours"], "times")
	equal([MapPanel.share_text(0.0), MapPanel.share_text(0.0134), MapPanel.share_text(0.52)], ["0.0% seen", "1.3% seen", "52% seen"], "shares")
