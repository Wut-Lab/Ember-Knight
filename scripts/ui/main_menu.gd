extends Control
## Main menu: Play, Caravan, Options, Credits in one centred column,
## with Continue on top when a saved run exists.
## Play starts a run; Options holds the volume sliders; Caravan has three
## tabs: Members (hire with Essence), Wardrobe (Char's outfits) and Milestones (what
## can be unlocked: silhouette until earned, a hint and progress beside it);
## History (once a run is finished): Run History, Enemies and Bosses.
## Credits lists who made the game. Every card has
## a Back button, and Esc / gamepad B also goes back.

const Style := preload("res://scripts/ui/ui_style.gd")
const EssenceTracker := preload("res://scripts/ui/essence_tracker.gd")
const VolumeSliders := preload("res://scripts/ui/volume_sliders.gd")
const Defs := preload("res://scripts/game/defs.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const DrawProxy := preload("res://scripts/ui/draw_proxy.gd")
const DieView := preload("res://scripts/ui/die_view.gd")
const Spirit := preload("res://scripts/game/battle/spirit.gd")
const Board := preload("res://scripts/game/battle/board.gd")

signal play_requested

const ITEMS := ["New Journey", "Caravan", "Options", "Credits"]
const CARAVAN_TABS := ["Members", "Wardrobe", "Dice", "Milestones"]
const HISTORY_TABS := ["Run History", "Enemies", "Bosses"]
const BUTTON_SIZE := Vector2(320, 60)

## Title of the card + one line under "Under Construction".
const PLACEHOLDERS := {}

const CREDITS := [
	["Game design & direction", "[Your name]"],
	["Char the Ember Knight", "[Your name], drawn with Claude"],
	["Music, sound & code", "Made with Claude"],
	["Fonts", "Grenze Gotisch by Omnibus-Type,\nAlegreya Sans by Huerta Tipográfica (SIL OFL)"],
	["Engine", "Godot Engine (MIT License)"],
]

var _items: Array = ITEMS.duplicate()
var _column: VBoxContainer
var _buttons := {}
var _card: PanelContainer
var _card_back: Button
var _last_pick := "New Journey"
var _busy := false
var _caravan_tab := "Members"
var _tab_buttons := {}
var _tab_scroll: ScrollContainer
var _history_tab := "Run History"
var _portrait_board: Node2D   ## a Board never added to the tree: the bestiary portraits draw against it


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.make_theme()

	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 16)
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	if Profile.is_unlocked("history"):   # appears quietly once a run is finished
		_items.insert(_items.find("Caravan") + 1, "History")
	if Run.has_save():
		_items.push_front("Continue")
		_last_pick = "Continue"
	for item in _items:
		var b := Button.new()
		b.text = item
		b.custom_minimum_size = BUTTON_SIZE
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_on_pick.bind(item))
		b.mouse_entered.connect(b.grab_focus)
		_column.add_child(b)
		_buttons[item] = b
	add_child(_column)
	var essence := EssenceTracker.new()
	essence.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	essence.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	essence.offset_right = -20
	essence.offset_top = 16
	add_child(essence)
	_column.modulate.a = 0.0
	visible = false
	resized.connect(_layout)


func _layout() -> void:
	# Buttons sit under the title; on short screens (rotated phones) the gaps shrink to fit.
	var title_bottom := size.y * 0.27
	_column.add_theme_constant_override("separation", 16)
	_column.reset_size()
	var n := _column.get_child_count()
	var spare := (size.y - 16.0 - title_bottom) - _column.size.y
	if spare < 0.0 and n > 1:
		_column.add_theme_constant_override("separation", maxi(4, 16 + floori(spare / (n - 1))))
		_column.reset_size()
	var col_top := maxf(title_bottom, size.y * 0.53 - _column.size.y / 2)
	_column.position = Vector2((size.x - _column.size.x) / 2, col_top)
	if _card:
		_card.reset_size()
		# Centred under the title, never above it.
		var top := maxf(size.y * 0.27, size.y * 0.6 - _card.size.y / 2)
		var over := top + _card.size.y - (size.y - 10.0)
		if over > 0.0 and is_instance_valid(_tab_scroll) and _card.is_ancestor_of(_tab_scroll):
			# Too tall for the screen: the tab list gives up the room.
			_tab_scroll.custom_minimum_size.y = maxf(140.0, _tab_scroll.custom_minimum_size.y - over)
			_card.reset_size()
			top = maxf(size.y * 0.27, size.y * 0.6 - _card.size.y / 2)
		_card.position = Vector2((size.x - _card.size.x) / 2, top)


