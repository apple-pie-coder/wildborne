class_name Saved
extends RefCounted
## Takes single values out of a save without trusting it. Whatever is missing, of another
## kind, endless or out of all bounds becomes the value that is given for that case, so a
## faulty entry costs that entry and never the whole game.

## Nothing in the game lies further from the middle of the land, in metres.
const FARTHEST := 20000.0


static func is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func number(data: Dictionary, key: String, fallback: float = 0.0, least: float = -1e9, most: float = 1e9) -> float:
	var value: Variant = data.get(key)
	return clampf(float(value), least, most) if is_number(value) else fallback


static func whole(data: Dictionary, key: String, fallback: int = 0, least: int = -1000000000, most: int = 1000000000) -> int:
	var value: Variant = data.get(key)
	# As a float first: the largest numbers of a file do not fit into a whole one.
	return clampi(int(clampf(float(value), -1e15, 1e15)), least, most) if is_number(value) else fallback


static func flag(data: Dictionary, key: String) -> bool:
	var value: Variant = data.get(key)
	return value if value is bool else false


static func text(data: Dictionary, key: String, fallback: String = "") -> String:
	var value: Variant = data.get(key)
	return value if value is String else fallback


static func name(data: Dictionary, key: String) -> StringName:
	return StringName(text(data, key))


static func list(data: Dictionary, key: String) -> Array:
	var value: Variant = data.get(key)
	return value if value is Array else []


static func table(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	return value if value is Dictionary else {}


## So many numbers in a list, or an empty one.
static func numbers(value: Variant, count: int) -> PackedFloat64Array:
	var found := PackedFloat64Array()
	if value is Array and (value as Array).size() == count and (value as Array).all(is_number):
		found = PackedFloat64Array(value)
	return found


## Three numbers that lie somewhere on the land, or null.
static func point(value: Variant) -> Variant:
	var parts := numbers(value, 3)
	if parts.is_empty() or maxf(maxf(absf(parts[0]), absf(parts[1])), absf(parts[2])) > FARTHEST:
		return null
	return Vector3(parts[0], parts[1], parts[2])


## What was paid for something: names and amounts.
static func amounts(value: Variant) -> Dictionary[StringName, int]:
	var found: Dictionary[StringName, int] = {}
	if value is Dictionary:
		for id: Variant in value:
			if is_number(value[id]):
				found[StringName(str(id))] = clampi(int(clampf(value[id], 0.0, 1e6)), 0, 1000)
	return found
