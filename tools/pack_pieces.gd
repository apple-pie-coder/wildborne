extends SceneTree
## Writes the list of pieces beside each game file of a release: wildborne-linux.pck gets
## wildborne-linux.pieces. See PackPieces.
##   godot --headless --script res://tools/pack_pieces.gd -- FILE ...


func _init() -> void:
	var failed := false
	for path in OS.get_cmdline_user_args():
		var pieces := PackPieces.of_file(path)
		var file := FileAccess.open(path.get_basename() + ".pieces", FileAccess.WRITE) if pieces != null else null
		if file == null or not file.store_buffer(pieces.to_bytes()):
			printerr("ERROR: no pieces for ", path)
			failed = true
			continue
		print("pieces: %s has %d" % [path.get_file(), pieces.sizes.size()])
	quit(int(failed))
