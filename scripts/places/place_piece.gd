class_name PlacePiece
extends Resource
## One model of a place, standing on the ground at its own spot.

## Name of a model in assets/places/places.glb.
@export var model: String = ""
## Where it stands, seen from the middle of the place. The height is added to the ground's.
@export var at := Vector3.ZERO
## Its height counts from the middle of the place, for what stands on something there.
@export var is_level: bool = false
@export var turn: float = 0.0
@export var scale: float = 1.0
