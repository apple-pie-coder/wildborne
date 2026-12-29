class_name Spoiling
extends RefCounted
## How the air makes food go bad: hardly at all in frost, twice as fast in summer heat.

## Frost, cool and hot air, and how fast food ages in it.
const PACE: Array[Vector2] = [Vector2(-2, 0.1), Vector2(4, 0.55), Vector2(10, 1.0), Vector2(18, 1.35), Vector2(28, 2.2)]


static func pace(air_c: float) -> float:
	if air_c <= PACE[0].x:
		return PACE[0].y
	for i in range(1, PACE.size()):
		if air_c <= PACE[i].x:
			return remap(air_c, PACE[i - 1].x, PACE[i].x, PACE[i - 1].y, PACE[i].y)
	return PACE[-1].y


## In a few words, or nothing for food that keeps.
static func describe(stack: ItemStack) -> String:
	if not stack.item.can_spoil():
		return ""
	return ["Fresh", "Getting old", "Going bad, upsets the stomach"][stack.freshness()]
