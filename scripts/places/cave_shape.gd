class_name CaveShape
extends Resource
## The inside of one kind of cave as numbers: how high the floor and the roof are, square by
## square, seen from its mouth. Written by tools/assets/build_caves.py.

## The floor is level with the ground outside this far before the mouth.
const THRESHOLD := 1.7
## How far in the rocks around the mouth reach. Behind them a cave lies under the ground.
const OUTCROP := 7.5

@export var id: StringName
@export var corner := Vector2.ZERO
@export var step: float = 0.5
@export var columns: int = 1
## Where there is no air, the floor lies above the roof.
@export var floors := PackedFloat32Array()
@export var roofs := PackedFloat32Array()
## Middle of each pool at its water level, and its width.
@export var pools := PackedVector4Array()
## What stands where: x, floor, z and the way it faces.
@export var spots: Dictionary = {}
## The first stretch of the way in: x, floor, z, half width and height of three points.
@export var way := PackedFloat32Array()
@export var is_mine: bool = false
## Timber frames of a mine: x, floor, z and the way the passage runs.
@export var props := PackedVector4Array()


func index_at(x: float, z: float) -> int:
	var column := roundi((x - corner.x) / step)
	var row := roundi((z - corner.y) / step)
	return row * columns + column if column >= 0 and column < columns and row >= 0 and row * columns < floors.size() else -1


## Whether a point is in the air of the cave, with a little room to spare for feet and heads.
func holds(at: Vector3, spare: float = 0.35) -> bool:
	var i := index_at(at.x, at.z)
	return i >= 0 and floors[i] < roofs[i] and at.y > floors[i] - spare and at.y < roofs[i] + spare


## Height of the floor, between the four nearest squares that have one. INF in solid rock.
func floor_at(x: float, z: float) -> float:
	var u := (x - corner.x) / step
	var v := (z - corner.y) / step
	var sum := 0.0
	var weights := 0.0
	for dz in 2:
		for dx in 2:
			var column := floori(u) + dx
			var row := floori(v) + dz
			var i := row * columns + column
			if column < 0 or column >= columns or row < 0 or i >= floors.size() or floors[i] >= roofs[i]:
				continue
			var weight := (1.0 - absf(u - column)) * (1.0 - absf(v - row)) + 0.0001
			sum += floors[i] * weight
			weights += weight
	return sum / weights if weights > 0.0 else INF


## The deepest floor.
func lowest() -> float:
	var low := 0.0
	for i in floors.size():
		if floors[i] < roofs[i]:
			low = minf(low, floors[i])
	return low


## Level of the pool at this spot, or -INF.
func pool_level(x: float, z: float) -> float:
	for pool in pools:
		if Vector2(x - pool.x, z - pool.z).length() < pool.w:
			return pool.y
	return -INF


## How much of the daylight is left this far in, 0 to 1. The way in is about as long as the
## straight line and a third.
static func daylight(at: Vector3) -> float:
	return exp(-maxf(Vector3(at.x, at.y, minf(at.z, 0.0)).length() * 1.3 - 1.5, 0.0) / 4.2) if at.z < 0.0 else 1.0
