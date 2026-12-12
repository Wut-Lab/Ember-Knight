extends "res://scripts/game/events/friend_event.gd"
## Road event: Four Fonts in the Forest (friendly, once per run; pairs with
## keeper_event.gd). One font per final boss. Offer Defs.FONT_COST of max flame at one:
## that boss leaves the final pool (if it was the one waiting, another is drawn),
## Char swears its Oath, and the other three fonts crumble. Or walk away.
## The font of the boss actually waiting flickers unevenly: a hint for sharp eyes.
## Met the Font-Keeper first: she's here, points out the waiting boss's font,
## and Rest Under the Tree (a free reroll on wave 1 tonight) replaces Walk Away.
## Flags left for the partner: "font_offered" (boss id), "font_banished_waiting" (bool).

const Woods := preload("res://scripts/game/events/woods_event.gd")   # shared tree silhouettes and fog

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
			% [roundi(Defs.share(Defs.FONT_COST)), what], _offer.bind(i)])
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
	Run.flame = maxf(1.0, Run.flame - Defs.share(Defs.FONT_COST))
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
		% [roundi(Defs.share(Defs.FONT_COST)), font_name(b), Defs.OATHS[oath_id]["name"] if Defs.OATHS.has(oath_id) else "Oath (to come)"])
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
	draw_backdrop(ci, sz, ground, time)
	draw_tree(ci, cx, ground, time)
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
		draw_font(ci, cx + (i - 1.5) * 96.0, ground, col, g, fall, time, i)


## Stone, lit 2.5D like the camp: a shadowed left face, a moonlit right edge.
const STONE := Color("#4a4652")
const STONE_DARK := Color("#2c2a33")
const STONE_TOP := Color("#67626f")
const MOONRIM := Color("#8fa6c8")


## One stone font: a round plinth, a column and a wide bowl, its light inside.
## fall (0..1) crumbles it; g is the glow.
static func draw_font(ci: CanvasItem, x: float, ground: float, col: Color, g: float, fall: float, time: float, i: int) -> void:
	_ellipse(ci, Vector2(x + 4, ground), Vector2(26, 5), Color(0, 0, 0, 0.4))   # shadow on the ground
	var light := clampf(g, 0.0, 1.5)
	for k in 5:
		ci.draw_circle(Vector2(x, ground - 46), 14.0 + k * 9.0, Color(col, 0.05 * g))
	if fall >= 0.95:   # rubble
		for k in 5:
			var p := Vector2(x - 16 + k * 8, ground - 3 - (k % 2) * 3)
			ci.draw_circle(p, 5.0 - (k % 3), STONE_DARK)
			ci.draw_circle(p + Vector2(1, -1), 3.0 - (k % 3) * 0.6, STONE)
		return
	var drop := fall * 22.0
	var tilt := fall * 0.6 * (1.0 if i % 2 == 0 else -1.0)
	# plinth: a short drum, its top an ellipse
	ci.draw_rect(Rect2(x - 18, ground - 7, 36, 6), STONE_DARK)
	_ellipse(ci, Vector2(x, ground - 1), Vector2(18, 3), STONE_DARK)
	_ellipse(ci, Vector2(x, ground - 7), Vector2(18, 4), STONE_TOP)
	# column: shaded left, lit by the font on the right
	var top := ground - 36.0 + drop
	ci.draw_rect(Rect2(x - 9, top, 18, ground - 7 - top), STONE)
	ci.draw_rect(Rect2(x - 9, top, 7, ground - 7 - top), STONE_DARK)
	ci.draw_line(Vector2(x + 8, top + 2), Vector2(x + 8, ground - 8), Color(MOONRIM, 0.45), 1.5)
	ci.draw_line(Vector2(x - 9, top + 6), Vector2(x + 9, top + 6), Color(STONE_DARK, 0.8), 1.0)   # a carved ring
	if fall > 0.05:   # cracks running up it
		ci.draw_polyline(PackedVector2Array([Vector2(x - 2, ground - 8), Vector2(x + 3, top + 18), Vector2(x - 1, top + 8)]), Color("#141218", fall), 1.0)
	# bowl: a deep half-round under a rim seen from just above
	var rim := Vector2(x, ground - 42 + drop * 1.5)
	var bowl := PackedVector2Array()
	for k in 13:
		var a := PI * k / 12.0
		bowl.append(rim + Vector2(cos(a) * 26.0, sin(a) * 12.0).rotated(tilt))
	ci.draw_colored_polygon(bowl, STONE)
	var shade := PackedVector2Array()
	for k in 7:
		var a := PI * 0.5 + PI * 0.5 * k / 6.0
		shade.append(rim + Vector2(cos(a) * 26.0, sin(a) * 12.0).rotated(tilt))
	shade.append(rim)
	ci.draw_colored_polygon(shade, STONE_DARK)
	_tilted_ellipse(ci, rim, Vector2(26, 6), tilt, STONE_TOP)
	_tilted_ellipse(ci, rim + Vector2(0, 0.5), Vector2(21, 4.2), tilt, STONE_DARK.lerp(col, 0.35 * minf(light, 1.0)))   # the lit hollow
	ci.draw_line(rim + Vector2(14, -5).rotated(tilt), rim + Vector2(25, -1).rotated(tilt), Color(MOONRIM, 0.5), 1.5, true)
	# the light in the bowl
	if g > 0.02:
		var flame := rim + Vector2(0, -6)
		var a := clampf(0.85 * g, 0.0, 1.0)
		ci.draw_circle(flame, 7.0 + 2.0 * sin(time * 4.0 + i), Color(col, a))
		ci.draw_colored_polygon(PackedVector2Array([flame + Vector2(-5, 0), flame + Vector2(5, 0),
			flame + Vector2(sin(time * 5.0 + i) * 2.0, -13.0 - 3.0 * sin(time * 3.3 + i))]), Color(col, a * 0.8))
		ci.draw_circle(flame, 3.0, Color(1, 1, 1, clampf(0.7 * g, 0.0, 1.0)))
		ci.draw_line(rim + Vector2(-25, 0).rotated(tilt), rim + Vector2(-8, -4).rotated(tilt), Color(col, 0.6 * a), 1.5, true)   # light on the near rim


