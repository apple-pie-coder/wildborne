class_name BodyDefinition
extends Resource
## One of the bodies a survivor can have, with the measures the game needs to put things into
## its hands and on its head. Written by tools/assets/build_character.py.

const FOLDER := "res://assets/characters"

@export var id: StringName = &""
@export var height_m: float = 1.74
## How a tool lies in the right hand, in the axes of the hand.
@export var grip_point := Vector3.ZERO
@export var grip_handle := Vector3.UP
@export var grip_blade := Vector3.BACK
## Where the hips are at the end of lying down and at the start of getting up, seen from the
## player's node. The head then points to +X.
@export var lying_hips := Vector3.ZERO
@export var rising_hips := Vector3.ZERO
## Speed each clip was made for. Playback follows the real speed, so feet stay put.
@export var clip_speeds: Dictionary[StringName, float] = {}
## The upper half of the skull, in the axes of the head.
@export var skull_middle := Vector3.ZERO
@export var skull_size := Vector3.ONE
## How far behind the bone of the upper chest the back is.
@export var back_at: float = 0.0


func model_path() -> String:
	return "%s/%s.glb" % [FOLDER, id]


## A garment, hair or a beard. Each is a file of its own, so only what is worn takes memory.
func part_path(part: String) -> String:
	return "%s/%s/%s.glb" % [FOLDER, id, part]


func skin_path(tone: StringName, age: StringName) -> String:
	return "%s/%s/skin_%s_%s.jpg" % [FOLDER, id, tone, age]


## A fist in the axes of its hand, with y along a handle in it and z towards the edge of a blade.
func grip(is_left: bool) -> Transform3D:
	var mirror := Vector3(-1, 1, 1) if is_left else Vector3.ONE
	var handle := (grip_handle * mirror).normalized()
	var ahead := (grip_blade * mirror - handle * (grip_blade * mirror).dot(handle)).normalized()
	return Transform3D(Basis(handle.cross(ahead), handle, ahead), grip_point * mirror)


## Moves what was made to fit the head of `other` onto this one.
func head_fit(other: BodyDefinition) -> Transform3D:
	var size := skull_size / other.skull_size
	return Transform3D(Basis.from_scale(size), skull_middle - other.skull_middle * size)


func back_fit(other: BodyDefinition) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, back_at - other.back_at))
