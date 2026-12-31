class_name StationState
extends RefCounted
## A station as numbers: fuel, fire, work and what lies ready. Needs no scene, so it
## can be tested directly and moved on by hours at once.

signal changed
## Food lies over the flames and nobody takes it off, and then it is too late.
signal food_at_risk
signal food_burnt

const TINDER := &"plant_fibre"
## Lived minutes that food may lie over the flames once nothing more is being cooked, and
## when to say so.
const BURNS_AFTER := 180.0
const WARNS_AFTER := 110.0
## A torch that is shorter than this is not worth handing back.
const LEAST_USES := 5
const LONGEST_NAME := 24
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
## Drinks of clean water in it, and of raw water that has yet to drip through.
var water: float = 0.0
var raw_water: float = 0.0
## What the player calls it.
var label: String = "":
	set(value):
		label = value.strip_edges().left(LONGEST_NAME)
		changed.emit()
## It cost nothing, so it gives nothing back.
var is_gift: bool = false
var is_lit: bool = false
var fuel_minutes: float = 0.0
## How wet the fireplace is, 0 to 1. At 1 a fire goes out.
var dampness: float = 0.0
## What was laid on, the oldest first.
var pile: Array[StringName] = []
## Lived minutes that ready food has been lying over the flames.
var left_on: float = 0.0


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
func advance(minutes: float, rain: float = 0.0, air_c: float = 15.0, lived: float = -1.0, pressed: float = 0.0) -> void:
	var work := lived if lived >= 0.0 else minutes
	if garden != null:
		garden.advance(work, rain, air_c, pressed)
		return
	if definition.most_water > 0:
		var more := rain * RAIN_FILLS * minutes if definition.catches_rain else 0.0
		if definition.seeps_minutes > 0.0:
			more += work / definition.seeps_minutes
		if definition.drips_minutes > 0.0 and raw_water > 0.0:
			var dripped := minf(minf(work / definition.drips_minutes, raw_water), definition.most_water - water)
			var raw_before := ceili(raw_water - 0.0001)
			raw_water = maxf(raw_water - dripped, 0.0)
			more += dripped
			if ceili(raw_water - 0.0001) != raw_before:
				changed.emit()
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
	if definition.burns:
		_scorch(work)
	if definition.burns and fuel_minutes <= 0.0:
		fuel_minutes = 0.0
		is_lit = false
		pile.clear()
		changed.emit()


## Ready food over a fire that has nothing else to cook burns in the end.
func _scorch(minutes: float) -> void:
	var is_idle := queue.jobs.is_empty() or not queue.waiting_for.is_empty()
	if not is_idle or not has_food_over_fire():
		left_on = 0.0
		return
	var before := left_on
	left_on += minutes
	if before < WARNS_AFTER and left_on >= WARNS_AFTER:
		food_at_risk.emit()
		changed.emit()
	if left_on < BURNS_AFTER:
		return
	left_on = 0.0
	for slot in output.size():
		var stack := output.stack_at(slot)
		if stack != null and stack.item.burns_into != null:
			var spoilt := output.take(slot)
			output.put(slot, ItemStack.new(spoilt.item.burns_into, spoilt.count))
	food_burnt.emit()


func has_food_over_fire() -> bool:
	for slot in output.size():
		var stack := output.stack_at(slot)
		if stack != null and stack.item.burns_into != null:
			return true
	return false


func is_scorching() -> bool:
	return is_lit and left_on >= WARNS_AFTER


## Pours raw water in, as many drinks as there is room for. Returns how many that was.
func pour_raw(drinks_given: int) -> int:
	var poured := clampi(drinks_given, 0, room_for_raw())
	if poured > 0 and definition.is_for_animals:
		_set_water(water + poured)
	elif poured > 0:
		raw_water += poured
		changed.emit()
	return poured


## Animals drink a little at a time. Returns how much of it they got.
func lap(wanted: float) -> float:
	var had := minf(wanted, water)
	if had > 0.0:
		_set_water(water - had)
	return had


## How many pieces of a catch lie in it.
func catch_size() -> int:
	var count := 0
	for slot in output.size():
		var stack := output.stack_at(slot)
		count += stack.count if stack != null and stack.item.food_kinds != 0 else int(stack != null)
	return count


## Whether anything lies in it, put in or made there.
func holds_something() -> bool:
	return not output.is_empty() or (storage != null and not storage.is_empty())


