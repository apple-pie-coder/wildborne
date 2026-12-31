extends TestCase
## Clothes wear out slowly, do less when they are thin, and are never simply gone.

const NEW := 1.0


func test_everything_worn_wears_and_can_be_mended() -> void:
	for id in Session.catalogue.ids():
		var item := Session.catalogue.find(id)
		if not item.is_clothing():
			continue
		check(item.max_durability > 0 and not item.mends_with.is_empty(), "%s wears out and can be mended" % id)
		for need in item.mends_with:
			check(Session.catalogue.has(need), "%s: %s exists" % [id, need])


func test_hours_wear_clothes_down() -> void:
	var worn := _dressed([&"reed_cape", &"leather_jacket", &"pack_basket", &"hide_shield"])
	var cape := worn.worn_at(ItemDefinition.WearSlot.BODY)
	equal(cape.item.id, &"leather_jacket", "the last one put on is worn")
	var shield := worn.worn_at(ItemDefinition.WearSlot.ARM).durability
	var before := cape.durability
	for i in 400:
		worn.pass_time(0.25, SurvivalState.Exertion.WALKING, 0.0, NEW)
	equal(before - cape.durability, 100, "a hundred hours take a hundred")
	equal(worn.worn_at(ItemDefinition.WearSlot.ARM).durability, shield, "a shield on the back does not wear")
	var after := cape.durability
	worn.pass_time(100.0, SurvivalState.Exertion.WALKING, 1.0, NEW)
	near(after - cape.durability, 160.0, "rain wears faster", 1.0)
	after = cape.durability
	worn.pass_time(100.0, SurvivalState.Exertion.SLEEPING, 0.0, NEW)
	near(after - cape.durability, 12.0, "sleep hardly wears", 1.0)
	after = cape.durability
	worn.pass_time(100.0, SurvivalState.Exertion.SPRINTING, 1.0, 0.0)
	equal(cape.durability, after, "nothing wears when that is switched off")


func test_thin_clothes_do_less_and_rags_stay() -> void:
	var worn := _dressed([&"leather_jacket", &"pack_basket"])
	var told: Array[String] = []
	worn.worn_thin.connect(func(item: ItemDefinition) -> void: told.append("thin " + item.id))
	worn.worn_out.connect(func(item: ItemDefinition) -> void: told.append("out " + item.id))
	var warm := worn.insulation_c()
	var jacket := worn.worn_at(ItemDefinition.WearSlot.BODY)
	worn.wear_down(ItemDefinition.WearSlot.BODY, jacket.item.max_durability * 0.4)
	near(worn.insulation_c(), warm, "down to the half it is as warm as ever")
	worn.wear_down(ItemDefinition.WearSlot.BODY, jacket.item.max_durability * 0.35)
	check(worn.insulation_c() < warm * 0.8 and worn.insulation_c() > warm * 0.5, "thin leather warms less (%.1f of %.1f)" % [worn.insulation_c(), warm])
	worn.wear_down(ItemDefinition.WearSlot.BODY, jacket.item.max_durability * 3.0)
	worn.wear_down(ItemDefinition.WearSlot.BODY, 50.0)
	equal(jacket.durability, 0, "it is in rags")
	equal(worn.worn_at(ItemDefinition.WearSlot.BODY), jacket, "rags are still worn")
	near(worn.insulation_c(), warm * ItemStack.WORTH_AS_RAGS, "rags still warm a little")
	equal(told, ["thin leather_jacket", "out leather_jacket"] as Array[String], "both are told once")
	worn.mend(ItemDefinition.WearSlot.BODY, jacket.item.max_durability)
	near(worn.insulation_c(), warm, "mended it is as warm as before")


func test_bites_tear_what_stops_them() -> void:
	var worn := _dressed([&"bone_vest", &"leather_boots", &"reed_hat"])
	var vest := worn.worn_at(ItemDefinition.WearSlot.BODY).durability
	var boots := worn.worn_at(ItemDefinition.WearSlot.FEET).durability
	var share := worn.harm_share()
	worn.take_blow(15.0, NEW)
	var lost := vest - worn.worn_at(ItemDefinition.WearSlot.BODY).durability
	check(lost > (boots - worn.worn_at(ItemDefinition.WearSlot.FEET).durability) and lost < 60, "the vest takes most of it (%d hours)" % lost)
	worn.wear_down(ItemDefinition.WearSlot.BODY, 5000.0)
	check(worn.harm_share() > share, "a broken vest lets more through")


func test_rags_survive_saving() -> void:
	var worn := _dressed([&"leather_jacket"])
	worn.wear_down(ItemDefinition.WearSlot.BODY, 5000.0)
	var again := Equipment.new()
	equal(again.load_data(JSON.parse_string(JSON.stringify(worn.to_data())), Session.catalogue).size(), 0, "nothing is wrong with it")
	equal(again.worn_at(ItemDefinition.WearSlot.BODY).durability, 0, "rags stay rags")
	var pack := Inventory.new(10)
	check(worn.take_off(ItemDefinition.WearSlot.BODY, pack), "they go into the pack")
	var read := Inventory.new(10)
	equal(read.load_data(JSON.parse_string(JSON.stringify(pack.to_data())), Session.catalogue).size(), 0, "rags in the pack can be read")
	equal(read.count_of(&"leather_jacket"), 1, "and are still there")
	# Before clothes wore out, files said nothing about it.
	again.load_data([{"item": "leather_jacket", "count": 1}], Session.catalogue)
	near(again.worn_at(ItemDefinition.WearSlot.BODY).soundness(), 1.0, "old clothes are as good as new")


func test_words_say_how_worn_it_is() -> void:
	var stack := ItemStack.new(Session.catalogue.find(&"leather_jacket"))
	check("As good as new" in ItemFacts.of_stack(stack), "new: %s" % ItemFacts.of_stack(stack))
	stack.durability = 0
	check("In rags" in ItemFacts.of_stack(stack) and "3 °C" in ItemFacts.of_stack(stack), "rags: %s" % ItemFacts.of_stack(stack))
	check("Lasts about" in ItemFacts.effects(stack.item), "how long it lasts is told before it is made")


func _dressed(ids: Array[StringName]) -> Equipment:
	var pack := Inventory.new(10)
	var worn := Equipment.new()
	for id in ids:
		pack.add(Session.catalogue.find(id), 1)
		for slot in pack.size():
			if pack.stack_at(slot) != null and pack.stack_at(slot).item.id == id:
				worn.put_on(pack, slot)
				break
	return worn
