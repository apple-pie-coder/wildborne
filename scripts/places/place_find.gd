class_name PlaceFind
extends Resource
## Something at a place that is worth a closer look.

enum Kind { CONTAINER, PAGE, VEIN }

@export var kind := Kind.CONTAINER
@export var title: String = ""
## Seen from the middle of the place. The height is added to the ground's.
@export var at := Vector3.ZERO
## Its height counts from the middle of the place, for what stands on something there.
@export var is_level: bool = false
@export var turn: float = 0.0
## In a cave: one at every spot of this name, see CaveShape.
@export var spot: StringName = &""
@export var closed: VisualSource
@export var opened: VisualSource
@export var is_solid: bool = true
@export var loot: LootTable
@export var resource: ResourceDefinition
