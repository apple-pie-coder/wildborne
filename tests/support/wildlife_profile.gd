extends Node
## What 30 animals near the player cost per frame, without a screen:
##   tools/wb godot --headless --fixed-fps 60 res://tests/support/wildlife_profile.tscn

const FRAMES := 500


func _ready() -> void:
	Session.store = SaveStore.new("user://profile")
	Session.world_seed = 1234
	Session.pending = {}
	var game := (load(Session.GAME_SCENE) as PackedScene).instantiate() as Game
	get_tree().root.add_child.call_deferred(game)
	while not game.is_running:
		await get_tree().process_frame
	var life := game.wildlife
	game.player.reads_devices = false
	game.player.place_at(Vector3(194.09, game.world.height_at(194.09, 34.25) + 0.1, 34.25), 0.0)
	game.world.focus_on(game.player.global_position)
	for i in 120:
		await get_tree().process_frame
	for herd in life.herds.duplicate():
		life._hide(herd)
	life._look_wait = INF
	life.presence.is_dead = true
	await _measure(game, "no animals")
	var at := game.player.global_position
	for group: Array in [[&"deer", 6, 14.0, 0.0], [&"deer", 5, 20.0, 2.0], [&"boar", 5, 16.0, 4.0], [&"hare", 5, 10.0, 1.0], [&"fox", 3, 18.0, 5.0], [&"wolf", 6, 22.0, 3.0]]:
		life.summon(group[0], at + Vector3(group[2], 0, 0).rotated(Vector3.UP, group[3]), group[1])
	await _measure(game, "%d animals, calm" % life.animals.size())
	for herd in life.herds:
		herd.danger_at = at
		for animal in herd.members:
			animal._enter(AnimalMind.State.FLEE)
			animal.facts.planned = 60.0
	await _measure(game, "%d animals, all running" % life.animals.size(), 200)
	get_tree().quit()


func _measure(game: Game, what: String, frames: int = FRAMES) -> void:
	for i in 30:
		await get_tree().process_frame
	var own := PackedFloat32Array()
	var whole := PackedFloat32Array()
	for i in frames:
		var start := Time.get_ticks_usec()
		game.wildlife.advance(1.0 / 60.0)
		own.append((Time.get_ticks_usec() - start) / 1000.0)
		# Bones are worked out at the end of the frame, so the whole frame counts too.
		start = Time.get_ticks_usec()
		await get_tree().process_frame
		whole.append((Time.get_ticks_usec() - start) / 1000.0)
	own.sort()
	whole.sort()
	print("PROFILE %-26s own %.2f ms (middle) %.2f ms (99 of 100) | whole frame %.2f ms (middle)" % [what, own[frames / 2], own[int(frames * 0.99)], whole[frames / 2]])
