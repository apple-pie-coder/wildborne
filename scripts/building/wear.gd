class_name Wear
extends RefCounted
## What weather does to a house, as plain rules: how fast a part wears, what a storm tears
## off, what a worn part still does, and what mending it takes. Everything follows from the
## seed and the hour, so it comes out the same whether somebody waits, sleeps or is far away.

enum State { SOUND, WORN, DAMAGED, BROKEN }

## Below these a part has the next worse state.
const WORN := 0.7
const DAMAGED := 0.4
const BROKEN := 0.12
const NAMES: PackedStringArray = ["as good as new", "worn", "damaged", "broken"]
## The share of its work that a broken part still does.
const LEAST_DUTY := 0.2
## Of the wear in ordinary weather so much comes in dry hours, the rest with the rain.
const DRY_SHARE := 0.5
## Rain of an average hour over a whole year, from WeatherPlan.
const USUAL_RAIN := 0.094
## For every hour: the chance that a storm hits a part, for each bit of wind that is too much.
const HIT_CHANCE := 0.16
const HIT := Vector2(0.18, 0.60)
## From the side that is turned away from the wind to the one that faces it.
const LEEWARD := 0.35
const WINDWARD := 1.65
## No storm blows that does less.
const STORM_WIND := 0.6
## Lightning: the chance for a house in every hour of the worst thunder.
const STRIKES := 0.12
## The share of its material that a worn out part takes to mend.
const MENDING := 0.6
## Hands work with whole pieces: less wear than this is not worth it.
const WORTH_MENDING := 0.93


static func state_of(sound: float) -> State:
	if sound >= WORN:
		return State.SOUND
	if sound >= DAMAGED:
		return State.WORN
	return State.DAMAGED if sound >= BROKEN else State.BROKEN


static func words(sound: float) -> String:
	return NAMES[state_of(sound)] if sound < WORN or sound > 0.985 else "a little worn"


## All of its work down to the point where it is damaged, and less and less from there on.
static func duty(sound: float) -> float:
	return lerpf(LEAST_DUTY, 1.0, smoothstep(0.0, DAMAGED, sound))


## How much of an average hour of weather is in this one.
static func weather_of(sky: SkyState) -> float:
	return DRY_SHARE + (1.0 - DRY_SHARE) * sky.falling / USUAL_RAIN


## What a part loses in so many average hours.
static func loss(part: BuildingPart, hours: float) -> float:
	return hours / (part.lasts_days * 24.0) if part.lasts_days > 0.0 else 0.0


## What a storm takes from a part in one hour, mostly nothing. `facing` is the way the part
## looks, seen from above, or nothing where it stands free.
static func blow(part: BuildingPart, sky: SkyState, facing: Vector2, dice: Vector2) -> float:
	if part.lasts_days <= 0.0 or sky.wind <= part.holds:
		return 0.0
	var side := 1.0
	if facing != Vector2.ZERO:
		side = lerpf(LEEWARD, WINDWARD, 0.5 - 0.5 * facing.normalized().dot(sky.wind_direction()))
	var chance := clampf((sky.wind - part.holds) / (1.0 - part.holds + 0.0001) * side * HIT_CHANCE, 0.0, 0.8)
	return lerpf(HIT.x, HIT.y, dice.y * dice.y) if dice.x < chance else 0.0


## Two numbers from 0 to 1 that belong to one part and one hour.
static func dice(world_seed: int, hour: int, place: Vector3i, key: Vector4i) -> Vector2:
	var first := hash(Vector4i(world_seed & 0x7fffffff, hour, hash(place) & 0x7fffffff, hash(key) & 0x7fffffff))
	return Vector2(float(first & 0xffff) / 65535.0, float((first >> 16) & 0xffff) / 65535.0)


## What a part is made of for the most part: that is what it is mended with.
static func material_of(cost: Dictionary[StringName, int]) -> StringName:
	var best := &""
	for id in cost:
		if best == &"" or cost[id] > cost[best]:
			best = id
	return best


static func is_worth_mending(placed: PlacedPart) -> bool:
	return placed.sound < WORTH_MENDING and placed.part.lasts_days > 0.0


## Item id to how many it takes to make a part as good as new.
static func mending_cost(placed: PlacedPart) -> Dictionary[StringName, int]:
	var needs: Dictionary[StringName, int] = {}
	var material := material_of(placed.part.cost)
	if material != &"" and placed.sound < 1.0:
		needs[material] = maxi(roundi(placed.part.cost[material] * (1.0 - placed.sound) * MENDING), 1)
	return needs


## What comes back when a part is taken down. What it would take to mend it is gone, so that
## nobody gets a new roof by taking down the old one.
static func given_back(placed: PlacedPart) -> Dictionary[StringName, int]:
	var back := placed.paid.duplicate()
	if is_worth_mending(placed):
		var gone := mending_cost(placed)
		for id in gone:
			if back.has(id):
				back[id] = maxi(back[id] - gone[id], 0)
	return back
