class_name Farewell
extends CanvasLayer
## The last thing the game does. The engine prepares drawing for new things on other threads,
## and never ends when it is told to while some of that still waits. That happened when a game
## was closed while running through new land, or restarted for an update. So nothing new is
## drawn any more, what waits is finished, and only then the program ends.

## In milliseconds. Whatever is still busy after that has to stop anyway.
const LONGEST_WAIT := 10000
## What was already begun when the queue is empty gets this long.
const LAST_ONES := 120

static var _is_leaving: bool = false


## Every way out of the game leads through here.
static func quit(tree: SceneTree, code: int = 0) -> void:
	if _is_leaving:
		return
	_is_leaving = true
	var cover := Farewell.new()
	tree.root.add_child(cover)
	await cover.finish_work()
	tree.quit(code)


func _init() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dark := ColorRect.new()
	dark.color = Color("0d110d")
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dark)


## Returns the milliseconds it took.
func finish_work() -> int:
	var tree := get_tree()
	var began := Time.get_ticks_msec()
	tree.paused = true
	tree.root.disable_3d = true
	AudioServer.set_bus_mute(0, true)
	# One task at the end of either queue: when it is done, all before it have had their turn.
	for is_urgent: bool in [false, true]:
		var task := WorkerThreadPool.add_task(func() -> void: pass, is_urgent, "Last one out")
		while not WorkerThreadPool.is_task_completed(task) and Time.get_ticks_msec() - began < LONGEST_WAIT:
			await tree.process_frame
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
	var emptied := Time.get_ticks_msec()
	while Time.get_ticks_msec() - emptied < LAST_ONES:
		await tree.process_frame
	return Time.get_ticks_msec() - began
