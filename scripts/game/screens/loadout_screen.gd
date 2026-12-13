extends Control
## Before each night: fill the dice slots from the dice owned this run.
## Tap a die in the bag to put it in the first empty slot; tap a slot to
## empty it. The Faces dropdown narrows the bag to dice carrying any of the
## faces ticked in it. Modified dice (dusted, charred) are listed first, in
## their own section, which only shows once the bag holds one.

signal confirmed
signal oaths_requested

const Defs := preload("res://scripts/game/defs.gd")
const Style := preload("res://scripts/ui/ui_style.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const DieView := preload("res://scripts/ui/die_view.gd")
const DrawProxy := preload("res://scripts/ui/draw_proxy.gd")
const FaceFilter := preload("res://scripts/ui/face_filter.gd")


var _slots: Array = []        ## die id per slot, "" when empty
var _slot_row: HBoxContainer
var _filter: FaceFilter
var _grid: GridContainer
var _mod_grid: GridContainer   ## Modified Dice: dusted or charred bag entries
var _mod_head: Label
var _rest_head: Label
var _go: Button
var _count: Label
var _scroll: ScrollContainer
var _extra := 0.0   ## added card height when any die name needs two lines


const GATE_KIT := "_gates"   ## a slot traded for gates
const Board := preload("res://scripts/game/battle/board.gd")

var _forks := 0   ## forks on tonight's map, shown on the gate card


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.make_theme()
	_forks = Board.fork_count(Run.current_stop(), Run.layout_seed)
	_slots = _start_slots()

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 8)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var top := HBoxContainer.new()   # the heading, with the slot count beside it
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 18)
	root.add_child(top)

	var h := Label.new()
	h.text = "Choose tonight's dice"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 48)
	h.add_theme_color_override("font_color", Style.ACCENT)
	top.add_child(h)

	_count = Label.new()   # how many slots are filled
	_count.add_theme_font_size_override("font_size", 22)
	_count.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(_count)

	_slot_row = HBoxContainer.new()
	_slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_slot_row.add_theme_constant_override("separation", 18)
	root.add_child(_slot_row)

	var bag := Label.new()
	bag.text = "YOUR DICE"
	bag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bag.add_theme_color_override("font_color", Style.MUTE)
	bag.add_theme_font_size_override("font_size", 15)
	root.add_child(bag)

	var frow := HBoxContainer.new()
	frow.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(frow)
	_filter = FaceFilter.new(250.0)
	_filter.source = func(): return Run.bag_kinds()
	_filter.changed.connect(_refresh)
	_filter.opened.connect(func(open: bool):
		_grid.columns = 3 if open else 5
		_mod_grid.columns = _grid.columns)
	frow.add_child(_filter)

	# The bag, with the Faces panel opening beside it (never over it).
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	root.add_child(margin)
	var bagrow := HBoxContainer.new()
	bagrow.alignment = BoxContainer.ALIGNMENT_CENTER
	bagrow.add_theme_constant_override("separation", 16)
	margin.add_child(bagrow)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.follow_focus = true   # keyboard focus scrolls its card into view
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bagrow.add_child(scroll)
	bagrow.add_child(_filter.panel)
	var pad := MarginContainer.new()   # room inside the scroll's clip for the button glow
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(m, 16)
	scroll.add_child(pad)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(center)
	var sections := VBoxContainer.new()
	sections.add_theme_constant_override("separation", 6)
	center.add_child(sections)
	_mod_head = _section_head("MODIFIED DICE")
	sections.add_child(_mod_head)
	_mod_grid = _bag_grid()
	sections.add_child(_mod_grid)
	_rest_head = _section_head("DICE")
	sections.add_child(_rest_head)
	_grid = _bag_grid()
	sections.add_child(_grid)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 18)
	root.add_child(bottom)
	var oaths := Button.new()
	oaths.text = "Oaths"
	oaths.custom_minimum_size = Vector2(180, 58)
	oaths.pressed.connect(func(): oaths_requested.emit())
	bottom.add_child(oaths)
	_go = Button.new()
	_go.text = "Begin Night"
	_go.custom_minimum_size = Vector2(260, 58)
	_go.pressed.connect(_confirm)
	bottom.add_child(_go)

	_refresh()
	_go.grab_focus.call_deferred()
	if Run.autoplay:
		get_tree().create_timer(1.2).timeout.connect(_confirm)


static func _bag_grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	return g


## A small heading over a section of the bag.
static func _section_head(s: String) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_color_override("font_color", Style.MUTE)
	l.add_theme_font_size_override("font_size", 14)
	return l


## Last night's dice if still owned, topped up from the bag.
func _start_slots() -> Array:
	var out := []
	if Run.gates > Defs.GATES_FREE and _forks > Defs.GATES_FREE:   # kept the gate kit last night
		out.append(GATE_KIT)
	var keep: Array = Run.loadout
	if Run.autoplay:   # field the dice that feed the build
		keep = Run.pool.duplicate()
		keep.sort_custom(func(a, b): return Defs.ap_die_value(a) > Defs.ap_die_value(b))
	for id in keep:
		if out.count(id) < Run.owned(id) and out.size() < Defs.dice_slots(Run.night):
			out.append(id)
	for id in Run.pool:
		if out.size() < Defs.dice_slots(Run.night) and out.count(id) < Run.owned(id):
			out.append(id)
	while out.size() < Defs.dice_slots(Run.night):
		out.append("")
	return out


