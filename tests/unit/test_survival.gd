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
