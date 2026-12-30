class_name SpeciesDefinition
extends Resource
## One kind of animal: its body, its senses, how it lives, where, and what it leaves
## behind. Every rule about a species is a number here, never a check for its name.

enum Medium { LAND, SURFACE, UNDERWATER }
## What it does about a person who comes near.
enum Temper { SHY, DEFENSIVE, HUNTER }
## Which mark its feet leave, in the order of the picture.
enum Track { HOOF, PAW, HARE, NONE }
## Lakes and ponds, or rivers.
enum Waters { ANY, STILL, FLOWING }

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

## Which of its models are male, counted as in `models`, and what both are called.
@export var males: PackedInt32Array = []
@export var male_name: String = ""
@export var female_name: String = ""
## Colours that its coat is tinted with. Every animal keeps the one it was born with.
@export var tints: PackedColorArray = []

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
## Which fresh water it lives in.
@export var waters := Waters.ANY
## Metres of water it lives in, from and to.
@export var depths := Vector2(0.9, 1000.0)
## Swims, flies or was brought to the islands off the coast. Nothing else gets there.
@export var lives_on_islets: bool = false
## Swims right over the ground, as flat fish do.
@export var hugs_ground: bool = false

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

@export_group("Young")
## What a young one is called. Empty when none are ever seen.
@export var young_name: String = ""
## Its size at birth as a share of a grown one, and the lived days until it is grown.
@export_range(0.1, 1.0, 0.01) var born_size: float = 0.45
@export var grows_days: float = 8.0
## How much farther a grown one goes for whoever comes near when there are young ones.
@export var guards_young: float = 1.0

@export_group("Keeping")
## Item id to the days that a piece of it feeds a grown animal. Without any it cannot be kept.
@export var likes: Dictionary[StringName, float] = {}
## How often it has to eat from the hand until it trusts somebody.
@export var feedings: int = 4
## Square metres of pasture that feed one.
@export var pasture_m2: float = 40.0
@export var products: Array[AnimalProduct] = []
## Young at a time, and the lived days they are carried or brooded.
@export var litter := Vector2i(1, 1)
@export var carries_days: float = 6.0
## Drinks it takes out of a trough in a day.
@export var drinks_a_day: float = 3.0
## What the young sound like, and what a male does at dawn.
@export var young_sound: StringName = &""
@export var dawn_sound: StringName = &""
## Hatches its young from eggs in a nest.
@export var broods: bool = false
## Where a rider sits, seen from the ground between its feet: up and ahead. Zero carries nobody.
@export var seat := Vector2.ZERO
## The bone that the rider moves with.
@export var seat_bone: String = ""
## Where the left rein is tied to its halter, on the model at rest and on the bone "Head".
@export var rein_ring := Vector3.ZERO
## Slots of its saddlebags. Zero has none.
@export var bag_slots: int = 0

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


## About, from its size: for the ice.
func weight_kg() -> float:
	return 260.0 * length_m * height_m * radius_m


func lives_in_water() -> bool:
	return medium != Medium.LAND


func is_dangerous() -> bool:
	return bite_damage > 0.0


func can_be_kept() -> bool:
	return not likes.is_empty()


func can_be_ridden() -> bool:
	return seat != Vector2.ZERO


func is_male(look: int) -> bool:
	return males.has(posmod(look, models.size()))


## What one of them is called: "Kid", "Nanny Goat", "Goat".
func title(look: int, is_grown: bool = true) -> String:
	if not is_grown and not young_name.is_empty():
		return young_name
	var name_ := male_name if is_male(look) else female_name
	return name_ if not name_.is_empty() else display_name


## The colour its coat is tinted with.
func tint(look: int) -> Color:
	return tints[posmod(floori(float(look) / models.size()), tints.size())] if not tints.is_empty() else Color.WHITE


## Size of a young one. `grown` is how far it has come, 0 to 1.
func size_at(grown: float) -> float:
	return lerpf(born_size, 1.0, clampf(grown, 0.0, 1.0)) if not young_name.is_empty() else 1.0


func product(product_id: StringName) -> AnimalProduct:
	for given in products:
		if given.id == product_id:
			return given
	return null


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
	if can_be_kept() and (young_name.is_empty() or feedings < 1 or pasture_m2 <= 0.0 or carries_days <= 0.0):
		errors.append("%s can be kept, but not all is said about it" % id)
	if can_be_ridden() and seat_bone.is_empty():
		errors.append("%s has a seat on no bone" % id)
	for given in products:
		errors.append_array(given.validation_errors())
	for given in yields:
		if given == null or given.item == null or given.maximum < given.minimum:
			errors.append("%s leaves something unusable" % id)
	return errors
