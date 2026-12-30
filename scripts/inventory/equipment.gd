class_name Equipment
extends RefCounted
## What is worn on the body: one thing per place.

signal changed

const SLOTS: Array[ItemDefinition.WearSlot] = [ItemDefinition.WearSlot.HEAD, ItemDefinition.WearSlot.BODY, ItemDefinition.WearSlot.HANDS, ItemDefinition.WearSlot.FEET, ItemDefinition.WearSlot.BACK, ItemDefinition.WearSlot.ARM]
const SLOT_NAMES: Dictionary[ItemDefinition.WearSlot, String] = {
	ItemDefinition.WearSlot.HEAD: "Head", ItemDefinition.WearSlot.BODY: "Body", ItemDefinition.WearSlot.BACK: "Back",
	ItemDefinition.WearSlot.HANDS: "Hands", ItemDefinition.WearSlot.FEET: "Feet", ItemDefinition.WearSlot.ARM: "Arm",
}

const LEAST_HARM := 0.4

var _worn: Dictionary[ItemDefinition.WearSlot, ItemStack] = {}


func worn_at(place: ItemDefinition.WearSlot) -> ItemStack:
	return _worn.get(place)


## Puts on what lies in a slot of the pack. What was worn there goes into that slot.
func put_on(from: Inventory, slot: int) -> bool:
	var stack := from.stack_at(slot)
	if stack == null or not stack.item.is_clothing():
		return false
	var place := stack.item.wear_slot
	var before: ItemStack = _worn.get(place)
	_worn[place] = from.take(slot)
	if before != null:
		from.put(slot, before)
	changed.emit()
	return true


## Back into the pack, if there is a free slot.
func take_off(place: ItemDefinition.WearSlot, into: Inventory) -> bool:
	if not _worn.has(place):
		return false
	for slot in range(into.size() - 1, -1, -1):
		if into.stack_at(slot) == null:
			var stack := _worn[place]
			_worn.erase(place)
			into.put(slot, stack)
			changed.emit()
			return true
	return false


func total_weight() -> float:
	return _sum(func(stack: ItemStack) -> float: return stack.weight())


func insulation_c() -> float:
	return _sum(func(stack: ItemStack) -> float: return stack.item.insulation_c)


## Share of the rain that still gets through.
func rain_share() -> float:
	var through := 1.0
	for stack: ItemStack in _worn.values():
		through *= 1.0 - stack.item.rain_cover
	return through


## Share of a bite that still gets through. However much is worn, something always does.
func harm_share() -> float:
	var through := 1.0
	for stack: ItemStack in _worn.values():
		through *= 1.0 - stack.item.armour
	return maxf(through, LEAST_HARM)


## Something worn takes a blow. Returns whether it broke.
func wear(place: ItemDefinition.WearSlot, amount: int, factor: float = 1.0) -> bool:
	var stack := worn_at(place)
	if stack == null or stack.durability < 0:
		return false
	var share := amount * factor
	stack.durability -= floori(share) + int(randf() < share - floori(share))
	var broke := stack.durability <= 0
	if broke:
		_worn.erase(place)
	changed.emit()
	return broke


func carry_bonus_kg() -> float:
	return _sum(func(stack: ItemStack) -> float: return stack.item.carry_bonus_kg)


## Share of the effort that work still takes.
func effort_share() -> float:
	return 1.0 - _sum(func(stack: ItemStack) -> float: return stack.item.work_ease)


## Share by which snow still slows.
func snow_share() -> float:
	return 1.0 - _sum(func(stack: ItemStack) -> float: return stack.item.sure_footed)


func to_data() -> Array:
	return _worn.values().map(func(stack: ItemStack) -> Dictionary: return stack.to_data())


func load_data(data: Variant, catalogue: ItemCatalogue) -> PackedStringArray:
	var problems: PackedStringArray = []
	_worn.clear()
	if data is Array:
		for entry: Variant in data:
			var item := catalogue.find(Saved.name(entry, "item")) if entry is Dictionary else null
			if item == null or not item.is_clothing() or _worn.has(item.wear_slot):
				problems.append("something worn could not be read")
			else:
				_worn[item.wear_slot] = ItemStack.new(item, 1, Saved.whole(entry, "durability", -1))
	changed.emit()
	return problems


func _sum(value: Callable) -> float:
	var total := 0.0
	for stack: ItemStack in _worn.values():
		total += value.call(stack)
	return total
