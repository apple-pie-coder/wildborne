extends TestCase
## Music that follows place, hour and danger, and rooms that sound like rooms.

var music: Music


func before_each() -> void:
	music = Music.new()
	tree.root.add_child(music)
	music.set_process(false)


func after_each() -> void:
	music.queue_free()
	Sounds.set_space(0.0, 0.0)
	await tree.process_frame


func _go(seconds: float) -> void:
	for i in int(seconds * 10.0):
		music._process(0.1)


func test_every_hour_and_place_has_its_piece() -> void:
	for case: Array in [[12.0, &"forest", false, 0.0, &"forest"], [12.0, &"grassland", true, 0.0, &"shore"], [10.0, &"mountains", false, 0.0, &"heights"], [10.0, &"snow", true, 0.0, &"heights"],
			[18.8, &"forest", true, 0.0, &"evening"], [1.0, &"snow", false, 0.0, &"night"], [23.0, &"", false, 0.0, &"night"], [12.0, &"forest", false, 0.9, &"cave"], [2.0, &"forest", false, 0.9, &"cave"]]:
		equal(Music.fitting(case[0], case[1], case[2], case[3]), case[4], "%s" % [case])
	for piece in Music.PIECES + ([&"danger_low", &"danger_high"] as Array[StringName]):
		var stream := load("%s/%s.ogg" % [Music.FOLDER, piece]) as AudioStreamOggVorbis
		check(stream != null and stream.get_length() > 15.0, "%s can be played" % piece)
	near(music._low.stream.get_length(), music._high.stream.get_length(), "both danger parts go round together", 0.002)


func test_there_is_more_silence_than_music() -> void:
	_go(5.0)
	equal(music.playing, &"", "nature comes first")
	_go(12.0)
	equal(music.playing, &"forest", "then a piece")
	music._on_finished()
	_go(Music.PAUSE.x - 3.0)
	equal(music.playing, &"", "a long pause after it")
	_go(Music.PAUSE.y - Music.PAUSE.x + 5.0)
	equal(music.playing, &"forest", "and another")


func test_a_cave_cuts_the_day_short() -> void:
	music.play(&"forest")
	music.is_by_water = true
	_go(4.0)
	equal(music.playing, &"forest", "walking to the shore changes nothing at once")
	near(music._piece.volume_db, 0.0, "at full strength")
	music.depth = 1.0
	_go(1.0)
	check(music._piece.volume_db < -1.0 and music.playing == &"forest", "it goes slowly")
	_go(16.0)
	equal(music.playing, &"cave", "the cave has its own")


func test_the_sun_brings_a_short_greeting() -> void:
	music.hour = 5.0
	music._pause = 500.0
	_go(1.0)
	equal(music.playing, &"", "still night")
	music.hour = 6.1
	_go(0.3)
	equal(music.playing, &"dawn", "the sun is up")
	music._on_finished()
	_go(1.0)
	equal(music.playing, &"", "once a day")


func test_drums_come_with_a_hunter_and_leave_after_it() -> void:
	music.play(&"forest")
	music.threat = 0.5
	_go(3.0)
	check(music.is_alarmed and music._low.volume_db > -3.0, "drums: %.1f dB" % music._low.volume_db)
	check(music._high.volume_db <= -55.0, "no strings yet")
	music.threat = 1.0
	_go(3.0)
	check(music._high.volume_db > -4.0, "strings when it attacks: %.1f dB" % music._high.volume_db)
	_go(10.0)
	equal(music.playing, &"", "the calm piece has gone")
	music.threat = 0.0
	_go(5.0)
	check(music.is_alarmed, "it does not stop the moment the wolf is out of sight")
	_go(Music.RELIEF_SECONDS + 4.0)
	check(not music.is_alarmed and not music._low.playing, "quiet again")
	equal(music.playing, &"", "and quiet for a while")


func test_sleep_and_death_are_silent() -> void:
	music.play(&"evening")
	music.is_hushed = true
	music.threat = 1.0
	_go(15.0)
	equal([music.playing, music.is_alarmed], [&"", false], "nothing plays")


func test_walls_keep_the_outside_out() -> void:
	var outside := AudioServer.get_bus_index(&"Outside")
	equal(AudioServer.get_bus_send(outside), &"Ambience", "one volume for all of nature")
	check(not AudioServer.is_bus_effect_enabled(outside, 0), "nothing in the way in the open")
	Sounds.set_space(0.0, 1.0)
	check(AudioServer.is_bus_effect_enabled(outside, 0), "muffled in a room")
	near((AudioServer.get_bus_effect(outside, 0) as AudioEffectLowPassFilter).cutoff_hz, Sounds.BEHIND_WALLS, "only low tones come in", 1.0)
	var effects := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Effects"), 0) as AudioEffectReverb
	var small := effects.room_size
	Sounds.set_space(1.0, 0.0)
	check(effects.room_size > small * 2.0, "a cave is larger than a room")
	for sound: StringName in [&"room_loop", &"creak"]:
		check(Sounds.has_sound(sound), "%s is there" % sound)
