class_name Ice
extends RefCounted
## The ice on lakes and slow rivers: how thick it is at a place, what it carries, and the
## holes in it. How much frost there was is in GroundWeather; salt water stays open.

signal opened(hole: Hole)
signal changed

## Metres that carry a person without a load. Twice as thick carries four times as much.
const CARRIES_PERSON := 0.04
const PERSON_KG := 80.0
## Thinner ice holds nothing up at all.
const SKIN := 0.022
## How far its top is above the level of the water.
const TOP := 0.03
## Metres per second at which water only freezes at half the pace, and at which never.
const SLOW := 0.5
const QUICK := 1.15
## The shallows freeze first, the deep keeps its warmth.
const SHALLOW_GAINS := 1.2
const DEEP_LOSES := 0.85
const DEEP := 3.0
## Hours on the clock until frost has closed a hole again.
const CLOSES_AFTER_H := 7.0
const MOST_HOLES := 40


class Hole:
	extends RefCounted
	var at: Vector2
	var radius: float
	## Minute on the clock.
	var made: float


var holes: Array[Hole] = []

var _world: GameWorld


func _init(world: GameWorld) -> void:
	_world = world


## Metres of ice needed under this weight.
static func needed(kilograms: float) -> float:
	return CARRIES_PERSON * sqrt(maxf(kilograms, 1.0) / PERSON_KG)


## The share of the frost that gets a hold of water that flows this fast. As in the shader.
static func still_share(speed: float) -> float:
	return 1.0 - smoothstep(SLOW * 0.6, QUICK, speed)


static func depth_share(depth: float) -> float:
	return lerpf(SHALLOW_GAINS, DEEP_LOSES, clampf(depth / DEEP, 0.0, 1.0))


## Whether there is any on the coldest water of the island.
func is_about() -> bool:
	return _world.weather.ground.ice[0] > 0.0


func thickness_at(x: float, z: float) -> float:
	if not is_about() or hole_at(x, z) != null:
		return 0.0
	return thickness_of(x, z, _world.sampler.sample(x, z).y)


## The same without holes, where the level of the water is known already.
func thickness_of(x: float, z: float, level: float) -> float:
	var frost := _world.weather.ground.ice_at(_world.weather.warmth_of(Vector3(x, level, z)))
	if frost <= 0.0:
		return 0.0
	var depth := level - _world.height_at(x, z)
	if depth <= 0.0 or (level <= TerrainSampler.SEA_LEVEL + 0.01 and _world.sampler.is_salt_water(x, z)):
		return 0.0
	return frost * depth_share(depth) * still_share(_world.sampler.current(x, z).length())


## Whether somebody of this weight can stand there. Not where there is no water.
func carries(x: float, z: float, kilograms: float) -> bool:
	return thickness_at(x, z) >= needed(kilograms)


## Whether one gets at the water there: for lines, buckets, rafts and nets.
func is_open(x: float, z: float) -> bool:
	return thickness_at(x, z) < SKIN * 0.5


func hole_at(x: float, z: float, spare: float = 0.0) -> Hole:
	for hole in holes:
		if Vector2(x, z).distance_to(hole.at) < hole.radius + spare:
			return hole
	return null


## Cuts or breaks a hole. Where one is already, that one grows.
func open(at: Vector2, radius: float) -> Hole:
	var hole := hole_at(at.x, at.y, radius * 0.4)
	if hole == null:
		if holes.size() >= MOST_HOLES:
			holes.remove_at(0)
		hole = Hole.new()
		hole.at = at
		hole.radius = radius
		holes.append(hole)
	else:
		hole.radius = minf(hole.radius + radius * 0.5, 2.4)
	hole.made = _world.clock.total_minutes
	opened.emit(hole)
	changed.emit()
	return hole


## Lets holes freeze over again, and forgets those in ice that has gone.
func advance() -> void:
	var before := holes.size()
	holes = holes.filter(func(hole: Hole) -> bool:
		if thickness_of(hole.at.x, hole.at.y, _world.water_level_at(hole.at.x, hole.at.y)) <= 0.0:
			return false
		return _world.clock.total_minutes - hole.made < CLOSES_AFTER_H * WorldClock.MINUTES_PER_HOUR)
	if holes.size() != before:
		changed.emit()


func to_data() -> Array:
	return holes.map(func(hole: Hole) -> Dictionary: return {"at": [snappedf(hole.at.x, 0.01), snappedf(hole.at.y, 0.01)], "radius": snappedf(hole.radius, 0.01), "made": snappedf(hole.made, 0.1)})


func load_data(data: Variant) -> void:
	holes.clear()
	if not data is Array:
		return
	for entry: Variant in (data as Array).slice(0, MOST_HOLES):
		if not entry is Dictionary:
			continue
		var at := Saved.numbers(entry.get("at"), 2)
		if at.is_empty() or not _world.sampler.is_inside(at[0], at[1]):
			continue
		var hole := Hole.new()
		hole.at = Vector2(at[0], at[1])
		hole.radius = Saved.number(entry, "radius", 0.6, 0.2, 2.4)
		hole.made = Saved.number(entry, "made", 0.0, 0.0, _world.clock.total_minutes)
		holes.append(hole)
	changed.emit()
