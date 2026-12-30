extends TestCase
## The sky, the shadows on the land and the strength of the sun agree about where clouds are.

const SUN := Vector3(0.3, 0.8, 0.5)


func before_each() -> void:
	Clouds.prepare((load("res://materials/sky.tres") as ShaderMaterial).get_shader_parameter(&"cloud_noise") as NoiseTexture2D)


## The share of a wide land that lies under clouds.
func _covered(cover: float) -> float:
	var sum := 0.0
	for i in 900:
		sum += Clouds.thickness(Clouds.before_the_sun(Vector2(i % 30, floorf(i / 30.0)) * 260.0, SUN, Vector2.ZERO), cover)
	return sum / 900.0


func test_shader_and_script_use_the_same_numbers() -> void:
	var shared := FileAccess.get_file_as_string("res://shaders/clouds.gdshaderinc")
	for number: String in ["0.62", "0.26", "0.12", "2.7", "7.1", "0.31", "0.17", "0.78", "1.18", "0.55"]:
		check(shared.contains(number), "%s is in the shader" % number)
	var sky := FileAccess.get_file_as_string("res://shaders/sky.gdshader")
	for number: float in [Clouds.SPREAD, Clouds.BEND]:
		check(sky.contains(str(number)) or shared.contains(str(number)), "%s is in the sky" % number)


func test_more_cover_means_more_shade() -> void:
	var before := -0.01
	for cover: float in [0.12, 0.4, 0.7, 1.0]:
		var share := _covered(cover)
		check(share > before, "more shade with cover %.2f: %.2f after %.2f" % [cover, share, before])
		before = share
	check(_covered(0.12) < 0.1, "a clear day has hardly any (%.2f)" % _covered(0.12))
	check(before > 0.5, "a closed sky covers most (%.2f)" % before)


func test_a_day_with_some_clouds_has_sun_and_shade() -> void:
	var sunny := 0
	var shaded := 0
	for i in 900:
		var thick := Clouds.thickness(Clouds.before_the_sun(Vector2(i % 30, floorf(i / 30.0)) * 90.0, SUN, Vector2.ZERO), 0.5)
		sunny += int(thick < 0.02)
		shaded += int(thick > 0.8)
	check(sunny > 90, "sunny places: %d of 900" % sunny)
	check(shaded > 30, "shady places: %d of 900" % shaded)


## The sheet of shadows starts at the middle of the world and goes on by the metre, the sun
## asks for where the player stands.
func test_the_sheet_and_the_sun_find_the_same_cloud() -> void:
	var drift := Vector2(0.37, -0.12)
	var origin := Clouds.before_the_sun(Vector2.ZERO, SUN, drift)
	for at: Vector2 in [Vector2(120.0, -340.0), Vector2(-900.0, 15.0), Vector2(3.0, 4.0)]:
		var here := Clouds.before_the_sun(at, SUN, drift)
		near(here.distance_to(origin + at * Clouds.PER_METRE), 0.0, "the same spot at %s" % at, 0.00001)


func test_the_wind_moves_the_shadows() -> void:
	var at := Vector2(50.0, 50.0)
	var moved := Vector2(20.0, 0.0)
	var one := Clouds.before_the_sun(at, SUN, Vector2.ZERO)
	near(Clouds.before_the_sun(at - moved, SUN, moved * Clouds.PER_METRE).distance_to(one), 0.0, "what the wind carries away is found again farther on", 0.00001)


## A shadow has a soft edge: nobody steps from full sun into full shade.
func test_edges_are_soft() -> void:
	var steepest := 0.0
	for i in 3000:
		var a := Clouds.thickness(Clouds.before_the_sun(Vector2(i, 0.0), SUN, Vector2.ZERO), 0.5)
		var b := Clouds.thickness(Clouds.before_the_sun(Vector2(i + 1.0, 0.0), SUN, Vector2.ZERO), 0.5)
		steepest = maxf(steepest, absf(a - b))
	check(steepest > 0.0 and steepest < 0.12, "the steepest change within a metre is %.3f" % steepest)
