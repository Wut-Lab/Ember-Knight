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
	var b := Button.new()
	b.text = "Back"
	b.custom_minimum_size = Vector2(180, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): back.emit())
	root.add_child(b)
	_even_heights.call_deferred()
	_cards[0].grab_focus.call_deferred()


func _add(row: Control, id: String, title: String, blurb: String, dice: Array) -> void:
	var c := ChoiceCard.make(title, blurb + "\n\n" + _dice_text(dice), WIDTH)
	c.pressed.connect(_pick.bind(id))
	row.add_child(c)
	_cards.append(c)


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
