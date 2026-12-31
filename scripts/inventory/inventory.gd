class_name Inventory
extends RefCounted
## Slot-based storage. Holds rules only: it knows nothing about UI, the player
## or files. Every operation either completes or leaves the contents untouched.

signal changed
## Food has gone bad in its slot.
signal spoiled(item: ItemDefinition, count: int)
## A tool that can be mended has only few uses left. Told once for each time.
signal nearly_broken(item: ItemDefinition)

const NO_SLOT := -1
const NEARLY_BROKEN := 0.15

## How fast tools wear out in here, set by the difficulty.
var wear_factor: float = 1.0

var _slots: Array[ItemStack] = []


func _init(slot_count: int = 24) -> void:
	_slots.resize(maxi(slot_count, 1))


func size() -> int:
	return _slots.size()


func stack_at(slot: int) -> ItemStack:
	return _slots[slot] if _is_valid(slot) else null


func is_empty() -> bool:
	return _slots.all(func(stack: ItemStack) -> bool: return stack == null)


## Counts what does for it as well, such as clean water for any water.
func count_of(id: StringName) -> int:
	var total := 0
	for stack in _slots:
		if stack != null and (stack.item.id == id or stack.item.counts_as == id):
			total += stack.count
	return total


func total_weight() -> float:
	var total := 0.0
	for stack in _slots:
		if stack != null:
			total += stack.weight()
	return total


## How many of this item would still fit.
func space_for(item: ItemDefinition) -> int:
	var space := 0
	for stack in _slots:
		if stack == null:
			space += item.max_stack
		elif stack.item == item and item.max_durability == 0:
			space += stack.free_space()
	return space


## Lets food grow older by lived minutes at ten degrees. See Spoiling for other air.
func age(minutes: float) -> void:
	if minutes <= 0.0:
		return
	var is_changed := false
	for i in _slots.size():
		var stack := _slots[i]
		if stack == null or not stack.item.can_spoil():
			continue
		var before := stack.freshness()
		if stack.age(minutes):
			_slots[i] = ItemStack.new(stack.item.spoils_into, stack.count)
			spoiled.emit(stack.item, stack.count)
			is_changed = true
		elif stack.freshness() != before:
			is_changed = true
	if is_changed:
		changed.emit()


## Adds as many as fit, topping up existing stacks first. Returns the leftover.
func add(item: ItemDefinition, amount: int, durability: int = -1, staleness: float = 0.0) -> int:
	if item == null or amount <= 0:
		return maxi(amount, 0)
	var left := amount
	if item.max_durability == 0:
		for stack in _slots:
			if left == 0:
				break
			if stack != null and stack.item == item:
				var moved := mini(left, stack.free_space())
				stack.put_on(moved, staleness)
				left -= moved
	for i in _slots.size():
		if left == 0:
			break
		if _slots[i] == null:
			var placed := mini(left, item.max_stack)
			_slots[i] = ItemStack.new(item, placed, durability, staleness)
			left -= placed
	if left != amount:
		changed.emit()
	return left


## Removes exactly this many, or nothing at all.
func remove(id: StringName, amount: int) -> bool:
	if amount <= 0 or count_of(id) < amount:
		return false
	# The thing itself goes first, what only stands in for it last.
	var left := _remove_where(amount, func(item: ItemDefinition) -> bool: return item.id == id)
	if left > 0:
		_remove_where(left, func(item: ItemDefinition) -> bool: return item.counts_as == id)
	changed.emit()
	return true


## Returns how many are still to be taken.
func _remove_where(amount: int, fits: Callable) -> int:
	var left := amount
	# Take from the end so the quick bar is emptied last.
	for i in range(_slots.size() - 1, -1, -1):
		var stack := _slots[i]
		if left == 0:
			break
		if stack == null or not fits.call(stack.item):
			continue
		var taken := mini(left, stack.count)
		stack.count -= taken
		left -= taken
		if stack.count == 0:
			_slots[i] = null
	return left


