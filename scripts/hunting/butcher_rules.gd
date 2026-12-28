class_name ButcherRules
extends RefCounted
## With what a dead animal can be cut up, and how fast. No scene needed.

## Tool tag to its share of the tool's power. The first one found in the pack is used.
const TOOLS: Dictionary[StringName, float] = {&"knife": 1.0, &"axe": 0.55}


## Returns {"allowed", "slot", "power", "reason"}. The held tool is preferred.
static func check(kind: SpeciesDefinition, inventory: Inventory, held_slot: int) -> Dictionary:
	if kind.butcher_work <= 0.0:
		return {"allowed": true, "slot": Inventory.NO_SLOT, "power": 1.0, "reason": ""}
	var held := inventory.stack_at(held_slot)
	var slot := held_slot if held != null and TOOLS.has(held.item.tool_tag) else Inventory.NO_SLOT
	for tag in TOOLS:
		if slot == Inventory.NO_SLOT:
			slot = inventory.find_tool(tag)
	if slot == Inventory.NO_SLOT:
		return {"allowed": false, "slot": slot, "power": 0.0, "reason": "Needs a knife or an axe"}
	var tool_item := inventory.stack_at(slot).item
	return {"allowed": true, "slot": slot, "power": tool_item.tool_power * TOOLS[tool_item.tool_tag], "reason": ""}