## Fades the buttons in one after another.
func appear(delay := 0.0) -> void:
	visible = true
	_layout()
	_column.modulate.a = 1.0
	var i := 0
	for item in _items:
		var b: Button = _buttons[item]
		b.modulate.a = 0.0
		var t := create_tween()
		t.tween_interval(delay + i * 0.09)
		t.tween_property(b, "modulate:a", 1.0, 0.45)
		i += 1
	get_tree().create_timer(delay + 0.1).timeout.connect(func(): _buttons[_items[0]].grab_focus())


func _unhandled_input(event: InputEvent) -> void:
	if visible and _card and event.is_action_pressed("ui_cancel"):
		_close_card()
		get_viewport().set_input_as_handled()


func _on_pick(item: String) -> void:
	if _busy or _card:
		return
	_last_pick = item
	if item == "New Journey" and Run.has_save():
		_open_card(_new_journey_card())
	elif item == "New Journey" or item == "Continue":
		_busy = true
		Run.resume = item == "Continue"
		play_requested.emit()
	elif item == "Credits":
		_open_card(_credits_card())
	elif item == "Caravan":
		_open_card(_caravan_card())
	elif item == "History":
		_open_card(_history_card())
	elif item == "Options":
		_open_card(_options_card())
	else:
		_open_card(_placeholder_card(PLACEHOLDERS[item][0], PLACEHOLDERS[item][1]))


# ------------------------------------------------------------ cards
func _open_card(card: PanelContainer) -> void:
	_busy = true
	_card = card
	add_child(card)
	_layout()
	_layout.call_deferred()  # again once wrapped text knows its width
	card.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_column, "modulate:a", 0.0, 0.2)
	t.tween_property(card, "modulate:a", 1.0, 0.3).set_delay(0.12)
	t.chain().tween_callback(func():
		_column.visible = false
		_card_back.grab_focus()
		_busy = false)


func _close_card() -> void:
	if _busy or not _card:
		return
	_busy = true
	var card := _card
	_column.visible = true
	var t := create_tween().set_parallel()
	t.tween_property(card, "modulate:a", 0.0, 0.2)
	t.tween_property(_column, "modulate:a", 1.0, 0.3).set_delay(0.12)
	t.chain().tween_callback(func():
		card.queue_free()
		_card = null
		_buttons[_last_pick].grab_focus()
		_busy = false)


func _base_card(heading: String) -> Array:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(box)
	var h := Label.new()
	h.text = heading
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 52)
	h.add_theme_color_override("font_color", Style.ACCENT)
	box.add_child(h)
	return [card, box]


func _add_back(box: VBoxContainer) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	box.add_child(spacer)
	_card_back = Button.new()
	_card_back.text = "Back"
	_card_back.custom_minimum_size = Vector2(200, 54)
	_card_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card_back.pressed.connect(_close_card)
	box.add_child(_card_back)


## Warns that starting fresh deletes the saved journey.
func _new_journey_card() -> PanelContainer:
	var parts := _base_card("New Journey")
	var box: VBoxContainer = parts[1]
	var warn := Label.new()
	warn.text = "Starting a new journey will delete your current one. This cannot be undone."
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.custom_minimum_size = Vector2(440, 0)
	warn.add_theme_font_size_override("font_size", 22)
	box.add_child(warn)
	var go := Button.new()
	go.text = "Begin Anew"
	go.custom_minimum_size = Vector2(200, 54)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(func():
		if _busy:
			return
		_busy = true
		Run.clear_save()
		Run.resume = false
		play_requested.emit())
	box.add_child(go)
	_add_back(box)
	return parts[0]


func _placeholder_card(heading: String, line: String) -> PanelContainer:
	var parts := _base_card(heading)
	var box: VBoxContainer = parts[1]
	var sign := Label.new()
	sign.text = "Under Construction"
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.add_theme_font_override("font", Style.BODY_MEDIUM)
	sign.add_theme_font_size_override("font_size", 30)
	box.add_child(sign)
	var sub := Label.new()
	sub.text = line
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(440, 0)
	sub.add_theme_color_override("font_color", Style.MUTE)
	sub.add_theme_font_size_override("font_size", 22)
	box.add_child(sub)
	_add_back(box)
	return parts[0]


func _options_card() -> PanelContainer:
	var parts := _base_card("Options")
	var box: VBoxContainer = parts[1]
	box.add_child(VolumeSliders.build())
	_add_back(box)
	return parts[0]


