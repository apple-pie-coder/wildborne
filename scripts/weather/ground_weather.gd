class_name GroundWeather
extends RefCounted
## Snow and wet on the ground and ice on still water, from the weather of every past hour. Places are told apart
## by how warm they are on average, so a short list serves the whole island.

const BANDS := 32
## Snow of 1 covers everything knee-high; more does not gather.
const SNOW_PER_HOUR := 0.15
const MELT_PER_DEGREE := 0.011
const SOAK_PER_HOUR := 0.55
const DRY_PER_HOUR := 0.045
## Ice in metres grows the slower, the thicker it is: it keeps the cold away from the water.
const FREEZES := 0.0000165
const THAWS_PER_DEGREE := 0.00042
const THICKEST := 0.6

## Whole hours already counted.
var hour: int = 0
## Off after reading a save from before there was ice.
var knows_ice: bool = true
var snow := PackedFloat32Array()
var wet := PackedFloat32Array()
## Metres of it on a lake.
var ice := PackedFloat32Array()


func _init() -> void:
	ice.resize(BANDS)
	snow.resize(BANDS)
	wet.resize(BANDS)


static func warmth_of(band: int) -> float:
	return float(band) / (BANDS - 1)


## One hour, with the sky and the sun as they were in its middle.
func step(sky: SkyState, year: float, sun_hour: float) -> void:
	hour += 1
	for band in BANDS:
		var air := Climate.air_c(warmth_of(band), year, sun_hour, sky)
		var melting := maxf(air - 0.3, 0.0) * MELT_PER_DEGREE * (1.0 + sky.rain_at(air) * 2.0)
		var melted := minf(snow[band], melting)
		snow[band] = clampf(snow[band] - melted + sky.snow_at(air) * SNOW_PER_HOUR, 0.0, 1.0)
		var drying := DRY_PER_HOUR * (0.4 + maxf(air, 0.0) * 0.07) * (0.6 + sky.wind) * (1.0 - 0.6 * sky.cloud)
		if air < 0.0:
			ice[band] = minf(sqrt(ice[band] * ice[band] - 2.0 * FREEZES * air), THICKEST)
		else:
			ice[band] = maxf(ice[band] - air * THAWS_PER_DEGREE * (1.0 + sky.rain_at(air)), 0.0)
		wet[band] = clampf(wet[band] + sky.rain_at(air) * SOAK_PER_HOUR + melted * 1.5 - drying, 0.0, 1.0)


func snow_at(warmth: float) -> float:
	return _between(snow, warmth)


func wet_at(warmth: float) -> float:
	return _between(wet, warmth)


func ice_at(warmth: float) -> float:
	return _between(ice, warmth)


func to_data() -> Dictionary:
	var round_off := func(value: float) -> float: return snappedf(value, 0.00001)
	return {"hour": hour, "snow": Array(snow).map(round_off), "wet": Array(wet).map(round_off), "ice": Array(ice).map(round_off)}


## Returns false when the data cannot be used. Then nothing was changed.
func load_data(data: Dictionary) -> bool:
	var at: Variant = data.get("hour")
	if not (at is float or at is int) or at < 0:
		return false
	for list: Variant in [data.get("snow"), data.get("wet")]:
		if not _is_list(list):
			return false
	hour = int(at)
	snow = PackedFloat32Array(data["snow"])
	wet = PackedFloat32Array(data["wet"])
	knows_ice = _is_list(data.get("ice"))
	if knows_ice:
		ice = PackedFloat32Array(data["ice"])
	return true


static func _is_list(list: Variant) -> bool:
	return list is Array and (list as Array).size() == BANDS and (list as Array).all(func(value: Variant) -> bool: return (value is float or value is int) and value >= 0.0 and value <= 1.0)


static func _between(values: PackedFloat32Array, warmth: float) -> float:
	var at := clampf(warmth, 0.0, 1.0) * (BANDS - 1)
	var i := mini(int(at), BANDS - 2)
	return lerpf(values[i], values[i + 1], at - i)
