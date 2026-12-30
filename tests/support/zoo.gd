extends Node3D
## Development aid: photographs animals in moments of their movements, side by side.
## tools/wb shot --resolution 1920x1080 res://tests/support/zoo.tscn -- OUT.jpg stag:walk@0,0.25,0.5 wolf:run@0,0.5

const CELL := Vector2(2.3, 1.5)
## Small animals are shown larger, so that all can be judged.
const SHOWN: Dictionary[String, float] = {"stag": 0.78, "doe": 0.95, "boar": 1.45, "wolf": 1.4, "fox": 2.4, "hare": 2.6, "pike": 2.4, "perch": 5.0, "trout": 3.6, "mackerel": 4.8, "cod": 2.5, "flounder": 4.6, "duck": 3.0, "horse": 0.78, "goat": 1.3, "hen": 2.8, "cock": 2.4}


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	var size := 0
	var row := 0
	for wish in arguments.slice(1):
		var animal := wish.get_slice(":", 0)
		var clip := wish.get_slice(":", 1).get_slice("@", 0)
		var moments := wish.get_slice("@", 1).split(",")
		size = maxi(size, moments.size())
		for i in moments.size():
			var body := (load("res://assets/animals/%s.glb" % animal) as PackedScene).instantiate() as Node3D
			add_child(body)
			body.scale *= SHOWN.get(animal, 1.0) * float(OS.get_environment("NEAR") if OS.has_environment("NEAR") else "1")
			body.position = Vector3(i * CELL.x, -row * CELL.y, 0)
			body.rotation.y = PI * 0.5 + 0.35
			for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
				AnimalCoat.dress(mesh, animal, 10)
			var player := body.find_children("*", "AnimationPlayer")[0] as AnimationPlayer
			player.play(clip)
			player.seek(player.current_animation_length * float(moments[i]), true)
			player.pause()
			var ground := MeshInstance3D.new()
			ground.mesh = BoxMesh.new()
			(ground.mesh as BoxMesh).size = Vector3(CELL.x, 0.02, 1.2)
			ground.position = body.position + Vector3(0, -0.01, 0)
			add_child(ground)
		row += 1
	var camera := Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(row * CELL.y, size * CELL.x * get_viewport().get_visible_rect().size.y / get_viewport().get_visible_rect().size.x) * 1.02
	camera.position = Vector3((size - 1) * CELL.x * 0.5, -(row - 1) * CELL.y * 0.5 + CELL.y * 0.42 + 0.9, 12)
	camera.rotation.x = -0.08
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(arguments[0], 0.92)
	get_tree().quit()
