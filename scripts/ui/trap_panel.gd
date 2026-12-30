class_name TrapPanel
extends PanelContainer
## Tells how good a place is for a trap, and packs the trap up again.

signal closed

var station: Station

var _player: Player
var _stations: StationField
var _traps: TrapKeeper
var _title := WildTheme.heading("")
var _place := WildTheme.label("", 20)
var _advice := WildTheme.label("", 19, WildTheme.MUTED)
var _back: Button


func setup(player: Player, stations: StationField, traps: TrapKeeper) -> void:
	_player = player
	_stations = stations
	_traps = traps
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 400
	add_child(column)
	column.add_child(_title)
	for text: Label in [_place, _advice]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 400
		column.add_child(text)
	column.add_child(WildTheme.button("Pack up", func() -> void:
		if _stations.pack_up(station, _player):
			closed.emit()))
	_back = WildTheme.button("Leave it", func() -> void: closed.emit())
	column.add_child(_back)


func open(shown: Station) -> void:
	station = shown
	visible = true
	_title.text = station.state.definition.display_name
	var outlook := _traps.outlook(station)
	_place.text = outlook[0]
	_place.add_theme_color_override("font_color", WildTheme.shown(WildTheme.TEXT if outlook[1] else WildTheme.EMBER))
	_advice.text = "Nothing is caught yet. %s stay away while you are near, so come back later." % ("Fish" if shown.state.definition.needs_water else "Animals")
	_back.grab_focus()
