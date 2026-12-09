extends "res://scripts/game/friend_event.gd"
## Road event: Four Fonts in the Forest (friendly, once per run; pairs with
## friend_b_event.gd). One font per final boss. Offer Defs.FONT_COST flame at one:
## that boss leaves the final pool (if it was the one waiting, another is drawn),
## Char swears its Oath, and the other three fonts crumble. Or walk away.
## The font of the boss actually waiting flickers unevenly: a hint for sharp eyes.
## Flags left for the partner: "font_offered" (boss id), "font_banished_waiting" (bool).

var _bosses: Array = []    ## final boss ids, one per font, left to right
var _chosen := -1          ## font offered to (-1: none yet / walked away)
var _crumble := 0.0        ## 0..1: the other fonts falling apart
var _flare := 0.0          ## the chosen font's burst


func _init() -> void:
	id = "fonts"
	partner = "friend_b"


func _ready() -> void:
	_bosses = Defs.BOSS_POOLS[Defs.LEGS - 1].duplicate()
	var options := []
	for i in _bosses.size():
		var b: String = _bosses[i]
		var oath_id: String = Defs.FONT_OATHS.get(b, "")
		var what: String = Defs.OATHS[oath_id]["short"] if Defs.OATHS.has(oath_id) else "(Oath to come)"
		options.append(["%s's Font" % _short_name(b), "−%d flame. %s"
			% [roundi(Defs.FONT_COST), what], _offer.bind(i)])
	options.append(["Walk Away", "Leave the fonts to their glow. Nothing gained, nothing lost.", _walk])
	var intro := "In the distance, a light can be seen. It's hidden, but it's there. As you come closer, you notice four fonts, each with its own distinct glow, sitting side by side under a twisted tree. Beneath each, a small offering pan."
	# TODO (partner): something extra here when partner_met().
	_build("Four Fonts in the Forest", Color("#e6d6ff"), intro, options)


static func _short_name(boss: String) -> String:
	return str(Defs.SPIRITS[boss]["name"]).get_slice(",", 0)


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
	var line := ("The pan drinks your offering (−%d flame). %s's font blazes, and the other three crumble to dust. You swear the %s."
		% [roundi(Defs.FONT_COST), _short_name(b), Defs.OATHS[oath_id]["name"] if Defs.OATHS.has(oath_id) else "Oath (to come)"])
	if was_waiting:
		line += "\n\nFar down the road, something loses its way."
	_result(line)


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
	# the twisted tree behind
	var bark := Color("#2a2028")
	var trunk := PackedVector2Array([Vector2(cx - 18, ground), Vector2(cx - 6, ground - 60), Vector2(cx - 22, ground - 100),
		Vector2(cx - 4, ground - 140), Vector2(cx + 10, ground - 140), Vector2(cx - 2, ground - 100), Vector2(cx + 14, ground - 60), Vector2(cx + 20, ground)])
	ci.draw_colored_polygon(trunk, bark)
	for br in [[Vector2(cx - 12, ground - 110), Vector2(cx - 120, ground - 146), Vector2(cx - 170, ground - 120)],
			[Vector2(cx + 4, ground - 120), Vector2(cx + 110, ground - 150), Vector2(cx + 180, ground - 128)],
			[Vector2(cx - 8, ground - 80), Vector2(cx - 80, ground - 96)], [Vector2(cx + 8, ground - 86), Vector2(cx + 90, ground - 100)]]:
		ci.draw_polyline(PackedVector2Array(br), bark, 6.0, true)
	if _bosses.is_empty():
		return
	var waiting: String = Run.bosses[Defs.LEGS - 1] if Run.bosses.size() >= Defs.LEGS else ""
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
