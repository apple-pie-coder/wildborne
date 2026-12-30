class_name SpeciesDefinition
extends Resource
## One kind of animal: its body, its senses, how it lives, where, and what it leaves
## behind. Every rule about a species is a number here, never a check for its name.

enum Medium { LAND, SURFACE, UNDERWATER }
## What it does about a person who comes near.
enum Temper { SHY, DEFENSIVE, HUNTER }
## Which mark its feet leave, in the order of the picture.
enum Track { HOOF, PAW, HARE, NONE }

@export var id: StringName
@export var display_name: String = ""
@export var medium := Medium.LAND
@export var temper := Temper.SHY

@export_group("Body")
## Different looks, for example stag and doe. Members of a herd take them in turn.
@export var models: Array[PackedScene] = []
@export var coat: String = ""
@export var length_m: float = 1.0
@export var height_m: float = 1.0
@export var radius_m: float = 0.3
@export var health: float = 40.0
## Metres per second.
@export var walk_speed: float = 1.0
@export var trot_speed: float = 3.0
@export var run_speed: float = 9.0
## Radians per second at a walk.
@export var turn_speed: float = 3.0
## Seconds it can run before it tires.
@export var stamina: float = 25.0
## Speed every clip was made at. Playback follows the real speed, so feet stay put.
@export var clip_speeds: Dictionary[StringName, float] = {}
@export var size_variation: float = 0.06
@export var track := Track.NONE
@export var track_size_m: float = 0.08

@export_group("Senses")
## How far it sees a standing person in daylight, and the width of its view.
@export var sight_m: float = 60.0
@export_range(30.0, 360.0) var view_degrees: float = 280.0
## 1 hears as well as a deer.
@export var hearing: float = 1.0
@export var smell_m: float = 40.0
## 1 sees by night as well as by day.
@export_range(0.0, 1.0) var night_sight: float = 0.5
## Sounds of this animal. Empty ones are left out.
@export var call_sound: StringName = &""
@export var alarm_sound: StringName = &""
@export var hurt_sound: StringName = &""
@export var rush_sound: StringName = &""

@export_group("Life")
## How awake it is in each of eight parts of the day, three hours each, from midnight.
@export var activity: PackedFloat32Array = [0.5, 0.8, 1.0, 0.6, 0.4, 0.5, 1.0, 0.7]
@export var herd_size := Vector2i(1, 1)
## Animals per square kilometre where a biome suits it best.
@export var density: Dictionary[StringName, float] = {}
## How much woodland or open ground it likes: -1 only open, 0 both, 1 only woods.
@export_range(-1.0, 1.0) var likes_woods: float = 0.0
## Per square kilometre of water, for those that live there.
@export var density_on_water: float = 0.0
@export var salt_water: bool = false

@export_group("Numbers")
## Young per animal and year when there is room for all.
@export var births_per_year: float = 0.8
## Share of the births in spring, summer, autumn and winter. Adds up to 4.
@export var birth_seasons := Vector4(2.6, 1.2, 0.2, 0.0)
## Deaths per animal and year without anyone hunting it.
@export var deaths_per_year: float = 0.15
## Share that looks for a better place each day when home is crowded.
@export_range(0.0, 0.3, 0.001) var roams: float = 0.02
## Species id to how much of a year's food one of them is. Empty for those that eat plants.
@export var prey: Dictionary[StringName, float] = {}
## How many of each prey it would take in a year if they were everywhere.
@export var kills_per_year: float = 0.0

@export_group("Danger")
@export var bite_damage: float = 0.0
@export var bite_reach_m: float = 1.1
@export var bite_seconds: float = 1.4
## Comes this close before it charges, when it does not hunt.
@export var charge_distance_m: float = 0.0
@export var fears_fire: bool = true
## Going for a person: it stands and warns this long, from this near, then rushes in a line and
## so many metres past them, turning after them by so many radians per second.
@export var warn_seconds: float = 0.35
@export var rush_from_m: float = 2.8
@export var rush_past_m: float = 0.6
@export var rush_turn: float = 1.6
## Seconds until it tries again.
@export var rest_seconds: float = 1.6
## How far it throws a person who takes it unprepared.
@export var shoves_m: float = 0.35
## Damage of a single blow that throws it off balance.
@export var poise: float = 14.0
## Seconds that takes. The quick ones are out of reach again before the next blow.
@export var reels_for: float = 0.5

@export_group("Remains")
@export var yields: Array[HarvestYield] = []
## Effort to cut it up. Zero is picked up whole.
@export var butcher_work: float = 3.0


func lives_in_water() -> bool:
	return medium != Medium.LAND


func is_dangerous() -> bool:
	return bite_damage > 0.0


## How awake it is at an hour, 0 to 1.
func wakefulness(hour: float) -> float:
	var place := fposmod(hour / 3.0 - 0.5, 8.0)
	var from := floori(place)
	return lerpf(activity[from], activity[(from + 1) % 8], place - from)


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty():
		errors.append("a species has no id or name")
	if models.is_empty() or models.has(null):
		errors.append("%s has no model" % id)
	if activity.size() != 8:
		errors.append("%s needs eight parts of the day" % id)
	if walk_speed <= 0.0 or run_speed < walk_speed or health <= 0.0:
		errors.append("%s has an impossible body" % id)
	if herd_size.x < 1 or herd_size.y < herd_size.x:
		errors.append("%s has an impossible herd" % id)
	if track != Track.NONE and lives_in_water():
		errors.append("%s leaves tracks on water" % id)
	if lives_in_water() != (density_on_water > 0.0) or (not lives_in_water() and density.is_empty()):
		errors.append("%s lives nowhere" % id)
	if absf(birth_seasons.x + birth_seasons.y + birth_seasons.z + birth_seasons.w - 4.0) > 0.01:
		errors.append("%s has seasons that do not add up" % id)
	if not prey.is_empty() and kills_per_year <= 0.0:
		errors.append("%s hunts but never kills" % id)
	for given in yields:
		if given == null or given.item == null or given.maximum < given.minimum:
			errors.append("%s leaves something unusable" % id)
	return errors
