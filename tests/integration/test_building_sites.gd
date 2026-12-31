extends BuildTest
## Big things are built where they will stand: choosing a place, working, walking away and
## going on, giving it up, and what a save remembers of it.

const BIG: Array[StringName] = [&"campfire_kit", &"workbench", &"chest", &"bed", &"drying_rack", &"rain_barrel", &"sand_filter", &"smoke_rack", &"compost_heap", &"hearth", &"kiln"]

var said: Array[String] = []


func _start_listening() -> void:
	said.clear()
	player.actions.notified.connect(func(text: String) -> void: said.append(text))


func _empty_pack() -> void:
	for slot in player.inventory.size():
		player.inventory.take(slot, 999)


## Everything a recipe takes, and nothing else.
func _give_for(id: StringName) -> RecipeDefinition:
	var recipe := Session.recipes.find(id)
	player.knowledge.learn([id] as Array[StringName])
	for part in recipe.ingredients:
		_have(part, recipe.ingredients[part])
	if recipe.tool != &"":
		_have({&"mallet": &"mallet", &"axe": &"stone_axe", &"knife": &"stone_knife"}[recipe.tool])
	return recipe


func _press_use() -> void:
	player.input.use_held = true
	await seconds(0.1)
	player.input.use_held = false


func _press_interact() -> void:
	player.input.interact_held = true
	await seconds(0.1)
	player.input.interact_held = false


## Begins something and lets the hands work for a while.
func _begin(id: StringName, work_for: float = 4.0) -> BuildSite:
	_give_for(id)
	equal(player.sites.choose(Session.recipes.find(id)), "", "%s is chosen" % id)
	await seconds(0.2)
	await _press_use()
	check(await wait_until(player.sites.is_working, 2.0), "the hands are at it: %s" % [said])
	await seconds(work_for)
	return player.sites.site


func test_a_campfire_is_put_together_on_the_ground() -> void:
	await _go_to_open_ground()
	var recipe := _give_for(&"campfire_kit")
	_have(&"stick", 3)
	var began_at := player.global_position
	equal(player.sites.choose(recipe), "", "chosen")
	await seconds(0.3)
	check(player.sites.is_choosing() and player.sites.spot.fits(), "a place is offered")
	equal(player.inventory.count_of(&"stone"), 6, "nothing is taken yet")
	var practice := player.skills.points(&"crafting")
	await _press_use()
	await seconds(1.0)
	var site := player.sites.site
	check(site != null and game.stations.sites() == ([site] as Array[BuildSite]), "it begins")
	if site == null:
		return
	equal([player.inventory.count_of(&"stone"), player.inventory.count_of(&"stick")], [0, 3], "the material lies there")
	check(game.stations.all().is_empty(), "it is no fire yet")
	check(site.global_position.distance_to(began_at) > 1.0, "not where the feet are")
	var knocks: Array[StringName] = []
	player.sites.knocked.connect(func(_on: BuildSite, what: StringName) -> void: knocks.append(what))
	var ticks := 60
	while player.sites.is_working() and ticks < 3000:
		await tree.physics_frame
		ticks += 1
	var needed := recipe.minutes / (WorldClock.LIVED_PER_SECOND * player.crafting.pace)
	check(ticks / 60.0 > needed - 0.5 and ticks / 60.0 < needed + 2.5, "%.1f s of work, meant to be %.1f" % [ticks / 60.0, needed])
	equal(game.stations.sites().size(), 0, "the site is gone")
	equal(game.stations.all().size(), 1, "and a campfire is there")
	equal(game.stations.all()[0].state.definition.id, &"campfire", "a real one")
	check(knocks[0] == &"stone" and knocks[-1] == &"plant_fibre", "stones first, kindling last: %s" % [knocks])
	check(player.skills.points(&"crafting") > practice, "that is practice")
	check(game.guide.has_done(&"placed:campfire") and game.guide.has_done(&"made:campfire_kit"), "and the guide has seen it")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 2.0)
	check(player.can_work() and player.global_position.distance_to(began_at) < 3.0, "free to go")