## A broken font's stump: a snapped column on its plinth, with rubble round it.
static func draw_stump(ci: CanvasItem, x: float, ground: float, col: Color, lit: float) -> void:
	_ellipse(ci, Vector2(x + 4, ground), Vector2(24, 5), Color(0, 0, 0, 0.4))
	for k in 3:
		ci.draw_circle(Vector2(x, ground - 14), 10.0 + k * 8.0, Color(col, 0.06 * lit))
	ci.draw_rect(Rect2(x - 18, ground - 7, 36, 6), STONE_DARK)
	_ellipse(ci, Vector2(x, ground - 1), Vector2(18, 3), STONE_DARK)
	_ellipse(ci, Vector2(x, ground - 7), Vector2(18, 4), STONE_TOP)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 9, ground - 7), Vector2(x - 9, ground - 20), Vector2(x - 4, ground - 24),
		Vector2(x + 1, ground - 18), Vector2(x + 5, ground - 22), Vector2(x + 9, ground - 17), Vector2(x + 9, ground - 7)]), STONE)
	ci.draw_rect(Rect2(x - 9, ground - 20, 7, 13), STONE_DARK)
	ci.draw_line(Vector2(x + 8, ground - 17), Vector2(x + 8, ground - 8), Color(MOONRIM, 0.4), 1.5)
	for k in 4:   # fallen pieces
		var p := Vector2(x - 20 + k * 13, ground - 2 - (k % 2) * 2)
		ci.draw_circle(p, 4.0 - (k % 2), STONE_DARK)
		ci.draw_circle(p + Vector2(1, -1), 2.5 - (k % 2) * 0.5, STONE)
	if lit > 0.1:   # an ember of the old light on the break
		ci.draw_circle(Vector2(x, ground - 21), 3.5, Color(col, clampf(lit * 0.8, 0.0, 1.0)))


