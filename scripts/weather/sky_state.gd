class_name SkyState
extends RefCounted
## The weather over the island at one moment. It is the same everywhere; whether rain or
## snow falls depends on how cold a place is.

## 0 is a clear sky, 1 is closed cover.
var cloud: float = 0.0
## What falls, 0 dry, 1 a downpour.
var falling: float = 0.0
## Thunder, from 0 to 1.
var storm: float = 0.0
var fog: float = 0.0
## 0 is still, 1 is a gale.
var wind: float = 0.0
## Where the wind blows to, in radians.
var wind_angle: float = 0.0
## Degrees that the air is warmer or colder than usual for the day.
var shift_c: float = 0.0


## The share that falls as snow at an air temperature.
static func snow_share(air_c: float) -> float:
	return smoothstep(2.0, -0.5, air_c)


func rain_at(air_c: float) -> float:
	return falling * (1.0 - snow_share(air_c))


func snow_at(air_c: float) -> float:
	return falling * snow_share(air_c)


func wind_direction() -> Vector2:
	return Vector2.from_angle(wind_angle)


## In a word or two, for the display.
func describe(air_c: float) -> String:
	var is_snow := snow_share(air_c) > 0.5
	if falling > 0.55 and wind > 0.6:
		return "Snowstorm" if is_snow else ("Thunderstorm" if storm > 0.3 else "Storm")
	if storm > 0.3 and falling > 0.1:
		return "Thunderstorm" if not is_snow else "Heavy snow"
	if falling > 0.55:
		return "Heavy snow" if is_snow else "Heavy rain"
	if falling > 0.05:
		return "Snow" if is_snow else ("Rain" if falling > 0.22 else "Light rain")
	if fog > 0.4:
		return "Fog"
	if wind > 0.62:
		return "Strong wind"
	if cloud > 0.75:
		return "Overcast"
	return "Cloudy" if cloud > 0.38 else "Clear"
