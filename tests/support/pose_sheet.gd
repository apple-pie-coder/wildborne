extends Node3D
## Development aid: renders animation poses side by side and saves a picture.
## tools/wb shot res://tests/support/pose_sheet.tscn -- OUT.png YAW clip@t clip@t / clip@t ...
## An entry like %stone_axe puts that tool into the hand of everything after it.


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	var yaw := float(arguments[1])
	var column := 0
	var row := 0
	var widest := 0
	var shown: PackedStringArray = ["Survivor"]
	var tool: ItemDefinition
	for entry in arguments.slice(2):
		if entry.begins_with("+"):
			shown.append(entry.trim_prefix("+"))
			continue
		if entry.begins_with("%"):
			tool = Session.catalogue.find(StringName(entry.trim_prefix("%")))
			continue
		if entry == "/":
			row += 1
			column = 0
			continue
		var model := (load("res://assets/characters/survivor.glb") as PackedScene).instantiate() as Node3D
		add_child(model)
		model.position = Vector3(column * 1.5, -row * 2.15, 0.0)
		model.rotation_degrees.y = yaw
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			part.visible = String(part.name) in shown
		var player := model.find_child("AnimationPlayer") as AnimationPlayer
		var parts := entry.split("@")
		player.play(parts[0])
		player.seek(float(parts[1]) * player.current_animation_length, true)
		player.pause()
		if tool != null:
			_give(model.find_child("Skeleton3D") as Skeleton3D, tool, parts[0])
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


func _give(skeleton: Skeleton3D, tool: ItemDefinition, clip: StringName) -> void:
	var hand := BoneAttachment3D.new()
	skeleton.add_child(hand)
	hand.bone_name = "RightHand"
	var held := MeshInstance3D.new()
	held.mesh = tool.visual.get_mesh()
	var grip := Basis(PlayerAnimator.GRIP_HANDLE.cross(PlayerAnimator.GRIP_BLADE), PlayerAnimator.GRIP_HANDLE, PlayerAnimator.GRIP_BLADE)
	held.transform = Transform3D(grip, PlayerAnimator.GRIP_POINT - grip * PlayerAnimator.hold_point(clip))
	hand.add_child(held)
