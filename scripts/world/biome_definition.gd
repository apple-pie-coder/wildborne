class_name BiomeDefinition
extends Resource
## A kind of region: the climate it needs, what covers its ground and what grows
## there. The climate is measured from 0 to 1.
##
## These numbers are part of the island generator. Changing them changes existing
## worlds, so that needs a new generator version once a version has been released.

@export var id: StringName
@export var display_name: String = ""
## Shown on development maps.
@export var map_colour := Color.WHITE

@export_group("Climate")
## 0 is icy, 1 is hot. Falls with height.
@export var temperature := Vector2(0.0, 1.0)
@export var moisture := Vector2(0.0, 1.0)
## 0 is flat land, 1 the heart of the mountains.
@export var ruggedness := Vector2(0.0, 1.0)
## How strongly it asserts itself where several biomes would fit.
@export_range(0.1, 10.0, 0.1) var strength: float = 1.0

@export_group("Ground")
## How much of the ground is forest floor where trees stand close.
@export_range(0.0, 1.0, 0.01) var forest_floor: float = 0.0
@export_range(0.0, 1.0, 0.01) var snow: float = 0.0
@export_range(0.0, 1.0, 0.01) var mud: float = 0.0
@export_range(0.0, 1.0, 0.01) var grass: float = 1.0

@export_group("Life")
## Resource id to how likely one stands at a spot that suits it.
@export var resource_chances: Dictionary[StringName, float] = {}
## 0 spreads trees evenly, 1 gathers them into woods with clearings between.
@export_range(0.0, 1.0, 0.01) var clumping: float = 0.7


## 0 where this biome cannot be, up to its strength where it feels at home.
func fit(warmth: float, wetness: float, rugged: float) -> float:
	return strength * _within(temperature, warmth) * _within(moisture, wetness) * _within(ruggedness, rugged)


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty():
		errors.append("a biome has no id or name")
	for band: Vector2 in [temperature, moisture, ruggedness]:
		if band.x >= band.y:
			errors.append("%s has an empty climate band" % id)
	for resource in resource_chances:
		if resource_chances[resource] < 0.0 or resource_chances[resource] > 1.0:
			errors.append("%s has an impossible chance for %s" % [id, resource])
	return errors


## Bands that end at 0 or 1 are open on that side.
static func _within(band: Vector2, value: float) -> float:
	const SOFT := 0.045
	var low := 1.0 if band.x <= 0.0 else smoothstep(band.x - SOFT, band.x + SOFT, value)
	var high := 1.0 if band.y >= 1.0 else 1.0 - smoothstep(band.y - SOFT, band.y + SOFT, value)
	return low * high