func test_walking_away_and_going_on() -> void:
	await _go_to_open_ground()
	_start_listening()
	var site := await _begin(&"workbench", 6.0)
	var done := site.share()
	check(done > 0.08 and done < 0.5, "a good start: %.2f" % done)
	equal(player.held_stack().item.id, &"mallet", "the mallet is in the hand")
	var before := player.sites._slot_before
	var stood := player.global_position
	player.input.move = Vector2(0, 1)
	check(await wait_until(func() -> bool: return not player.sites.is_working(), 0.3), "one step and the work stops")
	await seconds(1.0)
	player.input.move = Vector2.ZERO
	check(player.global_position.distance_to(stood) > 1.0, "nothing holds the feet")
	equal(player.held_slot, before, "and the hand has what it had before")
	var kept := site.share()
	await seconds(2.0)
	near(site.share(), kept, "nobody works, nothing grows", 0.0001)
	check(is_instance_valid(site) and game.stations.all().is_empty(), "it waits")
	await _look_from(stood, site.focus_point())
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.site == site, 2.0), "in view again")
	equal(player.actions.target.verb, "Go on building", "what one can do")
	check("%" in player.actions.target.title, "and how far it is: %s" % player.actions.target.title)
	await _press_interact()
	await seconds(1.5)
	check(player.sites.is_working() and site.share() > kept, "it goes on")
	equal(player.actions.target.verb, "Stop", "the same key ends it")
	await _press_interact()
	await seconds(0.3)
	check(not player.sites.is_working(), "it does")
	await _press_interact()
	player.crafting.pace = 8.0
	check(await wait_until(func() -> bool: return not game.stations.all().is_empty(), 20.0), "and in the end it stands")
	equal(player.inventory.count_of(&"boards"), 0, "paid once")
	check(player.inventory.stack_at(player.inventory.find_tool(&"mallet")).durability < Session.catalogue.find(&"mallet").max_durability, "the mallet is a little worn")


func test_giving_up_brings_everything_back() -> void:
	await _go_to_open_ground()
	var site := await _begin(&"smoke_rack", 5.0)
	var recipe := site.recipe
	await _press_interact()
	await seconds(0.8)
	check(player.builder.removal != null and player.builder.removal.site == site, "it can be given up")
	equal(player.builder.removal.verb(), "Give it up", "says so")
	player.input.take_down_pressed = true
	check(await wait_until(func() -> bool: return game.stations.sites().is_empty(), 3.0), "gone")
	for id in recipe.ingredients:
		equal(player.inventory.count_of(id), recipe.ingredients[id], "all the %s" % id)
	check(game.stations._is_blocked(load("res://data/stations/smoke_rack.tres"), player.actions.placement_spot(), 0.0) == false, "and the ground is free")


func test_looking_for_a_place() -> void:
	var open := await _go_to_open_ground()
	_start_listening()
	var recipe := Session.recipes.find(&"chest")
	check("workbench" in player.sites.choose(recipe), "a chest needs a workbench: %s" % player.sites.choose(recipe))
	_station("workbench", open + Vector3(6, 0, 0))
	check("boards" in player.sites.choose(recipe), "and boards")
	_give_for(&"chest")
	_have(&"mallet")
	player.select_slot(player.inventory.find_tool(&"mallet"))
	for way: String in ["take_down", "guard", "slot", "escape"]:
		equal(player.sites.choose(recipe), "", "chosen")
		await seconds(0.2)
		check(player.sites.is_choosing() and player.builder.plan == null, "the mallet waits")
		match way:
			"take_down":
				player.input.take_down_pressed = true
			"guard":
				player.input.guard_held = true
			"slot":
				player.select_slot(player.held_slot + 1)
			"escape":
				(game.get_node("GameUI") as GameUI)._go_back()
		await seconds(0.15)
		check(not player.sites.is_choosing(), "%s ends it" % way)
		check(not player.guard.is_up, "and does nothing else")
		player.input.guard_held = false
		await seconds(0.1)
	equal((game.get_node("GameUI") as GameUI).screen, GameUI.Screen.NONE, "no menu either")
	equal([player.inventory.count_of(&"boards"), game.stations.sites().size(), game.stations.all().size()], [8, 0, 1], "nothing was taken or left behind")
	player.sites.choose(recipe)
	await seconds(0.2)
	var turn := player.sites.spot.turn
	player.input.turn_pressed = true
	await seconds(0.1)
	near(absf(angle_difference(turn, player.sites.spot.turn)), PI * 0.25, "it turns", 0.02)
	player.sites.cancel()
	await _look_from(open + Vector3(4.6, 0.05, 0.0), open + Vector3(6.0, 0.0, 0.0))
	player.sites.choose(recipe)
	await seconds(0.2)
	check(not player.sites.spot.fits(), "not inside the workbench")
	await _press_use()
	check(player.sites.is_choosing() and game.stations.sites().is_empty() and said.has(player.sites.spot.problem), "it says why: %s" % [said])


