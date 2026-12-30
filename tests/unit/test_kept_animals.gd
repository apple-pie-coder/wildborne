extends TestCase
## Animals that know the player, as numbers and as models, without a world.


func _species(id: StringName) -> SpeciesDefinition:
	for kind in Habitat.load_species():
		if kind.id == id:
			return kind
	return null


func _own(id: StringName, look: int = 0) -> KeptAnimal:
	var animal := KeptAnimal.new(_species(id), look)
	animal.trust = 1.0
	animal.is_own = true
	animal.food = 1.0
	animal.water = 1.0
	return animal


func test_goats_fowl_and_horses_can_be_kept() -> void:
	var kept := Habitat.load_species().filter(func(kind: SpeciesDefinition) -> bool: return kind.can_be_kept())
	equal(kept.map(func(kind: SpeciesDefinition) -> StringName: return kind.id), [&"fowl", &"goat", &"horse"], "three kinds")
	for kind: SpeciesDefinition in kept:
		for id in kind.likes:
			check(Session.catalogue.has(id), "%s likes something that exists: %s" % [kind.id, id])
		check(kind.is_male(kind.males[0]) and not kind.is_male(0), "%s have both sexes" % kind.id)
		check(ResourceLoader.exists(AnimalPanel.PLACES % AnimalPanel.picture_of(KeptAnimal.new(kind))), "%s has a picture" % kind.id)
	check(_species(&"horse").can_be_ridden() and not _species(&"goat").can_be_ridden(), "only horses are ridden")


func test_trust_grows_with_meals_that_lie_apart() -> void:
	var goat := KeptAnimal.new(_species(&"goat"))
	goat.food = 0.0
	check(goat.be_fed(&"cut_grass", 1000.0), "the first meal counts")
	near(goat.trust, 0.25, "a quarter of the way", 0.001)
	check(not goat.be_fed(&"cut_grass", 1010.0), "a second one right after it does not")
	near(goat.trust, 0.25, "still a quarter", 0.001)
	near(goat.minutes_until_fed(1010.0), KeptAnimal.FEEDS_EVERY - 10.0, "it can be told when", 0.01)
	for meal in 3:
		check(not goat.is_own, "not yet after %d meals" % (meal + 1))
		check(goat.be_fed(&"cut_grass", 1000.0 + KeptAnimal.FEEDS_EVERY * (meal + 1)), "every meal counts")
	check(goat.is_own, "after four it belongs to the player")


func test_one_that_is_forgotten_goes_wild_again() -> void:
	var wild := KeptAnimal.new(_species(&"goat"))
	wild.be_fed(&"hay", 0.0)
	var days := 0.0
	while not wild.live(1.0, false) and days < 20.0:
		days += 1.0 / 24.0
	check(days > 1.0 and days < 2.5, "half tamed it forgets in a day or two, %.1f" % days)
	var own := _own(&"goat")
	days = 0.0
	while not own.live(1.0, false) and days < 20.0:
		days += 1.0 / 24.0
	check(days > 3.0 and days < 5.0, "one's own stays longer without food, %.1f days" % days)
	check(own.health > 0.0, "and never starves")


func test_products_come_with_food_and_water_only() -> void:
	var goat := _own(&"goat")
	var milk := goat.kind.product(&"milk")
	for hour in 13:
		goat.live(1.0, false)
	check(goat.is_ready(milk), "milk after half a day")
	goat.take(milk)
	check(not goat.is_ready(milk), "and then it takes as long again")
	goat.food = 0.0
	for hour in 24:
		goat.live(1.0, false)
	check(not goat.is_ready(milk), "none out of an empty belly")
	var billy := _own(&"goat", 1)
	check(billy.is_male() and not billy.gives(milk), "no milk from a billy goat")
	check(billy.gives(billy.kind.product(&"hair")), "but hair")
	var kid := _own(&"goat")
	kid.grown = 0.2
	check(not kid.gives(kid.kind.product(&"hair")), "nothing from a kid")
	var summer := _own(&"goat")
	var winter := _own(&"goat")
	for hour in 6:
		summer.live(1.0, false)
		winter.live(1.0, true)
	check(winter.ready[&"milk"] < summer.ready[&"milk"] * 0.5, "less in winter")


