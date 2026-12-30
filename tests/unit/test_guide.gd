extends TestCase
## The guide may only speak of things that exist.

const WORDS: PackedStringArray = ["did", "has", "can", "stands", "built", "lit", "sound_room"]


func test_every_step_names_real_things() -> void:
	var catalogue := Session.catalogue
	var ids: Dictionary[StringName, bool] = {}
	var stations := StationField.load_definitions().map(func(one: StationDefinition) -> StringName: return one.id)
	for chapter in GuideBook.CHAPTERS:
		for step: Dictionary in chapter["steps"]:
			check(not ids.has(step["id"]), "%s is there once" % step["id"])
			ids[step["id"]] = true
			check(not (step["done"] as Array).is_empty() and not (step["title"] as String).is_empty() and not (step["how"] as String).is_empty(), "%s is complete" % step["id"])
			for pad in 2:
				for cap in ControlsPanel.caps(step["pad"] if pad == 1 else step["keys"], pad == 1):
					check(not cap.is_empty() and cap != "?" and cap != "Pad", "%s has a key: %s" % [step["id"], cap])
			for word: String in step["done"]:
				var parts := word.split(":")
				check(parts[0] in WORDS, "%s is known" % word)
				if parts[0] == "has" or (parts[0] == "did" and parts.size() > 2 and parts[1] in ["made", "got"]):
					check(catalogue.has(StringName(parts[1] if parts[0] == "has" else parts[2])), "%s names an item" % word)
				if parts[0] == "stands" or (parts[0] == "did" and parts.size() > 2 and parts[1] == "placed"):
					check(StringName(parts[-1]) in stations, "%s names a station" % word)
			if step.has("make"):
				check(Session.recipes.all().any(func(recipe: RecipeDefinition) -> bool: return recipe.main_result() == step["make"]), "%s can be made" % step["make"])
			for id: StringName in step.get("need", {}):
				check(catalogue.has(id), "%s is an item" % id)
			for id: StringName in step.get("parts", {}):
				check(ResourceLoader.exists("res://data/building/%s.tres" % id), "%s is a part" % id)
			var seek: String = step.get("seek", "")
			if seek.begins_with("station:"):
				check(StringName(seek.trim_prefix("station:")) in stations, "%s is a station" % seek)
			elif seek.begins_with("place:"):
				for kind in seek.trim_prefix("place:").split(","):
					check(ResourceLoader.exists("res://data/places/%s.tres" % kind), "%s is a place" % kind)
			elif seek.begins_with("animal:"):
				for kind in seek.trim_prefix("animal:").split(","):
					check(ResourceLoader.exists("res://data/species/%s.tres" % kind), "%s is an animal" % kind)
			elif not seek.is_empty() and seek not in ["water", "resource", "find:chest", "find:page"]:
				check(ResourceLoader.exists("res://data/resources/%s.tres" % seek), "%s grows somewhere" % seek)


func test_sources_really_give_the_item() -> void:
	for id in GuideBook.SOURCES:
		for kind: StringName in GuideBook.SOURCES[id]:
			if kind == &"water":
				continue
			var definition := load("res://data/resources/%s.tres" % kind) as ResourceDefinition
			check(definition.yields.any(func(given: HarvestYield) -> bool: return given.item.id == id or given.item.counts_as == id), "%s gives %s" % [kind, id])
