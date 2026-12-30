class_name AnimalProduct
extends Resource
## What a kept animal gives again and again while it is well: milk, eggs, hair, dung.

@export var id: StringName
@export var item: ItemDefinition
@export var amount: int = 1
## Lived days until there is some again.
@export var days: float = 1.0
## Share of that which is made in winter.
@export_range(0.0, 1.0, 0.05) var winter: float = 1.0
@export var females_only: bool = false
## Laid by itself, into a nest or onto the ground. Everything else waits for a hand.
@export var is_laid: bool = false
## What the hand needs for it: a tool, or an empty vessel that is taken away with it.
@export var tool: StringName = &""
@export var vessel: StringName = &""
@export var verb: String = "Take"
## "Milk" and "Hair" in the list of what an animal gives.
@export var title: String = ""
@export var sound: StringName = &"pickup"


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or title.is_empty() or item == null or amount < 1 or days <= 0.0:
		errors.append("a product of an animal is incomplete")
	if is_laid and (tool != &"" or vessel != &""):
		errors.append("%s is laid, so nobody needs a tool for it" % id)
	return errors