func test_young_ones_grow_up() -> void:
	var foal := _own(&"horse")
	foal.grown = 0.0
	equal(foal.title(), "Foal", "called what it is")
	for hour in 24 * 15:
		foal.food = 1.0
		foal.water = 1.0
		foal.live(1.0, false)
	check(foal.is_grown(), "grown after two weeks")
	equal(foal.title(), "Mare", "and then it is a mare")


func test_names_do_not_repeat() -> void:
	var taken := PackedStringArray()
	for i in KeptAnimal.NAMES.size():
		var name_ := KeptAnimal.name_for(7, taken)
		check(not taken.has(name_), "%s is new" % name_)
		check(name_.length() <= KeptAnimal.LONGEST_NAME, "%s fits" % name_)
		taken.append(name_)
	check(not KeptAnimal.name_for(7, taken).is_empty(), "there is always one more")


func test_everything_survives_saving() -> void:
	var horse := _own(&"horse", 6)
	horse.given_name = "Soot"
	horse.at = Vector3(12.5, 30.0, -8.25)
	horse.home = Vector3(10.0, 30.0, -8.0)
	horse.order = KeptAnimal.Order.FOLLOW
	horse.has_halter = true
	horse.carrying = 0.4
	horse.fed_at = 512.0
	horse.bags = Inventory.new(horse.kind.bag_slots)
	horse.bags.add(Session.catalogue.find(&"log"), 3)
	horse.live(5.0, false)
	var problems := PackedStringArray()
	var copy := KeptAnimal.from_data(JSON.parse_string(JSON.stringify(horse.to_data())), Habitat.load_species(), Session.catalogue, problems)
	equal(problems.size(), 0, "nothing was lost")
	equal(JSON.stringify(copy.to_data()), JSON.stringify(horse.to_data()), "the same animal")
	equal(copy.bags.count_of(&"log"), 3, "with what it carries")


func test_nonsense_in_a_save_does_no_harm() -> void:
	var problems := PackedStringArray()
	var species := Habitat.load_species()
	equal(KeptAnimal.from_data({"kind": "dragon", "at": [0, 0, 0]}, species, Session.catalogue, problems), null, "no dragons")
	equal(KeptAnimal.from_data({"kind": "wolf", "at": [0, 0, 0]}, species, Session.catalogue, problems), null, "nobody keeps wolves")
	equal(KeptAnimal.from_data({"kind": "goat", "at": "here"}, species, Session.catalogue, problems), null, "nor one that is nowhere")
	var odd := KeptAnimal.from_data({"kind": "goat", "at": [1, 2, 3], "food": "much", "trust": 1e30, "name": 5, "look": -4, "ready": [], "bags": {"a": 1}, "halter": true}, species, Session.catalogue, problems)
	check(odd != null and odd.trust <= 1.0 and odd.look >= 0 and not odd.has_halter and odd.bags == null, "the rest is put right")


func test_feet_find_the_ground_on_a_slope() -> void:
	for kind in Habitat.load_species():
		if kind.medium != SpeciesDefinition.Medium.LAND:
			continue
		var stand := Node3D.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(stand)
		var view := AnimalView.new()
		stand.add_child(view)
		view.setup(kind, 0)
		var slope := func(x: float, z: float) -> float: return x * 0.3 + z * 0.1
		view.ground = slope
		view.show_clip(&"idle")
		for step in 90:
			view.update(1.0 / 60.0, 5.0, true)
		equal(view.legs().size(), 2 if kind.id == &"fowl" else 4, "%s stands on all its legs" % kind.id)
		var sole := view.sole()
		var heights := PackedFloat32Array()
		for foot in view.legs():
			heights.append(foot.y - float(slope.call(foot.x, foot.z)))
		for i in heights.size():
			check(absf(heights[i] - sole) < kind.height_m * 0.07 + 0.012, "%s: foot %d is %.3f m off" % [kind.id, i, heights[i] - sole])
		stand.free()
