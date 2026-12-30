class_name Habitat
extends RefCounted
## How many animals of each kind the land can feed, in squares of half a kilometre.
## A pure function of the land, so it is never saved.

const SQUARE := 512.0
## Spots looked at along each side of a square.
const LOOKS := 7

var side: int
var species: Array[SpeciesDefinition] = []
## One list per species, one number per square.
var room: Array[PackedFloat32Array] = []

var _half: float

## The island that was measured last, because the same one is often opened again.
static var _known: Array = []
static var _known_as: Array = []


## What matters to animals at one place. The same for all of them, so it is found out once.
class Spot:
	var depth: float
	var is_salt: bool = false
	var is_flowing: bool = false
	## On an island off the coast, where nothing got to on foot.
	var is_apart: bool = false
	var is_walkable: bool = false
	var woods: float = 0.0
	var biome: StringName = &""

	func _init(sampler: TerrainSampler, at: Vector2, here: Vector3) -> void:
		depth = here.y - here.x
		if depth > 0.0:
			is_salt = sampler.is_salt_water(at.x, at.y)
			is_flowing = not is_salt and sampler.current(at.x, at.y) != Vector2.ZERO
			return
		is_apart = sampler.islet_at(at.x, at.y) >= 0
		is_walkable = depth <= -0.3 and sampler.normal(at.x, at.y, 2.0).y >= 0.78
		if is_walkable:
			woods = sampler.cover(at.x, at.y, here.x).r
			var found := sampler.biome_at(at.x, at.y)
			biome = found.id if found != null else (&"forest" if woods > 0.5 else &"grassland")


static func load_species() -> Array[SpeciesDefinition]:
	var found: Array[SpeciesDefinition] = []
	for file in ResourceLoader.list_directory("res://data/species"):
		if file.ends_with(".tres"):
			found.append(load("res://data/species".path_join(file)) as SpeciesDefinition)
	found.sort_custom(func(a: SpeciesDefinition, b: SpeciesDefinition) -> bool: return String(a.id) < String(b.id))
	return found


func _init(p_species: Array[SpeciesDefinition], half_size: float) -> void:
	species = p_species
	_half = half_size
	side = maxi(ceili(half_size * 2.0 / SQUARE), 1)
	for kind in species:
		var list := PackedFloat32Array()
		list.resize(side * side)
		room.append(list)


## Looks at the land. Slow, so it belongs on a worker thread.
func measure(sampler: TerrainSampler) -> void:
	var name_ := [sampler.world_seed, sampler.version, _half, species.map(func(kind: SpeciesDefinition) -> StringName: return kind.id)]
	if _known_as == name_:
		for i in species.size():
			room[i] = (_known[i] as PackedFloat32Array).duplicate()
		return
	var step := minf(SQUARE, _half * 2.0) / LOOKS
	var share := step * step / 1000000.0
	for square in side * side:
		var corner := corner_of(square)
		for look in LOOKS * LOOKS:
			var at := corner + Vector2((look % LOOKS) + 0.5, floorf(float(look) / LOOKS) + 0.5) * step
			if not sampler.is_inside(at.x, at.y):
				continue
			var spot := Spot.new(sampler, at, sampler.sample(at.x, at.y))
			for i in species.size():
				room[i][square] += feeds(species[i], spot) * share
	# A corner of the shore that could hold a third of a deer holds none.
	for i in species.size():
		for square in side * side:
			if room[i][square] < 0.5:
				room[i][square] = 0.0
	_known = room.map(func(list: PackedFloat32Array) -> PackedFloat32Array: return list.duplicate())
	_known_as = name_


## Animals per square kilometre that a spot could feed.
static func suits(kind: SpeciesDefinition, sampler: TerrainSampler, at: Vector2, here: Vector3) -> float:
	return feeds(kind, Spot.new(sampler, at, here))


static func feeds(kind: SpeciesDefinition, spot: Spot) -> float:
	if kind.lives_in_water():
		if spot.depth < (kind.depths.x if kind.medium == SpeciesDefinition.Medium.UNDERWATER else 0.3) or spot.depth > kind.depths.y:
			return 0.0
		if kind.waters != SpeciesDefinition.Waters.ANY and spot.is_flowing != (kind.waters == SpeciesDefinition.Waters.FLOWING):
			return 0.0
		return kind.density_on_water if spot.is_salt == kind.salt_water else 0.0
	if not spot.is_walkable or (spot.is_apart and not kind.lives_on_islets):
		return 0.0
	var most: float = kind.density.get(spot.biome, 0.0)
	return most * lerpf(1.0, spot.woods if kind.likes_woods > 0.0 else 1.0 - spot.woods, absf(kind.likes_woods))


func index_of(id: StringName) -> int:
	for i in species.size():
		if species[i].id == id:
			return i
	return -1


func square_at(x: float, z: float) -> int:
	var column := clampi(floori((x + _half) / SQUARE), 0, side - 1)
	return column + clampi(floori((z + _half) / SQUARE), 0, side - 1) * side


func corner_of(square: int) -> Vector2:
	return Vector2(square % side, floori(float(square) / side)) * SQUARE - Vector2.ONE * _half


## Squares that share a side with this one.
func beside(square: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	var column := square % side
	if column > 0:
		found.append(square - 1)
	if column < side - 1:
		found.append(square + 1)
	if square >= side:
		found.append(square - side)
	if square < side * (side - 1):
		found.append(square + side)
	return found