func _confirm() -> void:
	if Run.autoplay and not GATE_KIT in _slots and _forks > Defs.GATES_FREE and Run.rng.randf() < 0.5:
		_slots[_slots.size() - 1] = GATE_KIT   # autoplay trades half the time when forks outnumber gates
	if "" in _slots:
		return
	Run.gates = Defs.GATES_FREE + _slots.count(GATE_KIT) * Defs.GATES_PER_SLOT
	Run.loadout = _slots.filter(func(id): return id != GATE_KIT)
	Run.apply_loadout()
	AudioDirector.play_sfx("dice_roll", -6.0)
	confirmed.emit()


func _refresh() -> void:
	for c in _slot_row.get_children() + _grid.get_children() + _mod_grid.get_children():
		c.queue_free()
	_extra = 0.0
	for id in _bag_ids():
		if _name_lines(Run.die_name(id)).size() > 1:
			_extra = NAME_LINE
	var mods := _bag_ids().filter(Run.is_modified)
	_mod_head.visible = not mods.is_empty()
	_mod_grid.visible = not mods.is_empty()
	_rest_head.visible = not mods.is_empty()
	# Two rows of cards fit; the rest (and the section headings) scroll.
	_scroll.custom_minimum_size.y = 2 * (112 + _extra) + 40
	for i in _slots.size():
		_slot_row.add_child(_slot_button(i))
	for id in mods:
		_mod_grid.add_child(_bag_card(id))
	if _filter.filters.is_empty() and _forks > 0:
		_grid.add_child(_gate_card())
	for id in _bag_ids():
		if not Run.is_modified(id):
			_grid.add_child(_bag_card(id))
	_go.disabled = "" in _slots
	var filled := _slots.count("")
	_count.text = "%d / %d filled" % [_slots.size() - filled, _slots.size()]
	_count.add_theme_color_override("font_color", Style.ACCENT if filled == 0 else Style.MUTE)
	_go.text = "Begin Night" if not _go.disabled else "Fill every slot"


## Owned die kinds carrying any ticked face, those with the most of them first.
func _bag_ids() -> Array:
	return _filter.apply(Run.bag_kinds())


func _slot_button(i: int) -> Button:
	var id: String = _slots[i]
	var b := Button.new()
	b.custom_minimum_size = Vector2(170, 150)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func():
		if _slots[i] != "":
			_slots[i] = ""
			AudioDirector.play_sfx("tap", -8.0)
			_refresh())
	var art := DrawProxy.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw_fn = func(ci: CanvasItem):
		var c := Vector2(85, 62)
		if id == GATE_KIT:
			_draw_gate(ci, c, 1.6)
			_text(ci, "+%d Gate" % Defs.GATES_PER_SLOT, Vector2(0, 132), 170, 18, Style.FG)
		elif id == "":
			for k in 16:  # dashed outline of an empty slot
				var a0 := TAU * k / 16.0
				ci.draw_arc(c, 40, a0, a0 + TAU / 32.0, 4, Color(1, 1, 1, 0.3), 3.0, true)
			_text(ci, "Slot %d" % (i + 1), Vector2(0, 132), 170, 18, Style.MUTE)
		else:
			DieView.draw_die(ci, c, 76.0, Run.die_faces(id), 0, true, false, 0.0)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			_text(ci, Run.die_name(id), Vector2(0, 132), 170, 18, Style.FG)
	b.add_child(art)
	return b


## Trade one die slot for gates Char cobbles at the forks.
func _gate_card() -> Button:
	var used := GATE_KIT in _slots
	var b := Button.new()
	b.custom_minimum_size = Vector2(200, 112 + _extra)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func():
		var empty := _slots.find("")
		if used:
			_slots[_slots.find(GATE_KIT)] = ""
		elif empty != -1:
			_slots[empty] = GATE_KIT
		AudioDirector.play_sfx("tap", -8.0)
		_refresh())
	var art := DrawProxy.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw_fn = func(ci: CanvasItem):
		ci.draw_set_transform(Vector2(0, _extra * 0.5))
		ci.draw_set_transform(Vector2(0, _extra * 0.5))
		_draw_gate(ci, Vector2(44, 58), 1.0)
		_text(ci, "Cobble Gates", Vector2(82, 30), 116, 17, Style.FG, HORIZONTAL_ALIGNMENT_LEFT)
		ci.draw_multiline_string(Style.BODY_MEDIUM, Vector2(82, 50), "%d fork%s tonight. Trade a slot for +%d gate." % [_forks, "" if _forks == 1 else "s", Defs.GATES_PER_SLOT],
			HORIZONTAL_ALIGNMENT_LEFT, 112, 13, 3, Style.MUTE)
		var free := Defs.GATES_FREE + (1 if Run.fog_tracks else 0) + (1 if Run.field_burned else 0)   # Fog Cloud's wheel tracks; the Scarecrow's burning field
		_text(ci, "In use" if used else "%d gate%s free" % [free, "" if free == 1 else "s"], Vector2(82, 98), 116, 15,
			Style.ACCENT if used else Style.MUTE, HORIZONTAL_ALIGNMENT_LEFT)
	b.add_child(art)
	return b


