extends "res://scripts/game/events/road_event.gd"
## Road event: The Forge Widow (once per run). A smith in mourning black
## welds two of your plain dice into one. Pick the two dice, then for each pair
## of opposite faces which die gives it (Defs.WIDOW_PAIRS), then which face
## of the result cracks into a Cinder Spitter where the seam runs. Or ride on.

const DawnScreen := preload("res://scripts/game/screens/dawn_screen.gd")

var _a := ""             ## first die (a plain bag id: its kind)
var _b := ""             ## second die
var _faces: Array = []   ## the fused die as it takes shape (6 faces; "" until chosen)
var _pair := 0           ## which opposite pair is being chosen
var _strike := 0.0       ## 0..1: the hammer's swing, kicked by each choice
var _done := false       ## the fused die is on the anvil


func _ready() -> void:
	_build("The Forge Widow", COAL, "Smoke curls from a forge beside an old shack, though no one has lived there in years. A pale figure in a shawl and veil works the anvil, and the hammer passes through the light like it isn't there. Where her face should be, there is only the veil.\n\"Two dice, one die,\" she says. \"I only weld what's opposite. And every seam cracks somewhere.\"", [
		["Let Her Work", "Weld two of your dice into one: you choose the dice, the faces and the crack.", _pick_first],
		["Ride On", "Leave her to her hammer.", _ride_on],
	])


## Plain bag dice (no dust, crack or weld), one entry per kind.
func _plain() -> Array:
	return Run.bag_kinds().filter(func(id): return not Run.is_modified(id))


func _pick_first() -> void:
	var opts := []
	for id in _plain():
		opts.append([Run.die_name(id), DawnScreen._tally(Run.die_faces(id)), _set_first.bind(id)])
	opts.append(["Never Mind", "Thank her and ride on.", _ride_on])
	_reoffer("She holds out a hand you can see the coals through. \"The first one.\"", opts, 210.0)


func _set_first(id: String) -> void:
	_a = id
	_hit()
	var opts := []
	for other in _plain():
		if other != id:
			opts.append([Run.die_name(other), DawnScreen._tally(Run.die_faces(other)), _set_second.bind(other)])
	opts.append(["Never Mind", "Take the %s back and ride on." % Run.die_name(id), _ride_on])
	_reoffer("She sets the %s in the coals and turns her veil toward you. \"And what goes with it?\"" % Run.die_name(id), opts, 210.0)


func _set_second(id: String) -> void:
	_b = id
	_faces = ["", "", "", "", "", ""]
	_pair = 0
	_hit()
	_offer_pair()


## One pair of opposite faces: from the first die, or the second.
func _offer_pair() -> void:
	var p: Array = Defs.WIDOW_PAIRS[_pair]
	var opts := []
	for id in [_a, _b]:
		var f: Array = Run.die_faces(id)
		opts.append(["%s and %s" % [_face(f[p[0]]), _face(f[p[1]])], "Opposite faces, from the %s." % Run.die_name(id), _take_pair.bind(id)])
	_reoffer("The hammer rises. \"Opposite faces come together, or not at all. %s\" (Pair %d of 3.)%s"
		% [["Which pair first?", "And the next?", "The last pair."][_pair], _pair + 1, _so_far()], opts)


func _take_pair(id: String) -> void:
	var p: Array = Defs.WIDOW_PAIRS[_pair]
	var f: Array = Run.die_faces(id)
	_faces[p[0]] = f[p[0]]
	_faces[p[1]] = f[p[1]]
	_pair += 1
	_hit()
	if _pair < Defs.WIDOW_PAIRS.size():
		_offer_pair()
	else:
		_offer_seam()


## The seam: one face that isn't Ashes cracks into a Cinder Spitter.
func _offer_seam() -> void:
	var opts := []
	var seen := []
	for i in _faces.size():
		var f: String = _faces[i]
		if Defs.base_face(f) in Defs.ASH_FACES or f in seen:   # a crack never lands on Ashes; one card per face
			continue
		seen.append(f)
		opts.append(["Crack the %s" % _face(f), "It becomes a Cinder Spitter.", _crack.bind(i)])
	if opts.is_empty():
		_finish()
		return
	_reoffer("The die glows white on the anvil, one hairline seam running through it. \"Every seam cracks somewhere. My husband never let it choose for him. You choose where.\"%s" % _so_far(), opts, 210.0)


func _crack(i: int) -> void:
	_faces[i] = "cinder"
	_finish()


func _finish() -> void:
	var tag := Run.add_fused(_a, _b, _faces)
	_done = true
	_hit()
	AudioDirector.play_sfx("place", -2.0)
	_result("She quenches it in the barrel with a hiss and drops it in your hand, still warm: the %s. \"Use it well,\" she says, already fading into the smoke.\nNew die:  %s." % [Run.die_name(tag), DawnScreen._tally(Run.die_faces(tag))])


func _ride_on() -> void:
	_result("You tip your hat and ride on. Behind you the hammer starts again, on nothing at all, and the shack's dark window watches you go.")