static func _tilted_ellipse(ci: CanvasItem, c: Vector2, r: Vector2, tilt: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(tilt))
	ci.draw_colored_polygon(pts, col)


## The far woods behind the tree: a faint tree-line across the whole screen
## (whatever its width: wide phones, tall phones, PC), low mist, and the ground.
static func draw_backdrop(ci: CanvasItem, sz: Vector2, ground: float, time: float) -> void:
	var inv := ci.get_global_transform().affine_inverse()   # the screen's edges, in the art's own units
	var left := -(inv * Vector2.ZERO).x
	var wide := Vector2(maxf(sz.x, (inv * Vector2(ci.get_viewport_rect().size.x, 0)).x + left), sz.y)
	ci.draw_set_transform(Vector2(-left, 0))
	Woods._silhouettes(ci, wide, ground - 30.0, 0.9, Color("#13121a", 0.55), 23.0, time)
	Woods._fog(ci, wide, ground - 44.0, time, 0.018)
	Woods._silhouettes(ci, wide, ground - 16.0, 1.2, Color("#0f0e15", 0.75), 51.0, time)
	Woods._fog(ci, wide, ground - 18.0, time * 1.2 + 7.0, 0.025)
	for k in 6:   # the ground, fading in toward the middle
		var w := wide.x * (1.0 - k * 0.14)
		ci.draw_rect(Rect2((wide.x - w) * 0.5, ground - 3 + k * 0.5, w, 12), Color("#121117", 0.25))
	ci.draw_set_transform(Vector2.ZERO)


## The twisted tree the fonts sit under (the Font-Keeper tends it too): an old
## trunk wrung round itself, lit 2.5D (shadowed left, moonlit right), roots
## gripping the ground and gnarled limbs reaching wide.
static func draw_tree(ci: CanvasItem, cx: float, ground: float, time: float = 0.0) -> void:
	var dark := Color("#141017")
	var bark := Color("#2a2129")
	var mid := Color("#372c35")
	var rim := Color(MOONRIM, 0.5)
	_ellipse(ci, Vector2(cx + 8, ground + 1), Vector2(86, 7), Color(0, 0, 0, 0.35))
	# roots: the back ones first (higher, smaller), then the near ones
	for r in [[-1.0, -6.0, 58.0, 2.0, 0], [1.0, -5.0, 64.0, 2.0, 0], [-1.0, 2.0, 46.0, 9.0, 1], [1.0, 3.0, 52.0, 8.0, 1]]:
		var s: float = r[0]
		var base := Vector2(cx + s * 8.0, ground - 16.0)
		var tip := Vector2(cx + s * r[2], ground + r[1])
		var bend := base.lerp(tip, 0.45) + Vector2(0, r[3])
		_limb(ci, PackedVector2Array([base, bend, tip]), 18.0, 2.0, bark if r[4] == 0 else mid, dark, rim)
	# the trunk: a spine that wrings to and fro as it rises, tapering
	var H := 94.0
	var spine := PackedVector2Array()
	var widths := PackedFloat32Array()
	for k in 15:
		var t := k / 14.0
		spine.append(Vector2(cx + sin(t * 5.4 + 0.4) * 12.0 * (0.4 + t) + t * 6.0, ground - 6.0 - t * H))
		widths.append(lerpf(44.0, 20.0, t) + 5.0 * sin(t * 9.0) * (1.0 - t))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for k in spine.size():
		var d := (spine[mini(k + 1, spine.size() - 1)] - spine[maxi(k - 1, 0)]).normalized()
		var n := Vector2(-d.y, d.x)
		left.append(spine[k] - n * widths[k] * 0.5)
		right.append(spine[k] + n * widths[k] * 0.5)
	var body := right.duplicate()
	var back := left.duplicate()
	back.reverse()
	body.append_array(back)
	ci.draw_colored_polygon(body, mid)
	var shadow := PackedVector2Array()   # the shadowed left two-fifths
	for k in spine.size():
		shadow.append(left[k].lerp(right[k], 0.4))
	shadow.append_array(back)
	ci.draw_colored_polygon(shadow, dark)
	# twisting bark ridges: spirals round the trunk, drawn only on its near side
	for g in 6:
		var seg := PackedVector2Array()
		for k in spine.size():
			var a := k * 0.55 + g * TAU / 6.0
			if cos(a) > 0.0:
				seg.append(left[k].lerp(right[k], 0.5 + 0.45 * sin(a)))
			elif seg.size() > 1:
				_ridge(ci, seg, dark)
				seg = PackedVector2Array()
			else:
				seg = PackedVector2Array()
		if seg.size() > 1:
			_ridge(ci, seg, dark)
	ci.draw_polyline(right, rim, 1.5, true)   # moonlight down the right side
	var knot := spine[5].lerp(right[5], 0.25)   # a knot hole
	_ellipse(ci, knot, Vector2(5, 7), dark)
	_ellipse(ci, knot + Vector2(0.5, 1), Vector2(3, 5), Color("#07060a"))
	ci.draw_arc(knot, 6.0, -0.6, 1.2, 8, rim, 1.0, true)
	# limbs: gnarled and forking, swaying a touch
	var top := spine.size() - 1
	for b in [[top, -1.2, 64.0, 14.0, 1.0], [top, 1.05, 68.0, 14.0, 2.0], [9, -1.5, 56.0, 11.0, 3.0],
			[11, 1.4, 58.0, 10.0, 4.0], [top, -0.2, 34.0, 9.0, 5.0]]:
		_branch(ci, spine[b[0]], -PI * 0.5 + b[1], b[2], b[3], 3, b[4], time, bark, dark, rim)


