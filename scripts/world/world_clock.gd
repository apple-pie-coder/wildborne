class_name WorldClock
extends RefCounted
## In-game time. Everything that depends on time reads it from here.
##
## There are two times. The clock moves sun, seasons, weather and fires, and one day of it
## takes two real hours. Lived time is what bodies, plants, animals and work go by: one
## minute for every second played. During sleep both pass alike.

signal hour_passed(day: int, hour: int)
## The same for lived time. `clock_hour` is the hour of the day it fell into.
signal hour_lived(day: int, hour: int, clock_hour: int)

const MINUTES_PER_HOUR := 60.0
const MINUTES_PER_DAY := 1440.0
## A hundred years. No save is older.
const LATEST := 1440.0 * 36500.0
const FIRST_MORNING := 8.0 * MINUTES_PER_HOUR

## Real minutes for one full day and night. The same for every game, there is no setting.
const DAY_LENGTH_MINUTES := 120.0
const LIVED_PER_SECOND := 1.0
## Minutes on the clock for every lived one while awake.
const RATE := MINUTES_PER_DAY / (DAY_LENGTH_MINUTES * 60.0) / LIVED_PER_SECOND

## Only tests and the console change this.
var day_length_minutes: float = DAY_LENGTH_MINUTES
## Days in each of the four seasons. Chosen when a world begins.
var season_days: int = Calendar.USUAL_SEASON_DAYS
## Minutes since midnight before the first day.
var total_minutes: float = FIRST_MORNING
## How much more time was lived than the clock shows.
var ahead_minutes: float = 0.0
## The sun stands still while work and plants go on.
var is_stopped: bool = false


## Moves time on by real seconds and returns the in-game hours that passed.
func advance(real_seconds: float) -> float:
	var minutes := real_seconds * MINUTES_PER_DAY / (day_length_minutes * 60.0)
	var lived := maxf(minutes, real_seconds * LIVED_PER_SECOND)
	if is_stopped:
		minutes = 0.0
	_move(minutes, lived)
	return minutes / MINUTES_PER_HOUR


## Both times by the same, as in sleep.
func advance_minutes(minutes: float) -> void:
	_move(minutes, minutes)


## Time that was spent awake but is not played through, such as a long walk.
func advance_lived(minutes: float) -> void:
	_move(minutes * RATE, minutes)


func lived_minutes() -> float:
	return total_minutes + ahead_minutes


func lived_day() -> int:
	return floori(lived_minutes() / MINUTES_PER_DAY) + 1


func _move(minutes: float, lived: float) -> void:
	if minutes <= 0.0 and lived <= 0.0:
		return
	var before := floori(total_minutes / MINUTES_PER_HOUR)
	var lived_before := floori(lived_minutes() / MINUTES_PER_HOUR)
	total_minutes += minutes
	ahead_minutes += lived - minutes
	for passed in range(before + 1, floori(total_minutes / MINUTES_PER_HOUR) + 1):
		hour_passed.emit(floori(passed / 24.0) + 1, posmod(passed, 24))
	for passed in range(lived_before + 1, floori(lived_minutes() / MINUTES_PER_HOUR) + 1):
		hour_lived.emit(floori(passed / 24.0) + 1, posmod(passed, 24), posmod(floori(passed - ahead_minutes / MINUTES_PER_HOUR), 24))


func day() -> int:
	return floori(total_minutes / MINUTES_PER_DAY) + 1


## Hour of the day with a fraction, 0 up to 24.
func hour() -> float:
	return fposmod(total_minutes, MINUTES_PER_DAY) / MINUTES_PER_HOUR


func clock_text() -> String:
	var minutes := floori(fposmod(total_minutes, MINUTES_PER_DAY))
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


## How far the year has come, 0 on the first day of spring.
func year() -> float:
	return year_at(total_minutes)


func year_at(minutes: float) -> float:
	return fposmod(minutes / (MINUTES_PER_DAY * season_days * 4.0), 1.0)


func season() -> Calendar.Season:
	return Calendar.season_of(year())


## Day of the season, beginning with 1.
func day_of_season() -> int:
	return posmod(day() - 1, season_days) + 1


## The hour as the sun has it; see Calendar.
func sun_hour() -> float:
	return sun_hour_at(total_minutes)


func sun_hour_at(minutes: float) -> float:
	return Calendar.sun_hour(fposmod(minutes, MINUTES_PER_DAY) / MINUTES_PER_HOUR, year_at(minutes))


func sunrise() -> float:
	return Calendar.around(Calendar.SUNRISES, year())


func sunset() -> float:
	return Calendar.around(Calendar.SUNSETS, year())


func part_of_day() -> String:
	var now := sun_hour()
	if now < 5.0 or now >= 21.0:
		return "Night"
	if now < 7.5:
		return "Dawn"
	if now < 12.0:
		return "Morning"
	if now < 17.5:
		return "Afternoon"
	return "Dusk" if now >= 19.0 else "Evening"
