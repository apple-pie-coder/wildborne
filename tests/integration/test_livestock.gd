extends KeepTest
## Winning animals over and living with them.


func test_a_wild_goat_is_won_over_by_hand() -> void:
	await go_to_the_pasture()
	var herd := life.summon(&"goat", ahead(12.0), 1)
	var goat := herd.members[0]
	var kind := herd.index
	var before := life.population.total(kind)
	await take_only(&"hay", {&"hay": 9})
	player.input.crouch_pressed = true
	await seconds(0.4)
	aim_at(goat.global_position)
	goat.facts.alarm = 0.0
	check(await wait_until(func() -> bool: return goat.state == AnimalMind.State.COME, 5.0), "it smells the hay and comes")
	check(await wait_until(func() -> bool: return goat.gap_to(player.global_position) < 1.9, 45.0), "up to the hand, %.1f m" % goat.gap_to(player.global_position))
	for meal in 4:
		aim_at(goat.global_position + Vector3.UP * 0.5)
		await seconds(0.2)
		var on := player.actions.target
		check(on != null and on.kind == ActionTarget.Kind.ANIMAL and on.task == &"feed" and on.allowed, "meal %d can be given: %s" % [meal + 1, on.reason if on != null else "nothing there"])
		player.input.interact_held = true
		check(await wait_until(func() -> bool: return goat.kept != null and is_equal_approx(goat.kept.trust, (meal + 1) / 4.0), 3.0), "it eats")
		player.input.interact_held = false
		await wait_until(func() -> bool: return not player.actions.is_busy(), 4.0)
		if meal < 3:
			aim_at(goat.global_position + Vector3.UP * 0.5)
			await seconds(0.3)
			check(player.actions.target != null and not player.actions.target.allowed, "it has had enough for now")
			goat.kept.fed_at -= KeptAnimal.FEEDS_EVERY
			goat.kept.food = 0.3
	check(goat.kept.is_own and not goat.kept.given_name.is_empty(), "now it has a name: %s" % goat.kept.given_name)
	near(life.population.total(kind), before - 1.0, "one wild goat less", 0.01)
	equal(player.inventory.count_of(&"hay"), 6, "four bundles eaten")
	player.input.crouch_pressed = true
	await seconds(1.0)
	check(goat.state != AnimalMind.State.FLEE, "it does not run any more")


func test_whoever_runs_wins_nobody_over() -> void:
	await go_to_the_pasture()
	var goat := life.summon(&"goat", ahead(14.0), 1).members[0]
	await take_only(&"hay")
	player.input.sprint = true
	player.input.move = Vector2(0.0, -1.0)
	aim_at(goat.global_position)
	check(await wait_until(func() -> bool: return goat.state == AnimalMind.State.FLEE, 6.0), "it runs away")
	player.input.clear()


func test_a_fence_makes_a_pen_and_an_open_gate_does_not() -> void:
	await go_to_the_pasture()
	var fence := pen(9.0)
	var goat := await own(&"goat", 0, 9.0)
	var hen := await own(&"fowl", 0, 9.0, 1.0)
	stock.measure_all()
	var pasture := stock.pasture_of(goat)
	check(pasture.is_closed, "closed all around")
	near(pasture.area(), 16.0 * BuildingGrid.CELL * BuildingGrid.CELL, "as big as it looks", 26.0)
	check(stock.is_safe(goat) and stock.is_safe(hen), "both are safe")
	equal(stock.pasture_of(hen), pasture, "found out only once")
	game.buildings.toggle_door(fence, gate_of(fence), player.global_position)
	stock.measure_all()
	check(not stock.pasture_of(goat).is_closed and stock.pasture_of(goat).has_open_gate, "a gate stands open")
	check(not stock.is_safe(goat), "and hunters may come in")
	game.buildings.toggle_door(fence, gate_of(fence), player.global_position)
	stock.measure_all()
	check(stock.is_safe(goat), "shut again")
	# Nobody walks through the fence.
	for i in 40:
		goat.body._enter(AnimalMind.State.WANDER)
		goat.body._goal = player.global_position
		await seconds(0.1)
	check(pasture.holds(goat.body.global_position), "the goat is still in there")