## A twisting bark ridge: a dark groove with a paler lip beside it.
static func _ridge(ci: CanvasItem, seg: PackedVector2Array, dark: Color) -> void:
	ci.draw_polyline(seg, Color(dark, 0.95), 2.0, true)
	var lip := PackedVector2Array()
	for q in seg:
		lip.append(q + Vector2(1.5, 0))
	ci.draw_polyline(lip, Color("#54444f", 0.7), 1.0, true)


## One gnarled limb: crooked segments, then two smaller limbs and a twig off it.
static func _branch(ci: CanvasItem, from: Vector2, ang: float, length: float, w: float, depth: int, seed: float,
		time: float, bark: Color, dark: Color, rim: Color) -> void:
	ang += sin(time * 0.5 + seed) * 0.01 * (4 - depth)
	var pts := PackedVector2Array([from])
	var p := from
	var a := ang
	for k in 4:
		a += sin(seed * 3.7 + k * 2.1) * 0.35   # the crook in each stretch
		p += Vector2(cos(a), sin(a)) * length * 0.25
		pts.append(p)
	_limb(ci, pts, w, w * 0.6, bark, dark, Color(rim, 0.3) if depth >= 3 else Color(rim, 0.0))
	if depth <= 0:
		return
	var spread := 0.5 + 0.1 * sin(seed)
	_branch(ci, p, a - spread, length * 0.62, w * 0.6, depth - 1, seed * 1.7 + 1.0, time, bark, dark, rim)
	_branch(ci, p, a + spread * 0.9, length * 0.55, w * 0.55, depth - 1, seed * 2.3 + 2.0, time, bark, dark, rim)
	if depth >= 2:   # a twig off the middle
		var side := 1.0 if fposmod(seed, 2.0) < 1.0 else -1.0
		_branch(ci, pts[2], a + side * 0.9, length * 0.35, w * 0.35, 0, seed + 5.0, time, bark, dark, rim)


