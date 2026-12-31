extends Node3D
## Development aid: renders animation poses side by side and saves a picture.
## tools/wb shot res://tests/support/pose_sheet.tscn -- OUT.png YAW clip@t clip@t / clip@t ...
## An entry like %stone_axe puts that tool into the hand of everything after it, one like
## body=woman changes who is shown, and one like +LeatherJacket what they wear.
## With an item like ~bean_stew somebody eats it, at the time after the @ alone.


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	var yaw := float(arguments[1])
	var column := 0
	var row := 0
	var widest := 0
	var worn: Array[StringName] = []
	var looks := Looks.new()
	var tool: ItemDefinition
	var meal: ItemDefinition
	for entry in arguments.slice(2):
		if entry.begins_with("+"):
			worn.append(StringName(entry.trim_prefix("+")))
			continue
		if entry.begins_with("%"):
			tool = Session.catalogue.find(StringName(entry.trim_prefix("%")))
			continue
		if entry.begins_with("~"):
			meal = Session.catalogue.find(StringName(entry.trim_prefix("~")))
			continue
		if entry.contains("="):
			looks.set(entry.get_slice("=", 0), StringName(entry.get_slice("=", 1)))
			continue
		if entry == "/":
			row += 1
			column = 0
			continue
		var model := Figure.of(looks)
		add_child(model)
		model.position = Vector3(column * 1.5, -row * 2.15, 0.0)
		model.rotation_degrees.y = yaw
		model.wear(worn)
		var player := model.player
		var parts := entry.split("@")
		var eaten: MealView
		if meal != null:
			eaten = MealView.new(meal, func(clip: StringName) -> float: return player.get_animation(clip).length)
			parts[0] = String(eaten.clip)
			add_child(eaten)
		player.play(parts[0])
		player.seek(float(parts[1]) * player.current_animation_length, true)
		player.pause()
		if eaten != null:
			var bone := func(title: String) -> Transform3D: return model.skeleton.global_transform * model.skeleton.get_bone_global_pose(model.skeleton.find_bone(title))
			var fore: Array[Vector3] = [(bone.call("LeftLowerArm") as Transform3D).origin, (bone.call("LeftHand") as Transform3D).origin]
			eaten.follow((bone.call("LeftHand") as Transform3D) * model.body.grip(true), (bone.call("RightHand") as Transform3D) * model.body.grip(false), fore, model.global_basis.orthonormalized(), player.current_animation_position)
		if tool != null:
			_give(model, tool, parts[0])
		var floor_line := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.4, 0.02, 1.4)
		floor_line.mesh = box
		add_child(floor_line)
		floor_line.position = model.position - Vector3(0, 0.012, 0)
		column += 1
		widest = maxi(widest, column)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	var span := Vector2(widest * 1.5, (row + 1) * 2.15)
	camera.size = maxf(span.y + 0.1, span.x * 9.0 / 16.0)
	camera.position = Vector3((widest - 1) * 0.75, 0.95 - row * 1.075, 20.0)
	camera.rotation_degrees.x = -4.0
	camera.position.y += 1.4
	for i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(arguments[0])
	get_tree().quit()


func _give(figure: Figure, tool: ItemDefinition, clip: StringName) -> void:
	var hand := BoneAttachment3D.new()
	figure.skeleton.add_child(hand)
	hand.bone_name = "RightHand"
	var held := MeshInstance3D.new()
	held.mesh = tool.visual.get_mesh()
	var grip := Basis(figure.body.grip_handle.cross(figure.body.grip_blade), figure.body.grip_handle, figure.body.grip_blade)
	held.transform = Transform3D(grip, figure.body.grip_point - grip * PlayerAnimator.hold_point(clip))
	hand.add_child(held)
