class_name GardenState
extends RefCounted
## One bed of soil as numbers: how wet and rich it is, and what grows in it. Needs no
## scene, so it can be tested directly and moved on by hours at once.

signal changed

## What an hour of downpour and an hour of mild air do to the soil.
const RAIN_PER_HOUR := 0.45
const DRIES_PER_HOUR := 0.02
## Soil drier than the first stops all growth, wetter than the second is enough.
const THIRSTY := Vector2(0.04, 0.30)
## Days without a drop, or in hard frost, until a plant is dead.
const DIES_OF_THIRST_DAYS := 1.6
const DIES_OF_FROST_DAYS := 0.8
const HEALS_DAYS := 2.0
## Soil at rest gets richer by itself, up to a point.
const RESTS_PER_DAY := 0.03
const RESTED := 0.6
const COMPOST := 0.4
## Days until plants that a storm pressed down stand upright again, and what lying costs them:
## a share of their growth and of the harvest. Shoots that just came up only bend.
const STANDS_UP_DAYS := 2.5
const LYING_COSTS := Vector2(0.6, 0.35)
const SHOOTS := 0.12
## Bushes keep their wood after the harvest.
const BUSH_LEFT := 0.6
## Growth is told in this many steps, so that nobody redraws a bed all the time.
const LOOKS := 40.0

var crop: CropDefinition
## 0 was sown just now, 1 is ripe.
var growth: float = 0.0
## 1 is well, 0 is dead.
var health: float = 1.0
## How far a storm has pressed the plants down: 0 they stand, 1 they lie flat.
var lodged: float = 0.0
var moisture: float = 0.35
var fertility: float = 0.6
## Harvests so far. Makes each of them a different one.
var harvests: int = 0
## Shorter seasons let everything grow faster.
var haste: float = 1.0
var _has_borne: bool = false


## `rain` is what really falls on it, `air_c` the air around it, and `pressed` how far a storm
## pushes the plants down in this time.
func advance(minutes: float, rain: float, air_c: float, pressed: float = 0.0) -> void:
	var before := _look()
	var days := minutes / WorldClock.MINUTES_PER_DAY
	var drying := DRIES_PER_HOUR * lerpf(0.35, 1.9, clampf(air_c / 28.0, 0.0, 1.0))
	moisture = clampf(moisture + (rain * RAIN_PER_HOUR - drying) * days * 24.0, 0.0, 1.0)
	if crop == null:
		if fertility < RESTED:
			fertility = minf(fertility + RESTS_PER_DAY * days, RESTED)
	elif not is_dead():
		growth = minf(growth + pace(air_c) * days, 1.0)
		lodged = clampf(lodged + (pressed if growth > SHOOTS else 0.0) - days / STANDS_UP_DAYS, 0.0, 1.0)
		var harm := 0.0
		if moisture <= 0.0:
			harm += 1.0 / DIES_OF_THIRST_DAYS
		if air_c < crop.frost_c:
			harm += 1.0 / DIES_OF_FROST_DAYS
		health = clampf(health + (-harm if harm > 0.0 else 1.0 / HEALS_DAYS) * days, 0.0, 1.0)
	if _look() != before:
		changed.emit()


## Growth per day at an air temperature.
func pace(air_c: float) -> float:
	if crop == null or is_dead():
		return 0.0
	var days := crop.days if not _has_borne else crop.bears_again_days / (1.0 - BUSH_LEFT)
	var water := smoothstep(THIRSTY.x, THIRSTY.y, moisture)
	var warmth := smoothstep(crop.lowest_c, crop.best_c, air_c)
	return haste / days * water * warmth * lerpf(0.55, 1.1, fertility) * (1.0 - LYING_COSTS.x * lodged)


func is_empty() -> bool:
	return crop == null


func is_dead() -> bool:
	return crop != null and health <= 0.0


func is_flattened() -> bool:
	return crop != null and lodged > 0.3 and not is_dead()


func is_ripe() -> bool:
	return crop != null and growth >= 1.0 and not is_dead()


## Takes the seeds from the pack. Returns what is wrong, or nothing.
func sow(wanted: CropDefinition, from: Inventory) -> String:
	if crop != null:
		return "Something grows here already"
	if not from.remove(wanted.seed_item, wanted.seeds_needed):
		return "You need %d of them" % wanted.seeds_needed
	crop = wanted
	growth = 0.0
	health = 1.0
	lodged = 0.0
	_has_borne = false
	changed.emit()
	return ""


## False when the soil takes no more.
func water(amount: float) -> bool:
	if moisture > 0.95:
		return false
	moisture = minf(moisture + amount, 1.0)
	changed.emit()
	return true