## Drinks of raw water that still go in on top.
func room_for_raw() -> int:
	if definition.is_for_animals:
		return ceili(definition.most_water - water - 0.0001)
	return floori(definition.most_water - raw_water + 0.0001) if definition.drips_minutes > 0.0 else 0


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
	if definition.worth(item) <= 0.0:
		return "That does not burn"
	if fuel_minutes + definition.worth(item) > definition.most_fuel_minutes:
		return "The fire holds no more"
	if not from.remove(id, 1):
		return "You have none left"
	pile = unburnt(catalogue)
	pile.reverse()
	pile.append(id)
	fuel_minutes += definition.worth(item)
	changed.emit()
	return ""


## What a light on the wall burns: a torch, or tallow.
func light_fuel() -> StringName:
	return definition.feeds_on.keys()[0] if definition.hangs_on_wall else &""


## Whether another piece goes into a light on the wall. There is only one torch in a holder.
func takes_more(item: ItemDefinition) -> bool:
	if definition.worth(item) <= 0.0:
		return false
	return fuel_minutes <= 0.0 if item.max_durability > 0 else fuel_minutes + definition.worth(item) <= definition.most_fuel_minutes


## Puts a torch or a lump of tallow from a slot of the pack into a light on the wall, and
## lights it. Returns what is wrong, or nothing.
func feed(from: Inventory, slot: int) -> String:
	var stack := from.stack_at(slot)
	if stack == null or definition.worth(stack.item) <= 0.0:
		return "That does not burn in it"
	if not takes_more(stack.item):
		return "It holds no more"
	var given := from.take(slot, 1)
	fuel_minutes = minf(fuel_minutes + definition.worth(given.item) * maxi(given.durability, 1), definition.most_fuel_minutes)
	if not is_too_damp():
		is_lit = true
	changed.emit()
	return ""


## What comes out of a light on the wall when it is taken down.
func rest_of_light(catalogue: ItemCatalogue) -> ItemStack:
	var item := catalogue.find(light_fuel()) if definition.hangs_on_wall else null
	var pieces := floori(fuel_minutes / definition.worth(item) + 0.0001) if item != null else 0
	if item == null or pieces < (LEAST_USES if item.max_durability > 0 else 1):
		return null
	return ItemStack.new(item, 1, pieces) if item.max_durability > 0 else ItemStack.new(item, pieces)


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
	if definition.hangs_on_wall:
		return ""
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


## What was in it. Raw water runs away with it.
func leftovers(catalogue: ItemCatalogue) -> Array[ItemStack]:
	var left: Array[ItemStack] = []
	for id in unburnt(catalogue):
		left.append(ItemStack.new(catalogue.find(id)))
	if rest_of_light(catalogue) != null:
		left.append(rest_of_light(catalogue))
	return left


func is_busy() -> bool:
	return not queue.jobs.is_empty() or not output.is_empty()


## Pieces of wood the fire has not reached yet. The oldest burn first.
func unburnt(catalogue: ItemCatalogue) -> Array[StringName]:
	var pieces: Array[StringName] = []
	var worth := 0.0
	for i in range(pile.size() - 1, -1, -1):
		worth += definition.worth(catalogue.find(pile[i]))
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
	if definition.drips_minutes > 0.0:
		data["raw"] = snappedf(raw_water, 0.001)
	if left_on > 0.0:
		data["left_on"] = snappedf(left_on, 0.1)
	if not label.is_empty():
		data["label"] = label
	if garden != null:
		data["garden"] = garden.to_data()
	if storage != null:
		data["storage"] = storage.to_data()
	if is_gift:
		data["gift"] = true
	return data


## Returns stacks that have no place any more.
func load_data(data: Dictionary, catalogue: ItemCatalogue) -> Array[ItemStack]:
	fuel_minutes = Saved.number(data, "fuel", 0.0, 0.0, definition.most_fuel_minutes)
	is_lit = Saved.flag(data, "lit") and fuel_minutes > 0.0
	dampness = Saved.number(data, "damp", 0.0, 0.0, 1.0)
	water = Saved.number(data, "water", 0.0, 0.0, definition.most_water)
	raw_water = Saved.number(data, "raw", 0.0, 0.0, definition.most_water) if definition.drips_minutes > 0.0 else 0.0
	left_on = Saved.number(data, "left_on", 0.0, 0.0, BURNS_AFTER)
	label = Saved.text(data, "label")
	is_gift = Saved.flag(data, "gift")
	pile.clear()
	if data.get("pile") is Array:
		for id: Variant in data["pile"]:
			if catalogue.has(StringName(str(id))):
				pile.append(StringName(str(id)))
	output.load_data(Saved.list(data, "output"), catalogue)
	if garden != null:
		garden.load_data(data.get("garden"))
	if storage != null:
		storage.load_data(Saved.list(data, "storage"), catalogue)
	return queue.load_data(data.get("queue"))
