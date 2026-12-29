extends TestCase
## Cheats as such: what they do to the rules, to work and to a save. What they do in the
## game is in the integration tests.


func after_each() -> void:
	# The switches for work are shared by all queues.
	Session.cheats.load_data(null)


func _with(ids: Array[StringName]) -> SurvivalState:
	var cheats := Cheats.new()
	for id in ids:
		cheats.switch(id, true)
	return SurvivalState.new(cheats.bend(Difficulty.applied(Session.rules_named("hardened"), {})))


func _starve(state: SurvivalState, hours: float) -> void:
	for i in int(hours * 10.0):
		state.advance_needs(0.1, SurvivalState.Exertion.RUNNING, -10.0, 0.8, 0.1)


func test_every_need_can_be_switched_off_alone() -> void:
	var needs: Dictionary[StringName, StringName] = {&"nohunger": &"hunger", &"nothirst": &"thirst", &"nocold": &"warmth", &"notired": &"rest"}
	for id in needs:
		var state := _with([id])
		_starve(state, 5.0)
		equal(state.get(needs[id]), 100.0, "%s keeps %s full" % [id, needs[id]])
		for other: StringName in needs.values():
			check(other == needs[id] or state.get(other) < 99.0, "%s leaves %s alone" % [id, other])


func test_nobody_dies_or_falls_ill() -> void:
	var state := _with([&"nodamage"])
	_starve(state, 400.0)
	state.damage(500.0, "a rock")
	state.fall(60.0)
	check(not state.is_dead and state.health == 100.0, "nothing hurts")
	check(state.injuries.is_empty(), "a deep fall sprains nothing")
	state = _with([&"noillness"])
	state.upset(200.0)
	state.hurt(Injury.Kind.WOUND)
	check(not state.is_ill() and state.injuries.is_empty(), "no illness and no wounds")
	state.damage(10.0, "a rock")
	equal(state.health, 90.0, "but a blow still counts")
	state = _with([])
	state.upset(200.0)
	state.hurt(Injury.Kind.WOUND)
	check(state.is_ill() and state.injuries.size() == 1, "without the cheat both happen")
	state.cure()
	check(not state.is_ill() and state.injuries.is_empty() and state.taint == 0.0, "and can be cured")


func test_breath_does_not_run_out() -> void:
	var state := _with([&"stamina"])
	for i in 100:
		state.advance_stamina(1.0, SurvivalState.Exertion.SPRINTING)
		check(state.spend_stamina(20.0), "there is always strength for a blow")
		state.advance_stamina(1.0, SurvivalState.Exertion.SWIMMING)
	equal(state.health, 100.0, "nobody drowns")
	check(state.can_sprint(), "and one can still run")


func test_the_rules_of_a_level_are_left_as_they_were() -> void:
	var cheats := Cheats.new()
	cheats.switch_all(true)
	cheats.bend(Difficulty.applied(Session.rules_named("settler"), {}))
	var usual := Session.rules_named("settler")
	check(usual.can_be_hurt and usual.hunger_loss_per_hour > 0.0 and usual.wear_factor > 0.0, "only a copy is bent")


