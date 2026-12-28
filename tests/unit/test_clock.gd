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


func test_every_hour_is_announced_even_after_a_jump() -> void:
	var heard: Array = []
	clock.hour_passed.connect(func(day: int, hour: int) -> void: heard.append([day, hour]))
	clock.advance_minutes(17.0 * 60.0)
	equal(heard.size(), 17, "hours")
	equal(heard[-1], [2, 1], "after midnight")
	clock.advance_minutes(-50.0)
	equal(heard.size(), 17, "time never runs backwards")
