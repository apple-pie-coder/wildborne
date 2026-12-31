class_name WeatherView
extends Node3D
## Shows the weather: rain and snow in the air, what lies on the ground, thunder, and how
## the seasons colour the land. Decides nothing. What the weather does is up to Weather.

signal thundered(distance_m: float)
## The sky lights up. The sound follows by itself.
signal flashed

const RAIN_DROPS := 9000
const SNOW_FLAKES := 9000
const BOX := Vector3(24.0, 15.0, 24.0)
const RAIN_SPEED := 9.5
const SNOW_SPEED := 1.25
const GALE_M := 9.0
## Roofs are looked at in squares of this size.
const ROOF_PIXEL := 0.5
const ROOF_SIDE := 64
const SOUND_M := 340.0
## Growth of leaves and grass around the year, see Calendar for the eight points.
const TURNED: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.25, 1.0, 1.0, 0.4]
const FALLEN: PackedFloat32Array = [0.75, 0.05, 0.0, 0.0, 0.0, 0.35, 1.0, 1.0]
const FRESH: PackedFloat32Array = [0.4, 1.0, 0.5, 0.0, 0.0, 0.0, 0.0, 0.0]
const ASLEEP: PackedFloat32Array = [0.45, 0.0, 0.0, 0.0, 0.1, 0.35, 0.8, 1.0]

## Nothing falls before the eyes of a diver.
var is_under_water: bool = false

var _world: GameWorld
var _buildings: BuildingField
var _day_night: DayNight
var _rain: MeshInstance3D
var _snow: MeshInstance3D
var _ground: ImageTexture
var _ground_hour: int = -1
var _climate: ImageTexture
var _roofs: ImageTexture
var _roof_corner := Vector2.INF
var _roof_is_old: bool = true
var _wind_travel := Vector2.ZERO
var _rain_travel := Vector3.ZERO
var _snow_travel := Vector3.ZERO
var _next_bolt: float = 0.0
## Seconds until each thunder that was seen is heard, and how far away it was.
var _rolling: Array[Vector2] = []
var _flicker: float = 0.0


func setup(world: GameWorld, buildings: BuildingField, day_night: DayNight) -> void:
	_world = world
	_buildings = buildings
	_day_night = day_night
	buildings.built.connect(func(_placed: PlacedPart, _at: Vector3) -> void: _roof_is_old = true)
	buildings.taken_down.connect(func(_fallen: Array[PlacedPart], _at: Vector3) -> void: _roof_is_old = true)
	buildings.weakened.connect(func(_building: Building) -> void: _roof_is_old = true)
	if DisplayServer.get_name() == "headless":
		return
	var map := world.sampler.warmth_map()
	var corner: Vector2 = map["corner"]
	_climate = ImageTexture.create_from_image(map["image"])
	RenderingServer.global_shader_parameter_set(&"climate_map", _climate)
	RenderingServer.global_shader_parameter_set(&"climate_frame", Vector4(corner.x, corner.y, 1.0 / float(map["size"]), map["cooling"]))
	_ground = ImageTexture.create_from_image(_picture_of(world.weather.ground))
	RenderingServer.global_shader_parameter_set(&"ground_weather", _ground)
	var bare := Image.create_empty(ROOF_SIDE, ROOF_SIDE, false, Image.FORMAT_RF)
	bare.fill(Color(-9999.0, 0.0, 0.0))
	_roofs = ImageTexture.create_from_image(bare)
	_rain = _new_fall(RAIN_DROPS, false)
	_snow = _new_fall(SNOW_FLAKES, true)