## A tapering limb or root along pts: bark on top, a dark underside, and a thin
## moonlit edge along the top.
static func _limb(ci: CanvasItem, pts: PackedVector2Array, w0: float, w1: float, col: Color, dark: Color, rim: Color) -> void:
	for k in pts.size() - 1:
		var w := lerpf(w0, w1, float(k) / maxf(1.0, pts.size() - 1.0))
		var w2 := lerpf(w0, w1, float(k + 1) / maxf(1.0, pts.size() - 1.0))
		var d := (pts[k + 1] - pts[k]).normalized()
		var n := Vector2(-d.y, d.x)
		if n.y < 0.0:
			n = -n   # n points down: the underside
		ci.draw_colored_polygon(PackedVector2Array([pts[k] - n * w * 0.5, pts[k + 1] - n * w2 * 0.5, pts[k + 1] + n * w2 * 0.5, pts[k] + n * w * 0.5]), col)
		ci.draw_colored_polygon(PackedVector2Array([pts[k], pts[k + 1], pts[k + 1] + n * w2 * 0.5, pts[k] + n * w * 0.5]), dark)
		ci.draw_circle(pts[k + 1], w2 * 0.5, col)
		if rim.a > 0.0 and w > 3.0:
			ci.draw_line(pts[k] - n * w * 0.45, pts[k + 1] - n * w2 * 0.45, rim, 1.0, true)


## The Font-Keeper: a small hooded woman, kind eyes glinting under the hood.
## Lit like everyone in camp: the cloak shadowed on her left, moonlit on her right.
## `tip` (a Vector2 or null): where her arm points.
static func draw_keeper(ci: CanvasItem, feet: Vector2, time: float, tip = null) -> void:
	var cloak := Color("#5a4a6e")
	var cloak_dark := Color("#3a2f4a")
	var sway := sin(time * 1.1) * 1.5
	_ellipse(ci, feet + Vector2(4, 1), Vector2(20, 4), Color(0, 0, 0, 0.4))
	var body := PackedVector2Array([feet + Vector2(-16, 0), feet + Vector2(-9, -44), feet + Vector2(-8 + sway, -58),
		feet + Vector2(8 + sway, -58), feet + Vector2(9, -44), feet + Vector2(16, 0)])
	ci.draw_colored_polygon(body, cloak)
	ci.draw_colored_polygon(PackedVector2Array([feet + Vector2(-16, 0), feet + Vector2(-9, -44), feet + Vector2(-8 + sway, -58),
		feet + Vector2(-2 + sway, -58), feet + Vector2(-3, -30), feet + Vector2(-4, 0)]), cloak_dark)
	for k in 3:   # folds
		ci.draw_line(feet + Vector2(-6 + k * 6, -40), feet + Vector2(-9 + k * 8, -1), Color(cloak_dark, 0.7), 1.0, true)
	ci.draw_line(feet + Vector2(9, -44), feet + Vector2(16, 0), Color(MOONRIM, 0.5), 1.5, true)
	_ellipse(ci, feet + Vector2(0, -1), Vector2(16, 3), cloak_dark)   # the hem
	var head := feet + Vector2(sway, -64)
	ci.draw_circle(head, 11.0, cloak)
	ci.draw_arc(head, 10.5, -1.2, 0.9, 10, Color(MOONRIM, 0.5), 1.5, true)
	ci.draw_circle(head + Vector2(0, 2), 7.0, Color("#1a1420"))   # the shadow in the hood
	ci.draw_circle(head + Vector2(-2.5, 1), 1.3, Color("#ffd9a0"))   # kind eyes
	ci.draw_circle(head + Vector2(2.5, 1), 1.3, Color("#ffd9a0"))
	var shoulder := feet + Vector2(-6 + sway, -46)
	if tip != null:   # arm out toward a font
		var dir: Vector2 = (tip - shoulder).normalized()
		ci.draw_line(shoulder, shoulder + dir * 30.0, cloak, 6.0, true)
		ci.draw_circle(shoulder + dir * 32.0, 3.0, Color("#d8c0a8"))
	else:   # a little lantern in her hand
		var hand := feet + Vector2(-14, -26)
		ci.draw_line(shoulder, hand, cloak_dark, 6.0, true)
		ci.draw_line(hand, hand + Vector2(0, 8), Color("#2a2028"), 1.5)
		ci.draw_circle(hand + Vector2(0, 12), 8.0 + sin(time * 3.0), Color("#ffd9a0", 0.15))
		ci.draw_rect(Rect2(hand + Vector2(-3, 8), Vector2(6, 8)), Color("#ffd9a0", 0.9))
		ci.draw_rect(Rect2(hand + Vector2(-3, 8), Vector2(6, 8)), Color("#2a2028"), false, 1.0)
