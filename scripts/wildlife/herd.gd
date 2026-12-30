class_name Herd
extends RefCounted
## Animals that keep together: they share a place, a next goal and every alarm.

const SHY_SECONDS := 150.0

var kind: SpeciesDefinition
var index: int
## The square of the habitat they are counted in, and which herd of it they are.
var square: int
var number: int
var members: Array[Animal] = []
## Where they stay today.
var home := Vector3.ZERO
## Where they are heading.
var goal := Vector3.ZERO
var water: Variant = null
var next_move: float = 0.0
## Someone was noticed there.
var danger_at := Vector3.ZERO
var is_alarmed: bool = false
## How many they were when they began to hunt a person, and how long until the next one goes.
var strength: int = 0
var pause: float = 0.0
## Seconds for which a beaten pack leaves people alone.
var shyness: float = 0.0
var _at_it: Animal


func centre() -> Vector3:
	var sum := Vector3.ZERO
	for animal in members:
		sum += animal.global_position
	return sum / maxi(members.size(), 1)


## Spreads an alarm. Those farther off react a moment later.
func warn(from: Animal, danger: Vector3) -> void:
	danger_at = danger
	is_alarmed = true
	for animal in members:
		if animal != from:
			animal.startle(danger, 0.15 + animal.global_position.distance_to(from.global_position) * 0.03)


func has_young() -> bool:
	return members.any(func(animal: Animal) -> bool: return not animal.is_grown())


## The grown one that a young one keeps to: the nearest that is no male, or else the nearest.
func mother_of(young: Animal) -> Animal:
	var best: Animal
	var least := INF
	for animal in members:
		if animal == young or not animal.is_grown():
			continue
		var gap := animal.global_position.distance_to(young.global_position) + (1000.0 if kind.is_male(animal.look) else 0.0)
		if gap < least:
			least = gap
			best = animal
	return best


func remove(animal: Animal) -> void:
	members.erase(animal)


## They go for a person one at a time: the one that is nearest, or has their back before it.
func may_begin(animal: Animal, person: Presence) -> bool:
	if is_instance_valid(_at_it) and _at_it != animal and _at_it.assault.is_at_it() and _at_it.is_after_person():
		return false
	return pause <= 0.0 and animal == _best_placed(person)


func began(animal: Animal) -> void:
	_at_it = animal


## The next one follows sooner in a big pack.
func is_through() -> void:
	_at_it = null
	pause = maxf(1.0 - 0.15 * members.size(), 0.35)


func _best_placed(person: Presence) -> Animal:
	var best: Animal
	var least := INF
	for animal in members:
		if not animal.is_after_person() or animal.assault.step in [Assault.Step.REST, Assault.Step.REEL]:
			continue
		var away := animal.global_position - person.at
		var score := away.length() + (away * Vector3(1, 0, 1)).normalized().dot(person.facing) * 1.2
		if score < least:
			least = score
			best = animal
	return best


func to_data() -> Dictionary:
	return {
		"kind": String(kind.id), "square": square, "number": number, "home": [home.x, home.y, home.z],
		"members": members.map(func(animal: Animal) -> Dictionary:
			var at := animal.global_position
			return {"at": [at.x, at.y, at.z], "turn": animal.yaw(), "look": animal.look, "health": animal.health, "hunger": animal.facts.hunger, "grown": animal.grown}),
	}
