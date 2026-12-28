class_name ItemFacts
extends RefCounted
## Puts what an item does into a few words.


static func effects(item: ItemDefinition) -> String:
	var facts: PackedStringArray = []
	for effect: Array in [["Health", item.restores_health - item.harms_health], ["Hunger", item.restores_hunger], ["Thirst", item.restores_thirst], ["Warmth", item.restores_warmth], ["Stamina", item.restores_stamina]]:
		if effect[1] != 0.0:
			facts.append("%+d %s" % [effect[1], effect[0]])
	if item.insulation_c > 0.0:
		facts.append("Keeps out %d °C of cold" % roundi(item.insulation_c))
	if item.carry_bonus_kg > 0.0:
		facts.append("Carry %d kg more" % roundi(item.carry_bonus_kg))
	if item.max_durability > 0:
		facts.append("Burns %d h" % roundi(item.max_durability / 60.0) if item.light_range > 0.0 else "%d uses" % item.max_durability)
	return " · ".join(facts)


static func of_stack(stack: ItemStack) -> String:
	var facts: PackedStringArray = ["%.2f kg" % stack.weight()]
	if stack.durability >= 0:
		facts.append("%d min of light left" % stack.durability if stack.item.light_range > 0.0 else "%d of %d uses left" % [stack.durability, stack.item.max_durability])
	var rest := effects(stack.item) if stack.durability < 0 else ""
	if not rest.is_empty():
		facts.append(rest)
	return " · ".join(facts)
