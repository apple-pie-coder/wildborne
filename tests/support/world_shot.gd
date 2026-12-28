extends Node
## Development aid: photographs the wilderness without a player.
## tools/wb shot res://tests/support/world_shot.tscn -- FOLDER SEED name:x,z,above,yaw,pitch,hour ...
## x and z are offsets from the starting point.


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	var world := (load("res://scenes/world/wilderness.tscn") as PackedScene).instantiate() as GameWorld
	add_child(world)
	var camera := Camera3D.new()
	camera.fov = 62.0
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	var started := Time.get_ticks_msec()
	await world.build(int(arguments[1]))
	print("world built in %d ms, spawn %s, lake %s r %.0f" % [Time.get_ticks_msec() - started, world.sampler.spawn_point, world.sampler.lake_centre, world.sampler.lake_radius])
	var counts: Dictionary[StringName, int] = {}
	for resource in world.all_resources():
		counts[resource.definition.id] = counts.get(resource.definition.id, 0) + 1
	print(counts)
	var grass := world.get_node("GrassField") as GrassField
	grass.world = world
	for shot in arguments.slice(2):
		var numbers := shot.get_slice(":", 1).split_floats(",")
		var at := world.sampler.spawn_point + Vector3(numbers[0], 0, numbers[1])
		camera.position = Vector3(at.x, maxf(world.height_at(at.x, at.z), 0.0) + numbers[2], at.z)
		camera.rotation_degrees = Vector3(numbers[4], numbers[3], 0)
		(world.get_node("DayNight") as DayNight).show_time(numbers[5])
		grass.update_around(camera.position, true)
		for i in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(arguments[0].path_join(shot.get_slice(":", 0) + ".jpg"), 0.88)
		print("%s: %d draw calls, %.2f M triangles" % [shot.get_slice(":", 0), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	get_tree().quit()
