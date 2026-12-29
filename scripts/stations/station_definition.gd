class_name StationDefinition
extends Resource
## Something the player builds to work at. A campfire is the first one.

const WALKED_OVER := 0.2

@export var id: StringName
@export var display_name: String = ""
@export var visual: VisualSource
@export var collider_radius: float = 0.4
@export var collider_height: float = 0.3
## Width, height and depth of a solid box. Zero uses the round outline above.
@export var collider_box := Vector3.ZERO
## Things on the side of that, such as posts, as pairs of centre and size.
@export var solids: PackedVector3Array = []
## Free space it needs around itself.
@export var room: float = 0.6
## Steepest ground it stands on, 1 is level.
@export_range(0.0, 1.0, 0.01) var min_flatness: float = 0.94
## Slots for what was made here.
@export var output_slots: int = 6
## What can be done with it, as shown to the player.
@export var verb: String = "Open"
## Hangs or lies on it while something is being made.
@export var busy_visual: VisualSource
## Slots of a chest. Zero stores nothing.
@export var storage_slots: int = 0
## How fast food ages in it. Below one it keeps longer than in the pack.
@export_range(0.1, 1.0, 0.05) var food_ages: float = 1.0
## How well one sleeps in it. Zero is not for sleeping.
@export_range(0.0, 1.5, 0.05) var comfort: float = 0.0
## Where the back of a sleeper lies, over the ground.
@export var lying_height: float = 0.0
## What you get back when it is taken apart. Item id to amount.
@export var salvage: Dictionary[StringName, int] = {}

## Work on it stands still while rain falls on it.
@export var needs_dry_air: bool = false

@export_group("Garden")
## A bed of soil that crops grow in.
@export var grows: bool = false

@export_group("Water")
## Drinks of clean water it holds. Zero holds none.
@export var most_water: int = 0
## Fills when rain falls into it.
@export var catches_rain: bool = false
## Lived minutes until another drink has seeped in. Zero does not fill from the ground.
@export var seeps_minutes: float = 0.0
## Height of the water when empty and when full, and how wide it is.
@export var water_from: float = 0.1
@export var water_to: float = 0.8
@export var water_radius: float = 0.3

@export_group("Trap")
## Species ids that get caught in it while nobody is near.
@export var catches: Array[StringName] = []
@export var needs_water: bool = false
## Where the caught animal lies, seen from the middle. Zero shows nothing.
@export var catch_offset := Vector3.ZERO

@export_group("Fire")
@export var burns: bool = false
@export var most_fuel_minutes: float = 720.0
@export var warmth_c: float = 30.0
@export var warmth_radius: float = 5.0
## How big the flames are.
@export var fire_scale: float = 1.0
## Rain does not reach the fire.
@export var sheds_rain: bool = false


## The space it takes up, from its own origin upwards.
func make_shape() -> Shape3D:
	if collider_box != Vector3.ZERO:
		var box := BoxShape3D.new()
		box.size = collider_box
		return box
	var drum := CylinderShape3D.new()
	drum.radius = collider_radius
	drum.height = collider_height
	return drum


## Where the highest solid part of it ends, over the ground.
func top() -> float:
	var most := solid_height()
	for i in range(0, solids.size(), 2):
		most = maxf(most, solids[i].y + solids[i + 1].y * 0.5)
	return most


func solid_height() -> float:
	return collider_box.y if collider_box != Vector3.ZERO else collider_height


## What taking it away again is called: some come back whole, others as what they were made of.
func way_apart() -> String:
	if grows:
		return "Give up"
	return "Pack up" if salvage.size() == 1 and salvage.has(id) else "Take apart"


## Mats and garden beds lie flat enough to walk over. Everything else is walked around.
func stands_in_the_way() -> bool:
	return solid_height() > WALKED_OVER


## Width and depth of what it covers.
func footprint() -> Vector2:
	return Vector2(collider_box.x, collider_box.z) if collider_box != Vector3.ZERO else Vector2.ONE * collider_radius * 2.0


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty():
		errors.append("a station has no id or name")
	if visual == null or visual.get_mesh() == null:
		errors.append("%s has no model" % id)
	if (catches_rain or seeps_minutes > 0.0) and most_water <= 0:
		errors.append("%s fills but holds no water" % id)
	if burns and most_fuel_minutes <= 0.0:
		errors.append("%s burns but holds no fuel" % id)
	if solids.size() % 2 != 0:
		errors.append("%s has half a box" % id)
	return errors