## Nobody stands inside of what they build, whichever way it is turned, and nothing solid
## moves into their way.
func test_all_of_them_can_be_built() -> void:
	var open := await _go_to_open_ground()
	_station("workbench", open + Vector3(0, 0, 9.0))
	for i in BIG.size():
		_empty_pack()
		player.place_at(open, 0.0)
		player.camera_rig.yaw = 0.0
		await seconds(0.15)
		_give_for(BIG[i])
		equal(player.sites.choose(Session.recipes.find(BIG[i])), "", "%s is chosen" % BIG[i])
		await seconds(0.1)
		for turn in i % 3:
			player.input.turn_pressed = true
			await seconds(0.1)
		equal(player.sites.spot.problem, "", "%s fits" % BIG[i])
		await _press_use()
		player.crafting.pace = Session.recipes.find(BIG[i]).minutes / 6.0
		await wait_until(player.sites.is_working, 1.5)
		var site := player.sites.site
		check(site != null, "%s begins" % BIG[i])
		if site == null:
			continue
		check(site.outline_gap(player.global_position) > 0.3, "%s: clear of the feet, %.2f m" % [BIG[i], site.outline_gap(player.global_position)])
		await seconds(1.6)
		check(site.outline_gap(player.global_position) < 1.0, "%s: within reach, %.2f m" % [BIG[i], site.outline_gap(player.global_position)])
		check(await wait_until(func() -> bool: return not player.sites.is_working(), 12.0), "%s is finished" % BIG[i])
		var made := game.stations.near(open, 5.0)
		equal(made.size(), 1, "%s stands" % BIG[i])
		if made.is_empty():
			continue
		check(player.global_position.distance_to(open) < 3.2 and made[0].outline_gap(player.global_position) < 1.0, "%s: beside it, and not far from where it began: %.1f m" % [BIG[i], player.global_position.distance_to(open)])
		_empty_pack()
		await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
		check(player.builder._take_away(made[0]), "%s goes again" % BIG[i])
		await wait_until(func() -> bool: return game.stations.near(open, 5.0).is_empty(), 3.0)
		var back := made_of(BIG[i])
		for id in back:
			equal(player.inventory.count_of(id), back[id], "%s gives %s back" % [BIG[i], id])


## What comes back out of a finished one: all but what burnt or was baked hard.
func made_of(id: StringName) -> Dictionary[StringName, int]:
	var back := Session.recipes.find(id).ingredients.duplicate()
	match id:
		&"campfire_kit":
			back.erase(&"stick")
			back.erase(&"plant_fibre")
		&"hearth":
			back[&"clay"] = 6
		&"kiln":
			back[&"clay"] = 6
			back.erase(&"plant_fibre")
	return back


func test_a_well_and_a_raft_at_the_lake() -> void:
	await _go_to_the_lake()
	_start_listening()
	await seconds(0.4)
	_give_for(&"raft")
	equal(player.sites.choose(Session.recipes.find(&"raft")), "", "a raft is chosen")
	await seconds(0.2)
	player.input.move = Vector2(0, -0.4)
	check(await wait_until(func() -> bool: return player.sites.spot.fits(), 8.0), "a place in reach: %s" % player.sites.spot.problem)
	player.input.move = Vector2.ZERO
	await seconds(0.3)
	await _press_use()
	check(await wait_until(player.sites.is_working, 2.0), "building in the water: %s" % [said])
	player.crafting.pace = 20.0
	check(player.sites.site != null and player.sites.site.outline_gap(player.global_position) < PlayerSites.LAUNCH_REACH + 0.2, "from beside it")
	check(await wait_until(func() -> bool: return not game.stations.rafts().is_empty(), 12.0), "it floats")
	await _go_to_the_lake()
	var way := player.global_position - Vector3(game.world.sampler.lake_centre.x, player.global_position.y, game.world.sampler.lake_centre.y)
	var found := false
	for back in range(4, 16):
		var at := player.global_position + way.normalized() * back
		at.y = game.world.height_at(at.x, at.z)
		if game.stations.problem_at(load("res://data/stations/well.tres"), at).is_empty():
			player.place_at(at + way.normalized() * 1.5 + Vector3.UP * 0.4, 0.0)
			await seconds(0.4)
			await _look_from(player.global_position, at)
			found = true
			break
	check(found, "there is ground for a well")
	_empty_pack()
	_give_for(&"well")
	equal(player.sites.choose(Session.recipes.find(&"well")), "", "no workbench far and wide, a mallet is enough")
	await seconds(0.2)
	equal(player.sites.spot.problem, "", "it fits")
	await _press_use()
	player.crafting.pace = 20.0
	check(await wait_until(func() -> bool: return game.stations.all().any(func(station: Station) -> bool: return station.state.definition.id == &"well"), 14.0), "a well")


