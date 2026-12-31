extends "res://tests/support/play_shot.gd"
## Development aid: what each quality level asks of a graphics card and of memory, at places
## that show much. The numbers do not depend on the computer, so they show at once when
## something became more expensive. BUDGETS are the most that a level may cost.
##   tools/wb shot --resolution 1200x540 --rendering-method mobile res://tests/support/budget_profile.tscn -- LEVELS
## LEVELS are numbers, 0 for Low to 3 for Ultra, with places to look at if not all are wanted, as in
## 0:start,home. Without --rendering-method it is the desktop's way of drawing.
## Software draws the pixels here, which takes long and says nothing. So most pictures are
## drawn coarsely, which changes neither what is drawn nor in how much detail, and the memory
## that a full picture needs on top of that is measured once.

## Draw calls, millions of triangles, MB of graphics memory without the picture itself.
const BUDGETS: Array[Vector3] = [Vector3(1500, 1.0, 400), Vector3(2200, 2.0, 500), Vector3(2800, 3.0, 560), Vector3(3800, 4.5, 760)]
## MB for the picture itself and its effects, on a phone and in full HD on a computer.
const PICTURE_BUDGET := {&"mobile": 20.0, &"forward_plus": 120.0}
const COARSE := 0.25
const SPOTS: PackedStringArray = ["start", "forest", "wetland", "river", "height", "coast", "kelp", "home"]

## What the buffers of a full picture need beyond those of a coarse one. Below 0 until known.
var _picture_mb: float = -1.0


func _ready() -> void:
	get_viewport().disable_3d = true
	await get_tree().process_frame
	Session.store = SaveStore.new("user://shots_%d" % OS.get_process_id())
	var failed := false
	for word in OS.get_cmdline_user_args():
		var level := int(word.get_slice(":", 0))
		var spots := word.get_slice(":", 1).split(",") if word.contains(":") else SPOTS
		Settings.write(&"quality", level)
		# An enlarged interface needs memory of its own, and other pictures may have left one behind.
		Settings.write(&"hud_scale", 1.0)
		var began := Time.get_ticks_msec()
		await _start()
		if word == OS.get_cmdline_user_args()[0]:
			print("BUDGET world ready after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
		GraphicsQuality.apply(_game.world)
		var most := Vector3.ZERO
		var rows: PackedStringArray = []
		_picture_mb = -1.0
		for spot in spots:
			var cost := await _cost_of(spot)
			most = most.max(cost)
			rows.append("%s %d/%.2f" % [spot, cost.x, cost.y])
		var budget := BUDGETS[level]
		var is_fine: bool = most.x <= budget.x and most.y <= budget.y and most.z <= budget.z and _picture_mb <= PICTURE_BUDGET[RenderingServer.get_current_rendering_method()]
		failed = failed or not is_fine
		print("BUDGET level %d: at most %d draw calls, %.2f million triangles, %d MB graphics memory and %d MB for the picture, %d MB in all: %s   (%s)" % [
				level, most.x, most.y, most.z, _picture_mb, _process_memory(), "within the budget" if is_fine else "TOO MUCH", ", ".join(rows)])
	Farewell.quit(get_tree(), int(failed))


func _cost_of(spot: String) -> Vector3:
	var began := Time.get_ticks_msec()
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
			# One's own animals stand at the house, of every kind and look.
			for kind: StringName in [&"goat", &"goat", &"fowl", &"fowl", &"horse"]:
				var species := _game.wildlife.habitat.species[_game.wildlife.habitat.index_of(kind)]
				var place := _player.global_position + Vector3(-5.0 + _game.livestock.kept.size() * 1.6, 0.0, 7.0)
				var knows := _game.livestock.add(species, _game.livestock.kept.size() % 2, Vector3(place.x, _game.world.height_at(place.x, place.z), place.z))
				knows.has_halter = kind == &"horse"
			for thing: String in ["trough", "nest"]:
				var place := _player.global_position + Vector3(3.0 if thing == "nest" else -3.0, 0.0, 5.0)
				_game.stations.place(load("res://data/stations/%s.tres" % thing) as StationDefinition, Vector3(place.x, _game.world.height_at(place.x, place.z), place.z), 0.4)
		"start":
			_player.place_at(Vector3(at.x, _game.world.height_at(at.x, at.z) + 0.05, at.z), 0.0)
			_game.world.focus_on(_player.global_position)
		"coast":
			var beach := Vector2(at.x, at.z)
			while island.height(beach.x, beach.y) > -0.3 or not island.is_salt_water(beach.x, beach.y):
				beach.y += 3.0
			_player.place_at(Vector3(beach.x, island.height(beach.x, beach.y - 6.0) + 0.1, beach.y - 6.0), PI)
			_game.world.focus_on(_player.global_position)
		"kelp":
			# Under water, in the first forest of kelp off the beach.
			var placer := ResourcePlacer.new(island, GameWorld.load_definitions())
			var out := Vector2(at.x, at.z)
			var many := 0
			while many < 12:
				out.y += 20.0
				many = 0
				if island.is_salt_water(out.x, out.y) and island.height(out.x, out.y) < -4.0:
					for one in placer.place(Rect2(out.x - 16.0, out.y - 16.0, 32.0, 32.0)):
						many += int(one.definition.id == &"kelp")
			_player.place_at(Vector3(out.x, -0.9, out.y), 0.0)
			_game.world.focus_on(_player.global_position)
			while not _game.world.is_settled():
				await get_tree().process_frame
			for i in 40:
				await get_tree().physics_frame
			if not _player.diver.dive():
				print("BUDGET no dive at %s" % out)
			_player.global_position.y = island.height(out.x, out.y) + 1.4
		_:
			await _place(spot)
	while not _game.world.is_settled():
		await get_tree().process_frame
	_game.grass.update_around(_player.global_position, true)
	var arrived := Time.get_ticks_msec()
	var most := Vector3.ZERO
	get_viewport().scaling_3d_scale = COARSE
	# Round about, because one direction may show nothing but water.
	for turn in 4:
		_player.camera_rig.yaw = turn * PI / 2.0
		_player.camera_rig.pitch = -0.08
		most = most.max(await _draw())
	if _picture_mb < 0.0:
		var coarse := await _draw()
		get_viewport().scaling_3d_scale = 1.0
		var full := await _draw()
		_picture_mb = full.z - coarse.z
		print("  a full picture: %d draw calls, %.3f million triangles, %.1f MB more; a coarse one: %d, %.3f" % [full.x, full.y, _picture_mb, coarse.x, coarse.y])
	print("  %s (%d + %d s): textures %d MB, buffers %d MB" % [spot, (arrived - began) / 1000, (Time.get_ticks_msec() - arrived) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
	return most


## Draws and returns what that took.
func _draw() -> Vector3:
	get_viewport().disable_3d = false
	for i in 2:
		await RenderingServer.frame_post_draw
	var cost := Vector3(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)
	get_viewport().disable_3d = true
	return cost


## The places are only visited, not photographed.
func _snap(_title: String) -> void:
	pass


## In MB. Files in /proc have no length, so Godot reads them as empty; `cat` does not.
func _process_memory() -> int:
	var said: Array = []
	OS.execute("cat", ["/proc/%d/status" % OS.get_process_id()], said)
	for line in "".join(said).split("\n"):
		if line.begins_with("VmRSS"):
			return line.to_int() / 1024
	return 0
