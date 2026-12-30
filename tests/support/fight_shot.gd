extends "res://tests/support/play_shot.gd"
## Development aid: photographs blocking, dodging, charging boars and circling wolves.
## SHOT=fight_shot tools/photos.sh SCENE


## On open land by day, seen from the side, with things worn and in the hand.
func _ready_to_fight(held: StringName, worn: Array[StringName] = [], clock: String = "11:00") -> void:
	await _on_the_heath(clock)
	_game.wildlife.presence.is_spared = false
	_player.reads_devices = false
	for place in Equipment.SLOTS:
		_player.equipment.take_off(place, _player.inventory)
	for id in worn:
		_wear(id)
	if held != &"":
		await _take_only(held)
	else:
		_player.select_slot(7)


func _wear(id: StringName) -> void:
	var pack := Inventory.new(1)
	pack.add(Session.catalogue.find(id), 1)
	_player.equipment.put_on(pack, 0)


## Looks at the player from a side, in degrees round from behind.
func _from(degrees: float, away: float = 2.6, up: float = 1.35, aim: float = 1.05) -> void:
	var camera := _beside_camera()
	var way := Basis(Vector3.UP, _player.facing() + deg_to_rad(degrees)) * Vector3.BACK
	camera.global_position = _player.global_position + way * away + Vector3.UP * up
	camera.look_at(_player.global_position + Vector3.UP * aim)


var _camera: Camera3D


func _beside_camera() -> Camera3D:
	if _camera == null:
		_camera = Camera3D.new()
		_camera.fov = 45.0
		add_child(_camera)
	_camera.make_current()
	return _camera


func _hold_guard(seconds: float = 0.7) -> void:
	_player.input.guard_held = true
	await _frames(int(seconds * 12.0))


func _guard_pictures(name_: String, held: StringName, worn: Array[StringName] = []) -> void:
	await _ready_to_fight(held, worn)
	_ui._hud.visible = false
	_from(150.0)
	await _frames(3)
	await _snap(name_ + "_rest")
	await _hold_guard()
	for view: Array in [["front", 150.0], ["side", 80.0], ["back", -25.0]]:
		_from(view[1])
		await _frames(2)
		await _snap("%s_%s" % [name_, view[0]])


func _scene_shield() -> void:
	await _guard_pictures("shield", &"spear", [&"hide_shield", &"bone_vest", &"tusk_helmet"])


func _scene_shieldaxe() -> void:
	await _guard_pictures("shieldaxe", &"stone_axe", [&"hide_shield", &"leather_jacket", &"pack_basket"])


func _scene_spearguard() -> void:
	await _guard_pictures("spearguard", &"copper_spear", [&"leather_jacket"])


func _scene_axeguard() -> void:
	await _guard_pictures("axeguard", &"stone_axe")


func _scene_armguard() -> void:
	await _guard_pictures("armguard", &"")


func _scene_ownguard() -> void:
	var hut := await _live_in_hut()
	for held: Array in [["spear", &"spear", true], ["axe", &"stone_axe", false], ["bare", &"spear", false], ["arms", &"", false]]:
		_player.equipment.take_off(ItemDefinition.WearSlot.ARM, _player.inventory)
		if held[2]:
			_wear(&"hide_shield")
		if held[1] != &"":
			await _take_only(held[1])
		else:
			_player.select_slot(7)
		_player.input.guard_held = false
		await _frames(8)
		_look_along(hut, 1.0, 0.4, -0.05)
		_player.input.guard_held = true
		await _frames(12)
		await _snap("ownguard_" + str(held[0]))
		print("NOTE own view ", _player.camera_rig.is_own_view(), " guard ", _player.guard.is_up)


## Three quick steps, each in five pictures, from the front.
func _scene_dodge() -> void:
	await _ready_to_fight(&"spear", [&"hide_shield"])
	_ui._hud.visible = false
	for way: Array in [["left", Vector2(-1, 0)], ["right", Vector2(1, 0)], ["back", Vector2.ZERO]]:
		_player.input.guard_held = true
		await _frames(14)
		_from(160.0, 4.2, 1.4, 0.9)
		_player.input.move = way[1]
		_player.input.jump = true
		for i in 4:
			await _frames(1)
			await _snap("dodge_%s_%d" % [way[0], i])
			_player.input.jump = false
		_player.input.move = Vector2.ZERO


## A boar comes from ahead: warning, charge, and what becomes of it.
func _boar_comes(gap: float) -> Animal:
	var boar := _bring(&"boar", gap, 0.0, 1, PI)[0]
	boar._yaw = _player.camera_rig.yaw + PI
	boar.facts.alarm = 1.0
	boar.hunts_person = true
	boar._enter(AnimalMind.State.ATTACK)
	return boar


func _scene_charge() -> void:
	await _ready_to_fight(&"spear")
	_ui._hud.visible = false
	var boar := _boar_comes(6.2)
	var middle := _player.global_position + (boar.global_position - _player.global_position) * 0.5
	var camera := _beside_camera()
	camera.global_position = middle + Basis(Vector3.UP, _player.facing()) * Vector3(5.6, 1.7, 0.6)
	camera.look_at(middle + Vector3.UP * 0.6)
	_player.input.guard_held = true
	for i in 10:
		await _frames(2)
		if boar.assault.step == Assault.Step.RUSH and boar._sight.gap < 3.6 and i > 3:
			_player.input.move = Vector2(-1, 0)
			_player.input.jump = true
		await _snap("charge_%d" % i)
		print("NOTE %d %s gap %.1f speed %.1f clip %s health %.0f" % [i, Assault.Step.keys()[boar.assault.step], boar._sight.gap, boar.speed(), boar.view_clip(), _player.survival.health])


