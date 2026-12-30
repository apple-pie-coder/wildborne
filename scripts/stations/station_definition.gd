class_name StationDefinition
extends Resource
## Something the player builds to work at. A campfire is the first one.

const WALKED_OVER := 0.2
const CHIMNEY_PIECE := 0.6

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
## Too big for the hands: it is built where it will stand, see BuildSite.
@export var is_built_in_place: bool = false
## What you get back when it is taken apart. Item id to amount.
@export var salvage: Dictionary[StringName, int] = {}

## Work on it stands still while rain falls on it.
@export var needs_dry_air: bool = false
## Does all the work of this other kind as well, as a hearth does that of a campfire.
@export var works_as: StringName = &""

@export_group("Wall")
## Hangs on the wall of a house, where one looks. It is used with one press, without a window.
@export var hangs_on_wall: bool = false
## Moves with its back against a wall that is close by.
@export var backs_to_wall: bool = false

@export_group("Water")
## Lies on the water and can be paddled, see Raft.
@export var floats: bool = false

@export_group("Garden")
## A bed of soil that crops grow in.
@export var grows: bool = false

@export_group("Drinks")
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
## Lived minutes until a drink of raw water has dripped through and is clean. Zero cleans none.
@export var drips_minutes: float = 0.0

## Not round: so much longer one way, and lying so far from the middle. For troughs.
@export var water_stretch: float = 1.0
@export var water_aside: float = 0.0

@export_group("Animals")
## Feed and water in it are for them. Any water may be poured in, and nobody drinks it.
@export var is_for_animals: bool = false
## Hens lay into it.
@export var is_nest: bool = false
## Shown as long as something lies in it.
@export var filled_visual: VisualSource
## The same while it is less than half full.
@export var partly_filled_visual: VisualSource

@export_group("Trap")
## Species ids that get caught in it while nobody is near.
@export var catches: Array[StringName] = []
@export var needs_water: bool = false
## Fish it holds. It goes on catching until then.
@export_range(1, 20) var most_catch: int = 1
## How much more often something gets into it than into a snare.
@export_range(0.5, 5.0, 0.1) var catches_better: float = 1.0
## Floats across deeper water and hangs down into it, see StationField.
@export var spans_water: bool = false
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
## What a fire here adds to the warmth of a whole sound room.
@export var room_warmth_c: float = 13.0
## Burns only this: item id to minutes for a piece, or for each use that a torch has left.
## Empty takes everything that burns.
@export var feeds_on: Dictionary[StringName, float] = {}
## How much longer wood lasts here than in the open.
@export var fuel_lasts: float = 1.0
## Shown while there is fuel in it, as the torch in its holder.
@export var fuel_visual: VisualSource
@export var flame_at := Vector3.ZERO
## Where the light comes from, seen from the flames.
@export var light_at := Vector3.ZERO
@export var light_range: float = 14.0
@export var brightness: float = 1.0
## A fire for its smoke, not for its heat.
@export var smoulders: bool = false
## May stand on boards.
@export var guards_floor: bool = false
## One piece of the chimney, as high as CHIMNEY_PIECE, and what closes it. It grows until it
## stands clear of the roof.
@export var chimney: VisualSource
@export var chimney_top: VisualSource
## Width and depth of the chimney, and how far back its middle is.
@export var chimney_box := Vector3.ZERO


## Whose recipes it knows.
func work_kind() -> StringName:
	return works_as if works_as != &"" else id


## Whether somebody can warm up and cook at it. A lamp only gives light.
func heats() -> bool:
	return burns and warmth_c > 0.0


## Whether wild animals keep away from it. The flame of a lamp is too small for that.
func scares() -> bool:
	return burns and fire_scale >= 0.35


## Minutes that a piece burns here.
func worth(item: ItemDefinition) -> float:
	if item == null or not burns:
		return 0.0
	return feeds_on.get(item.id, 0.0) if not feeds_on.is_empty() else item.fuel_minutes * fuel_lasts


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
	return not hangs_on_wall and not floats and solid_height() > WALKED_OVER


## Width and depth of what it covers.
## Metres from its middle to its outline in one direction, when it stands turned by `turn`.
func reach_along(way: Vector3, turn: float) -> float:
	if collider_box == Vector3.ZERO:
		return collider_radius
	var local := way.rotated(Vector3.UP, -turn)
	var half := footprint() * 0.5
	return absf(local.x) * half.x + absf(local.z) * half.y


func footprint() -> Vector2:
	return Vector2(collider_box.x, collider_box.z) if collider_box != Vector3.ZERO else Vector2.ONE * collider_radius * 2.0


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty():
		errors.append("a station has no id or name")
	if visual == null or visual.get_mesh() == null:
		errors.append("%s has no model" % id)
	if (catches_rain or seeps_minutes > 0.0 or drips_minutes > 0.0) and most_water <= 0:
		errors.append("%s fills but holds no water" % id)
	if burns and most_fuel_minutes <= 0.0:
		errors.append("%s burns but holds no fuel" % id)
	if hangs_on_wall and feeds_on.size() != 1:
		errors.append("%s hangs on a wall and does not say what it burns" % id)
	if (chimney == null) != (chimney_top == null) or (chimney != null and chimney_box == Vector3.ZERO):
		errors.append("%s has half a chimney" % id)
	if spans_water and collider_box == Vector3.ZERO:
		errors.append("%s spans water and does not say how much" % id)
	if solids.size() % 2 != 0:
		errors.append("%s has half a box" % id)
	return errors