func _credits_card() -> PanelContainer:
	var parts := _base_card("Credits")
	var box: VBoxContainer = parts[1]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for row in CREDITS:
		var role := Label.new()
		role.text = row[0].to_upper()
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		role.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		role.size_flags_vertical = Control.SIZE_FILL
		role.add_theme_color_override("font_color", Style.MUTE)
		role.add_theme_font_size_override("font_size", 15)
		role.add_theme_constant_override("line_spacing", 0)
		var holder := MarginContainer.new()  # nudge small caps onto the name's baseline
		holder.add_theme_constant_override("margin_top", 5)
		holder.add_child(role)
		grid.add_child(holder)
		var who := Label.new()
		who.text = row[1]
		who.add_theme_font_size_override("font_size", 21)
		who.add_theme_constant_override("line_spacing", -2)
		grid.add_child(who)
	box.add_child(grid)
	_add_back(box)
	return parts[0]


# ------------------------------------------------------------ caravan
## Back on top and bottom; a tab row (Members, Wardrobe, Milestones); then a
## scrolling list for the chosen tab.
func _caravan_card() -> PanelContainer:
	return _tabbed_card("Caravan", CARAVAN_TABS, _caravan_tab, {})


## History: Run History (the last runs and lifetime bests), Enemies and Bosses
## (the bestiary: an entry fills in once that spirit has been banished).
func _history_card() -> PanelContainer:
	var labels := {"Enemies": "Enemies %d/%d" % _bestiary_count(Defs.BESTIARY.keys()),
		"Bosses": "Bosses %d/%d" % _bestiary_count(_boss_ids())}
	for t in ["Enemies", "Bosses"]:
		if Profile.bestiary_left(t == "Bosses") == 0:
			labels[t] += " ★"
	return _tabbed_card("History", HISTORY_TABS, _history_tab, labels)


func _tabbed_card(heading: String, tab_names: Array, current: String, labels: Dictionary) -> PanelContainer:
	var parts := _base_card(heading)
	var card: PanelContainer = parts[0]
	var box: VBoxContainer = parts[1]
	card.custom_minimum_size.x = 640
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	box.add_child(tabs)
	_tab_buttons.clear()
	for t in tab_names:
		var b := Button.new()
		b.text = labels.get(t, t)
		b.custom_minimum_size = Vector2(180 if tab_names.size() < 4 else 140, 48)
		b.toggle_mode = true
		b.button_pressed = t == current
		b.pressed.connect(_show_caravan_tab.bind(t))
		tabs.add_child(b)
		_tab_buttons[t] = b
	_tab_scroll = ScrollContainer.new()
	_tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_scroll.follow_focus = true
	_tab_scroll.custom_minimum_size = Vector2(600, maxf(220.0, size.y * 0.73 - 300.0))
	box.add_child(_tab_scroll)
	_show_caravan_tab(current)
	_add_back(box)
	return card


func _show_caravan_tab(t: String) -> void:
	if t in HISTORY_TABS:
		_history_tab = t
	else:
		_caravan_tab = t
	for k in _tab_buttons:
		_tab_buttons[k].set_pressed_no_signal(k == t)
	for c in _tab_scroll.get_children():
		c.queue_free()
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	_tab_scroll.add_child(list)
	_tab_scroll.scroll_vertical = 0
	match t:
		"Members":
			_fill_members(list)
		"Wardrobe":
			_fill_wardrobe(list)
		"Dice":
			_fill_kits(list)
		"Run History":
			_fill_runs(list)
		"Enemies":
			_fill_bestiary(list, Defs.BESTIARY.keys())
		"Bosses":
			_fill_bestiary(list, _boss_ids())
		_:
			_fill_milestones(list)


func _note(text: String, font_size := 18) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Style.MUTE)
	l.add_theme_font_size_override("font_size", font_size)
	return l


## Hire members with Essence; hired ones can ride along on a run.
func _fill_members(list: VBoxContainer) -> void:
	list.add_child(_note("Hire members with Essence; they stay hired. Before each run, pick up to %d to ride along on the stagecoach." % Defs.CARAVAN_SEATS))
	for id in Defs.CARAVAN:
		if Defs.CARAVAN[id].has("unlock") and not Profile.is_unlocked(Defs.CARAVAN[id]["unlock"]):
			continue   # a hidden member turns up once unlocked
		list.add_child(_member_row(id))


