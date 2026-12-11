extends "res://scripts/game/events/road_event.gd"
## The Merchant (his look is still to be designed). Always on the road right
## after night 6; sometimes a second, smaller visit later (run_screen books it).
## One choice, then he packs up: a die, an Oath (Essence from the run's purse),
## Moth Dust (flame), Mend (a bag die for flame), or ride on.

const DieView := preload("res://scripts/ui/die_view.gd")
const Woods := preload("res://scripts/game/events/woods_event.gd")
const DawnScreen := preload("res://scripts/game/screens/dawn_screen.gd")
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
var second := false     ## his second visit: lighter shelves (one die, one Oath)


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
	_shelf("", [mend, _dust_card(), leave])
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
	_stall.custom_minimum_size = Vector2(w, 640) if tall else Vector2(320, 560)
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


## The merchant's corner: his cart and the moth-folk merchant, scaled to
## fit the stall (tall beside the shop; wide above it in portrait).
func _draw_stall(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var k := minf(sz.x / 345.0, sz.y / 430.0)
	var o := Vector2(sz.x * 0.5 + 45.0 * k, sz.y * 0.5 + 160.0 * k)   # ground; nudged right, as the cart reaches further left than he does
	ci.draw_set_transform(o, 0.0, Vector2(k, k))
	draw_scene(ci, time)
	ci.draw_set_transform(Vector2.ZERO)


const MOON := Color("#8fa6c8")       ## moonlight on right-hand edges
const FUR := Color("#d8c3a0")
const FUR_DARK := Color("#8a7255")
const WING := Color("#8a7088")
const WING_DARK := Color("#4c3a52")
const WOOD := Color("#6b4a32")
const WOOD_DARK := Color("#43301f")
const INK := Color("#1a1420")


## Everything in units around (0, 0) = the ground under the middle.
static func draw_scene(ci: CanvasItem, t: float) -> void:
	var flick := 1.0 + sin(t * 7.0) * 0.05 + sin(t * 13.0) * 0.03
	# Warm light pooled on the ground, the ground itself.
	for j in 7:
		_ellipse(ci, Vector2(-30, -4), Vector2(170 - j * 18, 26 - j * 2.5) * flick, Color(LANTERN, 0.025 + j * 0.008))
	_ellipse(ci, Vector2(-20, 2), Vector2(160, 12), Color(0, 0, 0, 0.35))
	# Long shadows thrown away from the moon (up and to the left, flat on the ground).
	_cast(ci, Vector2(-120, -2), Vector2(20, 2), 170.0, 0.4)   # the cart
	_cast(ci, Vector2(36, -2), Vector2(100, 2), 230.0, 0.45)   # the merchant
	_cart(ci, Vector2(-70, 0), t)
	_moth(ci, Vector2(62, 0), t)
	_motes(ci, t)


## A shadow lying on the ground: a footprint from a to b, stretched up-left
## by `length` (the ground is seen from above, so it's squashed flat).
static func _cast(ci: CanvasItem, a: Vector2, b: Vector2, length: float, alpha: float) -> void:
	var dir := Vector2(-0.62, -0.16) * length
	for j in 4:   # soft: a few layers, the far end fading
		var f := 1.0 - j * 0.22
		ci.draw_colored_polygon(PackedVector2Array([a, b, b + dir * f + Vector2(-10, 0), a + dir * f]), Color(0, 0, 0, alpha * 0.6))


## A rounded upright (post, arm, staff): dark left half, lit right edge.
static func _cyl(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var n := (b - a).orthogonal().normalized()
	if n.x > 0:
		n = -n   # n points left
	ci.draw_line(a, b, col, w, true)
	ci.draw_line(a + n * w * 0.25, b + n * w * 0.25, col.darkened(0.35), w * 0.5, true)
	ci.draw_line(a - n * w * 0.38, b - n * w * 0.38, Color(MOON, 0.45), maxf(1.0, w * 0.22), true)


## A two-wheeled pedlar's cart: wooden bed (front face + lit top), posts,
## a scalloped canopy, goods, and lanterns swinging from the canopy's edge.
static func _cart(ci: CanvasItem, at: Vector2, t: float) -> void:
	var d := Vector2(16, -10)   # depth: the far side, up and to the right
	var bed := Rect2(at + Vector2(-92, -96), Vector2(150, 34))
	# Posts (far ones first, dimmer).
	for x: float in [-86.0, 50.0]:
		_cyl(ci, at + Vector2(x, -96) + d, at + Vector2(x, -232) + d, 5.0, WOOD_DARK)
	# Goods on the bed: jars of dust, bone dice, a bottle.
	var goods := [[-70.0, "jar"], [-44.0, "die"], [-24.0, "bottle"], [-2.0, "jar"], [22.0, "die"], [38.0, "bottle"]]
	for g in goods:
		var gx: float = g[0]
		var base := at + Vector2(gx, -96) + d * 0.5
		match g[1]:
			"jar":
				_ellipse(ci, base + Vector2(2, 0), Vector2(9, 2.5), Color(0, 0, 0, 0.35))
				ci.draw_rect(Rect2(base + Vector2(-7, -18), Vector2(14, 18)), Color("#a9c4d8", 0.55))
				_ellipse(ci, base, Vector2(7, 2), Color("#a9c4d8", 0.55))
				ci.draw_rect(Rect2(base + Vector2(-7, -18), Vector2(4, 18)), Color(0, 0, 0, 0.25))
				ci.draw_line(base + Vector2(5, -16), base + Vector2(5, -2), Color(1, 1, 1, 0.4), 1.2)
				ci.draw_rect(Rect2(base + Vector2(-7, -22), Vector2(14, 4)), WOOD)
				_ellipse(ci, base + Vector2(0, -22), Vector2(7, 2), WOOD.lightened(0.2))
				for m in 4:   # the dust inside, glinting
					var p := base + Vector2(-4 + m * 2.6, -4 - fmod(m * 5.3, 10.0))
					ci.draw_circle(p, 1.2, Color(1, 1, 1, 0.5 + 0.5 * sin(t * 3.0 + m)))
			"die":
				_ellipse(ci, base + Vector2(3, 0), Vector2(9, 2.5), Color(0, 0, 0, 0.35))
				ci.draw_rect(Rect2(base + Vector2(-7, -13), Vector2(13, 13)), Color("#c9b493"))
				ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-7, -13), base + Vector2(-3, -16), base + Vector2(10, -16), base + Vector2(6, -13)]), Color("#eadbc0"))
				ci.draw_colored_polygon(PackedVector2Array([base + Vector2(6, -13), base + Vector2(10, -16), base + Vector2(10, -3), base + Vector2(6, 0)]), Color("#9c8668"))
				ci.draw_circle(base + Vector2(-1, -7), 1.6, Color("#c0392b"))
			"bottle":
				_ellipse(ci, base + Vector2(2, 0), Vector2(7, 2), Color(0, 0, 0, 0.35))
				ci.draw_rect(Rect2(base + Vector2(-5, -16), Vector2(10, 16)), Color("#5b7a4a", 0.85))
				ci.draw_rect(Rect2(base + Vector2(-5, -16), Vector2(3, 16)), Color(0, 0, 0, 0.3))
				ci.draw_rect(Rect2(base + Vector2(-2, -23), Vector2(4, 7)), Color("#5b7a4a", 0.85))
				ci.draw_line(base + Vector2(3, -14), base + Vector2(3, -3), Color(1, 1, 1, 0.3), 1.5)
	# The bed: top face lit by the lanterns, front face in shadow, planks.
	ci.draw_colored_polygon(PackedVector2Array([bed.position, bed.position + d, Vector2(bed.end.x, bed.position.y) + d, Vector2(bed.end.x, bed.position.y)]), WOOD.lightened(0.15))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(bed.end.x, bed.position.y), Vector2(bed.end.x, bed.position.y) + d, bed.end + d, bed.end]), WOOD_DARK)
	ci.draw_rect(bed, WOOD)
	ci.draw_rect(Rect2(bed.position, Vector2(bed.size.x * 0.35, bed.size.y)), Color(0, 0, 0, 0.18))   # the shadowed left
	for y: float in [11.0, 22.0]:
		ci.draw_line(bed.position + Vector2(0, y), bed.position + Vector2(bed.size.x, y), WOOD_DARK, 1.5)
	ci.draw_line(Vector2(bed.end.x, bed.position.y) + d, bed.end + d, Color(MOON, 0.45), 1.5, true)
	ci.draw_line(bed.position + Vector2(0, 1), Vector2(bed.end.x, bed.position.y + 1), Color(LANTERN, 0.35), 1.5)   # lantern light on the lip
	_ellipse(ci, Vector2(bed.get_center().x, bed.end.y + 4), Vector2(78, 6), Color(0, 0, 0, 0.35))   # dark under the bed
	# Shafts resting on the ground, front posts.
	ci.draw_line(at + Vector2(-92, -70), at + Vector2(-150, -6), WOOD_DARK, 5.0, true)
	for x: float in [-86.0, 50.0]:
		_cyl(ci, at + Vector2(x, -96), at + Vector2(x, -232), 6.0, WOOD)
	# Wheel: rim, spokes, hub; moonlight on its right edge.
	var wc := at + Vector2(-24, -34)
	_ellipse(ci, wc + Vector2(4, 33), Vector2(18, 4), Color(0, 0, 0, 0.5))   # where it meets the ground
	ci.draw_arc(wc + Vector2(-5, -2), 32.0, 0, TAU, 40, Color("#2b1f14"), 7.0, true)   # the rim's far edge: the wheel has depth
	ci.draw_arc(wc, 32.0, 0, TAU, 40, WOOD_DARK, 7.0, true)
	ci.draw_arc(wc, 32.0, -1.1, 1.1, 16, Color(MOON, 0.5), 2.0, true)
	for s in 8:
		var a := s * TAU / 8.0
		ci.draw_line(wc, wc + Vector2(cos(a), sin(a)) * 30.0, WOOD, 3.0, true)
	ci.draw_circle(wc + Vector2(-2, -1), 7.0, Color("#2b1f14"))   # hub: a short drum
	ci.draw_circle(wc, 6.0, WOOD)
	ci.draw_circle(wc + Vector2(1.5, -1.5), 2.5, WOOD.lightened(0.25))
	# Canopy: a striped awning with a scalloped hem.
	var cl := at + Vector2(-100, -232)
	var cr := at + Vector2(66, -232)
	ci.draw_colored_polygon(PackedVector2Array([cl + Vector2(8, -34) + d, cr + Vector2(-8, -34) + d, cr, cl]), Color("#2f4a52"))
	var stripes := 6
	for s in stripes:
		if s % 2 == 0:
			var a0 := float(s) / stripes
			var a1 := float(s + 1) / stripes
			ci.draw_colored_polygon(PackedVector2Array([(cl + Vector2(8, -34) + d).lerp(cr + Vector2(-8, -34) + d, a0),
				(cl + Vector2(8, -34) + d).lerp(cr + Vector2(-8, -34) + d, a1), cl.lerp(cr, a1), cl.lerp(cr, a0)]), Color("#c9b48a"))
	ci.draw_colored_polygon(PackedVector2Array([cl, cl + Vector2(8, -34) + d, cl + Vector2(8, -34) + d + Vector2(0, 8), cl + Vector2(0, 8)]), Color(0, 0, 0, 0.3))
	# Lanterns on hooks under the flap, each swinging on its own.
	for l in [[-82.0, 0.0, 30.0], [-8.0, 1.7, 46.0], [54.0, 3.1, 26.0]]:
		_lantern(ci, at + Vector2(l[0], -222), l[2], sin(t * 1.6 + l[1]) * 0.12, t + l[1])
	# The valance: a flap of the same striped cloth hanging from the front edge,
	# its hem cut in scallops. Each tongue is one piece with its stripe (no
	# seams), shaded on the left, with its shadow falling on the dark behind.
	var drop := 10.0
	var tongues := []
	for s in stripes:   # one tongue per stripe, so the stripes run on down the flap
		var x0 := cl.lerp(cr, float(s) / stripes)
		var x1 := cl.lerp(cr, float(s + 1) / stripes)
		var r := (x1.x - x0.x) * 0.5
		var tongue := PackedVector2Array([x0, x1, x1 + Vector2(0, drop)])
		var hem := PackedVector2Array()
		for i in range(1, 12):   # the rounded hem, right to left
			var a := PI * i / 12.0
			hem.append(Vector2((x0.x + x1.x) * 0.5 + cos(a) * r, x0.y + drop + sin(a) * r * 0.9))
		tongue.append_array(hem)
		tongue.append(x0 + Vector2(0, drop))
		tongues.append([tongue, hem, x0, r, s])
	# Shadows first, all of them: the moon is up and to the right, so they fall
	# down and to the left, onto the dark behind (never onto the cloth itself).
	for tg in tongues:
		var shadow := PackedVector2Array()
		for q in tg[0]:
			shadow.append(q + Vector2(-2, 5))
		ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.45))
	for tg in tongues:
		var x0: Vector2 = tg[2]
		var r: float = tg[3]
		# The flap hangs upright, facing us: a shade darker than the roof, which faces the sky.
		var cloth := (Color("#c9b48a") if tg[4] % 2 == 0 else Color("#2f4a52")).darkened(0.12)
		ci.draw_colored_polygon(tg[0], cloth)
		ci.draw_colored_polygon(PackedVector2Array([x0, x0 + Vector2(r * 0.45, 0), x0 + Vector2(r * 0.45, drop + r * 0.75), x0 + Vector2(0, drop)]),
			Color(0, 0, 0, 0.18))   # each tongue curls a little: its left side turns away from the moon
		ci.draw_polyline(tg[1], Color(LANTERN, 0.4), 1.5, true)   # the hem, lit from below by the lanterns
	ci.draw_rect(Rect2(cl, Vector2(cr.x - cl.x, 3)), Color(0, 0, 0, 0.25))   # shade just under the roof's lip
	ci.draw_line(cl, cr, Color(0, 0, 0, 0.35), 2.0)   # the crease where it hangs from the roof
	ci.draw_line(cr + Vector2(-8, -34) + d, cr, Color(MOON, 0.4), 1.5, true)
	# The awning shades the back of the bed and the goods under it.
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-92, -96) + d, at + Vector2(58, -96) + d,
		at + Vector2(58, -112), at + Vector2(-92, -112)]), Color(0, 0, 0, 0.22))


