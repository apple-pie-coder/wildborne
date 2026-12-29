class_name CropDefinition
extends Resource
## Something that can be sown in a garden bed. All numbers of a crop live here.

const FOLDER := "res://data/crops"

@export var id: StringName
@export var display_name: String = ""
## Item that is sown, and how many a bed takes.
@export var seed_item: StringName
@export var seeds_needed: int = 1
## Days until it is ripe when it has all it needs, in a world with seasons of usual length.
@export var days: float = 4.0
## It bears again after this many days. Zero is cut down with the harvest.
@export var bears_again_days: float = 0.0
## Air in degrees below which it stands still, and at which it grows best.
@export var lowest_c: float = 4.0
@export var best_c: float = 15.0
## Colder than this harms it.
@export var frost_c: float = -4.0
## What a harvest takes from the soil. Below zero it leaves the soil richer.
@export var takes: float = 0.25
@export var yields: Array[HarvestYield] = []

@export_group("Look")
## From the first shoots to ripe.
@export var stages: Array[VisualSource] = []
@export var rows: int = 2
@export var plants_in_row: int = 5
## Turns to straw as it ripens.
@export_range(0.0, 1.0, 0.05) var yellows: float = 0.0

static var _all: Array[CropDefinition] = []


static func all() -> Array[CropDefinition]:
	if _all.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			if file.ends_with(".tres"):
				_all.append(load(FOLDER.path_join(file)) as CropDefinition)
	return _all


static func find(wanted: StringName) -> CropDefinition:
	for crop in all():
		if crop.id == wanted:
			return crop
	return null


## What grows from an item, or null.
static func grown_from(item: StringName) -> CropDefinition:
	for crop in all():
		if crop.seed_item == item:
			return crop
	return null


func validation_errors(catalogue: ItemCatalogue) -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or display_name.is_empty() or days <= 0.0 or yields.is_empty() or stages.is_empty():
		errors.append("crop '%s' is incomplete" % id)
	if not catalogue.has(seed_item) or seeds_needed < 1:
		errors.append("crop %s has no seed" % id)
	if frost_c >= lowest_c or lowest_c >= best_c:
		errors.append("crop %s has impossible temperatures" % id)
	for look in stages:
		if look == null or look.get_mesh() == null:
			errors.append("crop %s lacks a model" % id)
	return errors
