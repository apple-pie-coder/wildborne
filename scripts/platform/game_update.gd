class_name GameUpdate
extends RefCounted
## One way of bringing the game to a newer version, in two steps. `prepare` gets the new
## version ready beside the running game, `apply` puts it in place. Both block for a while,
## so they belong on a thread.

enum Outcome { CURRENT, READY, OFFLINE, BLOCKED, BROKEN, IMPOSSIBLE }

## What is ready: something that tells it from every other one, its number and its news.
var commit: String = ""
var version: String = ""
var headline: String = ""
## Why the last step went wrong, for the log.
var problem: String = ""
## The same in words for the player, when there is something they can do.
var notice: String = ""
## Where the player gets the new version when the game cannot put it in place itself.
var page: String = ""
## Pause between two looks.
var seconds_between: float = 120.0
## Whether a version that is ready may also be put in place when the player quits.
var applies_on_quit: bool = false
## Set from another thread to give up.
var is_cancelled: bool = false


func is_possible() -> bool:
	return false


func prepare() -> Outcome:
	return Outcome.IMPOSSIBLE


## Returns what went wrong, or nothing.
func apply() -> String:
	return "nothing was prepared"


## What the game has to be started with afterwards.
func words_for_restart() -> PackedStringArray:
	return []
