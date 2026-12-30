extends "res://tests/support/play_shot.gd"
## Development aid: photographs big things while they are being built on the spot.
## SHOT=site_shot tools/photos.sh SCENE

const BIG: Array[StringName] = [&"campfire_kit", &"workbench", &"chest", &"bed", &"drying_rack", &"rain_barrel", &"sand_filter", &"smoke_rack", &"compost_heap", &"hearth", &"kiln", &"well"]


## On level ground with nothing around, looking north.
func _on_open_ground() -> Vector3:
	await _start()
	var start := _game.world.sampler.spawn_point
	for i in 400:
		var at := Vector2(start.x, start.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0
		var level := _game.world.height_at(at.x, at.y)
		var fits := _game.world.solid_resources_near(Vector3(at.x, level, at.y), 9.0).is_empty()
		for k in 8:
			var side := at + Vector2.from_angle(k * TAU / 8.0) * 5.0
			fits = fits and absf(_game.world.height_at(side.x, side.y) - level) < 0.5 and _game.world.water_depth(side.x, side.y) < 0.01
		if fits:
			_player.place_at(Vector3(at.x, level + 0.05, at.y), 0.0)
			break
	_player.camera_rig.yaw = 0.0
	_player.camera_rig.pitch = -0.3
	_game.world.focus_on(_player.global_position)
	await _frames(12)
	return _player.global_position


func _supply(id: StringName) -> RecipeDefinition:
	var recipe := Session.recipes.find(id)
	_player.knowledge.learn([id] as Array[StringName])
	var things := recipe.ingredients.duplicate()
	if recipe.tool != &"":
		things[{&"mallet": &"mallet", &"axe": &"stone_axe", &"knife": &"stone_knife"}[recipe.tool]] = 1
	_have(things)
	return recipe


func _view(eye: Camera3D, from: Vector3, to: Vector3) -> void:
	eye.global_position = from
	eye.look_at(to)
	eye.make_current()


## Looks for a place and begins there, as far as `share` of the work.
func _begin(id: StringName, share: float) -> BuildSite:
	_supply(id)
	print("NOTE choose ", id, " ", _player.sites.choose(Session.recipes.find(id)))
	await _frames(4)
	print("NOTE spot ", _player.sites.spot.problem)
	_player.sites.begin()
	var site := _player.sites.site
	if site != null:
		site.progress = share * site.recipe.minutes
		site.show_progress()
	return site


func _scene_choose() -> void:
	var at := await _on_open_ground()
	_game.stations.place(load("res://data/stations/workbench.tres"), at + Vector3(3.4, 0, -2.0), 0.6)
	_supply(&"well")
	_player.sites.choose(_supply(&"bed"))
	await _frames(8)
	await _snap("choose_bed")
	_player.input.turn_pressed = true
	_player.camera_rig.yaw = -0.95
	await _frames(12)
	await _snap("choose_blocked")
	_player.camera_rig.yaw = 0.5
	_player.sites.choose(_supply(&"kiln"))
	await _frames(12)
	await _snap("choose_kiln")


## One picture at each stage of a kiln, seen from the side.
func _scene_grow() -> void:
	var at := await _on_open_ground()
	var site := await _begin(&"kiln", 0.05)
	var eye := Camera3D.new()
	_game.add_child(eye)
	eye.fov = 50.0
	_ui.visible = false
	for share: float in [0.1, 0.35, 0.65, 0.9]:
		site.progress = share * site.recipe.minutes
		site.show_progress()
		await _frames(14)
		_view(eye, at + Vector3(-3.4, 1.9, 0.6), site.global_position + Vector3(0.0, 0.7, 0.3))
		await _frames(2)
		await _snap("grow_%d" % roundi(share * 100))


## All of them at once, half done.
func _scene_half() -> void:
	var at := await _on_open_ground()
	_ui.visible = false
	for i in BIG.size():
		var recipe := Session.recipes.find(BIG[i])
		var spot := at + Vector3((i % 6 - 2.5) * 2.9, 0.0, -4.0 - (i / 6) * 3.6)
		spot.y = _game.world.height_at(spot.x, spot.z)
		var site := _game.stations.begin(recipe, Session.recipes.raised_by(recipe), StationSpot.new(spot, 0.35), recipe.ingredients.duplicate(), spot + Vector3(1.25, 0, 0.5))
		site.progress = 0.5 * recipe.minutes
		site.show_progress()
	var eye := Camera3D.new()
	_game.add_child(eye)
	eye.fov = 62.0
	_view(eye, at + Vector3(0, 5.2, 3.6), at + Vector3(0.0, 0.0, -5.4))
	_player.place_at(at + Vector3(0, 0, 9), 0.0)
	await _frames(20)
	await _snap("half_all")


## What the player sees while the hands are at it, and after leaving it.
func _scene_work() -> void:
	await _on_open_ground()
	var site := await _begin(&"workbench", 0.45)
	await _frames(16)
	await _snap("work_behind")
	_player.sites.stop()
	await _frames(14)
	_player.camera_rig.yaw = 0.35
	await _frames(8)
	await _snap("work_left")
	print("NOTE target ", _player.actions.target.title if _player.actions.target != null else "none", " removal ", _player.builder.removal)
	site.progress = 0.99 * site.recipe.minutes
	_player.sites.work_on(site)
	for i in 40:
		await _frames(1)
		if site == null or not is_instance_valid(site):
			break
	await _frames(3)
	await _snap("work_done")


## A raft in the shallows.
func _scene_raft() -> void:
	await _start()
	CheatCommands.new(_game).run("go start")
	var lake := _game.world.sampler.lake_centre
	var spot := Vector2(_player.global_position.x, _player.global_position.z)
	var way := (lake - spot).normalized()
	while _game.world.water_depth(spot.x + way.x, spot.y + way.y) < 0.25:
		spot += way * 0.5
	_player.place_at(Vector3(spot.x, _game.world.height_at(spot.x, spot.y) + 0.05, spot.y), 0.0)
	_player.camera_rig.yaw = atan2(-way.x, -way.y)
	_player.camera_rig.pitch = -0.3
	_game.world.focus_on(_player.global_position)
	await _frames(20)
	_player.sites.choose(_supply(&"raft"))
	await _frames(8)
	await _snap("raft_choose")
	_player.sites.cancel()
	var site := await _begin(&"raft", 0.5)
	await _frames(20)
	await _snap("raft_work")
	print("NOTE raft ", site)


## A hearth in a house, through the own eyes.
func _scene_indoors() -> void:
	var at := await _on_open_ground()
	CheatCommands.new(_game).run("build hut")
	var hut := _game.buildings.buildings[0]
	await _frames(10)
	_player.place_at(hut.frame * Vector3(1.6, 0.05, 2.2), 0.0)
	_player.camera_rig.yaw = hut.frame.basis.get_euler().y + PI * 0.5
	_player.camera_rig.pitch = -0.25
	await _frames(20)
	_player.sites.choose(_supply(&"hearth"))
	await _frames(10)
	print("NOTE hearth ", _player.sites.spot.problem)
	await _snap("indoors_choose")
	_player.sites.cancel()
	var site := await _begin(&"hearth", 0.5)
	await _frames(20)
	await _snap("indoors_work")
	print("NOTE site ", site, " ", at)


## The crafting list for something big, in its different states.
func _scene_list() -> void:
	await _on_open_ground()
	_have({&"boards": 6, &"stick": 14, &"plant_fibre": 16, &"stone": 8, &"mallet": 1})
	_ui.open_crafting(null)
	var panel := _ui._crafting
	for id: StringName in [&"campfire_kit", &"workbench", &"chest"]:
		panel._go_to(Session.recipes.find(id))
		await _frames(4)
		await _snap("list_%s" % id)


## In the dark, and with the prompts of a controller.
func _scene_dark() -> void:
	await _on_open_ground()
	_game.world.clock.total_minutes = 22.5 * 60.0
	_ui._hud.follow_device(true)
	_player.sites.choose(_supply(&"drying_rack"))
	await _frames(16)
	await _snap("dark_choose")
	_player.sites.cancel()
	await _begin(&"drying_rack", 0.5)
	await _frames(20)
	await _snap("dark_work")
	_ui._hud.follow_device(false)


## With fingers: RES=1200x540
func _scene_fingers() -> void:
	await _start_touch()
	await _on_open_ground()
	_player.sites.choose(_supply(&"smoke_rack"))
	await _frames(16)
	await _snap("fingers_choose")
	_player.sites.cancel()
	await _begin(&"smoke_rack", 0.5)
	await _frames(20)
	await _snap("fingers_work")
	_player.sites.stop()
	await _frames(16)
	await _snap("fingers_left")
	Settings.write(&"hud_scale", 1.0)


## For the front page: a well that is half laid up, late in the day. RES=1600x900
func _scene_promo() -> void:
	await _on_open_ground()
	_game.world.clock.total_minutes = 17.2 * 60.0
	await _renew_sky()
	_ui.visible = false
	var site := await _begin(&"well", 0.62)
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 42.0
	var number := 0
	for view: Array in [[Vector3(3.6, 1.35, 3.4), 14], [Vector3(-3.8, 1.3, 3.0), 5], [Vector3(4.6, 1.2, -1.2), 5], [Vector3(-3.4, 1.2, -3.0), 5]]:
		await _frames(view[1])
		var middle := (site.global_position + _player.global_position) * 0.5
		var from: Vector3 = middle + view[0]
		from.y = _game.world.height_at(from.x, from.z) + (view[0] as Vector3).y
		_view(eye, from, middle + Vector3.UP * 0.85)
		await _snap("promo_build_%d" % number)
		number += 1
	eye.queue_free()
