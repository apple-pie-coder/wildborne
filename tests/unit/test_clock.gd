extends TestCase

var clock := WorldClock.new()


func test_starts_in_the_morning_of_day_one() -> void:
	equal(clock.day(), 1, "day")
	equal(clock.clock_text(), "08:00", "time")
	equal(clock.part_of_day(), "Morning", "part of day")


func test_a_full_day_takes_the_configured_time() -> void:
	near(clock.advance(clock.day_length_minutes * 60.0), 24.0, "hours passed")
	equal(clock.day(), 2, "day")
	near(clock.hour(), 8.0, "same hour")


func test_a_day_lasts_two_real_hours_and_life_goes_on_faster() -> void:
	equal(clock.day_length_minutes, 120.0, "locked at two hours")
	clock.advance(60.5)
	near(clock.total_minutes, 8.0 * 60.0 + 12.1, "a real minute is twelve on the clock", 0.01)
	near(clock.lived_minutes(), 8.0 * 60.0 + 60.5, "and an hour for body and plants", 0.01)
	var hours: Array = []
	clock.hour_lived.connect(func(day: int, hour: int, clock_hour: int) -> void: hours.append([day, hour, clock_hour]))
	clock.advance_minutes(120.0)
	near(clock.lived_minutes() - clock.total_minutes, 48.4, "asleep both pass alike", 0.01)
	equal(hours, [[1, 10, 9], [1, 11, 10]], "each lived hour knows its hour of the day")
	clock.advance_lived(100.0)
	near(clock.lived_minutes() - clock.total_minutes, 128.4, "a walk of 100 minutes takes 20 on the clock", 0.01)


func test_every_hour_is_announced_even_after_a_jump() -> void:
	var heard: Array = []
	clock.hour_passed.connect(func(day: int, hour: int) -> void: heard.append([day, hour]))
	clock.advance_minutes(17.0 * 60.0)
	equal(heard.size(), 17, "hours")
	equal(heard[-1], [2, 1], "after midnight")
	clock.advance_minutes(-50.0)
	equal(heard.size(), 17, "time never runs backwards")
