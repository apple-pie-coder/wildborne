class_name ItemStack
extends RefCounted
## A number of identical items in one slot.

var item: ItemDefinition
var count: int
## Remaining uses, or -1 when the item does not wear out.
var durability: int = -1


func _init(p_item: ItemDefinition, p_count: int = 1, p_durability: int = -1) -> void:
	item = p_item
	count = p_count
	if item.max_durability > 0:
		durability = item.max_durability if p_durability < 0 else mini(p_durability, item.max_durability)


func can_merge_with(other: ItemStack) -> bool:
	return other != null and other.item == item and item.max_durability == 0


func free_space() -> int:
	return item.max_stack - count


func weight() -> float:
	return item.weight_kg * count


func duplicate_stack() -> ItemStack:
	return ItemStack.new(item, count, durability)


func to_data() -> Dictionary:
	var data := {"item": String(item.id), "count": count}
	if durability >= 0:
		data["durability"] = durability
	return data