static func _face(f: String) -> String:
	return Defs.FACE_INFO[Defs.base_face(f)]["name"] + "+".repeat(Defs.face_levels(f) - 1)


## "So far: Torch+, Torch+, ..." for the faces chosen so far, as a new line.
func _so_far() -> String:
	var got := _faces.filter(func(f): return f != "").map(func(f): return _face(f))
	return "" if got.is_empty() else "\nSo far: " + ", ".join(got) + "."


## The hammer comes down, with a clang and sparks.
func _hit() -> void:
	_strike = 1.0
	AudioDirector.play_sfx("clang", -6.0)


const COAL := Color("#ff8a3c")
const HOT := Color("#ffd27a")
const MOON := Color("#c9d6ee")
const GHOST := Color("#a8f0e6")
const IRON := Color("#34333b")
const STONE := Color("#6a625b")
const WOOD := Color("#6a4a32")
const SHADOW_DIR := Vector2(1.0, -0.22)   ## moon upper left: shadows fall right and a little back


func _process(delta: float) -> void:
	_strike = maxf(0.0, _strike - delta * 1.6)
	super(delta)


## Forge light from the lower left, moonlight from the upper left, sparks
## rising off the coals, and a faint cold shimmer drifting off the widow.
func _draw_ambient(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var flick := 0.85 + 0.15 * sin(time * 5.1) * sin(time * 3.3)
	for k in 12:
		_ellipse(ci, Vector2(sz.x * 0.35, sz.y + 20.0), Vector2(sz.x * (0.16 + 0.05 * k), 80.0 + 28.0 * k), Color(COAL, 0.008 * flick))
	for k in 10:
		_ellipse(ci, Vector2(sz.x * 0.15, -60.0), Vector2(sz.x * (0.1 + 0.04 * k), 100.0 + 24.0 * k), Color(MOON, 0.006))
	for k in 16:   # sparks drifting up and fading
		var life := fposmod(time * (0.08 + 0.02 * (k % 4)) + k * 0.191, 1.0)
		var p := Vector2(sz.x * (0.3 + 0.2 * fposmod(k * 0.37, 1.0)) + sin(time * 2.0 + k) * 30.0, sz.y * (1.0 - life * 0.9))
		ci.draw_circle(p, 1.8, Color(HOT, 0.65 * (1.0 - life)))
	for k in 18:   # dust motes hanging in the air, drifting slowly, catching the light
		var t := time * (0.02 + 0.008 * (k % 5)) + k * 0.37
		var p := Vector2(fposmod(k * 89.0 + t * 60.0, sz.x), sz.y * (0.2 + 0.7 * fposmod(k * 0.29, 1.0)) + sin(t * 3.0 + k) * 10.0)
		var warm := clampf(1.0 - absf(p.x - sz.x * 0.35) / (sz.x * 0.4), 0.0, 1.0)   # near the forge they glow warm
		ci.draw_circle(p, 1.2, Color("#d8cfc4", 0.18 + 0.1 * sin(time * 1.3 + k)).lerp(Color(HOT, 0.3), warm * 0.6))
	for k in 8:   # ghost-light motes, rising slowly
		var life := fposmod(time * 0.05 + k * 0.13, 1.0)
		var p := Vector2(sz.x * (0.52 + 0.12 * sin(k * 2.3 + time * 0.3)), sz.y * (0.95 - life * 0.7))
		ci.draw_circle(p, 2.2, Color(GHOST, 0.3 * sin(life * PI)))


## The smithy at night, seen a little from above: a stone hearth with glowing
## coals under an iron hood, the anvil on a stump, a quench barrel, and the
## widow, a ghost now, floating at the anvil with her hammer. Every solid
## piece has a top, a side in shade and a front, a contact shadow and a long
## moon shadow falling right; the coals light the near faces warm, and the
## ghost lights the ground beneath her a cold teal instead of casting a shadow.
func _draw_art(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var ground := sz.y - 10.0
	var cx := sz.x * 0.5
	var flick := 0.8 + 0.2 * sin(time * 6.0) * sin(time * 3.7)
	var bob := sin(time * 1.3) * 2.5
	_backdrop(ci, sz, ground, time)
	# Ground: packed earth, firelit round the hearth, a cold pool under the ghost.
	ci.draw_line(Vector2(cx - 230, ground), Vector2(cx + 230, ground), Color("#2a2420"), 3.0)
	_ellipse(ci, Vector2(cx - 60, ground), Vector2(170, 14), Color("#1c1713", 0.8))
	for k in 5:
		_ellipse(ci, Vector2(cx - 110, ground), Vector2(60 + k * 22, 6 + k * 2.5), Color(COAL, 0.035 * flick))
	for k in 4:
		_ellipse(ci, Vector2(cx + 48, ground), Vector2(14 + k * 8, 3 + k * 1.5), Color(GHOST, 0.05 * (0.85 + 0.15 * sin(time * 2.0))))
	for k in 12:   # grass tufts beyond the yard
		var x := cx - 228 + k * 40.0 + fposmod(k * 17.0, 13.0)
		if absf(x - cx + 20.0) < 190.0:
			continue
		for b in 3:
			ci.draw_line(Vector2(x + b * 3, ground), Vector2(x + b * 3 + (b - 1) * 3, ground - 6 - (k + b) % 4 * 2), Color("#3c4a2a"), 1.5, true)
	# Moon shadows first (under everything), then contact shadows.
	_cast(ci, Vector2(cx - 155, ground), Vector2(cx - 85, ground), 92.0)   # hearth and chimney
	_cast(ci, Vector2(cx - 36, ground), Vector2(cx - 4, ground), 48.0)     # stump and anvil
	_cast(ci, Vector2(cx + 118, ground), Vector2(cx + 142, ground), 30.0)  # barrel
	_ellipse(ci, Vector2(cx - 118, ground + 1), Vector2(40, 5), Color(0, 0, 0, 0.6))
	_ellipse(ci, Vector2(cx - 18, ground + 1), Vector2(19, 4), Color(0, 0, 0, 0.65))
	_ellipse(ci, Vector2(cx + 131, ground + 1), Vector2(15, 3.5), Color(0, 0, 0, 0.6))
	_hearth(ci, Vector2(cx - 120, ground), flick, time)
	_barrel(ci, Vector2(cx + 130, ground), flick)
	_anvil(ci, Vector2(cx - 20, ground), flick, time)
	_widow(ci, Vector2(cx + 48, ground - 8 + bob), time)
	for k in 7:   # smoke rolling low round the forge, drifting right
		var life := fposmod(time * 0.06 + k / 7.0, 1.0)
		var p := Vector2(cx - 150 + life * 120.0 + sin(time * 0.7 + k) * 8.0, ground - 16 - life * 26.0 - (k % 3) * 6.0)
		ci.draw_circle(p, 9.0 + life * 16.0, Color("#8a8079", 0.13 * sin(life * PI)))
	if _strike > 0.0:   # sparks off the anvil as the hammer lands
		var hit := Vector2(cx - 12, ground - 48)
		for k in 12:
			var a := -PI * (0.05 + 0.9 * fposmod(k * 0.37, 1.0))
			var r := (1.0 - _strike) * (20.0 + 22.0 * fposmod(k * 0.61, 1.0))
			ci.draw_circle(hit + Vector2(cos(a), sin(a)) * r, 1.6, Color(HOT, _strike))
			ci.draw_circle(hit + Vector2(cos(a), sin(a)) * r * 0.7, 1.0, Color(GHOST, _strike * 0.6))


## Far behind the smithy, faint in the haze: two rows of pine and oak
## silhouettes, and the old shack, a gabled hut with a sagging porch and a
## dark window, its roof catching a little moonlight. Drawn pale and small so
## it sits well back.
func _backdrop(ci: CanvasItem, sz: Vector2, ground: float, time: float) -> void:
	var horizon := ground - 26.0
	for row in 2:   # the far row first, smaller and paler
		var col := Color("#2a3038", 0.55 if row == 0 else 0.8)
		var size_k := 0.7 if row == 0 else 1.0
		for k in 14:
			var x := fposmod(k * 41.0 + row * 19.0, sz.x + 40.0) - 20.0
			var base := Vector2(x, horizon + row * 6.0)
			var h := (26.0 + fposmod(k * 7.3, 14.0)) * size_k
			if (k + row) % 3 == 0:   # an oak: a round crown on a trunk
				ci.draw_line(base, base + Vector2(0, -h * 0.5), col, 2.0)
				ci.draw_circle(base + Vector2(0, -h * 0.65), h * 0.35, col)
				ci.draw_circle(base + Vector2(-h * 0.2, -h * 0.5), h * 0.25, col)
			else:   # a pine: stacked triangles
				for t in 3:
					var w := h * (0.32 - t * 0.08)
					var y := -h * (0.25 + t * 0.25)
					ci.draw_primitive(PackedVector2Array([base + Vector2(-w, y + h * 0.18), base + Vector2(w, y + h * 0.18), base + Vector2(0, y - h * 0.18)]),
						PackedColorArray([col]), PackedVector2Array())
	# The shack, far back on the right, behind the barrel.
	var sb := Vector2(sz.x * 0.86, horizon + 4.0)
	var wall := Color("#33363e", 0.85)
	ci.draw_primitive(PackedVector2Array([sb + Vector2(-26, 0), sb + Vector2(26, 0), sb + Vector2(26, -20), sb + Vector2(-26, -20)]),
		PackedColorArray([wall]), PackedVector2Array())   # front wall
	ci.draw_primitive(PackedVector2Array([sb + Vector2(26, 0), sb + Vector2(36, -6), sb + Vector2(36, -26), sb + Vector2(26, -20)]),
		PackedColorArray([wall.darkened(0.4)]), PackedVector2Array())   # side wall, in shade
	ci.draw_primitive(PackedVector2Array([sb + Vector2(-30, -20), sb + Vector2(30, -20), sb + Vector2(4, -36), sb + Vector2(-4, -36)]),
		PackedColorArray([Color("#2a2c33", 0.9)]), PackedVector2Array())   # roof, sagging at the ridge
	ci.draw_primitive(PackedVector2Array([sb + Vector2(30, -20), sb + Vector2(40, -26), sb + Vector2(14, -42), sb + Vector2(4, -36)]),
		PackedColorArray([Color("#3a3d46", 0.9)]), PackedVector2Array())   # the roof's far slope
	ci.draw_line(sb + Vector2(-30, -20), sb + Vector2(-4, -36), Color(MOON, 0.25), 1.0, true)   # moon on the near eave
	for k in 4:   # boards
		ci.draw_line(sb + Vector2(-22 + k * 12, 0), sb + Vector2(-22 + k * 12, -20), Color(0, 0, 0, 0.18), 1.0)
	ci.draw_rect(Rect2(sb + Vector2(-18, -15), Vector2(9, 7)), Color("#0e0f13"))   # the dark window
	ci.draw_rect(Rect2(sb + Vector2(4, -16), Vector2(10, 16)), Color("#16171c"))  # door
	ci.draw_line(sb + Vector2(-32, 0), sb + Vector2(30, 0), Color("#22242a", 0.8), 2.0)   # porch step
	ci.draw_line(sb + Vector2(-30, -8), sb + Vector2(-30, 0), Color("#22242a", 0.8), 1.5)
	# Haze over it all, so it sits well back.
	ci.draw_rect(Rect2(Vector2(0, horizon - 60), Vector2(sz.x, 70)), Color("#14111a", 0.35))
	for k in 3:
		var x := fposmod(k * 170.0 + time * 6.0, sz.x + 200.0) - 100.0
		_ellipse(ci, Vector2(x, horizon - 4), Vector2(110, 7), Color(MOON, 0.04))


## A moon shadow on the ground: from a footprint (left to right) stretching
## `height` right and a little back, layered soft, darkest at the base.
func _cast(ci: CanvasItem, l: Vector2, r: Vector2, height: float) -> void:
	for k in 4:
		var g := k * 3.0
		var reach := SHADOW_DIR * height * (0.7 + 0.1 * k)
		ci.draw_primitive(PackedVector2Array([l + Vector2(-g, 1), r + Vector2(g, 1), r + reach + Vector2(g, 0), l + reach + Vector2(-g, 0)]),
			PackedColorArray([Color(0, 0, 0, 0.16)]), PackedVector2Array())


## A cylinder standing on the ground (stump, barrel): its side shaded in
## vertical strips from lit (left, toward the moon and coals) to dark (right),
## and its top an ellipse. Returns the centre of the top.
func _cylinder(ci: CanvasItem, base: Vector2, rx: float, ry: float, h: float, col: Color, warm: float) -> Vector2:
	var strips := 10
	for i in strips:
		var a0 := PI - PI * i / strips   # left to right along the front half
		var a1 := PI - PI * (i + 1) / strips
		var x0 := cos(a0) * rx
		var x1 := cos(a1) * rx
		var y0 := sin(a0) * ry
		var y1 := sin(a1) * ry
		var t := (i + 0.5) / strips
		var c := col.lerp(col.darkened(0.6), t).lerp(COAL, warm * (1.0 - t) * 0.35)
		ci.draw_primitive(PackedVector2Array([base + Vector2(x0, y0), base + Vector2(x1, y1), base + Vector2(x1, y1 - h), base + Vector2(x0, y0 - h)]),
			PackedColorArray([c]), PackedVector2Array())
	var top := base + Vector2(0, -h)
	_ellipse(ci, top, Vector2(rx, ry), col.lightened(0.12))
	ci.draw_set_transform(top, 0.0, Vector2(1.0, ry / rx))   # moonlit far rim, on the flat ellipse
	ci.draw_arc(Vector2.ZERO, rx, PI * 1.05, PI * 1.6, 10, Color(MOON, 0.5), 1.2, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return top


## The hearth: a stone box (front, shaded side, top) with mortar courses, a
## glowing, pulsing coal bed set into its top, an iron hood on posts and a
## chimney, a bellows on its left. Firelit lip, moonlit top-left edges.
func _hearth(ci: CanvasItem, base: Vector2, flick: float, time: float) -> void:
	var d := Vector2(16, -10)   # depth, back and to the right
	var w := 66.0
	var h := 30.0
	var fl := base + Vector2(-w * 0.5, 0)
	var fr := base + Vector2(w * 0.5, 0)
	var up := Vector2(0, -h)
	ci.draw_primitive(PackedVector2Array([fr, fr + d, fr + d + up, fr + up]), PackedColorArray([STONE.darkened(0.55)]), PackedVector2Array())   # side, in shade
	ci.draw_primitive(PackedVector2Array([fl, fr, fr + up, fl + up]), PackedColorArray([STONE.darkened(0.2)]), PackedVector2Array())        # front
	ci.draw_primitive(PackedVector2Array([fl, fr, fr + up * 0.5, fl + up * 0.5]), PackedColorArray([Color(COAL, 0.08 * flick)]), PackedVector2Array())
	for k in 3:   # mortar courses and staggered joints
		var y := -h * (k + 1) / 4.0
		ci.draw_line(fl + Vector2(0, y), fr + Vector2(0, y), Color(0, 0, 0, 0.3), 1.0)
		ci.draw_line(fr + Vector2(0, y), fr + d + Vector2(0, y), Color(0, 0, 0, 0.3), 1.0)
		for j in 4:
			var x := w * (0.12 + 0.25 * j) + (9.0 if k % 2 else 0.0)
			ci.draw_line(fl + Vector2(x, y), fl + Vector2(x, y + h / 4.0), Color(0, 0, 0, 0.22), 1.0)
	var t0 := fl + up
	var t1 := fr + up
	ci.draw_primitive(PackedVector2Array([t0, t1, t1 + d, t0 + d]), PackedColorArray([STONE]), PackedVector2Array())   # top
	ci.draw_line(t0, t0 + d, Color(MOON, 0.45), 1.2, true)
	ci.draw_line(t0 + d, t1 + d, Color(MOON, 0.35), 1.2, true)
	# The coal bed, sunk into the top, each coal pulsing on its own beat.
	var bed := t0.lerp(t1, 0.5) + d * 0.5
	_ellipse(ci, bed, Vector2(w * 0.38, 6), Color("#2a1006"))
	for k in 10:
		var g := 0.55 + 0.45 * sin(time * (2.0 + k * 0.6) + k * 1.7)
		var p := bed + Vector2(-w * 0.32 + k * w * 0.07, sin(k * 2.1) * 2.5)
		ci.draw_circle(p, 3.0, COAL.lerp(HOT, g * 0.6))
	for k in 6:
		_ellipse(ci, bed + Vector2(0, -4), Vector2(16 + k * 9, 5 + k * 4), Color(COAL, 0.05 * flick))
	ci.draw_line(t0, t1, Color(COAL, 0.6 * flick), 1.5, true)   # firelit front lip
	# The hood: a sheet-iron pyramid on brick pillars, ember-lit underneath.
	var hb := t0 + d * 0.5 + Vector2(-4, -26)
	var hbr := t1 + d * 0.5 + Vector2(4, -26)
	# Brick pillars carry the hood: each stands on the hearth top at the hood's
	# depth, just inside its corner, and meets the hood's lower edge.
	var foot_y := (t0 + d * 0.5).y
	_pillar(ci, Vector2(hb.x + 2, foot_y), hb.y, flick)
	_pillar(ci, Vector2(hbr.x - 9, foot_y), hbr.y, flick)
	var apex_l := hb + Vector2(18, -20)
	var apex_r := hbr + Vector2(-18, -20)
	ci.draw_primitive(PackedVector2Array([hb, hbr, apex_r, apex_l]), PackedColorArray([IRON]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([hbr, hbr + d * 0.4, apex_r + d * 0.3, apex_r]), PackedColorArray([IRON.darkened(0.4)]), PackedVector2Array())
	ci.draw_line(hb, hbr, Color(COAL, 0.7 * flick), 2.0, true)
	ci.draw_line(hb, apex_l, Color(MOON, 0.4), 1.2, true)
	var ch := apex_l.lerp(apex_r, 0.5) + Vector2(-7, 0)
	# The chimney: brickwork, its front lit, its side in shade, a corbelled cap.
	var brick := Color("#7a4636")
	ci.draw_rect(Rect2(ch + Vector2(0, -36), Vector2(14, 36)), brick)
	ci.draw_primitive(PackedVector2Array([ch + Vector2(14, 0), ch + Vector2(19, -3), ch + Vector2(19, -39), ch + Vector2(14, -36)]),
		PackedColorArray([brick.darkened(0.5)]), PackedVector2Array())   # its shaded side
	for row in 9:   # courses, each row's joints offset half a brick
		var y := -4.0 * (row + 1)
		ci.draw_line(ch + Vector2(0, y), ch + Vector2(14, y), Color("#2a1a16", 0.7), 1.0)
		ci.draw_line(ch + Vector2(14, y), ch + Vector2(19, y - 3), Color("#1a100d", 0.6), 1.0)
		for x in ([4.5, 11.0] if row % 2 else [7.5]):
			ci.draw_line(ch + Vector2(x, y), ch + Vector2(x, y + 4), Color("#2a1a16", 0.7), 1.0)
	ci.draw_rect(Rect2(ch + Vector2(-2, -40), Vector2(18, 4)), brick.lightened(0.08))   # the cap
	ci.draw_primitive(PackedVector2Array([ch + Vector2(16, -36), ch + Vector2(21, -39), ch + Vector2(21, -43), ch + Vector2(16, -40)]),
		PackedColorArray([brick.darkened(0.45)]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([ch + Vector2(-2, -40), ch + Vector2(16, -40), ch + Vector2(21, -43), ch + Vector2(3, -43)]),
		PackedColorArray([Color("#1a1210")]), PackedVector2Array())   # the dark flue, seen from above
	ci.draw_line(ch + Vector2(0, -36), ch, Color(MOON, 0.4), 1.2)   # moon down its left edge
	ci.draw_line(ch + Vector2(-2, -40), ch + Vector2(3, -43), Color(MOON, 0.45), 1.0, true)
	ci.draw_line(ch, ch + Vector2(14, 0), Color(0, 0, 0, 0.4), 1.5)   # where it meets the hood
	for k in 4:   # smoke from the chimney
		var life := fposmod(time * 0.1 + k / 4.0, 1.0)
		ci.draw_circle(ch + Vector2(7 + life * 40.0, -40 - life * 60.0), 6.0 + life * 14.0, Color("#8a8079", 0.16 * (1.0 - life)))
	# The bellows on its frame, wheezing.
	var bw := 0.85 + 0.15 * sin(time * 1.8)
	var bp := fl + Vector2(-20, -h * 0.55)
	ci.draw_line(bp + Vector2(-6, 8), bp + Vector2(-6, h * 0.55), WOOD.darkened(0.3), 3.0)
	ci.draw_colored_polygon(PackedVector2Array([bp + Vector2(-16, -8 * bw), bp + Vector2(16, -2), bp + Vector2(16, 2), bp + Vector2(-16, 8 * bw)]), Color("#6b4a32"))
	ci.draw_line(bp + Vector2(-16, -8 * bw), bp + Vector2(16, -2), Color(MOON, 0.35), 1.0, true)
	ci.draw_line(bp + Vector2(-16, 8 * bw), bp + Vector2(16, 2), Color(COAL, 0.4 * flick), 1.0, true)
	ci.draw_line(bp + Vector2(16, 0), fl + Vector2(3, -h * 0.5), IRON, 2.0)


## A brick pillar from the hearth's top up to the hood: front face with
## staggered courses, a sliver of shaded side, a firelit inner edge.
func _pillar(ci: CanvasItem, foot: Vector2, top_y: float, flick: float) -> void:
	var brick := Color("#7a4636")
	var w := 7.0
	var h := foot.y - top_y
	ci.draw_rect(Rect2(Vector2(foot.x, top_y), Vector2(w, h)), brick.darkened(0.1))
	ci.draw_primitive(PackedVector2Array([Vector2(foot.x + w, foot.y), Vector2(foot.x + w + 3, foot.y - 2), Vector2(foot.x + w + 3, top_y - 2), Vector2(foot.x + w, top_y)]),
		PackedColorArray([brick.darkened(0.55)]), PackedVector2Array())
	var rows := int(h / 4.0)
	for r in rows:
		var y := foot.y - 4.0 * (r + 1)
		ci.draw_line(Vector2(foot.x, y), Vector2(foot.x + w, y), Color("#2a1a16", 0.7), 1.0)
		var jx := foot.x + (2.5 if r % 2 else 5.0)
		ci.draw_line(Vector2(jx, y), Vector2(jx, y + 4.0), Color("#2a1a16", 0.6), 1.0)
	ci.draw_line(Vector2(foot.x, top_y), Vector2(foot.x, foot.y), Color(MOON, 0.35), 1.0)
	ci.draw_line(Vector2(foot.x + w, top_y), Vector2(foot.x + w, foot.y), Color(COAL, 0.4 * flick), 1.0)


## The anvil on its stump: the stump a cylinder with a ringed top, the anvil
## an iron profile (foot, waist, face, horn toward the forge) extruded back,
## so its face is a lit top surface and its far side shows in shade. Once the
## die is done it sits on the face, its seam glowing.
func _anvil(ci: CanvasItem, base: Vector2, flick: float, time: float) -> void:
	var top := _cylinder(ci, base, 16.0, 4.5, 24.0, WOOD, flick)
	ci.draw_set_transform(top, 0.0, Vector2(1.0, 4.5 / 16.0))
	for k in 3:
		ci.draw_arc(Vector2.ZERO, 4.0 + k * 4.0, 0.0, TAU, 16, Color(0, 0, 0, 0.18), 1.0)   # rings
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var a := top + Vector2(0, -2)
	var d := Vector2(8, -5)
	var prof := PackedVector2Array([a + Vector2(-11, 0), a + Vector2(11, 0), a + Vector2(7, -7), a + Vector2(17, -13), a + Vector2(-13, -13),
		a + Vector2(-30, -11), a + Vector2(-7, -7)])
	var back := PackedVector2Array()
	for p in prof:
		back.append(p + d)
	ci.draw_colored_polygon(back, IRON.darkened(0.5))   # far side, in shade
	ci.draw_primitive(PackedVector2Array([prof[4], prof[3], back[3], back[4]]), PackedColorArray([IRON.lightened(0.25)]), PackedVector2Array())   # the face
	ci.draw_primitive(PackedVector2Array([prof[5], prof[4], back[4], back[5]]), PackedColorArray([IRON.lightened(0.15)]), PackedVector2Array())   # top of the horn
	ci.draw_primitive(PackedVector2Array([prof[3], prof[2], back[2], back[3]]), PackedColorArray([IRON.darkened(0.3)]), PackedVector2Array())    # heel, in shade
	ci.draw_colored_polygon(prof, IRON)   # near side
	ci.draw_line(prof[4], prof[3], Color(MOON, 0.6), 1.2, true)            # moon along the face's edge
	ci.draw_line(prof[5], prof[6], Color(COAL, 0.65 * flick), 1.5, true)   # horn's underside, firelit
	ci.draw_line(prof[0], prof[6], Color(COAL, 0.35 * flick), 1.0, true)
	if _a != "":   # a die on the face: glowing hot while she works, then cooling
		var dp := a + Vector2(4, -19) + d * 0.5
		var heat := 1.0 if not _done else 0.6 + 0.4 * sin(time * 3.0)
		ci.draw_circle(dp, 10.0, Color(COAL, 0.22 * heat))
		_ellipse(ci, dp + Vector2(1, 6), Vector2(6, 1.5), Color(0, 0, 0, 0.4))   # its contact shadow on the face
		ci.draw_rect(Rect2(dp - Vector2(5, 3), Vector2(10, 9)), Color("#c89060").lerp(HOT, 0.5 * heat))
		ci.draw_primitive(PackedVector2Array([dp + Vector2(5, -3), dp + Vector2(8, -5), dp + Vector2(8, 4), dp + Vector2(5, 6)]),
			PackedColorArray([Color("#a06a40").lerp(COAL, 0.4 * heat)]), PackedVector2Array())   # its shaded side
		ci.draw_primitive(PackedVector2Array([dp + Vector2(-5, -3), dp + Vector2(5, -3), dp + Vector2(8, -5), dp + Vector2(-2, -5)]),
			PackedColorArray([Color("#fff0d0")]), PackedVector2Array())   # top
		if _done:   # the seam, glowing
			ci.draw_line(dp + Vector2(0, -4), dp + Vector2(0, 6), Color(COAL, 0.9 * heat), 1.2)


## The quench barrel: a cylinder of staves bound by iron hoops, dark water on
## top with the moon in it.
func _barrel(ci: CanvasItem, base: Vector2, flick: float) -> void:
	var top := _cylinder(ci, base, 13.0, 4.0, 30.0, WOOD.darkened(0.15), flick * 0.4)
	for k in 5:
		var x := -10.0 + k * 5.0
		ci.draw_line(base + Vector2(x, sqrt(maxf(0.0, 1.0 - (x / 13.0) * (x / 13.0))) * 4.0 - 1),
			base + Vector2(x, -29 + sqrt(maxf(0.0, 1.0 - (x / 13.0) * (x / 13.0))) * 4.0), Color(0, 0, 0, 0.22), 1.0)
	for y in [-7.0, -23.0]:   # hoops: the front half of a flat ellipse
		ci.draw_set_transform(base + Vector2(0, y), 0.0, Vector2(1.0, 4.0 / 13.0))
		ci.draw_arc(Vector2.ZERO, 13.0, 0.0, PI, 14, IRON, 2.5, true)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_ellipse(ci, top, Vector2(11, 3), Color("#121820"))
	ci.draw_circle(top + Vector2(-3, -0.5), 1.4, Color(MOON, 0.75))   # the moon in the water


## The widow, a ghost: a translucent sea-glass figure that floats above the
## ground, her mourning dress and veil fading into drifting wisps where her
## feet would be. A soft glow round her, pale hollow eyes in a veiled face, a
## ghostly hammer raised in her right hand (it comes down with each choice)
## and tongs in her left holding the die to the anvil. She casts no shadow,
## only a cold light on the ground below.
func _widow(ci: CanvasItem, base: Vector2, time: float) -> void:
	var pulse := 0.85 + 0.15 * sin(time * 2.0)
	for k in 6:   # her glow
		ci.draw_circle(base + Vector2(0, -36), 16.0 + k * 7.0, Color(GHOST, 0.025 * pulse))
	var body := Color(GHOST, 0.42)
	var edge := Color(GHOST, 0.9 * pulse)
	# The skirt, frayed into wisps that curl and drift at the hem.
	var hem := []
	for k in 7:
		var x := -16.0 + k * 32.0 / 6.0
		hem.append(base + Vector2(x + sin(time * 1.7 + k) * 2.0, 4.0 + 6.0 * fposmod(k * 0.53, 1.0) + sin(time * 2.3 + k * 1.3) * 2.0))
	for k in 6:
		var w0: Vector2 = hem[k]
		var w1: Vector2 = hem[k + 1]
		var x0 := lerpf(-10.0, 10.0, k / 6.0)
		var x1 := lerpf(-10.0, 10.0, (k + 1) / 6.0)
		ci.draw_primitive(PackedVector2Array([base + Vector2(x0 * 0.8, -40), base + Vector2(x1 * 0.8, -40), w1, w0]),
			PackedColorArray([Color(GHOST, 0.42 - 0.04 * absf(k - 2.5))]), PackedVector2Array())
	for k in 7:   # wisps trailing off the hem
		var w: Vector2 = hem[k]
		ci.draw_line(w, w + Vector2(sin(time * 1.5 + k) * 4.0, 6.0), Color(GHOST, 0.3), 1.5, true)
	ci.draw_line(base + Vector2(-8, -40), hem[0], edge, 1.0, true)
	ci.draw_line(base + Vector2(8, -40), hem[6], Color(GHOST, 0.5), 1.0, true)
	for k in 3:   # folds
		ci.draw_line(base + Vector2(-5 + k * 5, -38), hem[1 + k * 2], Color(GHOST, 0.22), 1.0, true)
	# Apron, faint, and the bodice.
	ci.draw_primitive(PackedVector2Array([base + Vector2(-7, -40), base + Vector2(5, -40), base + Vector2(7, -10), base + Vector2(-9, -10)]),
		PackedColorArray([Color("#d8fff8", 0.18)]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([base + Vector2(-9, -40), base + Vector2(9, -40), base + Vector2(11, -60), base + Vector2(-11, -60)]),
		PackedColorArray([body]), PackedVector2Array())
	ci.draw_line(base + Vector2(-11, -60), base + Vector2(-9, -40), edge, 1.0, true)
	# A shawl over her shoulders, fringed, its ends hanging at the front.
	ci.draw_primitive(PackedVector2Array([base + Vector2(-14, -62), base + Vector2(14, -62), base + Vector2(10, -46), base + Vector2(-10, -46)]),
		PackedColorArray([Color(GHOST, 0.5)]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([base + Vector2(-10, -50), base + Vector2(-4, -50), base + Vector2(-6, -36), base + Vector2(-11, -38)]),
		PackedColorArray([Color(GHOST, 0.45)]), PackedVector2Array())   # a hanging end
	for k in 6:   # fringe
		var fx := -10.0 + k * 4.0
		ci.draw_line(base + Vector2(fx, -46), base + Vector2(fx + sin(time * 2.0 + k) * 0.8, -42), Color(GHOST, 0.5), 1.0, true)
	ci.draw_line(base + Vector2(-14, -62), base + Vector2(-10, -46), edge, 1.0, true)
	# The head: no face, only the veil, falling from the crown over where a
	# face would be and down her back, darker inside where the face should be.
	var head := base + Vector2(-1, -68)
	ci.draw_primitive(PackedVector2Array([head + Vector2(-2, -8), head + Vector2(9, -7), head + Vector2(17, 18), head + Vector2(6, 14)]),
		PackedColorArray([Color(GHOST, 0.28)]), PackedVector2Array())   # the veil's long tail down her back
	ci.draw_circle(head, 7.0, Color(GHOST, 0.5))   # the veiled head
	_ellipse(ci, head + Vector2(-2, 1), Vector2(4.2, 5.0), Color("#0c2624", 0.75))   # nothing beneath the veil
	ci.draw_primitive(PackedVector2Array([head + Vector2(-8, -3), head + Vector2(-5, -3), head + Vector2(-6, 9), head + Vector2(-9, 7)]),
		PackedColorArray([Color(GHOST, 0.35)]), PackedVector2Array())   # the veil's front edge hanging over the void
	ci.draw_arc(head, 7.0, PI * 0.5, PI * 1.6, 12, edge, 1.2, true)
	ci.draw_arc(head, 7.5, PI * 1.15, PI * 1.6, 6, Color(MOON, 0.45), 1.0, true)   # moon on the crown
	# Right arm: the hammer, raised high and coming down with each strike.
	var sh := base + Vector2(8, -60)
	var ang := lerpf(-2.0, -0.2, _strike) + sin(time * 1.2) * 0.04
	var el := sh + Vector2(cos(ang), sin(ang)) * 12.0
	var fa := ang - 0.9 + 0.7 * _strike
	var hand := el + Vector2(cos(fa), sin(fa)) * 11.0
	ci.draw_line(sh, el, body, 5.0, true)
	ci.draw_line(el, hand, body, 4.0, true)
	ci.draw_line(sh, el, Color(GHOST, 0.6), 1.0, true)
	var hd := Vector2(cos(fa - 0.6), sin(fa - 0.6))
	var hc := hand + hd * 15.0
	var cross := Vector2(-hd.y, hd.x)
	ci.draw_line(hand, hc, Color(GHOST, 0.6), 2.0, true)   # a ghostly haft
	ci.draw_line(hc - cross * 5.0, hc + cross * 5.0, Color(GHOST, 0.75), 5.0, true)
	ci.draw_circle(hc, 8.0, Color(GHOST, 0.08))
	# Left arm: ghost-light tongs reaching to the die on the anvil.
	var lsh := base + Vector2(-9, -60)
	var lh := base + Vector2(-20, -48)
	ci.draw_line(lsh, lh, body, 4.0, true)
	var jaw := base + Vector2(-58, -40)   # the die on the anvil
	ci.draw_line(lh, jaw + Vector2(0, -1.5), Color(GHOST, 0.65), 1.4, true)
	ci.draw_line(lh, jaw + Vector2(0, 1.5), Color(GHOST, 0.65), 1.4, true)
