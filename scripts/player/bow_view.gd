class_name BowView
extends Node3D
## The string of a bow and the arrow on it. Sits on the model of the bow.

const TOP := Vector3(0.0, 0.715, -0.172)
const BOTTOM := Vector3(0.0, -0.495, -0.172)
const THICKNESS := 0.0016

var _upper := MeshInstance3D.new()
var _lower := MeshInstance3D.new()
var _arrow := MeshInstance3D.new()


func setup(arrow: Mesh) -> void:
	var cord := CylinderMesh.new()
	cord.top_radius = THICKNESS
	cord.bottom_radius = THICKNESS
	cord.height = 1.0
	cord.radial_segments = 5
	cord.rings = 0
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.47, 0.41, 0.30)
	look.roughness = 0.95
	cord.material = look
	for part: MeshInstance3D in [_upper, _lower]:
		part.mesh = cord
		add_child(part)
	_arrow.mesh = arrow
	_arrow.top_level = true
	add_child(_arrow)
	rest()


func rest() -> void:
	_arrow.visible = false
	_string_through((TOP + BOTTOM) * 0.5)


## Where the fingers hold the string and where the arrow points, both in the world.
func show_draw(at: Vector3, way: Vector3) -> void:
	_string_through(global_transform.affine_inverse() * at)
	_arrow.visible = true
	_arrow.global_transform = Transform3D(Missile.pointing(way), at)


func _string_through(middle: Vector3) -> void:
	_stretch(_upper, middle, TOP)
	_stretch(_lower, BOTTOM, middle)


static func _stretch(part: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var way := to - from
	part.transform = Transform3D(Missile.pointing(way) * Basis.from_scale(Vector3(1.0, way.length(), 1.0)), (from + to) * 0.5)
