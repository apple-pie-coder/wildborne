class_name HarvestRules
extends RefCounted
## Decides whether something can be harvested and what it gives. No scene needed.


## Returns {"allowed", "slot", "power", "reason"}. The held tool is preferred,
## otherwise the best one in the pack is taken out.
static func check(definition: ResourceDefinition, inventory: Inventory, held_slot: int) -> Dictionary:
	if not definition.is_harvestable():
		return {"allowed": false, "slot": Inventory.NO_SLOT, "power": 0.0, "reason": ""}
	if definition.required_tool == &"":
		return {"allowed": true, "slot": Inventory.NO_SLOT, "power": 1.0, "reason": ""}
	var held := inventory.stack_at(held_slot)
	var slot := held_slot if held != null and held.item.tool_tag == definition.required_tool \
		else inventory.find_tool(definition.required_tool)
	if slot == Inventory.NO_SLOT:
		return {"allowed": false, "slot": slot, "power": 0.0, "reason": "Needs an %s" % definition.required_tool \
			if String(definition.required_tool)[0] in "aeiou" else "Needs a %s" % definition.required_tool}
	return {"allowed": true, "slot": slot, "power": inventory.stack_at(slot).item.tool_power, "reason": ""}


## The same resource on the same day always gives the same, so reloading a save
## does not reroll the result.
static func roll(definition: ResourceDefinition, id: StringName, world_seed: int, day: int) -> Dictionary[ItemDefinition, int]:
	var random := RandomNumberGenerator.new()
	random.seed = hash([world_seed, id, day, "yield"])
	var result: Dictionary[ItemDefinition, int] = {}
	for given in definition.yields:
		var amount := random.randi_range(given.minimum, given.maximum)
		if random.randf() < given.chance and amount > 0:
			result[given.item] = result.get(given.item, 0) + amount
	return result
