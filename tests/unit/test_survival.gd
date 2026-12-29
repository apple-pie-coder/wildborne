extends TestCase

var rules := SurvivalRules.new()
var body := SurvivalState.new(rules)


func test_needs_fall_over_time() -> void:
	body.advance_needs(10.0)
	near(body.hunger, 100.0 - rules.hunger_loss_per_hour * 10.0, "hunger")
	near(body.thirst, 100.0 - rules.thirst_loss_per_hour * 10.0, "thirst")


func test_step_size_does_not_change_the_result() -> void:
	var other := SurvivalState.new(rules)
	body.advance_needs(30.0)
	for i in 300:
		other.advance_needs(0.1)
	near(body.hunger, other.hunger, "hunger", 0.01)
	near(body.health, other.health, "health", 1.5)


func test_effort_costs_food_and_water() -> void:
	var runner := SurvivalState.new(rules)
	body.advance_needs(1.0)
	runner.advance_needs(1.0, SurvivalState.Exertion.SPRINTING)
	check(runner.hunger < body.hunger and runner.thirst < body.thirst, "sprinting burns more")


func test_thirst_kills_once_and_names_the_cause() -> void:
	var causes: Array[String] = []
	body.died.connect(func(cause: String) -> void: causes.append(cause))
	body.advance_needs(500.0)
	check(body.is_dead, "dead")
	equal(causes, ["You died of thirst"] as Array[String], "reported once")
	body.drink(50.0)
	equal(body.thirst, 0.0, "the dead do not drink")


func test_healing_needs_food_and_water() -> void:
	body.damage(40.0, "test")
	body.advance_needs(2.0)
	near(body.health, 60.0 + rules.healing_per_hour * 2.0, "heals when fed")
	body.hunger = 10.0
	var before := body.health
	body.advance_needs(1.0)
	near(body.health, before, "no healing when hungry")


func test_stamina_drains_exhausts_and_recovers() -> void:
	body.advance_stamina(100.0, SurvivalState.Exertion.SPRINTING)
	equal(body.stamina, 0.0, "drained")
	check(body.is_exhausted and not body.can_sprint(), "exhausted")
	check(not body.spend_stamina(1.0), "too tired to swing")
	body.advance_stamina(rules.stamina_recovery_delay, SurvivalState.Exertion.RESTING)
	near(body.stamina, 0.0, "waits first")
	body.advance_stamina(1.0, SurvivalState.Exertion.RESTING)
	check(body.stamina > 0.0 and body.is_exhausted, "recovering but still exhausted")
	body.advance_stamina(20.0, SurvivalState.Exertion.WALKING)
	check(body.can_sprint(), "recovered")
	near(body.stamina, 100.0, "full")


func test_low_needs_weaken_stamina() -> void:
	body.thirst = 0.0
	near(body.stamina_limit(), 40.0, "limit when parched")
	body.advance_stamina(60.0, SurvivalState.Exertion.RESTING)
	near(body.stamina, 40.0, "capped")


func test_rest_falls_awake_and_comes_back_asleep() -> void:
	var body := SurvivalState.new(SurvivalRules.new())
	body.advance_needs(16.0)
	check(body.rest > 25.0 and body.rest < 40.0, "tired after a day: %.0f" % body.rest)
	var mat := SurvivalState.new(body.rules)
	mat.rest = body.rest
	mat.comfort = 0.7
	body.advance_needs(5.0, SurvivalState.Exertion.SLEEPING)
	mat.advance_needs(5.0, SurvivalState.Exertion.SLEEPING)
	check(body.rest > 85.0 and mat.rest < body.rest - 10.0, "a bed is better than a mat: %.0f, %.0f" % [body.rest, mat.rest])
	body.rest = 0.0
	check(body.stamina_limit() < 50.0 and not body.is_dead, "worn out, but alive")


