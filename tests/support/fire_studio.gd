extends Node3D
## Development aid: a fire on its own, drawn for a few seconds, then photographed.
## tools/wb shot --fixed-fps 20 res://tests/support/fire_studio.tscn -- OUT.png


func _ready() -> void:
	var definition := load("res://data/stations/campfire.tres") as StationDefinition
	for i in 3:
		var place := Node3D.new()
		add_child(place)
		place.position.x = (i - 1) * 1.3
		var fire := FireView.new(1.0 if i < 2 else 0.42)
		place.add_child(fire)
		fire.is_burning = true
		var post := MeshInstance3D.new()
		if i == 1:
			post.mesh = definition.visual.get_mesh()
		else:
			post.mesh = BoxMesh.new()
			(post.mesh as BoxMesh).size = Vector3(0.05, 0.02, 0.05)
		place.add_child(post)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 0.9, 3.2)
	camera.look_at(Vector3(0, 0.45, 0))
	camera.fov = 45.0
	for i in 45:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
