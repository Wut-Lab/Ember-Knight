extends "res://scripts/game/events/road_event.gd"
## Base for the friendly events: a pair, once per run each, either order.
## Each must work alone; the one met second can use partner_met() and the
## flags the first left behind (Run.friend_flags, saved with the run).

var id := ""        ## this event's id (a key of RunScreen.FRIENDLY)
var partner := ""   ## the other event in the pair


## The partner event already happened this run (this one is second).
func partner_met() -> bool:
	return partner in Run.friends_met


## Something the partner (or this event) left behind, e.g. "took_the_thing".
func flag(key: String, default = null):
	return Run.friend_flags.get(key, default)


func set_flag(key: String, value = true) -> void:
	Run.friend_flags[key] = value