func test_walking_through_the_gate() -> void:
	await go_to_the_pasture()
	var fence := pen(7.0)
	var gate := gate_of(fence)
	var way := fence.frame * gate.centre()
	player.place_at(Vector3(way.x, game.world.height_at(way.x, way.z + 1.6) + 0.05, way.z + 1.6), 0.0)
	player.camera_rig.yaw = 0.0
	await seconds(0.3)
	player.input.move = Vector2(0.0, -1.0)
	await seconds(1.5)
	check(player.global_position.z > way.z, "shut, it stops people too")
	check(fence.stops(fence.frame.affine_inverse() * player.global_position, fence.frame.affine_inverse() * (player.global_position + Vector3(0.0, 0.0, -2.0)), 0.3, 1.0), "and animals")
	player.input.clear()
	player.camera_rig.pitch = -0.4
	await seconds(0.3)
	var on := player.actions.target
	check(on != null and on.kind == ActionTarget.Kind.DOOR and on.title == "Gate" and on.verb == "Open", "it can be opened: %s" % (on.title if on != null else "nothing"))
	player.input.interact_held = true
	check(await wait_until(func() -> bool: return gate.is_open, 3.0), "it opens")
	player.input.interact_held = false
	await seconds(1.0)
	player.input.move = Vector2(0.0, -1.0)
	check(await wait_until(func() -> bool: return player.global_position.z < way.z - 1.0, 4.0), "and lets them in")
	player.input.clear()


func test_trough_nest_and_hands() -> void:
	await go_to_the_pasture()
	pen(9.0)
	var goat := await own(&"goat", 0, 9.0)
	var hen := await own(&"fowl", 0, 9.0, 1.2)
	var trough := station("trough", ahead(9.0, -2.0))
	var nest := station("nest", ahead(9.0, 3.0))
	stock.measure_all()
	for knows: KeptAnimal in [goat, hen]:
		knows.food = 0.0
		knows.water = 0.0
	await take_only(&"hay", {&"bucket_raw": 1, &"wooden_bowl": 1, &"hay": 4, &"barley_grain": 5})
	equal(player.actions.pour_into(trough), "", "lake water is good enough")
	check(trough.state.water > 5.0, "%d drinks in it" % trough.state.drinks())
	player.inventory.send_to(player.inventory.size() - 1, trough.state.storage, 1)
	trough.state.storage.add(Session.catalogue.find(&"hay"), 5)
	trough.state.storage.add(Session.catalogue.find(&"barley_grain"), 5)
	live(1)
	check(goat.food > 0.9 and hen.food > 0.9, "both ate, %.1f and %.1f" % [goat.food, hen.food])
	check(goat.water > 0.9 and hen.water > 0.9, "and drank")
	equal(trough.state.storage.count_of(&"hay"), 4, "one bundle of hay for the goat")
	equal(trough.state.storage.count_of(&"barley_grain"), 4, "and some grain for the hen")
	live(24)
	check(nest.has_catch() and nest.state.output.count_of(&"egg") == 1, "an egg lies in the nest")
	await take_only(&"wooden_bowl")
	var spot := goat.body.global_position
	player.place_at(spot + Vector3(0.0, 0.05, 1.5), 0.0)
	await seconds(0.3)
	await use(goat)
	equal(player.inventory.count_of(&"bowl_of_milk"), 1, "milk in the bowl")
	equal(player.inventory.count_of(&"wooden_bowl"), 0, "which is not empty any more")
	equal(player.actions.harvest(goat, goat.kind.product(&"milk")), "Not yet", "no more for now")


func test_eggs_without_a_nest_lie_on_the_ground() -> void:
	await go_to_the_pasture()
	var hen := await own(&"fowl")
	for day in 9:
		hen.food = 1.0
		hen.water = 1.0
		live(24)
	var lying := game.pickups.near(hen.at, 9.0).filter(func(pickup: ItemPickup) -> bool: return pickup.stack.item.id == &"egg")
	check(lying.size() >= 1 and lying.size() <= Livestock.LOOSE_EGGS, "%d eggs, and no carpet of them" % lying.size())


