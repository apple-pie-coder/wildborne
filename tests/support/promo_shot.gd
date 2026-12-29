extends "res://tests/support/place_shot.gd"
## The pictures of the front page: the game without its interface.
## RES=1600x900 SHOT=promo_shot tools/photos.sh SCENE, then tools/assets/build_banner.py for the title


func _clean() -> void:
	await _start()
	_ui.visible = false


func _scene_banner() -> void:
	await _clean()
	_game.world.clock.total_minutes = 8.6 * 60.0
	await _renew_sky()
	_player.camera_rig.pitch = -0.06
	_player.input.move = Vector2(0, -1)
	_player.input.walk = true
	await _frames(20)
	await _snap("promo_banner")
	_player.input.clear()


func _scene_night() -> void:
	await _clean()
	var fire := await _light_fire(20.6)
	await _renew_sky()
	_player.select_slot(5)
	_player.camera_rig.yaw += 0.75
	_player.camera_rig.pitch = -0.1
	fire.settle()
	await _frames(12)
	await _snap("promo_night")


func _scene_deer_herd() -> void:
	await _on_the_heath("8:00")
	_ui.visible = false
	_game.wildlife.presence.is_dead = true
	var deer := _bring(&"deer", 9.0, 0.0, 5, 1.7)
	await _frames(16)
	var middle := Vector3.ZERO
	for one in deer:
		middle += one.global_position / deer.size()
	_player.visible = false
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 46.0
	# From the side, a little ahead of them, with the sun behind the camera.
	eye.global_position = middle + Basis(Vector3.UP, _player.camera_rig.yaw) * Vector3(8.0, 1.5, -3.5)
	eye.global_position.y = _game.world.height_at(eye.global_position.x, eye.global_position.z) + 1.5
	eye.look_at(middle + Vector3.UP * 0.9)
	eye.make_current()
	await _frames(3)
	await _snap("promo_deer")
	eye.queue_free()
	_player.visible = true
	_player.camera_rig.camera.make_current()


## A house of stone and timber under a roof that slopes to all sides, late in the day.
func _scene_house() -> void:
	await _clean()
	_game.grass.visible = true
	var base := _player.global_position
	var ahead := Basis(Vector3.UP, _player.facing())
	_game.world.clock.total_minutes = 17.2 * 60.0
	await _hut_views("hut")
	_ui.visible = false
	var eye := Camera3D.new()
	add_child(eye)
	_player.visible = false
	for view: Array in [["a", Vector3(-4.2, 1.7, 9.8), Vector3(2.6, 1.5, 2.2)], ["b", Vector3(9.4, 1.8, 8.4), Vector3(2.2, 1.5, 2.0)]]:
		_film(eye, view[1], view[2])
		await _frames(3)
		await _snap("promo_house_" + str(view[0]))
	eye.queue_free()
	_player.visible = true


func _scene_inside() -> void:
	await _scene_home()


func _scene_places() -> void:
	await _clean()
	DebugCommands.new(_game).run("time 16:10")
	await _face(_first(&"camp"), Vector3(3.6, 0, 1.6), Vector3(-0.2, 0, -0.8), -0.12)
	await _snap("promo_camp")
	DebugCommands.new(_game).run("give lantern 1")
	_hold(&"lantern")
	await _stand_in(_first(&"cave_painted"), Vector3(1.6, 0, -20.0), -0.15, 0.03)
	await _frames(6)
	await _snap("promo_cave")


func _scene_sky_winter() -> void:
	await _clean()
	await _under_the_sky("promo_winter", "winter", "drizzle", 14)


func _scene_sky_storm() -> void:
	await _clean()
	await _under_the_sky("promo_storm", "summer", "storm", 5)
