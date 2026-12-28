class_name ItemDefinition
extends Resource
## Data describing one kind of item. Every item rule lives here, never in code
## that checks for a particular item id.

enum Category { MATERIAL, FOOD, MEDICAL, TOOL, WEAPON, CLOTHING, SEED, FURNITURE, BUILDING }

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.MATERIAL
@export var icon: Texture2D
@export_range(1, 999) var max_stack: int = 1
@export_range(0.0, 200.0, 0.01, "suffix:kg") var weight_kg: float = 0.1

@export_group("Tool")
## What the tool can do, for example "axe". Empty for things that are not tools.
@export var tool_tag: StringName = &""
@export_range(0.0, 20.0, 0.1) var tool_power: float = 1.0
## Uses before the tool breaks. Zero means it never wears out.
@export_range(0, 10000) var max_durability: int = 0

@export_group("Consumable")
@export var restores_health: float = 0.0
@export var restores_hunger: float = 0.0
@export var restores_thirst: float = 0.0
@export var restores_stamina: float = 0.0

@export_group("Presentation")
## Shown in the hand, on the ground and in the icon.
@export var visual: VisualSource
@export var use_sound: StringName = &""


func is_consumable() -> bool:
	return restores_health > 0.0 or restores_hunger > 0.0 \
		or restores_thirst > 0.0 or restores_stamina > 0.0


func is_tool() -> bool:
	return tool_tag != &""


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"":
		errors.append("item has no id")
	if display_name.is_empty():
		errors.append("%s has no display name" % id)
	if max_stack < 1:
		errors.append("%s has a stack limit below one" % id)
	if max_durability > 0 and max_stack != 1:
		errors.append("%s wears out, so it must not stack" % id)
	if weight_kg < 0.0:
		errors.append("%s has a negative weight" % id)
	return errors
