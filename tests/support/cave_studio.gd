extends Node3D
## Development aid: the caves alone, from outside and by torchlight from inside.
## tools/wb shot --fixed-fps 12 res://tests/support/cave_studio.tscn -- FOLDER den,hall

const VIEWS: Dictionary[String, Array] = {
	"out": [Vector3(3.5, 1.2, 9.0), Vector3(0, 1.4, -2), false],
	"in": [Vector3(0, 1.6, 1.6), Vector3(0, 0.6, -6), true],
}
const INSIDE: Dictionary[String, Array] = {
	"den": [[Vector3(0.3, 0.2, -7.6), Vector3(0.6, -0.9, -11.5)], [Vector3(0.6, 0.2, -11.4), Vector3(0.2, 0.2, -4.0)]],
	"hall": [[Vector3(-1.0, -2.4, -19.0), Vector3(-3.4, -3.0, -28.0)], [Vector3(3.0, -2.6, -28.6), Vector3(-5.5, -3.0, -23.0)]],
	"fork": [[Vector3(-0.2, -0.3, -7.0), Vector3(-0.4, -1.4, -13.0)], [Vector3(4.6, -2.4, -17.4), Vector3(8.4, -3.2, -22.0)]],
	"painted": [[Vector3(0.2, -1.8, -16.6), Vector3(1.2, -2.0, -24.0)], [Vector3(3.6, -2.0, -23.0), Vector3(-1.5, -2.2, -18.0)]],
	"mine": [[Vector3(0.1, -1.0, -12.0), Vector3(0.2, -2.6, -22.0)], [Vector3(0.9, -4.2, -27.6), Vector3(1.4, -5.0, -33.0)]],
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var set_ := (load("res://assets/places/caves.glb") as PackedScene).instantiate()
	var stand := WorldEnvironment.new()
	stand.environment = Environment.new()
	stand.environment.background_mode = Environment.BG_COLOR
	stand.environment.background_color = Color(0.5, 0.62, 0.75)
	stand.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	stand.environment.ambient_light_color = Color(0.6, 0.68, 0.8)
	stand.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(stand)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.shadow_enabled = true
	sun.light_energy = 2.2
	add_child(sun)
	var torch := OmniLight3D.new()
	torch.light_color = Color(1.0, 0.62, 0.30)
	torch.light_energy = 2.6
	torch.omni_range = 11.0
	torch.shadow_enabled = true
	add_child(torch)
	var eye := Camera3D.new()
	eye.fov = 68.0
	add_child(eye)
	for id in args[1].split(","):
		var cave := MeshInstance3D.new()
		cave.mesh = (set_.get_node(id) as MeshInstance3D).mesh
		cave.material_override = load("res://materials/cave_rock.tres") as Material
		cave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		add_child(cave)
		var views: Array = [VIEWS["out"], VIEWS["in"]]
		for inside: Array in INSIDE[id]:
			views.append([inside[0], inside[1], true])
		for i in views.size():
			eye.look_at_from_position(views[i][0], views[i][1])
			var is_dark: bool = views[i][2]
			torch.visible = is_dark
			torch.position = eye.position + eye.basis * Vector3(0.5, -0.3, -0.6)
			stand.environment.ambient_light_energy = 0.05 if i > 1 else 1.0
			RenderingServer.global_shader_parameter_set(&"sky_reach", 0.05 if i > 1 else 1.0)
			for f in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/cave_%s_%d.jpg" % [args[0], id, i], 0.9)
		cave.queue_free()
	set_.free()
	get_tree().quit()