func _member_row(id: String) -> Control:
	var m: Dictionary = Defs.CARAVAN[id]
	var got: bool = id in Profile.members
	var row := _row_panel()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	row.add_child(h)
	var col := Style.ACCENT if got else Color("#b0a69b")
	h.add_child(_icon_box(m["icon"], 76.0, col, true))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 2)
	h.add_child(text)
	var name := Label.new()
	name.text = "%s   ·  %s" % [m["name"], m["role"].to_upper()]
	name.add_theme_font_size_override("font_size", 22)
	name.add_theme_color_override("font_color", col if got else Style.FG)
	text.add_child(name)
	var desc := Label.new()
	desc.text = m["desc"]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 18)
	desc.add_theme_color_override("font_color", Style.MUTE)
	text.add_child(desc)
	if Defs.MEMBER_TAGS.has(id):
		text.add_child(Style.tag_row(id, 15, false))
	if "flier" in Profile.members and Defs.FLIER_ADJUST.has(id):
		text.add_child(Style.flier_note(id, 16, false))
	if got:
		var done := Label.new()
		done.text = "Hired"
		done.custom_minimum_size = Vector2(130, 0)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done.add_theme_font_size_override("font_size", 20)
		done.add_theme_color_override("font_color", Color("#8fd17f"))
		h.add_child(done)
	else:
		var b := Button.new()
		var cost := int(m["cost"])
		b.text = "Hire  %d" % cost
		b.tooltip_text = "%d Essence" % cost
		b.custom_minimum_size = Vector2(130, 48)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = Profile.essence < cost
		b.pressed.connect(func():
			if Profile.hire(id):
				AudioDirector.play_sfx("chime")
				_show_caravan_tab("Members"))
		h.add_child(b)
	return row


## Outfits for Char: buy with Essence, then pick one to wear.
func _fill_wardrobe(list: VBoxContainer) -> void:
	list.add_child(_note("Buy outfits for Char with Essence; wear any you own."))
	var svg := FileAccess.get_file_as_string("res://assets/char/char_happy.svg")
	for id in Defs.OUTFITS:
		list.add_child(_outfit_row(id, svg))


