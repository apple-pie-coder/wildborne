class_name Digging
extends RefCounted
## Breaking new ground: where it can be done, how rich the soil is, and what turns up in it.

const FINDS: Array[Array] = [[&"turnip_seeds", 2, 4, 0.34], [&"barley_grain", 4, 6, 0.74], [&"beans", 3, 5, 1.01]]
## Colder ground than this is hard as stone.
const FROZEN_C := -4.0
const DEEP_SNOW := 0.45
const RICH: Dictionary[TerrainSampler.Surface, float] = {
	TerrainSampler.Surface.GRASS: 0.62, TerrainSampler.Surface.FOREST: 0.72, TerrainSampler.Surface.MUD: 0.85,
}


## Why no bed can be dug here, or nothing.
static func problem_at(world: GameWorld, at: Vector3) -> String:
	if not RICH.has(world.sampler.surface(at.x, at.z)):
		return "Nothing grows in this ground"
	if world.weather.ground.snow_at(world.weather.warmth_of(at)) > DEEP_SNOW:
		return "The ground lies under snow"
	if world.weather.air_c(at) < FROZEN_C:
		return "The ground is frozen"
	return ""


static func fertility_at(world: GameWorld, at: Vector3) -> float:
	var base: float = RICH.get(world.sampler.surface(at.x, at.z), 0.4)
	return clampf(base - 0.25 * world.sampler.dryness(at.x, at.z), 0.2, 1.0)


## Wild seeds between the roots. The first beds of a world bring one kind each, so that
## nobody is left without something to sow.
static func finds(world_seed: int, beds: int) -> Dictionary[StringName, int]:
	var random := RandomNumberGenerator.new()
	random.seed = hash([world_seed, "dig", beds])
	var chance := random.randf()
	var found: Dictionary[StringName, int] = {}
	for i in FINDS.size():
		var kind := FINDS[i]
		if (beds < FINDS.size() and i == beds) or (beds >= FINDS.size() and chance < kind[3]):
			found[kind[0]] = random.randi_range(kind[1], kind[2])
			break
	return found
