class_name WorldClock
extends RefCounted
## In-game time. Everything that depends on time reads it from here.

signal hour_passed(day: int, hour: int)

const MINUTES_PER_HOUR := 60.0
const MINUTES_PER_DAY := 1440.0
const FIRST_MORNING := 8.0 * MINUTES_PER_HOUR

## Real minutes for one full day and night.
var day_length_minutes: float = 24.0
## Minutes since midnight before the first day.
var total_minutes: float = FIRST_MORNING


## Moves time on by real seconds and returns the in-game hours that passed.
func advance(real_seconds: float) -> float:
	var minutes := real_seconds * MINUTES_PER_DAY / (day_length_minutes * 60.0)
	advance_minutes(minutes)
	return minutes / MINUTES_PER_HOUR


func advance_minutes(minutes: float) -> void:
	if minutes <= 0.0:
		return
	var before := floori(total_minutes / MINUTES_PER_HOUR)
	total_minutes += minutes
	for passed in range(before + 1, floori(total_minutes / MINUTES_PER_HOUR) + 1):
		hour_passed.emit(floori(passed / 24.0) + 1, posmod(passed, 24))


func day() -> int:
	return floori(total_minutes / MINUTES_PER_DAY) + 1


## Hour of the day with a fraction, 0 up to 24.
func hour() -> float:
	return fposmod(total_minutes, MINUTES_PER_DAY) / MINUTES_PER_HOUR


func clock_text() -> String:
	var minutes := floori(fposmod(total_minutes, MINUTES_PER_DAY))
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


func part_of_day() -> String:
	var now := hour()
	if now < 5.0 or now >= 21.0:
		return "Night"
	if now < 7.5:
		return "Dawn"
	if now < 12.0:
		return "Morning"
	if now < 17.5:
		return "Afternoon"
	return "Dusk" if now >= 19.0 else "Evening"
