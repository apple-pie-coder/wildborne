class_name Bite
extends RefCounted
## An attack that has reached the player: what comes and from where. Whoever is told about it
## writes down what became of it, and the animal goes by that.

enum Answer { MET, BLOCKED, BROKEN, TURNED }

var animal: Animal
var kind: SpeciesDefinition
var from := Vector3.ZERO
var answer := Answer.MET
## Health it cost in the end.
var harm: float = 0.0
## Damage the animal did to itself by running into what was held against it.
var backfires: float = 0.0


func _init(p_animal: Animal = null, p_kind: SpeciesDefinition = null, p_from: Vector3 = Vector3.ZERO) -> void:
	animal = p_animal
	kind = p_kind
	from = p_from