## A hanging lantern: chain, cap, glowing glass, warm halo.
static func _lantern(ci: CanvasItem, hook: Vector2, drop: float, swing: float, t: float) -> void:
	var dir := Vector2(sin(swing), cos(swing))
	var c := hook + dir * drop
	var flick := 1.0 + sin(t * 9.0) * 0.06
	for j in 5:
		ci.draw_circle(c + Vector2(0, 6), (30.0 - j * 5.0) * flick, Color(LANTERN, 0.05 + j * 0.03))
	ci.draw_line(hook, c, Color("#2a2028"), 1.5, true)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(6, 0), c + Vector2(4, -4), c + Vector2(-4, -4)]), INK)
	ci.draw_rect(Rect2(c + Vector2(-6, 0), Vector2(12, 14)), Color("#ffe3a0"))
	ci.draw_rect(Rect2(c + Vector2(-6, 0), Vector2(4, 14)), Color("#e0a860"))
	ci.draw_rect(Rect2(c + Vector2(-6, 0), Vector2(12, 14)), INK, false, 1.5)
	ci.draw_line(c + Vector2(0, 0), c + Vector2(0, 14), Color(INK, 0.6), 1.0)
	ci.draw_rect(Rect2(c + Vector2(-7, 14), Vector2(14, 3)), INK)