## A pack around somebody who holds a shield.
func _scene_pack() -> void:
	await _ready_to_fight(&"spear", [&"hide_shield", &"bone_vest", &"tusk_helmet"], "15:30")
	_ui._hud.visible = false
	var wolves := _bring(&"wolf", 7.0, 0.0, 4, PI)
	for wolf in wolves:
		wolf.facts.hunger = 1.0
		wolf.facts.alarm = 1.0
		wolf.hunts_person = true
		wolf._enter(AnimalMind.State.ATTACK)
	_player.input.guard_held = true
	var camera := _beside_camera()
	camera.global_position = _player.global_position + Basis(Vector3.UP, _player.facing()) * Vector3(2.6, 3.4, 7.4)
	camera.look_at(_player.global_position + Vector3.UP * 0.4)
	for i in 8:
		await _frames(8)
		await _snap("pack_%d" % i)
		print("NOTE %d %s health %.0f breath %.0f" % [i, wolves.map(func(wolf: Animal) -> String: return "%s %.1f" % [Assault.Step.keys()[wolf.assault.step], wolf._sight.gap]), _player.survival.health, _player.survival.stamina])


const ARMED: Array[StringName] = [&"hide_shield", &"bone_vest", &"tusk_helmet", &"leather_boots", &"leather_gloves", &"pack_basket"]


## Everything a player reads about fighting: backpack, crafting, guide, controls.
func _scene_screens() -> void:
	await _ready_to_fight(&"copper_spear", ARMED)
	_have({&"copper_spear": 1, &"hide_shield": 1, &"tusk": 6, &"leather": 3, &"cord": 9, &"hide": 1, &"stick": 9, &"stone_knife": 1, &"stone_axe": 1})
	await _read_all("screens")
	_ui.open(GameUI.Screen.INVENTORY)
	for i in 3:
		(_ui.get(&"_inventory") as InventoryPanel)._on_chosen(i)
		await _frames(3)
		await _snap_flat("screens_item_%d" % i)


func _read_all(name_: String) -> void:
	_game.guide.follow(GuideBook.CHAPTERS.size() - 1)
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(4)
	await _snap_flat(name_ + "_pack")
	_ui.open(GameUI.Screen.GUIDE)
	await _frames(4)
	await _snap_flat(name_ + "_guide")
	_ui.open(GameUI.Screen.CONTROLS)
	await _frames(4)
	await _snap_flat(name_ + "_controls")
	_ui.open(GameUI.Screen.NONE)
	await _frames(3)


## A finger's buttons with an animal near, and the screens at the size of a phone.
func _scene_touchfight() -> void:
	await _start_touch(1.45 if get_window().size.x < 1000 else 1.3)
	await _ready_to_fight(&"spear", ARMED)
	_player.reads_devices = true
	_boar_comes(5.5)
	await _frames(5)
	await _snap("touchfight_boar")
	await _read_all("touchfight")
	Settings.write(&"hud_scale", 1.0)
	Settings.write(&"touch", 0)


## The bows that say where an attack comes from: unseen, bitten, stopped.
func _scene_marks() -> void:
	await _ready_to_fight(&"spear", [&"hide_shield"])
	_boar_comes(5.0)
	_player.camera_rig.yaw += PI * 0.7
	await _frames(4)
	await _snap("marks_unseen")
	var marks: DangerMarks = _ui._hud.find_children("*", "DangerMarks", true, false)[0]
	print("NOTE marks shown ", marks.visible)
	for kind: Array in [["bitten", false], ["stopped", true]]:
		_player.input.guard_held = kind[1]
		await _frames(8)
		var boar: Animal = _game.wildlife.attackers()[0]
		boar.global_position = _player.global_position + Basis(Vector3.UP, _player.guard.yaw) * Vector3.FORWARD * 1.4
		var bite := _game.wildlife.bite_person(boar)
		await _frames(1)
		await _snap("marks_" + str(kind[0]))
		print("NOTE ", kind[0], " ", Bite.Answer.keys()[bite.answer])


## The picture for the front page: a pack in the evening.
func _scene_promo() -> void:
	await _ready_to_fight(&"copper_spear", [&"hide_shield", &"bone_vest", &"tusk_helmet", &"leather_boots"], "16:30")
	_ui.visible = false
	var wolves := _bring(&"wolf", 6.0, 0.0, 3, PI)
	for wolf in wolves:
		wolf.facts.hunger = 1.0
		wolf.facts.alarm = 1.0
		wolf.hunts_person = true
		wolf._enter(AnimalMind.State.ATTACK)
	_player.input.guard_held = true
	var camera := _beside_camera()
	camera.fov = 38.0
	for i in 9:
		await _frames(5)
		_player.survival.health = 100.0
		var side := Basis(Vector3.UP, _player.facing() + deg_to_rad(-46.0 - 6.0 * (i % 3)))
		var middle := _player.global_position
		for wolf in wolves:
			middle += (wolf.global_position - _player.global_position) / 7.0
		camera.global_position = middle + side * Vector3(0.0, 0.95, 4.9)
		camera.look_at(middle + Vector3.UP * 0.75)
		await _frames(1)
		await _snap("promo_%d" % i)
