class_name Calendar
extends RefCounted
## Seasons, and how long the days are in them. The year begins with spring. A year is a
## number from 0 up to 1, so everything here works for seasons of any length.

enum Season { SPRING, SUMMER, AUTUMN, WINTER }

const NAMES: PackedStringArray = ["Spring", "Summer", "Autumn", "Winter"]
const USUAL_SEASON_DAYS := 10
## Season lengths a player can choose from, in days.
const LENGTHS: PackedInt32Array = [5, 10, 20]

## Eight values around the year, from the first day of spring on, two for each season.
const SUNRISES: PackedFloat32Array = [6.4, 5.9, 5.2, 4.8, 5.4, 6.4, 7.4, 8.0]
const SUNSETS: PackedFloat32Array = [19.6, 20.1, 20.8, 21.2, 20.6, 19.6, 18.6, 18.0]
## Degrees warmer or colder than the place is on average.
const WARMTH_C: PackedFloat32Array = [-1.5, 1.5, 4.5, 7.0, 4.0, -0.5, -7.0, -11.0]
## How high the sun climbs at noon, 1 is straight overhead.
const NOON_HEIGHTS: PackedFloat32Array = [0.80, 0.88, 0.95, 0.97, 0.88, 0.72, 0.55, 0.48]


static func season_of(year: float) -> Season:
	return clampi(floori(fposmod(year, 1.0) * 4.0), 0, 3) as Season


## Goes smoothly through a list of values that lie evenly around the year.
static func around(values: PackedFloat32Array, year: float) -> float:
	var at := fposmod(year, 1.0) * values.size()
	var i := int(at)
	var n := values.size()
	return cubic_interpolate(values[i % n], values[(i + 1) % n], values[(i + n - 1) % n], values[(i + 2) % n], at - i)


## The hour in which the sun would stand as high if every day lasted from 6 to 20. All that
## goes by light and dark follows it, so that nights grow longer for the animals as well.
static func sun_hour(hour: float, year: float) -> float:
	var up := around(SUNRISES, year)
	var down := around(SUNSETS, year)
	if hour >= up and hour <= down:
		return lerpf(DayNight.SUNRISE, DayNight.SUNSET, (hour - up) / (down - up))
	var night := fposmod(hour - down, 24.0) / (24.0 - down + up)
	return fposmod(DayNight.SUNSET + night * (24.0 - DayNight.SUNSET + DayNight.SUNRISE), 24.0)
