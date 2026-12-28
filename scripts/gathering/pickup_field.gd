class_name PickupField
extends Node3D
## All items lying in the world.

var world: GameWorld


func drop(stack: ItemStack, at: Vector3, turn: float = 0.0) -> ItemPickup:
	var pickup := ItemPickup.new()
	add_child(pickup)
	pickup.setup(stack)
	pickup.global_position = Vector3(at.x, maxf(world.height_at(at.x, at.z), world.water_level_at(at.x, at.z) - 0.02), at.z)
	pickup.rotation.y = turn
	return pickup


func near(at: Vector3, reach: float) -> Array[ItemPickup]:
	var found: Array[ItemPickup] = []
	for child in get_children():
		var pickup := child as ItemPickup
		if pickup != null and not pickup.is_queued_for_deletion() \
				and pickup.global_position.distance_squared_to(at) < reach * reach:
			found.append(pickup)
	return found


func to_data() -> Array:
	return get_children().filter(func(child: Node) -> bool: return not child.is_queued_for_deletion()) \
		.map(func(child: ItemPickup) -> Dictionary: return child.to_data())


func load_data(data: Variant, catalogue: ItemCatalogue) -> void:
	for child in get_children():
		child.queue_free()
	if not data is Array:
		return
	for entry: Variant in data:
		if not entry is Dictionary or not entry.get("at") is Array or (entry["at"] as Array).size() != 3:
			continue
		var item := catalogue.find(StringName(str(entry.get("item", ""))))
		var count := int(entry.get("count", 0))
		if item != null and count > 0:
			drop(ItemStack.new(item, mini(count, item.max_stack), int(entry.get("durability", -1))),
				Vector3(entry["at"][0], entry["at"][1], entry["at"][2]), float(entry.get("turn", 0.0)))