func _outfit_row(id: String, svg: String) -> Control:
	var o: Dictionary = Defs.OUTFITS[id]
	var got := Profile.has_outfit(id)
	var on := Profile.outfit == id
	var row := _row_panel()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	row.add_child(h)
	var open := Defs.outfit_open(id, Profile.unlocks)
	h.add_child(_outfit_pic(id, svg, open))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 2)
	h.add_child(text)
	var name := Label.new()
	name.text = o["name"]
	name.add_theme_font_size_override("font_size", 22)
	name.add_theme_color_override("font_color", Style.ACCENT if on else Style.FG)
	text.add_child(name)
	var desc := Label.new()
	desc.text = o["desc"]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 18)
	desc.add_theme_color_override("font_color", Style.MUTE)
	text.add_child(desc)
	if on:
		var done := Label.new()
		done.text = "Wearing"
		done.custom_minimum_size = Vector2(130, 0)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done.add_theme_font_size_override("font_size", 20)
		done.add_theme_color_override("font_color", Color("#8fd17f"))
		h.add_child(done)
		return row
	var b := Button.new()
	b.custom_minimum_size = Vector2(130, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	if got:
		b.text = "Wear"
		b.pressed.connect(func():
			Profile.wear(id)
			AudioDirector.play_sfx("chime")
			_show_caravan_tab("Wardrobe"))
	elif not open:
		b.text = "Locked"
		b.disabled = true
		desc.text = Defs.UNLOCKS[o["unlock"]]["hint"]
		name.text = "???"
	else:
		var cost := int(o["cost"])
		b.text = "Buy  %d" % cost
		b.tooltip_text = "%d Essence" % cost
		b.disabled = Profile.essence < cost
		b.pressed.connect(func():
			if Profile.buy_outfit(id):
				Profile.wear(id)
				AudioDirector.play_sfx("chime")
				_show_caravan_tab("Wardrobe"))
	return row


## The Dice tab sells single dice; starting kits join it once Starting Kits
## is unlocked. A bought die can turn up in the Dawn Offerings; a bought kit
## can be offered before a run.
func _fill_kits(list: VBoxContainer) -> void:
	var kits := Profile.is_unlocked("starting_kits")
	list.add_child(_note("Buy dice with Essence. A bought die can turn up in the Dawn Offerings." + (" A bought kit can be offered when you choose your kit before a run." if kits else "")))
	list.add_child(_note("Single Dice", 22))
	for id in Defs.SHOP_DICE:
		var faces := []
		for f in Defs.DICE[id]["faces"]:
			faces.append(Defs.FACE_INFO[Defs.base_face(f)]["name"] + ("+" if f.ends_with("+") else ""))
		var art := DrawProxy.new()
		art.custom_minimum_size = Vector2(76, 76)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.draw_fn = func(ci: CanvasItem):
			DieView.draw_die(ci, Vector2(38, 38), 58.0, Defs.DICE[id]["faces"], 0, false, false, 0.0)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		list.add_child(_shop_row(Defs.DICE[id]["name"], "SINGLE DIE", Defs.SHOP_DICE[id]["desc"] + "\n" + ", ".join(faces)
			+ ("\nUnlocks the %s." % Defs.OATHS[Defs.SHOP_DICE[id]["unlocks"]]["name"] if Defs.SHOP_DICE[id].has("unlocks") else ""),
			id in Profile.dice_bought, int(Defs.SHOP_DICE[id]["cost"]), art, func(): return Profile.buy_die(id)))
	if not kits:
		return
	list.add_child(_note("Kits", 22))
	for id in Defs.KITS:
		var k: Dictionary = Defs.KITS[id]
		if not k.has("cost"):
			continue
		var dice := []
		for d in k["dice"]:
			dice.append(Defs.DICE[d]["name"])
		var got: bool = id in Profile.kits
		var art := _icon_box(k.get("icon", "brazier"), 76.0, Style.ACCENT if got else Color("#b0a69b"), true)
		list.add_child(_shop_row(k["name"], "KIT", k["desc"] + "\n" + ", ".join(dice),
			got, int(k["cost"]), art, func(): return Profile.buy_kit(id),
			preload("res://scripts/game/screens/kit_screen.gd").profile_label(k["dice"], 360.0, false)))


## One row in the Dice tab: art, name with a small type tag, description, and
## Owned or a Buy button.
func _shop_row(title: String, tag: String, about: String, got: bool, cost: int, art: Control, buy: Callable, extra: Control = null) -> Control:
	var row := _row_panel()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	row.add_child(h)
	h.add_child(art)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 2)
	h.add_child(text)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	text.add_child(top)
	var name := Label.new()
	name.text = title
	name.add_theme_font_size_override("font_size", 22)
	name.add_theme_color_override("font_color", Style.ACCENT if got else Style.FG)
	top.add_child(name)
	var tg := Label.new()
	tg.text = tag
	tg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tg.add_theme_font_size_override("font_size", 14)
	tg.add_theme_color_override("font_color", Color("#ff8a4c"))
	top.add_child(tg)
	var desc := Label.new()
	desc.text = about
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 18)
	desc.add_theme_color_override("font_color", Style.MUTE)
	text.add_child(desc)
	if extra:
		text.add_child(extra)
	if got:
		var done := Label.new()
		done.text = "Owned"
		done.custom_minimum_size = Vector2(130, 0)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done.add_theme_font_size_override("font_size", 20)
		done.add_theme_color_override("font_color", Color("#8fd17f"))
		h.add_child(done)
	else:
		var b := Button.new()
		b.text = "Buy  %d" % cost
		b.tooltip_text = "%d Essence" % cost
		b.custom_minimum_size = Vector2(130, 48)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = Profile.essence < cost
		b.pressed.connect(func():
			if buy.call():
				AudioDirector.play_sfx("chime")
				_show_caravan_tab("Dice"))
		h.add_child(b)
	return row


## Char in an outfit, ~80 px wide; a dark silhouette while still locked.
func _outfit_pic(id: String, svg: String, open := true) -> TextureRect:
	var img := Image.new()
	img.load_svg_from_string(Defs.outfit_svg(svg, id), 0.5)
	var pic := TextureRect.new()
	pic.texture = ImageTexture.create_from_image(img)
	pic.custom_minimum_size = Vector2(110, 126)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not open:
		pic.modulate = Color("#0b0810")
	return pic


func _row_panel() -> PanelContainer:
	var row := PanelContainer.new()
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_entered.connect(row.grab_focus)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.25)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	row.add_theme_stylebox_override("panel", sb)
	var focus_sb := sb.duplicate()
	focus_sb.border_color = Style.ACCENT
	focus_sb.set_border_width_all(2)
	row.add_theme_stylebox_override("focus", focus_sb)
	return row


func _icon_box(icon: String, px: float, col: Color, lit: bool) -> Control:
	var ic := DrawProxy.new()
	ic.custom_minimum_size = Vector2(px, px)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw_fn = func(ci: CanvasItem):
		ci.draw_circle(Vector2(px, px) / 2, px * 0.48, Color(0, 0, 0, 0.3) if lit else Color(1, 1, 1, 0.06))
		Icons.draw(ci, icon, Vector2(px, px) / 2, px * 0.85, col)
	return ic


