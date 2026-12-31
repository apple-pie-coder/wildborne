class_name BuildingPart
extends Resource
## One kind of wall, floor or roof: where it goes, what it costs and what it does.

## What a place in the grid can hold. Two parts of the same layer cannot share a place.
## PANE is what fills a window beside its shutters, HATCH a window in a roof.
enum Layer { FLOOR, EDGE, DOOR, ROOF, STAIRS, BRIDGE, PANE, HATCH }
enum Group { BASE, WALLS, OPENINGS, ROOFS }
## Shutters and panes come in as many sizes.
enum Size { USUAL, WIDE, SMALL }

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var group := Group.BASE
@export var order: int = 0
@export var icon: Texture2D
## Item id to amount.
@export var cost: Dictionary[StringName, int] = {}

@export_group("Place")
@export var layer := Layer.FLOOR
## Height in grid steps of 1.2 m. Walls carry whatever rests at their top.
@export var steps_high: int = 0
## Stands on the ground by itself.
@export var on_ground: bool = false
## Stands on posts in the water, a little above it. The ground below may be deep.
@export var over_water: bool = false
## Stands on long posts, so the ground below it may fall away.
@export var on_posts: bool = false
## Each end follows the ground, like a fence does.
@export var follows_ground: bool = false
## Others may rest on it.
@export var carries: bool = true
## How many parts away from a wall or the ground it can still hold.
@export var reach: int = 99
## Different ways round: 1, 2 or 4.
@export_enum("1:1", "2:2", "4:4") var turns: int = 1
## Takes a door.
@export var has_opening: bool = false
## A piece of fence that opens by itself, without a doorway.
@export var is_gate: bool = false
## Takes shutters and a pane.
@export var has_window: bool = false
## Which of the shutters fit, and the hole itself: width, lower and upper end.
@export var window_size := Size.USUAL
@export var window := Vector3(0.84, 1.0, 1.8)
## Only posts and a beam: one can walk and look through.
@export var stands_open: bool = false
## Open, but nobody walks through it.
@export var is_railed: bool = false
## Goes over a window instead of into a doorway.
@export var is_shutter: bool = false
@export var is_gable: bool = false

@export_group("Shelter")
## How much of the wind a wall keeps out, from 0 to 1.
@export_range(0.0, 1.0, 0.01) var closes: float = 0.0
## Keeps rain and cold off whoever is below.
@export var covers: bool = false
## The share of light that comes through what is not open.
@export_range(0.0, 1.0, 0.01) var lets_light: float = 0.0

@export_group("Wear")
## Days in the open until ordinary weather has worn it out, or 0 for never. See Wear.
@export var lasts_days: float = 0.0
## A wind up to this does nothing to it. No wind goes beyond 1.
@export_range(0.0, 1.0, 0.01) var holds: float = 1.0

@export_group("Look")
@export var visual: VisualSource
## Other looks for other places, see PlacedPart.shape.
@export var looks: Dictionary[int, VisualSource] = {}
## Drawn once at every end of a wall, so that corners are closed.
@export var post: VisualSource
## No post where one wall runs straight on into the next.
@export var post_ends_only: bool = false
## Goes down into the ground from every corner of a floor, and from the middle of stairs or the
## far end of a bridge. Longer than any gap below, so nobody has to know how deep that is.
@export var leg: VisualSource
## Closes a bridge at its far end.
@export var end: VisualSource
## Drawn at the sides of a roof that no other roof continues.
@export var side_trim: VisualSource
## Drawn at the top of a roof that goes no higher.
@export var top_trim: VisualSource
## Carries that on over the side trim.
@export var top_end: VisualSource
## Drawn at the side of a roof whose ridge runs out there.
@export var peak_trim: VisualSource
## One of the two leaves of shutters, from its hinge and the middle of the window.
@export var leaf: VisualSource
## The same for windows of another size.
@export var leaf_looks: Dictionary[int, VisualSource] = {}
## The bar that falls behind a door which is shut from inside.
@export var bar: VisualSource
@export var sound: StringName = &"build"
## What feet sound like on it.
@export var step_sound: StringName = &"step_wood"

@export_group("Collision")
## Boxes as pairs of centre and size, in the part's own space.
@export var solids: PackedVector3Array = []
## The same for its leg, in the space of that.
@export var leg_solids: PackedVector3Array = []
## A ramp or roof that rises from its low edge at +Z to its high edge at -Z.
@export var is_slope: bool = false
## So many steps from one edge to the other. Steep roofs have two.
@export_range(1, 2) var rise: int = 1
@export var slope_thickness: float = 0.12

var _tall: float = -1.0


## How high it stands in anybody's way. Nothing stands on a fence, but it is not flat.
func tall() -> float:
	if _tall < 0.0:
		_tall = steps_high * BuildingGrid.STEP
		for i in range(0, solids.size(), 2):
			_tall = maxf(_tall, solids[i].y + solids[i + 1].y * 0.5)
	return _tall


## Whether it has a leaf that opens and closes.
func swings() -> bool:
	return layer == Layer.DOOR or is_gate


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty():
		errors.append("a building part has no id or name")
	if cost.is_empty() or cost.values().any(func(amount: int) -> bool: return amount <= 0):
		errors.append("%s has no sensible cost" % id)
	if visual == null or visual.get_mesh() == null:
		errors.append("%s has no model" % id)
	if solids.is_empty() and not is_slope:
		errors.append("%s is not solid" % id)
	if solids.size() % 2 != 0 or leg_solids.size() % 2 != 0:
		errors.append("%s has half a box" % id)
	if is_shutter != (leaf != null) or (is_shutter and layer != Layer.DOOR):
		errors.append("%s are no whole shutters" % id)
	if (on_posts or layer == Layer.BRIDGE) and leg == null:
		errors.append("%s has nothing to stand on" % id)
	if has_window and (window.x <= 0.0 or window.z <= window.y or window.z > steps_high * BuildingGrid.STEP):
		errors.append("%s has a window beside itself" % id)
	if lasts_days < 0.0 or (cost.size() > 0 and lasts_days == 0.0 and holds < 1.0):
		errors.append("%s wears in a storm but never in the rain" % id)
	if turns not in [1, 2, 4]:
		errors.append("%s cannot turn %d ways" % [id, turns])
	return errors
