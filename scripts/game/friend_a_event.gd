extends "res://scripts/game/friend_event.gd"
## Road event: Friendly Event A (PLACEHOLDER, design to come). Pairs with
## friend_b_event.gd. Must stand alone; gets an extra choice if met second.


func _init() -> void:
	id = "friend_a"
	partner = "friend_b"


func _ready() -> void:
	var intro := "Placeholder: a friendly face on the road."
	var options := [
		["Choice 1", "Placeholder.", _choice_1],
		["Choice 2", "Placeholder.", _choice_2],
	]
	if partner_met():
		intro = "Placeholder: they've heard of you from Friendly Event B."
		options.append(["Partner Choice", "Only offered if you met Friendly Event B first.", _partner_choice])
	_build("Friendly Event A", Color("#ffd9a0"), intro, options)


func _choice_1() -> void:
	set_flag("friend_a_choice", 1)   # the partner event can read this
	_result("Placeholder result 1.")


func _choice_2() -> void:
	set_flag("friend_a_choice", 2)
	_result("Placeholder result 2.")


func _partner_choice() -> void:
	_result("Placeholder partner result (Friendly Event B chose %s)." % str(flag("friend_b_choice", "nothing")))
