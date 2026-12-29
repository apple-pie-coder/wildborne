class_name StationDefinition
extends Resource
## Something the player builds to work at. A campfire is the first one.

@export var id: StringName
@export var display_name: String = ""
@export var visual: VisualSource
@export var collider_radius: float = 0.4
@export var collider_height: float = 0.3
## Width, height and depth of a solid box. Zero uses the round outline above.
@export var collider_box := Vector3.ZERO
## Nobody can step onto it, however low it is: height of the barrier. Zero has none.
@export var barrier_height: float = 0.0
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


## The space it takes up, standing at its own origin.
func make_shape() -> Shape3D:
	if collider_box != Vector3.ZERO:
		var box := BoxShape3D.new()
		box.size = Vector3(collider_box.x, solid_height(), collider_box.z)
		return box
	if barrier_height > 0.0:
		# Too steep to stand on, so that whoever jumps onto it slides off.
		var cone := ConvexPolygonShape3D.new()
		var points := PackedVector3Array([Vector3(0.0, barrier_height * 0.5, 0.0)])
		for i in 14:
			var side := Vector2.from_angle(i * TAU / 14.0) * collider_radius
			points.append(Vector3(side.x, -barrier_height * 0.5, side.y))
			points.append(Vector3(side.x, minf(collider_height, 0.5) - barrier_height * 0.5, side.y))
		cone.points = points
		return cone
	var drum := CylinderShape3D.new()
	drum.radius = collider_radius
	drum.height = collider_height
	return drum


## Height that the shape reaches up to.
func solid_height() -> float:
	return maxf(collider_box.y if collider_box != Vector3.ZERO else collider_height, barrier_height)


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
	return errors
