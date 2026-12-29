extends TestCase
## Skills, what one has to learn, the pages and what lies in chests.

var catalogue := ItemCatalogue.load_default()
var book := RecipeBook.load_default(catalogue)


func test_skills_grow_with_practice_and_stop_at_ten() -> void:
	var skills := Skills.new()
	equal(skills.definitions.size(), 6, "six skills")
	var levels: Array[int] = []
	skills.grown.connect(func(_skill: SkillDefinition, level: int) -> void: levels.append(level))
	skills.practise(&"gathering", Skills.points_for(1) - 0.1)
	equal([skills.level(&"gathering"), levels], [0, [] as Array[int]], "almost there")
	skills.practise(&"gathering", 0.1)
	equal([skills.level(&"gathering"), levels], [1, [1] as Array[int]], "the first level")
	skills.practise(&"gathering", Skills.points_for(3) - Skills.points_for(1))
	equal(levels, [1, 2, 3] as Array[int], "two at once are both told")
	near(skills.progress(&"gathering"), 0.0, "at the beginning of the next")
	skills.practise(&"gathering", 1.0e9)
	equal([skills.level(&"gathering"), skills.progress(&"gathering"), levels.size()], [Skills.MOST, 1.0, Skills.MOST], "and no further than ten")
	for wrong: float in [-5.0, 0.0, NAN, INF]:
		skills.practise(&"farming", wrong)
	skills.practise(&"juggling", 100.0)
	equal(skills.points(&"farming"), 0.0, "nonsense teaches nothing")


func test_every_skill_is_good_for_something() -> void:
	var skills := Skills.new()
	for skill in skills.definitions:
		check(skill.icon != null and not skill.practice.is_empty() and not skill.effects(1).is_empty(), "%s has a sign, says how to practise it and what it gives" % skill.id)
		equal([skills.effort(skill.id), skills.pace(skill.id), skills.stealth(skill.id), skills.sight(skill.id)], [1.0, 1.0, 1.0, 1.0], "a beginner is as good as before there were skills")
		skills.practise(skill.id, 1.0e9)
		check(skills.effort(skill.id) >= 0.4 and skills.pace(skill.id) <= 2.0 and skills.stealth(skill.id) >= 0.4 and skills.sight(skill.id) <= 2.0, "and a master is still human")


func test_a_bounty_is_the_same_for_the_same_work() -> void:
	var skills := Skills.new()
	var log_ := catalogue.find(&"log")
	var more := 0
	skills.practise(&"gathering", 1.0e9)
	for i in 400:
		var once: Dictionary[ItemDefinition, int] = {log_: 2}
		var again: Dictionary[ItemDefinition, int] = {log_: 2}
		skills.add_bounty(&"gathering", once, i)
		skills.add_bounty(&"gathering", again, i)
		equal(once, again, "loading again changes nothing")
		more += once[log_] - 2
	near(more / 400.0, skills.find(&"gathering").bounty * 10.0, "as often as it says", 0.08)
	var nothing: Dictionary[ItemDefinition, int] = {}
	skills.add_bounty(&"gathering", nothing, 1)
	check(nothing.is_empty(), "nothing does not become something")


func test_no_recipe_can_be_missed() -> void:
	var taught: Dictionary[StringName, StringName] = {}
	for page in JournalPage.load_all():
		for id in page.teaches:
			check(book.find(id) != null and book.find(id).must_learn, "%s teaches %s, which has to be learned" % [page.id, id])
			taught[id] = page.id
	for recipe in book.all():
		if not recipe.must_learn:
			continue
		check(taught.has(recipe.id), "a page tells of %s" % recipe.id)
		check(recipe.skill != &"" and recipe.skill_level in range(1, 6), "and practice leads to %s as well" % recipe.id)
		check(Knowledge.teacher(recipe.id).begins_with("at ") or Knowledge.teacher(recipe.id).begins_with("in "), "the menu can say where: %s" % Knowledge.teacher(recipe.id))


func test_what_was_there_before_is_still_known() -> void:
	# Everything one could make in version 0.7.0.
	var before: PackedStringArray = "arrow bandage barley_porridge basket_trap bean_stew bed bedroll berry_compote boards bow campfire_kit chest compost_from_berries compost_from_fibre compost_from_nettles compost_from_spoiled compost_heap cord cut_stone dried_berries dried_meat dried_nettles drying_rack firewood fishing_rod flatbread hearty_stew hide_cord hot_water mallet nettle_poultice nettle_soup nettle_tea pack_basket plain_arrow rain_barrel reed_cape reed_hat reed_mat roasted_fish roasted_meat roasted_root roasted_turnip snare spear splint stone_axe stone_flake stone_hoe stone_knife stone_pickaxe storage_basket torch waterskin waterskin_clean well winter_poultice wooden_bowl workbench".split(" ")
	var knowledge := Knowledge.new(book, Skills.new())
	for id in before:
		check(book.find(StringName(id)) != null and knowledge.knows(book.find(StringName(id))), "%s needs no learning" % id)


