extends Node
## Development aid: draws the whole island as a map and times the generator.
## tools/wb godot --headless res://tests/support/island_map.tscn -- FOLDER SEED ...

const PIXELS := 512


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	for text in arguments.slice(1):
		var started := Time.get_ticks_msec()
		var land := IslandSampler.new(text.to_int())
		var planned := Time.get_ticks_msec() - started
		var picture := Image.create(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
		var share := PackedInt32Array()
		share.resize(land.biomes.size())
		var highest := 0.0
		started = Time.get_ticks_usec()
		var step := land.half_size * 2.0 / PIXELS
		for row in PIXELS:
			for column in PIXELS:
				var x := (column + 0.5) * step - land.half_size
				var z := (row + 0.5) * step - land.half_size
				var here := land.sample(x, z)
				highest = maxf(highest, here.x)
				var colour: Color
				if here.x < here.y:
					colour = Color(0.16, 0.34, 0.50).lerp(Color(0.05, 0.12, 0.24), clampf((here.y - here.x) / 14.0, 0.0, 1.0))
					if here.y > 0.01:
						colour = Color(0.25, 0.55, 0.85)
				else:
					var weights := land.biome_weights(x, z, here.x)
					var best := 0
					for i in weights.size():
						if weights[i] > weights[best]:
							best = i
					share[best] += 1
					var slope := land.sample(x + step, z + step).x - here.x
					colour = land.biomes[best].map_colour * clampf(1.0 + slope * 0.035, 0.45, 1.6)
				picture.set_pixel(column, row, colour)
		var each := (Time.get_ticks_usec() - started) / float(PIXELS * PIXELS)
		var spot := Vector2i(((Vector2(land.spawn_point.x, land.spawn_point.z) + Vector2.ONE * land.half_size) / step))
		picture.fill_rect(Rect2i(spot - Vector2i(3, 3), Vector2i(7, 7)), Color.RED)
		picture.save_png(arguments[0].path_join("island_%s.png" % text))
		var names := PackedStringArray()
		for i in share.size():
			names.append("%s %.1f km²" % [land.biomes[i].id, share[i] * step * step / 1e6])
		print("seed %s: plan %d ms, %.1f us per point, highest %d m, %d lakes, %d river pieces, start %s (lake radius %d m), %s" % [
			text, planned, each, roundi(highest), land.plan.lake_levels.size(), land.plan.segments.size() / IslandPlan.SEGMENT_SIZE, land.spawn_point, roundi(land.lake_radius), ", ".join(names)])
	get_tree().quit()
