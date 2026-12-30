extends KeepTest
## The young of the wild animals, and what goes on with one's own while nobody looks.


func _share_of_young(id: StringName) -> float:
	var kind := species(id)
	var young := 0
	var all := 0
	for square in 40:
		for number in 5:
			equal(life._young_in(kind, square, number, 0), 1.0, "the first of a herd is grown")
			for member in range(1, 5):
				var grown := life._young_in(kind, square, number, member)
				check(is_equal_approx(grown, life._young_in(kind, square, number, member)), "it is the same one every time")
				young += int(grown < 1.0)
				all += 1
	return young / float(all)


func test_the_young_are_seen_in_their_season() -> void:
	await go_to_the_pasture()
	var commands := CheatCommands.new(game)
	commands.run("season summer")
	for id: StringName in [&"deer", &"boar", &"hare", &"goat"]:
		var share := _share_of_young(id)
		check(share > 0.1 and share < 0.7, "%d %% of the %s are young in summer" % [roundi(share * 100.0), id])
	equal(_share_of_young(&"pike"), 0.0, "nobody sees young pike")
	commands.run("season winter")
	near(_share_of_young(&"deer"), 0.0, "all are grown by the winter", 0.01)


func test_a_fawn_keeps_to_its_mother() -> void:
	await go_to_the_pasture()
	# Deer that see somebody stand and watch, the young ones too.
	CheatCommands.new(game).run("unseen")
	var herd := life.summon(&"deer", ahead(30.0), 3)
	var fawn := herd.members[2]
	var full := fawn.full_health()
	fawn.grow_to(0.15)
	equal(fawn.kind.title(fawn.look, fawn.is_grown()), "Fawn", "its name")
	check(fawn.size() < 0.75, "it is small, %.2f" % fawn.size())
	check(fawn.full_health() < full * 0.8, "and weak")
	fawn.global_position += Vector3(14.0, 0.0, 0.0)
	fawn.be_at(Vector3(fawn.global_position.x, game.world.height_at(fawn.global_position.x, fawn.global_position.z), fawn.global_position.z))
	var mother := herd.mother_of(fawn)
	check(mother != null and mother.is_grown(), "it has one to keep to")
	for i in 40:
		for animal in herd.members:
			animal.facts.alarm = 0.0
		if fawn.global_position.distance_to(mother.global_position) < 5.0:
			break
		await seconds(0.5)
	check(fawn.global_position.distance_to(mother.global_position) < 5.0, "it hurries back to her, %.1f m" % fawn.global_position.distance_to(mother.global_position))


func test_a_sow_with_piglets_stands_her_ground() -> void:
	await go_to_the_pasture()
	var alone := life.summon(&"boar", ahead(30.0), 1).members[0]
	await seconds(0.5)
	near(alone.facts.nerve, 1.0, "one alone is as wary as ever", 0.01)
	life.remove_body(alone)
	var herd := life.summon(&"boar", ahead(30.0), 2)
	herd.members[1].grow_to(0.2)
	await seconds(0.5)
	check(herd.members[0].facts.nerve > 1.5, "with a piglet she comes from farther away")
	check(herd.members[1].facts.is_young, "and the piglet itself fights nobody")


func test_whoever_is_neglected_goes_back_to_the_wild() -> void:
	await go_to_the_pasture()
	var fence := pen(9.0, 2, 1)
	var goat := await own(&"goat", 0, 9.0)
	stock.measure_all()
	check(stock.is_safe(goat) and fence.size() > 0, "shut in where hardly anything grows")
	var body := goat.body
	var index := life.habitat.index_of(&"goat")
	var before := life.population.total(index)
	goat.trust = 1.0
	goat.water = 0.0
	goat.food = 0.0
	var told: Array[String] = []
	stock.notified.connect(func(text: String) -> void: told.append(text))
	var hours := 0
	while stock.kept.has(goat) and hours < 24 * 20:
		live(1)
		hours += 1
	check(hours > 36 and hours < 24 * 14, "it holds out for %.1f days" % (hours / 24.0))
	check(is_instance_valid(body) and not body.is_dead() and body.kept == null, "it does not die, it is wild again")
	near(life.population.total(index), before + 1.0, "and counted among them", 0.05)
	check(told.any(func(text: String) -> bool: return text.contains("wild")), "the player hears of it: %s" % [told])
	check(told.size() >= 2, "and was warned before")


func test_life_goes_on_far_away_and_asleep() -> void:
	await go_to_the_pasture(23.0)
	var goat := await own(&"goat", 0, 4.0)
	goat.food = 1.2
	goat.water = 1.2
	goat.ready[&"milk"] = 0.0
	player.survival.rest = 15.0
	player.survival.warmth = 100.0
	check(game.sleeper.begin(1.0), "asleep: %s" % game.sleeper.problem())
	check(await wait_until(func() -> bool: return game.sleeper.hours_slept() > 3.0 or not game.sleeper.is_asleep, 30.0), "for a while")
	check(game.sleeper.hours_slept() > 3.0, "%.1f hours" % game.sleeper.hours_slept())
	check(goat.ready.get(&"milk", 0.0) > 0.08, "its milk has come in the meantime, %.2f" % goat.ready.get(&"milk", 0.0))
	game.sleeper.end("")
	CheatCommands.new(game).run("season winter")
	var far := stock.add(species(&"goat"), 0, ahead(500.0))
	far.water = 1.3
	far.food = 1.3
	game.world.clock.advance_lived(601.0)
	check(far.body == null and far.food < 1.0, "ten hours of winter far away make it hungry: %.2f, %.2f" % [far.food, far.water])
