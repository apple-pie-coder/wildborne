extends Node
## Development aid: what one frame of the real game costs in script and physics.
## tools/wb godot --headless res://tests/support/frame_profile.tscn


func _ready() -> void:
	await get_tree().process_frame
	if OS.get_cmdline_user_args().has("nodraw"):
		RenderingServer.render_loop_enabled = false
	Session.store = SaveStore.new("user://profile")
	Session.world_seed = 1234
	var game := (load(Session.GAME_SCENE) as PackedScene).instantiate() as Game
	get_tree().root.add_child(game)
	while not game.is_running:
		await get_tree().process_frame
	var player := game.player
	player.reads_devices = false
	var forest := Vector2(-90, 60)
	var lake := game.world.sampler.lake_centre
	for place: Array in [["start", null], ["lake", Vector3(lake.x, -1.2, lake.y)], ["forest", Vector3(forest.x, game.world.height_at(forest.x, forest.y) + 0.1, forest.y)]]:
		if place[1] != null:
			player.place_at(place[1], 0.0)
		player.input.move = Vector2(0, -1)
		var times: Array[float] = []
		var physics: Array[float] = []
		for i in 90 if DisplayServer.get_name() == "headless" else 12:
			await get_tree().process_frame
			times.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		times.sort()
		physics.sort()
		print("%-7s process median %.2f, worst %.2f ms   physics step median %.2f, worst %.2f ms" % [place[0], times[times.size() / 2], times[-1], physics[physics.size() / 2], physics[-1]])
	var at := player.global_position
	for task: Array in [["grass, moved 9 m", func(i: int) -> void: game.grass.update_around(at + Vector3(i * 9.0, 0, 0))], ["grass, standing", func(_i: int) -> void: game.grass.update_around(at)],
			["colliders, moved 9 m", func(i: int) -> void: game.world.focus_on(at + Vector3(i * 9.0, 0, 0), true)], ["sky and light", func(i: int) -> void: game.day_night.show_time(i * 0.5)],
			["things in reach", func(_i: int) -> void: game.world.harvestable_near(at, 3.0)], ["regrowth check", func(_i: int) -> void: game.world.regrow()]]:
		# Whatever the task before left to do must not count here.
		game.grass.update_around(at, true)
		var began := Time.get_ticks_usec()
		for i in 10:
			(task[1] as Callable).call(i)
		print("%-22s %.3f ms" % [task[0], (Time.get_ticks_usec() - began) / 10000.0])
	get_tree().quit()
