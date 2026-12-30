class_name Assault
extends RefCounted
## How an animal goes for a person, one readable step after the other: it comes close, waits for
## its turn, shows what is coming, rushes in a line, and gets its breath back. Pure rules and
## times, so that all of it can be tested without a world.

enum Step { NEAR, CIRCLE, WARN, RUSH, REST, REEL }

## Those without a turn keep about this far from the person.
const WAITS_AT := 4.8
const TOO_FAR := 8.5
## Metres to the side at which a rush passes a person by, on top of the animal's own width.
const PERSON_WIDTH := 0.34
const TALLEST_STEP := 1.4
## Seconds for which a well timed block keeps it from doing anything, and seconds after a shock
## in which no other blow does the same.
const TURNED_FOR := 1.5
const STEADY_FOR := 2.6
## Running into something solid stops a heavy animal longer.
const STUNNED_FOR := 1.9
const AFTER_SHOCK := 0.6
const LONGEST_RUSH := 2.6

var step := Step.NEAR
## Seconds in the present step.
var spent: float = 0.0
## Metres the rush has covered and will cover at most.
var covered: float = 0.0
var length: float = 0.0
## The rush has met the person, and is over.
var has_met: bool = false
var _lasts: float = 0.0
var _steady: float = 0.0
var _was_struck: bool = false


## What matters about the person at this moment, seen from the animal.
class Sight:
	var gap: float = INF
	## Metres ahead of the animal and to its side.
	var along: float = INF
	var aside: float = 0.0
	## Height of the person above it.
	var above: float = 0.0
	## A wall or a drop is between them.
	var is_barred: bool = false
	## They run away from it.
	var is_leaving: bool = false
	## The herd lets this one go.
	var has_turn: bool = true

	func is_within_reach() -> bool:
		return absf(above) < TALLEST_STEP and not is_barred


## Goes on by one frame. `moved` is what the animal covered, `is_stopped` that something solid stands in its way.
func advance(delta: float, kind: SpeciesDefinition, sight: Sight, moved: float = 0.0, is_stopped: bool = false) -> Step:
	spent += delta
	_steady = maxf(_steady - delta, 0.0)
	match step:
		Step.NEAR:
			if sight.is_within_reach() and sight.has_turn and sight.gap < kind.rush_from_m:
				_go(Step.WARN)
			elif not sight.has_turn and sight.gap < WAITS_AT + 1.0:
				_go(Step.CIRCLE)
		Step.CIRCLE:
			if sight.has_turn or sight.gap > TOO_FAR:
				_go(Step.NEAR)
		Step.WARN:
			if sight.gap > kind.rush_from_m * 1.8 or not sight.is_within_reach():
				_go(Step.NEAR)
			elif spent >= kind.warn_seconds:
				_go(Step.RUSH)
				length = sight.gap + kind.rush_past_m
		Step.RUSH:
			covered += moved
			if touches(kind, sight):
				has_met = true
			elif is_stopped:
				reel(STUNNED_FOR if kind.shoves_m > 1.0 else TURNED_FOR, true)
			elif covered >= length or spent > LONGEST_RUSH:
				finish(kind, false)
		Step.REST, Step.REEL:
			if spent >= _lasts:
				# After a shock it still needs a moment to come round.
				_go(Step.REST if step == Step.REEL else Step.NEAR)
				# A blow makes it more careful than running into something.
				_lasts = kind.rest_seconds if _was_struck else AFTER_SHOCK
	return step


## Whether the rush meets the person now. Whoever stands beside the line is passed by.
static func touches(kind: SpeciesDefinition, sight: Sight) -> bool:
	return sight.is_within_reach() and sight.along > -0.2 and sight.along < kind.bite_reach_m * 0.85 and absf(sight.aside) < kind.radius_m + PERSON_WIDTH


## The rush met somebody, who took it or stopped it.
func finish(kind: SpeciesDefinition, was_turned: bool) -> void:
	has_met = false
	if was_turned:
		reel(TURNED_FOR, true)
	else:
		_go(Step.REST)
		_lasts = kind.rest_seconds


## Thrown off balance by a blow. Returns whether that worked. One hit after the other does not hold it for ever.
func reel(seconds: float, always: bool = false) -> bool:
	if not always and _steady > 0.0:
		return false
	_was_struck = not always
	_go(Step.REEL)
	_lasts = seconds
	_steady = seconds + STEADY_FOR
	return true


func start_over() -> void:
	if step != Step.REEL:
		_go(Step.NEAR)


## It has the turn of its herd until this is through.
func is_at_it() -> bool:
	return step == Step.WARN or step == Step.RUSH


## It goes where it goes, and does not look for a way round.
func is_set() -> bool:
	return step == Step.WARN or step == Step.RUSH or step == Step.REEL


func _go(to: Step) -> void:
	step = to
	spent = 0.0
	covered = 0.0
	has_met = false
