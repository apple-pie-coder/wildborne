class_name TreeSteps
extends RefCounted
## Which of its models each tree of a batch needs. The shaders decide it for every tree and let
## one model dissolve into the next (shaders/step.gdshaderinc); this leaves out the trees
## that a model is certainly not needed for, so that nobody has to draw them.

## NEAREST is a near model that has no close one.
enum Level { SINGLE, CLOSE, NEAR, FAR, NEAREST }

## The share of a distance over which two models are both there. The same as in the shader.
const BLEND := 0.09
## How far the eyes may wander before it is worked out again.
const SLACK := 2.0

## How far the close models reach. Comes from the quality.
static var close_reach: float = 0.0


## Whether a tree this far away needs a model of a level. `reach` is where near ends.
static func needs(level: Level, away: float, reach: float) -> bool:
	match level:
		Level.CLOSE:
			return away < close_reach + SLACK
		Level.NEAR, Level.NEAREST:
			# Also right before the eyes, for the shadow of the close model.
			return away < reach * (1.0 + BLEND) + SLACK
		Level.FAR:
			return away > reach * (1.0 - BLEND) - SLACK
	return true


## Nearest and farthest distance from a point to a square, seen from above.
static func span(eye: Vector2, square: Rect2) -> Vector2:
	var middle := square.get_center()
	var off := (eye - middle).abs()
	var half := square.size * 0.5
	return Vector2((off - half).max(Vector2.ZERO).length(), (off + half).length())


## The rows of a batch that a level needs, with the count of them. The rest is left as it was.
static func pick(rows: PackedFloat32Array, stride: int, eye: Vector2, level: Level, reach: float) -> PackedFloat32Array:
	var chosen: PackedFloat32Array = []
	for at in range(0, rows.size(), stride):
		if needs(level, eye.distance_to(Vector2(rows[at + 3], rows[at + 11])), reach):
			chosen.append_array(rows.slice(at, at + stride))
	return chosen
