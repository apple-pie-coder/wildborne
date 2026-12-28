class_name StationState
extends RefCounted
## A station as numbers: fuel, fire, work and what lies ready. Needs no scene, so it
## can be tested directly and moved on by hours at once.

signal changed

const TINDER := &"plant_fibre"

var definition: StationDefinition
var queue: CraftingQueue
var output: Inventory
## What the player put in, for chests and baskets. Null when it holds nothing.
var storage: Inventory
var is_lit: bool = false
var fuel_minutes: float = 0.0
## What was laid on, the oldest first.
var pile: Array[StringName] = []


func _init(p_definition: StationDefinition, book: RecipeBook) -> void:
	definition = p_definition
	queue = CraftingQueue.new(book)
	output = Inventory.new(definition.output_slots)
	if definition.storage_slots > 0:
		storage = Inventory.new(definition.storage_slots)
		storage.changed.connect(changed.emit)
	queue.changed.connect(changed.emit)
	output.changed.connect(changed.emit)


## Work only goes on while the fire burns.
func advance(minutes: float) -> void:
	var working := minutes
	if definition.burns:
		if not is_lit:
			return
		working = minf(minutes, fuel_minutes)
		fuel_minutes -= working
	queue.advance(working, output, output)
	if definition.burns and fuel_minutes <= 0.0:
		fuel_minutes = 0.0
		is_lit = false
		changed.emit()


## Takes one piece from the pack. Returns what is wrong, or nothing.
func add_fuel(id: StringName, from: Inventory, catalogue: ItemCatalogue) -> String:
	var item := catalogue.find(id)
	if item == null or item.fuel_minutes <= 0.0 or not definition.burns:
		return "That does not burn"
	if fuel_minutes + item.fuel_minutes > definition.most_fuel_minutes:
		return "The fire holds no more"
	if not from.remove(id, 1):
		return "You have none left"
	pile = unburnt(catalogue)
	pile.reverse()
	pile.append(id)
	fuel_minutes += item.fuel_minutes
	changed.emit()
	return ""


## Lights the fire with a torch from the pack, or uses up some tinder.
func kindle(from: Inventory) -> String:
	if fuel_minutes <= 0.0:
		return "There is nothing to burn yet"
	if from.find_tool(&"torch") == Inventory.NO_SLOT and not from.remove(TINDER, 1):
		return "You need plant fibre as tinder"
	light()
	return ""


func light() -> bool:
	if not definition.burns or is_lit or fuel_minutes <= 0.0:
		return false
	is_lit = true
	changed.emit()
	return true


func put_out() -> void:
	is_lit = false
	changed.emit()


## Moves what is ready into the pack, as much as fits. Returns item to amount.
func collect(into: Inventory) -> Dictionary[ItemDefinition, int]:
	var taken: Dictionary[ItemDefinition, int] = {}
	for slot in output.size():
		var stack := output.stack_at(slot)
		if stack == null:
			continue
		var left := into.add(stack.item, stack.count, stack.durability)
		var moved := stack.count - left
		if moved > 0:
			taken[stack.item] = taken.get(stack.item, 0) + moved
			output.take(slot, moved)
	return taken


## Whether it can be taken apart without losing anything.
func is_empty() -> bool:
	return not is_lit and queue.jobs.is_empty() and output.is_empty() and (storage == null or storage.is_empty())


func is_busy() -> bool:
	return not queue.jobs.is_empty() or not output.is_empty()


## Pieces of wood the fire has not reached yet. The oldest burn first.
func unburnt(catalogue: ItemCatalogue) -> Array[StringName]:
	var pieces: Array[StringName] = []
	var worth := 0.0
	for i in range(pile.size() - 1, -1, -1):
		worth += catalogue.find(pile[i]).fuel_minutes
		if worth > fuel_minutes + 0.001:
			break
		pieces.append(pile[i])
	return pieces


func to_data() -> Dictionary:
	var data := {"kind": String(definition.id), "queue": queue.to_data(), "output": output.to_data()}
	if definition.burns:
		data["lit"] = is_lit
		data["fuel"] = fuel_minutes
		data["pile"] = pile.map(func(id: StringName) -> String: return String(id))
	if storage != null:
		data["storage"] = storage.to_data()
	return data


## Returns stacks that have no place any more.
func load_data(data: Dictionary, catalogue: ItemCatalogue) -> Array[ItemStack]:
	fuel_minutes = clampf(float(data.get("fuel", 0.0)), 0.0, definition.most_fuel_minutes)
	is_lit = bool(data.get("lit", false)) and fuel_minutes > 0.0
	pile.clear()
	if data.get("pile") is Array:
		for id: Variant in data["pile"]:
			if catalogue.has(StringName(str(id))):
				pile.append(StringName(str(id)))
	var ready: Variant = data.get("output")
	output.load_data(ready if ready is Array else [], catalogue)
	var kept: Variant = data.get("storage")
	if storage != null:
		storage.load_data(kept if kept is Array else [], catalogue)
	return queue.load_data(data.get("queue"))