## The unlock milestones, grouped by type (Oaths, Dice, Misc).
func _fill_milestones(list: VBoxContainer) -> void:
	for t in Defs.UNLOCK_TYPES:
		var h := Label.new()
		h.text = t[1].to_upper()
		h.add_theme_color_override("font_color", Style.MUTE)
		h.add_theme_font_size_override("font_size", 16)
		list.add_child(h)
		var n := 0
		for id in Defs.UNLOCKS:
			if Defs.UNLOCKS[id]["type"] == t[0]:
				if Defs.UNLOCKS[id].get("hidden", false) and not Profile.is_unlocked(id):
					continue   # a secret until found
				list.add_child(_unlock_row(id))
				n += 1
		if n == 0:
			var none := Label.new()
			none.text = "Nothing here yet."
			none.add_theme_color_override("font_color", Style.MUTE)
			none.add_theme_font_size_override("font_size", 18)
			list.add_child(none)


func _unlock_row(id: String) -> Control:
	var u: Dictionary = Defs.UNLOCKS[id]
	var got := Profile.is_unlocked(id)
	var info: Dictionary = Defs.OATHS.get(u["ref"], {}) if u["type"] == "oath" else (Defs.DICE.get(u["ref"], {}) if u["type"] == "die" else (Defs.OUTFITS.get(u["ref"], {}) if u["type"] == "outfit" else (Defs.STOPS.get(u["ref"], {}) if u["type"] == "route" else Defs.CARAVAN.get(u["ref"], {}) if u["type"] == "member" else Defs.QUICK_REWARDS.get(u["ref"], Defs.MISC_UNLOCKS.get(u["ref"], {})))))
	var row := PanelContainer.new()
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_entered.connect(row.grab_focus)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.25)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	row.add_theme_stylebox_override("panel", sb)
	var focus_sb := sb.duplicate()
	focus_sb.border_color = Style.ACCENT
	focus_sb.set_border_width_all(2)
	row.add_theme_stylebox_override("focus", focus_sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	row.add_child(h)
	var px := 76.0
	var ic := DrawProxy.new()
	ic.custom_minimum_size = Vector2(px, px)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = Defs.RARITY[info.get("rarity", "common")]["color"] if got else Color("#0b0810")
	ic.draw_fn = func(ci: CanvasItem):
		ci.draw_circle(Vector2(px, px) / 2, px * 0.48, Color(1, 1, 1, 0.06) if not got else Color(0, 0, 0, 0.3))
		Icons.draw(ci, info.get("icon", "rune"), Vector2(px, px) / 2, px * 0.85, col)
	if u["type"] == "outfit":
		h.add_child(_outfit_pic(u["ref"], FileAccess.get_file_as_string("res://assets/char/char_happy.svg"), got))
	else:
		h.add_child(ic)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 4)
	h.add_child(text)
	var name := Label.new()
	name.text = info.get("name", id) if got else "???"
	name.add_theme_font_size_override("font_size", 22)
	if got:
		name.add_theme_color_override("font_color", col)
	text.add_child(name)
	var hint := Label.new()
	hint.text = u["hint"]
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Style.MUTE)
	text.add_child(hint)
	var goal := int(u.get("goal", 1))
	if got:
		var done := Label.new()
		done.text = "Unlocked"
		done.add_theme_font_size_override("font_size", 16)
		done.add_theme_color_override("font_color", Color("#8fd17f"))
		text.add_child(done)
	elif goal > 1:
		var have := mini(Profile.stat(u["stat"]), goal)
		var bar := DrawProxy.new()
		bar.custom_minimum_size = Vector2(0, 22)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.draw_fn = func(ci: Control):
			var w := minf(ci.size.x - 70.0, 300.0)
			ci.draw_rect(Rect2(0, 6, w, 10), Color(1, 1, 1, 0.1))
			ci.draw_rect(Rect2(0, 6, w * have / goal, 10), Style.ACCENT)
			ci.draw_string(Style.BODY_FONT, Vector2(w + 10, 17), "%d / %d" % [have, goal], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Style.MUTE)
		text.add_child(bar)
	return row



# ------------------------------------------------------------ history
func _exit_tree() -> void:
	if _portrait_board:
		_portrait_board.free()


func _section(text: String) -> Label:
	var h := Label.new()
	h.text = text.to_upper()
	h.add_theme_color_override("font_color", Style.MUTE)
	h.add_theme_font_size_override("font_size", 16)
	return h


func _small(text: String, col := Style.MUTE, font_size := 17) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


func _names(ids: Array, table: Dictionary) -> String:
	var out := []
	var counts := {}
	for id in ids:
		counts[id] = int(counts.get(id, 0)) + 1
	for id in counts:
		var n: String = table.get(id, {}).get("name", str(id))
		out.append(n if counts[id] == 1 else "%s ×%d" % [n, counts[id]])
	return ", ".join(out) if not out.is_empty() else "none"