func feed() -> bool:
	if fertility > 0.95:
		return false
	fertility = minf(fertility + COMPOST, 1.0)
	changed.emit()
	return true


## What a ripe bed gives. Good soil and a healthy plant give more. The same bed always
## gives the same for one harvest, whatever was loaded in between.
func harvest(dice: int) -> Dictionary[ItemDefinition, int]:
	var given: Dictionary[ItemDefinition, int] = {}
	if not is_ripe():
		return given
	var random := RandomNumberGenerator.new()
	random.seed = hash([dice, harvests, crop.id])
	var care := lerpf(0.6, 1.0, health) * lerpf(0.7, 1.2, fertility) * (1.0 - LYING_COSTS.y * lodged)
	for part in crop.yields:
		var amount := random.randi_range(part.minimum, part.maximum)
		if random.randf() < part.chance and amount > 0:
			given[part.item] = given.get(part.item, 0) + maxi(roundi(amount * care), 1)
	harvests += 1
	lodged = 0.0
	fertility = clampf(fertility - crop.takes, 0.0, 1.0)
	if crop.bears_again_days > 0.0:
		_has_borne = true
		growth = BUSH_LEFT
		health = 1.0
	else:
		crop = null
		growth = 0.0
	changed.emit()
	return given


func clear() -> void:
	crop = null
	growth = 0.0
	health = 1.0
	lodged = 0.0
	changed.emit()


## In words: what it looks like, and what it needs most. `per_day` is how much it grows in
## a day and a night at this time of the year.
func describe(air_c: float, per_day: float) -> PackedStringArray:
	var soil := "The soil is dry." if moisture < THIRSTY.x + 0.06 else ("The soil is damp." if moisture < 0.7 else "The soil is wet.")
	if crop == null:
		return ["Ready for seeds. " + soil, "Poor soil gives little. Spread compost." if fertility < 0.35 else ""]
	if is_dead():
		return ["The %s has died." % crop.display_name.to_lower(), "Clear the bed and sow again."]
	if is_ripe():
		return ["Ripe.", "A storm has flattened it. Some of the harvest is lost." if is_flattened() else ""]
	var stage := "Just sown" if growth < 0.12 else ("Small plants" if growth < 0.4 else ("Growing well" if growth < 0.8 else "Almost ripe"))
	var need := ""
	if moisture < THIRSTY.x + 0.06:
		need = "It needs water now."
	elif air_c < crop.frost_c:
		need = "The frost is killing it."
	elif air_c < crop.lowest_c + 1.0:
		need = "It is too cold for it to grow."
	elif is_flattened():
		need = "A storm has flattened it. It stands up again within days. A fence or a wall on the windy side protects it."
	elif fertility < 0.3:
		need = "The soil is poor. Compost would help."
	else:
		var left := (1.0 - growth) / maxf(per_day, 0.01)
		# In time the player feels: lived minutes are seconds.
		var wait := left * WorldClock.MINUTES_PER_DAY / (60.0 * WorldClock.LIVED_PER_SECOND)
		need = "About %s left, less when you sleep. Keep it watered." % ("%d minutes" % maxi(ceili(wait / 5.0) * 5, 5) if wait < 100.0 else "%d hours" % roundi(wait / 60.0)) if left < 30.0 else "It hardly grows at this time of the year."
	return ["%s. %s" % [stage, soil], need]


func to_data() -> Dictionary:
	return {"crop": String(crop.id) if crop != null else "", "growth": growth, "health": health, "moisture": moisture,
		"fertility": fertility, "harvests": harvests, "borne": _has_borne, "lodged": lodged}


func load_data(data: Variant) -> void:
	if not data is Dictionary:
		return
	crop = CropDefinition.find(Saved.name(data, "crop"))
	growth = Saved.number(data, "growth", 0.0, 0.0, 1.0)
	health = Saved.number(data, "health", 1.0, 0.0, 1.0)
	moisture = Saved.number(data, "moisture", moisture, 0.0, 1.0)
	fertility = Saved.number(data, "fertility", fertility, 0.0, 1.0)
	harvests = Saved.whole(data, "harvests", 0, 0)
	lodged = Saved.number(data, "lodged", 0.0, 0.0, 1.0) if crop != null else 0.0
	_has_borne = Saved.flag(data, "borne") and crop != null and crop.bears_again_days > 0.0
	changed.emit()


func _look() -> Vector4i:
	return Vector4i(floori(growth * LOOKS), roundi(moisture * 20.0), roundi(health * 10.0) + 100 * roundi(lodged * 10.0), int(is_ripe()))