## Call every frame, after the weather and the light of the day were brought up to date.
func show_weather(at: Vector3, delta: float) -> void:
	var sky := _world.weather.now
	var air := _world.weather.air_c(at)
	var rain := sky.rain_at(air)
	var snow := sky.snow_at(air)
	_day_night.thickness = 0.0045 * rain + 0.016 * snow
	_watch_thunder(sky, rain, delta)
	if _rain == null:
		return
	var wind := sky.wind_direction()
	var push := 0.35 + sky.wind * 1.5
	_wind_travel += wind * push * delta
	# Textures repeat, so the waves can begin again after a while without anyone noticing.
	_wind_travel = Vector2(fposmod(_wind_travel.x, 1000.0), fposmod(_wind_travel.y, 1000.0))
	RenderingServer.global_shader_parameter_set(&"wind_travel", _wind_travel)
	RenderingServer.global_shader_parameter_set(&"wind_direction", wind)
	RenderingServer.global_shader_parameter_set(&"wind_strength", 0.35 + sky.wind * 1.5)
	RenderingServer.global_shader_parameter_set(&"weather_now", Vector4(rain, snow, _day_night.flash, 0.0))
	var year := _world.clock.year()
	RenderingServer.global_shader_parameter_set(&"season_look", Vector4(_share(TURNED, year), _share(FALLEN, year), _share(FRESH, year), _share(ASLEEP, year)))
	if _ground_hour != _world.weather.ground.hour:
		_ground_hour = _world.weather.ground.hour
		_ground.update(_picture_of(_world.weather.ground))
	var blown := Vector3(wind.x, 0.0, wind.y) * sky.wind * GALE_M
	_rain_travel = _move(_rain_travel, blown * 0.6 + Vector3.DOWN * RAIN_SPEED, delta)
	_snow_travel = _move(_snow_travel, blown * 0.45 + Vector3.DOWN * SNOW_SPEED, delta)
	_show_fall(_rain, rain, _rain_travel, blown * 0.6 + Vector3.DOWN * RAIN_SPEED)
	_show_fall(_snow, snow, _snow_travel, blown)
	if (rain > 0.0 or snow > 0.0) and (_roof_is_old or _roof_corner.distance_to(_corner_for(at)) > ROOF_PIXEL * ROOF_SIDE * 0.15):
		_look_for_roofs(at)


func _show_fall(fall: MeshInstance3D, amount: float, travel: Vector3, velocity: Vector3) -> void:
	fall.visible = amount > 0.004 and not is_under_water
	if not fall.visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		fall.global_position = Vector3.ZERO
		fall.custom_aabb = AABB(camera.global_position - BOX, BOX * 2.0)
	var look := fall.material_override as ShaderMaterial
	# Even a light rain is many drops, and a downpour not ten times as many.
	look.set_shader_parameter(&"amount", clampf(pow(amount, 0.7) * 1.05, 0.0, 1.0))
	look.set_shader_parameter(&"travel", travel)
	look.set_shader_parameter(&"velocity", velocity)
	look.set_shader_parameter(&"light", _day_night.air_light())


static func _move(travel: Vector3, velocity: Vector3, delta: float) -> Vector3:
	travel += velocity * delta
	return Vector3(fposmod(travel.x, BOX.x * 8.0), fposmod(travel.y, BOX.y * 8.0), fposmod(travel.z, BOX.z * 8.0))


static func _share(values: PackedFloat32Array, year: float) -> float:
	return clampf(Calendar.around(values, year), 0.0, 1.0)


func _picture_of(ground: GroundWeather) -> Image:
	var picture := Image.create_empty(GroundWeather.BANDS, 1, false, Image.FORMAT_RGBAH)
	for band in GroundWeather.BANDS:
		picture.set_pixel(band, 0, Color(ground.snow[band], ground.wet[band], ground.ice[band]))
	return picture


## Many drops in one mesh. The shader puts each in its place.
func _new_fall(count: int, is_snow: bool) -> MeshInstance3D:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var vertices := PackedVector3Array()
	var corners := PackedVector2Array()
	var lucks := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in count:
		var place := Vector3(random.randf(), random.randf(), random.randf())
		var luck := Vector2(random.randf(), 0.0)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			vertices.append(place)
			corners.append(corner)
			lucks.append(luck)
		var first := i * 4
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = lucks
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/precipitation.gdshader")
	look.set_shader_parameter(&"is_snow", is_snow)
	look.set_shader_parameter(&"box", BOX)
	look.set_shader_parameter(&"roofs", _roofs)
	var fall := MeshInstance3D.new()
	fall.name = "Snow" if is_snow else "Rain"
	fall.mesh = mesh
	fall.material_override = look
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	fall.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fall.visible = false
	add_child(fall)
	return fall


func _corner_for(at: Vector3) -> Vector2:
	return (Vector2(at.x, at.z) - Vector2.ONE * ROOF_PIXEL * ROOF_SIDE * 0.5).snapped(Vector2.ONE * ROOF_PIXEL)


