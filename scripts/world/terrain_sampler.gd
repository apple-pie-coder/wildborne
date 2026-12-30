class_name TerrainSampler
extends RefCounted
## The shape of the land as a pure function of the world seed. Nothing is changed
## after _init, so any part of the world can be rebuilt at any time, on any thread.
##
## Each generator is a subclass with its own version. Saves remember the version
## they began with, because changing a generator would move trees in old worlds.

enum Surface { GRASS, FOREST, STONE, SHORE, SNOW, MUD }

const SEA_LEVEL := 0.0
const VALLEY_WARMTH := 0.56
const SURFACE_NAMES: Dictionary[Surface, StringName] = {
	Surface.GRASS: &"grass", Surface.FOREST: &"forest", Surface.STONE: &"stone", Surface.SHORE: &"shore",
	Surface.SNOW: &"snow", Surface.MUD: &"mud",
}

var world_seed: int
var version: int
## Half the width of the land, in metres.
var half_size: float
var spawn_point: Vector3
## The lake next to the starting point.
var lake_centre: Vector2
var lake_radius: float


## x: height of the ground. y: height of the water surface at this spot, whether or
## not the ground is above it. z: height of the nearest shore's water, for its look.
func sample(_x: float, _z: float) -> Vector3:
	return Vector3.ZERO


## What covers the ground. r: forest floor, g: snow, b: mud, a: how much grass grows.
func cover(_x: float, _z: float, _ground: float) -> Color:
	return Color(0.0, 0.0, 0.0, 1.0)


## How likely a resource stands at a spot that suits it.
func resource_chance(definition: ResourceDefinition, _x: float, _z: float, _ground: float) -> float:
	return definition.meadow_chance


## The largest value resource_chance can give, to skip hopeless spots early.
func highest_chance(definition: ResourceDefinition) -> float:
	return maxf(definition.meadow_chance, definition.forest_chance)


## Whether a resource grows at this height at all, whatever the chance.
func allows_altitude(_definition: ResourceDefinition, _ground: float) -> bool:
	return true


## 0 where grass stays green, 1 where it is parched.
func dryness(_x: float, _z: float) -> float:
	return 0.0


## The region a spot belongs to, or null if this world has no biomes.
func biome_at(_x: float, _z: float) -> BiomeDefinition:
	return null


func is_salt_water(_x: float, _z: float) -> bool:
	return false


## Which island off the coast this is, its shallows included; 0 is the big one, -1 none.
func islet_at(_x: float, _z: float) -> int:
	return -1


## Water level where a lake stands, the level of the sea elsewhere.
func lake_level(_x: float, _z: float) -> float:
	return SEA_LEVEL


## Direction and speed of flowing water in metres per second. Lakes stand still.
func current(_x: float, _z: float) -> Vector2:
	return Vector2.ZERO


func is_inside(x: float, z: float) -> bool:
	return absf(x) < half_size - 6.0 and absf(z) < half_size - 6.0


func height(x: float, z: float) -> float:
	return sample(x, z).x


func normal(x: float, z: float, step: float = 0.6) -> Vector3:
	return Vector3(
		height(x - step, z) - height(x + step, z), 2.0 * step, height(x, z - step) - height(x, z + step)
	).normalized()


## What lies underfoot. Matches what the ground shader draws.
func surface(x: float, z: float) -> Surface:
	var here := sample(x, z)
	if normal(x, z).y < 0.76:
		return Surface.STONE
	if here.x < here.z + 0.75:
		return Surface.SHORE
	var ground := cover(x, z, here.x)
	if ground.g > 0.5:
		return Surface.SNOW
	if ground.b > 0.5:
		return Surface.MUD
	return Surface.FOREST if ground.r > 0.55 else Surface.GRASS


func _setup(noise: FastNoiseLite, salt: int, frequency: float, octaves: int) -> void:
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = hash([world_seed, salt]) & 0x7fffffff
	noise.frequency = frequency
	noise.fractal_octaves = octaves


## Climate of a place from 0, icy, to 1, hot.
func warmth(_x: float, _z: float, _ground: float) -> float:
	return VALLEY_WARMTH


## The same for shaders: a map of the warmth at sea level, where its corner lies, how
## wide it is, and how much a metre upwards cools.
func warmth_map() -> Dictionary:
	var map := Image.create_empty(2, 2, false, Image.FORMAT_RF)
	map.fill(Color(VALLEY_WARMTH, 0.0, 0.0))
	return {"image": map, "corner": Vector2.ONE * -half_size, "size": half_size * 2.0, "cooling": 0.0}


## The kind of land there, or nothing where there is only one.
func biome_id(_x: float, _z: float) -> StringName:
	return &""


## What people would call this area, or nothing where there is only one.
func region_name(_x: float, _z: float) -> String:
	return ""
