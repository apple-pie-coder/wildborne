extends HuntTest
## Whole fights, played by simple players: one that only stabs, and one that watches, blocks and
## answers. Skill and equipment have to be worth something, and nobody has to be a hero.

const LONGEST := 50.0

enum Style { STANDS, STABS, WATCHES }


class Outcome:
	var health: float
	var killed: int = 0
	var seconds: float = 0.0
	var is_over: bool = false

	func line() -> String:
		return "health %.0f, %d killed, %.0f s%s" % [health, killed, seconds, "" if is_over else " and still going"]


func _fight(kind: StringName, count: int, style: Style, held: StringName, worn: Array[StringName] = []) -> Outcome:
	await go_to_the_heath()
	player.survival.rules.quiet_days = 0.0
	player.survival.health = 100.0
	player.survival.stamina = 100.0
	player.survival.is_exhausted = false
	player.survival.injuries.clear()
	await take_only(held)
	for place in Equipment.SLOTS:
		player.equipment.take_off(place, player.inventory)
	for id in worn:
		var pack := Inventory.new(1)
		pack.add(Session.catalogue.find(id), 1)
		player.equipment.put_on(pack, 0)
	var herd := life.summon(kind, ahead(7.0), count)
	for animal in herd.members:
		animal.facts.hunger = 1.0
		animal.facts.alarm = 1.0
		animal.hunts_person = true
		animal._enter(AnimalMind.State.ATTACK)
	var outcome := Outcome.new()
	var press := 0.0
	var wait := 0.0
	while outcome.seconds < LONGEST:
		await tree.physics_frame
		outcome.seconds += 1.0 / 60.0
		press -= 1.0 / 60.0
		wait -= 1.0 / 60.0
		# Death ends the game, so the last breath is counted here.
		if player.survival.health < 12.0:
			outcome.is_over = true
			break
		var foes := life.attackers()
		if foes.is_empty():
			outcome.is_over = true
			break
		foes.sort_custom(func(a: Animal, b: Animal) -> bool: return _gap(a) < _gap(b))
		var foe := foes[0]
		var is_coming := foes.any(func(one: Animal) -> bool: return one.assault.is_at_it())
		for one in foes:
			if one.assault.is_at_it():
				foe = one
		var away := foe.global_position - player.global_position
		# People need a moment to turn round.
		player.camera_rig.yaw = rotate_toward(player.camera_rig.yaw, atan2(-away.x, -away.z), 5.0 / 60.0)
		if style == Style.STANDS:
			continue
		if style == Style.WATCHES:
			player.input.guard_held = true
		var opening := _gap(foe) < 2.6 and (style == Style.STABS or not is_coming)
		if opening and wait <= 0.0:
			press = 0.07
			wait = 0.85 if style == Style.STABS else 0.7
		player.input.use_held = press > 0.0
	player.input.clear()
	outcome.health = player.survival.health
	outcome.killed = count - herd.members.size()
	return outcome


func _gap(animal: Animal) -> float:
	return animal.global_position.distance_to(player.global_position)


func _show(name_: String, outcome: Outcome) -> void:
	print("DUEL %s: %s" % [name_, outcome.line()])


func test_a_boar_alone() -> void:
	var stands := await _fight(&"boar", 1, Style.STANDS, &"stick")
	_show("boar, stands still", stands)
	check(stands.health > 0.0 and stands.health < 75.0, "standing still hurts, but a boar only wants to be left alone")
	var stabs := await _fight(&"boar", 1, Style.STABS, &"spear")
	_show("boar, only stabs", stabs)
	var watches := await _fight(&"boar", 1, Style.WATCHES, &"spear")
	_show("boar, blocks with the spear and answers", watches)
	check(watches.is_over and watches.health > stabs.health + 5.0, "watching it pays")


func test_a_pack_against_a_spear() -> void:
	for count: int in [2, 3]:
		var stabs := await _fight(&"wolf", count, Style.STABS, &"spear")
		_show("%d wolves, only stabs" % count, stabs)
		var watches := await _fight(&"wolf", count, Style.WATCHES, &"spear")
		_show("%d wolves, blocks with the spear" % count, watches)
		check(watches.is_over and watches.health > 25.0, "%d wolves can be fought off with a spear" % count)


func test_a_pack_against_a_shield() -> void:
	var worn: Array[StringName] = [&"hide_shield", &"bone_vest", &"tusk_helmet"]
	for count: int in [3, 4]:
		var bare := await _fight(&"wolf", count, Style.STANDS, &"stick")
		_show("%d wolves, stands still" % count, bare)
		check(bare.health < 40.0, "standing still among %d wolves is no idea" % count)
		var watches := await _fight(&"wolf", count, Style.WATCHES, &"spear", worn)
		_show("%d wolves, shield and armour" % count, watches)
		check(watches.is_over and watches.health > 50.0, "whoever is ready drives off %d" % count)