func _spirit_name(kind: String) -> String:
	return Defs.BESTIARY.get(kind, Defs.SPIRITS.get(kind, {})).get("name", kind.capitalize())


## Lifetime totals, then the last Defs.HISTORY_RUNS runs (newest first).
func _fill_runs(list: VBoxContainer) -> void:
	list.add_child(_section("All runs"))
	var tot := _row_panel()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	tot.add_child(grid)
	for pair in [["Runs played", Profile.stat("runs_played")], ["Runs finished", Profile.stat("runs_won")],
			["Nights survived", Profile.stat("nights_won")], ["Furthest night", Profile.stat("best_nights")],
			["Spirits banished", Profile.stat("spirits_total")], ["Most in a run", Profile.stat("best_run_banished")],
			["Most in a wave", Profile.stat("best_wave")], ["Essence earned", Profile.stat("essence_total")]]:
		var k := _small(pair[0])
		k.autowrap_mode = TextServer.AUTOWRAP_OFF
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(k)
		var v := _small(str(pair[1]), Style.FG, 19)
		v.autowrap_mode = TextServer.AUTOWRAP_OFF
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(v)
	list.add_child(tot)
	var wins := []
	for id in ["default"] + Defs.KITS.keys():
		var n := Profile.stat("kit_wins_" + id)
		if n > 0:
			wins.append("%s %d" % ["Default" if id == "default" else Defs.KITS[id]["name"], n])
	if not wins.is_empty():
		list.add_child(_small("Runs finished by kit: " + "  ·  ".join(wins)))
	list.add_child(_section("Last %d runs" % Defs.HISTORY_RUNS))
	if Profile.runs.is_empty():
		list.add_child(_note("No runs recorded yet."))
	for r in Profile.runs:
		list.add_child(_run_row(r))


func _run_row(r: Dictionary) -> Control:
	var row := _row_panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	row.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var won: bool = r.get("won", false)
	var nights := int(r.get("nights", 0))
	var where: String = Defs.STOPS.get(r.get("stop", ""), {}).get("name", "")
	var head := _small(("Finished  ·  all %d nights" % Defs.NIGHTS) if won else "Fell on night %d  ·  %s" % [mini(nights + 1, Defs.NIGHTS), where],
		Style.ACCENT if won else Color("#d9a48f"), 21)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(head)
	var date := _small(str(r.get("date", "")))
	date.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(date)
	if not won and r.get("fell_to", "") != "":
		v.add_child(_small("Put out by %s" % _spirit_name(r["fell_to"]), Style.FG))
	var kit: String = r.get("kit", "")
	v.add_child(_small("Kit: %s   ·   Dice: %s" % [Defs.KITS[kit]["name"] if Defs.KITS.has(kit) else "Default", _names(r.get("dice", []), Defs.DICE)]))
	v.add_child(_small("Oaths: %s" % _names(r.get("oaths", []), Defs.OATHS)))
	if not r.get("riders", []).is_empty():
		v.add_child(_small("Caravan: %s" % _names(r["riders"], Defs.CARAVAN)))
	v.add_child(_small("Banished %d  ·  best wave %d  ·  +%d Essence" % [int(r.get("banished", 0)), int(r.get("best_wave", 0)), int(r.get("essence", 0))]))
	return row


func _boss_ids() -> Array:
	var out := []
	for pool in Defs.BOSS_POOLS:
		out.append_array(pool)
	return out


func _bestiary_count(ids: Array) -> Array:
	var n := 0
	for id in ids:
		if int(Profile.banished.get(id, 0)) > 0:
			n += 1
	return [n, ids.size()]


func _fill_bestiary(list: VBoxContainer, ids: Array) -> void:
	var c := _bestiary_count(ids)
	var bosses: bool = Defs.SPIRITS[ids[0]].get("boss", false)
	var first: int = Defs.FIRST_BOSS_ESSENCE if bosses else Defs.FIRST_BANISH_ESSENCE
	var full: int = Defs.BOSSES_DONE_ESSENCE if bosses else Defs.ENEMIES_DONE_ESSENCE
	var tiers: Array = Defs.BOSS_TIERS if bosses else Defs.BESTIARY_TIERS
	if c[0] == c[1]:
		list.add_child(_note("All %d banished. Complete!  (+%d Essence earned)" % [c[1], full]))
	else:
		list.add_child(_note("%d of %d banished. The first of each pays %d Essence; all %d pay %d more." % [c[0], c[1], first, c[1], full]))
	list.add_child(_note("Banish %d / %d / %d of one for bronze, silver (more lore) and gold." % tiers, 15))
	for id in ids:
		list.add_child(_beast_row(id))


