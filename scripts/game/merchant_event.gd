extends "res://scripts/game/road_event.gd"
## Road event: a Merchant (PLACEHOLDER, design to come). Friendly and repeatable,
## drawn from its own pool (Defs.MERCHANT_CHANCE on nights with no road event).
## Not live until its id is in Defs.MERCHANTS_LIVE.


func _ready() -> void:
	_build("Merchant", Color("#ffe3a0"), "Placeholder: a cart by the road, lanterns swinging.", [
		["Browse", "Placeholder.", _browse],
		["Ride On", "Tip your hat and keep going.", _ride_on],
	])


func _browse() -> void:
	_result("Placeholder: nothing for sale yet.")


func _ride_on() -> void:
	_result("You tip your hat and ride on.")
