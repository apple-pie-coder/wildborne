class_name Sleeper
extends Node
## Sleep: time runs fast while the needs go on, until morning or until something is wrong.

signal began
signal ended(reason: String)

## In-game hours that pass in one real second.
const PACE := 0.9
const MORNING := 6.2
const EVENING := 19.5
const LONGEST_HOURS := 14.0
const TIRED_BELOW := 85.0
## Whoever sleeps wakes up when a need falls this low.
const WAKES_AT := 12.0

var is_asleep: bool = false

var _body: SurvivalState
var _clock: WorldClock
var _slept: float = 0.0
var _health: float


func setup(body: SurvivalState, clock: WorldClock) -> void:
	_body = body
	_clock = clock


## Why it is not possible to sleep now, or nothing.
func problem() -> String:
	var needs: Array[Array] = [[_body.thirst, "You are too thirsty to sleep"], [_body.hunger, "You are too hungry to sleep"], [_body.warmth, "It is too cold to sleep"]]
	for need in needs:
		if need[0] <= WAKES_AT + 3.0:
			return need[1]
	if _body.rest >= TIRED_BELOW and not is_night():
		return "You are not tired"
	return ""


func is_night() -> bool:
	return _clock.hour() >= EVENING or _clock.hour() < MORNING


func begin(comfort: float) -> bool:
	if is_asleep or _body.is_dead or not problem().is_empty():
		return false
	is_asleep = true
	_slept = 0.0
	_health = _body.health
	_body.comfort = comfort
	began.emit()
	return true


## In-game hours to pass in this frame, instead of the clock's own.
func hours(delta: float) -> float:
	return minf(delta, 0.1) * PACE


## Call after the needs have moved on.
func watch(passed: float) -> void:
	_slept += passed
	if _body.is_dead:
		end("")
	elif _body.health < _health - 1.0:
		end("Pain wakes you")
	elif _body.warmth <= WAKES_AT:
		end("You wake up shivering")
	elif _body.thirst <= WAKES_AT:
		end("Thirst wakes you")
	elif _body.hunger <= WAKES_AT:
		end("Hunger wakes you")
	elif _slept >= LONGEST_HOURS or (_body.rest >= 99.5 and not is_night()):
		end("You wake up rested" if _body.rest > 70.0 else "You wake up, still tired")


func end(reason: String) -> void:
	if is_asleep:
		is_asleep = false
		ended.emit(reason)
