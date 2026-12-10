extends Control
## End of a run: victory after every night, or the flame went out.

signal play_again
signal main_menu

const Defs := preload("res://scripts/game/defs.gd")
const Style := preload("res://scripts/ui/ui_style.gd")

var won := false
var banked := 0   ## the run's leftover Essence, just added to the pool


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.make_theme()
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 14)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var h := Label.new()
	h.text = "The Caravan Is Safe" if won else "The Flame Went Out"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 64)
	h.add_theme_color_override("font_color", Style.ACCENT if won else Color("#c9b8b0"))
	root.add_child(h)
	var sub := Label.new()
	sub.text = ("Char kept the dark at bay for %d nights." % Defs.NIGHTS) if won \
		else "Char held on for %d of %d nights." % [Run.nights_survived, Defs.NIGHTS]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 24)
	root.add_child(sub)
	var stats := Label.new()
	stats.text = "Spirits banished: %d" % Run.spirits_banished
	if banked > 0:
		stats.text += "\n+%d Essence added to your pool" % banked
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_color_override("font_color", Style.MUTE)
	stats.add_theme_font_size_override("font_size", 20)
	root.add_child(stats)
	var recap := Label.new()   # what ended it, against the best so far
	recap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	recap.add_theme_font_size_override("font_size", 20)
	var reached := mini(Run.nights_survived + 1, Defs.NIGHTS)
	var prev := Profile.prev_best_nights
	if won:
		recap.text = "Your %s finished run." % _nth(Profile.stat("runs_won")) if not Run.dev_mode else ""
	else:
		var by := ""
		if Run.fell_to != "":
			by = "Put out by %s on night %d" % [Defs.BESTIARY.get(Run.fell_to, Defs.SPIRITS.get(Run.fell_to, {})).get("name", Run.fell_to), reached]
		else:
			by = "Fell on night %d" % reached
		if Run.dev_mode:
			recap.text = by
		elif Run.nights_survived > prev:
			recap.text = by + "  ·  New best!"
		elif Run.nights_survived == prev:
			recap.text = by + "  ·  Matches your best"
		else:
			recap.text = by + "  ·  Your best: night %d" % mini(prev + 1, Defs.NIGHTS)
	recap.add_theme_color_override("font_color", Color("#9fd0ff") if "New best" in recap.text else Style.MUTE)
	if recap.text != "":
		root.add_child(recap)
	Style.add_something_new(root)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	root.add_child(gap)
	var again := Button.new()
	again.text = "Play again"
	again.custom_minimum_size = Vector2(300, 60)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(func(): play_again.emit())
	root.add_child(again)
	var menu := Button.new()
	menu.text = "Main Menu"
	menu.custom_minimum_size = Vector2(300, 60)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.pressed.connect(func(): main_menu.emit())
	root.add_child(menu)
	again.grab_focus.call_deferred()


static func _nth(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dth" % n
	return "%d%s" % [n, ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]]
