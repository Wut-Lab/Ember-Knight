extends Control
## "Choose your kit": once Starting Kits is unlocked, a new run opens with the
## Default plus up to Defs.KIT_CHOICES random kits. Emits `done` once picked
## (Run.apply_kit has swapped the starting dice); `back` drops the run.

signal done
signal back

const Defs := preload("res://scripts/game/defs.gd")
const Style := preload("res://scripts/ui/ui_style.gd")
const ChoiceCard := preload("res://scripts/ui/choice_card.gd")

const WIDTH := 270.0

var offer: Array = []   ## kit ids to show (Run.kit_offer())
var _cards: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.make_theme()
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 18)
	add_child(root)
	var h := Label.new()
	h.text = "Choose your kit"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 64)
	h.add_theme_color_override("font_color", Style.ACCENT)
	root.add_child(h)
	var sub := Label.new()
	sub.text = "The dice you set out with. Locked dice can come along for a taste."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Style.MUTE)
	root.add_child(sub)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	root.add_child(row)
	var starter := []
	for i in Defs.STARTING_DICE:
		starter.append("ember")
	_add(row, "", "Default", "The tried and true start.", starter)
	for id in offer:
		var k: Dictionary = Defs.KITS[id]
		_add(row, id, k["name"], k["desc"], k["dice"])
	var key := Label.new()
	key.text = "Fire: Kindle and heals  ·  Attack: Torches and Mortars  ·  Hold: slows, Walls, Wards  ·  per roll, on average"
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_theme_font_size_override("font_size", 15)
	key.add_theme_color_override("font_color", Style.MUTE)
	root.add_child(key)
	var b := Button.new()
	b.text = "Back"
	b.custom_minimum_size = Vector2(180, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): back.emit())
	root.add_child(b)
	_even_heights.call_deferred()
	_cards[0].grab_focus.call_deferred()


## A kit card: title and blurb at the top; the profile and the dice pinned to
## the bottom, so they line up across cards.
func _add(row: Control, id: String, title: String, blurb: String, dice: Array) -> void:
	var c := ChoiceCard.make(title, blurb, WIDTH)
	var box: VBoxContainer = c.get_child(0)
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	var tag := _tag(id)
	if tag != "":
		var t := Label.new()
		t.text = tag
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 14)
		t.add_theme_color_override("font_color", Style.MUTE)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(t)
		box.move_child(t, 1)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.custom_minimum_size.y = 10
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap)
	box.add_child(profile_label(dice, WIDTH - 32))
	var d := Label.new()
	d.text = _dice_text(dice)
	while d.text.count("\n") < Defs.LOADOUT_SIZE - 1:   # pad so every card's list lines up
		d.text = "\n" + d.text
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_font_size_override("font_size", 17)
	d.add_theme_color_override("font_color", Style.FG)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(d)
	c.pressed.connect(_pick.bind(id))
	row.add_child(c)
	_cards.append(c)


func _tag(id: String) -> String:
	if id == "":
		return "SAFE PICK"
	var k: Dictionary = Defs.KITS[id]
	if k.has("cost"):
		return "BOUGHT"
	if k.has("unlock"):
		return "UNLOCKED"
	return ""


## What a kit does per roll, on average, from its faces: Fire (Kindle and
## heals), Attack (Torch and Mortar levels, half for patch buffs), Hold
## (slows, walls, wards) and Blanks (Ashes). Default's 3 Ember Dice are
## 1.0 / 1.0 / 1.0 / 0, drawn as 2 of 4 pips.
static func kit_profile(dice: Array) -> Dictionary:
	var p := {"fire": 0.0, "attack": 0.0, "hold": 0.0, "blank": 0.0}
	for id in dice:
		for f in Defs.DICE[id]["faces"]:
			var b := Defs.base_face(f)
			var lv := float(Defs.face_levels(f))
			match b:
				"kindle", "mend", "pine", "votive", "reliquary":
					p["fire"] += 1.0 / 6.0
				"torch", "mortar", "cinder":
					p["attack"] += lv / 6.0
				"guide", "bellows", "brazier":
					p["attack"] += 0.5 / 6.0
				"vent", "wall", "mire", "lure", "ward":
					p["hold"] += lv / 6.0
				"ashes":
					p["blank"] += 1.0 / 6.0
	return p


## The profile as one centred line of pips.
static func profile_label(dice: Array, width: float, center := true) -> RichTextLabel:
	var p := kit_profile(dice)
	var parts := []
	for k in [["fire", "Fire", "#ffb238"], ["attack", "Attack", "#ff8a4c"], ["hold", "Hold", "#8fb8ff"]]:
		var n := clampi(roundi(p[k[0]] * 2.0), 0, 4)
		parts.append("%s [color=%s]%s[/color][color=#4a4352]%s[/color]" % [k[1], k[2], "●".repeat(n), "●".repeat(4 - n)])
	var blanks := ("Blanks ~%.1f" % p["blank"]) if p["blank"] > 0.05 else "No blanks"
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(width, 0)
	r.add_theme_font_size_override("normal_font_size", 15)
	r.add_theme_color_override("default_color", Style.MUTE)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.text = ("[center]%s[/center]" if center else "%s") % ("   ".join(parts) + "\n[color=#8a8190]" + blanks + "[/color]")
	r.tooltip_text = "Per roll, on average. Default: Fire, Attack and Hold at 2 pips each, no blanks."
	return r


## "2× Ember Die", one per line; dice not yet unlocked are marked.
func _dice_text(dice: Array) -> String:
	var lines := []
	var seen := []
	for d in dice:
		if d in seen:
			continue
		seen.append(d)
		var n := dice.count(d)
		var t: String = ("%d× " % n if n > 1 else "") + Defs.DICE[d]["name"]
		if d in Defs.LOCKED_DICE and not Profile.is_unlocked(d):
			t += "  (locked)"
		lines.append(t)
	return "\n".join(lines)


## The tallest card sets the height of all of them.
func _even_heights() -> void:
	var h := 118.0
	for c in _cards:
		h = maxf(h, c.get_child(0).get_combined_minimum_size().y + 24.0)
	h = maxf(h, 230.0)
	for c in _cards:
		c.custom_minimum_size.y = h


func _pick(id: String) -> void:
	AudioDirector.play_sfx("tap")
	Run.apply_kit(id)
	done.emit()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back.emit()
