extends "res://scripts/game/road_event.gd"
## The Merchant (his look is still to be designed). Always on the road right
## after night 6; sometimes a second, smaller visit later (run_screen books it).
## One choice, then he packs up: a die, an Oath (Essence from the run's purse),
## Moth Dust (flame), Mend (a bag die for flame), or ride on.

const DieView := preload("res://scripts/game/die_view.gd")
const Woods := preload("res://scripts/game/woods_event.gd")
const DawnScreen := preload("res://scripts/game/dawn_screen.gd")
const SHELF := 3        ## dice and Oaths on the shelf (1 each on his second visit)
const MEND := 15.0      ## flame for trading away a die
const LANTERN := Color("#ffcf7a")

const BAR := 30.0       ## scroll bar width: thick enough to grab with a thumb
var _scroll: ScrollContainer
var _split: BoxContainer   ## merchant | shop (side by side; stacked in portrait)
var _stall: Control        ## the merchant's space (placeholder)
var _shop: VBoxContainer
var _cards: Array = []
var _shelves: Array = []   ## shelf labels and rows, hidden once a choice is made
var _rows: Array = []   ## each shelf's cards, fitted to their own tallest
var _bought := false
var second := false     ## his second visit: lighter shelves, no Moth Dust


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.make_theme()
	_ambient = DrawProxy.new()
	_ambient.draw_fn = func(ci): _draw_ambient(ci, ci.size, _t)
	_ambient.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ambient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ambient)
	_root = VBoxContainer.new()   # road_event fits _root to the screen
	_root.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_scroll = ScrollContainer.new()   # a short screen scrolls; the bar sits on the right
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_style_bar(_scroll.get_v_scroll_bar())
	_root.add_child(_scroll)
	var inner := VBoxContainer.new()   # centres the shop when it fits
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(inner)
	_split = BoxContainer.new()
	_split.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_split.alignment = BoxContainer.ALIGNMENT_CENTER
	_split.add_theme_constant_override("separation", 28)
	_split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_split)
	_stall = DrawProxy.new()
	_stall.custom_minimum_size = Vector2(320, 560)
	_stall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stall.draw_fn = func(ci): _draw_stall(ci, ci.size, _t)
	_split.add_child(_stall)
	_art = _stall   # road_event redraws _art each frame
	_shop = VBoxContainer.new()
	_shop.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop.add_theme_constant_override("separation", 6)
	_shop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split.add_child(_shop)
	var h := Label.new()
	h.text = "Merchant"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 44)
	h.add_theme_color_override("font_color", LANTERN)
	_shop.add_child(h)
	_sub = Label.new()
	_sub.text = "The lantern-hung cart again.  \"Lighter shelves tonight, friend. Still, one thing.\"" if second \
		else "A lantern-hung cart waits by the road. \"One thing each, traveller. Choose well.\""
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.custom_minimum_size.x = 800
	_sub.add_theme_font_size_override("font_size", 21)
	_shop.add_child(_sub)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", LANTERN.darkened(0.15))
	_status.add_theme_font_size_override("font_size", 20)
	_shop.add_child(_status)   # flame and Essence up top, where they're always in view
	_row = HFlowContainer.new()   # unused shelf slot road_event expects; holds the result card
	_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf("DICE", _die_cards(_stock_dice()))
	_shelf("OATHS", _oath_cards(_stock_oaths()))
	var mend := ChoiceCard.make("Mend", "Trade a die from your bag:  +%d flame" % roundi(MEND), 250.0)
	mend.pressed.connect(_mend)
	var leave := ChoiceCard.make("Ride On", "Tip your hat and keep going.", 250.0)
	leave.pressed.connect(func(): _buy(leave, 0, func(): _result("You tip your hat and ride on.")))
	_shelf("", [mend, leave] if second else [mend, _dust_card(), leave])
	_shop.add_child(_row)
	_update_status()
	_fit_rows()
	var first := _cards.filter(func(c): return not c.disabled)
	if not first.is_empty():
		first[0].grab_focus.call_deferred()
	if Run.autoplay:
		var open := _cards.filter(func(c): return not c.disabled)
		var pick: Button = open[Run.rng.randi() % open.size()]
		get_tree().create_timer(1.2).timeout.connect(pick.emit_signal.bind("pressed"))


func _update_status() -> void:
	_status.text = "Flame %d / %d   ·   Essence %d" % [roundi(Run.flame), roundi(Run.max_flame), Profile.purse]


func _stock_dice() -> Array:
	return _pick3(Defs.MERCHANT_DICE.filter(func(id): return Run.copies(id) < Defs.MAX_DIE_COPIES))


func _stock_oaths() -> Array:
	return _pick3(Defs.MERCHANT_OATHS.filter(func(id): return not Run.has_oath(id)))


func _pick3(open: Array) -> Array:
	var out := []
	while out.size() < (1 if second else SHELF) and not open.is_empty():
		out.append(open.pop_at(Run.rng.randi() % open.size()))
	return out


