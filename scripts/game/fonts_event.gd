extends "res://scripts/game/friend_event.gd"
## Road event: Four Fonts in the Forest (friendly, once per run; pairs with
## keeper_event.gd). One font per final boss. Offer Defs.FONT_COST flame at one:
## that boss leaves the final pool (if it was the one waiting, another is drawn),
## Char swears its Oath, and the other three fonts crumble. Or walk away.
## The font of the boss actually waiting flickers unevenly: a hint for sharp eyes.
## Met the Font-Keeper first: she's here, points out the waiting boss's font,
## and Rest Under the Tree (a free reroll on wave 1 tonight) replaces Walk Away.
## Flags left for the partner: "font_offered" (boss id), "font_banished_waiting" (bool).

var _bosses: Array = []    ## final boss ids, one per font, left to right
var _chosen := -1          ## font offered to (-1: none yet / walked away)
var _crumble := 0.0        ## 0..1: the other fonts falling apart
var _flare := 0.0          ## the chosen font's burst
var _rested := false       ## rested with the Font-Keeper instead of offering


func _init() -> void:
	id = "fonts"
	partner = "keeper"


func _ready() -> void:
	_bosses = Defs.BOSS_POOLS[Defs.LEGS - 1].duplicate()
	var options := []
	for i in _bosses.size():
		var b: String = _bosses[i]
		var oath_id: String = Defs.FONT_OATHS.get(b, "")
		var what: String = Defs.OATHS[oath_id]["short"] if Defs.OATHS.has(oath_id) else "(Oath to come)"
		options.append([font_name(b), "−%d flame. %s"
			% [roundi(Defs.FONT_COST), what], _offer.bind(i)])
	var intro := "In the distance, a light can be seen. It's hidden, but it's there. As you come closer, you notice four fonts, each with its own distinct glow, sitting side by side under a twisted tree. Beneath each, a small offering pan."
	if partner_met():   # the Font-Keeper is here, and knows who waits
		var w := waiting_boss()
		intro += ("\n\nThe hooded woman from the tree is here. She points to the %s. \"That light burns at the very end of your road,\" she says softly."
			% font_name(w)) if w != "" else ""
		options.append(["Rest a While", "Rest under the tree. A free reroll on wave 1 tonight.", _rest])
	else:
		options.append(["Walk Away", "Leave the fonts to their glow. Nothing gained, nothing lost.", _walk])
	_build("Four Fonts in the Forest", Color("#e6d6ff"), intro, options)


## The final boss waiting at the end of this run's road ("" if not rolled).
static func waiting_boss() -> String:
	return Run.bosses[Defs.LEGS - 1] if Run.bosses.size() >= Defs.LEGS else ""


## A font's name: a vague hint at its boss, never the boss's name (Defs.FONT_NAMES).
static func font_name(boss: String) -> String:
	return Defs.FONT_NAMES.get(boss, "Nameless Font")


func _offer(i: int) -> void:
	_chosen = i
	_flare = 1.0
	var b: String = _bosses[i]
	var oath_id: String = Defs.FONT_OATHS.get(b, "")
	Run.flame = maxf(1.0, Run.flame - Defs.FONT_COST)
	if Defs.OATHS.has(oath_id) and not Run.has_oath(oath_id):
		Run.oaths.append(oath_id)
		if oath_id == "ash_queen":   # the Ash Queen's Oath brings its die
			Run.pool.append(Defs.ASH_QUEEN_DIE)
	var last := Defs.LEGS - 1
	var was_waiting: bool = Run.bosses.size() > last and Run.bosses[last] == b
	if was_waiting:   # draw another final boss from the three left
		var rest := _bosses.filter(func(x): return x != b)
		Run.bosses[last] = rest[Run.rng.randi() % rest.size()]
	set_flag("font_offered", b)
	set_flag("font_banished_waiting", was_waiting)
	AudioDirector.play_sfx("chime", -2.0)
	var line := ("The pan drinks your offering (−%d flame). The %s blazes, and the other three crumble to dust. You swear the %s."
		% [roundi(Defs.FONT_COST), font_name(b), Defs.OATHS[oath_id]["name"] if Defs.OATHS.has(oath_id) else "Oath (to come)"])
	if was_waiting:
		line += "\n\nFar down the road, something loses its way."
	_result(line)


