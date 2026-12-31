extends TestCase
## The recorded clips have to fit the ground: what stands, stands still.

const RATE := 60.0


func test_feet_do_not_slide() -> void:
	for body in _bodies():
		_feet_stay(body)


func _feet_stay(body: BodyDefinition) -> void:
	var model := (load(body.model_path()) as PackedScene).instantiate() as Node3D
	tree.root.add_child(model)
	var player := model.find_child("AnimationPlayer") as AnimationPlayer
	var skeleton := model.find_child("Skeleton3D") as Skeleton3D
	for clip: StringName in [&"walk", &"run", &"sprint", &"crouch_walk"]:
		var speed := body.clip_speeds[clip]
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
			check(steps >= 4, "%s, %s: the %s foot stands (%d frames)" % [body.id, clip, side, steps])
			check(absf(slide) < 0.04, "%s, %s: the %s foot slides %.3f m" % [body.id, clip, side, slide])
	model.queue_free()


func test_clips_repeat_without_a_jump() -> void:
	for body in _bodies():
		_clips_close(body)


func _clips_close(body: BodyDefinition) -> void:
	var model := (load(body.model_path()) as PackedScene).instantiate() as Node3D
	tree.root.add_child(model)
	var player := model.find_child("AnimationPlayer") as AnimationPlayer
	var skeleton := model.find_child("Skeleton3D") as Skeleton3D
	for clip: StringName in [&"idle", &"walk", &"run", &"sprint", &"crouch_walk", &"crouch_idle", &"swim"]:
		player.play(clip)
		check(player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR, "%s, %s repeats" % [body.id, clip])
		var ends: Array[Transform3D] = []
		for at: float in [0.0, player.current_animation_length - 0.0001]:
			player.seek(at, true)
			ends.append(skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")))
		near(ends[0].origin.distance_to(ends[1].origin), 0.0, "%s, %s closes" % [body.id, clip], 0.02)
	model.queue_free()


## Both hands stay on the handle through the whole swing.
func test_both_hands_hold_the_handle() -> void:
	for body in _bodies():
		_hands_hold(body)


func _hands_hold(body: BodyDefinition) -> void:
	var model := (load(body.model_path()) as PackedScene).instantiate() as Node3D
	tree.root.add_child(model)
	var player := model.find_child("AnimationPlayer") as AnimationPlayer
	var skeleton := model.find_child("Skeleton3D") as Skeleton3D
	# How far below the right hand the left one is. A spade is held at its end.
	var apart := {&"dig": -0.46}
	for clip: StringName in PlayerAnimator.TWO_HANDED + ([&"dig"] as Array[StringName]):
		player.play(clip)
		var furthest := 0.0
		var lowest := INF
		for i in 20:
			player.seek(player.current_animation_length * i / 20.0, true)
			var right := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
			var left := skeleton.get_bone_global_pose(skeleton.find_bone("LeftHand"))
			var above := right * body.grip_point
			var below := above - (right.basis.orthonormalized() * body.grip_handle).normalized() * (apart.get(clip, PlayerAnimator.HANDS_APART) as float)
			furthest = maxf(furthest, (left * (body.grip_point * Vector3(-1, 1, 1))).distance_to(below))
			lowest = minf(lowest, skeleton.get_bone_global_pose(skeleton.find_bone("LeftFoot")).origin.y)
		check(furthest < 0.05, "%s, %s: the left hand is at most %.3f m off the handle" % [body.id, clip, furthest])
		check(lowest > 0.0, "%s, %s: feet over the ground" % [body.id, clip])
	model.queue_free()


func test_every_action_has_a_clip_and_a_moment() -> void:
	for body in _bodies():
		var model := (load(body.model_path()) as PackedScene).instantiate() as Node3D
		var player := model.find_child("AnimationPlayer") as AnimationPlayer
		for clip in PlayerAnimator.HIT_MOMENTS:
			check(player.has_animation(clip), "%s, %s is there" % [body.id, clip])
			check(player.get_animation(clip).length < (3.0 if clip == &"eat_soup" else 2.2), "%s, %s does not take long" % [body.id, clip])
		model.free()
	for file in DirAccess.get_files_at("res://data/resources"):
		var kind := load("res://data/resources/" + file.trim_suffix(".remap")) as ResourceDefinition
		check(PlayerAnimator.HIT_MOMENTS.has(kind.animation), "%s: %s has an effect" % [kind.id, kind.animation])


func _bodies() -> Array[BodyDefinition]:
	var bodies: Array[BodyDefinition] = []
	for id in Looks.BODIES:
		bodies.append(load("res://data/looks/%s.tres" % id) as BodyDefinition)
	return bodies
