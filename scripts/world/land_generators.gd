class_name LandGenerators
extends RefCounted
## Every version of the world generator that saves may ask for.

const CURRENT := IslandSampler.VERSION


static func has(version: int) -> bool:
	return version == ValleySampler.VERSION or version == IslandSampler.VERSION


static func create(version: int, world_seed: int) -> TerrainSampler:
	if version == ValleySampler.VERSION:
		return ValleySampler.new(world_seed)
	return IslandSampler.new(world_seed)
