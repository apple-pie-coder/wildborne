class_name LootTable
extends Resource
## What somebody left in a chest. Decided by the seed of the world and the chest, so looking
## twice or loading again changes nothing.

## Always there.
@export var always: Dictionary[StringName, int] = {}
## This many different things out of the rest.
@export_range(0, 10) var picks: int = 3
## How likely each of them is compared with the others.
@export var chances: Dictionary[StringName, float] = {}
## Fewest and most of a thing. One, if it is not mentioned.
@export var amounts: Dictionary[StringName, Vector2i] = {}


func roll(world_seed: int, id: StringName) -> Dictionary[StringName, int]:
	var random := RandomNumberGenerator.new()
	random.seed = hash([world_seed, id, "loot"])
	var given := always.duplicate()
	var left := chances.duplicate()
	for i in mini(picks, left.size()):
		var sum := 0.0
		for item in left:
			sum += left[item]
		var at := random.randf() * sum
		for item in left:
			at -= left[item]
			if at <= 0.0 or item == left.keys()[-1]:
				var range_: Vector2i = amounts.get(item, Vector2i.ONE)
				given[item] = given.get(item, 0) + random.randi_range(range_.x, range_.y)
				left.erase(item)
				break
	return given


func items() -> Array[StringName]:
	var all: Array[StringName] = always.keys()
	all.append_array(chances.keys())
	return all
