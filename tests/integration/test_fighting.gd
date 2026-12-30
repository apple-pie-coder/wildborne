extends HuntTest
## Boars and wolves against somebody who stands still, holds something up, or steps aside.

var bites: Array[Bite] = []


func _open_ground(held: StringName = &"stick", worn: Array[StringName] = []) -> void:
	await go_to_the_heath()
	player.survival.rules.quiet_days = 0.0
	player.camera_rig.yaw = 0.6
	player.place_at(player.global_position, 0.6)
	await take_only(held)
	for place in Equipment.SLOTS:
		player.equipment.take_off(place, player.inventory)
	for id in worn:
		var pack := Inventory.new(1)
		pack.add(Session.catalogue.find(id), 1)
		player.equipment.put_on(pack, 0)
	bites.clear()
	if not player.guard.met.is_connected(bites.append):
		player.guard.met.connect(bites.append)
	await seconds(0.3)


func _comes(kind: StringName, gap: float, count: int = 1) -> Herd:
	var herd := life.summon(kind, ahead(gap), count)
	for animal in herd.members:
		animal.facts.hunger = 1.0
		animal.facts.alarm = 1.0
		animal.hunts_person = true
		animal._enter(AnimalMind.State.ATTACK)
	return herd


func _until_step(animal: Animal, step: Assault.Step, limit: float = 6.0) -> bool:
	return await wait_until(func() -> bool: return animal.assault.step == step, limit)


func test_a_charging_boar_throws_whoever_stands_still() -> void:
	await _open_ground()
	var boar := _comes(&"boar", 5.5).members[0]
	var at := player.global_position
	check(await _until_step(boar, Assault.Step.WARN), "it scrapes the ground first")
	check(boar.speed() < 0.5, "standing still")
	var health := player.survival.health
	check(await _until_step(boar, Assault.Step.RUSH), "then it comes")
	check(await wait_until(func() -> bool: return not bites.is_empty(), 3.0), "and hits")
	equal(bites[0].answer, Bite.Answer.MET, "nobody held anything up")
	near(health - player.survival.health, boar.kind.bite_damage * player.survival.rules.bite_factor, "it hurts", 1.0)
	check(player.survival.injuries.any(func(injury: Injury) -> bool: return injury.kind == Injury.Kind.WOUND), "and tears a wound")
	var marks: DangerMarks = game.get_node("GameUI").find_children("*", "DangerMarks", true, false)[0]
	near(marks.bitten_from()[0], 0.0, "a bow at the top says that it came from ahead", 0.35)
	player.camera_rig.yaw += PI * 0.5
	await seconds(0.6)
	near(marks.bitten_from()[0], PI * 0.5, "the bow goes round as they look left, wherever the blow threw them", 0.35)
	var thrown := player.global_position.distance_to(at)
	check(thrown > 1.0 and thrown < 3.0, "the blow throws them back (%.1f m)" % thrown)
	send_all_away()


func test_a_step_aside_lets_the_boar_run_past() -> void:
	for side: float in [-1.0, 1.0]:
		await _open_ground()
		player.survival.stamina = 100.0
		var boar := _comes(&"boar", 6.0).members[0]
		player.input.guard_held = true
		check(await wait_until(func() -> bool: return boar.assault.step == Assault.Step.RUSH and boar.global_position.distance_to(player.global_position) < 3.4, 5.0), "it comes")
		var at := player.global_position
		player.input.move = Vector2(side, 0.0)
		player.input.jump = true
		await seconds(0.1)
		player.input.jump = false
		player.input.move = Vector2.ZERO
		await seconds(0.45)
		var gone := Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()
		near(gone, PlayerGuard.DODGE_LENGTH, "one step to the side", 0.5)
		check(player.survival.stamina < 95.0, "that costs breath")
		check(await _until_step(boar, Assault.Step.REST, 3.0), "it runs out")
		equal(bites.size(), 0, "past the player")
		check(boar.global_position.distance_to(player.global_position) > 2.0, "and ends up behind (%.1f m)" % boar.global_position.distance_to(player.global_position))
		player.input.clear()
		send_all_away()


