class_name StationSpot
extends RefCounted
## Where something would be set up: its place, the way it faces, and why it cannot go there.

var at: Vector3
var turn: float = 0.0
var problem: String = ""


func _init(p_at: Vector3, p_turn: float, p_problem: String = "") -> void:
	at = p_at
	turn = p_turn
	problem = p_problem


func fits() -> bool:
	return problem.is_empty()
