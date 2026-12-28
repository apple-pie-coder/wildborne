extends Node
## Development aid: renders the item models into the pictures used by the UI.
## tools/wb shot res://tests/support/icon_studio.tscn

const VIEWS: Dictionary[String, Array] = {
	# item: model, turn in degrees, room around it
	"worn_hatchet": ["hatchet", Vector3(38, 90, 0), 1.06], "log": ["log", Vector3(14, 38, 12), 1.08],
	"stick": ["sticks", Vector3(30, 28, 26), 1.02], "stone": ["stone", Vector3(18, 25, 0), 1.2],
	"plant_fibre": ["fibre", Vector3(20, 25, 28), 1.0], "wild_berries": ["berries", Vector3(28, 0, 0), 1.25],
	"dried_meat": ["dried_meat", Vector3(34, 26, 10), 1.05], "bandage": ["bandage", Vector3(16, 38, 0), 1.25],
}
const SIZE := 192


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/icons")
	var models := (load("res://assets/items/items.glb") as PackedScene).instantiate()
	for item in VIEWS:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(SIZE, SIZE) * 2
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var model := (models.find_child(VIEWS[item][0]) as MeshInstance3D).duplicate() as MeshInstance3D
		viewport.add_child(model)
		model.basis = Basis.from_euler((VIEWS[item][1] as Vector3) * PI / 180.0)
		var box := model.transform * model.mesh.get_aabb()
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = maxf(box.size.x, box.size.y) * (VIEWS[item][2] as float) * 1.08
		camera.position = box.get_center() + Vector3(0, 0, 3)
		var environment := Environment.new()
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color(0, 0, 0, 0)
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(0.72, 0.78, 0.85)
		environment.ambient_light_energy = 0.45
		environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		environment.tonemap_exposure = 0.85
		camera.environment = environment
		viewport.add_child(camera)
		for light: Array in [[Vector3(-42, -35, 0), 1.5, Color(1.0, 0.93, 0.82)], [Vector3(-10, 140, 0), 0.5, Color(0.7, 0.85, 1.0)]]:
			var lamp := DirectionalLight3D.new()
			lamp.rotation_degrees = light[0]
			lamp.light_energy = light[1]
			lamp.light_color = light[2]
			viewport.add_child(lamp)
		for i in 4:
			await RenderingServer.frame_post_draw
		var picture := viewport.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		picture.save_png("res://assets/icons/%s.png" % item)
		viewport.queue_free()
	models.free()
	get_tree().quit()
