extends TestCase
## Where the places of an island lie, what is found there, and that nothing can be missed.

## Finer than the search in WayFinder, so that a cliff between two of its cells shows.
const STEP := 4.0
## Steeper than 48 degrees, nobody walks up.
const TOO_STEEP := 1.08

var _known_ground: Dictionary[Vector2i, Vector3] = {}


func test_two_islands_and_the_same_one_twice() -> void:
	_check_island(1234)
	var first := _check_island(1)
	var again := PlacePlan.new(IslandSampler.new(1), PlacePlan.load_definitions())
	equal(again.places.map(func(place: Place) -> String: return "%s %s" % [place.id, place.frame]),
			first.places.map(func(place: Place) -> String: return "%s %s" % [place.id, place.frame]), "a seed always gives the same places")


func test_two_more_islands() -> void:
	_check_island(2)
	_check_island(77)


func test_another_two_islands() -> void:
	_check_island(4711)
	_check_island(20261229)


func test_and_two_others() -> void:
	_check_island(-5)
	_check_island(999983)


func test_the_last_two_islands() -> void:
	_check_island(31)
	_check_island(8080)


func test_closed_places_stay_away() -> void:
	var plan := PlacePlan.new(IslandSampler.new(7), PlacePlan.load_definitions())
	var many := plan.places.size()
	var camp := plan.places.filter(func(place: Place) -> bool: return place.definition.id == &"camp")[0] as Place
	var den := plan.places.filter(func(place: Place) -> bool: return place.definition.id == &"cave_den")[0] as Place
	equal([plan.taken_by(camp.at()), plan.taken_by(camp.at() + Vector2(60.0, 0.0))], [camp, null], "a camp takes its ground and no more")
	check(plan.cave_at(den.frame * Vector3(0.0, 1.0 + den.definition.cave.floor_at(0.0, -6.0), -6.0)) == den, "one is in the cave there")
	var room := Discoveries.make_room(PackedVector2Array([camp.at() + Vector2(9.0, 3.0), den.at() + Vector2(2.0, 2.0)]), plan)
	equal([room["closed"], (room["free"] as Array).size()], [[String(camp.id), String(den.id)], 2], "a house in a camp and one at a cave close both")
	plan.close(room["closed"])
	equal([plan.places.size(), plan.find(camp.id), plan.taken_by(camp.at())], [many - 2, null, null], "they are gone")
	check(plan.cave_at(den.frame * Vector3(0.0, 1.0, -6.0)) == null, "and so is the cave")


## What was found and built before there were ships in the sea stays as it was.
func test_new_kinds_move_no_old_ones() -> void:
	var land := IslandSampler.new(1234)
	var all := PlacePlan.load_definitions()
	var old := all.filter(func(definition: PlaceDefinition) -> bool: return definition.since == 0)
	check(old.size() == all.size() - 2, "two kinds are new")
	var before: Array[PlaceDefinition] = []
	before.assign(old)
	var was := PlacePlan.new(land, before)
	var now := PlacePlan.new(land, all)
	for i in was.places.size():
		if was.places[i].id != now.places[i].id or was.places[i].frame != now.places[i].frame:
			check(false, "%s is where it was" % was.places[i].id)
	var ship: Place = now.places.filter(func(place: Place) -> bool: return place.definition.id == &"sunken_ship")[0]
	var camp: Place = now.places.filter(func(place: Place) -> bool: return place.definition.id == &"camp")[0]
	var spots := PackedVector2Array([ship.at() + Vector2(4.0, 0.0), camp.at()])
	equal(Discoveries.make_room(spots, now, 14)["closed"], [String(ship.id)], "in a save from before only what is new makes room")
	equal((Discoveries.make_room(spots, now)["closed"] as Array).size(), 2, "in one from long before both do")


