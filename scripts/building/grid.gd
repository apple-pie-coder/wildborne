class_name BuildingGrid
extends RefCounted
## The grid inside a building. Cells are squares on the ground, heights are counted in
## steps. A wall belongs to an edge: side 0 runs along X, side 1 along Z, both at the
## low corner of their cell. Direction 0 looks to -Z, and each further one turns left.

const CELL := 2.4
const STEP := 1.2
const DIRECTIONS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)]


static func ahead(cell: Vector3i, direction: int, rise: int = 0) -> Vector3i:
	var way := DIRECTIONS[posmod(direction, 4)]
	return cell + Vector3i(way.x, rise, way.y)


## The edge of a cell in a direction: x, y, z and side.
static func edge(cell: Vector3i, direction: int) -> Vector4i:
	match posmod(direction, 4):
		0: return Vector4i(cell.x, cell.y, cell.z, 0)
		1: return Vector4i(cell.x, cell.y, cell.z, 1)
		2: return Vector4i(cell.x, cell.y, cell.z + 1, 0)
	return Vector4i(cell.x + 1, cell.y, cell.z, 1)


## The two cells an edge lies between.
static func cells_beside(at: Vector4i) -> Array[Vector3i]:
	var here := Vector3i(at.x, at.y, at.z)
	return [here, here + (Vector3i(0, 0, -1) if at.w == 0 else Vector3i(-1, 0, 0))]


## Both ends of an edge as grid corners.
static func ends(at: Vector4i) -> Array[Vector3i]:
	var here := Vector3i(at.x, at.y, at.z)
	return [here, here + (Vector3i(1, 0, 0) if at.w == 0 else Vector3i(0, 0, 1))]


static func corner(at: Vector3i) -> Vector3:
	return Vector3(at.x * CELL, at.y * STEP, at.z * CELL)


static func cell_centre(cell: Vector3i) -> Vector3:
	return Vector3((cell.x + 0.5) * CELL, cell.y * STEP, (cell.z + 0.5) * CELL)


static func edge_centre(at: Vector4i) -> Vector3:
	return corner(Vector3i(at.x, at.y, at.z)) + (Vector3(CELL * 0.5, 0.0, 0.0) if at.w == 0 else Vector3(0.0, 0.0, CELL * 0.5))


static func cell_at(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))
