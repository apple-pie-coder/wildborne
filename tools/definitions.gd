extends SceneTree
## Prints the checksums of all definitions in the project, for tools/export.sh.


func _process(_delta: float) -> bool:
	var sums := Definitions.checksums()
	for path in sums:
		print("definition ", path, " ", sums[path])
	return true
