class_name Presence
extends RefCounted
## The player as animals notice them: where, how visible, how loud, and with what fire.

## Where the wind blows to.
var wind := Vector2(0.8, 0.6)
## Rain and gales swallow sounds and scents, 0 to 1.
var din: float = 0.0

var at := Vector3.ZERO
var velocity := Vector3.ZERO
var facing := Vector3.FORWARD
## 1 stands in the open, 0 cannot be seen at all.
var visibility: float = 1.0
## How far the steps carry, in metres, for ordinary ears.
var loudness_m: float = 0.0
## A single noise such as an axe blow, fading quickly.
var noise_m: float = 0.0
## What is held out in the open hand, for animals that like it.
var offers: StringName = &""
## On the back of one, which moves out of everybody's way by itself.
var is_riding: bool = false
## Holds something that burns.
var has_flame: bool = false
## 0 is healthy, 1 nearly dead. Hunters notice.
var weakness: float = 0.0
var is_dead: bool = false
## Down on the ground, where tracks are easier to read.
var is_crouching: bool = false
var is_asleep: bool = false
## On a long way that passes quickly. `at` is where on the way.
var is_travelling: bool = false
## Behind walls and a shut door.
var is_sheltered: bool = false
## Hunters leave newcomers alone for a while.
var is_spared: bool = false
## Daylight, 0 to 1.
var light: float = 1.0
## Nobody sees, hears or smells anything.
var is_hidden: bool = false


## How strongly an animal at `from`, looking along `facing`, notices it, from 0 to 1 by
## eyes, ears and nose.
func noticed_by(kind: SpeciesDefinition, from: Vector3, facing: Vector3) -> Vector3:
	if is_hidden:
		return Vector3.ZERO
	var away := Vector2(at.x - from.x, at.z - from.z)
	var gap := away.length()
	var way := away / maxf(gap, 0.01)
	var sight := 0.0
	var reach := kind.sight_m * lerpf(kind.night_sight, 1.0, light) * visibility
	if gap < reach:
		var angle := acos(clampf(way.dot(Vector2(facing.x, facing.z)), -1.0, 1.0))
		# The edges of the view are dim.
		sight = (1.0 - gap / reach) * (1.0 - smoothstep(0.8, 1.05, angle / deg_to_rad(kind.view_degrees * 0.5)))
	var sound := maxf(loudness_m, noise_m) * kind.hearing * (1.0 - 0.55 * din)
	var hearing := clampf(1.0 - gap / sound, 0.0, 1.0) if sound > 0.0 else 0.0
	var smell := 0.0
	if kind.smell_m > 0.0 and gap < kind.smell_m:
		# The wind carries the scent from the player towards those behind them.
		smell = (1.0 - gap / kind.smell_m) * smoothstep(0.35, 0.9, (-way).dot(wind)) * (1.0 - 0.6 * din)
	return Vector3(sight, hearing, smell)
