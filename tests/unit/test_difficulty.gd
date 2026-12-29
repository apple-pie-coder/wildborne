extends TestCase
## Fine adjustments of the difficulty, and old saves without them.


func _hours(state: SurvivalState, hours: float, felt_c: float = 20.0, rain: float = 0.0) -> void:
	for i in int(hours * 10.0):
		state.advance_needs(0.1, SurvivalState.Exertion.RESTING, felt_c, rain, 0.1)


func _with(tuning: Dictionary[StringName, float], base: String = "settler") -> SurvivalRules:
	return Difficulty.applied(Session.rules_named(base), tuning)


func test_every_dial_changes_something_and_nothing_else_does() -> void:
	var usual := _with({})
	for dial in Difficulty.dials():
		check(dial.position_of(1.0) >= 0, "%s has a usual" % dial.id)
		var hardest: float = dial.choices[-1][1]
		var gentlest: float = dial.choices[0][1]
		for factor: float in [hardest, gentlest]:
			var rules := _with({dial.id: factor})
			var differs := false
			for property in rules.get_property_list():
				if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and rules.get(property["name"]) != usual.get(property["name"]):
					differs = true
			equal(differs, not is_equal_approx(factor, 1.0), "%s at %.2f" % [dial.id, factor])
	equal(Session.rules_named("settler").hunger_loss_per_hour, usual.hunger_loss_per_hour, "the file itself is never changed")
	near(_with({&"needs": 0.5}, "hardened").thirst_loss_per_hour, Session.rules_named("hardened").thirst_loss_per_hour * 0.5, "it goes on top of any difficulty")


func test_needs_and_cold_can_be_switched_off() -> void:
	var easy := SurvivalState.new(_with({&"needs": 0.0, &"sleep": 0.0, &"cold": 0.0}))
	var usual := SurvivalState.new(_with({}))
	for state: SurvivalState in [easy, usual]:
		_hours(state, 8.0, -15.0, 1.0)
	equal([easy.hunger, easy.thirst, easy.rest, easy.health], [100.0, 100.0, 100.0, 100.0], "nothing is needed")
	check(easy.warmth > 99.0, "and nobody freezes")
	check(usual.hunger < 95.0 and usual.thirst < 95.0 and usual.warmth < 60.0, "otherwise it is hard")


func test_tools_last_as_long_as_the_dial_says() -> void:
	for case: Array in [[0.0, 0, 0], [1.0, 400, 0], [0.5, 200, 60], [2.0, 800, 0]]:
		var bag := Inventory.new(1)
		var axe := ItemDefinition.new()
		axe.id = &"axe"
		axe.max_durability = 1000
		bag.add(axe, 1)
		bag.wear_factor = case[0]
		for i in 400:
			bag.wear_tool(0, 1)
		near(1000 - bag.stack_at(0).durability, case[1], "at %.1f" % case[0], case[2])


func test_files_can_say_anything() -> void:
	equal(Difficulty.clean({"needs": 0.5, "cold": 7.0, "luck": 2.0, "harm": "x", "wear": 1.0, "sleep": NAN}), {&"needs": 0.5} as Dictionary[StringName, float], "only what makes sense")
	for wrong: Variant in [null, [], "x", 3]:
		equal(Difficulty.clean(wrong).size(), 0, "%s" % [wrong])
	equal(Difficulty.describe({&"needs": 0.5, &"hunters": 0.0}), "Hunger and thirst: half · Wolves and boars: never attack", "in words")
	equal(Difficulty.describe({}), "", "nothing to say")


func test_version_8_gets_no_adjustments() -> void:
	var store := SaveStore.new("user://test_version_8")
	DirAccess.make_dir_recursive_absolute("user://test_version_8")
	DirAccess.copy_absolute("res://tests/fixtures/version_8.save", store.slot_path(1))
	var payload: Dictionary = store.read(1)["payload"]
	equal([payload["world"]["tuning"], payload["world"]["rules"]], [{}, "hardened"], "as hard as before")
	equal([payload["world"]["stations"].size(), payload["player"]["skills"].size()], [3, 2], "the rest is untouched")
	store.delete(1)
