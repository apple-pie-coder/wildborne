class_name CraftingQueue
extends RefCounted
## Work that takes time, one job after the other. Ingredients leave the pack when a job
## is added and come back when it is cancelled, so nothing is ever doubled or lost.

signal changed
signal finished(recipe: RecipeDefinition)
signal tool_broke(item: ItemDefinition)

const JOB_LIMIT := 10
const MOST_AT_ONCE := 50

## Whether everything can be made from nothing, without tools. See Cheats.
static var is_free: bool = false
## Whether work takes no time.
static var is_instant: bool = false


class Job:
	extends RefCounted
	var recipe: RecipeDefinition
	## How many are still to be made, the one in work included.
	var count: int
	## What was really paid for each. A recipe may change between versions.
	var paid: Dictionary[StringName, int]
	## Waits for parts that are made before it, and is paid when its turn comes.
	var is_owed: bool = false
	## In-game minutes of work already done on the current one.
	var progress: float = 0.0

	func fraction() -> float:
		return clampf(progress / recipe.minutes, 0.0, 1.0)


var jobs: Array[Job] = []
## Why the first job stands still, or empty.
var waiting_for: String = ""
## How quick the work goes.
var pace: float = 1.0
## Empty for stations, where everything on the list may be made.
var knowledge: Knowledge

var _book: RecipeBook


func _init(book: RecipeBook) -> void:
	_book = book


## Empty when it can be made, otherwise what is missing.
func problem_with(recipe: RecipeDefinition, count: int, from: Inventory) -> String:
	if recipe == null or count < 1 or count > MOST_AT_ONCE:
		return "That cannot be made"
	if knowledge != null and not knowledge.knows(recipe):
		return "You do not know how to make that yet"
	if jobs.size() >= JOB_LIMIT:
		return "Too many jobs are waiting already"
	if is_free:
		return ""
	for id in recipe.ingredients:
		if from.count_of(id) < recipe.ingredients[id] * count:
			return "You need more %s" % _book.catalogue.find(id).display_name.to_lower()
	if recipe.tool != &"" and from.find_tool(recipe.tool) == Inventory.NO_SLOT:
		return "You need " + ItemDefinition.a_tool(recipe.tool)
	return ""


## How many could be made with what is there.
func possible(recipe: RecipeDefinition, from: Inventory) -> int:
	var most := MOST_AT_ONCE
	if is_free:
		return most
	for id in recipe.ingredients:
		@warning_ignore("integer_division")
		most = mini(most, from.count_of(id) / recipe.ingredients[id])
	return most


func add(recipe: RecipeDefinition, count: int, from: Inventory) -> String:
	var problem := problem_with(recipe, count, from)
	if not problem.is_empty():
		return problem
	var job := Job.new()
	job.recipe = recipe
	job.count = count
	_pay(job, from)
	jobs.append(job)
	changed.emit()
	return ""


## Makes something with all its parts, the parts first. What can be paid now is paid now, the
## rest when its turn comes, out of what was made until then.
func add_plan(plan: CraftingPlan, from: Inventory) -> String:
	if not plan.is_possible():
		return "You need more %s" % _book.catalogue.find(plan.missing.keys()[0]).display_name.to_lower() if plan.missing_tool == &"" else "You need " + ItemDefinition.a_tool(plan.missing_tool)
	if knowledge != null and not plan.steps.all(func(step: Dictionary) -> bool: return knowledge.knows(step["recipe"])):
		return "You do not know how to make that yet"
	if jobs.size() + plan.steps.size() > JOB_LIMIT:
		return "Too many jobs are waiting already"
	for step in plan.steps:
		var job := Job.new()
		job.recipe = step["recipe"]
		job.count = step["count"]
		job.is_owed = true
		jobs.append(job)
	for job in jobs:
		if job.is_owed and _lack_of(job, from) == &"":
			_pay(job, from)
	changed.emit()
	return ""


## What jobs that are not paid yet will take, less what the work itself still makes.
func reserved() -> Dictionary[StringName, int]:
	var sum: Dictionary[StringName, int] = {}
	for job in jobs:
		if job.is_owed:
			for id in job.recipe.ingredients:
				sum[id] = sum.get(id, 0) + job.recipe.ingredients[id] * job.count
	for job in jobs:
		for id in job.recipe.results:
			if sum.has(id):
				sum[id] = maxi(sum[id] - job.recipe.results[id] * job.count, 0)
	return sum


func _lack_of(job: Job, from: Inventory) -> StringName:
	if is_free:
		return &""
	for id in job.recipe.ingredients:
		if from.count_of(id) < job.recipe.ingredients[id] * job.count:
			return id
	return &""


