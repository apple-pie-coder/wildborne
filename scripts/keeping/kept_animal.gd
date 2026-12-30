class_name KeptAnimal
extends RefCounted
## An animal that knows the player, as numbers: how it is, what it trusts and what it gives.
## It lives by them wherever the player is. Close by it also has a body; see Livestock.

signal changed

enum Order { STAY, FOLLOW }

## Days that what is in the belly lasts, at most.
const MOST := 2.0
## Fuller than this it stops grazing and drinking by itself.
const CONTENT := 1.4
## Lived minutes until a feeding out of the hand counts again.
const FEEDS_EVERY := 90.0
## A wild one forgets a feeding after so many days, one of the own only when it goes hungry.
const FORGETS_DAYS := 1.6
const LEAVES_DAYS := 2.5
const LONGEST_NAME := 16
## Out of these come the names it has until the player finds a better one.
const NAMES: PackedStringArray = [
	"Bramble", "Clover", "Fern", "Hazel", "Juniper", "Moss", "Nettle", "Pip", "Rowan", "Sorrel", "Tansy", "Thistle", "Willow", "Wren",
	"Ash", "Birch", "Brook", "Burr", "Flint", "Heather", "Ivy", "Maple", "Oat", "Pebble", "Poppy", "Rush", "Sage", "Soot", "Tawny", "Yarrow",
]

var kind: SpeciesDefinition
var look: int = 0
var given_name: String = ""
## How far it is won over, 0 to 1. From then on it belongs to the player, until trust is gone.
var trust: float = 0.0
var is_own: bool = false
## 0 is newborn, 1 grown.
var grown: float = 1.0
## In days.
var food: float = 0.5
var water: float = 1.0
## Share of its health.
var health: float = 1.0
var at := Vector3.ZERO
var yaw: float = 0.0
## Where it stays while nobody asks it to come along.
var home := Vector3.ZERO
var order := Order.STAY
## The minute it was last fed out of the hand.
var fed_at: float = -INF
## How far each product has come, 0 to 1.
var ready: Dictionary[StringName, float] = {}
## 0 for nothing, 1 the moment the young are born.
var carrying: float = 0.0
var has_halter: bool = false
## What it carries for the player. Null without bags.
var bags: Inventory
## The body it has now, or null.
var body: Animal
## The ground it stands on, once that is known. Livestock sees to it.
var pasture: Pasture


func _init(p_kind: SpeciesDefinition, p_look: int = 0) -> void:
	kind = p_kind
	look = p_look


func is_male() -> bool:
	return kind.is_male(look)


func is_grown() -> bool:
	return grown >= 1.0


## "Nanny Goat", "Kid".
func title() -> String:
	return kind.title(look, is_grown())


## What the player calls it, or what it is.
func display_name() -> String:
	return given_name if not given_name.is_empty() else "the " + title().to_lower()


func rename(text: String) -> void:
	given_name = text.strip_edges().left(LONGEST_NAME)
	changed.emit()


## "Clover" out of a list, the same one for the same number.
static func name_for(number: int, taken: PackedStringArray) -> String:
	for i in NAMES.size():
		var found := NAMES[posmod(number + i, NAMES.size())]
		if not taken.has(found):
			return found
	return "%s the Second" % NAMES[posmod(number, NAMES.size())]


func likes(id: StringName) -> bool:
	return kind.likes.has(id)


## Whether it would take another bite.
func has_room() -> bool:
	return food < MOST - 0.1


## A feeding out of the hand. Returns whether it came to trust the player more.
func be_fed(id: StringName, minute: float) -> bool:
	food = minf(food + kind.likes.get(id, 0.0), MOST)
	var counts := minute - fed_at >= FEEDS_EVERY and trust < 1.0
	if counts:
		fed_at = minute
		trust = minf(trust + 1.0 / kind.feedings, 1.0)
		if trust >= 0.999:
			trust = 1.0
			is_own = true
	changed.emit()
	return counts


## Lived minutes until it can be won over a little further.
func minutes_until_fed(minute: float) -> float:
	return maxf(FEEDS_EVERY - (minute - fed_at), 0.0) if trust < 1.0 else 0.0


## Somebody hurt it who should not have.
func be_let_down(amount: float) -> void:
	trust = maxf(trust - amount, 0.0)
	changed.emit()


func needs_care() -> bool:
	return food <= 0.0 or water <= 0.0


## 0 to 1: how well it does. Neither young nor milk come out of an empty belly.
func wellbeing() -> float:
	return clampf(minf(food, water) / 0.35, 0.0, 1.0)