## The moth-folk merchant: folded dusty wings worn like a cloak, a fur ruff,
## a pedlar's sash, great dark eyes with the lantern caught in them, and
## feathery antennae. One hand holds a jar of moth dust; the other leans on a
## lantern staff.
static func _moth(ci: CanvasItem, feet: Vector2, t: float) -> void:
	var breathe := sin(t * 1.3) * 1.5
	_ellipse(ci, feet + Vector2(6, 2), Vector2(54, 9), Color(0, 0, 0, 0.45))
	_ellipse(ci, feet + Vector2(2, 1), Vector2(30, 5), Color(0, 0, 0, 0.45))   # darkest right under him
	# Staff (behind the right wing): a crook with a lantern hanging from it.
	var sb := feet + Vector2(66, 0)
	var stop := feet + Vector2(64, -236)
	_ellipse(ci, sb + Vector2(2, 0), Vector2(6, 2), Color(0, 0, 0, 0.5))
	_cyl(ci, sb, stop, 5.0, WOOD)
	ci.draw_arc(stop + Vector2(12, 0), 12.0, PI, TAU, 10, WOOD_DARK, 5.0, true)
	_lantern(ci, stop + Vector2(24, 2), 16.0, sin(t * 1.4 + 0.6) * 0.1, t + 2.0)
	# Legs: thin, dark, jointed; little clawed feet.
	for side: float in [-1.0, 1.0]:
		var hip := feet + Vector2(side * 11, -52)
		var knee := feet + Vector2(side * 15, -26)
		ci.draw_line(hip, knee, INK, 5.0, true)
		ci.draw_line(knee, feet + Vector2(side * 12, -2), INK, 4.0, true)
		ci.draw_line(feet + Vector2(side * 12, -2), feet + Vector2(side * 20, 0), INK, 3.0, true)
	# Wings, folded down the back like a cloak (far/left side in shadow).
	var sh := feet + Vector2(0, -186 + breathe)
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		var outline := [Vector2(4, 0), Vector2(30, 10), Vector2(56, 40), Vector2(70, 90), Vector2(72, 130), Vector2(64, 160), Vector2(48, 172), Vector2(30, 164), Vector2(14, 150), Vector2(4, 120)]
		for p in outline:
			pts.append(sh + Vector2(p.x * side, p.y))
		var under := PackedVector2Array()
		for p in pts:
			under.append(p + Vector2(-3, 4))
		ci.draw_colored_polygon(under, Color("#2e2233"))   # the wing's edge: it has thickness
		ci.draw_colored_polygon(pts, WING_DARK if side < 0 else WING)
		ci.draw_colored_polygon(PackedVector2Array([sh + Vector2(4 * side, 0), sh + Vector2(30 * side, 10), sh + Vector2(22 * side, 60),
			sh + Vector2(14 * side, 150), sh + Vector2(4 * side, 120)]), Color(0, 0, 0, 0.28))   # in the fold, against the body
		if side < 0:   # the lanterns' warm light on the edge facing the cart
			var warm := PackedVector2Array()
			for i in range(2, 8):
				warm.append(sh + Vector2(outline[i].x * side, outline[i].y))
			ci.draw_polyline(warm, Color(LANTERN, 0.35), 2.0, true)
		# Pale band near the edge, and scallops along the hem.
		var band := PackedVector2Array()
		for i in range(2, 9):
			band.append(sh + Vector2(outline[i].x * side * 0.86, outline[i].y * 0.97))
		ci.draw_polyline(band, Color("#c9b4b8", 0.35 if side < 0 else 0.55), 3.0, true)
		for i in 4:
			var p := sh + Vector2((62 - i * 12) * side, 166 - i * 4)
			ci.draw_circle(p, 5.0, (WING_DARK if side < 0 else WING).lightened(0.1))
		for v in 4:   # veins fanning from the shoulder
			var tip := sh + Vector2((24 + v * 14) * side, 150 - v * 10)
			ci.draw_line(sh + Vector2(6 * side, 8), tip, Color(INK, 0.22), 1.5, true)
		# The eye-spot: an amber ring round a dark pupil, a pale glint.
		var eye := sh + Vector2(42 * side, 96)
		ci.draw_circle(eye, 13.0, Color("#c8873e") if side > 0 else Color("#8a5a2e"))
		ci.draw_circle(eye, 8.0, INK)
		ci.draw_circle(eye + Vector2(-2, -3), 2.5, Color(1, 1, 1, 0.5 if side > 0 else 0.25))
		if side > 0:   # moonlight down the right wing's outer edge
			var rim := PackedVector2Array()
			for i in range(1, 7):
				rim.append(sh + Vector2(outline[i].x, outline[i].y))
			ci.draw_polyline(rim, Color(MOON, 0.55), 2.0, true)
	# Body: a furry thorax and a banded abdomen under a pedlar's sash.
	var chest := feet + Vector2(0, -150 + breathe)
	ci.draw_colored_polygon(PackedVector2Array([chest + Vector2(-26, -26), chest + Vector2(26, -26), chest + Vector2(30, 40),
		chest + Vector2(18, 100), chest + Vector2(-18, 100), chest + Vector2(-30, 40)]), FUR)
	ci.draw_colored_polygon(PackedVector2Array([chest + Vector2(-26, -26), chest + Vector2(-8, -26), chest + Vector2(-10, 100),
		chest + Vector2(-18, 100), chest + Vector2(-30, 40)]), FUR_DARK)
	ci.draw_colored_polygon(PackedVector2Array([chest + Vector2(-8, -26), chest + Vector2(2, -26), chest + Vector2(-2, 100), chest + Vector2(-10, 100)]),
		FUR.lerp(FUR_DARK, 0.5))   # the turn from shadow to light: it's round
	ci.draw_colored_polygon(PackedVector2Array([chest + Vector2(12, -24), chest + Vector2(20, -24), chest + Vector2(22, 40), chest + Vector2(12, 96), chest + Vector2(8, 96), chest + Vector2(14, 40)]),
		FUR.lightened(0.12))   # its lit flank
	for i in 10:   # fur strokes
		var p := chest + Vector2(-18 + fmod(i * 13.7, 40.0), -12 + fmod(i * 9.1, 50.0))
		ci.draw_line(p, p + Vector2(2, 6), Color(FUR_DARK, 0.45), 1.2, true)
	for b in 4:   # bands on the abdomen
		var y := 52.0 + b * 12.0
		ci.draw_line(chest + Vector2(-26 + b * 2, y), chest + Vector2(26 - b * 2, y), Color(FUR_DARK, 0.7), 2.0, true)
	ci.draw_line(chest + Vector2(26, -26), chest + Vector2(30, 40), Color(MOON, 0.5), 1.5, true)
	# The sash, across from the right shoulder, with a pouch and a brass buckle.
	ci.draw_line(chest + Vector2(24, -20), chest + Vector2(-24, 44), Color("#7a2f2f"), 9.0, true)
	ci.draw_rect(Rect2(chest + Vector2(-30, 38), Vector2(20, 18)), Color("#5a3a26"))
	ci.draw_rect(Rect2(chest + Vector2(-30, 38), Vector2(20, 6)), Color("#43301f"))
	ci.draw_circle(chest + Vector2(-2, 14), 3.5, Color("#d8a84a"))
	_ellipse(ci, chest + Vector2(2, -12), Vector2(30, 9), Color(0, 0, 0, 0.3))   # the ruff's shadow on the chest
	# A big fur ruff at the neck.
	for row in 2:
		for i in 15:
			var a := PI + i * PI / 14.0
			var p := chest + Vector2(cos(a) * (32 - row * 8), -24 + sin(a) * -7 - row * 6)
			var col := FUR.lightened(0.15 - row * 0.05) if cos(a) > -0.3 else FUR_DARK.lightened(0.1)
			ci.draw_circle(p, 8.5 - row * 1.5, col)
	# Arms (rounded): the left hand holds up a jar of glittering dust; the right rests on the staff.
	var ls := chest + Vector2(-24, -12)
	var lh := chest + Vector2(-34, 30)
	_cyl(ci, ls, chest + Vector2(-40, 12), 7.0, FUR_DARK)
	_cyl(ci, chest + Vector2(-40, 12), lh, 6.0, FUR_DARK)
	var jar := lh + Vector2(0, -16)
	for j in 4:
		ci.draw_circle(jar, 18.0 - j * 4.0, Color("#cfe0ff", 0.05 + j * 0.03))
	ci.draw_rect(Rect2(jar + Vector2(-8, -10), Vector2(16, 20)), Color("#a9c4d8", 0.6))
	ci.draw_rect(Rect2(jar + Vector2(-8, -14), Vector2(16, 5)), WOOD)
	for m in 6:
		ci.draw_circle(jar + Vector2(-5 + fmod(m * 3.7, 10.0), 7 - fmod(m * 4.1, 14.0)), 1.3, Color(1, 1, 1, 0.45 + 0.55 * sin(t * 4.0 + m * 1.3)))
	ci.draw_circle(lh, 5.0, FUR_DARK)
	var rs := chest + Vector2(24, -12)
	var rh := Vector2(feet.x + 64, chest.y + 18)
	_cyl(ci, rs, chest + Vector2(42, 8), 7.0, FUR)
	_cyl(ci, chest + Vector2(42, 8), rh, 6.0, FUR)
	ci.draw_circle(rh, 5.0, FUR)
	# Head: round and fuzzy, tilted kindly; big dark eyes with the lantern in them.
	var head := feet + Vector2(4, -212 + breathe)
	_ellipse(ci, head + Vector2(2, 24), Vector2(24, 7), Color(0, 0, 0, 0.35))   # the head's shadow on the ruff
	ci.draw_circle(head, 28.0, FUR_DARK)   # the shadowed left ...
	ci.draw_circle(head + Vector2(4, -1), 25.0, FUR)   # ... and the lit face
	ci.draw_circle(head + Vector2(10, -10), 11.0, Color(FUR.lightened(0.2), 0.6))   # a soft highlight: it's a sphere
	ci.draw_arc(head, 27.0, PI * 0.7, PI * 1.25, 12, Color(LANTERN, 0.35), 2.0, true)   # warm light from the cart
	for i in 9:   # fuzz around the crown
		var a := -PI + 0.15 + i * (PI - 0.3) / 8.0
		ci.draw_circle(head + Vector2(cos(a), sin(a)) * 26.0, 6.0, FUR if cos(a) > -0.3 else FUR_DARK)
	ci.draw_arc(head, 28.0, -1.2, 0.6, 14, Color(MOON, 0.55), 2.0, true)
	for side: float in [-1.0, 1.0]:
		var e := head + Vector2(side * 12, 2)
		var pts := PackedVector2Array()
		for i in 20:
			var a := i * TAU / 20.0
			pts.append(e + Vector2(cos(a) * 10.5, sin(a) * 13.0))
		ci.draw_colored_polygon(pts, INK)
		ci.draw_circle(e + Vector2(-3, -5), 3.2, Color("#ffd9a0", 0.9))   # the lantern, caught
		ci.draw_circle(e + Vector2(3, 4), 1.4, Color(1, 1, 1, 0.35))
	# Feathery antennae: a curved spine with fronds, twitching now and then.
	for side: float in [-1.0, 1.0]:
		var twitch := sin(t * 2.3 + side) * 0.06 + (0.12 if fmod(t + side * 1.7, 6.0) < 0.25 else 0.0)
		var root := head + Vector2(side * 10, -24)
		var prev := root
		for i in 12:
			var u := (i + 1) / 12.0
			var a := -PI / 2 + side * (0.25 + u * 0.95 + twitch)
			var p := prev + Vector2(cos(a), sin(a)) * 5.5
			ci.draw_line(prev, p, FUR_DARK, 2.5, true)
			var fl := 9.0 * sin(u * PI) + 2.0
			var n := Vector2(cos(a + PI / 2), sin(a + PI / 2))
			ci.draw_line(p, p + n * fl + Vector2(cos(a), sin(a)) * 3.0, Color(FUR, 0.85), 1.2, true)
			ci.draw_line(p, p - n * fl + Vector2(cos(a), sin(a)) * 3.0, Color(FUR, 0.85), 1.2, true)
			prev = p


## Moth dust drifting up through the lantern light.
static func _motes(ci: CanvasItem, t: float) -> void:
	for i in 18:
		var s := float(i) * 12.9898
		var x := fmod(s * 37.0, 300.0) - 160.0 + sin(t * 0.7 + i) * 8.0
		var life := fmod(t * (0.12 + fmod(s, 0.08)) + fmod(s * 0.31, 1.0), 1.0)
		var y := -40.0 - life * 260.0
		var a := sin(life * PI) * (0.4 + 0.4 * sin(t * 5.0 + i))
		ci.draw_circle(Vector2(x, y), 1.4, Color(1.0, 0.95, 0.8, maxf(a, 0.0)))
