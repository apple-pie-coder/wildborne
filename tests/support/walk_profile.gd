extends Node
## Development aid: crosses the island in a straight line and times the work the main
## thread does for the world, frame by frame. Nothing is drawn, uploads do happen.
## tools/wb shot res://tests/support/walk_profile.tscn -- METRES METRES_PER_SECOND QUALITY


func _ready() -> void:
	get_viewport().disable_3d = true
	await get_tree().process_frame
	var arguments := OS.get_cmdline_user_args()
	var distance := float(arguments[0])
	var pace := float(arguments[1])
	Session.world_seed = 1234
	Settings.write(&"quality", int(arguments[2]))
	var game := (load(Session.GAME_SCENE) as PackedScene).instantiate() as Game
	get_tree().root.add_child(game)
	var began := Time.get_ticks_msec()
	while not game.is_running:
		await get_tree().process_frame
	print("ready after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	while not game.world.is_settled():
		await get_tree().process_frame
	print("everything in view after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	game.set_process(false)
	game.world.set_process(false)
	var from := Vector3(-distance * 0.5, 0.0, 300.0)
	game.player.global_position = Vector3(from.x, game.world.sampler.height(from.x, from.z), from.z)
	game.world.focus_on(game.player.global_position)
	while not game.world.is_settled():
		game.world._process(0.016)
		await get_tree().process_frame
	var costs: Array[float] = []
	var memory: PackedStringArray = []
	var gaps := 0
	var walked := 0.0
	var last := Time.get_ticks_usec()
	while walked < distance:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var delta := minf((now - last) / 1e6, 0.1)
		last = now
		if int(walked / distance * 5.0) >= memory.size():
			memory.append("%d MB, %d nodes" % [OS.get_static_memory_usage() / 1048576, get_tree().get_node_count()])
		walked += pace * delta
		var x := from.x + walked
		game.player.global_position = Vector3(x, game.world.surface_height_at(x, from.z), from.z)
		gaps += int(not game.world.is_solid_at(x, from.z))
		var started := Time.get_ticks_usec()
		game.world._process(delta)
		game._process(delta)
		costs.append((Time.get_ticks_usec() - started) / 1000.0)
	costs.sort()
	print("%d frames: half below %.2f ms, 99%% below %.2f ms, longest %.2f ms, %d over 8 ms, %d without ground" % [costs.size(),
		costs[costs.size() / 2], costs[int(costs.size() * 0.99)], costs[-1], costs.filter(func(cost: float) -> bool: return cost > 8.0).size(), gaps])
	print("memory along the way: ", " · ".join(memory))
	get_tree().quit()
