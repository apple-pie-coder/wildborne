extends TestCase
## The recorded clips have to fit the ground: what stands, stands still.

const RATE := 60.0


func test_feet_do_not_slide() -> void:
	var model := (load("res://assets/characters/survivor.glb") as PackedScene).instantiate() as Node3D
	tree.root.add_child(model)
	var player := model.find_child("AnimationPlayer") as AnimationPlayer
	var skeleton := model.find_child("Skeleton3D") as Skeleton3D
	for clip: StringName in [&"walk", &"run", &"sprint", &"crouch_walk"]:
		var speed := PlayerAnimator.CLIP_SPEEDS[clip]
		player.play(clip)
		var frames := roundi(player.current_animation_length * RATE)
		for side: String in ["Left", "Right"]:
			var toes := skeleton.find_bone(side + "Toes")
			var path: Array[Vector3] = []
			for i in frames:
				player.seek(i / RATE, true)
				path.append(skeleton.get_bone_global_pose(toes).origin)
			var lowest: float = path.map(func(at: Vector3) -> float: return at.y).min()
			var slide := 0.0
			var steps := 0
			for i in frames:
				var next := path[(i + 1) % frames]
				if maxf(path[i].y, next.y) < lowest + (0.016 if clip == &"sprint" else 0.009):
					steps += 1
					slide += (path[i].z - next.z) - speed / RATE
			check(steps >= 4, "%s: the %s foot stands (%d frames)" % [clip, side, steps])
			check(absf(slide) < 0.04, "%s: the %s foot slides %.3f m" % [clip, side, slide])
	model.queue_free()


func test_clips_repeat_without_a_jump() -> void:
	var model := (load("res://assets/characters/survivor.glb") as PackedScene).instantiate() as Node3D
	tree.root.add_child(model)
	var player := model.find_child("AnimationPlayer") as AnimationPlayer
	var skeleton := model.find_child("Skeleton3D") as Skeleton3D
	for clip: StringName in [&"idle", &"walk", &"run", &"sprint", &"crouch_walk", &"crouch_idle", &"swim"]:
		player.play(clip)
		check(player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR, "%s repeats" % clip)
		var ends: Array[Transform3D] = []
		for at: float in [0.0, player.current_animation_length - 0.0001]:
			player.seek(at, true)
			ends.append(skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")))
		near(ends[0].origin.distance_to(ends[1].origin), 0.0, "%s closes" % clip, 0.02)
	model.queue_free()