func _rest() -> void:
	Run.keeper_first_rerolls += 1
	_rested = true
	AudioDirector.play_sfx("chime", -6.0)
	_result("You sit with your back to the twisted tree while she hums to the fonts. When you rise, your hands feel steadier. (+1 reroll on wave 1 tonight)")


func _walk() -> void:
	_result("You leave the fonts glowing under their tree. When you look back, the light is gone.")


func _process(delta: float) -> void:
	if _chosen >= 0:
		_crumble = minf(1.0, _crumble + delta * 0.8)
		_flare = maxf(0.0, _flare - delta * 0.6)
	super(delta)


## The color of a boss's font: its health bar color.
func _font_color(i: int) -> Color:
	return Defs.SPIRITS[_bosses[i]]["bar_color"]


## A dark wood: trunks in the gloom, faint motes in the four colors.
func _draw_ambient(ci: CanvasItem, sz: Vector2, time: float) -> void:
	for k in 9:   # far trunks
		var x := fposmod(k * 173.0, sz.x)
		ci.draw_rect(Rect2(x, 0, 18.0 + (k % 3) * 8.0, sz.y), Color("#0b0a10", 0.5))
	for k in 24:
		var i := k % maxi(1, _bosses.size())
		if _chosen >= 0 and i != _chosen:
			continue
		var life := fposmod(time * (0.05 + 0.015 * (k % 4)) + k * 0.21, 1.0)
		var p := Vector2(fposmod(k * 211.0 + sin(time * 0.4 + k) * 40.0, sz.x), sz.y * (1.0 - life))
		ci.draw_circle(p, 2.0, Color(_font_color(i), 0.4 * (1.0 - life)))


