class_name UpdateProbe
extends Node
## Debug builds only, for tools/download_test.sh: waits in the menu until an update is
## ready, photographs it and brings it in, by reloading or by quitting.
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
		get_tree().quit()
		return
	var give_up := Time.get_ticks_msec() + 80000
	while not Updates.has_news() and Updates.problem.is_empty() and Time.get_ticks_msec() < give_up:
		await get_tree().create_timer(0.2).timeout
	print("probe: %s ready after %.0f s %s" % [Updates.version, Time.get_ticks_msec() / 1000.0, Updates.problem])
	await get_tree().create_timer(0.6).timeout
	await _photograph(folder.path_join("ready.png"))
	if OS.get_environment("WILDBORNE_PROBE_WAY") == "quit":
		get_tree().quit()
	else:
		Updates.reload()


func _photograph(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
