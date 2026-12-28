extends SceneTree
## Prints the name of the Godot that a release needs, as the updater compares it.


func _init() -> void:
	print("engine: ", DownloadUpdate.engine_name())
	quit()
