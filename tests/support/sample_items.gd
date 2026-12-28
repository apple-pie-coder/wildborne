class_name SampleItems
extends RefCounted
## Small made-up items, so rule tests do not depend on game data.


static func make(id: StringName, stack: int = 10, weight: float = 0.5) -> ItemDefinition:
	var item := ItemDefinition.new()
	item.id = id
	item.display_name = String(id).capitalize()
	item.max_stack = stack
	item.weight_kg = weight
	return item


static func tool(id: StringName, tag: StringName, durability: int, power: float = 1.0) -> ItemDefinition:
	var item := make(id, 1, 1.0)
	item.category = ItemDefinition.Category.TOOL
	item.tool_tag = tag
	item.max_durability = durability
	item.tool_power = power
	return item
