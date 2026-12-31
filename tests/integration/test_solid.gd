extends BuildTest
## Nobody walks through what looks solid: parts just built, furniture, trees and rocks.

const WAYS: Array[float] = [0.0, 0.6, -0.6]


## Runs from a point in a direction and returns where it ended. Every step of the way must
## be free of anything solid.
func _run(from: Vector3, yaw: float, time: float, jumps: bool, what: String) -> Vector3:
	player.place_at(from, yaw)
	player.camera_rig.yaw = yaw
	player.velocity = Vector3.ZERO
	player.survival.stamina = 100.0
	player.input.move = Vector2(0, -1)
	player.input.sprint = true
	var slim := CapsuleShape3D.new()
	slim.radius = 0.12
	slim.height = 1.3
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slim
	query.collision_mask = GameLayers.SOLID
	var last := player.global_position
	var bad := ""
	for i in int(time * 60.0):
		player.input.jump = jumps and i % 30 > 15
		await tree.physics_frame
		var now := player.global_position
		query.transform = Transform3D(Basis.IDENTITY, now + Vector3.UP * 1.0)
		var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
		if bad.is_empty() and not space.intersect_shape(query, 1).is_empty():
			bad = "inside something at %s" % now
		for high: float in [0.6, 1.1, 1.6]:
			if bad.is_empty() and last.distance_to(now) > 0.001 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(last + Vector3.UP * high, now + Vector3.UP * high, GameLayers.SOLID)).is_empty():
				bad = "went through at %s" % now
		last = now
	player.input.clear()
	check(bad.is_empty(), "%s: %s" % [what, bad])
	return player.global_position


func test_every_wall_of_timber_stops_a_runner_right_after_it_was_built() -> void:
	await _run_into(_edges().filter(func(part: BuildingPart) -> bool: return part.steps_high == 2 and not part.id.begins_with("stone") and not part.stands_open))


func test_every_wall_of_stone_stops_a_runner_right_after_it_was_built() -> void:
	await _run_into(_edges().filter(func(part: BuildingPart) -> bool: return part.id.begins_with("stone")))


## Fences and gates follow the ground and have tests of their own.
func test_low_walls_and_railings_stop_a_runner_too() -> void:
	var rest := _edges().filter(func(part: BuildingPart) -> bool: return not part.id.begins_with("stone") and (part.steps_high != 2 or part.is_railed))
	check(rest.any(func(part: BuildingPart) -> bool: return part.is_railed), "the frame with a railing is among them")
	await _run_into(rest)


## An open frame is two posts and a beam: the way through is free, the posts are not.
func test_one_runs_through_an_open_frame_but_not_through_its_posts() -> void:
	var at := await _go_to_open_ground()
	var porch := Building.new(at + Vector3(-3.6, 0.4, -3.6), 0.3)
	for x in 3:
		for z in 4:
			equal(Huts.add(porch, &"foundation", x, 0, z), "", "floor")
	for side in 2:
		equal(Huts.add(porch, &"open_frame", 1, 0, 2 - side, side), "", "a frame")
	game.buildings.add(porch)
	game.buildings.focus_on(at)
	await seconds(0.1)
	for side in 2:
		var middle := BuildingGrid.edge_centre(Vector4i(1, 0, 2 - side, side))
		var way := Vector3(0, 0, 1) if side == 0 else Vector3(1, 0, 0)
		var along := Vector3(way.z, 0, way.x)
		for from: float in [-1.0, 1.0]:
			for offset: float in [0.0, 0.6, 1.2]:
				var ahead: Vector3 = porch.frame.basis * (-way * from)
				var end: Vector3 = porch.frame.affine_inverse() * await _run(porch.frame * (middle + along * offset + way * from * 1.2 + Vector3.UP * 0.03), atan2(-ahead.x, -ahead.z), 0.8, false, "open_frame %d" % side)
				var beyond := (end - middle).dot(way) * -from
				if offset < 1.0:
					check(beyond > 0.5, "side %d from %d, %.1f beside the middle: %.2f m beyond the frame" % [side, from, offset, beyond])
				else:
					check(beyond < 0.0 or absf((end - middle).dot(along) - offset) > 0.15, "side %d from %d: not through the post, %s" % [side, from, end - middle])


