extends Node
## Development aid: how long building work holds up a frame in a house of 300 parts.
## tools/wb shot res://tests/support/building_profile.tscn

var _worst: Dictionary[String, float] = {}
var _sums: Dictionary[String, float] = {}
var _counts: Dictionary[String, int] = {}


func _ready() -> void:
	get_viewport().disable_3d = true
	await get_tree().process_frame
	Session.store = SaveStore.new("user://building_profile")
	Session.world_seed = 1234
	var game := (load(Session.GAME_SCENE) as PackedScene).instantiate() as Game
	get_tree().root.add_child(game)
	while not game.is_running:
		await get_tree().process_frame
	var player := game.player
	player.reads_devices = false
	await get_tree().create_timer(0.5).timeout
	while not game.world.is_settled():
		await get_tree().process_frame
	await _stand_by("no house")
	print(CheatCommands.new(game).run("build hall"))
	var hall := game.buildings.buildings[0]
	var view := game.buildings.view_of(hall)
	for i in 20:
		await get_tree().physics_frame
	for round_ in 5:
		for id: StringName in [&"wall", &"half_wall", &"floor", &"window_wall"]:
			var part := game.buildings.find_part(id)
			var at := {&"wall": Vector4i(1, 0, round_ + 1, 1), &"half_wall": Vector4i(0, 4, round_, 1), &"floor": Vector4i(-1, 4, round_, 0), &"window_wall": Vector4i(3, 0, round_, 1)}[id] as Vector4i
			var plan := BuildPlan.new()
			plan.building = hall
			plan.placed = PlacedPart.new(part, at)
			plan.problem = hall.problem_with(plan.placed)
			if not plan.problem.is_empty():
				print("%s does not fit at %s: %s" % [id, at, plan.problem])
				continue
			_time("put one in", game.buildings.place.bind(plan))
			await get_tree().physics_frame
			await get_tree().physics_frame
			_time("ask what falls", hall.falls_with.bind(plan.placed))
			_time("take one down", game.buildings.take_down.bind(hall, plan.placed))
			await get_tree().physics_frame
			await get_tree().physics_frame
		var middle := hall.frame * Vector3(3.0, 0.1, 3.0 + round_)
		game.buildings._room = null
		_time("measure the room", game.buildings.room_at.bind(middle))
		_time("wall: plan and preview", _plan.bind(player, &"wall", middle, round_))
		_time("roof: plan and preview", _plan.bind(player, &"roof", middle, round_))
		_time("roof: the next look", _plan.bind(player, &"roof", middle, round_))
		_time("foundation: plan and preview", _plan.bind(player, &"foundation", middle, round_))
	_time("take all colliders away", view.set_solid.bind(false))
	await get_tree().physics_frame
	_time("make all solid", view.set_solid.bind(true))
	await get_tree().physics_frame
	game.buildings.focus_on(player.global_position + Vector3(2000, 0, 0))
	await get_tree().physics_frame
	_time("show the whole house", game.buildings.focus_on.bind(player.global_position))
	await _stand_by("house of %d parts" % hall.size())
	for what in _worst:
		print("%-28s  worst %6.2f ms   mean %6.2f ms" % [what, _worst[what], _sums[what] / _counts[what]])
	get_tree().quit()


## Physics steps without anything being built.
func _stand_by(what: String) -> void:
	var steps: Array[float] = []
	# The engine reports the longest step of the last second: let earlier work pass by.
	for i in 150:
		await get_tree().physics_frame
	for i in 300:
		await get_tree().physics_frame
		steps.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	steps.sort()
	print("physics step, %s: half below %.2f ms, 99%% below %.2f ms, longest %.2f ms" % [what, steps[150], steps[296], steps[-1]])


func _plan(player: Player, id: StringName, at: Vector3, step: int) -> void:
	player.builder.chosen = player.builder.buildings.find_part(id)
	var view := Vector3(sin(step * 1.3), -0.2 + step * 0.1, cos(step * 1.3)).normalized()
	player.builder._planner.plan(player.builder.chosen, at + Vector3.UP * 1.5, view, at, 0)


func _time(what: String, work: Callable) -> void:
	var began := Time.get_ticks_usec()
	work.call()
	var took := (Time.get_ticks_usec() - began) / 1000.0
	_worst[what] = maxf(_worst.get(what, 0.0), took)
	_sums[what] = _sums.get(what, 0.0) + took
	_counts[what] = _counts.get(what, 0) + 1