func test_kids_are_born_and_chicks_hatch() -> void:
	await go_to_the_pasture()
	pen(9.0, 6, 6)
	var nanny := await own(&"goat", 0, 9.0)
	check(stock.mating_problem(nanny).contains("billy goat"), "she needs company: %s" % stock.mating_problem(nanny))
	await own(&"goat", 1, 9.0, 1.5)
	var hen := await own(&"fowl", 0, 8.0)
	await own(&"fowl", 1, 8.0, 1.0)
	stock.measure_all()
	check(stock.mating_problem(hen).contains("nest"), "the hen needs a nest: %s" % stock.mating_problem(hen))
	var nest := station("nest", ahead(9.0, 3.0))
	nest.state.output.add(Session.catalogue.find(&"egg"), 5)
	equal(stock.mating_problem(nanny), "", "nothing in the way")
	equal(stock.mating_problem(hen), "", "for the hen either")
	var count := stock.kept.size()
	for day in 24:
		for knows in stock.kept:
			knows.food = 1.4
			knows.water = 1.4
		live(12)
	check(stock.kept.any(func(knows: KeptAnimal) -> bool: return knows.kind.id == &"goat" and not knows.is_grown() or knows.kind.id == &"goat" and knows != nanny and knows.look % 3 != 1), "there is a kid")
	check(stock.kept.size() >= count + 3, "and chicks, %d animals in all" % stock.kept.size())
	check(stock.own().size() <= Livestock.MOST, "but never more than one can look after")


func test_coming_along() -> void:
	await go_to_the_pasture()
	var goat := await own(&"goat")
	goat.order = KeptAnimal.Order.FOLLOW
	var from := player.global_position
	player.camera_rig.yaw = 0.6
	player.input.move = Vector2(0.0, -1.0)
	await seconds(9.0)
	player.input.clear()
	var way := player.global_position.distance_to(from)
	check(way > 15.0, "a good walk, %.0f m" % way)
	check(await wait_until(func() -> bool: return goat.body != null and goat.body.gap_to(player.global_position) < 5.0, 8.0), "it came along, %.1f m away" % goat.at.distance_to(player.global_position))
	goat.order = KeptAnimal.Order.STAY
	goat.home = goat.at
	await seconds(4.0)
	check(goat.at.distance_to(goat.home) < 10.0, "and stays where it is told to")
	# Far away it catches up while nobody looks.
	goat.order = KeptAnimal.Order.FOLLOW
	var far := player.global_position + Vector3(90.0, 0.0, 0.0)
	player.place_at(Vector3(far.x, game.world.height_at(far.x, far.z) + 0.05, far.z), 0.0)
	game.world.focus_on(player.global_position)
	check(await wait_until(func() -> bool: return goat.at.distance_to(player.global_position) < 40.0, 6.0), "caught up, %.0f m" % goat.at.distance_to(player.global_position))


func test_nights_in_the_open_are_dangerous() -> void:
	await go_to_the_pasture(23.0)
	pen(9.0)
	var inside := stock.add(species(&"goat"), 0, ahead(9.0))
	stock.measure_all()
	life.presence.is_spared = false
	life.presence.is_asleep = true
	var wolf := life.habitat.index_of(&"wolf")
	life.population.numbers[wolf][life.habitat.square_at(inside.at.x, inside.at.z)] = 4.0
	var lost := {&"in": 0, &"out": 0}
	for night in 60:
		var outside := stock.add(species(&"goat"), 0, ahead(9.0, 12.0))
		for hour in 8:
			if stock.kept.has(outside) and stock._is_taken(outside, 1.0):
				lost[&"out"] += 1
				break
			lost[&"in"] += 1 if stock._is_taken(inside, 1.0) else 0
		stock.kept.erase(outside)
	equal(lost[&"in"], 0, "nobody gets into a pen")
	check(lost[&"out"] > 4 and lost[&"out"] < 40, "in the open %d of 60 nights end badly" % lost[&"out"])
	life.presence.is_spared = true
	check(not stock._is_taken(inside, 1000.0), "never where hunters are peaceful")


