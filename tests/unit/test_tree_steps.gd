extends TestCase
## Close, near and far models of trees take turns without a gap.

const REACH := 88.0
const LEVELS: Array[TreeSteps.Level] = [TreeSteps.Level.CLOSE, TreeSteps.Level.NEAR, TreeSteps.Level.FAR]


func after_each() -> void:
	TreeSteps.close_reach = 0.0


## The same sums as step_share() in shaders/step.gdshaderinc.
static func _share(level: TreeSteps.Level, away: float) -> Vector2:
	var close := TreeSteps.close_reach
	var nearer := 1.0 - smoothstep(close * (1.0 - TreeSteps.BLEND * 2.0), close, away) if close > 0.0 and level != TreeSteps.Level.NEAREST else 0.0
	var farther := smoothstep(REACH * (1.0 - TreeSteps.BLEND), REACH * (1.0 + TreeSteps.BLEND), away)
	match level:
		TreeSteps.Level.CLOSE:
			return Vector2(0.0, nearer)
		TreeSteps.Level.NEAR, TreeSteps.Level.NEAREST:
			return Vector2(nearer, 1.0 - farther)
	return Vector2(1.0 - farther, 1.0)


func test_the_shader_uses_the_same_numbers() -> void:
	var text := FileAccess.get_file_as_string("res://shaders/step.gdshaderinc")
	check(text.contains("STEP_BLEND = %s;" % TreeSteps.BLEND), "the shader blends over the same share")


func test_every_grain_belongs_to_one_model() -> void:
	for reach: float in [0.0, 7.0, 24.0]:
		TreeSteps.close_reach = reach
		for step in 300:
			var away := step * 0.4
			for grain: float in [0.0, 0.2, 0.5, 0.8, 0.99]:
				var owners := 0
				for level in LEVELS:
					var share := _share(level, away)
					owners += int(grain >= share.x and grain < share.y)
				equal(owners, 1, "models at %.1f m, grain %.2f, close ones up to %d m" % [away, grain, reach])


func test_what_shows_is_never_left_out() -> void:
	TreeSteps.close_reach = 16.0
	for step in 300:
		var away := step * 0.4
		for level: TreeSteps.Level in [TreeSteps.Level.CLOSE, TreeSteps.Level.NEAR, TreeSteps.Level.FAR, TreeSteps.Level.NEAREST]:
			var share := _share(level, away)
			if share.y > share.x:
				# The eyes may have moved a little since the models were chosen.
				for off: float in [-1.5, 0.0, 1.5]:
					check(TreeSteps.needs(level, away + off, REACH), "level %d is there at %.1f m" % [level, away])


func test_far_away_most_is_left_out() -> void:
	TreeSteps.close_reach = 16.0
	check(not TreeSteps.needs(TreeSteps.Level.CLOSE, 30.0, REACH), "no close models at 30 m")
	check(not TreeSteps.needs(TreeSteps.Level.NEAR, 120.0, REACH), "no near models at 120 m")
	check(not TreeSteps.needs(TreeSteps.Level.FAR, 40.0, REACH), "no far models at 40 m")
	check(TreeSteps.needs(TreeSteps.Level.SINGLE, 500.0, REACH), "a single model always")


func test_the_span_to_a_square() -> void:
	var square := Rect2(0.0, 0.0, 10.0, 10.0)
	near(TreeSteps.span(Vector2(5.0, 5.0), square).x, 0.0, "inside there is no way to it")
	near(TreeSteps.span(Vector2(-3.0, 5.0), square).x, 3.0, "beside it")
	near(TreeSteps.span(Vector2(-3.0, -4.0), square).x, 5.0, "off its corner")
	near(TreeSteps.span(Vector2(-3.0, 0.0), square).y, Vector2(13.0, 10.0).length(), "to its farthest corner")


func test_picking_rows() -> void:
	TreeSteps.close_reach = 16.0
	var rows: PackedFloat32Array = []
	for x: float in [2.0, 14.0, 17.0, 30.0, 150.0]:
		var row: PackedFloat32Array = []
		row.resize(ResourceBatch.STRIDE)
		row[3] = x
		row[12] = x
		rows.append_array(row)
	for wanted: Array in [[TreeSteps.Level.CLOSE, [2.0, 14.0, 17.0]], [TreeSteps.Level.NEAR, [2.0, 14.0, 17.0, 30.0]], [TreeSteps.Level.FAR, [150.0]]]:
		var chosen := TreeSteps.pick(rows, ResourceBatch.STRIDE, Vector2.ZERO, wanted[0], REACH)
		var found: Array[float] = []
		for at in range(12, chosen.size(), ResourceBatch.STRIDE):
			found.append(chosen[at])
		equal(str(found), str(wanted[1]), "trees for level %d" % wanted[0])