## Everything that stands on the edge of a floor.
func _edges() -> Array[BuildingPart]:
	return game.buildings.parts().filter(func(part: BuildingPart) -> bool: return part.layer == BuildingPart.Layer.EDGE and part.steps_high >= 1 and not part.is_gable)


func _run_into(parts: Array[BuildingPart]) -> void:
	check(parts.size() >= 3, "there are some: %d" % parts.size())
	var at := await _go_to_open_ground()
	await _hold_mallet()
	var hall := Building.new(at + Vector3(-3.6, 0.4, -3.6), 0.3)
	for x in 3:
		for z in 4:
			equal(Huts.add(hall, &"foundation", x, 0, z), "", "floor")
	game.buildings.add(hall)
	game.buildings.focus_on(at)
	await seconds(0.1)
	for part in parts:
		for side in 2:
			var edge := Vector4i(1, 0, 2, 0) if side == 0 else Vector4i(1, 0, 1, 1)
			var plan := BuildPlan.new()
			plan.building = hall
			plan.placed = PlacedPart.new(part, edge)
			for id in part.cost:
				_have(id, part.cost[id])
			game.buildings.place(plan)
			var middle := BuildingGrid.edge_centre(edge)
			var way := Vector3(0, 0, 1) if side == 0 else Vector3(1, 0, 0)
			for from: float in [-1.0, 1.0]:
				for angle in WAYS:
					for jumps: bool in [false, true]:
						for offset: float in ([-0.85, 0.85] if part.has_opening else [0.0, 0.9]):
							var along := Vector3(way.z, 0, way.x) * offset
							var start: Vector3 = hall.frame * (middle + along + way * from * 1.2 + Vector3.UP * 0.03)
							var ahead: Vector3 = hall.frame.basis * (-way * from)
							var end: Vector3 = hall.frame.affine_inverse() * await _run(start, atan2(-ahead.x, -ahead.z) + (0.0 if part.has_opening else angle), 0.55, jumps, "%s %d" % [part.id, side])
							var left := (end - middle).dot(way) * from
							check(left > 0.0 or absf((end - middle).dot(Vector3(way.z, 0, way.x))) > 1.2, "%s side %d from %d, turned %.1f, offset %.1f, jumps %s: ended at %.2f" % [part.id, side, from, angle, offset, jumps, left])
			game.buildings.take_down(hall, plan.placed)
			await seconds(0.05)


func test_nobody_runs_or_jumps_over_furniture_and_fires() -> void:
	var at := await _go_to_open_ground()
	for definition in StationField.load_definitions():
		var station := _station(String(definition.id), Vector3(at.x, game.world.height_at(at.x, at.z), at.z))
		await seconds(0.05)
		var crossed := 0
		for k in 8:
			crossed += int(await _crosses(at, k * TAU / 8.0, k % 2 == 1))
		if definition.stands_in_the_way():
			equal(crossed, 0, "%s stops everybody" % definition.id)
		else:
			check(crossed > 4, "%s lies flat and is walked over: %d of 8" % [definition.id, crossed])
		game.stations.remove(station)
		await tree.physics_frame


## Whether a run leads right through a spot.
func _crosses(at: Vector3, angle: float, jumps: bool) -> bool:
	var way := Vector3.FORWARD.rotated(Vector3.UP, angle)
	var from := at - way * 2.4
	from.y = game.world.height_at(from.x, from.z) + 0.05
	player.place_at(from, angle)
	player.camera_rig.yaw = atan2(-way.x, -way.z)
	player.survival.stamina = 100.0
	player.input.move = Vector2(0, -1)
	player.input.sprint = true
	var closest := INF
	for i in 55:
		player.input.jump = jumps and i % 30 > 15
		await tree.physics_frame
		closest = minf(closest, Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length())
	player.input.clear()
	return closest < 0.2


