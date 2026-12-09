extends "res://scripts/game/friend_event.gd"
## Road event: Friendly Event B (PLACEHOLDER, design to come). Pairs with
## fonts_event.gd. Must stand alone; gets an extra choice if met second.


func _init() -> void:
	id = "friend_b"
	partner = "fonts"


func _ready() -> void:
	var intro := "Placeholder: a friendly face on the road."
	var options := [
		["Choice 1", "Placeholder.", _choice_1],
		["Choice 2", "Placeholder.", _choice_2],
	]
	if partner_met():
		intro = "Placeholder: they've heard of you from the Four Fonts."
		options.append(["Partner Choice", "Only offered if you met the Four Fonts first.", _partner_choice])
	_build("Friendly Event B", Color("#ffd9a0"), intro, options)


func _choice_1() -> void:
	set_flag("friend_b_choice", 1)   # the partner event can read this
	_result("Placeholder result 1.")


func _choice_2() -> void:
	set_flag("friend_b_choice", 2)
	_result("Placeholder result 2.")


func _partner_choice() -> void:
	_result("Placeholder partner result (the Four Fonts chose %s)." % str(flag("font_offered", "nothing")))
