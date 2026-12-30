class_name Weather
extends RefCounted
## The weather now, and what it has left on the ground. Follows the clock, however far it
## has moved, and always comes to the same result for the same seed and time.

## A world without records looks back this many days, which is enough for any snow.
const LOOK_BACK_DAYS := 40

var plan: WeatherPlan
var ground := GroundWeather.new()
var now := SkyState.new()
## Development only: replaces the plan while it is set.
var forced: SkyState

var _clock: WorldClock
var _sampler: TerrainSampler


func _init(clock: WorldClock, sampler: TerrainSampler) -> void:
	_clock = clock
	_sampler = sampler
	plan = WeatherPlan.new(sampler.world_seed)
	advance()


func sky_at(minutes: float) -> SkyState:
	if forced != null:
		return forced
	return plan.at(minutes / WorldClock.MINUTES_PER_HOUR, _clock.year_at(minutes), _clock.sun_hour_at(minutes))


## Catches up with the clock.
func advance() -> void:
	now = sky_at(_clock.total_minutes)
	var today := floori(_clock.total_minutes / WorldClock.MINUTES_PER_HOUR)
	ground.hour = maxi(ground.hour, today - LOOK_BACK_DAYS * 24)
	while ground.hour < today:
		var middle := (ground.hour + 0.5) * WorldClock.MINUTES_PER_HOUR
		ground.step(sky_at(middle), _clock.year_at(middle), _clock.sun_hour_at(middle))


func warmth_of(at: Vector3) -> float:
	return clampf(_sampler.warmth(at.x, at.z, at.y), 0.0, 1.0)


func air_c(at: Vector3) -> float:
	return Climate.air_c(warmth_of(at), _clock.year(), _clock.sun_hour(), now)


## At another time than now, for everything that catches up.
func air_c_at(warmth: float, minutes: float) -> float:
	return Climate.air_c(warmth, _clock.year_at(minutes), _clock.sun_hour_at(minutes), sky_at(minutes))


func to_data() -> Dictionary:
	return ground.to_data()


## Call after the clock was set. Without records the past is worked out again.
func load_data(data: Variant) -> void:
	ground = GroundWeather.new()
	if data is Dictionary:
		ground.load_data(data)
	if ground.hour > floori(_clock.total_minutes / WorldClock.MINUTES_PER_HOUR):
		ground = GroundWeather.new()
	if not ground.knows_ice:
		ground.ice = _ice_after(ground.hour)
		ground.knows_ice = true
	advance()


## The ice that the weather of the last weeks has left by then.
func _ice_after(hour: int) -> PackedFloat32Array:
	var past := GroundWeather.new()
	past.hour = maxi(hour - LOOK_BACK_DAYS * 24, 0)
	while past.hour < hour:
		var middle := (past.hour + 0.5) * WorldClock.MINUTES_PER_HOUR
		past.step(sky_at(middle), _clock.year_at(middle), _clock.sun_hour_at(middle))
	return past.ice
