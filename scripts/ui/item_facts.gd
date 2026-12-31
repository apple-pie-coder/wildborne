class_name ItemFacts
extends RefCounted
## Puts what an item does into a few words.


## `worth` is how much of it something worn still does.
static func effects(item: ItemDefinition, worth: float = 1.0) -> String:
	var facts: PackedStringArray = []
	for effect: Array in [["Health", item.restores_health - item.harms_health], ["Hunger", item.restores_hunger], ["Thirst", item.restores_thirst], ["Warmth", item.restores_warmth], ["Stamina", item.restores_stamina]]:
		if effect[1] != 0.0:
			facts.append("%+d %s" % [effect[1], effect[0]])
	if item.taints > 0.0:
		facts.append("Not clean" if item.use_sound == &"drink" else "Raw, upsets the stomach")
	for remedy: Array in [[1, "Stops bleeding"], [2, "Cures infection"], [4, "Supports a sprained ankle"]]:
		if item.treats & remedy[0] != 0:
			facts.append(remedy[1])
	if item.settles_hours > 0.0:
		facts.append("Settles the stomach")
	if item.insulation_c > 0.0:
		facts.append("Keeps out %d °C of cold" % roundi(item.insulation_c * worth))
	if item.rain_cover > 0.0:
		facts.append("Keeps off %d %% of the rain" % roundi(item.rain_cover * worth * 100.0))
	if item.sure_footed > 0.0:
		facts.append("Snow slows you %d %% less" % roundi(item.sure_footed * worth * 100.0))
	if item.work_ease > 0.0:
		facts.append("Work takes %d %% less effort" % roundi(item.work_ease * worth * 100.0))
	if item.sheds_rain and item.light_range > 0.0:
		facts.append("Rain cannot put it out")
	facts.append_array(in_a_fight(item, worth))
	if item.carry_bonus_kg > 0.0:
		facts.append("Carry %d kg more" % roundi(item.carry_bonus_kg * worth))
	if item.max_durability > 0 and item.is_consumable():
		facts.append("%d drinks" % item.max_durability)
	elif item.wears_thin():
		if worth == 1.0:
			facts.append("Lasts about %d days" % roundi(item.max_durability / 16.0))
	elif item.max_durability > 0:
		facts.append("Burns %d h" % roundi(item.max_durability / 60.0) if item.light_range > 0.0 else "%d uses" % item.max_durability)
	return _in_line(facts)


static func in_a_fight(item: ItemDefinition, worth: float = 1.0) -> PackedStringArray:
	var facts: PackedStringArray = []
	if item.damage > 0.0 and item.category == ItemDefinition.Category.WEAPON:
		facts.append("Strikes with %d" % roundi(item.damage))
	if item.guard > 0.0:
		facts.append("Blocks %d %% of a bite" % roundi(item.guard * 100.0))
	if item.spikes > 0.0:
		facts.append("Hurts what charges into it")
	if item.armour > 0.0:
		facts.append("Keeps off %d %% of every bite" % roundi(item.armour * worth * 100.0))
	return facts


## A number and its sign stay on one line.
static func _in_line(facts: PackedStringArray) -> String:
	return " · ".join(facts).replace(" %", "\u00a0%")


## What the button does with it while it is in the hand, or nothing when there is nothing to say.
static func how_to_use(item: ItemDefinition, gamepad: bool) -> String:
	var use := InputActions.prompt(&"use_item", gamepad)
	if item.tool_tag == PlayerBuilder.TOOL:
		return "%s: choose what to build" % InputActions.prompt(&"build_menu", gamepad)
	if PlayerAngler.handles(item):
		return "%s at the water: cast. Again when the float goes under" % use
	if item.shoots != &"":
		return InputActions.fill("{Hold} %s to aim, {let go} to shoot", gamepad) % use
	if PlayerWeapons.handles(item):
		return InputActions.fill("%s to aim, {let go} to throw. Close to an animal it thrusts" if Settings.read(&"switch_work") else "%s: thrust. Hold it to aim, let go to throw", gamepad) % use
	if item.tool_tag == PlayerSailor.TOOL:
		return "Go aboard a raft and press %s" % InputActions.prompt(&"interact", gamepad)
	if item.places != null and item.places.floats:
		return "%s at the edge of the water: launch it" % use
	if item.places != null and item.places.spans_water:
		return "%s at deep water: hang it out. From the shore, a jetty or a raft" % use
	if item.places != null:
		return ("%s: hang it on the wall you look at" if item.places.hangs_on_wall else ("%s: set it up. Near a wall it moves against it" if item.places.backs_to_wall else "%s: set it up")) % use
	if item.is_clothing():
		return "%s: put it on" % use
	if item.fills_into != &"" and not item.is_consumable():
		return "%s at the water: fill it" % InputActions.prompt(&"interact", gamepad)
	if item.is_consumable():
		return "%s: %s" % [use, "use it" if item.category == ItemDefinition.Category.MEDICAL else ("drink it" if item.use_sound == &"drink" else "eat it")]
	return ""


## How worn a garment is, in words and in numbers.
static func condition(stack: ItemStack) -> String:
	var left := stack.soundness()
	var word := "In rags" if stack.durability == 0 else ("Threadbare" if left < ItemStack.SOUND_FROM * 0.5 else ("Worn thin" if left < ItemStack.SOUND_FROM else ("Worn" if left < 0.85 else "As good as new")))
	return "%s (%d %%)" % [word, roundi(left * 100.0)]


static func of_stack(stack: ItemStack) -> String:
	var facts: PackedStringArray = ["%.2f kg" % stack.weight()]
	if stack.item.fills_salt_into != &"":
		facts.append("Sea water boiled in it leaves salt")
	if stack.item.wears_thin():
		facts.append(condition(stack))
	elif stack.durability >= 0:
		var unit := "drinks" if stack.item.is_consumable() else "uses"
		facts.append("%d min of light left" % stack.durability if stack.item.light_range > 0.0 else "%d of %d %s left" % [stack.durability, stack.item.max_durability, unit])
	var rest := effects(stack.item, stack.worth()) if stack.durability < 0 or stack.item.wears_thin() else " · ".join(in_a_fight(stack.item))
	if stack.item.can_spoil():
		facts.append(Spoiling.describe(stack))
	if not rest.is_empty():
		facts.append(rest)
	return _in_line(facts)
