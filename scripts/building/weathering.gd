class_name Weathering
extends RefCounted
## Lets the weather work on everything the player built, one whole hour of the clock after the
## other. Sleeping, travelling and being far away come to the same result as waiting, because
## every hour has its own weather and its own dice. See Wear for the rules.

## A storm has taken something from so many parts of a building.
signal torn(building: Building, count: int)
## Lightning has hit a house. `is_now` is false when it happened while time was caught up with.
signal struck(building: Building, placed: PlacedPart, is_now: bool)

## Nobody comes back to dust, however long they were away.
const LOOK_BACK_DAYS := 40
const HOUR := WorldClock.MINUTES_PER_HOUR
## Thunder that is weaker than this stays in the clouds.
const LEAST_THUNDER := 0.3
## What lightning takes from the roof it hits, and from those beside it.
const STRUCK := 1.0
const BESIDE := 0.4

## Everything before this hour has been worked in. -1 before anybody looked at the clock.
var hour: int = -1
## How fast houses wear out. 0 leaves them as they are.
var factor: float = 1.0

var _world: GameWorld
var _field: BuildingField
var _open: Dictionary[Building, Array] = {}
var _open_revision: Dictionary[Building, int] = {}


func _init(world: GameWorld, field: BuildingField) -> void:
	_world = world
	_field = field


## Follows the clock, however far it has moved.
func advance() -> void:
	var today := floori(_world.clock.total_minutes / HOUR)
	if hour < 0 or hour > today:
		hour = today
	hour = maxi(hour, today - LOOK_BACK_DAYS * 24)
	if hour == today:
		return
	var is_now := today - hour == 1
	var weather := 0.0
	var storms: Dictionary[int, SkyState] = {}
	while hour < today:
		var sky := _world.weather.sky_at((hour + 0.5) * HOUR)
		weather += Wear.weather_of(sky)
		if sky.wind > Wear.STORM_WIND or sky.storm >= LEAST_THUNDER:
			storms[hour] = sky
		hour += 1
	if factor <= 0.0:
		return
	for building: Building in _field.buildings:
		_wear_down(building, weather, storms, is_now)


func load_data(data: Variant) -> void:
	hour = int(data) if (data is float or data is int) and data >= 0 else -1
	_open.clear()
	_open_revision.clear()


## Every part that rain and wind get at, with the way it looks out into the weather, seen from
## above. Nothing for what stands free.
func open_parts(building: Building) -> Array:
	if _open_revision.get(building, -1) != building.revision:
		for known: Building in _open.keys():
			if known not in _field.buildings:
				_open.erase(known)
				_open_revision.erase(known)
		var found := []
		for placed in building.parts():
			var facing: Variant = _facing(building, placed) if placed.part.lasts_days > 0.0 else null
			if facing != null:
				var out := building.frame.basis * Vector3(facing.x, 0.0, facing.y)
				found.append([placed, Vector2(out.x, out.z)])
		_open[building] = found
		_open_revision[building] = building.revision
	return _open[building]


func _wear_down(building: Building, weather: float, storms: Dictionary[int, SkyState], is_now: bool) -> void:
	var place := Vector3i((building.frame.origin * 4.0).round())
	var parts := open_parts(building)
	var before: PackedFloat32Array = []
	var hits := 0
	for one: Array in parts:
		var placed: PlacedPart = one[0]
		before.append(placed.sound)
		var lost := Wear.loss(placed.part, weather)
		var is_hit := false
		for at in storms:
			if storms[at].wind > placed.part.holds:
				var blow := Wear.blow(placed.part, storms[at], one[1], Wear.dice(_world.sampler.world_seed, at, place, placed.key()))
				lost += blow
				is_hit = is_hit or blow > 0.0
		hits += int(is_hit)
		placed.sound = maxf(placed.sound - lost * factor, 0.0)
	for at in storms:
		var dice := Wear.dice(_world.sampler.world_seed, at, place, Vector4i(0, 0, 0, 77))
		if storms[at].storm >= LEAST_THUNDER and dice.x < Wear.STRIKES * storms[at].storm:
			strike(building, is_now)
	var is_seen := false
	var matters := false
	for i in parts.size():
		var placed: PlacedPart = parts[i][0]
		is_seen = is_seen or snappedf(before[i], BuildingView.WEAR_STEP) != snappedf(placed.sound, BuildingView.WEAR_STEP)
		matters = matters or snappedf(Wear.duty(before[i]), 0.1) != snappedf(placed.duty(), 0.1)
	if is_seen or matters:
		building.show_wear(matters)
	if hits > 0:
		torn.emit(building, hits)


## Lightning goes for the top of a roof.
func strike(building: Building, is_now: bool) -> void:
	var top := highest_roof(building)
	if top == null:
		return
	top.sound = maxf(top.sound - STRUCK * factor, 0.0)
	for way in 4:
		for up in [-top.part.rise, 0, top.part.rise]:
			var beside := building.roof_at(BuildingGrid.ahead(top.cell(), way, up))
			if beside != null:
				beside.sound = maxf(beside.sound - BESIDE * factor, 0.0)
	building.show_wear(true)
	struck.emit(building, top, is_now)


## The one that stands out most, or null without a roof.
static func highest_roof(building: Building) -> PlacedPart:
	var best: PlacedPart
	for placed in building.parts():
		if placed.part.layer == BuildingPart.Layer.ROOF and placed.part.lasts_days > 0.0 and (best == null or [placed.at.y, placed.at.x, placed.at.z] > [best.at.y, best.at.x, best.at.z]):
			best = placed
	return best


## The way a part looks out from under the roofs, in the space of the building. Null when it is
## covered on all sides.
static func _facing(building: Building, placed: PlacedPart) -> Variant:
	match placed.part.layer:
		BuildingPart.Layer.ROOF, BuildingPart.Layer.HATCH:
			var form := placed.form() if placed.part.layer == BuildingPart.Layer.ROOF else RoofForm.turned(RoofForm.SLOPE, placed.turn)
			var down := Vector2.ZERO
			for way in 4:
				var look := RoofForm.edge(form, way)
				down += Vector2(BuildingGrid.DIRECTIONS[way]) * (float(look == RoofForm.Edge.LOW) - float(look == RoofForm.Edge.HIGH))
			return down.normalized()
		BuildingPart.Layer.EDGE, BuildingPart.Layer.DOOR, BuildingPart.Layer.PANE:
			if placed.part.follows_ground:
				return Vector2.ZERO
			var beside := BuildingGrid.cells_beside(placed.at)
			var is_dry: Array[bool] = [_is_covered(building, beside[0]), _is_covered(building, beside[1])]
			if is_dry[0] and is_dry[1]:
				return null
			if is_dry[0] == is_dry[1]:
				return Vector2.ZERO
			var way := BuildingGrid.cell_centre(beside[int(is_dry[0])]) - BuildingGrid.cell_centre(beside[int(not is_dry[0])])
			return Vector2(way.x, way.z).normalized()
	return null if _is_covered(building, placed.cell()) else Vector2.ZERO


static func _is_covered(building: Building, cell: Vector3i) -> bool:
	return building.roof_at(cell) != null or Shelter.roof_above(building, cell) >= 0