func test_free_and_instant_work() -> void:
	var recipe := Session.recipes.find(&"stone_axe")
	var pack := Inventory.new(10)
	var queue := CraftingQueue.new(Session.recipes)
	queue.knowledge = Knowledge.new(Session.recipes, Skills.new())
	var hidden: RecipeDefinition = Session.recipes.all().filter(func(one: RecipeDefinition) -> bool: return one.must_learn)[0]
	check(not queue.add(recipe, 1, pack).is_empty(), "an axe takes something")
	check(not queue.knowledge.knows(hidden), "and some things have to be learned")
	Session.cheats.switch(&"freecraft", true)
	check(queue.knowledge.knows(hidden), "now everything is known")
	equal(queue.possible(recipe, pack), CraftingQueue.MOST_AT_ONCE, "as many as one wants")
	equal(queue.add_plan(CraftingPlan.of(recipe, 1, pack, Session.recipes), pack), "", "an axe out of nothing")
	equal(queue.jobs.size(), 1, "without making its parts first")
	check(queue.cancel(0).is_empty(), "what cost nothing gives nothing back")
	queue.add(recipe, 1, pack)
	queue.advance(0.01, pack, pack)
	equal(pack.count_of(&"stone_axe"), 0, "it still takes its time")
	Session.cheats.switch(&"instant", true)
	queue.advance(0.01, pack, pack)
	equal(pack.count_of(&"stone_axe"), 1, "and now it does not")
	Session.cheats.switch_all(false)
	check(not CraftingQueue.is_free and not CraftingQueue.is_instant, "all as before")
	check(not queue.knowledge.knows(hidden), "nothing was really learned")
	# Paid before, cancelled after: nothing is lost and nothing doubled.
	for id in recipe.ingredients:
		pack.add(Session.catalogue.find(id), recipe.ingredients[id])
	if recipe.tool != &"":
		return
	equal(queue.add(recipe, 1, pack), "", "paid for")
	Session.cheats.switch(&"freecraft", true)
	var back := 0
	for stack in queue.cancel(0):
		back += stack.count
	equal(back, recipe.ingredients.values().reduce(func(sum: int, amount: int) -> int: return sum + amount, 0), "what was paid comes back")


func test_cheats_are_kept_and_nonsense_is_not() -> void:
	var cheats := Cheats.new()
	cheats.switch(&"fly", true)
	cheats.switch(&"nohunger", true)
	cheats.set_number(&"speed", 4.0)
	cheats.set_number(&"jump", 99.0)
	equal(cheats.number(&"jump"), 10.0, "within its limits")
	var again := Cheats.new()
	again.load_data(JSON.parse_string(JSON.stringify(cheats.to_data())))
	check(again.is_on(&"fly") and again.is_on(&"nohunger") and not again.is_on(&"unseen"), "the switches are kept")
	equal([again.number(&"speed"), again.number(&"jump")], [4.0, 10.0], "and the numbers")
	equal(again.names().size(), 4, "all of it is listed")
	for bad: Variant in [null, 5, "fly", [], {"on": 3}, {"on": ["moon", 7, null], "speed": "fast", "jump": NAN}, {"speed": INF}]:
		again.load_data(bad)
		check(not again.are_any(), "%s switches nothing on" % [bad])
	again.load_data({"on": ["fly", "fly", "gone"], "speed": -3})
	check(again.is_on(&"fly") and again.number(&"speed") == 0.5, "the good part of a damaged one is used")
	again.switch(&"dragons", true)
	again.set_number(&"size", 3.0)
	again.set_number(&"speed", NAN)
	equal(again.names().size(), 2, "unknown ones cannot be switched on")


func test_everything_is_what_helps() -> void:
	var cheats := Cheats.new()
	cheats.switch_all(true)
	check(cheats.has_everything(), "everything is on")
	for id: StringName in [&"fly", &"unseen", &"stoptime", &"daylight"]:
		check(not cheats.is_on(id), "%s changes how the world plays and stays off" % id)
	cheats.switch(&"fly", true)
	cheats.set_number(&"speed", 3.0)
	cheats.switch_all(false)
	check(not cheats.are_any(), "off ends all of them")


func test_every_cheat_has_a_name_and_a_button() -> void:
	var shown: Array = CheatConsole.ROWS.values().reduce(func(all: Array, row: Array) -> Array: return all + row, [])
	for id: StringName in Cheats.LASTING.keys() + Cheats.NUMBERS.keys():
		check(shown.has(id), "%s has a button" % id)
	for line: String in CheatConsole.ONCE_TITLES:
		check(shown.has(line), "%s has a button" % line)
	var words := {}
	for command in CheatCommands.COMMANDS:
		check(not words.has(command[0]) and not Cheats.LASTING.has(StringName(command[0])), "%s means one thing" % command[0])
		check((command[1] as String).begins_with(command[0]) and not (command[2] as String).is_empty(), "%s is explained" % command[0])
		words[command[0]] = true
	for alias in CheatCommands.ALIASES:
		var meant := CheatCommands.ALIASES[alias]
		check(words.has(meant) or Cheats.LASTING.has(StringName(meant)), "%s leads somewhere" % alias)
		check(not words.has(alias), "%s is not a command of its own" % alias)
