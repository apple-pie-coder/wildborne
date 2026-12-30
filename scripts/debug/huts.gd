class_name Huts
extends RefCounted
## Sample buildings for the debug console, tests and pictures, put together in the order a
## player would.

static var _parts: Dictionary[StringName, BuildingPart] = {}


static func part(id: StringName) -> BuildingPart:
	if _parts.is_empty():
		for found in BuildingField.load_parts():
			_parts[found.id] = found
	return _parts[id]


static func book() -> Dictionary[StringName, BuildingPart]:
	part(&"wall")
	return _parts


static func add(to: Building, id: StringName, x: int, y: int, z: int, side: int = 0, turn: int = 0) -> String:
	var placed := PlacedPart.new(part(id), Vector4i(x, y, z, side), turn)
	var problem := to.problem_with(placed)
	if problem.is_empty():
		to.put(placed)
	return problem


## Two by two cells with a doorway, a window and a gabled roof. Returns what went wrong.
static func hut(to: Building, material: String = "", with_door: bool = true) -> PackedStringArray:
	var problems: PackedStringArray = []
	var steps: Array[Array] = []
	for x in 2:
		for z in 2:
			steps.append([material + "foundation", x, 0, z])
	for i in 2:
		steps.append([material + ("doorway" if i == 0 else "wall"), i, 0, 2, 0, 0])
		steps.append([material + "wall", i, 0, 0, 0, 1])
		steps.append([material + ("window_wall" if i == 0 else "wall"), 0, 0, i, 1, 0])
		steps.append([material + "wall", 2, 0, i, 1, 1])
	if with_door:
		steps.append(["door", 0, 0, 2, 0, 0])
	for x in 2:
		steps.append(["roof", x, 2, 1, 0, 0])
		steps.append(["roof", x, 2, 0, 0, 2])
	for x: int in [0, 2]:
		steps.append([material + "gable", x, 2, 1, 1, 1])
		steps.append([material + "gable", x, 2, 0, 1, 0])
	for step in steps:
		var problem := add(to, StringName(step[0]), step[1], step[2], step[3], step[4] if step.size() > 4 else 0, step[5] if step.size() > 5 else 0)
		if not problem.is_empty():
			problems.append("%s: %s" % [step, problem])
	return problems


## A fence all around, with a gate in the middle of the near side. `height_at` gives the ground.
static func pen(to: Building, width: int, depth: int, height_at: Callable) -> PackedStringArray:
	var problems: PackedStringArray = []
	var steps: Array[Vector4i] = []
	for x in width:
		steps.append_array([Vector4i(x, 0, 0, 0), Vector4i(x, 0, depth, 0)])
	for z in depth:
		steps.append_array([Vector4i(0, 0, z, 1), Vector4i(width, 0, z, 1)])
	for at in steps:
		var is_gate := at == Vector4i(floori(width * 0.5), 0, depth, 0)
		var placed := PlacedPart.new(part(&"gate" if is_gate else &"fence"), at)
		for i in 2:
			var corner := to.frame * BuildingGrid.corner(BuildingGrid.ends(at)[i])
			placed.ends[i] = float(height_at.call(corner.x, corner.z)) - corner.y
		var problem := to.problem_with(placed)
		if problem.is_empty():
			to.put(placed)
		else:
			problems.append("%s: %s" % [at, problem])
	return problems


## A long house with an upper floor, for measuring.
static func hall(to: Building, wanted: int) -> void:
	var width := 5
	var length := 0
	while to.size() < wanted:
		var z := length
		length += 1
		for x in width:
			add(to, &"foundation", x, 0, z)
		for y: int in [0, 2]:
			add(to, &"wall", 0, y, z, 1)
			add(to, &"wall", width, y, z, 1, 1)
			add(to, &"wall", 2, y, z, 1)
			if y == 0:
				for x in width:
					add(to, &"floor", x, 2, z)
		for x in width:
			add(to, &"floor", x, 4, z)