func test_a_shield_stops_the_charge_and_wears() -> void:
	await _open_ground(&"stone_axe", [&"hide_shield"])
	var boar := _comes(&"boar", 5.0).members[0]
	player.input.guard_held = true
	var health := player.survival.health
	var breath := player.survival.stamina
	check(await wait_until(func() -> bool: return not bites.is_empty(), 6.0), "it hits the shield")
	equal(bites[0].answer, Bite.Answer.BLOCKED, "which holds")
	check(health - player.survival.health < 5.0, "hardly anything gets through (%.1f)" % (health - player.survival.health))
	check(breath - player.survival.stamina > 8.0, "but it takes the breath away")
	equal(player.survival.injuries.size(), 0, "no wound")
	check(player.equipment.worn_at(ItemDefinition.WearSlot.ARM).durability < Session.catalogue.find(&"hide_shield").max_durability, "the shield took it")
	check(boar.health > boar.kind.health - 0.1, "a shield does not sting")
	send_all_away()


func test_raised_at_the_last_moment_it_turns_the_attack() -> void:
	await _open_ground(&"stone_axe")
	var boar := _comes(&"boar", 5.0).members[0]
	var health := player.survival.health
	check(await wait_until(func() -> bool: return boar.assault.step == Assault.Step.RUSH and boar._sight.along < 2.4, 6.0), "it is nearly there")
	player.input.guard_held = true
	check(await wait_until(func() -> bool: return not bites.is_empty(), 2.0), "it arrives")
	equal(bites[0].answer, Bite.Answer.TURNED, "just in time")
	near(player.survival.health, health, "nothing gets through", 0.3)
	equal(boar.assault.step, Assault.Step.REEL, "and it reels")
	await seconds(0.5)
	check(boar.speed() < 0.3 and boar.view_clip() == &"reel", "for all to see")
	send_all_away()


func test_a_guard_does_not_help_from_behind() -> void:
	await _open_ground(&"spear", [&"hide_shield"])
	var boar := _comes(&"boar", -5.0).members[0]
	player.input.guard_held = true
	check(await wait_until(func() -> bool: return not bites.is_empty(), 6.0), "it comes from behind")
	equal(bites[0].answer, Bite.Answer.MET, "where nothing is held up")
	check(is_instance_valid(boar), "it lives")
	send_all_away()


func test_a_levelled_spear_hurts_whatever_runs_into_it() -> void:
	await _open_ground(&"copper_spear")
	var boar := _comes(&"boar", 5.0).members[0]
	player.input.guard_held = true
	check(await wait_until(func() -> bool: return not bites.is_empty(), 6.0), "it runs into the tip")
	equal(bites[0].answer, Bite.Answer.BLOCKED, "the spear holds it off")
	check(boar.health < boar.kind.health - 15.0, "and goes in (%.0f of %.0f left)" % [boar.health, boar.kind.health])
	# A thrust out of the guard, without letting go of it.
	await _until_step(boar, Assault.Step.REST, 4.0)
	player.place_at(boar.global_position + (player.global_position - boar.global_position).normalized() * 1.9, 0.0)
	await seconds(0.2)
	var before := boar.health
	player.input.use_held = true
	await seconds(0.05)
	player.input.use_held = false
	check(await wait_until(func() -> bool: return boar.health < before - 10.0 or boar.is_dead(), 2.0), "a click thrusts from behind the guard")
	send_all_away()


func test_armour_keeps_part_of_it_off() -> void:
	var lost: Array[float] = []
	for worn: Array[StringName] in [[] as Array[StringName], [&"bone_vest", &"tusk_helmet"] as Array[StringName]]:
		await _open_ground(&"stick", worn)
		player.survival.health = 100.0
		_comes(&"boar", 4.0)
		check(await wait_until(func() -> bool: return not bites.is_empty(), 6.0), "it hits")
		lost.append(bites[0].harm)
		send_all_away()
	check(lost[1] < lost[0] * 0.65, "vest and helmet keep a good part off (%.1f instead of %.1f)" % [lost[1], lost[0]])