## Writes down how high the roofs around the player are, square by square.
func _look_for_roofs(at: Vector3) -> void:
	_roof_is_old = false
	_roof_corner = _corner_for(at)
	var heights := Image.create_empty(ROOF_SIDE, ROOF_SIDE, false, Image.FORMAT_RF)
	heights.fill(Color(-9999.0, 0.0, 0.0))
	var area := Rect2(_roof_corner, Vector2.ONE * ROOF_PIXEL * ROOF_SIDE)
	for building in _buildings.buildings:
		if not area.grow(80.0).has_point(Vector2(building.frame.origin.x, building.frame.origin.z)):
			continue
		var back := building.frame.affine_inverse()
		for placed in building.parts():
			# Through a broken roof it rains.
			if not placed.part.covers or Wear.state_of(placed.sound) == Wear.State.BROKEN:
				continue
			var middle := building.frame * BuildingGrid.cell_centre(placed.cell())
			if not area.grow(BuildingGrid.CELL).has_point(Vector2(middle.x, middle.z)):
				continue
			var top := middle.y + (BuildingGrid.STEP * 0.75 * placed.part.rise if placed.part.is_slope else 0.0)
			var from := Vector2i(((Vector2(middle.x, middle.z) - _roof_corner) / ROOF_PIXEL).floor())
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					var pixel := from + Vector2i(dx, dy)
					if pixel.x < 0 or pixel.y < 0 or pixel.x >= ROOF_SIDE or pixel.y >= ROOF_SIDE:
						continue
					var spot := _roof_corner + (Vector2(pixel) + Vector2.ONE * 0.5) * ROOF_PIXEL
					var inside := back * Vector3(spot.x, middle.y, spot.y) - BuildingGrid.cell_centre(placed.cell())
					if maxf(absf(inside.x), absf(inside.z)) < BuildingGrid.CELL * 0.5 + 0.2:
						heights.set_pixelv(pixel, Color(maxf(heights.get_pixelv(pixel).r, top), 0.0, 0.0))
	_add_caves(heights, area)
	_roofs.update(heights)
	for fall: MeshInstance3D in [_rain, _snow]:
		(fall.material_override as ShaderMaterial).set_shader_parameter(&"roof_frame", Vector3(_roof_corner.x, _roof_corner.y, 1.0 / (ROOF_PIXEL * ROOF_SIDE)))


## It does not rain in a cave, nor under the rock over its mouth.
func _add_caves(heights: Image, area: Rect2) -> void:
	for place in _world.places.near(area.get_center(), 60.0):
		var cave := place.definition.cave
		if cave == null:
			continue
		for y in ROOF_SIDE:
			for x in ROOF_SIDE:
				var spot := area.position + (Vector2(x, y) + Vector2.ONE * 0.5) * ROOF_PIXEL
				var local := place.to_local * Vector3(spot.x, 0.0, spot.y)
				var i := cave.index_at(local.x, local.z)
				if i >= 0 and local.z < -0.8 and cave.floors[i] < cave.roofs[i]:
					heights.set_pixel(x, y, Color(maxf(heights.get_pixel(x, y).r, place.frame.origin.y + cave.roofs[i] + 0.4), 0.0, 0.0))


## Bolts at uneven times while there is a storm. The sound comes as late as it is far.
func _watch_thunder(sky: SkyState, rain: float, delta: float) -> void:
	_flicker = maxf(_flicker - delta * 3.2, 0.0)
	_day_night.flash = _flicker * (0.55 + 0.45 * sin(_flicker * 40.0)) if _flicker > 0.0 else 0.0
	for i in range(_rolling.size() - 1, -1, -1):
		_rolling[i].x -= delta
		if _rolling[i].x <= 0.0:
			thundered.emit(_rolling[i].y)
			_rolling.remove_at(i)
	if sky.storm < 0.25 or rain < 0.03:
		_next_bolt = randf_range(3.0, 10.0)
		return
	_next_bolt -= delta
	if _next_bolt <= 0.0:
		_next_bolt = randf_range(6.0, 26.0) / (0.4 + sky.storm)
		var distance := randf_range(300.0, 3200.0)
		_flicker = 0.0 if Settings.read(&"calm_light") else clampf(1.25 - distance / 3600.0, 0.3, 1.0)
		_rolling.append(Vector2(distance / SOUND_M, distance))
		flashed.emit()


## A bolt that comes down in sight. It is brighter than those in the clouds, and heard sooner.
func strike(distance: float) -> void:
	_flicker = 0.0 if Settings.read(&"calm_light") else 1.0
	_rolling.append(Vector2(distance / SOUND_M, distance))
