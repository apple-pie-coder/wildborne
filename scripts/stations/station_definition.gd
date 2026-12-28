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
## How well one sleeps in it. Zero is not for sleeping.
@export_range(0.0, 1.5, 0.05) var comfort: float = 0.0
## What you get back when it is taken apart. Item id to amount.
@export var salvage: Dictionary[StringName, int] = {}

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


## The space it takes up, standing at its own origin.
func make_shape() -> Shape3D:
	if collider_box != Vector3.ZERO:
		var box := BoxShape3D.new()
		box.size = collider_box
		return box
	var drum := CylinderShape3D.new()
	drum.radius = collider_radius
	drum.height = collider_height
	return drum


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty():
		errors.append("a station has no id or name")
	if visual == null or visual.get_mesh() == null:
		errors.append("%s has no model" % id)
	if burns and most_fuel_minutes <= 0.0:
		errors.append("%s burns but holds no fuel" % id)
	return errors