func test_grass_is_cut_and_grows_again() -> void:
	await go_to_the_pasture()
	await take_only(&"stone_knife")
	player.camera_rig.pitch = -0.7
	var meadow := game.world.meadow
	check(await wait_until(func() -> bool:
		player.camera_rig.yaw += 0.12
		return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.GRASS, 6.0), "there is grass to cut")
	var on := player.actions.target
	var spot := on.point
	player.input.interact_held = true
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"cut_grass") > 0, 4.0), "a bundle of it")
	player.input.interact_held = false
	check(not meadow.is_high(spot) and game.world.mown.covers(Vector2(spot.x, spot.z)), "it is short there now")
	var kept: Variant = JSON.parse_string(JSON.stringify(meadow.to_data()))
	meadow.load_data(kept)
	check(not meadow.is_high(spot), "after loading as well")
	game.world.clock.advance_lived(Meadow.GROWS_DAYS * 1440.0 + 400.0)
	check(meadow.is_high(spot), "a week later it stands high again")
	meadow.load_data([[1, "x", 3], "no", [1e30, 0, 0], 7])
	equal(meadow.cut_at.size(), 0, "nonsense is left out")


func test_animals_survive_saving() -> void:
	await go_to_the_pasture()
	var horse := await own(&"horse", 1, 6.0)
	horse.rename("Soot")
	horse.has_halter = true
	horse.bags = Inventory.new(horse.kind.bag_slots)
	horse.bags.add(Session.catalogue.find(&"log"), 2)
	stock.add(species(&"goat"), 0, ahead(400.0))
	equal(game.save_game(3), "", "saved")
	var data: Dictionary = Session.store.read(3)["payload"]
	stock.load_data([], Session.catalogue)
	equal(stock.kept.size(), 0, "all gone")
	stock.load_data(data["world"]["livestock"], Session.catalogue)
	equal(stock.kept.size(), 2, "and there again")
	var again := stock.kept[0]
	equal(again.given_name, "Soot", "under its name")
	equal(again.bags.count_of(&"log"), 2, "with its bags")
	check(await wait_until(func() -> bool: return again.body != null, 3.0), "it stands there")
	check(stock.kept[1].body == null, "and the one far away is only numbers")


func test_a_blow_costs_trust_and_death_leaves_the_gear() -> void:
	await go_to_the_pasture()
	var horse := await own(&"horse", 0, 4.0)
	player.inventory.add(Session.catalogue.find(&"halter"), 1)
	equal(player.actions.dress(horse, &"halter"), "", "the halter fits")
	horse.body.hurt(5.0, player.global_position, true)
	check(horse.trust < 0.7, "it is let down")
	horse.body.die(true)
	check(not stock.kept.has(horse), "no longer one of the player's")
	check(game.pickups.near(horse.at, 4.0).any(func(pickup: ItemPickup) -> bool: return pickup.stack.item.id == &"halter"), "the halter lies there")
	equal(life.carcasses.size(), 1, "and so does the horse")


func test_a_save_from_version_13_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_13.save", Session.store.slot_path(1))
	var read := Session.store.read(1)
	equal(Session.adopt(1, read["payload"]), "", "accepted")
	await start_game()
	stock = game.livestock
	life = game.wildlife
	equal(stock.kept.size(), 0, "nobody had animals then")
	check(game.world.meadow.cut_at.is_empty(), "and all the grass stood")
	equal(game.buildings.buildings[0].parts().size(), 7, "the hut")
	equal(game.stations.sites().size(), 1, "the well that was begun")
	equal(player.inventory.count_of(&"stone_axe"), 1, "the axe")
	for id: StringName in [&"goat", &"horse", &"fowl", &"perch", &"trout"]:
		check(life.population.total(life.habitat.index_of(id)) > 5.0, "%s live there now: %.0f" % [id, life.population.total(life.habitat.index_of(id))])
	await own(&"goat")
	equal(game.save_game(), "", "and saved again")


