class_name PickupField
extends Node3D
## All items lying in the world.

var world: GameWorld
var buildings: BuildingField


func drop(stack: ItemStack, at: Vector3, turn: float = 0.0) -> ItemPickup:
	var pickup := ItemPickup.new()
	add_child(pickup)
	pickup.setup(stack)
	pickup.global_position = _resting_place(at, stack.item.sinks)
	pickup.rotation.y = turn
	return pickup


## Leaves something sticking where it hit.
func stick(stack: ItemStack, pose: Transform3D) -> ItemPickup:
	var pickup := ItemPickup.new()
	add_child(pickup)
	pickup.stick(stack, pose)
	return pickup


## Any amount, in as many stacks as it takes.
func drop_all(item: ItemDefinition, amount: int, at: Vector3, durability: int = -1, staleness: float = 0.0) -> void:
	var left := amount
	while left > 0:
		var piece := mini(left, item.max_stack)
		drop(ItemStack.new(item, piece, durability, staleness), at + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4)), randf() * TAU)
		left -= piece


## Lets things fall whose floor was taken away, and lifts those that were built over.
func settle_around(at: Vector3, reach: float, lift: float = 0.0) -> void:
	for pickup in near(at, reach):
		if pickup.is_stuck:
			pickup.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		pickup.global_position = _resting_place(pickup.global_position + Vector3.UP * lift, pickup.stack.item.sinks)


## Ice melts, and what lay on it lies in the water then.
func settle_on_water() -> void:
	for pickup in all():
		var at := pickup.global_position
		if not pickup.is_stuck and world.water_depth_around(at) > 0.0:
			pickup.global_position = _resting_place(at, pickup.stack.item.sinks)


func _resting_place(at: Vector3, sinks: bool) -> Vector3:
	var bottom := buildings.ground_at(at)
	if not world.ice.is_open(at.x, at.z):
		return Vector3(at.x, maxf(bottom, world.water_level_around(at) + Ice.TOP), at.z)
	return Vector3(at.x, bottom if sinks else maxf(bottom, world.water_level_around(at) - 0.02), at.z)


func near(at: Vector3, reach: float) -> Array[ItemPickup]:
	var found: Array[ItemPickup] = []
	for child in get_children():
		var pickup := child as ItemPickup
		if pickup != null and not pickup.is_queued_for_deletion() \
				and pickup.global_position.distance_squared_to(at) < reach * reach:
			found.append(pickup)
	return found


func all() -> Array[ItemPickup]:
	var found: Array[ItemPickup] = []
	for child in get_children():
		if child is ItemPickup and not child.is_queued_for_deletion():
			found.append(child as ItemPickup)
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
		var place: Variant = Saved.point(entry.get("at")) if entry is Dictionary else null
		if place == null:
			continue
		var item := catalogue.find(Saved.name(entry, "item"))
		var count := Saved.whole(entry, "count")
		if item != null and count > 0:
			var stack := ItemStack.new(item, mini(count, item.max_stack), Saved.whole(entry, "durability", -1), ItemStack.staleness_in(entry))
			var at: Vector3 = place
			var pose := Saved.numbers(entry.get("pose"), 4)
			if not pose.is_empty() and Quaternion(pose[0], pose[1], pose[2], pose[3]).length() > 0.5:
				stick(stack, Transform3D(Basis(Quaternion(pose[0], pose[1], pose[2], pose[3]).normalized()), at))
			else:
				drop(stack, at, Saved.number(entry, "turn"))
