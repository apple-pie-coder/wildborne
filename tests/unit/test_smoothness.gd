extends TestCase
## Drawing fewer pixels when a device is too slow, and the separate parts of the quality.

const WANTED := 1.0 / 60.0
const KEYS: Array[StringName] = [&"quality", &"plants", &"view", &"shadows", &"picture_effects", &"render_scale", &"keep_smooth"]

var keeper: SmoothKeeper


func before_each() -> void:
	for key in KEYS:
		Settings.put(key, Settings.DEFAULTS[key])
	keeper = SmoothKeeper.new()
	tree.root.add_child(keeper)
	keeper.set_process(false)


func after_each() -> void:
	keeper.free()
	for key in KEYS:
		Settings.put(key, Settings.DEFAULTS[key])
	tree.root.scaling_3d_scale = 1.0


## Begins with a fresh look, so that no look sees two speeds at once.
func _run(seconds: float, frame: float) -> void:
	keeper._seconds = 0.0
	keeper._frames = 0
	var passed := 0.0
	while passed < seconds:
		keeper.feel(frame, WANTED)
		passed += frame


func test_a_slow_device_draws_less_but_never_too_little() -> void:
	_run(10.0, WANTED)
	equal(keeper.share, 1.0, "in time, nothing changes")
	_run(4.0, WANTED * 1.4)
	check(keeper.share < 1.0 and keeper.share > 0.8, "too slow, a little less")
	near(tree.root.scaling_3d_scale, keeper.share, "the picture follows")
	_run(200.0, WANTED * 3.0)
	near(tree.root.scaling_3d_scale, SmoothKeeper.LEAST_SCALE, "half is the least")
	Settings.put(&"render_scale", 0.6)
	keeper.begin()
	near(tree.root.scaling_3d_scale, 0.6, "a choice of the player begins anew")
	_run(200.0, WANTED * 3.0)
	near(tree.root.scaling_3d_scale, SmoothKeeper.LEAST_SCALE, "also from there")


func test_it_comes_back_and_learns_when_that_was_too_much() -> void:
	_run(12.0, WANTED * 1.4)
	_run(2.0, WANTED)
	var low := keeper.share
	_run(SmoothKeeper.PATIENCE * 1.3, WANTED)
	near(keeper.share, low + SmoothKeeper.STEP, "after a while a little more", 0.001)
	# That was too much for it, again and again.
	var waited: Array[float] = []
	for i in 3:
		_run(SmoothKeeper.LOOK_SECONDS * 2.1, WANTED * 1.4)
		var before := keeper.share
		var seconds := 0.0
		while keeper.share <= before and seconds < 400.0:
			_run(SmoothKeeper.LOOK_SECONDS * 1.02, WANTED)
			seconds += SmoothKeeper.LOOK_SECONDS
		waited.append(seconds)
	check(waited[1] > waited[0] * 1.5 and waited[2] > waited[1] * 1.5, "it waits longer each time: %s" % [waited])
	check(keeper._patience > SmoothKeeper.PATIENCE * 3.0, "it tries less and less often")
	keeper.begin()
	_run(1000.0, WANTED)
	equal(keeper.share, 1.0, "and never goes above the choice of the player")


func test_loading_is_not_slowness() -> void:
	for i in 40:
		keeper.feel(1.5, WANTED)
	equal(keeper.share, 1.0, "long moments do not count")


func test_every_part_follows_the_quality_until_it_is_chosen_apart() -> void:
	for level in 4:
		Settings.put(&"quality", level)
		for part in GraphicsQuality.PARTS:
			equal(GraphicsQuality.level_of(part), level, "%s follows level %d" % [part, level])
	Settings.put(&"quality", 3)
	Settings.put(&"plants", 1)
	Settings.put(&"shadows", 5)
	var all := GraphicsQuality.chosen()
	equal(all["grass"], GraphicsQuality.PARTS[&"plants"][0]["grass"], "thin grass")
	equal(all["reach"], 0.0, "no shadows")
	equal([all["view"], all["fur"]], [GraphicsQuality.PARTS[&"view"][3]["view"], GraphicsQuality.PARTS[&"picture_effects"][3]["fur"]], "the rest stays at the best")
	for part in GraphicsQuality.PARTS:
		var keys: Array = GraphicsQuality.PARTS[part][0].keys()
		for level: Dictionary in GraphicsQuality.PARTS[part]:
			equal(level.keys(), keys, "every level of %s says the same things" % part)
