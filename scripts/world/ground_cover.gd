class_name GroundCover
extends RefCounted
## Ground that something was built on. Grass and small plants do not show there. The
## world only knows squares, not what stands on them.

signal changed(area: Rect2)

class Patch:
	extends RefCounted
	var to_local: Transform2D
	var cells: Dictionary[Vector2i, bool]
	var cell_size: float
	var centre: Vector2
	var radius: float

	func covers(at: Vector2) -> bool:
		var local := to_local * at / cell_size
		return cells.has(Vector2i(floori(local.x), floori(local.y)))


var _patches: Dictionary[int, Patch] = {}


## Replaces what one owner covers. No cells removes it.
func set_patch(owner: int, place: Transform2D, cells: Dictionary[Vector2i, bool], cell_size: float) -> void:
	var before: Patch = _patches.get(owner)
	if before != null and before.cells == cells:
		return
	if cells.is_empty():
		_patches.erase(owner)
	else:
		var patch := Patch.new()
		patch.to_local = place.affine_inverse()
		patch.cells = cells
		patch.cell_size = cell_size
		patch.centre = place.origin
		for cell in cells:
			patch.radius = maxf(patch.radius, ((Vector2(cell) + Vector2.ONE * 0.5) * cell_size).length() + cell_size)
		_patches[owner] = patch
	for touched: Patch in [before, _patches.get(owner)]:
		if touched != null:
			changed.emit(Rect2(touched.centre - Vector2.ONE * touched.radius, Vector2.ONE * touched.radius * 2.0))


func clear() -> void:
	for owner: int in _patches.keys():
		set_patch(owner, Transform2D.IDENTITY, {}, 1.0)


func near(at: Vector2, reach: float) -> Array[Patch]:
	var found: Array[Patch] = []
	for patch: Patch in _patches.values():
		if patch.centre.distance_to(at) < patch.radius + reach:
			found.append(patch)
	return found


func covers(at: Vector2) -> bool:
	for patch: Patch in _patches.values():
		if patch.centre.distance_squared_to(at) < patch.radius * patch.radius and patch.covers(at):
			return true
	return false
