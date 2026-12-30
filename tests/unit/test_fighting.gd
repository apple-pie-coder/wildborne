extends TestCase
## How animals go for a person, step by step, and what stops them. No world needed.

const Step := Assault.Step
const FRAME := 1.0 / 60.0

var boar: SpeciesDefinition
var wolf: SpeciesDefinition


func before_each() -> void:
	for kind in Habitat.load_species():
		if kind.id == &"boar":
			boar = kind
		elif kind.id == &"wolf":
			wolf = kind


func after_each() -> void:
	InputActions.reset()


func _sight(gap: float, aside: float = 0.0) -> Assault.Sight:
	var sight := Assault.Sight.new()
	sight.gap = gap
	sight.along = gap
	sight.aside = aside
	return sight


## Runs until the step changes, or the seconds are over. Returns how long that took.
func _until(assault: Assault, step: Assault.Step, kind: SpeciesDefinition, sight: Assault.Sight, moved: float = 0.0, limit: float = 6.0) -> float:
	var spent := 0.0
	while spent < limit and assault.step != step:
		assault.advance(FRAME, kind, sight, moved)
		sight.along -= moved
		spent += FRAME
	return spent


func test_everything_warns_before_it_comes() -> void:
	for kind: SpeciesDefinition in [boar, wolf]:
		var assault := Assault.new()
		var sight := _sight(kind.rush_from_m - 0.2, 3.0)
		assault.advance(FRAME, kind, sight)
		equal(assault.step, Step.WARN, "%s shows what is coming" % kind.id)
		near(_until(assault, Step.RUSH, kind, sight), kind.warn_seconds, "%s takes its time over it" % kind.id, 0.04)
		check(kind.warn_seconds >= 0.35, "long enough to see it")
		near(assault.length, sight.gap + kind.rush_past_m, "it goes past where the person stood", 0.01)
		_until(assault, Step.REST, kind, sight, 0.12)
		equal(assault.step, Step.REST, "%s runs out" % kind.id)
		near(_until(assault, Step.NEAR, kind, sight), kind.rest_seconds, "and gets its breath back", 0.04)


func test_a_person_beside_the_line_is_passed_by() -> void:
	for kind: SpeciesDefinition in [boar, wolf]:
		check(Assault.touches(kind, _sight(0.9)), "%s meets whoever stands still" % kind.id)
		check(not Assault.touches(kind, _sight(0.9, 1.1)), "but not whoever stepped aside")
		check(not Assault.touches(kind, _sight(2.5)), "nor before it is there")
		var up := _sight(0.9)
		up.above = 1.6
		check(not Assault.touches(kind, up), "nor whoever stands on a rock")
		check(PlayerGuard.DODGE_LENGTH > (kind.radius_m + Assault.PERSON_WIDTH) * 2.0, "one step is enough to get clear")


func test_only_the_one_whose_turn_it_is_comes() -> void:
	var assault := Assault.new()
	var sight := _sight(2.8)
	sight.has_turn = false
	for i in 300:
		assault.advance(FRAME, wolf, sight)
		check(assault.step == Step.CIRCLE, "it goes round and waits") if i % 60 == 0 else null
	sight.has_turn = true
	_until(assault, Step.WARN, wolf, sight, 0.0, 0.1)
	equal(assault.step, Step.WARN, "then it is its turn")


func test_nobody_is_warned_through_a_wall_or_up_a_rock() -> void:
	var assault := Assault.new()
	var sight := _sight(2.0)
	sight.is_barred = true
	_until(assault, Step.WARN, wolf, sight, 0.0, 1.0)
	equal(assault.step, Step.NEAR, "a wall is between them")
	sight.is_barred = false
	sight.above = 2.0
	_until(assault, Step.WARN, wolf, sight, 0.0, 1.0)
	equal(assault.step, Step.NEAR, "out of its reach")


func test_a_hard_blow_interrupts_but_not_for_ever() -> void:
	var assault := Assault.new()
	var sight := _sight(2.0, 3.0)
	_until(assault, Step.WARN, wolf, sight)
	check(assault.reel(wolf.reels_for), "it is thrown off balance")
	check(not assault.reel(wolf.reels_for), "the next blow does not do the same")
	var spent := _until(assault, Step.NEAR, wolf, sight)
	near(spent, wolf.reels_for + wolf.rest_seconds, "then it comes round", 0.06)
	_until(assault, Step.REEL, wolf, _sight(30.0), 0.0, Assault.STEADY_FOR)
	check(assault.reel(wolf.reels_for), "but not for good")


func test_running_into_something_solid_stuns() -> void:
	var assault := Assault.new()
	var sight := _sight(6.0)
	_until(assault, Step.RUSH, boar, sight)
	assault.advance(FRAME, boar, sight, 0.0, true)
	equal(assault.step, Step.REEL, "its head meets a tree")
	near(_until(assault, Step.REST, boar, sight), Assault.STUNNED_FOR, "that takes a while", 0.04)


