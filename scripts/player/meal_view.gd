class_name MealView
extends Node3D
## What is eaten, drunk or wound around an arm, while the hands are busy with it. The movements
## are made by tools/assets/build_character.py, and the moments here are the ones it uses.

enum Way { BITE, SPOON, SIP, TEND }

const CLIPS: Dictionary[Way, StringName] = {Way.BITE: &"eat", Way.SPOON: &"eat_soup", Way.SIP: &"sip", Way.TEND: &"tend"}
## Wider than this, and the hands reach around it instead of holding it.
const WIDE := 0.2
const WIDE_CLIP := &"sip_big"
## Everything a vessel is made of. Whatever else its model has is what is in it.
const WALLS: PackedStringArray = ["carved_wood", "boards", "wet_boards", "bark", "cord", "fired_clay", "leather"]
const SPOON := preload("res://assets/items/garden.glb")
## Longest side of something that is eaten out of the hands.
const BITE_SIZE := 0.15
## Seconds after which the hands have it, and before the end at which they put it away.
const TAKEN := Vector2(0.16, 0.36)
const PUT_AWAY := 0.24
## Seconds at which a bite is gone, a spoon comes out of the bowl and one is empty, and between
## which a bowl is tipped.
const BITES: PackedFloat32Array = [0.46, 0.72, 0.95]
const SPOONFULS: Array[Vector2] = [Vector2(0.62, 1.08), Vector2(1.62, 2.08)]
const TIPPING: Array[Vector2] = [Vector2(0.62, 0.0), Vector2(0.80, 30.0), Vector2(1.36, 62.0), Vector2(1.60, 0.0)]
const WINDING := Vector2(0.34, 1.62)
## How far a bowl's contents sink until it is empty, and how much narrower it is down there.
const DEPTH := 0.036
const NARROWER := 0.64

var item: ItemDefinition
var way: Way
var clip: StringName

var _length: float
var _vessel := MeshInstance3D.new()
var _contents: MeshInstance3D
var _spoon: MeshInstance3D
var _spoonful: MeshInstance3D
var _wrap: MeshInstance3D
var _size: float = 1.0
var _middle := Vector3.ZERO


static func way_of(eaten: ItemDefinition) -> Way:
	if eaten.restores_hunger <= 0.0 and eaten.restores_thirst <= 0.0:
		return Way.TEND
	if eaten.leaves_behind == &"":
		return Way.BITE
	return Way.SPOON if eaten.restores_hunger > eaten.restores_thirst else Way.SIP


func _init(p_item: ItemDefinition, length_of: Callable) -> void:
	item = p_item
	way = way_of(item)
	clip = CLIPS[way]
	top_level = true
	var mesh := item.visual.get_mesh()
	var box := mesh.get_aabb()
	_middle = box.get_center()
	if way == Way.SIP and minf(box.size.x, box.size.z) > WIDE:
		clip = WIDE_CLIP
	_length = length_of.call(clip)
	add_child(_vessel)
	_vessel.mesh = mesh
	match way:
		Way.BITE:
			_size = minf(BITE_SIZE / maxf(box.get_longest_axis_size(), 0.01), 1.0)
		Way.SPOON, Way.SIP:
			var split := _split(mesh)
			_vessel.mesh = split[0]
			if split[1].get_surface_count() > 0:
				_contents = MeshInstance3D.new()
				_contents.mesh = split[1]
				_vessel.add_child(_contents)
		Way.TEND:
			_wrap = MeshInstance3D.new()
			var sleeve := CylinderMesh.new()
			sleeve.top_radius = 0.060
			sleeve.bottom_radius = 0.074
			sleeve.height = 1.0
			sleeve.cap_top = false
			sleeve.cap_bottom = false
			sleeve.material = mesh.surface_get_material(0)
			_wrap.mesh = sleeve
			add_child(_wrap)
	if way == Way.SPOON:
		_spoon = _piece("spoon")
		_spoonful = _piece("spoonful")
		_spoon.add_child(_spoonful)
		add_child(_spoon)
		_spoonful.material_override = _contents.mesh.surface_get_material(0) if _contents != null else null


