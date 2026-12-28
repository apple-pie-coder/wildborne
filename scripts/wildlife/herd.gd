class_name Herd
extends RefCounted
## Animals that keep together: they share a place, a next goal and every alarm.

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


func remove(animal: Animal) -> void:
	members.erase(animal)


func to_data() -> Dictionary:
	return {
		"kind": String(kind.id), "square": square, "number": number, "home": [home.x, home.y, home.z],
		"members": members.map(func(animal: Animal) -> Dictionary:
			var at := animal.global_position
			return {"at": [at.x, at.y, at.z], "turn": animal.yaw(), "look": animal.look, "health": animal.health, "hunger": animal.facts.hunger}),
	}