func test_swimming_exhausted_drowns() -> void:
	for i in 600:
		body.advance_stamina(0.1, SurvivalState.Exertion.SWIMMING)
	check(body.is_dead, "drowned")
	equal(body.cause_of_death, "You drowned", "cause")


func test_food_is_capped_and_not_wasted() -> void:
	var food := SampleItems.make(&"food")
	food.restores_hunger = 30.0
	check(not body.would_benefit_from(food), "full already")
	body.hunger = 80.0
	check(body.would_benefit_from(food), "useful")
	body.consume(food)
	equal(body.hunger, 100.0, "capped")


func test_fall_damage() -> void:
	equal(rules.fall_damage(rules.safe_fall_speed), 0.0, "a safe landing")
	check(rules.fall_damage(20.0) > 50.0, "a long fall hurts")


func test_loading_rejects_nonsense() -> void:
	body.load_data({"health": 40.0, "hunger": -20.0, "thirst": "x", "stamina": 900.0})
	equal([body.health, body.hunger, body.thirst], [40.0, 0.0, 100.0], "clamped")
	check(body.stamina <= body.stamina_limit(), "stamina within its limit")


func test_bad_water_adds_up_and_passes() -> void:
	var told: Array[int] = []
	body.stomach_changed.connect(func(feeling: SurvivalState.Stomach) -> void: told.append(feeling))
	body.drink(10.0, 14.0)
	equal(body.stomach(), SurvivalState.Stomach.WELL, "one drink does no harm")
	body.drink(10.0, 14.0)
	body.drink(10.0, 14.0)
	equal(body.stomach(), SurvivalState.Stomach.UNEASY, "the third is felt")
	body.advance_needs(24.0)
	equal(body.stomach(), SurvivalState.Stomach.WELL, "a day without cures it")
	for i in 5:
		body.drink(10.0, 14.0)
	check(body.is_ill(), "five in a row make ill")
	near(body.ill_hours, rules.illness_hours, "for its time")
	body.drink(10.0, 90.0)
	near(body.ill_hours, rules.illness_hours, "not longer for drinking on")
	equal(told, [1, 0, 1, 2] as Array[int], "told at every change")
	body.advance_needs(rules.illness_hours + 0.1)
	equal(body.stomach(), SurvivalState.Stomach.WELL, "and over")
	check(not body.is_dead and body.health > 90.0, "nobody dies of it alone")


func test_illness_weakens_and_a_remedy_shortens_it() -> void:
	var ill := SurvivalState.new(rules)
	ill.upset(100.0)
	near(ill.stamina_limit(), body.stamina_limit() * SurvivalState.ILL_STAMINA, "less strength")
	for one: SurvivalState in [ill, body]:
		one.damage(40.0, "test")
		one.advance_needs(2.0)
	check(ill.thirst < body.thirst and ill.hunger < body.hunger, "needs more")
	near(ill.health, 60.0, "does not heal")
	var tea := ItemDefinition.new()
	tea.settles_hours = 4.0
	check(ill.would_benefit_from(tea) and not body.would_benefit_from(tea), "a remedy only for the ill")
	ill.consume(tea)
	near(ill.ill_hours, rules.illness_hours - 6.0, "two hours passed, four spared")
	var again := SurvivalState.new(rules)
	again.load_data(JSON.parse_string(JSON.stringify(ill.to_data())))
	near(again.ill_hours, ill.ill_hours, "kept in the save", 0.01)
	var old := SurvivalState.new(rules)
	old.load_data({"health": 80.0})
	equal([old.taint, old.ill_hours], [0.0, 0.0], "older saves know nothing of it")


func test_river_water_is_safe_for_as_long_as_one_drinks_what_one_needs() -> void:
	for hour in 24 * 30:
		body.hunger = 80.0
		body.advance_needs(1.0, SurvivalState.Exertion.WALKING)
		if body.thirst < 70.0:
			body.drink(PlayerActions.DRINK_AMOUNT, PlayerActions.RIVER_TAINT)
		if body.is_ill():
			break
	check(not body.is_ill(), "a month at the river")


