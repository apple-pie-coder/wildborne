class_name JournalPage
extends Resource
## A page somebody wrote. Pages of one kind of place are found in their order, whichever of
## these places one comes to first, so none of them can be missed.

const FOLDER := "res://data/pages"

@export var id: StringName
@export var title: String = ""
@export_multiline var text: String = ""
@export var order: int = 0
@export var found_in: Array[StringName] = []
## Ways of making things that it explains.
@export var teaches: Array[StringName] = []
## Kind of place that it leads to. The nearest one comes onto the map.
@export var leads_to: StringName = &""


static func load_all() -> Array[JournalPage]:
	var found: Array[JournalPage] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			found.append(load(FOLDER.path_join(file)) as JournalPage)
	found.sort_custom(func(a: JournalPage, b: JournalPage) -> bool: return a.order < b.order)
	return found
