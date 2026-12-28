class_name StationDefinition
extends Resource
## Something the player builds to work at. A campfire is the first one.

@export var id: StringName
@export var display_name: String = ""
@export var visual: VisualSource
@export var collider_radius: float = 0.4
@export var collider_height: float = 0.3
## Free space it needs around itself.
@export var room: float = 0.6
## Steepest ground it stands on, 1 is level.
@export_range(0.0, 1.0, 0.01) var min_flatness: float = 0.94
## Slots for what was made here.
@export var output_slots: int = 6
## What you get back when it is taken apart. Item id to amount.
@export var salvage: Dictionary[StringName, int] = {}

@export_group("Fire")
@export var burns: bool = false
@export var most_fuel_minutes: float = 720.0
@export var warmth_c: float = 30.0
@export var warmth_radius: float = 5.0


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty():
		errors.append("a station has no id or name")
	if visual == null or visual.get_mesh() == null:
		errors.append("%s has no model" % id)
	if burns and most_fuel_minutes <= 0.0:
		errors.append("%s burns but holds no fuel" % id)
	return errors
