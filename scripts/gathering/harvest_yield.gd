class_name HarvestYield
extends Resource
## One thing a resource gives when it has been worked through.

@export var item: ItemDefinition
@export_range(0, 50) var minimum: int = 1
@export_range(0, 50) var maximum: int = 1
@export_range(0.0, 1.0, 0.01) var chance: float = 1.0