## Every place in one seed: enough of them, apart from each other, on dry land, and a way there.
func _check_island(world_seed: int) -> PlacePlan:
	var land := IslandSampler.new(world_seed)
	var plan := PlacePlan.new(land, PlacePlan.load_definitions())
	_known_ground.clear()
	var start := _cell(Vector2(land.spawn_point.x, land.spawn_point.z))
	var connected: Dictionary[Vector2i, bool] = {start: true}
	var many: Dictionary[StringName, int] = {}
	for place in plan.places:
		many[place.definition.id] = many.get(place.definition.id, 0) + 1
		var name := "seed %d: %s" % [world_seed, place.id]
		check(plan.near(place.at(), PlacePlan.APART - 1.0).size() == 1, name + " has room around it")
		var before := place.frame * Vector3(0.0, 0.0, 5.0) if place.definition.cave != null else place.frame.origin
		var here := land.sample(before.x, before.z)
		match place.definition.siting:
			PlaceDefinition.Siting.SEA_BED:
				check(land.is_salt_water(before.x, before.z), name + " is in the sea")
				check(here.y - here.x >= PlacePlan.SUNK.x and here.y - here.x <= PlacePlan.SUNK.y, "%s lies %.1f m deep" % [name, here.y - here.x])
				continue
			PlaceDefinition.Siting.ISLET:
				equal(land.islet_at(before.x, before.z), 0, name + " is on the largest island off the coast")
				check(here.x > here.y + 1.0, name + " is on dry land")
				continue
		check(land.islet_at(before.x, before.z) < 0, name + " is on the main island")
		check(here.x > here.y - 0.2, name + " is on dry land")
		check(_find_way(land, _cell(Vector2(before.x, before.z)), start, connected), name + " can be walked to")
	for definition in plan.definitions:
		check(many.get(definition.id, 0) >= mini(definition.count, 2), "seed %d has at least two of %s, it has %d" % [world_seed, definition.id, many.get(definition.id, 0)])
	_check_pages(world_seed, plan)
	return plan


## Even if every page is taken at the worst possible place, all of them can be read.
func _check_pages(world_seed: int, plan: PlacePlan) -> void:
	var spots: Dictionary[StringName, int] = {}
	for place in plan.places:
		for find in place.definition.finds:
			if find.kind == PlaceFind.Kind.PAGE:
				spots[place.definition.id] = spots.get(place.definition.id, 0) + (1 if find.spot == &"" else place.definition.cave.spots[find.spot].size())
	var pages := JournalPage.load_all()
	for page in pages:
		# The pages before it use up spots, and so do those that share one of its places.
		var room := 0
		var rivals: Dictionary[StringName, bool] = {}
		for kind in page.found_in:
			room += spots.get(kind, 0)
			for other in pages:
				if other.found_in.has(kind):
					rivals[other.id] = true
		check(room >= rivals.size(), "seed %d: %d spots for the %d pages around %s" % [world_seed, room, rivals.size(), page.id])


func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / STEP).round())


func _ground(land: TerrainSampler, cell: Vector2i) -> Vector3:
	if not _known_ground.has(cell):
		_known_ground[cell] = land.sample(cell.x * STEP, cell.y * STEP)
	return _known_ground[cell]


## Searches from a place towards the start, or to any spot that is known to lead there.
func _find_way(land: TerrainSampler, from: Vector2i, to: Vector2i, connected: Dictionary[Vector2i, bool]) -> bool:
	var came: Dictionary[Vector2i, Vector2i] = {from: from}
	var rings: Array[Array] = [[from]]
	var nearest := 0
	while nearest < rings.size():
		if rings[nearest].is_empty():
			nearest += 1
			continue
		var cell: Vector2i = rings[nearest].pop_back()
		if connected.has(cell):
			while came[cell] != cell:
				connected[cell] = true
				cell = came[cell]
			connected[cell] = true
			return true
		var here := _ground(land, cell)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var next := cell + Vector2i(dx, dz)
				if came.has(next) or not land.is_inside(next.x * STEP, next.y * STEP):
					continue
				var there := _ground(land, next)
				# Rivers can be swum, the sea is left out.
				if absf(there.x - here.x) > TOO_STEEP * STEP * Vector2(dx, dz).length() or there.x < -1.0:
					continue
				came[next] = cell
				var far := int(Vector2(next - to).length())
				while rings.size() <= far:
					rings.append([])
				rings[far].append(next)
				nearest = mini(nearest, far)
	return false
