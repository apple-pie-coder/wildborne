extends HuntTest
## Animals in the running world: who lives where, how they move, and what they do to people.


func test_animals_live_around_the_player() -> void:
	life = game.wildlife
	var met: Dictionary[StringName, bool] = {}
	for spot: Vector2 in [HEATH, Vector2(400, 300), Vector2(-600, 200), Vector2(900, -900), Vector2(-1500, 800), Vector2(700, 900)]:
		if game.world.height_at(spot.x, spot.y) < game.world.water_level_at(spot.x, spot.y):
			continue
		player.place_at(Vector3(spot.x, game.world.height_at(spot.x, spot.y) + 0.1, spot.y), 0.0)
		game.world.focus_on(player.global_position)
		life.start_afresh()
		await seconds(0.5)
		check(life.animals.size() <= Wildlife.MOST_BODIES, "never more than %d bodies" % Wildlife.MOST_BODIES)
		for herd in life.herds:
			met[herd.kind.id] = true
			check(herd.centre().distance_to(player.global_position) < Wildlife.shown_within(herd.kind) + Wildlife.LEAVES_BEYOND, "%s is near" % herd.kind.id)
			check(Habitat.suits(herd.kind, game.world.sampler, Vector2(herd.home.x, herd.home.z), game.world.sampler.sample(herd.home.x, herd.home.z)) > 0.0, "%s stands where it likes to live" % herd.kind.id)
			check(herd.members.size() <= herd.kind.herd_size.y, "%s keeps to its herd" % herd.kind.id)
	check(met.size() >= 4, "several kinds were met on the way: %s" % ", ".join(met.keys()))


func test_the_same_herds_stand_there_again() -> void:
	await go_to_the_heath()
	var seen: Array[Array] = []
	for time in 2:
		life.start_afresh()
		await seconds(0.3)
		var herds: Array = life.herds.map(func(herd: Herd) -> String: return "%s %d %d x%d at %s" % [herd.kind.id, herd.square, herd.number, herd.members.size(), herd.home.snapped(Vector3.ONE * 0.1)])
		herds.sort()
		seen.append(herds)
		send_all_away()
	check(not seen[0].is_empty(), "somebody lives here")
	equal(seen[1], seen[0], "going away and coming back finds the same animals")


func test_running_animals_go_around_trees_and_out_of_reach() -> void:
	await go_to_the_heath()
	var forest: Vector3 = nearest(&"fir").transform.origin
	player.place_at(forest + Vector3(3, 1, 0), 0.0)
	game.world.focus_on(player.global_position)
	await seconds(0.5)
	for id: StringName in [&"deer", &"boar", &"fox", &"hare"]:
		var herd := life.summon(id, player.global_position + Vector3(0, 0, -9.0), 3)
		var starts: Array[Vector3] = []
		for animal in herd.members:
			starts.append(animal.global_position)
			herd.danger_at = player.global_position
			animal.facts.alarm = 1.0
			animal.health = animal.kind.health
			animal._enter(AnimalMind.State.FLEE)
		var worst := 0.0
		for i in 60 * 6:
			await tree.physics_frame
			for animal in herd.members:
				for resource in game.world.solid_resources_near(animal.global_position, 3.0):
					if resource.definition.collides_as_mesh:
						continue
					var gap := Vector2(resource.transform.origin.x - animal.global_position.x, resource.transform.origin.z - animal.global_position.z).length()
					worst = maxf(worst, resource.definition.collider_radius * resource.scale - gap)
		check(worst < 0.1, "%s never runs through a tree (%.2f m inside)" % [id, worst])
		var farthest := 0.0
		for i in herd.members.size():
			farthest = maxf(farthest, herd.members[i].global_position.distance_to(starts[i]))
			check(herd.members[i].global_position.distance_to(starts[i]) > 12.0, "%s is not stuck (%.0f m)" % [id, herd.members[i].global_position.distance_to(starts[i])])
			var at: Vector3 = herd.members[i].global_position
			near(at.y, game.world.height_at(at.x, at.z), "%s stands on the ground" % id, 0.5)
		send_all_away()


func test_wolves_come_at_night_and_fire_keeps_them_off() -> void:
	await go_to_the_heath(23.0)
	life.presence.is_spared = false
	game.set(&"_spared", false)
	player.survival.rules.quiet_days = 0.0
	await take_only(&"stick")
	var bites: Array[StringName] = []
	life.person_bitten.connect(func(kind: SpeciesDefinition, _from: Vector3) -> void: bites.append(kind.id))
	var fire := game.stations.place(load("res://data/stations/campfire.tres") as StationDefinition, ahead(1.6), 0.0)
	fire.state.fuel_minutes = 600.0
	fire.state.light()
	check(fire.state.is_lit, "a fire burns")
	var pack := life.summon(&"wolf", ahead(24.0), 4)
	for wolf in pack.members:
		wolf.facts.hunger = 1.0
	var closest := INF
	for i in 60 * 25:
		await tree.physics_frame
		for wolf in pack.members:
			closest = minf(closest, wolf.global_position.distance_to(player.global_position))
	equal(bites.size(), 0, "nobody is bitten beside a fire (closest wolf %.1f m)" % closest)
	fire.state.put_out()
	send_all_away()
	pack = life.summon(&"wolf", ahead(22.0), 4)
	for wolf in pack.members:
		wolf.facts.hunger = 1.0
	check(await wait_until(func() -> bool: return bites.size() > 0, 40.0), "without it they come")
	check(player.survival.health < 100.0, "and it hurts")


