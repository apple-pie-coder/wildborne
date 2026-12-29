class_name StationState
extends RefCounted
## A station as numbers: fuel, fire, work and what lies ready. Needs no scene, so it
## can be tested directly and moved on by hours at once.

signal changed

const TINDER := &"plant_fibre"
## Rain on a fire in the open: how fast it eats the wood, soaks it and puts it out.
const RAIN_BURNS := 1.5
const DAMP_PER_HOUR := 1.2
const DRY_PER_HOUR := 0.22
const FIRE_DRIES_PER_HOUR := 0.5
## Drinks that a downpour brings per minute.
const RAIN_FILLS := 0.2
## Wood wetter than this does not catch fire.
const TOO_DAMP := 0.55

var definition: StationDefinition
var queue: CraftingQueue
var output: Inventory
## What the player put in, for chests and baskets. Null when it holds nothing.
var storage: Inventory
## The soil and what grows in it. Null for everything but garden beds.
var garden: GardenState
## Drinks of clean water in it.
var water: float = 0.0
var is_lit: bool = false
var fuel_minutes: float = 0.0
## How wet the fireplace is, 0 to 1. At 1 a fire goes out.
var dampness: float = 0.0
## What was laid on, the oldest first.
var pile: Array[StringName] = []


func _init(p_definition: StationDefinition, book: RecipeBook) -> void:
	definition = p_definition
	queue = CraftingQueue.new(book)
	output = Inventory.new(definition.output_slots)
	if definition.storage_slots > 0:
		storage = Inventory.new(definition.storage_slots)
		storage.changed.connect(changed.emit)
	if definition.grows:
		garden = GardenState.new()
		garden.changed.connect(changed.emit)
	queue.changed.connect(changed.emit)
	output.changed.connect(changed.emit)


## Work only goes on while the fire burns. `rain` is what really falls on it. Fires burn by
## the clock, work and plants go by lived time.
func advance(minutes: float, rain: float = 0.0, air_c: float = 15.0, lived: float = -1.0) -> void:
	var work := lived if lived >= 0.0 else minutes
	if garden != null:
		garden.advance(work, rain, air_c)
		return
	if definition.most_water > 0:
		var more := rain * RAIN_FILLS * minutes if definition.catches_rain else 0.0
		if definition.seeps_minutes > 0.0:
			more += work / definition.seeps_minutes
		_set_water(water + more)
		return
	if definition.burns:
		if definition.sheds_rain:
			rain = 0.0
		_get_wet(minutes, rain)
		if not is_lit:
			return
		var working := minf(minutes, fuel_minutes / (1.0 + RAIN_BURNS * rain))
		fuel_minutes = maxf(fuel_minutes - working * (1.0 + RAIN_BURNS * rain), 0.0)
		work *= working / maxf(minutes, 0.0001)
	elif definition.needs_dry_air and rain > 0.0:
		return
	queue.advance(work, output, output)
	if definition.burns and fuel_minutes <= 0.0:
		fuel_minutes = 0.0
		is_lit = false
		changed.emit()


## Whole drinks that can be taken out.
func drinks() -> int:
	return floori(water + 0.0001)


## Takes out as many as there are, up to `wanted`. Returns how many that was.
func draw_water(wanted: int) -> int:
	var drawn := clampi(wanted, 0, drinks())
	if drawn > 0:
		_set_water(water - drawn)
	return drawn


func _set_water(amount: float) -> void:
	var before := drinks()
	water = clampf(amount, 0.0, definition.most_water)
	if drinks() != before:
		changed.emit()


func _get_wet(minutes: float, rain: float) -> void:
	var before := dampness
	var drying := FIRE_DRIES_PER_HOUR if is_lit else (DRY_PER_HOUR if rain <= 0.0 else 0.0)
	dampness = clampf(dampness + (rain * DAMP_PER_HOUR - drying) * minutes / 60.0, 0.0, 1.0)
	if is_lit and dampness >= 1.0:
		put_out()
	elif (before > TOO_DAMP) != (dampness > TOO_DAMP):
		changed.emit()


func is_too_damp() -> bool:
	return definition.burns and not is_lit and dampness > TOO_DAMP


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
	if is_too_damp():
		return "The wood is too wet. It needs to dry, or a roof"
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
		var left := into.add(stack.item, stack.count, stack.durability, stack.staleness)
		var moved := stack.count - left
		if moved > 0:
			taken[stack.item] = taken.get(stack.item, 0) + moved
			output.take(slot, moved)
	return taken


## Whether it can be taken apart without losing anything.
func is_empty() -> bool:
	return kept_by().is_empty()


## What has to be done before it can be taken apart, or nothing.
func kept_by() -> String:
	if is_lit:
		return "Put out the fire first"
	if garden != null and not garden.is_empty():
		return "Clear the bed first"
	if storage != null and not storage.is_empty():
		return "Empty it first"
	if not queue.jobs.is_empty():
		return "Something is still being made here"
	if not output.is_empty():
		return "Take out what is in it first"
	return ""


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
		data["damp"] = snappedf(dampness, 0.0001)
		data["pile"] = pile.map(func(id: StringName) -> String: return String(id))
	if definition.most_water > 0:
		data["water"] = snappedf(water, 0.001)
	if garden != null:
		data["garden"] = garden.to_data()
	if storage != null:
		data["storage"] = storage.to_data()
	return data


## Returns stacks that have no place any more.
func load_data(data: Dictionary, catalogue: ItemCatalogue) -> Array[ItemStack]:
	fuel_minutes = clampf(float(data.get("fuel", 0.0)), 0.0, definition.most_fuel_minutes)
	is_lit = bool(data.get("lit", false)) and fuel_minutes > 0.0
	dampness = clampf(float(data.get("damp", 0.0)), 0.0, 1.0)
	water = clampf(float(data.get("water", 0.0)), 0.0, definition.most_water)
	pile.clear()
	if data.get("pile") is Array:
		for id: Variant in data["pile"]:
			if catalogue.has(StringName(str(id))):
				pile.append(StringName(str(id)))
	var ready: Variant = data.get("output")
	output.load_data(ready if ready is Array else [], catalogue)
	if garden != null:
		garden.load_data(data.get("garden"))
	var kept: Variant = data.get("storage")
	if storage != null:
		storage.load_data(kept if kept is Array else [], catalogue)
	return queue.load_data(data.get("queue"))