func test_learning_from_pages_and_from_practice() -> void:
	var skills := Skills.new()
	var knowledge := Knowledge.new(book, skills)
	var told: Array[StringName] = []
	knowledge.learned.connect(func(recipes: Array[RecipeDefinition]) -> void:
		for recipe in recipes:
			told.append(recipe.id))
	check(not knowledge.knows(book.find(&"tallow")), "tallow is new")
	check("Hunting" in knowledge.how_to_learn(book.find(&"tallow")) and "read about it" in knowledge.how_to_learn(book.find(&"tallow")).to_lower(), "both ways are named: %s" % knowledge.how_to_learn(book.find(&"tallow")))
	knowledge.learn([&"tallow", &"no_such_thing", &"cord"])
	equal(told, [&"tallow"] as Array[StringName], "told once, and only what is new")
	knowledge.learn([&"tallow"])
	skills.practise(&"hunting", Skills.points_for(3))
	check(knowledge.knows(book.find(&"leather")), "practice leads there too")
	equal(told, [&"tallow", &"leather"] as Array[StringName], "tallow is not told again")
	var later := Knowledge.new(book, Skills.new())
	later.load_data(knowledge.to_data())
	check(later.knows(book.find(&"tallow")) and later.knows(book.find(&"leather")) and not later.knows(book.find(&"copper")), "kept in a save")
	for wrong: Variant in [null, 4, {}, [3, null, "dragon"]]:
		later.load_data(wrong)
	check(not later.knows(book.find(&"tallow")), "damaged lists do no harm")
	later.load_data([], [JournalPage.load_all().filter(func(page: JournalPage) -> bool: return page.teaches.has(&"copper"))[0].id] as Array[StringName])
	check(later.knows(book.find(&"copper")), "what a page taught is known, even if the list was lost")


func test_pages_are_complete() -> void:
	var ids: Dictionary[StringName, bool] = {}
	var kinds: Dictionary[StringName, PlaceDefinition] = {}
	for definition in PlacePlan.load_definitions():
		kinds[definition.id] = definition
		check(definition.map_sign != null and not definition.display_name.is_empty() and not definition.description.is_empty() and not definition.where.is_empty(), "%s has a sign, a name and a description" % definition.id)
	for page in JournalPage.load_all():
		check(not ids.has(page.id) and not page.title.is_empty() and page.text.length() > 80, "%s has a title and a text" % page.id)
		ids[page.id] = true
		check(not page.found_in.is_empty() and page.found_in.all(func(kind: StringName) -> bool: return kinds.has(kind) and kinds[kind].finds.any(func(find: PlaceFind) -> bool: return find.kind == PlaceFind.Kind.PAGE)), "%s lies somewhere" % page.id)
		check(page.leads_to == &"" or kinds.has(page.leads_to), "%s leads to a real kind of place" % page.id)


func test_chests_hold_real_things() -> void:
	for definition in PlacePlan.load_definitions():
		for find in definition.finds:
			if find.kind != PlaceFind.Kind.CONTAINER:
				continue
			for id in find.loot.items():
				check(catalogue.find(id) != null, "%s: %s exists" % [definition.id, id])
			for id in find.loot.amounts:
				var range_ := find.loot.amounts[id]
				check(range_.x >= 1 and range_.y >= range_.x and find.loot.items().has(id), "%s: how much %s" % [definition.id, id])
			var seen: Dictionary[StringName, bool] = {}
			for i in 60:
				var name := StringName("%s:%d/0" % [definition.id, i])
				var given := find.loot.roll(1234, name)
				equal(find.loot.roll(1234, name), given, "the same chest holds the same")
				check(given.size() >= mini(find.loot.picks, find.loot.chances.size()), "enough of it")
				seen.merge(given)
			check(seen.size() >= find.loot.items().size() * 0.8, "%s: chests differ" % definition.id)


func test_discoveries_survive_saving_and_nonsense() -> void:
	var plan := PlacePlan.new(IslandSampler.new(7), PlacePlan.load_definitions())
	var found := Discoveries.new()
	found.hear_of(plan.places[1])
	found.hear_of(plan.places[0])
	found.find_place(plan.places[0])
	found.hear_of(plan.places[0])
	found.searched[&"camp:0/1"] = true
	found.read.append(found.pages[0].id)
	found.closed = ["camp:3"]
	found.free = [[3.5, -4.0]]
	var again := Discoveries.new()
	again.load_data(JSON.parse_string(JSON.stringify(found.to_data())))
	equal(again.to_data(), found.to_data(), "everything is kept")
	equal([again.has_found(plan.places[0]), again.rumours.keys()], [true, [plan.places[1].id]], "found places are no rumours")
	for wrong: Variant in [null, "x", [], {"found": 3, "read": ["nothing"], "closed": [4, null], "free": [[1], ["a", 2], [INF, 1.0], 7]}]:
		again.load_data(wrong)
		equal([again.found.size(), again.read.size(), again.closed.size(), again.free.size()], [0, 0, 0, 0], "%s does no harm" % str(wrong).left(30))


func test_version_7_gets_places_and_skills() -> void:
	var store := SaveStore.new("user://test_version_7")
	DirAccess.make_dir_recursive_absolute("user://test_version_7")
	DirAccess.copy_absolute("res://tests/fixtures/version_7.save", store.slot_path(1))
	var payload: Dictionary = store.read(1)["payload"]
	equal([payload["world"]["places"], payload["player"]["skills"], payload["player"]["learned"]], [{}, {}, []], "empty, so the game knows it still has to make room")
	equal([payload["world"]["buildings"].size(), payload["world"]["stations"].size()], [1, 2], "house, fire and chest are untouched")
	store.delete(1)
