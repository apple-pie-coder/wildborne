extends TestCase
## The sea around the island, what lives in it, and the ice on fresh water.

const SEEDS: Array[int] = [1234, 77, 9]


func _species(id: StringName) -> SpeciesDefinition:
	return load("res://data/species/%s.tres" % id) as SpeciesDefinition


func test_islands_off_the_coast() -> void:
	for world_seed in SEEDS:
		var land := LandGenerators.create(IslandSampler.VERSION, world_seed) as IslandSampler
		var islets := land.plan.islets
		check(islets.size() >= 2, "%d islands off the coast of %d" % [islets.size(), world_seed])
		var middle: Vector2 = Vector2(islets[0].x, islets[0].y)
		equal(land.islet_at(middle.x, middle.y), 0, "it knows where it is")
		equal(land.islet_at(land.spawn_point.x, land.spawn_point.z), -1, "the start is not on one")
		var top := -100.0
		for i in 400:
			var at := middle + Vector2.from_angle(i * 2.4) * sqrt(i / 400.0) * islets[0].z
			top = maxf(top, land.height(at.x, at.y))
		check(top > 40.0, "a hill to be seen from afar: %.0f m" % top)


func test_fish_of_the_sea_stay_in_it() -> void:
	var land := LandGenerators.create(IslandSampler.VERSION, 1234) as IslandSampler
	var habitat := Habitat.new(Habitat.load_species(), land.half_size)
	habitat.measure(land)
	for id: StringName in [&"mackerel", &"cod", &"flounder"]:
		var kind := _species(id)
		check(kind.salt_water and kind.lives_in_water(), "%s swims in the sea" % id)
		var room := habitat.room[habitat.index_of(id)]
		var total := 0.0
		for square in room.size():
			total += room[square]
		check(total > 40.0, "%s: %.0f of them" % [id, total])
		equal(Habitat.suits(kind, land, land.lake_centre, land.sample(land.lake_centre.x, land.lake_centre.y)), 0.0, "none in the lake")
	for id: StringName in [&"trout", &"pike", &"perch"]:
		check(not _species(id).salt_water, "%s does not" % id)


func test_ice_is_strong_where_it_is_thick() -> void:
	check(Ice.needed(Ice.PERSON_KG) <= Ice.CARRIES_PERSON + 0.005, "a person needs %.3f m" % Ice.needed(Ice.PERSON_KG))
	check(Ice.needed(PlayerRider.HORSE_KG + Ice.PERSON_KG) > Ice.needed(Ice.PERSON_KG) * 1.8, "a horse with a rider much more")
	check(Ice.needed(4.0) < Ice.SKIN + 0.001, "a hare next to nothing: %.3f" % Ice.needed(4.0))
	equal(Ice.still_share(0.0), 1.0, "still water freezes")
	equal(Ice.still_share(Ice.QUICK), 0.0, "quick water does not")
	var last := 2.0
	for depth: float in [0.2, 1.0, 3.0, 8.0, 20.0]:
		check(Ice.depth_share(depth) <= last, "deep water freezes later")
		last = Ice.depth_share(depth)


func test_everything_of_the_sea_can_be_made_and_used() -> void:
	var catalogue := ItemCatalogue.new()
	for id: StringName in [&"oysters", &"roasted_oysters", &"ice", &"fishing_net", &"still", &"bucket_sea"]:
		check(Session.catalogue.has(id), "%s exists" % id)
		var item := Session.catalogue.find(id)
		check(item.icon != null and item.visual != null, "%s has a picture and a model" % id)
	check(catalogue != null, "")
	for id: StringName in [&"fishing_net", &"still", &"roasted_oysters", &"distil_pot", &"distil_bucket", &"melted_ice_bowl", &"melted_ice_pot"]:
		var recipe := Session.recipes.find(id)
		check(recipe != null, "%s can be made" % id)
		for part: StringName in recipe.ingredients:
			check(Session.catalogue.has(part), "from %s" % part)
	equal(Session.catalogue.find(&"bucket").fills_salt_into, &"bucket_sea", "a bucket holds the sea as well")
	var net := load("res://data/stations/fishing_net.tres") as StationDefinition
	check(net.needs_water and net.spans_water and net.most_catch >= 4, "a net holds %d fish" % net.most_catch)
	for id in net.catches:
		check(ResourceLoader.exists("res://data/species/%s.tres" % id), "%s swims somewhere" % id)


func test_older_saves_open_without_ice() -> void:
	var migrator := SaveMigrator.new()
	var after := migrator.migrate({"world": {"places": {"closed": [], "free": []}}}, 14)
	check(not after.has("error"), "opens: %s" % after.get("error", ""))
	equal(after["payload"]["world"]["ice"], [], "without holes")
	for nonsense: Variant in [{}, {"world": 3}, {"world": []}]:
		check(not migrator.migrate(nonsense, 14).has("error"), "damaged data does no harm")
