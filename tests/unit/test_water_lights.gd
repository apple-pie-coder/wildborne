extends TestCase
## Which flames the water mirrors.


func test_near_and_bright_comes_first() -> void:
	var eye := Vector3.ZERO
	check(WaterLights.weight(1.0, Vector3(5, 0, 0), eye) > WaterLights.weight(1.0, Vector3(50, 0, 0), eye), "near before far")
	check(WaterLights.weight(1.0, Vector3(20, 0, 0), eye) > WaterLights.weight(0.2, Vector3(20, 0, 0), eye), "bright before faint")


func test_the_shader_looks_at_as_many() -> void:
	var text := FileAccess.get_file_as_string("res://shaders/water.gdshader")
	check(text.contains("LIGHTS = %d;" % WaterLights.MOST), "the water goes through %d lights" % WaterLights.MOST)
	for name: String in ["lights_now", "moon_now"]:
		check(ProjectSettings.has_setting("shader_globals/%s" % name), "%s is known to every shader" % name)
		check(text.contains("global uniform") and text.contains(name), "the water asks for %s" % name)
