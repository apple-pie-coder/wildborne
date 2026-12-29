class_name UpdateProbe
extends Node
## Debug builds only, for tools/download_test.sh and tools/update_check.sh: waits in the menu
## until an update is ready, photographs it and brings it in, by reloading or by quitting.
## Without a screen it writes its version down instead of taking a picture.
##   WILDBORNE_PROBE=FOLDER WILDBORNE_PROBE_WAY=reload|quit Wildborne

const FLAG := "WILDBORNE_PROBE"


static func is_wanted() -> bool:
	return OS.is_debug_build() and OS.has_environment(FLAG)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var folder := OS.get_environment(FLAG)
	var version := str(ProjectSettings.get_setting("application/config/version"))
	print("probe: version %s%s" % [version, ", just updated" if Updates.was_just_updated() else ""])
	# The one that quits is started again by hand and only has to say its version.
	if Updates.was_just_updated() or OS.has_environment("WILDBORNE_PROBE_LAST"):
		await get_tree().create_timer(1.5).timeout
		await _photograph(folder.path_join("updated.png"))
		Farewell.quit(get_tree())
		return
	var give_up := Time.get_ticks_msec() + 80000
	while not Updates.has_news() and Updates.problem.is_empty() and Time.get_ticks_msec() < give_up:
		await get_tree().create_timer(0.2).timeout
	print("probe: %s ready after %.0f s %s" % [Updates.version, Time.get_ticks_msec() / 1000.0, Updates.problem])
	await get_tree().create_timer(0.6).timeout
	await _photograph(folder.path_join("ready.png"))
	if OS.get_environment("WILDBORNE_PROBE_WAY") == "quit" or not Updates.has_news():
		Farewell.quit(get_tree())
	else:
		Updates.reload()


func _photograph(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		var note := FileAccess.open(path.get_basename() + ".txt", FileAccess.WRITE)
		note.store_string(str(ProjectSettings.get_setting("application/config/version")))
		note.close()
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
