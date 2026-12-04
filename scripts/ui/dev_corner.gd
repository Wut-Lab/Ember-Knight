extends Control
## Dev Corner: a small button in the bottom-right of the title screen. Behind a
## password (stored below as a SHA-256 hash), it starts a test
## run at any night and wave, with any boss, dice and oaths. Dev runs never save
## and never touch the profile (no essence, stats or unlocks).

const Defs := preload("res://scripts/game/defs.gd")
const Style := preload("res://scripts/ui/ui_style.gd")
const RUN_SCENE := "res://scenes/run.tscn"
const PASS_HASH := "0ffe1abd1a08215353c233d6e009613e95eec4253832a761af28ff37ac5a150c"
const MAX_DICE := 8

var _button: Button
var _veil: ColorRect
var _card: PanelContainer
var _box: VBoxContainer
var _night: SpinBox
var _wave: SpinBox
var _boss: OptionButton
var _dice := {}    ## die id -> SpinBox
var _oaths := {}   ## oath id -> CheckBox
var _dice_note: Label
var _kit: OptionButton
var _kit_ids: Array = [""]   ## "" = Default, then every Defs.KITS id
var _bosses: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.make_theme()
	_button = Button.new()
	_button.text = "Dev"
	_button.flat = true
	_button.modulate.a = 0.35
	_button.add_theme_font_size_override("font_size", 40)
	_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_button.offset_left = -148
	_button.offset_top = -93
	_button.offset_right = -8
	_button.offset_bottom = -8
	_button.pressed.connect(_open)
	add_child(_button)
	for pool in Defs.BOSS_POOLS:
		for id in pool:
			if not id in _bosses:
				_bosses.append(id)


# ------------------------------------------------------------ card shell
func _open() -> void:
	_password_card()


func _new_card(heading: String, width := 420.0) -> VBoxContainer:
	_close()
	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0.6)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: _close())
	add_child(_veil)
	_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Style.CARD
	sb.border_color = Style.LINE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	_card.add_theme_stylebox_override("panel", sb)
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.custom_minimum_size.x = width
	add_child(_card)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_card.add_child(_box)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 30)
	h.add_theme_color_override("font_color", Style.ACCENT)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(h)
	_center.call_deferred()
	return _box


func _center() -> void:
	if _card == null:
		return
	var vp := get_viewport_rect().size
	_card.reset_size()
	var sz := _card.get_combined_minimum_size()
	sz.y = minf(sz.y, vp.y - 24)
	_card.size = sz
	_card.position = (vp - sz) / 2.0


func _close() -> void:
	_dots = null
	if _veil:
		_veil.queue_free()
		_veil = null
	if _card:
		_card.queue_free()
		_card = null


func _note(text: String, col := Style.MUTE, font_size := 17, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


func _row_buttons(items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size.x = 120
		b.pressed.connect(it[1])
		row.add_child(b)
	return row


# ------------------------------------------------------------ password
## A number pad, not a text box: phones in the web build get no keyboard.
## Digit keys, Backspace and Enter on a real keyboard work too.
var _entry := ""
var _dots: Label
var _err: Label


func _password_card() -> void:
	var box := _new_card("Dev Corner", 360)
	_entry = ""
	_dots = _note("Password", Style.MUTE, 34, false)
	_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_dots)
	_err = _note("", Color("#ff7a6a"), 17, false)
	_err.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_err)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 10)
	pad.add_theme_constant_override("v_separation", 10)
	pad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(pad)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "OK"]:
		var b := Button.new()
		b.text = k
		b.custom_minimum_size = Vector2(88, 64)
		b.add_theme_font_size_override("font_size", 30)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_pad_key.bind(k))
		pad.add_child(b)
	box.add_child(_row_buttons([["Cancel", _close]]))


func _pad_key(k: String) -> void:
	if k == "OK":
		if _entry.sha256_text() == PASS_HASH:
			_dots = null
			_setup_card()
			return
		_err.text = "Wrong password."
		_entry = ""
	elif k == "⌫":
		_entry = _entry.left(-1)
	elif _entry.length() < 12:
		_entry += k
		_err.text = ""
	_dots.text = "•".repeat(_entry.length()) if _entry != "" else "Password"


func _input(event: InputEvent) -> void:
	if _dots == null or not is_instance_valid(_dots) or not (event is InputEventKey and event.pressed):
		return
	var kc: int = event.keycode
	if kc >= KEY_0 and kc <= KEY_9:
		_pad_key(str(kc - KEY_0))
	elif kc >= KEY_KP_0 and kc <= KEY_KP_9:
		_pad_key(str(kc - KEY_KP_0))
	elif kc == KEY_BACKSPACE:
		_pad_key("⌫")
	elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
		_pad_key("OK")
	else:
		return
	get_viewport().set_input_as_handled()