func test_a_bite_bleeds_until_it_is_bandaged_and_turns_bad_when_it_is_not() -> void:
	body.be_bitten(12.0, "test")
	equal(body.injuries.size(), 1, "one wound")
	body.be_bitten(12.0, "test")
	equal(body.injuries.size(), 1, "the same again is not a second one")
	var health := body.health
	body.advance_needs(2.0)
	near(body.health, health - 5.0, "bleeds and does not heal", 0.1)
	var bandage := ItemDefinition.new()
	bandage.treats = 1
	var careful := SurvivalState.new(rules)
	careful.load_data(JSON.parse_string(JSON.stringify(body.to_data())))
	equal(careful.injuries.size(), 1, "kept in the save")
	check(careful.would_benefit_from(bandage), "a bandage helps")
	careful.consume(bandage)
	check(careful.injuries[0].is_treated and not careful.is_bleeding() and not careful.would_benefit_from(bandage), "once")
	careful.advance_needs(Injury.HEALS_IN[Injury.Kind.WOUND].y + 0.1)
	equal(careful.injuries.size(), 0, "healed")
	body.advance_needs(Injury.TURNS_BAD_AFTER)
	equal(body.injuries[0].kind, Injury.Kind.INFECTION, "an open wound turns bad")
	check(not body.would_benefit_from(bandage), "and a bandage is not enough any more")
	var poultice := ItemDefinition.new()
	poultice.treats = 3
	body.consume(poultice)
	check(body.injuries[0].is_treated, "a poultice is")


func test_an_untreated_infection_can_be_survived() -> void:
	body.hurt(Injury.Kind.WOUND)
	for hour in 40:
		body.hunger = 80.0
		body.thirst = 80.0
		body.advance_needs(1.0)
	check(not body.is_dead and body.injuries.is_empty(), "over by itself, with %d health" % roundi(body.health))


func test_a_hard_landing_sprains_and_a_splint_helps() -> void:
	body.fall(rules.safe_fall_speed + 0.5)
	equal(body.foot_pace(), 1.0, "a small fall does nothing")
	body.fall(rules.safe_fall_speed + 2.0)
	check(body.foot_pace() < 0.75 and not body.can_sprint(), "limping")
	var splint := ItemDefinition.new()
	splint.treats = 4
	body.consume(splint)
	check(body.foot_pace() > 0.8, "better with a splint")
	body.advance_needs(Injury.HEALS_IN[Injury.Kind.SPRAIN].y + 0.1)
	equal([body.foot_pace(), body.can_sprint()], [1.0, true], "as good as new")


func test_mixed_food_heals_faster_than_one_kind() -> void:
	var picky := SurvivalState.new(rules)
	for one: SurvivalState in [body, picky]:
		one.damage(60.0, "test")
	var meals: Array[ItemDefinition] = []
	for kind in SurvivalState.FOOD_KINDS:
		var meal := ItemDefinition.new()
		meal.restores_hunger = 15.0
		meal.food_kinds = 1 << kind
		meals.append(meal)
	for hour in 96:
		for one: SurvivalState in [body, picky]:
			one.hunger = 80.0
			one.thirst = 80.0
			one.advance_needs(1.0)
		if hour % 4 == 0:
			body.consume(meals[hour / 4 % 4])
			picky.consume(meals[0])
			if hour == 0:
				body.health = 10.0
				picky.health = 10.0
		if hour == 90:
			equal([body.diet(), picky.diet()], [SurvivalState.Diet.RICH, SurvivalState.Diet.POOR], "one eats everything, one only meat")
	body.health = 10.0
	picky.health = 10.0
	body.advance_needs(5.0)
	picky.advance_needs(5.0)
	check(body.health - 10.0 > (picky.health - 10.0) * 2.0, "%.1f against %.1f" % [body.health - 10.0, picky.health - 10.0])
