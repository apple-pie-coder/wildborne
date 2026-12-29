extends "res://tests/support/play_shot.gd"
## Development aid: what each quality level asks of a graphics card and of memory, at places
## that show much. The numbers do not depend on the computer, so they show at once when
## something became more expensive. BUDGETS are the most that a level may cost.
##   tools/wb shot --resolution 1200x540 --rendering-method mobile res://tests/support/budget_profile.tscn -- LEVELS
## LEVELS are numbers, 0 for Low to 3 for Ultra. Without --rendering-method it is the desktop's way of drawing.

## Draw calls, millions of triangles, MB of graphics memory.
const BUDGETS: Array[Vector3] = [Vector3(2600, 1.6, 420), Vector3(4200, 3.0, 480), Vector3(6500, 5.0, 620), Vector3(9000, 9.0, 900)]
const SPOTS: PackedStringArray = ["start", "forest", "wetland", "river", "height", "home"]


func _ready() -> void:
	get_viewport().disable_3d = true
	await get_tree().process_frame
	Session.store = SaveStore.new("user://shots_%d" % OS.get_process_id())
	var failed := false
	for word in OS.get_cmdline_user_args():
		var level := int(word)
		Settings.write(&"quality", level)
		var began := Time.get_ticks_msec()
		await _start()
		if word == OS.get_cmdline_user_args()[0]:
			print("BUDGET world ready after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
		GraphicsQuality.apply(_game.world)
		var most := Vector3.ZERO
		var rows: PackedStringArray = []
		for spot in SPOTS:
			var cost := await _cost_of(spot)
			most = most.max(cost)
			rows.append("%s %d/%.2f" % [spot, cost.x, cost.y])
		var budget := BUDGETS[level]
		var is_fine := most.x <= budget.x and most.y <= budget.y and most.z <= budget.z
		failed = failed or not is_fine
		print("BUDGET level %d: at most %d draw calls, %.2f million triangles, %d MB graphics memory, %d MB in all: %s   (%s)" % [
				level, most.x, most.y, most.z, _process_memory(), "within the budget" if is_fine else "TOO MUCH", ", ".join(rows)])
	get_tree().quit(int(failed))


func _cost_of(spot: String) -> Vector3:
	var island := _game.world.sampler as IslandSampler
	var at := island.spawn_point
	match spot:
		"home":
			_player.place_at(Vector3(at.x, _game.world.height_at(at.x, at.z) + 0.05, at.z), 0.0)
			_game.world.focus_on(_player.global_position)
			CheatCommands.new(_game).run("build hall")
			CheatCommands.new(_game).run("fire")
			for kind: StringName in [&"deer", &"wolf"]:
				_game.wildlife.summon(kind, _player.global_position + Vector3(12.0, 0.0, 6.0), 4)
		"start":
			_player.place_at(Vector3(at.x, _game.world.height_at(at.x, at.z) + 0.05, at.z), 0.0)
			_game.world.focus_on(_player.global_position)
		_:
			await _place(spot)
	while not _game.world.is_settled():
		await get_tree().process_frame
	_game.grass.update_around(_player.global_position, true)
	var most := Vector3.ZERO
	# Round about, because one direction may show nothing but water.
	for turn in 4:
		_player.camera_rig.yaw = turn * PI / 2.0
		_player.camera_rig.pitch = -0.08
		get_viewport().disable_3d = false
		for i in 2:
			await RenderingServer.frame_post_draw
		most = most.max(Vector3(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0))
		get_viewport().disable_3d = true
	return most


## The places are only visited, not photographed.
func _snap(_title: String) -> void:
	pass


func _process_memory() -> int:
	for line in FileAccess.get_file_as_string("/proc/self/status").split("\n"):
		if line.begins_with("VmRSS"):
			return line.to_int() / 1024
	return 0