func test_a_fence_holds_on_every_slope() -> void:
	await _go_to_open_ground()
	var home := player.global_position
	var tried: Dictionary[float, int] = {}
	for i in 3000:
		var at := Vector2(home.x, home.z) + Vector2.from_angle(i * 2.4) * sqrt(i)
		var ground := Vector3(at.x, game.world.height_at(at.x, at.y), at.y)
		if game.world.water_depth(at.x, at.y) > 0.0 or not game.world.solid_resources_near(ground, 4.0).is_empty():
			continue
		var fence := Building.new(ground, i * 0.7)
		var placed := PlacedPart.new(Huts.part(&"fence"), Vector4i.ZERO)
		placed.ends = player.builder._planner._ground_at_ends(fence.frame, Vector4i.ZERO)
		var lean := snappedf(absf(placed.ends.x - placed.ends.y), 0.3)
		if lean > 1.5 or tried.has(lean):
			continue
		tried[lean] = 1
		fence.put(placed)
		player.place_at(ground + Vector3.UP, 0.0)
		game._set_the_stage(ground)
		game.buildings.add(fence)
		game.buildings.focus_on(ground)
		await seconds(0.05)
		for side: float in [-1.0, 1.0]:
			for along: float in [0.3, 1.2, 2.1]:
				var from: Vector3 = fence.frame * Vector3(along, 0.0, side)
				from.y = game.world.height_at(from.x, from.z) + 0.05
				var ahead: Vector3 = fence.frame.basis * Vector3(0, 0, -side)
				for jumps: bool in [false, true]:
					var end: Vector3 = fence.frame.affine_inverse() * await _run(from, atan2(-ahead.x, -ahead.z), 0.6, jumps, "fence leaning %.1f" % lean)
					check(end.z * side > 0.0, "a fence leaning %.1f holds from side %d at %.1f, jumps %s" % [lean, side, along, jumps])
		game.buildings.take_down(fence, placed)
	check(tried.size() >= 5, "on %d slopes" % tried.size())


func test_animals_are_no_ghosts() -> void:
	var at := await _go_to_open_ground()
	game.wildlife.presence.is_spared = true
	for id: StringName in [&"deer", &"boar", &"wolf"]:
		var animal := _summon(id, at)
		for dead: bool in [false, true]:
			if dead:
				animal.die(false)
				await seconds(0.3)
			for k in 4:
				var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 4.0)
				player.place_at(animal.global_position - way * 1.6 + Vector3.UP * 0.1, 0.0)
				player.camera_rig.yaw = atan2(-way.x, -way.z)
				player.input.move = Vector2(0, -1)
				var closest := INF
				for i in 40:
					await tree.physics_frame
					closest = minf(closest, Vector2(player.global_position.x - animal.global_position.x, player.global_position.z - animal.global_position.z).length())
				player.input.clear()
				check(closest > animal.kind.radius_m * 0.8, "%s, dead %s, is walked around: %.2f" % [id, dead, closest])
		game.wildlife.remove_carcass(animal)
	# A calm deer goes round a workbench and a fire.
	var bench := _station("workbench", Vector3(at.x, game.world.height_at(at.x, at.z), at.z))
	var deer := _summon(&"deer", at + Vector3(3, 0, 0))
	check(deer.around.rounds.size() >= 2, "it knows of the bench: %d" % deer.around.rounds.size())
	var out := game.wildlife.footing.push_out(deer.around, bench.global_position + Vector3(0.1, 0, 0), deer.kind)
	check(out.distance_to(bench.global_position) > 0.6, "and never stands in it")


func _summon(id: StringName, at: Vector3) -> Animal:
	var before := game.wildlife.animals.duplicate()
	game.wildlife.summon(id, at)
	for animal in game.wildlife.animals:
		if animal not in before:
			animal.global_position = Vector3(at.x, game.world.height_at(at.x, at.z), at.z)
			game.wildlife.look_around(animal)
			return animal
	return null


