extends Node
## Development aid: times the steps of building the world, without drawing.
## tools/wb godot --headless res://tests/support/build_profile.tscn


func _ready() -> void:
	var sampler := LandGenerators.create(LandGenerators.CURRENT, 1234)
	var definitions := GameWorld.load_definitions()
	var started := Time.get_ticks_usec()
	for i in 20000:
		sampler.height(i * 0.01, i * 0.013)
	print("height: %.2f us" % ((Time.get_ticks_usec() - started) / 20000.0))
	started = Time.get_ticks_usec()
	for i in 4:
		TerrainChunk.compute(sampler, Vector2i(i - 2, 0))
	print("terrain chunk: %.1f ms" % ((Time.get_ticks_usec() - started) / 4000.0))
	started = Time.get_ticks_usec()
	for i in 4:
		ResourcePlacer.new(sampler, definitions).place(Rect2((i - 2) * 64.0, 0, 64, 64))
	print("placing chunk: %.1f ms" % ((Time.get_ticks_usec() - started) / 4000.0))
	var world := (load("res://scenes/world/wilderness.tscn") as PackedScene).instantiate() as GameWorld
	add_child(world)
	started = Time.get_ticks_usec()
	await world.build(1234)
	print("whole build: %.0f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	get_tree().quit()