func test_a_save_remembers_what_is_half_done() -> void:
	await _go_to_open_ground()
	var site := await _begin(&"compost_heap", 6.0)
	var at := site.global_position
	var turn := site.rotation.y
	var share := site.share()
	check(share > 0.1, "something is done")
	equal(game.save_game(1), "", "saved while the hands are at it")
	var kept := Session.store.read(1)["payload"] as Dictionary
	share = site.share()
	await end_game()
	equal(Session.adopt(1, kept), "", "accepted")
	await start_game()
	await seconds(0.4)
	equal([game.stations.sites().size(), game.stations.all().size()], [1, 0], "the site is there")
	site = game.stations.sites()[0]
	near(site.global_position.distance_to(at), 0.0, "where it was", 0.02)
	near(angle_difference(site.rotation.y, turn), 0.0, "turned as it was", 0.001)
	near(site.share(), share, "as far as it was", 0.03)
	equal([site.paid[&"stick"], site.paid[&"cord"]], [12, 2], "with what was paid")
	check(not player.sites.is_working(), "nobody works by themselves")
	var gone := kept.duplicate(true)
	for entry: Dictionary in gone["world"]["stations"]:
		entry["site"]["recipe"] = "a_thing_of_the_past"
	await end_game()
	equal(Session.adopt(1, gone), "", "a recipe that is gone")
	await start_game()
	await seconds(0.4)
	equal(game.stations.sites().size(), 0, "nothing to go on with")
	var lying := {}
	for pickup in game.player.actions.pickups.near(at, 4.0):
		lying[pickup.stack.item.id] = int(lying.get(pickup.stack.item.id, 0)) + pickup.stack.count
	equal([lying.get(&"stick", 0), lying.get(&"cord", 0)], [12, 2], "but the material lies there")


## Version 1.3.0 still made kits for the pack, and had them in work.
func test_a_save_from_version_12_keeps_its_kits() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_12.save", Session.store.slot_path(1))
	var read := Session.store.read(1)
	equal(int(read.get("version", 12)), 12, "a real old one")
	equal(Session.adopt(1, read["payload"]), "", "accepted")
	await start_game()
	equal(Session.world_name, "Before the Sites", "its name")
	equal(player.inventory.count_of(&"campfire_kit"), 1, "the kit in the pack")
	equal(player.crafting.jobs.size(), 1, "the rack in the hands")
	var bench: Station = game.stations.all().filter(func(station: Station) -> bool: return station.state.definition.id == &"workbench")[0]
	equal(bench.state.queue.jobs.size(), 1, "the chest on the bench")
	player.crafting.pace = 30.0
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"drying_rack") == 1, 12.0), "is finished as it was begun")
	await _go_to_open_ground()
	for slot in player.inventory.size():
		var stack := player.inventory.stack_at(slot)
		if stack != null and stack.item.id == &"campfire_kit":
			check(player.actions.place_slot(slot), "and can be set up")
			break
	check(await wait_until(func() -> bool: return game.stations.all().any(func(station: Station) -> bool: return station.state.definition.id == &"campfire"), 4.0), "out of the pack")
	equal(game.save_game(), "", "and saved again")


## However near to the wall one stands, it goes onto the floor and not outside.
func test_a_hearth_from_any_distance() -> void:
	await _go_to_open_ground()
	CheatCommands.new(game).run("build hut")
	var hut := game.buildings.buildings[0]
	_give_for(&"hearth")
	for far: float in [1.7, 2.2, 2.8, 3.4]:
		player.place_at(hut.frame * Vector3(far, 0.05, 2.2), 0.0)
		player.camera_rig.yaw = hut.frame.basis.get_euler().y + PI * 0.5
		await seconds(0.4)
		equal(player.sites.choose(Session.recipes.find(&"hearth")), "", "chosen")
		await seconds(0.2)
		equal(player.sites.spot.problem, "", "it fits from %.1f m" % far)
		var at := hut.frame.affine_inverse() * player.sites.spot.at
		check(absf(at.y) < 0.05 and at.x < 0.7, "on the floor, at the wall: %s" % at)
		player.sites.cancel()


