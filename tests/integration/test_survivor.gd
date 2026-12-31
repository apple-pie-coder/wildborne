extends GameTest
## The survivor as a person: looks that can be changed and are remembered, a voice, food that is
## seen in the hands, and clothes that wear out.


func after_each() -> void:
	Session.looks = Looks.new()
	await super()


func test_looks_are_changed_in_the_pause_menu_and_remembered() -> void:
	var ui := game.get_node("GameUI") as GameUI
	_wear(&"leather_jacket")
	player.select_slot(0)
	await seconds(0.2)
	ui.open(GameUI.Screen.LOOKS)
	await tree.process_frame
	check(ui._looks.visible and tree.paused, "time stands still in the meantime")
	ui._looks.choose(&"body", &"woman")
	ui._looks.choose(&"voice", &"low")
	check(ui._looks.has_changed(), "something is different")
	ui._looks._done.pressed.emit()
	await tree.process_frame
	equal(player.looks.body, &"woman", "she is the survivor now")
	equal(player.animator.figure.body.id, &"woman", "and can be seen")
	check(player.animator._held_model != null and player.animator.figure._worn.has(&"LeatherJacket"), "she holds and wears the same")
	ui.open(GameUI.Screen.NONE)
	await seconds(0.3)
	check(player.animator.figure.player.is_playing(), "and she moves")
	equal(game.save_game(), "", "saved")
	var chosen := player.looks.copy()
	await end_game()
	Session.looks = Looks.new()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	check(player.looks.is_same_as(chosen), "the same person is there again: %s" % [player.looks.to_data()])


func test_the_voice_answers_what_happens() -> void:
	var heard: Array[StringName] = []
	Sounds.heard.connect(func(sound: StringName, _at: Vector3, _has_place: bool) -> void:
		if sound.begins_with("voice_"):
			heard.append(sound))
	for body: StringName in [&"man", &"woman"]:
		for kind in Voice.RANKS:
			# Nobody of the men whose voices are used hums over a meal.
			check(not Sounds.variants(StringName("%s_%s" % [body, kind])).is_empty() or (body == &"man" and kind == &"enjoy"), "%s has a sound for %s" % [body, kind])
	player.survival.stamina = 5.0
	check(await wait_until(func() -> bool: return &"voice_pant" in heard, 3.0), "out of breath")
	check(player.voice.say(&"hurt"), "pain comes before breath")
	check(not player.voice.say(&"enjoy"), "and nothing small cuts it short")
	await seconds(0.15)
	check(player.animator.figure.mouth_open > 0.1, "the mouth moves with it")
	player.voice.stop()
	heard.clear()
	player.looks.voice = &""
	check(not player.voice.say(&"hurt") and heard.is_empty(), "nobody has to have a voice")


func test_food_and_drink_are_seen_in_the_hands() -> void:
	for wanted: Array in [[&"bean_stew", MealView.Way.SPOON, 40.0], [&"wild_berries", MealView.Way.BITE, 60.0], [&"waterskin_clean", MealView.Way.SIP, 40.0], [&"bandage", MealView.Way.TEND, 90.0]]:
		if not Session.catalogue.has(wanted[0]):
			check(false, "there is an item called %s" % wanted[0])
			continue
		player.survival.hunger = 30.0
		player.survival.thirst = 30.0
		player.survival.health = 50.0
		if wanted[1] == MealView.Way.TEND:
			player.survival.hurt(Injury.Kind.WOUND)
		var item := Session.catalogue.find(wanted[0])
		player.inventory.add(item, 1)
		var slot := range(player.inventory.size()).filter(func(i: int) -> bool: return player.inventory.stack_at(i) != null and player.inventory.stack_at(i).item == item)[0] as int
		check(player.actions.use_slot(slot), "%s: begins" % item.id)
		await seconds(0.7)
		var meal := player.animator._meal
		check(meal != null and meal.visible and meal.way == wanted[1], "%s: is in the hands" % item.id)
		check(await wait_until(func() -> bool: return not player.actions.is_busy(), 4.0), "%s: ends" % item.id)
		await seconds(0.1)
		check(player.animator._meal == null, "%s: put away" % item.id)


func test_clothes_wear_out_on_the_body() -> void:
	var said: Array[String] = []
	game.notified.connect(func(text: String) -> void: said.append(text))
	_wear(&"leather_jacket")
	var jacket := player.equipment.worn_at(ItemDefinition.WearSlot.BODY)
	var fresh := jacket.durability
	await seconds(1.0)
	var worn := player.equipment._due.get(ItemDefinition.WearSlot.BODY, 0.0) as float
	check(worn > 0.0 and worn < 0.05, "every second wears it a little: %.4f h" % worn)
	player.equipment.pass_time(20.0, SurvivalState.Exertion.WALKING, 0.0, player.survival.rules.clothes_factor)
	check(jacket.durability < fresh and jacket.durability > fresh - 30, "and so does a day: %d of %d" % [jacket.durability, fresh])
	player.equipment.wear_down(ItemDefinition.WearSlot.BODY, jacket.item.max_durability * 0.7)
	await seconds(0.1)
	var mesh := player.animator.figure._worn[&"LeatherJacket"][0] as MeshInstance3D
	check(mesh.get_surface_override_material(0) is ShaderMaterial, "it shows")
	check(said.any(func(text: String) -> bool: return "wears thin" in text), "and is told: %s" % [said])
	var slot := PlayerActions.WORN + ItemDefinition.WearSlot.BODY
	check("leather" in player.actions.mending_problem(slot).to_lower(), "mending takes leather: %s" % player.actions.mending_problem(slot))
	player.inventory.add(Session.catalogue.find(&"leather"), 1)
	player.inventory.add(Session.catalogue.find(&"cord"), 1)
	equal(player.actions.mending_problem(slot), "", "with leather and cord it can be done")
	var before := jacket.durability
	check(player.actions.mend_slot(slot), "mending, while it is worn")
	check(await wait_until(func() -> bool: return jacket.durability > before, 4.0), "better")
	equal(player.inventory.count_of(&"leather"), 0, "the leather is in it")


func _wear(id: StringName) -> void:
	player.inventory.add(Session.catalogue.find(id), 1)
	for slot in player.inventory.size():
		var stack := player.inventory.stack_at(slot)
		if stack != null and stack.item.id == id:
			player.equipment.put_on(player.inventory, slot)
			return
