extends KeepTest
## Sitting on a horse.


func _horse() -> KeptAnimal:
	await go_to_the_pasture()
	var horse := await own(&"horse", 0, 3.0)
	horse.has_halter = true
	horse.body.show_gear(true, false)
	horse.water = 1.4
	horse.food = 1.4
	return horse


func test_riding_out_and_getting_off() -> void:
	var horse := await _horse()
	await take_only(&"stick")
	aim_at(horse.body.global_position + Vector3.UP)
	await seconds(0.2)
	var on := player.actions.target
	check(on != null and on.task == &"ride" and on.allowed, "it can be ridden: %s" % (on.reason if on != null else "nothing there"))
	await use(horse)
	check(player.rider.is_riding(), "up on its back")
	await seconds(0.9)
	near(player.global_position.y + PlayerRider.HIPS, horse.body.seat_place().y, "in the saddle", 0.06)
	check(horse.body.seat_place().y > horse.body.global_position.y + 1.2, "which is high up")
	var rings := horse.body.rein_rings()
	var frame := Basis(Vector3.UP, horse.body.yaw()).inverse()
	for i in 2:
		var reach: Vector3 = frame * (rings[i] - horse.body.global_position)
		check(reach.z < -0.9 and reach.y > 0.8, "rein %d is tied to the head, %s" % [i, reach])
		check(player.animator.fists()[i].distance_to(rings[i]) < 1.7, "and ends in a hand")
	# A horse that stands looks around, so neither has to be on its own side of the back.
	var apart: Vector3 = frame * (rings[1] - rings[0])
	check(apart.x > 0.05, "one left and one right of its mouth, %s" % apart)
	check(not player.can_work() and not player.actions.use_slot(0), "both hands hold the reins")
	var from := player.global_position
	player.input.move = Vector2(0.0, -1.0)
	await seconds(4.0)
	var trotted := player.global_position.distance_to(from)
	check(trotted > 10.0, "a trot, %.0f m in four seconds" % trotted)
	from = player.global_position
	player.input.sprint = true
	await seconds(4.0)
	var galloped := player.global_position.distance_to(from)
	check(galloped > trotted * 1.6, "and a gallop, %.0f m" % galloped)
	check(player.rider.breath < 0.95, "which costs breath")
	near(player.global_position.x, horse.body.global_position.x, "still in the saddle", 0.8)
	player.input.clear()
	await seconds(1.8)
	check(player.rider.speed() < 0.3, "it stops when nobody drives it")
	player.input.crouch_pressed = true
	await seconds(0.7)
	check(not player.rider.is_riding() and player.is_on_floor(), "and lets one down")
	check(player.global_position.distance_to(horse.body.global_position) > 0.6, "beside it")
	check(horse.order == KeptAnimal.Order.STAY and horse.home.distance_to(horse.body.global_position) < 6.0, "it waits there")


func test_it_does_not_jump_off_cliffs_or_into_walls() -> void:
	var horse := await _horse()
	var fence := pen(16.0, 6, 1)
	check(player.rider.mount(horse.body), "mounted")
	await seconds(0.9)
	aim_at(fence.frame * Vector3(BuildingGrid.CELL * 3.0, 0.5, BuildingGrid.CELL * 0.5))
	player.input.move = Vector2(0.0, -1.0)
	player.input.sprint = true
	await seconds(6.0)
	var here := fence.frame.affine_inverse() * horse.body.global_position
	check(not (here.x > 0.0 and here.x < BuildingGrid.CELL * 6.0 and here.z > 0.0 and here.z < BuildingGrid.CELL), "it did not run through the fence")
	player.input.clear()


func test_who_may_not_ride() -> void:
	var horse := await _horse()
	horse.has_halter = false
	check(player.rider.problem(horse.body).contains("halter"), "not without a halter")
	horse.has_halter = true
	horse.grown = 0.5
	horse.body.grow_to(0.5)
	check(not player.rider.mount(horse.body), "not a foal")
	horse.grown = 1.0
	horse.body.grow_to(1.0)
	horse.food = 0.0
	check(player.rider.problem(horse.body).contains("weak"), "not a starving one")
	horse.food = 1.0
	check(player.rider.mount(horse.body), "but this one")
	await seconds(0.8)
	horse.body.die(false)
	await seconds(0.5)
	check(not player.rider.is_riding() and not player.survival.is_dead, "who falls with it stands up again")


func test_saving_and_sleeping_on_a_ride() -> void:
	var horse := await _horse()
	check(player.rider.mount(horse.body), "mounted")
	await seconds(1.0)
	equal(game.save_game(4), "", "saved from the saddle")
	player.lie_down()
	check(not player.rider.is_riding(), "nobody sleeps in the saddle")
	player.get_up()
