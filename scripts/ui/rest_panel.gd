class_name RestPanel
extends PanelContainer
## Asks before lying down, and packs the bed up again.

signal sleep_wanted(station: Station)
signal closed

var station: Station

var _player: Player
var _stations: StationField
var _sleeper: Sleeper
var _title := WildTheme.heading("")
var _state := WildTheme.label("", 20, WildTheme.MUTED)
var _problem := WildTheme.label("", 19, WildTheme.EMBER)
var _sleep: Button


func setup(player: Player, stations: StationField, sleeper: Sleeper) -> void:
	_player = player
	_stations = stations
	_sleeper = sleeper
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380
	add_child(column)
	column.add_child(_title)
	column.add_child(_state)
	column.add_child(_problem)
	_sleep = WildTheme.button("", func() -> void: sleep_wanted.emit(station))
	column.add_child(_sleep)
	column.add_child(WildTheme.button("Pack up", func() -> void:
		if _stations.pack_up(station, _player):
			closed.emit()))
	column.add_child(WildTheme.button("Not now", func() -> void: closed.emit()))


func open(shown: Station) -> void:
	station = shown
	visible = true
	_title.text = station.state.definition.display_name
	var rest := _player.survival.rest
	var feeling := "You are wide awake" if rest > 85.0 else ("You could sleep" if rest > 50.0 else ("You are tired" if rest > 25.0 else "You can hardly stand"))
	_state.text = "%s · %d %% rested" % [feeling, roundi(rest)]
	var problem := _sleeper.problem()
	_problem.text = problem
	_problem.visible = not problem.is_empty()
	_sleep.disabled = not problem.is_empty()
	_sleep.text = "Sleep until morning" if _sleeper.is_night() else "Sleep until rested"
	(_sleep if problem.is_empty() else _sleep.get_parent().get_child(-1) as Button).grab_focus()