func test_a_barred_door_keeps_wolves_out() -> void:
	await _besiege(true)


func test_wolves_push_a_door_open_that_is_not_barred() -> void:
	await _besiege(false)


## Four hungry wolves around a dark hut with somebody in it.
func _besiege(is_barred: bool) -> void:
	await go_to_the_heath(23.0)
	player.survival.rules.quiet_days = 0.0
	var at := player.global_position
	var top := -INF
	for i in 25:
		top = maxf(top, game.world.height_at(at.x + (i % 5 - 2) * 1.2, at.z + (floorf(i / 5.0) - 2.0) * 1.2))
	var hut := Building.new(Vector3(at.x - 2.4, top + 0.1, at.z - 2.4), 0.0)
	equal(Huts.hut(hut, "", false), PackedStringArray(), "the hut stands")
	equal(Huts.add(hut, &"barred_door" if is_barred else &"door", 0, 0, 2, 0, 0), "", "with its door")
	var door := hut.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0))
	door.is_barred = is_barred
	game.buildings.add(hut)
	game.buildings.focus_on(at)
	player.place_at(hut.frame * Vector3(1.2, 0.05, 1.2), 0.0)
	await seconds(0.5)
	var scratches: Array[bool] = []
	life.door_pushed.connect(func(_at: Vector3, held: bool, _first: bool) -> void: scratches.append(held))
	var bites: Array[StringName] = []
	life.person_bitten.connect(func(kind: SpeciesDefinition, _from: Vector3) -> void: bites.append(kind.id))
	var pack := life.summon(&"wolf", ahead(9.0), 4)
	for wolf in pack.members:
		wolf.facts.hunger = 1.0
		wolf.facts.alarm = 1.0
		wolf.hunts_person = true
		wolf._enter(AnimalMind.State.ATTACK)
	var got_in := false
	var closest := INF
	var opened_after := -1.0
	for i in 60 * 24:
		await tree.physics_frame
		if door.is_open and opened_after < 0.0:
			opened_after = i / 60.0
			if not is_barred:
				break
		for wolf in pack.members:
			var spot := hut.frame.affine_inverse() * wolf.global_position
			closest = minf(closest, wolf.global_position.distance_to(player.global_position))
			got_in = got_in or (spot.x > 0.1 and spot.z > 0.1 and spot.x < 4.7 and spot.z < 4.7)
	check(not got_in, "no wolf stands inside")
	equal(bites.size(), 0, "and none bites through the wall")
	check(closest < 7.0, "although they tried (closest %.1f m)" % closest)
	check(not scratches.is_empty(), "they scratched at the door (%d times)" % scratches.size())
	if is_barred:
		check(not door.is_open and door.is_barred, "the bar held")
	else:
		check(opened_after > 3.0, "it gave way, but not at once (%.1f s)" % opened_after)
		equal(BuildingField.leaf_side(door), -1.0, "and swung inwards")


func test_sleeping_in_the_open_is_dangerous() -> void:
	await go_to_the_heath(22.0)
	var index := life.habitat.index_of(&"wolf")
	var square := life.habitat.square_at(HEATH.x, HEATH.y)
	life.population.numbers[index][square] = 8.0
	var found: Array[StringName] = []
	life.sleeper_found.connect(func(kind: SpeciesDefinition) -> void: found.append(kind.id))
	var presence := life.presence
	for case: Array in [["behind walls", true, false, false], ["in the first quiet days", false, true, false], ["awake", false, false, true]]:
		for night in 60:
			presence.is_sheltered = case[1]
			presence.is_spared = case[2]
			presence.is_asleep = not case[3]
			life._on_hour(2, 1, 1)
		equal(found.size(), 0, "safe %s" % case[0])
	presence.is_sheltered = false
	presence.is_spared = false
	var nights := 0
	while found.is_empty() and nights < 200:
		presence.is_asleep = true
		life._on_hour(2, 1, 1)
		nights += 1
	check(not found.is_empty(), "wolves find who sleeps in the open (after %d hours)" % nights)
	check(life.herds.any(func(herd: Herd) -> bool: return herd.kind.id == &"wolf" and herd.centre().distance_to(player.global_position) < 40.0), "and stand close by")