## The price line under a card; greyed out when the purse can't cover it.
func _price(c: Button, price: int) -> void:
	var d: Label = c.get_child(0).get_child(c.get_child(0).get_child_count() - 1)
	d.text += "\n%d Essence" % price
	if Profile.purse < price:
		d.text += "  (you have %d)" % Profile.purse
		_grey(c)


func _grey(c: Button) -> void:
	c.disabled = true
	c.modulate = Color(0.75, 0.75, 0.75, 0.6)


## A labelled shelf of cards.
func _shelf(title: String, cards: Array) -> void:
	if title != "":
		var lab := Label.new()
		lab.text = title
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_color_override("font_color", Style.MUTE)
		lab.add_theme_font_size_override("font_size", 18)
		_shop.add_child(lab)
		_shelves.append(lab)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 16)
	row.add_theme_constant_override("v_separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in cards:
		c.custom_minimum_size.y = 0
		row.add_child(c)
		_cards.append(c)
	_shop.add_child(row)
	_shelves.append(row)
	_rows.append(cards)


## Each shelf's cards grow to its tallest text (not the whole screen's).
func _fit_rows() -> void:
	await get_tree().process_frame
	for cards in _rows:
		var need := 64.0
		for c in cards:
			need = maxf(need, (c.get_child(0) as Control).get_combined_minimum_size().y + 22.0)
		for c in cards:
			c.custom_minimum_size.y = need


func _die_cards(ids: Array) -> Array:
	var out := []
	for id in ids:
		var d: Dictionary = Defs.DICE[id]
		var price := Defs.merchant_die_price(id)
		var c := ChoiceCard.make(d["name"], DawnScreen._tally(d["faces"]), 250.0)
		var pic := DrawProxy.new()   # the die itself, above its name
		pic.custom_minimum_size = Vector2(0, 46)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var faces: Array = d["faces"]
		pic.draw_fn = func(ci): DieView.draw_die(ci, Vector2(ci.size.x / 2, 24), 38.0, faces, 0, false, false, _t)
		c.get_child(0).add_child(pic)
		c.get_child(0).move_child(pic, 0)
		_price(c, price)
		c.pressed.connect(func(): _buy(c, price, func():
			Run.pool.append(id)
			_result("He wraps the %s in oilcloth and presses it into your hand." % d["name"])))
		out.append(c)
	return out


func _oath_cards(ids: Array) -> Array:
	var out := []
	for id in ids:
		var o: Dictionary = Defs.OATHS[id]
		var rar: Dictionary = Defs.RARITY[o.get("rarity", "common")]
		var c := ChoiceCard.make(o["name"], "%s Oath:  %s" % [rar["name"], o["short"]], 250.0)
		(c.get_child(0).get_child(0) as Label).add_theme_color_override("font_color", rar["color"])
		var price: int = Defs.MERCHANT_OATH_PRICE[o.get("rarity", "common")]
		_price(c, price)
		c.pressed.connect(func(): _buy(c, price, func():
			Run.oaths.append(id)
			_result("You swear the %s. He nods, as if he knew you would." % o["name"])))
		out.append(c)
	return out


## One purchase: the chosen card stays lit, the rest fade.
func _buy(_card: Button, price: int, then: Callable) -> void:
	if _bought or not Profile.spend_purse(price):
		return
	_bought = true
	for n in _shelves:   # the shelf gives way to the outcome and Onward
		n.visible = false
	AudioDirector.play_sfx("chime", -4.0)
	then.call()


## Mend: pick which bag die to give up.
func _mend() -> void:
	if _bought:
		return
	_step("\"Any die will do. I'll find it a home.\"  Which do you give up?",
		Run.bag_kinds().map(func(id): return [Run.die_name(id), "x%d in your bag" % Run.owned(id), func():
			_bought = false
			_buy(null, 0, func():
				Run.pool.erase(id)
				Run.loadout.erase(id)
				Run.heal(MEND)
				_result("You hand over the %s. The fire drinks deep." % Run.die_name(id)))]))


## Moth Dust: one face of one bag die gains a "+" (blank -> "+" -> "++"),
## for flame. A die takes it at most MOTH_DUST_MAX times; never on Ashes.
func _dust_card() -> Button:
	var c := ChoiceCard.make("Moth Dust", "Dust one face of a die in your bag:  it gains a \"+\".\n%d flame" % roundi(Defs.MOTH_DUST_FLAME), 250.0)
	c.pressed.connect(_moth_dust)
	var d: Label = c.get_child(0).get_child(1)
	if Run.flame <= Defs.MOTH_DUST_FLOOR:
		d.text = "He folds his wings over the jar.  \"Not tonight, friend. I like you alive.\""
		_grey(c)
	elif _dustable().is_empty():
		d.text = "\"Your dice are dusted as deep as they'll go.\""
		_grey(c)
	return c


## Bag entries that can still take dust.
func _dustable() -> Array:
	return Run.bag_kinds().filter(func(id): return Run.dust.get(id, []).size() < Defs.MOTH_DUST_MAX and not _faces_to_dust(id).is_empty())


## A die's faces that can take dust: [face, index of its first copy], one per kind.
func _faces_to_dust(id: String) -> Array:
	var out := []
	var seen := []
	var faces := Run.die_faces(id)
	for i in faces.size():
		var f: String = faces[i]
		if Defs.base_face(f) != "ashes" and Defs.face_levels(f) < 3 and not f in seen:
			seen.append(f)
			out.append([f, i])
	return out


func _moth_dust() -> void:
	if _bought:
		return
	_step("He unstoppers a jar of silver dust.  \"Which die, friend?\"",
		_dustable().map(func(id): return [Run.die_name(id), DawnScreen._tally(Run.die_faces(id)), func(): _dust_face(id)]))


func _dust_face(id: String) -> void:
	_step("\"And which face?\"", _faces_to_dust(id).map(func(e):
		var name: String = Defs.FACE_INFO[Defs.base_face(e[0])]["name"]
		return [name + "+".repeat(Defs.face_levels(e[0]) - 1), "becomes  " + name + "+".repeat(Defs.face_levels(e[0])), func():
			_bought = false
			_buy(null, 0, func():
				Run.flame = maxf(1.0, Run.flame - Defs.MOTH_DUST_FLAME)
				var tag := Run.dust_face(id, e[1])
				_result("He breathes the dust onto your die. It glitters, then settles: your %s." % Run.die_name(tag)))]))


## A second step (Mend, Moth Dust): the shelf waits greyed behind a row of
## choices. opts: [title, desc, Callable].
func _step(text: String, opts: Array) -> void:
	_bought = true
	_sub.text = text
	for n in _shelves:   # the shelf gives way to this choice
		n.visible = false
	for c in _row.get_children():
		c.queue_free()
	var made := []
	for o in opts:
		var c := ChoiceCard.make(o[0], o[1], 200.0)
		c.custom_minimum_size.y = 80
		c.pressed.connect(o[2])
		_row.add_child(c)
		made.append(c)
	_row.add_theme_constant_override("h_separation", 12)
	_row.add_theme_constant_override("v_separation", 12)
	_fit_cards(made)
	if not made.is_empty():
		made[0].grab_focus.call_deferred()
	if Run.autoplay and not made.is_empty():
		get_tree().create_timer(1.2).timeout.connect(made[0].emit_signal.bind("pressed"))


## Portrait: the merchant stands above his shop.
func _fit_screen() -> void:
	var tall := get_viewport_rect().size.y > get_viewport_rect().size.x
	var w := get_viewport_rect().size.x / (minf(_portrait_k(), 1.35) if tall else 1.0) - 40.0 - BAR
	_split.vertical = tall   # sized before fitting, or the old layout's width sticks
	_stall.custom_minimum_size = Vector2(w, 460) if tall else Vector2(320, 560)
	_sub.custom_minimum_size.x = minf(800.0, w)
	super._fit_screen()
	if tall:   # a little less zoom than other events: three cards must fit across
		var k := minf(_root.scale.x, 1.35)
		_root.scale = Vector2(k, k)
		_root.size = _fit / k


## A wide, rounded, lantern-coloured bar.
func _style_bar(bar: VScrollBar) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.35)
	track.set_corner_radius_all(int(BAR / 2))
	track.content_margin_left = BAR / 2
	track.content_margin_right = BAR / 2
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for st in [["grabber", 0.45], ["grabber_highlight", 0.7], ["grabber_pressed", 0.85]]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(LANTERN, st[1])
		g.set_corner_radius_all(int(BAR / 2) - 3)
		g.set_expand_margin_all(-3)
		bar.add_theme_stylebox_override(st[0], g)
	bar.custom_minimum_size.x = BAR