static func _draw_gate(ci: CanvasItem, c: Vector2, k: float) -> void:
	var wood := Color("#c88a50")
	for x in [-22.0, 22.0]:
		ci.draw_line(c + Vector2(x, 26) * k, c + Vector2(x, -26) * k, wood.darkened(0.3), 7 * k, true)
	for y in [-14.0, 8.0]:
		ci.draw_line(c + Vector2(-30, y) * k, c + Vector2(30, y) * k, wood, 7 * k, true)
	ci.draw_line(c + Vector2(-20, 8) * k, c + Vector2(20, -14) * k, wood.darkened(0.15), 5 * k, true)


func _bag_card(id: String) -> Button:
	var used := _slots.count(id)
	var have := Run.owned(id)
	var b := Button.new()
	var owned_kinds: Array = [Run.die_base(id)] + ([Run.fused[id]["other"]] if Run.fused.has(id) else [])   # a fused die: both its kinds
	b.custom_minimum_size = Vector2(200, 112 + _extra + OWNED_LINE * (owned_kinds.size() - 1))
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func():
		var empty := _slots.find("")
		if empty != -1 and _slots.count(id) < Run.owned(id):
			_slots[empty] = id
		elif _slots.count(id) > 0:   # every copy in use: tap takes one back out
			_slots[_slots.rfind(id)] = ""
		AudioDirector.play_sfx("tap", -8.0)
		_refresh())
	var art := DrawProxy.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw_fn = func(ci: CanvasItem):
		var e := _extra
		DieView.draw_die(ci, Vector2(44, 56 + e * 0.5), 54.0, Run.die_faces(id), 0, false, false, 0.0)
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		# A long name wraps to a second line; every card grows to match.
		var lines := _name_lines(Run.die_name(id))
		var y0 := 30.0 + (e - (lines.size() - 1) * NAME_LINE) * 0.5
		for k in lines.size():
			_text(ci, lines[k], Vector2(82, y0 + k * NAME_LINE), 116, 17, Style.FG, HORIZONTAL_ALIGNMENT_LEFT)
		ci.draw_set_transform(Vector2(0, e))
		# Face tally: one small icon per face kind with its count, squeezed to fit.
		var kinds := Defs.DIE_FACES.filter(func(f): return Defs.face_count(Run.die_faces(id), f) > 0)
		var step := minf(36.0, 112.0 / maxf(kinds.size(), 1))
		var x := 84.0
		for f in kinds:
			var n: int = Defs.face_count(Run.die_faces(id), f)
			Icons.draw(ci, f, Vector2(x + 9, 54), 20.0 if step >= 34 else 17.0, Color(Defs.FACE_INFO[f]["color"]))
			_text(ci, "%d" % n, Vector2(x + (19 if step >= 34 else 16), 61), 16, 16, Style.FG, HORIZONTAL_ALIGNMENT_LEFT)
			x += step
		_text(ci, "In use %d  ·  %d left" % [used, have - used], Vector2(82, 86), 116, 15,
			Style.ACCENT if used > 0 else Style.MUTE, HORIZONTAL_ALIGNMENT_LEFT)
		# Copies of its kind owned against the cap, modified ones included: a die
		# leaves the Dawn Offerings at MAX_DIE_COPIES. A fused die counts for
		# both of its kinds, so it gets a line for each ("Blazing 1 / 3").
		for k in owned_kinds.size():
			var n := Run.copies(owned_kinds[k])
			var capped := n >= Defs.MAX_DIE_COPIES
			var label: String = "Owned" if owned_kinds.size() == 1 else Defs.DICE[owned_kinds[k]]["name"].trim_suffix(" Die")
			_text(ci, ("%s %d / %d" % [label, n, Defs.MAX_DIE_COPIES]) if n <= Defs.MAX_DIE_COPIES else "%s %d" % [label, n],
				Vector2(82, 104 + OWNED_LINE * k), 116, 15, Style.MUTE.lerp(Style.ACCENT, 0.5) if capped else Style.MUTE, HORIZONTAL_ALIGNMENT_LEFT)
	b.add_child(art)
	return b


const NAME_LINE := 20.0
const OWNED_LINE := 18.0   ## a fused die's second "Owned" line


## A die name split into lines that fit a bag card (at most two).
static func _name_lines(s: String) -> Array:
	var font := Style.BODY_MEDIUM
	if font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x <= 116:
		return [s]
	var words := s.split(" ")
	for i in range(words.size() - 1, 0, -1):
		var a := " ".join(words.slice(0, i))
		if font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x <= 116:
			return [a, " ".join(words.slice(i))]
	return [s]


static func _text(ci: CanvasItem, s: String, at: Vector2, w: float, px: int, col: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	ci.draw_string(Style.BODY_MEDIUM, at, s, align, w, px, col)