func test_what_was_free_gives_nothing_back() -> void:
	await _go_to_open_ground()
	_empty_pack()
	Session.cheats.switch(&"freecraft", true)
	check(CraftingQueue.is_free, "free")
	equal(player.sites.choose(Session.recipes.find(&"kiln")), "", "without anything, a workbench or a page")
	await seconds(0.2)
	await _press_use()
	player.crafting.pace = 8.0
	await seconds(0.5)
	check(game.stations.sites()[0].paid.is_empty(), "nothing was paid")
	check(await wait_until(func() -> bool: return not game.stations.all().is_empty(), 10.0), "a kiln")
	Session.cheats.switch(&"freecraft", false)
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	check(player.builder._take_away(game.stations.all()[0]), "taken apart")
	await wait_until(func() -> bool: return game.stations.all().is_empty(), 3.0)
	equal(player.inventory.count_of(&"stone") + player.inventory.count_of(&"clay"), 0, "gives nothing")


func test_a_bite_ends_the_work_and_animals_go_round_it() -> void:
	await _go_to_open_ground()
	var site := await _begin(&"drying_rack", 2.0)
	player.survival.health -= 6.0
	check(await wait_until(func() -> bool: return not player.sites.is_working(), 0.3), "hands free at once")
	check(not player.actions.is_busy(), "and nothing left to wait for")
	var around := Footing.Around.new()
	game.wildlife.footing.look_around(around, site.global_position + Vector3(1.5, 0, 0), Habitat.load_species()[0])
	check(around.rounds.size() >= 2, "it is long, so animals go round more than one circle")
	check(not game.stations.problem_at(load("res://data/stations/chest.tres"), site.global_position).is_empty(), "nothing else fits in there")
	var plan := Levelling.plan(game.world, game.buildings, game.stations, site.global_position, site.global_position.y + 0.4)
	check(plan.points.keys().all(func(point: Vector2i) -> bool: return Vector2(point).distance_to(Vector2(site.global_position.x, site.global_position.z)) > 1.0), "nobody digs under it")


func test_the_list_leads_to_a_place() -> void:
	var open := await _go_to_open_ground()
	_empty_pack()
	var ui := game.get_node("GameUI") as GameUI
	var panel := ui._crafting
	ui.open_crafting(null)
	panel._go_to(Session.recipes.find(&"well"))
	check(panel._make.disabled and panel._make.text == "Choose a place", "a well is not made here")
	check(not panel._more.visible and not panel._less.visible, "one at a time")
	check("Still to get" in panel._problem.text, "what is missing: %s" % panel._problem.text)
	_have(&"boards", 6)
	_have(&"stick", 4)
	_have(&"plant_fibre", 6)
	_have(&"mallet")
	panel._go_to(Session.recipes.find(&"workbench"))
	check("Make the parts" in panel._make.text and not panel._make.disabled, "first the cord: %s" % panel._make.text)
	panel._start()
	equal([player.crafting.jobs.size(), ui.screen], [1, GameUI.Screen.CRAFTING], "the hands begin with that")
	check(panel._make.disabled and "hands" in panel._problem.text, "and nothing twice")
	check(await wait_until(func() -> bool: return player.crafting.jobs.is_empty(), 14.0), "cord")
	check(not panel._make.disabled and panel._make.text == "Choose a place", "now a place")
	check("where it will stand" in panel._problem.text, "it says how: %s" % panel._problem.text)
	panel._start()
	equal(ui.screen, GameUI.Screen.NONE, "the list closes")
	check(player.sites.is_choosing() and ui._hud._site_card.visible, "with a card beside the view")
	player.reads_devices = false
	player.sites.cancel()
	await seconds(0.1)
	check(not ui._hud._site_card.visible, "that goes again")
	var bench := _station("workbench", open + Vector3(0, 0, 5))
	_have(&"boards", 8)
	_have(&"cord", 2)
	_have(&"stick", 2)
	ui.open_crafting(null)
	panel._open_tab(CraftingPanel.READY)
	check(panel._row_of(Session.recipes.find(&"chest")) != null, "near a workbench a chest is ready to be built")
	ui.open_crafting(bench)
	panel._go_to(Session.recipes.find(&"chest"))
	equal(panel._make.text, "Choose a place", "at the workbench as well")
	panel._start()
	check(bench.state.queue.jobs.is_empty() and player.sites.is_choosing(), "not on the bench")
	player.reads_devices = false
