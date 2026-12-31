class_name Equipment
extends RefCounted
## What is worn on the body: one thing per place.

signal changed
## Something is a little more worn, or was mended.
signal condition_changed
## Something is so worn that it does less than it did, and so worn that it is only rags.
signal worn_thin(item: ItemDefinition)
signal worn_out(item: ItemDefinition)

const SLOTS: Array[ItemDefinition.WearSlot] = [ItemDefinition.WearSlot.HEAD, ItemDefinition.WearSlot.BODY, ItemDefinition.WearSlot.HANDS, ItemDefinition.WearSlot.FEET, ItemDefinition.WearSlot.BACK, ItemDefinition.WearSlot.ARM]
const SLOT_NAMES: Dictionary[ItemDefinition.WearSlot, String] = {
	ItemDefinition.WearSlot.HEAD: "Head", ItemDefinition.WearSlot.BODY: "Body", ItemDefinition.WearSlot.BACK: "Back",
	ItemDefinition.WearSlot.HANDS: "Hands", ItemDefinition.WearSlot.FEET: "Feet", ItemDefinition.WearSlot.ARM: "Arm",
}

const LEAST_HARM := 0.4
## How much faster clothes wear in rain, in the water and with effort, and how much slower at
## rest and asleep.
const IN_RAIN := 1.6
const IN_WATER := 2.2
const ASLEEP := 0.12
const PACES: Dictionary[SurvivalState.Exertion, float] = {
	SurvivalState.Exertion.RESTING: 0.7, SurvivalState.Exertion.WALKING: 1.0, SurvivalState.Exertion.RUNNING: 1.3, SurvivalState.Exertion.SPRINTING: 1.6, SurvivalState.Exertion.SWIMMING: IN_WATER, SurvivalState.Exertion.SLEEPING: ASLEEP, SurvivalState.Exertion.DIVING: IN_WATER,
}
## Hours of wear for each point of harm that armour keeps off, and that anything else takes.
const HOURS_PER_HARM := 5.0
const TORN_PER_HARM := 0.35
## Hours of wear that one heavy blow with a tool costs gloves.
const HOURS_PER_BLOW := 0.15

var _worn: Dictionary[ItemDefinition.WearSlot, ItemStack] = {}
## Parts of an hour that are not taken off yet.
var _due: Dictionary[ItemDefinition.WearSlot, float] = {}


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
	return _sum(func(stack: ItemStack) -> float: return stack.item.insulation_c * stack.worth())


## Share of the rain that still gets through.
func rain_share() -> float:
	var through := 1.0
	for stack: ItemStack in _worn.values():
		through *= 1.0 - stack.item.rain_cover * stack.worth()
	return through


## Share of a bite that still gets through. However much is worn, something always does.
func harm_share() -> float:
	var through := 1.0
	for stack: ItemStack in _worn.values():
		through *= 1.0 - stack.item.armour * stack.worth()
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


## Clothes that are worn for some hours. `rain` is what falls on them, 0 to 1.
func pass_time(hours: float, exertion: SurvivalState.Exertion, rain: float, factor: float) -> void:
	var pace := PACES[exertion] * lerpf(1.0, IN_RAIN, clampf(rain, 0.0, 1.0))
	for place: ItemDefinition.WearSlot in _worn.keys():
		wear_down(place, hours * pace * factor)


## Teeth and tusks. What has armour takes most of it.
func take_blow(harm: float, factor: float) -> void:
	for place: ItemDefinition.WearSlot in _worn.keys():
		var kept_off := _worn[place].item.armour
		wear_down(place, harm * maxf(kept_off * HOURS_PER_HARM, TORN_PER_HARM if place != ItemDefinition.WearSlot.HEAD else 0.0) * factor)


## Takes some hours off what is worn there. Rags stay rags.
func wear_down(place: ItemDefinition.WearSlot, hours: float) -> void:
	var stack := worn_at(place)
	if stack == null or not stack.item.wears_thin() or hours <= 0.0:
		return
	_due[place] = _due.get(place, 0.0) + hours
	var whole := floori(_due[place])
	if whole < 1:
		return
	_due[place] -= whole
	var before := stack.durability
	stack.durability = maxi(before - whole, 0)
	if stack.durability == before:
		return
	var thin := stack.item.max_durability * ItemStack.SOUND_FROM
	if stack.durability == 0:
		worn_out.emit(stack.item)
	elif before >= thin and stack.durability < thin:
		worn_thin.emit(stack.item)
	condition_changed.emit()


## Gives something worn hours back.
func mend(place: ItemDefinition.WearSlot, uses: int) -> void:
	var stack := worn_at(place)
	if stack != null and stack.durability >= 0:
		stack.durability = clampi(uses, stack.durability, stack.item.max_durability)
		condition_changed.emit()


func carry_bonus_kg() -> float:
	return _sum(func(stack: ItemStack) -> float: return stack.item.carry_bonus_kg * stack.worth())


## Share of the effort that work still takes.
func effort_share() -> float:
	return 1.0 - _sum(func(stack: ItemStack) -> float: return stack.item.work_ease * stack.worth())


## Share by which snow still slows.
func snow_share() -> float:
	return 1.0 - _sum(func(stack: ItemStack) -> float: return stack.item.sure_footed * stack.worth())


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