func _beast_row(id: String) -> Control:
	var known := int(Profile.banished.get(id, 0)) > 0
	var boss: bool = Defs.SPIRITS[id].get("boss", false)
	var info: Dictionary = Defs.BESTIARY.get(id, {})
	var row := _row_panel()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	row.add_child(h)
	h.add_child(_portrait(id, known))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	h.add_child(v)
	if not known:
		v.add_child(_small("???", Style.FG, 22))
		v.add_child(_small("Not yet banished." + ("  Met %d×." % int(Profile.fought.get(id, 0)) if boss and Profile.fought.get(id, 0) else "")))
		return row
	var col: Color = Defs.SPIRITS[id].get("bar_color", Defs.SPIRITS[id]["color"])
	v.add_child(_small(Defs.SPIRITS[id]["name"] if boss else info["name"], col.lightened(0.2), 22))
	var leg := 0
	for i in Defs.BOSS_POOLS.size():
		if id in Defs.BOSS_POOLS[i]:
			leg = i
	var tag: String = ("Final boss" if leg == Defs.BOSS_POOLS.size() - 1 else "Boss of leg %d" % (leg + 1)) if boss \
		else ("Elite  ·  " if info.get("elite", false) else "") + info["where"]
	v.add_child(_small(tag.to_upper(), Style.MUTE, 14))
	var tier := Profile.bestiary_tier(id)
	var tiers: Array = Defs.BOSS_TIERS if boss else Defs.BESTIARY_TIERS
	var lore_text: String = Defs.BOSS_LORE.get(id, "") if boss else info["lore"]
	if tier >= 2:   # silver: a second line of lore
		lore_text += " " + (Defs.BOSS_LORE2.get(id, "") if boss else info.get("lore2", ""))
	var lore := _small(lore_text, Style.FG, 18)
	lore.add_theme_font_override("font", Style.BODY_MEDIUM)
	v.add_child(lore)
	if boss:
		for line in Defs.SPIRITS[id].get("brief", []):
			v.add_child(_small("• " + line))
	else:
		v.add_child(_small(info["does"]))
	var d: Dictionary = Defs.SPIRITS[id]
	var stats := "Health %d  ·  Speed %d  ·  Reaching the fire: %d flame" % [d["hp"], d["speed"], d["damage"]]
	var tally := ("Fought %d  ·  Defeated %d" % [int(Profile.fought.get(id, 0)), int(Profile.banished[id])]) if boss \
		else "Banished %d" % int(Profile.banished[id])
	if tier > 0:
		tally += "  ·  " + Defs.TIER_NAMES[tier - 1]
	if tier < tiers.size():
		tally += "  ·  %s at %d" % [Defs.TIER_NAMES[tier], tiers[tier]] + (" (more lore)" if tier == 1 else "")
	v.add_child(_small(stats + "\n" + tally, Style.MUTE, 15))
	if tier > 0:   # the portrait frame takes the milestone's colour
		var frame: StyleBoxFlat = h.get_child(0).get_theme_stylebox("panel").duplicate()
		frame.border_color = Defs.TIER_COLORS[tier - 1]
		frame.set_border_width_all(3)
		h.get_child(0).add_theme_stylebox_override("panel", frame)
	return row


var _silhouette_mat: ShaderMaterial


func _silhouette() -> ShaderMaterial:
	if not _silhouette_mat:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nvoid fragment() { COLOR = vec4(0.36, 0.33, 0.44, COLOR.a); }"
		_silhouette_mat = ShaderMaterial.new()
		_silhouette_mat.shader = sh
	return _silhouette_mat


## A small framed portrait, drawn live as in battle; a dark shape until banished.
func _portrait(id: String, known: bool) -> Control:
	var px := 84.0
	var pic := Panel.new()
	pic.custom_minimum_size = Vector2(px, px)
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#110e17")
	frame.border_color = Style.LINE
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(8)
	pic.add_theme_stylebox_override("panel", frame)
	if not _portrait_board:
		_portrait_board = Board.new()
	var holder := Node2D.new()
	var sp := Spirit.new()
	sp.setup_portrait(_portrait_board, id)
	var r := 20.0
	var k: float = r / (15.0 * sp.size_k * _portrait_board.view_scale)
	holder.scale = Vector2(k, k)
	holder.position = Vector2(px / 2, px / 2 + 1.7 * r)
	holder.add_child(sp)
	if not known:
		sp.material = _silhouette()   # one flat colour: the shape, nothing else
	pic.add_child(holder)
	return pic
