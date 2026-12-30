class_name ResourceDefinition
extends Resource
## Something that grows or lies in the wild: what it looks like, where it is
## found and what working on it gives. Scenery is a resource without yields.

## Kinds placed from here on came into the world after people had built in it.
const LATE := 20

@export var id: StringName
@export var display_name: String = ""
@export var variants: Array[ResourceVariant] = []

@export_group("Harvesting")
@export var action_name: String = "Gather"
@export var yields: Array[HarvestYield] = []
## Tool tag that is needed. Empty means bare hands are enough.
@export var required_tool: StringName = &""
## Total effort. Each action removes the power of the tool, or 1 by hand.
@export_range(0.0, 100.0, 0.5) var work: float = 1.0
@export_range(0, 50) var tool_wear: int = 1
@export_range(0.0, 50.0, 0.5) var stamina_cost: float = 2.0
## Days until it can be harvested again. Zero means never.
@export_range(0.0, 60.0, 0.25) var regrow_days: float = 0.0
@export var animation: StringName = &"gather"
@export var sound: StringName = &"gather"
@export var finish_sound: StringName = &""
@export var falls_over: bool = false

@export_group("Placement")
## Lower numbers are placed first and keep their distance from each other.
@export var placement_order: int = 10
@export_range(1.0, 64.0, 0.1, "suffix:m") var cell_size: float = 6.0
## Only for the first generator. Newer worlds use the chances in the biomes.
@export_range(0.0, 1.0, 0.01) var meadow_chance: float = 0.0
@export_range(0.0, 1.0, 0.01) var forest_chance: float = 0.0
## Stands denser in woods than in clearings.
@export var grows_in_woods: bool = false
## Above the nearest water.
@export var min_height: float = 0.8
@export var max_above_water: float = 1000.0
## Not in lakes and rivers.
@export var only_in_the_sea: bool = false
@export var only_in_fresh_water: bool = false
## Only for the first generator.
@export var max_height: float = 60.0
@export_range(0.0, 1.0, 0.01) var min_flatness: float = 0.8
@export var min_scale: float = 0.85
@export var max_scale: float = 1.15
## Room it needs around itself when things are placed.
@export var footprint: float = 0.3
@export var follows_slope: bool = false

@export_group("World")
@export var collider_radius: float = 0.0
@export var collider_height: float = 0.0
## Uses the outline of the model instead of a cylinder. For boulders.
@export var collides_as_mesh: bool = false
@export var near_distance: float = 85.0
@export var far_distance: float = 0.0
@export var casts_shadow: bool = true
## Where the prompt and the hits appear, above the base.
@export var focus_height: float = 0.3


func is_harvestable() -> bool:
	return not yields.is_empty()


## Whether there is nothing on it at this time of the year.
func is_bare_in(season: int) -> bool:
	return is_harvestable() and yields.all(func(given: HarvestYield) -> bool: return given.share_in(season) <= 0.0)


## Whether it grows below the surface, where no snow lies.
func is_under_water() -> bool:
	return max_above_water < 0.0


func has_collider() -> bool:
	return collides_as_mesh or collider_radius > 0.0


## Trees are the ones that are still seen from far away.
func is_tree() -> bool:
	return variants.any(func(look: ResourceVariant) -> bool: return look.far != null)


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty():
		errors.append("a resource has no id or name")
	if variants.is_empty():
		errors.append("%s has no variants" % id)
	for variant in variants:
		if variant == null or variant.near == null or variant.near.get_mesh() == null:
			errors.append("%s has a variant without a model" % id)
	for given in yields:
		if given == null or given.item == null or given.maximum < given.minimum:
			errors.append("%s has an unusable yield" % id)
	if is_harvestable() and work <= 0.0:
		errors.append("%s takes no work to harvest" % id)
	return errors
