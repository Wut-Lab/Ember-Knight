extends "res://scripts/game/road_event.gd"
## Road event: the Merchant (DRAFT layout; his look is still to be designed).
## Guaranteed after night 6; a 25% second visit (not wired yet). One purchase,
## then he packs up: a die from 3, an Oath from 3, or trade a bag die for flame.
## Not live until its id is in Defs.MERCHANTS_LIVE.

const DieView := preload("res://scripts/game/die_view.gd")
const Woods := preload("res://scripts/game/woods_event.gd")
const DawnScreen := preload("res://scripts/game/dawn_screen.gd")
const SHELF := 3        ## dice and Oaths on the shelf
const MEND := 15.0      ## flame for trading away a die
const LANTERN := Color("#ffcf7a")

const BAR := 30.0       ## scroll bar width: thick enough to grab with a thumb
var _scroll: ScrollContainer
var _split: BoxContainer   ## merchant | shop (side by side; stacked in portrait)
var _stall: Control        ## the merchant's space (placeholder)
var _shop: VBoxContainer
var _cards: Array = []
var _rows: Array = []   ## each shelf's cards, fitted to their own tallest
var _bought := false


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
	_shop.add_theme_constant_override("separation", 10)
	_shop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split.add_child(_shop)
	var h := Label.new()
	h.text = "Merchant"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 50)
	h.add_theme_color_override("font_color", LANTERN)
	_shop.add_child(h)
	_sub = Label.new()
	_sub.text = "A lantern-hung cart waits by the road. \"One thing each, traveller. Choose well.\""
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.custom_minimum_size.x = 800
	_sub.add_theme_font_size_override("font_size", 21)
	_shop.add_child(_sub)
	_row = HFlowContainer.new()   # unused shelf slot road_event expects; holds the result card
	_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf("DICE", _die_cards(_stock_dice()))
	_shelf("OATHS", _oath_cards(_stock_oaths()))
	var mend := ChoiceCard.make("Mend", "Trade a die from your bag:  +%d flame" % roundi(MEND), 390.0)
	mend.pressed.connect(_mend)
	var leave := ChoiceCard.make("Ride On", "Tip your hat and keep going.", 390.0)
	leave.pressed.connect(func(): _buy(leave, func(): _result("You tip your hat and ride on.")))
	_shelf("", [mend, leave])
	_shop.add_child(_row)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", Style.MUTE)
	_status.add_theme_font_size_override("font_size", 20)
	_shop.add_child(_status)
	_update_status()
	_fit_rows()
	if not _cards.is_empty():
		_cards[0].grab_focus.call_deferred()
	if Run.autoplay:
		var pick: Button = _cards[Run.rng.randi() % _cards.size()]
		get_tree().create_timer(1.2).timeout.connect(pick.emit_signal.bind("pressed"))


func _stock_dice() -> Array:
	var open := Defs.MERCHANT_DICE.filter(func(id): return Run.pool.count(id) < Defs.MAX_DIE_COPIES)
	open.shuffle()
	return open.slice(0, SHELF)


func _stock_oaths() -> Array:
	var open := Defs.MERCHANT_OATHS.filter(func(id): return not Run.has_oath(id))
	open.shuffle()
	return open.slice(0, SHELF)


## A labelled shelf of cards.
func _shelf(title: String, cards: Array) -> void:
	if title != "":
		var lab := Label.new()
		lab.text = title
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_color_override("font_color", Style.MUTE)
		lab.add_theme_font_size_override("font_size", 18)
		_shop.add_child(lab)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 16)
	row.add_theme_constant_override("v_separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in cards:
		c.custom_minimum_size.y = 0
		row.add_child(c)
		_cards.append(c)
	_shop.add_child(row)
	_rows.append(cards)


## Each shelf's cards grow to its tallest text (not the whole screen's).
func _fit_rows() -> void:
	await get_tree().process_frame
	for cards in _rows:
		var need := 64.0
		for c in cards:
			need = maxf(need, (c.get_child(0) as Control).get_combined_minimum_size().y + 20.0)
		for c in cards:
			c.custom_minimum_size.y = need


func _die_cards(ids: Array) -> Array:
	var out := []
	for id in ids:
		var d: Dictionary = Defs.DICE[id]
		var c := ChoiceCard.make(d["name"], DawnScreen._tally(d["faces"]), 250.0)
		var pic := DrawProxy.new()   # the die itself, above its name
		pic.custom_minimum_size = Vector2(0, 46)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var faces: Array = d["faces"]
		pic.draw_fn = func(ci): DieView.draw_die(ci, Vector2(ci.size.x / 2, 24), 38.0, faces, 0, false, false, _t)
		c.get_child(0).add_child(pic)
		c.get_child(0).move_child(pic, 0)
		c.pressed.connect(func(): _buy(c, func():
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
		c.pressed.connect(func(): _buy(c, func():
			Run.oaths.append(id)
			_result("You swear the %s. He nods, as if he knew you would." % o["name"])))
		out.append(c)
	return out


## One purchase: the chosen card stays lit, the rest fade.
func _buy(card: Button, then: Callable) -> void:
	if _bought:
		return
	_bought = true
	for c in _cards:
		c.disabled = true
		c.modulate.a = 1.0 if c == card else 0.35
	AudioDirector.play_sfx("chime", -4.0)
	then.call()


## Mend: pick which bag die to give up.
func _mend() -> void:
	if _bought:
		return
	var kinds := []
	for id in Run.pool:
		if not id in kinds:
			kinds.append(id)
	_sub.text = "\"Any die will do. I'll find it a home.\"  Which do you give up?"
	for c in _row.get_children():
		c.queue_free()
	var opts := []
	for id in kinds:
		var c := ChoiceCard.make(Defs.DICE[id]["name"], "x%d in your bag" % Run.pool.count(id), 190.0)
		c.pressed.connect(func():
			for o in opts:
				o.queue_free()
			_bought = false
			_buy(null, func():
				Run.pool.erase(id)
				Run.heal(MEND)
				_result("You hand over the %s. The fire drinks deep." % Defs.DICE[id]["name"])))
		_row.add_child(c)
		opts.append(c)
	for c in _cards:   # the shelf waits behind the choice
		c.disabled = true
		c.modulate.a = 0.35
	_bought = true
	if Run.autoplay:
		get_tree().create_timer(1.2).timeout.connect(opts[0].emit_signal.bind("pressed"))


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