func _pay(job: Job, from: Inventory) -> void:
	job.is_owed = false
	if is_free:
		# What cost nothing gives nothing back.
		job.paid = {}
		return
	for id in job.recipe.ingredients:
		from.remove(id, job.recipe.ingredients[id] * job.count)
	job.paid = job.recipe.ingredients.duplicate()


## Ends a job and hands back everything that was not used up.
func cancel(index: int) -> Array[ItemStack]:
	if index < 0 or index >= jobs.size():
		return []
	var job := jobs[index]
	jobs.remove_at(index)
	waiting_for = ""
	# What was only waiting for this goes too. Nothing was paid for it yet.
	var gone: Array[Job] = [job]
	while not gone.is_empty():
		var part: StringName = gone.pop_back().recipe.main_result()
		for other: Job in jobs.duplicate():
			if other.is_owed and other.recipe.ingredients.has(part):
				jobs.erase(other)
				gone.append(other)
	changed.emit()
	return _stacks_of(job.paid, job.count) if not job.is_owed else ([] as Array[ItemStack])


## Works for a while. Results go into one inventory, tools come from another.
func advance(minutes: float, into: Inventory, tools: Inventory) -> void:
	if minutes <= 0.0:
		return
	var left := INF if is_instant else minutes * pace
	while left > 0.0 and not jobs.is_empty():
		var job := jobs[0]
		if job.is_owed:
			var lack := _lack_of(job, tools)
			if lack != &"":
				_wait("Needs more " + _book.catalogue.find(lack).display_name.to_lower())
				return
			_pay(job, tools)
		var tool_slot := Inventory.NO_SLOT
		if job.recipe.tool != &"" and not is_free:
			tool_slot = tools.find_tool(job.recipe.tool)
			if tool_slot == Inventory.NO_SLOT:
				_wait("Needs " + ItemDefinition.a_tool(job.recipe.tool))
				return
		var step := minf(left, maxf(job.recipe.minutes - job.progress, 0.0))
		job.progress += step
		left -= step
		if job.progress < job.recipe.minutes - 0.0001:
			_wait("")
			return
		var results := _book.resolve(job.recipe.results)
		if not into.has_room_for(results):
			_wait("No room for it")
			return
		for item in results:
			into.add(item, results[item])
		if tool_slot != Inventory.NO_SLOT:
			var tool_item := tools.stack_at(tool_slot).item
			if tools.wear_tool(tool_slot, job.recipe.tool_wear):
				tool_broke.emit(tool_item)
		job.progress = 0.0
		job.count -= 1
		if job.count <= 0:
			jobs.remove_at(0)
		waiting_for = ""
		finished.emit(job.recipe)
		changed.emit()


func to_data() -> Array:
	return jobs.map(func(job: Job) -> Dictionary:
		var paid := {}
		for id in job.paid:
			paid[String(id)] = job.paid[id]
		return {"recipe": String(job.recipe.id), "count": job.count, "progress": job.progress, "paid": paid, "owed": job.is_owed})


## Returns what was paid for jobs that no longer exist, so the player gets it back.
func load_data(data: Variant) -> Array[ItemStack]:
	jobs.clear()
	waiting_for = ""
	var returned: Array[ItemStack] = []
	if data is Array:
		for entry: Variant in data:
			if not entry is Dictionary or not entry.get("paid") is Dictionary:
				continue
			var paid: Dictionary[StringName, int] = {}
			for id: Variant in entry["paid"]:
				paid[StringName(str(id))] = maxi(int(entry["paid"][id]), 0)
			var count := clampi(int(entry.get("count", 0)), 0, MOST_AT_ONCE)
			var recipe := _book.find(StringName(str(entry.get("recipe", ""))))
			if recipe == null:
				returned.append_array(_stacks_of(paid, count))
			elif count > 0:
				var job := Job.new()
				job.recipe = recipe
				job.count = count
				job.paid = paid
				job.is_owed = entry.get("owed") == true
				job.progress = clampf(float(entry.get("progress", 0.0)), 0.0, recipe.minutes)
				jobs.append(job)
	changed.emit()
	return returned


func _wait(reason: String) -> void:
	if waiting_for != reason:
		waiting_for = reason
		changed.emit()


func _stacks_of(parts: Dictionary[StringName, int], times: int) -> Array[ItemStack]:
	var stacks: Array[ItemStack] = []
	var items := _book.resolve(parts, times)
	for item in items:
		var left := items[item]
		while left > 0:
			stacks.append(ItemStack.new(item, mini(left, item.max_stack)))
			left -= item.max_stack
	return stacks