## From a roof onto a chest, a well or a fire: down beside it, not left standing in the air.
func test_whoever_falls_onto_something_slides_off() -> void:
	var at := await _go_to_open_ground()
	for kind: String in ["campfire", "chest", "bed", "workbench", "well", "compost_heap", "rain_barrel", "storage_basket", "drying_rack", "kiln", "storage_jar"]:
		var station := _station(kind, at + Vector3(0.0, 0.0, -1.5))
		if station.state.definition.burns:
			station.state.fuel_minutes = 30.0
			station.state.light()
		for shift: Vector3 in [Vector3.ZERO, Vector3(0.05, 0.0, 0.0), Vector3(0.0, 0.0, 0.12), Vector3(-0.2, 0.0, 0.1)]:
			player.survival.health = 100.0
			player.place_at(station.global_position + shift + Vector3.UP * 3.2, 0.0)
			await seconds(1.6)
			var high := player.global_position.y - game.world.height_at(player.global_position.x, player.global_position.z)
			check(high < 0.2, "%s from %s: %.2f m over the ground" % [kind, shift, high])
			if kind == "campfire":
				check(player.survival.health < 97.0, "%s: flames burn whoever falls into them" % kind)
		game.stations.remove(station)
		await seconds(0.05)


func test_whoever_stands_where_something_is_built_is_not_caught_in_it() -> void:
	var at := await _go_to_open_ground()
	var stuck := PackedStringArray()
	for id: StringName in [&"wall", &"stone_wall", &"doorway", &"half_wall", &"fence", &"stairs", &"foundation", &"window_wall", &"door"]:
		for shift: float in [-0.5, -0.2, 0.0, 0.2, 0.5]:
			for old: Building in game.buildings.buildings.duplicate():
				game.buildings._forget(old)
			var house := Building.new(Vector3(at.x - 1.2, at.y + 0.35, at.z - 1.2 if id != &"foundation" else at.z - 3.6))
			var part := game.buildings.find_part(id)
			if part.layer == BuildingPart.Layer.DOOR:
				Huts.add(house, &"foundation", 0, 0, 0)
				Huts.add(house, &"doorway", 0, 0, 1, 0)
			elif id != &"fence":
				Huts.add(house, &"foundation", 0, 0, 0)
			game.buildings.add(house)
			game.buildings.focus_on(at)
			await seconds(0.05)
			var spot := house.frame * (Vector3(1.2 + shift, 0.05, 2.4 + shift * 0.4) if part.layer != BuildingPart.Layer.FLOOR and id != &"stairs" else Vector3(1.2 + shift, 0.05, 1.2 + (2.4 if id == &"foundation" else 0.0)))
			spot.y = maxf(game.buildings.ground_at(spot + Vector3.UP * 2.0), game.world.height_at(spot.x, spot.z)) + 0.03
			player.place_at(spot, 0.0)
			await seconds(0.1)
			var plan := BuildPlan.new()
			plan.building = house
			var cell := Vector4i(0, 0, 0, 0) if part.layer == BuildingPart.Layer.STAIRS else Vector4i(0, 0, 1, 0)
			plan.placed = PlacedPart.new(part, cell)
			if not house.problem_with(plan.placed).is_empty():
				stuck.append("%s cannot be tested: %s" % [id, house.problem_with(plan.placed)])
				break
			game.buildings.place(plan)
			if id == &"foundation":
				player.builder._lift_things(plan.place().origin)
			await seconds(0.5)
			# Free means: one of eight ways leads at least half a metre off.
			var from := player.global_position
			var best := 0.0
			for way in 8:
				player.place_at(from, 0.0)
				player.camera_rig.yaw = way * TAU / 8.0
				player.input.move = Vector2(0.0, -1.0)
				await seconds(0.4)
				player.input.move = Vector2.ZERO
				best = maxf(best, Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length())
			var under := player.global_position.y < game.world.height_at(player.global_position.x, player.global_position.z) - 0.1
			check(best > 0.5 and not under and from.distance_to(spot) < 2.0, "%s at %.1f: free %.2f m, pushed %.2f m, under the ground %s" % [id, shift, best, from.distance_to(spot), under])
	equal(stuck.size(), 0, str(stuck))
