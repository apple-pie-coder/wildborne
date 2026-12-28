class_name HuntTest
extends GameTest
## Helpers for tests with animals: a quiet place, animals where they are wanted, and aim.

## Flat and open on the island that all these tests use.
const HEATH := Vector2(194.0943, 34.2543)

var life: Wildlife


## Goes to open country and sends all animals away, so that only the ones a test brings are there.
func go_to_the_heath(hour: float = 10.0) -> void:
	life = game.wildlife
	var clock := game.world.clock
	clock.advance_minutes(fposmod(hour * 60.0 - clock.hour() * 60.0, 1440.0))
	player.place_at(Vector3(HEATH.x, game.world.height_at(HEATH.x, HEATH.y) + 0.05, HEATH.y), 0.0)
	player.camera_rig.yaw = 0.6
	game.world.focus_on(player.global_position)
	await seconds(0.5)
	send_all_away()


func send_all_away() -> void:
	for herd in life.herds.duplicate():
		life._hide(herd)
	life._look_wait = INF


## A place in front of the camera, on the ground.
func ahead(metres: float, side: float = 0.0) -> Vector3:
	var at := player.global_position + Basis(Vector3.UP, player.camera_rig.yaw) * Vector3(side, 0.0, -metres)
	return Vector3(at.x, game.world.height_at(at.x, at.z), at.z)


func take_only(id: StringName, more: Dictionary[StringName, int] = {}) -> void:
	for slot in player.inventory.size():
		player.inventory.take(slot)
	player.inventory.add(Session.catalogue.find(id), 1)
	for other in more:
		player.inventory.add(Session.catalogue.find(other), more[other])
	player.select_slot(0)
	await seconds(0.1)


func aim_at(point: Vector3) -> void:
	var way := point - player.camera_rig.camera.global_position
	player.camera_rig.yaw = atan2(-way.x, -way.z)
	player.camera_rig.pitch = atan2(way.y, Vector2(way.x, way.z).length())


## Keeps the crosshair on the chest of an animal that suspects nothing, for a while.
func follow(animal: Animal, amount: float) -> void:
	for i in int(amount * Engine.physics_ticks_per_second):
		if is_instance_valid(animal):
			animal.facts.alarm = 0.0
			aim_at(animal.global_position + Vector3.UP * animal.kind.height_m * 0.7 + animal.ahead() * animal.kind.length_m * 0.1)
		await tree.physics_frame


## Draws, follows the animal and lets go.
func shoot_at(animal: Animal) -> void:
	player.input.use_held = true
	await follow(animal, 1.15)
	player.input.use_held = false
	await seconds(0.8)
