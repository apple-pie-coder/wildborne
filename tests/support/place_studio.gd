extends Node3D
## Development aid: models of places on bare ground, each seen from its front and its back.
## tools/wb shot --fixed-fps 12 res://tests/support/place_studio.tscn -- FOLDER tent,cairn [res://file.glb [height of the ground]]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var file: String = args[2] if args.size() > 2 else "res://assets/places/places.glb"
	var stand := WorldEnvironment.new()
	stand.environment = Environment.new()
	stand.environment.background_mode = Environment.BG_COLOR
	stand.environment.background_color = Color(0.55, 0.65, 0.75)
	stand.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	stand.environment.ambient_light_color = Color(0.62, 0.70, 0.82)
	stand.environment.ambient_light_energy = 0.8
	stand.environment.ssao_enabled = true
	stand.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(stand)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.6, 0)
	sun.shadow_enabled = true
	sun.light_energy = 2.4
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	ground.mesh = plane
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.24, 0.23, 0.15)
	ground.material_override = soil
	ground.position.y = float(args[3]) if args.size() > 3 else 0.0
	add_child(ground)
	var eye := Camera3D.new()
	eye.fov = 42.0
	add_child(eye)
	for model in args[1].split(","):
		var show := MeshInstance3D.new()
		show.mesh = PlaceView.model_in(file, model)
		add_child(show)
		for i in show.mesh.get_surface_count():
			if show.mesh.surface_get_material(i).resource_name == "cave_rock":
				show.set_surface_override_material(i, PlaceView.CAVE_ROCK)
		var box := show.mesh.get_aabb()
		var middle := Vector3(box.get_center().x, lerpf(maxf(box.position.y, ground.position.y), box.end.y, 0.48), box.get_center().z)
		var far := maxf(box.size.length(), 0.3) * 1.35
		for i in 2:
			eye.look_at_from_position(middle + Vector3(0.62, 0.34, 1.0 if i == 0 else -1.0).normalized() * far, middle)
			for f in 5:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/studio_%s_%d.jpg" % [args[0], model, i], 0.9)
		show.queue_free()
	get_tree().quit()
