extends Node3D
## Development aid: films clips playing on the spot, seen from the side and the front.
## tools/wb shot res://tests/support/motion_film.tscn -- FOLDER SECONDS clip clip ...

const RATE := 25


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	var players: Array[AnimationPlayer] = []
	var clips := arguments.slice(2)
	for i in clips.size() * 2:
		@warning_ignore("integer_division")
		var clip := clips[i / 2]
		var model := (load("res://assets/characters/survivor.glb") as PackedScene).instantiate() as Node3D
		add_child(model)
		model.position.x = i * 1.75
		model.rotation_degrees.y = 90.0 if i % 2 == 0 else 20.0
		var player := model.find_child("AnimationPlayer") as AnimationPlayer
		player.play(clip)
		player.speed_scale = 0.0
		players.append(player)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(camera)
	camera.size = players.size() * 1.75 + 0.2
	camera.position = Vector3((players.size() - 1) * 0.875, 1.0, 12.0)
	for frame in 3:
		await get_tree().process_frame
	for frame in int(float(arguments[1]) * RATE):
		for player in players:
			player.seek(fmod(frame / float(RATE), player.current_animation_length), true)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(arguments[0].path_join("film_%03d.png" % frame))
	get_tree().quit()
