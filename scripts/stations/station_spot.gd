class_name StationSpot
extends RefCounted
## Where something would be set up: its place, the way it faces, and why it cannot go there.

var at: Vector3
var turn: float = 0.0
var problem: String = ""
## It has turned its back to the wall of a house.
var is_at_wall: bool = false


func _init(p_at: Vector3, p_turn: float, p_problem: String = "") -> void:
	at = p_at
	turn = p_turn
	problem = p_problem


func fits() -> bool:
	return problem.is_empty()
