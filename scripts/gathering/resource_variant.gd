class_name ResourceVariant
extends Resource
## One of the looks a resource can have.

@export var near: VisualSource
## Lighter model for the distance. Empty uses the near one everywhere.
@export var far: VisualSource
## Shown after harvesting, for example a stump. Empty leaves nothing behind.
@export var depleted: VisualSource
