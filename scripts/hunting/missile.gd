class_name Missile
extends Node3D
## An arrow or a spear on its way.

var item: ItemDefinition
var durability: int = -1
var velocity := Vector3.ZERO
var damage: float = 0.0
## Where it was sent off. Animals flee from there.
var from := Vector3.ZERO
var age: float = 0.0


func setup(p_item: ItemDefinition, p_durability: int, p_velocity: Vector3, p_damage: float) -> void:
	item = p_item
	durability = p_durability
	velocity = p_velocity
	damage = p_damage
	from = global_position
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look := item.flies_as if item.flies_as != null else item.visual
	var model := MeshInstance3D.new()
	model.mesh = look.get_mesh()
	add_child(model)
	point()


## The tip leads.
func point() -> void:
	basis = pointing(velocity)


static func pointing(way: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, way.normalized())) if way.normalized().dot(Vector3.UP) > -0.999 else Basis(Vector3.RIGHT, PI)