func test_the_guide_leads_to_the_first_animal() -> void:
	await go_to_the_pasture()
	var guide := game.guide
	for i in GuideBook.CHAPTERS.size():
		if GuideBook.CHAPTERS[i]["id"] == &"animals":
			guide.follow(i)
	equal(guide.current_step()["id"], &"mow", "it begins with grass")
	player.actions.grass_cut.emit(player.global_position)
	await wait_until(func() -> bool: return guide.current_step()["id"] == &"win_over", 3.0)
	equal(guide.current_step()["id"], &"win_over", "then an animal")
	check(await wait_until(func() -> bool: return guide.target != null, 4.0), "it shows where to look: %s" % guide.target_name)
	var herd := life.summon(&"goat", ahead(20.0), 2)
	check(await wait_until(func() -> bool: return guide.target_name == herd.members[0].kind.display_name, 4.0), "and then the goats themselves: %s" % guide.target_name)
	var commands := CheatCommands.new(game)
	var said := commands.run("tame")
	check(said.contains("yours"), "the console wins them over: %s" % said)
	check(await wait_until(func() -> bool: return guide.finished.has(&"win_over"), 3.0), "ticked off")
	equal(stock.own().size(), 2, "both")
	pen(9.0)
	var goat := stock.own()[0]
	goat.at = ahead(9.0)
	goat.home = goat.at
	goat.body.be_at(goat.at)
	# It did not walk here, and nothing was built since, so nobody would look around it again.
	stock._measure_again(goat)
	stock.measure_all()
	check(await wait_until(func() -> bool: return guide.finished.has(&"gate") and guide.finished.has(&"lead_in"), 5.0), "the pen counts, and the goat in it: %s" % [guide.finished.keys()])


func test_the_window_does_what_it_says() -> void:
	await go_to_the_pasture()
	var ui := game.get_node("GameUI") as GameUI
	var horse := await own(&"horse", 0, 2.6)
	await take_only(&"stick", {&"halter": 1, &"saddlebags": 1, &"hay": 3})
	horse.food = 0.2
	await use(horse)
	equal(ui.screen, GameUI.Screen.ANIMAL, "looking after it opens the window")
	var window: AnimalPanel = ui._animal
	window._give_food()
	check(horse.food > 0.5, "fed out of the window, %.2f" % horse.food)
	window._change_gear(&"halter")
	window._change_gear(&"bags")
	check(horse.has_halter and horse.bags != null, "dressed")
	equal(player.inventory.count_of(&"halter"), 0, "with what was in the pack")
	window._begin_naming()
	window._rename.text = "  Old Clover "
	window._end_naming(true)
	equal(horse.given_name, "Old Clover", "named")
	window._change_order()
	equal(horse.order, KeptAnimal.Order.FOLLOW, "it comes along")
	horse.bags.add(Session.catalogue.find(&"stone"), 1)
	window._change_gear(&"bags")
	check(horse.bags != null, "full bags stay on")
	horse.bags.take(0, 9)
	window._change_gear(&"bags")
	check(horse.bags == null and player.inventory.count_of(&"saddlebags") == 1, "empty ones come off")
	window._get_on()
	await seconds(0.4)
	check(player.rider.is_riding() and ui.screen == GameUI.Screen.NONE, "and up")
	player.rider.stop()
	# The game listens to the real keys again once a window has closed.
	player.reads_devices = false
	await use(horse)
	var on := player.actions.target
	check(player.rider.is_riding(), "looking at a horse with a halter means riding, not %s" % (on.verb + " " + on.title + " " + on.reason if on != null else "nothing"))
	player.rider.stop()
	player.input.crouch_pressed = true
	await seconds(0.5)
	await use(horse)
	equal(ui.screen, GameUI.Screen.ANIMAL, "crouching it means looking after it")
	window._let_go()
	window._let_go()
	await seconds(0.2)
	check(not stock.kept.has(horse), "set free")
	check(ui.screen == GameUI.Screen.NONE, "and the window is gone")


func test_the_map_shows_them() -> void:
	await go_to_the_pasture()
	await own(&"goat")
	stock.add(species(&"goat"), 1, ahead(4.0, 1.0))
	stock.add(species(&"fowl"), 0, ahead(200.0))
	var ui := game.get_node("GameUI") as GameUI
	ui.open(GameUI.Screen.MAP)
	await seconds(0.5)
	var view: MapView = ui._map.view
	equal(view.livestock, stock, "the map knows the animals")
	ui.open(GameUI.Screen.NONE)