# ------------------------------------------------------------ test setup
func _setup_card() -> void:
	var box := _new_card("Dev Corner", 640)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(520, get_viewport_rect().size.y - 170)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

	# Night and wave
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	body.add_child(grid)
	grid.add_child(_note("Night", Style.FG, 18, false))
	_night = _spin(1, Defs.NIGHTS, 1)
	_night.value_changed.connect(func(_v): _default_dice())
	grid.add_child(_night)
	grid.add_child(_note("Wave", Style.FG, 18, false))
	_wave = _spin(1, Defs.WAVES_PER_NIGHT, 1)
	grid.add_child(_wave)

	# Boss
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	brow.add_child(_note("Boss", Style.FG, 18, false))
	_boss = OptionButton.new()
	_boss.add_item("None (normal wave)")
	for id in _bosses:
		var leg := 0
		for i in Defs.BOSS_POOLS.size():
			if id in Defs.BOSS_POOLS[i]:
				leg = i
		_boss.add_item("%s  (leg %d)" % [Defs.SPIRITS[id]["name"], leg + 1])
	_boss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(_boss)
	body.add_child(brow)
	body.add_child(_note("A boss turns the chosen wave into a boss wave. Its health scales to the chosen night.", Style.MUTE, 15))

	# Dice
	body.add_child(_section("Dice"))
	var krow := HBoxContainer.new()
	krow.add_theme_constant_override("separation", 12)
	krow.add_child(_note("Starting kit", Style.FG, 18, false))
	_kit = OptionButton.new()
	_kit.add_item("Default (Ember Dice)")
	for id in Defs.KITS:
		var k: Dictionary = Defs.KITS[id]
		var tag := ("  ·  %d Essence" % int(k["cost"])) if k.has("cost") else ("  ·  unlockable" if k.has("unlock") else "")
		_kit.add_item(k["name"] + tag)
		_kit_ids.append(id)
	_kit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kit.item_selected.connect(func(_i): _default_dice())
	krow.add_child(_kit)
	body.add_child(krow)
	body.add_child(_note("A kit fills the dice below (locked or unbought kits too). Slots past 3 on later legs get the Ember Dice a run earns there.", Style.MUTE, 15))
	_dice_note = _note("", Style.MUTE, 15)
	body.add_child(_dice_note)
	var dgrid := GridContainer.new()
	dgrid.columns = 4
	dgrid.add_theme_constant_override("h_separation", 12)
	body.add_child(dgrid)
	for id in Defs.DICE:
		var l := _note(Defs.DICE[id]["name"], Style.FG, 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dgrid.add_child(l)
		var s := _spin(0, MAX_DICE, 0)
		s.value_changed.connect(func(_v): _count_dice())
		_dice[id] = s
		dgrid.add_child(s)
	_default_dice()

	# Oaths
	body.add_child(_section("Oaths"))
	var ogrid := GridContainer.new()
	ogrid.columns = 2
	body.add_child(ogrid)
	for id in Defs.OATHS:
		var c := CheckBox.new()
		c.text = String(Defs.OATHS[id]["name"]).trim_prefix("Oath of ")
		c.tooltip_text = Defs.OATHS[id].get("short", "")
		c.add_theme_font_size_override("font_size", 16)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_oaths[id] = c
		ogrid.add_child(c)

	box.add_child(_row_buttons([["Close", _close], ["Start", _start]]))


func _spin(lo: int, hi: int, v: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value = v
	s.custom_minimum_size.x = 90
	return s


func _section(text: String) -> Label:
	var l := _note(text, Style.ACCENT, 22)
	l.add_theme_font_override("font", Style.display_font())
	return l


## Night or kit changed: fill that night's slots with the kit's dice (Ember
## Dice for Default), plus an Ember Die for each slot a leg reward added.
func _default_dice() -> void:
	for id in _dice:
		_dice[id].set_value_no_signal(0)
	var slots := Defs.dice_slots(int(_night.value) - 1)
	var kit: String = _kit_ids[_kit.selected] if _kit and _kit.selected >= 0 else ""
	var start: Array = Defs.KITS[kit]["dice"] if kit != "" else []
	for id in start:
		_dice[id].set_value_no_signal(_dice[id].value + 1)
	_dice["ember"].set_value_no_signal(_dice["ember"].value + maxi(0, slots - start.size()))
	_count_dice()


func _count_dice() -> int:
	var n := 0
	for id in _dice:
		n += int(_dice[id].value)
	_dice_note.text = "%d dice  (night %d normally has %d slots, max %d)" % [n, int(_night.value), Defs.dice_slots(int(_night.value) - 1), MAX_DICE]
	_dice_note.add_theme_color_override("font_color", Color("#ff7a6a") if n < 1 or n > MAX_DICE else Style.MUTE)
	return n


func _start() -> void:
	var n := _count_dice()
	if n < 1 or n > MAX_DICE:
		return
	var dice: Array = []
	for id in _dice:
		for i in int(_dice[id].value):
			dice.append(id)
	var oaths: Array = []
	for id in _oaths:
		if _oaths[id].button_pressed:
			oaths.append(id)
	Run.dev_setup = {
		"night": int(_night.value) - 1,
		"wave": int(_wave.value) - 1,
		"boss": "" if _boss.selected <= 0 else _bosses[_boss.selected - 1],
		"dice": dice,
		"oaths": oaths,
	}
	_close()
	AudioDirector.set_swells_enabled(false)
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	var t := create_tween()
	t.tween_property(fade, "color:a", 1.0, 0.4)
	await t.finished
	get_tree().change_scene_to_file(RUN_SCENE)