## Swaps ingredients for results in one step. If anything is missing or the
## results would not fit, nothing changes. Both map ItemDefinition to amount.
func exchange(ingredients: Dictionary, results: Dictionary) -> bool:
	for amount: int in ingredients.values() + results.values():
		if amount <= 0:
			return false
	var trial := duplicate_inventory()
	for item: ItemDefinition in ingredients:
		if not trial.remove(item.id, ingredients[item]):
			return false
	for item: ItemDefinition in results:
		if trial.add(item, results[item]) != 0:
			return false
	_slots = trial._slots
	changed.emit()
	return true


## Whether all of this would fit at once. Maps ItemDefinition to amount.
func has_room_for(items: Dictionary) -> bool:
	var trial := duplicate_inventory()
	for item: ItemDefinition in items:
		if trial.add(item, items[item]) != 0:
			return false
	return true


## Puts one stack into a certain empty slot.
func put(slot: int, stack: ItemStack) -> bool:
	if stack == null or not _is_valid(slot) or _slots[slot] != null:
		return false
	_slots[slot] = stack
	changed.emit()
	return true


## Takes up to `amount` out of a slot and hands it over. -1 takes everything.
func take(slot: int, amount: int = -1) -> ItemStack:
	var stack := stack_at(slot)
	if stack == null or amount == 0 or amount < -1:
		return null
	var taken := stack.count if amount == -1 else mini(amount, stack.count)
	var result := ItemStack.new(stack.item, taken, stack.durability, stack.staleness)
	stack.count -= taken
	if stack.count == 0:
		_slots[slot] = null
	changed.emit()
	return result


## Drag and drop: merges matching stacks, otherwise swaps the two slots.
func move(from: int, to: int) -> bool:
	if from == to or not _is_valid(from) or not _is_valid(to) or _slots[from] == null:
		return false
	var source := _slots[from]
	var target := _slots[to]
	if source.can_merge_with(target) and target.free_space() > 0:
		var moved := mini(source.count, target.free_space())
		target.put_on(moved, source.staleness)
		source.count -= moved
		if source.count == 0:
			_slots[from] = null
	else:
		_slots[from] = target
		_slots[to] = source
	changed.emit()
	return true


## Like `move`, but into a slot of another inventory.
func move_to(from: int, other: Inventory, to: int) -> bool:
	if other == self or not _is_valid(from) or not other._is_valid(to) or _slots[from] == null:
		return false
	var source := _slots[from]
	var target := other._slots[to]
	if source.can_merge_with(target) and target.free_space() > 0:
		var moved := mini(source.count, target.free_space())
		target.put_on(moved, source.staleness)
		source.count -= moved
		if source.count == 0:
			_slots[from] = null
	else:
		_slots[from] = target
		other._slots[to] = source
	changed.emit()
	other.changed.emit()
	return true


## Hands over as many as fit, wherever there is room. Returns how many went.
func send_to(from: int, other: Inventory, amount: int) -> int:
	var stack := stack_at(from)
	if stack == null or other == self or amount <= 0:
		return 0
	var wanted := mini(amount, stack.count)
	var moved := wanted - other.add(stack.item, wanted, stack.durability, stack.staleness)
	if moved > 0:
		take(from, moved)
	return moved


## Moves part of a stack to an empty slot (the first free one by default).
func split(from: int, amount: int, to: int = NO_SLOT) -> bool:
	var stack := stack_at(from)
	if stack == null or amount <= 0 or amount >= stack.count:
		return false
	var target := to if to != NO_SLOT else _slots.find(null)
	if not _is_valid(target) or _slots[target] != null:
		return false
	stack.count -= amount
	_slots[target] = ItemStack.new(stack.item, amount, stack.durability, stack.staleness)
	changed.emit()
	return true


## Merges and orders everything from `first_slot` on, so a quick bar can be kept.
func sort_from(first_slot: int = 0) -> void:
	var start := clampi(first_slot, 0, _slots.size())
	var loose: Array[ItemStack] = []
	for i in range(start, _slots.size()):
		if _slots[i] != null:
			loose.append(_slots[i])
			_slots[i] = null
	loose.sort_custom(_sort_before)
	var next := start
	for stack in loose:
		if next > start and stack.can_merge_with(_slots[next - 1]):
			var previous := _slots[next - 1]
			var moved := mini(stack.count, previous.free_space())
			previous.put_on(moved, stack.staleness)
			stack.count -= moved
		if stack.count > 0:
			_slots[next] = stack
			next += 1
	changed.emit()


