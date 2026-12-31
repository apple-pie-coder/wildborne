extends Node3D
## Development aid: a sheet of survivors side by side.
## tools/wb shot res://tests/support/people.tscn -- OUT.png DISTANCE YAW who who / who ...
## `who` is made of words like body=woman,face=face_2,hair=bob01,+LeatherJacket,hat=reed_hat,clip=walk@0.3

## Rows below stand in front, so that they hide the bodies of those above.
const APART := Vector2(0.42, 0.42)


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	var distance := float(arguments[1])
	var is_whole := distance > 1.5
	var apart := Vector2(1.0, 2.0) if is_whole else APART
	var at := Vector2i.ZERO
	var most := 0
	for entry in arguments.slice(3):
		if entry == "/":
			at = Vector2i(0, at.y + 1)
			continue
		var data := {}
		var parts: Array[StringName] = []
		var hat: StringName = &""
		var clip := "idle@0"
		for word in entry.split(",", false):
			if word.begins_with("+"):
				parts.append(StringName(word.trim_prefix("+")))
			elif word.begins_with("hat="):
				hat = StringName(word.get_slice("=", 1))
			elif word.begins_with("clip="):
				clip = word.get_slice("=", 1)
			else:
				data[word.get_slice("=", 0)] = word.get_slice("=", 1)
		var figure := Figure.of(Looks.from_data(data))
		add_child(figure)
		figure.set_process(false)
		for mood in ["blink", "gasp", "strain"]:
			if data.has(mood):
				figure._shape(figure._head, mood, float(data[mood]))
				figure._shape(figure._beard, mood, float(data[mood]))
		figure.wear(parts)
		for part in parts:
			figure.show_wear(part, float(data.get("wear", 0.0)))
		if hat != &"":
			_put_hat(figure, hat)
			if data.has("wear"):
				WornCloth.show(figure.skeleton.get_child(-1).get_child(0) as MeshInstance3D, float(data["wear"]))
		figure.rotation_degrees.y = float(arguments[2])
		figure.player.play(clip.get_slice("@", 0))
		figure.player.seek(float(clip.get_slice("@", 1)) * figure.player.current_animation_length, true)
		figure.player.pause()
		await get_tree().process_frame
		var head := figure.skeleton.get_bone_global_pose(figure.skeleton.find_bone("Head")).origin
		var middle := Vector3(0.0, 0.88, 0.0) if is_whole else Basis(Vector3.UP, figure.rotation.y) * head + Vector3(0.0, 0.05, 0.0)
		figure.position = Vector3(at.x * apart.x, -at.y * apart.y, at.y * 1.2) - middle
		most = maxi(most, at.x)
		at.x += 1
	var camera := Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var span := Vector2((most + 1) * apart.x, (at.y + 1) * apart.y)
	var window := get_viewport().get_visible_rect().size
	camera.size = maxf(span.y, span.x * window.y / window.x)
	camera.position = Vector3(most * apart.x * 0.5, -at.y * apart.y * 0.5, 12.0)
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(arguments[0], 0.92)
	get_tree().quit()


func _put_hat(figure: Figure, id: StringName) -> void:
	var item := Session.catalogue.find(id)
	var bone := BoneAttachment3D.new()
	figure.skeleton.add_child(bone)
	bone.bone_name = "Head"
	var hat := MeshInstance3D.new()
	hat.mesh = item.worn_visual.get_mesh()
	hat.transform = figure.body.head_fit(load("res://data/looks/man.tres") as BodyDefinition) * item.worn_visual.local_transform()
	bone.add_child(hat)
	figure.press_hair(true, "pack" in OS.get_cmdline_user_args()[0])