## Some hours in which it eats nothing new. Returns whether trust is gone and it leaves.
func live(hours: float, is_winter: bool) -> bool:
	var days := hours / 24.0
	var well := wellbeing()
	food = maxf(food - days, 0.0)
	water = maxf(water - days, 0.0)
	if is_own:
		trust = clampf(trust + (days * 0.5 if well > 0.0 else -days / LEAVES_DAYS), 0.0, 1.0)
	else:
		trust = maxf(trust - days / (FORGETS_DAYS * kind.feedings), 0.0)
	health = minf(health + days * 0.7 * well, 1.0)
	if grown < 1.0:
		grown = minf(grown + days / kind.grows_days * well, 1.0)
	elif is_own:
		for product in kind.products:
			if product.females_only and is_male():
				continue
			var pace := days / product.days * well * (product.winter if is_winter else 1.0)
			ready[product.id] = minf(ready.get(product.id, 0.0) + pace, 1.0)
	if carrying > 0.0:
		carrying = minf(carrying + days / kind.carries_days * well, 1.0)
	changed.emit()
	return trust <= 0.0


## Where to go for a while: somewhere in its pen, or not far from its home.
func place_to_go(random: RandomNumberGenerator) -> Vector3:
	if pasture != null and pasture.is_done and pasture.is_closed and pasture.holds(home):
		return pasture.any_place(random)
	var reach := 3.0 + kind.length_m * 2.5
	return home + Vector3(random.randf_range(-reach, reach), 0.0, random.randf_range(-reach, reach))


func is_ready(product: AnimalProduct) -> bool:
	return ready.get(product.id, 0.0) >= 1.0


## Whether it ever gives this.
func gives(product: AnimalProduct) -> bool:
	return is_grown() and is_own and not (product.females_only and is_male())


func take(product: AnimalProduct) -> void:
	ready[product.id] = 0.0
	changed.emit()


func to_data() -> Dictionary:
	var parts := {}
	for id in ready:
		parts[String(id)] = snappedf(ready[id], 0.0001)
	var data := {
		"kind": String(kind.id), "look": look, "name": given_name, "trust": trust, "own": is_own, "grown": grown, "food": food, "water": water, "health": health,
		"at": [at.x, at.y, at.z], "turn": yaw, "home": [home.x, home.y, home.z], "follows": order == Order.FOLLOW, "fed_at": maxf(fed_at, -1.0e6), "ready": parts, "carrying": carrying, "halter": has_halter,
	}
	if bags != null:
		data["bags"] = bags.to_data()
	return data


## Null when nothing sensible can be read. What was lost out of the bags goes into `problems`.
static func from_data(data: Dictionary, species: Array[SpeciesDefinition], catalogue: ItemCatalogue, problems: PackedStringArray) -> KeptAnimal:
	var id := Saved.name(data, "kind")
	var found := species.filter(func(one: SpeciesDefinition) -> bool: return one.id == id and one.can_be_kept())
	var place: Variant = Saved.point(data.get("at"))
	if found.is_empty() or not place is Vector3:
		problems.append("an animal that nobody knows (%s) was left out" % id)
		return null
	var animal := KeptAnimal.new(found[0], Saved.whole(data, "look", 0, 0, 1000))
	animal.given_name = Saved.text(data, "name").strip_edges().left(LONGEST_NAME)
	animal.trust = Saved.number(data, "trust", 0.5, 0.0, 1.0)
	animal.is_own = Saved.flag(data, "own")
	animal.grown = Saved.number(data, "grown", 1.0, 0.0, 1.0)
	animal.food = Saved.number(data, "food", 0.5, 0.0, MOST)
	animal.water = Saved.number(data, "water", 0.5, 0.0, MOST)
	animal.health = Saved.number(data, "health", 1.0, 0.05, 1.0)
	animal.at = place
	animal.yaw = Saved.number(data, "turn")
	var kept_home: Variant = Saved.point(data.get("home"))
	animal.home = kept_home if kept_home is Vector3 else place
	animal.order = Order.FOLLOW if Saved.flag(data, "follows") else Order.STAY
	animal.fed_at = Saved.number(data, "fed_at", -1.0e6)
	animal.carrying = Saved.number(data, "carrying", 0.0, 0.0, 1.0)
	animal.has_halter = Saved.flag(data, "halter") and animal.kind.can_be_ridden()
	var parts := Saved.table(data, "ready")
	for product in animal.kind.products:
		animal.ready[product.id] = Saved.number(parts, String(product.id), 0.0, 0.0, 1.0)
	if data.get("bags") is Array and animal.kind.bag_slots > 0:
		animal.bags = Inventory.new(animal.kind.bag_slots)
		problems.append_array(animal.bags.load_data(data["bags"], catalogue))
	return animal