func _portrait_k() -> float:
	var v := get_viewport_rect().size
	return clampf(1.0 + (v.y / v.x - 1.0) * 0.9, 1.0, 1.8)


func _draw_ambient(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var ground := sz.y * 0.86
	Woods._silhouettes(ci, sz, ground - 30.0, 0.9, Color("#13121a", 0.55), 23.0, time)
	Woods._fog(ci, sz, ground - 44.0, time, 0.018)
	Woods._silhouettes(ci, sz, ground - 16.0, 1.2, Color("#0f0e15", 0.75), 51.0, time)


## Placeholder: lantern glow and a dashed frame where the merchant will stand.
func _draw_stall(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var c := sz * 0.5
	var flick := 1.0 + sin(time * 7.0) * 0.04 + sin(time * 13.0) * 0.02
	for k in 8:
		_ellipse(ci, c, Vector2(sz.x, sz.y) * (0.62 - k * 0.06) * flick, Color(LANTERN, 0.018 + k * 0.006))
	var r := Rect2(Vector2(16, 16), sz - Vector2(32, 32))
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b) / 18.0)
		for j in n:
			if j % 2 == 0:
				ci.draw_line(a.lerp(b, float(j) / n), a.lerp(b, float(j + 1) / n), Color(LANTERN, 0.5), 2.0)
	var f := ThemeDB.fallback_font
	ci.draw_string(f, Vector2(0, c.y + 8), "the merchant", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 22, Color(LANTERN, 0.6))