## A twisted tree over four stone fonts, each glowing its boss's color.
func _draw_art(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var ground := sz.y - 6.0
	var cx := sz.x * 0.5
	draw_tree(ci, cx, ground)
	if _bosses.is_empty():
		return
	var waiting := waiting_boss()
	if partner_met():   # the Font-Keeper, by the tree, pointing at the waiting font
		var wi := _bosses.find(waiting)
		var tip = Vector2(cx + (wi - 1.5) * 96.0, sz.y - 58.0) if wi >= 0 and _chosen < 0 and not _rested else null
		draw_keeper(ci, Vector2(cx + 230.0, ground), time, tip)
		if tip != null:   # a soft ring of light where she points
			var r := 34.0 + 3.0 * sin(time * 3.0)
			ci.draw_arc(tip + Vector2(0, 8), r, 0.0, TAU, 40, Color("#ffd9a0", 0.55), 2.0, true)
	for i in _bosses.size():
		var x := cx + (i - 1.5) * 96.0
		var col := _font_color(i)
		var gone := _chosen >= 0 and i != _chosen
		var fall := _crumble if gone else 0.0
		# glow: a steady breath, or an uneven flicker for the boss that's waiting
		var g := 0.8 + 0.2 * sin(time * 1.6 + i * 1.3)
		if _bosses[i] == waiting and _chosen < 0:
			g = 0.7 + 0.3 * sin(time * 9.0) * sin(time * 5.7 + 1.0)
		if _chosen == i:
			g = 1.0 + _flare * 1.5
		g *= 1.0 - fall
		for k in 5:
			ci.draw_circle(Vector2(x, ground - 46), 14.0 + k * 9.0, Color(col, 0.05 * g))
		var stone := Color("#4a4652").lerp(Color("#2a2830"), fall)
		var drop := fall * 22.0
		# pedestal, bowl and the offering pan
		ci.draw_rect(Rect2(x - 10, ground - 34 + drop, 20, 34 - drop), stone)
		ci.draw_rect(Rect2(x - 18, ground - 6, 36, 6), stone)
		if fall < 0.95:
			var bowl := PackedVector2Array()
			for k in 13:
				var a := PI * k / 12.0
				bowl.append(Vector2(x, ground - 42 + drop * 1.5) + Vector2(cos(a) * 26.0, sin(a) * 10.0).rotated(fall * 0.6 * (1 if i % 2 == 0 else -1)))
			ci.draw_colored_polygon(bowl, stone)
			ci.draw_line(Vector2(x - 26, ground - 42 + drop * 1.5), Vector2(x + 26, ground - 42 + drop * 1.5), Color(col, 0.9 * g), 3.0, true)
		else:   # rubble
			for k in 4:
				ci.draw_circle(Vector2(x - 14 + k * 9, ground - 4 - (k % 2) * 3), 5.0, stone)
		_ellipse(ci, Vector2(x, ground - 2), Vector2(10, 3), Color("#6a5a40", 1.0 - fall))   # the pan
		# the light in the bowl
		if g > 0.02:
			var flame := Vector2(x, ground - 48 + drop)
			ci.draw_circle(flame, 7.0 + 2.0 * sin(time * 4.0 + i), Color(col, clampf(0.85 * g, 0.0, 1.0)))
			ci.draw_circle(flame, 3.0, Color(1, 1, 1, clampf(0.7 * g, 0.0, 1.0)))


## The twisted tree the fonts sit under (the Font-Keeper tends it too).
static func draw_tree(ci: CanvasItem, cx: float, ground: float) -> void:
	var bark := Color("#2a2028")
	var trunk := PackedVector2Array([Vector2(cx - 18, ground), Vector2(cx - 6, ground - 60), Vector2(cx - 22, ground - 100),
		Vector2(cx - 4, ground - 140), Vector2(cx + 10, ground - 140), Vector2(cx - 2, ground - 100), Vector2(cx + 14, ground - 60), Vector2(cx + 20, ground)])
	ci.draw_colored_polygon(trunk, bark)
	for br in [[Vector2(cx - 12, ground - 110), Vector2(cx - 120, ground - 146), Vector2(cx - 170, ground - 120)],
			[Vector2(cx + 4, ground - 120), Vector2(cx + 110, ground - 150), Vector2(cx + 180, ground - 128)],
			[Vector2(cx - 8, ground - 80), Vector2(cx - 80, ground - 96)], [Vector2(cx + 8, ground - 86), Vector2(cx + 90, ground - 100)]]:
		ci.draw_polyline(PackedVector2Array(br), bark, 6.0, true)


## The Font-Keeper: a small hooded woman, a lantern-warm smile under the hood.
## `tip` (a Vector2 or null): where her arm points.
static func draw_keeper(ci: CanvasItem, feet: Vector2, time: float, tip = null) -> void:
	var cloak := Color("#5a4a6e")
	var sway := sin(time * 1.1) * 1.5
	var body := PackedVector2Array([feet + Vector2(-16, 0), feet + Vector2(-9, -44), feet + Vector2(-8 + sway, -58),
		feet + Vector2(8 + sway, -58), feet + Vector2(9, -44), feet + Vector2(16, 0)])
	ci.draw_colored_polygon(body, cloak)
	var head := feet + Vector2(sway, -64)
	ci.draw_circle(head, 11.0, cloak)
	ci.draw_circle(head + Vector2(0, 2), 7.0, Color("#1a1420"))   # the shadow in the hood
	ci.draw_circle(head + Vector2(-2.5, 1), 1.3, Color("#ffd9a0"))   # kind eyes
	ci.draw_circle(head + Vector2(2.5, 1), 1.3, Color("#ffd9a0"))
	ci.draw_arc(head + Vector2(0, 4), 3.0, 0.3, PI - 0.3, 8, Color("#ffd9a0", 0.8), 1.0)   # the smile
	var shoulder := feet + Vector2(-6 + sway, -46)
	if tip != null:   # arm out toward a font
		var dir: Vector2 = (tip - shoulder).normalized()
		ci.draw_line(shoulder, shoulder + dir * 30.0, cloak, 6.0, true)
		ci.draw_circle(shoulder + dir * 32.0, 3.0, Color("#d8c0a8"))
	else:   # a little lantern in her hand
		var hand := feet + Vector2(-14, -26)
		ci.draw_line(shoulder, hand, cloak, 6.0, true)
		ci.draw_line(hand, hand + Vector2(0, 8), Color("#2a2028"), 1.5)
		ci.draw_circle(hand + Vector2(0, 12), 8.0 + sin(time * 3.0), Color("#ffd9a0", 0.15))
		ci.draw_rect(Rect2(hand + Vector2(-3, 8), Vector2(6, 8)), Color("#ffd9a0", 0.9))