func test_wolves_take_turns_and_give_up_when_half_are_gone() -> void:
	await _open_ground()
	var pack := _comes(&"wolf", 7.0, 4)
	var most := 0
	var waited := 0
	var overlaps := 0
	var closest_waiting := INF
	for i in 60 * 12:
		await tree.physics_frame
		player.survival.health = 100.0
		var at_it := pack.members.filter(func(wolf: Animal) -> bool: return wolf.is_after_person() and wolf.assault.is_at_it())
		most = maxi(most, at_it.size())
		for wolf in pack.members:
			for other in pack.members:
				overlaps += int(wolf != other and wolf.global_position.distance_to(other.global_position) < 0.55)
			if wolf.assault.step == Assault.Step.CIRCLE:
				waited += 1
				closest_waiting = minf(closest_waiting, wolf.global_position.distance_to(player.global_position))
	equal(most, 1, "one at a time")
	check(overlaps < 10, "they do not run through each other (%d frames)" % overlaps)
	check(waited > 300, "the others go round and wait")
	check(bites.size() >= 4 and bites.size() <= 13, "they keep coming, but not all at once (%d bites in 12 s)" % bites.size())
	var takers: Dictionary[Animal, bool] = {}
	for bite in bites:
		takers[bite.animal] = true
	check(takers.size() >= 2, "and not always the same one (%d)" % takers.size())
	for wolf in pack.members:
		wolf.facts.spent = 0.0
		if wolf.state != AnimalMind.State.ATTACK:
			wolf.hunts_person = true
			wolf._enter(AnimalMind.State.ATTACK)
	pack.members[0].die(true)
	pack.members[0].die(true)
	await seconds(0.6)
	check(pack.members.size() == 2 and pack.members.all(func(wolf: Animal) -> bool: return wolf.state == AnimalMind.State.FLEE), "two of four are dead, the others run")
	check(pack.shyness > 60.0 and not life.is_person_tempting(pack.members[0]), "and leave people alone for a while")
	send_all_away()


func test_a_hard_blow_breaks_off_a_bite() -> void:
	await _open_ground(&"spear")
	var pack := _comes(&"wolf", 2.6, 2)
	var wolf: Animal = pack.members[0]
	check(await wait_until(func() -> bool: return pack.members.any(func(one: Animal) -> bool: return one.assault.step == Assault.Step.WARN), 6.0), "one crouches")
	for one in pack.members:
		if one.assault.step == Assault.Step.WARN:
			wolf = one
	wolf.hurt(30.0, player.global_position, true)
	equal(wolf.assault.step, Assault.Step.REEL, "the blow comes first")
	check(await wait_until(func() -> bool: return wolf.assault.step != Assault.Step.REEL, 3.0), "and it comes round")
	send_all_away()


func test_nobody_steps_through_a_wall() -> void:
	await _open_ground()
	var at := player.global_position
	var hut := Building.new(Vector3(at.x + 0.5, game.world.height_at(at.x, at.z) - 0.1, at.z - 1.2), 0.0)
	Huts.add(hut, &"foundation", 0, 0, 0)
	Huts.add(hut, &"wall", 0, 0, 0, 1, 0)
	game.buildings.add(hut)
	game.buildings.focus_on(at)
	await seconds(0.4)
	player.camera_rig.yaw = 0.0
	player.input.guard_held = true
	await seconds(0.3)
	player.input.move = Vector2(1, 0)
	player.input.jump = true
	await seconds(0.7)
	player.input.clear()
	check(player.global_position.x < hut.frame.origin.x + 0.05, "the wall is in the way (%.2f m past it)" % (player.global_position.x - hut.frame.origin.x))