## Puts everything where the hands are. Both fists stand in the axes of what they would hold:
## y along a handle, z towards its edge. `fore` leads from the left elbow to the left hand.
func follow(left: Transform3D, right: Transform3D, fore: Array[Vector3], facing: Basis, seconds: float) -> void:
	var taken := smoothstep(TAKEN.x, TAKEN.y, seconds) * (1.0 - smoothstep(_length - PUT_AWAY, _length - 0.04, seconds))
	visible = taken > 0.01
	global_transform = Transform3D.IDENTITY
	var between := (left.origin + right.origin) * 0.5
	match way:
		Way.BITE:
			var left_over := 1.0
			for i in BITES.size():
				left_over -= smoothstep(BITES[i] - 0.03, BITES[i] + 0.03, seconds) * [0.3, 0.3, 0.4][i]
			_vessel.visible = left_over > 0.02
			_place(_vessel, facing, between, _middle, _size * taken * maxf(left_over, 0.02))
		Way.SPOON:
			_place(_vessel, facing, left.origin + Vector3.UP * 0.012, Vector3.ZERO, taken)
			_place(_spoon, right.basis.orthonormalized(), right.origin, Vector3.ZERO, taken)
			var gone := 0.0
			_spoonful.visible = false
			for moment in SPOONFULS:
				gone += 0.5 * smoothstep(moment.x - 0.08, moment.x, seconds)
				_spoonful.visible = _spoonful.visible or (seconds > moment.x and seconds < moment.y)
			_sink(1.0 - gone)
		Way.SIP:
			var tip := _tip(seconds)
			var turned := facing * Basis(Vector3.RIGHT, -deg_to_rad(tip))
			if item.leaves_behind == &"waterskin":
				# It lies on its side, and the neck is at one end.
				turned = facing * Basis(Vector3.RIGHT, -PI / 2.0 - deg_to_rad(tip) * 1.7)
			_place(_vessel, turned, between, _middle, taken)
			_sink(1.0 - smoothstep(TIPPING[1].x, TIPPING[2].x, seconds))
		Way.TEND:
			_place(_vessel, right.basis.orthonormalized(), right.origin, _middle, taken * _size)
			var share := smoothstep(WINDING.x, WINDING.y, seconds)
			var along := (fore[1] - fore[0]).normalized()
			var side := along.cross(facing.y if absf(along.dot(facing.y)) < 0.9 else facing.x).normalized()
			_wrap.visible = share > 0.02
			_wrap.global_transform = Transform3D(Basis(side, along * 0.10 * maxf(share, 0.02), side.cross(along)), fore[0].lerp(fore[1], 0.66))


func _tip(seconds: float) -> float:
	for i in range(1, TIPPING.size()):
		if seconds < TIPPING[i].x:
			return lerpf(TIPPING[i - 1].y, TIPPING[i].y, smoothstep(TIPPING[i - 1].x, TIPPING[i].x, seconds))
	return 0.0


## `held` is the point of the model that comes to `at`.
func _place(what: MeshInstance3D, turned: Basis, at: Vector3, held: Vector3, size: float) -> void:
	var grown := turned.scaled(Vector3.ONE * maxf(size, 0.001))
	what.global_transform = Transform3D(grown, at - grown * held)


func _sink(level: float) -> void:
	if _contents == null:
		return
	_contents.visible = level > 0.03
	var wide := lerpf(NARROWER, 1.0, level)
	_contents.transform = Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), Vector3.DOWN * DEPTH * (1.0 - level))


static func _piece(title: String) -> MeshInstance3D:
	var root := SPOON.instantiate()
	var piece := MeshInstance3D.new()
	piece.mesh = (root.find_child(title) as MeshInstance3D).mesh
	root.free()
	return piece


## The vessel and what is in it, as two meshes.
static func _split(mesh: Mesh) -> Array[ArrayMesh]:
	var parts: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new()]
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		var part := parts[0 if material == null or material.resource_name in WALLS else 1]
		part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
		part.surface_set_material(part.get_surface_count() - 1, material)
	return parts
