extends Node
## Development aid: digs along a slope and times what a stroke costs the main thread, when it is
## made and when the new ground is put in place. Uploads happen, nothing is drawn.
## tools/wb shot res://tests/support/dig_profile.tscn -- QUALITY


func _ready() -> void:
	get_viewport().disable_3d = true
	await get_tree().process_frame
	Session.world_seed = 1234
	Settings.write(&"quality", int(OS.get_cmdline_user_args()[0]))
	var game := (load(Session.GAME_SCENE) as PackedScene).instantiate() as Game
	get_tree().root.add_child(game)
	while not game.is_running or not game.world.is_settled():
		await get_tree().process_frame
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	var world := game.world
	var middle := game.player.global_position
	var asking: Array[float] = []
	var placing: Array[float] = []
	var waits: Array[float] = []
	var level := world.height_at(middle.x, middle.z) + 0.6
	world.set_process(false)
	for i in 60:
		var at := middle + Vector3(sin(i * 0.7), 0.0, cos(i * 0.7)) * (3.0 + i * 0.12)
		world.prepare_to_dig(at)
		for frame in 20:
			world._process(0.016)
			await get_tree().process_frame
		var began := Time.get_ticks_usec()
		var stroke := Levelling.plan(world, game.buildings, game.stations, at, level)
		var planned := Time.get_ticks_usec()
		if stroke.points.is_empty():
			continue
		world.dig(stroke.points)
		asking.append((Time.get_ticks_usec() - began) / 1000.0)
		var longest := 0.0
		var frames := 0
		for frame in 40:
			var from := Time.get_ticks_usec()
			world._process(0.016)
			var cost := (Time.get_ticks_usec() - from) / 1000.0
			if cost > longest:
				longest = cost
				frames = frame
			await get_tree().process_frame
		placing.append(longest)
		waits.append(frames)
		if i == 0:
			print("first plan %.2f ms" % ((planned - began) / 1000.0))
	for row: Array in [["planning and asking", asking], ["putting in place", placing], ["frames until then", waits]]:
		var sorted: Array = row[1]
		sorted.sort()
		print("DIG %s: half below %.2f, 90%% below %.2f, most %.2f (%d strokes)" % [row[0], sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.9)], sorted[-1], sorted.size()])
	get_tree().quit()