func test_a_guard_stops_what_comes_from_ahead() -> void:
	var held := 1.0
	equal(PlayerGuard.answer_to(true, held, false, 0.0, true), Bite.Answer.BLOCKED, "from ahead")
	equal(PlayerGuard.answer_to(true, held, false, 1.0, true), Bite.Answer.BLOCKED, "and from a little to the side")
	equal(PlayerGuard.answer_to(true, held, false, 1.5, true), Bite.Answer.MET, "not from the side")
	equal(PlayerGuard.answer_to(true, held, false, PI, true), Bite.Answer.MET, "nor from behind")
	equal(PlayerGuard.answer_to(false, held, false, 0.0, true), Bite.Answer.MET, "nor when nothing is raised")
	equal(PlayerGuard.answer_to(true, held, false, 0.0, false), Bite.Answer.BROKEN, "without breath it does not hold")
	equal(PlayerGuard.answer_to(true, 0.1, true, 0.0, false), Bite.Answer.TURNED, "raised at the last moment it turns the attack")
	equal(PlayerGuard.answer_to(true, 0.1, false, 0.0, true), Bite.Answer.BLOCKED, "pressing again and again does not")
	equal(PlayerGuard.answer_to(true, 0.1, true, 2.0, true), Bite.Answer.MET, "nor does it behind one's back")


func test_what_is_worn_keeps_teeth_off() -> void:
	var pack := Inventory.new(12)
	var worn := Equipment.new()
	near(worn.harm_share(), 1.0, "nothing worn, nothing kept off")
	for id: StringName in [&"bone_vest", &"tusk_helmet", &"leather_boots", &"leather_gloves", &"hide_shield"]:
		pack.add(Session.catalogue.find(id), 1)
		var before := worn.harm_share()
		check(worn.put_on(pack, 0), "%s goes on" % id)
		check(worn.harm_share() < before or id == &"hide_shield", "%s helps" % id)
	check(worn.harm_share() >= Equipment.LEAST_HARM and worn.harm_share() < 0.6, "all of it together keeps off a good part (%.2f)" % worn.harm_share())
	equal(worn.worn_at(ItemDefinition.WearSlot.ARM).item.id, &"hide_shield", "the shield is on the arm")
	var again := Equipment.new()
	equal(again.load_data(worn.to_data(), Session.catalogue).size(), 0, "a save brings all of it back")
	equal(again.worn_at(ItemDefinition.WearSlot.ARM).item.id, &"hide_shield", "the shield too")
	var uses := Session.catalogue.find(&"hide_shield").max_durability
	for i in uses - 1:
		check(not again.wear(ItemDefinition.WearSlot.ARM, 1), "holds")
	check(again.wear(ItemDefinition.WearSlot.ARM, 1), "until it breaks")
	check(again.worn_at(ItemDefinition.WearSlot.ARM) == null, "and is gone")
	check(not again.wear(ItemDefinition.WearSlot.BODY, 99) and again.worn_at(ItemDefinition.WearSlot.BODY) != null, "clothes do not wear out")


func test_better_things_guard_better() -> void:
	var share := func(id: StringName) -> float: return Session.catalogue.find(id).guard
	check(share.call(&"hide_shield") > share.call(&"copper_spear"), "a shield most of all")
	check(share.call(&"copper_spear") > share.call(&"spear") and share.call(&"spear") > share.call(&"stone_axe"), "then spears, then tools")
	check(share.call(&"stone_axe") > PlayerGuard.BARE, "anything is better than bare arms")
	for id in Session.catalogue.ids():
		check(Session.catalogue.find(id).guard < 1.0, "%s lets something through" % id)


## Keys of older versions: someone may have put another action where blocking now sits.
func test_the_new_action_does_not_share_a_key() -> void:
	InputActions.register()
	InputActions.adopt({"jump": PackedStringArray(["mouse:2", "pad:0"])})
	equal(InputActions.prompt(&"jump", false), "Right click", "the own key stays")
	check(InputActions.prompt(&"guard", false) != "Right click", "blocking gives way")
	equal(InputActions.prompt(&"guard", false), InputActions.name_of(InputActions.from_text("key:%d" % KEY_SPACE)), "and takes the place that became free")
	equal(InputActions.prompt(&"guard", true), "Left trigger", "on the controller nothing changes")
	InputActions.adopt({"use_item": PackedStringArray(["mouse:1", "axis:4:1"]), "keep_walking": PackedStringArray(["key:84", "axis:5:1"])})
	equal(InputActions.prompt(&"guard", true), "D-pad down", "swapped triggers of an older version")
	var seen: Dictionary[String, StringName] = {}
	for action in InputActions.LABELS:
		for event in InputMap.action_get_events(action):
			var text := InputActions.to_text(event)
			check(not seen.has(text), "%s and %s do not share %s" % [action, seen.get(text, &""), text])
			seen[text] = action