func test_foxes_hunt_hares_without_anyone_near() -> void:
	await go_to_the_heath(20.0)
	game.wildlife.presence.is_dead = true
	var away := ahead(60.0)
	var fox: Animal = life.summon(&"fox", away, 1).members[0]
	fox.facts.hunger = 1.0
	life.summon(&"hare", away + Vector3(9, 0, 0), 2)
	check(await wait_until(func() -> bool: return is_instance_valid(fox) and (fox.state == AnimalMind.State.STALK or fox.state == AnimalMind.State.ATTACK), 25.0), "the fox goes after a hare")
	check(await wait_until(func() -> bool: return life.herds.any(func(herd: Herd) -> bool: return herd.kind.id == &"hare" and herd.members.any(func(hare: Animal) -> bool: return hare.state == AnimalMind.State.FLEE)) or not life.carcasses.is_empty(), 25.0), "and the hares run")


func test_animals_and_the_dead_are_saved() -> void:
	await go_to_the_heath()
	var deer := life.summon(&"deer", ahead(16.0), 3)
	deer.members[0].hurt(20.0, player.global_position, true)
	var boar: Animal = life.summon(&"boar", ahead(12.0, 6.0), 1).members[0]
	boar.arrows.append(&"arrow")
	boar.die(true)
	life.butcher(boar, 1.0)
	var index := life.habitat.index_of(&"hare")
	var square: int = range(life.habitat.side * life.habitat.side).filter(func(i: int) -> bool: return life.habitat.room[index][i] > 5.0)[0]
	life.population.numbers[index][square] = 2.5
	var before: Dictionary = life.to_data()
	equal(game.save_game(), "", "saved")
	await end_game()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "read")
	await start_game()
	life = game.wildlife
	near(life.population.numbers[index][square], 2.5, "the numbers of every region")
	equal(life.carcasses.size(), 1, "the dead boar")
	if life.carcasses.size() == 1:
		var carcass := life.carcasses[0]
		equal([carcass.kind.id, carcass.arrows], [&"boar", [&"arrow"] as Array[StringName]], "with the arrow in it")
		near(carcass.work_done, 1.0, "partly cut up")
		check(carcass.global_position.distance_to(Wildlife.place_in(before["carcasses"][0]["at"])) < 0.2, "in the same place")
	var herds := life.herds.filter(func(herd: Herd) -> bool: return herd.kind.id == &"deer" and herd.members.size() == 3)
	check(herds.size() >= 1, "the three deer")
	if not herds.is_empty():
		check((herds[0] as Herd).members.any(func(animal: Animal) -> bool: return animal.health < 60.0), "one of them wounded")


func test_nonsense_in_a_save_is_left_out() -> void:
	await go_to_the_heath()
	for data: Variant in [null, 7, {}, {"herds": "x"}, {"herds": [3, {"kind": "dragon", "home": [0, 0, 0], "members": [{"at": [0, 0, 0]}]}, {"kind": "deer", "home": [0, 0], "members": []}]},
			{"carcasses": [{"kind": "deer", "at": ["a", 0, 0]}, {"kind": "deer"}, null]}, {"population": {"day": "x", "numbers": 5}}]:
		life.load_data(data)
		equal([life.herds.size(), life.carcasses.size()], [0, 0], "%s does no harm" % str(data).left(40))
		check(life.population.total(life.habitat.index_of(&"deer")) > 50.0, "and the island is full of life")


func test_a_save_from_version_4_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_4.save", Session.store.slot_path(1))
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	check(player.global_position.distance_to(Vector3(-91.875, 9.061, -72.803)) < 0.4, "in the same place")
	near(player.survival.hunger, 61.0, "as hungry", 0.5)
	equal([game.buildings.buildings.size(), game.stations.all().size()], [1, 1], "the hut and the chest")
	equal(game.stations.all()[0].state.storage.count_of(&"boards"), 12, "with its boards")
	check(game.wildlife.population.total(game.wildlife.habitat.index_of(&"deer")) > 100.0, "animals have moved in")
	equal(game.save_game(), "", "and it can be saved again")


func test_a_save_from_version_5_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_5.save", Session.store.slot_path(1))
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal([player.inventory.count_of(&"cord"), game.stations.all().size(), game.atlas.markers.all.size()], [3, 1, 1], "pack, fire and marker")
	equal(game.world.clock.season(), Calendar.Season.SPRING, "it is spring there")
	check(game.guide.finished.has(&"cord") and game.guide.finished.has(&"knife"), "the guide knows what was made already")
	equal(game.save_game(), "", "and it can be saved again")


func test_a_save_from_version_6_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_6.save", Session.store.slot_path(1))
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal([player.inventory.count_of(&"raw_meat"), game.stations.all()[0].state.storage.count_of(&"wild_berries")], [3, 9], "meat in the pack and berries in the chest")
	check(game.stations.all()[0].state.storage.stack_at(0).staleness < 0.01, "which are fresh")
	near(game.world.clock.ahead_minutes, 480.0, "both times are kept", 5.0)
	near(player.survival.hunger, 61.0, "as hungry", 0.5)
	equal(game.save_game(), "", "and it can be saved again")