## Wears a tool down. Returns true when this use broke it.
func wear(slot: int, amount: int) -> bool:
	var stack := stack_at(slot)
	if stack == null or stack.durability < 0 or amount <= 0:
		return false
	stack.durability -= amount
	var broke := stack.durability <= 0
	if broke:
		_slots[slot] = null
	changed.emit()
	return broke


## Gives a tool uses back, never more than it had when it was new.
func mend(slot: int, uses: int) -> void:
	var stack := stack_at(slot)
	if stack != null and stack.durability >= 0:
		stack.durability = clampi(uses, stack.durability, stack.item.max_durability)
		changed.emit()


## Wear from work. The difficulty decides how much of it counts: a half means that every
## second blow does nothing to the tool.
func wear_tool(slot: int, amount: int) -> bool:
	var share := amount * wear_factor
	var whole := floori(share)
	var stack := stack_at(slot)
	var before := stack.durability if stack != null else -1
	if wear(slot, whole + int(randf() < share - whole)):
		return true
	if stack != null and not stack.item.mends_with.is_empty():
		var limit := stack.item.max_durability * NEARLY_BROKEN
		if before > limit and stack.durability <= limit:
			nearly_broken.emit(stack.item)
	return false


## The strongest tool with this tag, or NO_SLOT.
func find_tool(tag: StringName) -> int:
	var best := NO_SLOT
	for i in _slots.size():
		var stack := _slots[i]
		if stack != null and stack.item.tool_tag == tag \
				and (best == NO_SLOT or stack.item.tool_power > _slots[best].item.tool_power):
			best = i
	return best


func duplicate_inventory() -> Inventory:
	var copy := Inventory.new(_slots.size())
	for i in _slots.size():
		if _slots[i] != null:
			copy._slots[i] = _slots[i].duplicate_stack()
	return copy


func to_data() -> Array:
	var data := []
	for i in _slots.size():
		if _slots[i] != null:
			var entry := _slots[i].to_data()
			entry["slot"] = i
			data.append(entry)
	return data


## Replaces the contents with saved data. Entries that make no sense are left
## out and described in the returned list, so one bad entry never loses the rest.
func load_data(data: Array, catalogue: ItemCatalogue) -> PackedStringArray:
	var problems: PackedStringArray = []
	_slots.fill(null)
	for entry: Variant in data:
		if not entry is Dictionary:
			problems.append("an entry is not readable")
			continue
		var id := Saved.name(entry, "item")
		var slot := Saved.whole(entry, "slot", NO_SLOT)
		var count := Saved.whole(entry, "count")
		var item := catalogue.find(id)
		if item == null:
			problems.append("unknown item '%s'" % id)
		elif not _is_valid(slot) or _slots[slot] != null:
			problems.append("%s is in an unusable slot (%d)" % [id, slot])
		elif count < 1 or (item.max_durability > 0 and not item.wears_thin() and Saved.whole(entry, "durability", 1) < 1):
			problems.append("%s has an impossible amount or wear" % id)
		else:
			_slots[slot] = ItemStack.new(item, mini(count, item.max_stack), Saved.whole(entry, "durability", -1), ItemStack.staleness_in(entry))
			if count > item.max_stack:
				problems.append("%s was over its stack limit" % id)
	changed.emit()
	return problems


func _is_valid(slot: int) -> bool:
	return slot >= 0 and slot < _slots.size()


static func _sort_before(a: ItemStack, b: ItemStack) -> bool:
	if a.item.category != b.item.category:
		return a.item.category > b.item.category
	if a.item != b.item:
		return a.item.display_name.naturalnocasecmp_to(b.item.display_name) < 0
	return a.count > b.count if a.count != b.count else a.durability > b.durability
