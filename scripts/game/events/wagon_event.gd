extends "res://scripts/game/events/road_event.gd"
## Road event: The Burned Wagon (once per run; Follow the Wheel Tracks can also
## lead here). Sift the ashes and pick one of Defs.WAGON_DICE dice, each with
## one face cracked to a Cinder face; pulling it out burns Char's hands
## (Run.char_burned: less damage tonight). Or leave them and salvage a little
## Essence, or ride on.

const DawnScreen := preload("res://scripts/game/screens/dawn_screen.gd")

var _offer: Array = []   ## [die kind, cracked face index] per die in the ash
var _sifted := false
var _taken := -1         ## index into _offer of the die pulled out (-1: none)


func _ready() -> void:
	_build("The Burned Wagon", EMBER, "A supply wagon lies burned out by the road, still smouldering. Something in the ash catches the light.", [
		["Sift the Ashes", "See what survived the fire.", _sift],
		["Ride On", "Leave the wreck to burn itself out.", _ride_on],
	])


func _sift() -> void:
	_sifted = true
	for kind in Defs.dawn_dice(Run.rng, Run.pool, Defs.WAGON_DICE):
		var faces: Array = Defs.DICE[kind]["faces"]
		var ok := []
		for i in faces.size():
			if not Defs.base_face(faces[i]) in Defs.ASH_FACES:   # a crack never lands on Ashes
				ok.append(i)
		if not ok.is_empty():
			_offer.append([kind, ok[Run.rng.randi() % ok.size()]])
	if _offer.is_empty():
		_result("Nothing but ash and bent nails. Whatever it carried burned with it.")
		return
	AudioDirector.play_sfx("dice_roll", -4.0)
	var opts := []
	for i in _offer.size():
		opts.append(_die_option(i))
	opts.append(["Leave Them", "Scrape what's left of the cargo together (+%d Essence)." % Defs.WAGON_SALVAGE, _leave])
	_reoffer("Dice, blackened but whole, half-buried in the embers, each with one face cracked by the heat.\nPulling one out burns Char's hands: he deals %d%% less damage tonight."
		% roundi((1.0 - Defs.WAGON_BURN) * 100), opts, 260.0)


## A choice card for the die at _offer[i]: its faces, the crack, the cost.
func _die_option(i: int) -> Array:
	var kind: String = _offer[i][0]
	var cracked: String = Defs.DICE[kind]["faces"][_offer[i][1]]
	var faces: Array = Defs.DICE[kind]["faces"].duplicate()
	faces[_offer[i][1]] = "cinder"
	return ["Charred %s" % Defs.DICE[kind]["name"],
		"%s.\nCracked: its %s is now a Cinder Spitter." % [DawnScreen._tally(faces), _face_name(cracked)],
		func(): _take(i)]


static func _face_name(f: String) -> String:
	return Defs.FACE_INFO[Defs.base_face(f)]["name"] + "+".repeat(Defs.face_levels(f) - 1)


func _take(i: int) -> void:
	_taken = i
	Run.add_charred(_offer[i][0], _offer[i][1])
	Run.char_burned = true
	AudioDirector.play_sfx("hurt", -4.0)
	_result("Char plunges a gauntlet into the embers and pulls out the Charred %s. It's his, now. So are the blisters."
		% Defs.DICE[_offer[i][0]]["name"])


func _leave() -> void:
	Profile.add_essence(Defs.WAGON_SALVAGE)
	_result("You leave the dice to cool in the ash and pick through the scraps instead (+%d Essence)." % Defs.WAGON_SALVAGE)


func _ride_on() -> void:
	_result("You ride past the wreck. Its smoke follows the road a long way.")


const EMBER := Color("#ff9a4a")
const ASH := Color("#8a8079")
const MOON := Color("#c9d6ee")
const CHAR := Color("#33281f")


## Warm light from the embers along the bottom, cold moonlight above, and ash
## and sparks drifting up across the screen.
func _draw_ambient(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var flick := 0.85 + 0.15 * sin(time * 2.3) * sin(time * 3.7)
	for k in 12:   # ember glow rising from below
		_ellipse(ci, Vector2(sz.x * 0.5, sz.y + 40.0), Vector2(sz.x * (0.18 + 0.05 * k), 90.0 + 30.0 * k), Color(EMBER, 0.008 * flick))
	for k in 10:   # moonlight from the top left
		_ellipse(ci, Vector2(sz.x * 0.2, -60.0), Vector2(sz.x * (0.1 + 0.04 * k), 100.0 + 24.0 * k), Color(MOON, 0.006))
	for k in 6:   # faint fog banks drifting low across the road
		var x := fposmod(k * 310.0 + time * (8.0 + k * 1.5), sz.x + 500.0) - 250.0
		for j in 3:
			_ellipse(ci, Vector2(x, sz.y - 60.0 - (k % 3) * 46.0), Vector2(280.0 - j * 60.0, 40.0 - j * 9.0), Color(MOON, 0.012))
	for k in 22:   # ash flakes, grey, drifting up and sideways
		var life := fposmod(time * (0.03 + 0.01 * (k % 5)) + k * 0.137, 1.0)
		var p := Vector2(fposmod(k * 173.0 + sin(time * 0.4 + k) * 40.0 + life * 120.0, sz.x), sz.y * (1.05 - life * 1.15))
		ci.draw_circle(p, 1.5 + (k % 3) * 0.8, Color(ASH, 0.35 * sin(life * PI)))
	for k in 8:   # sparks: brighter, faster, fading out
		var life := fposmod(time * (0.09 + 0.02 * (k % 3)) + k * 0.29, 1.0)
		var p := Vector2(sz.x * (0.3 + 0.4 * fposmod(k * 0.43, 1.0)) + sin(time * 2.0 + k) * 24.0, sz.y * (1.0 - life * 0.8))
		ci.draw_circle(p, 2.0, Color(EMBER, 0.7 * (1.0 - life)))


## The wreck: a wagon bed tipped on a burned-through axle, the hoops of its
## canvas cover standing bare and black, one wheel fallen flat; an ash heap
## smoulders in front, and once sifted three dice glint in it. Lit from the
## embers below (warm rims on the undersides) and the moon above (cold tops).
func _draw_art(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var ground := sz.y - 10.0
	var cx := sz.x * 0.5
	var flick := 0.8 + 0.2 * sin(time * 7.0) * sin(time * 4.1)
	# Ground, scorched dark round the wreck.
	ci.draw_line(Vector2(cx - 230, ground), Vector2(cx + 230, ground), Color("#2a2420"), 3.0)
	_ellipse(ci, Vector2(cx, ground + 1), Vector2(205, 15), Color("#140f0d", 0.75))
	for k in 12:   # grass tufts, only beyond the scorch
		var x := cx - 228 + k * 40.0 + fposmod(k * 17.0, 13.0)
		if absf(x - cx) < 195.0:
			continue
		for b in 3:
			ci.draw_line(Vector2(x + b * 3, ground), Vector2(x + b * 3 + (b - 1) * 3, ground - 6 - (k + b) % 4 * 2), Color("#3c4a2a"), 1.5, true)
	# The moon is up to the left: the wreck casts a long soft shadow back and
	# to the right (layered, darkest near the wagon), the cover's own shadow
	# beyond it.
	for k in 4:
		var g := float(k) * 6.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - 108 - g, ground - 1), Vector2(cx + 84 + g, ground - 3),
			Vector2(cx + 186 + g, ground - 15 - g * 0.3), Vector2(cx - 4 - g, ground - 14 - g * 0.3)]), Color(0, 0, 0, 0.12))
	_ellipse(ci, Vector2(cx + 150, ground - 14), Vector2(60, 7), Color(0, 0, 0, 0.16))   # the canopy's shadow
	# The fallen wheel, flat in the ash at the back, spokes burned to stubs.
	_ellipse(ci, Vector2(cx - 152, ground - 1), Vector2(34, 9), Color(0, 0, 0, 0.45))   # contact shadow
	ci.draw_set_transform(Vector2(cx - 150, ground - 4), 0.0, Vector2(1.0, 0.3))   # lying flat
	ci.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 28, Color("#5a4232"), 4.0, true)
	ci.draw_arc(Vector2(0, -3), 26.0, PI * 1.1, PI * 1.9, 12, Color(MOON, 0.3), 1.5, true)   # moon on its far rim
	ci.draw_arc(Vector2.ZERO, 26.0, 0.2, 1.4, 10, Color(EMBER, 0.6 * flick), 3.0, true)   # still smouldering
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for k in 5:
		var a := TAU * k / 5.0 + 0.4
		ci.draw_line(Vector2(cx - 150, ground - 4), Vector2(cx - 150, ground - 4) + Vector2(cos(a) * 14, sin(a) * 4), Color("#4a3628"), 2.0, true)
	# Contact shadows where the wreck meets the ground: its burned front corner
	# and the surviving wheel.
	_ellipse(ci, Vector2(cx - 108, ground - 2), Vector2(18, 4), Color(0, 0, 0, 0.6))
	_ellipse(ci, Vector2(cx + 46, ground), Vector2(20, 4), Color(0, 0, 0, 0.6))
	# The wagon, a box seen from the side and a little above (its far side
	# runs back along DEPTH), tipped onto its burned-out front.
	ci.draw_set_transform(Vector2(cx - 20, ground - 15), deg_to_rad(-6.0), Vector2.ONE)
	var bed_l := -90.0
	var bed_r := 96.0
	# The far back wheel, mostly hidden behind the bed.
	_wheel(ci, Vector2(66, 4) + DEPTH, Color("#2a1f18"), 0.0)
	# Inside the bed: the floor in shadow, the far board's inner face ember-lit.
	var tl := Vector2(bed_l + 6, -BED_H)
	var tr := Vector2(bed_r, -BED_H)
	ci.draw_colored_polygon(PackedVector2Array([tl, tr, tr + DEPTH, tl + DEPTH]), Color("#1e1611"))
	ci.draw_colored_polygon(PackedVector2Array([tl + DEPTH, tr + DEPTH, tr + DEPTH + Vector2(0, 7), tl + DEPTH + Vector2(0, 7)]), Color("#4a3426"))
	ci.draw_line(tl + DEPTH, tr + DEPTH, Color(MOON, 0.35), 1.2, true)   # moon on the far board
	# The tailboard (the end face), turned from the moon: darker.
	ci.draw_colored_polygon(PackedVector2Array([Vector2(bed_r, 0), Vector2(bed_r, -BED_H), tr + DEPTH, Vector2(bed_r, 0) + DEPTH]), Color("#33261d"))
	ci.draw_line(Vector2(bed_r, 0) + DEPTH * 0.5, Vector2(bed_r, -BED_H) + DEPTH * 0.5, Color("#1d1612"), 1.0, true)
	# The near side: charred planks, burned through to a ragged edge at the front.
	var side := PackedVector2Array([Vector2(-70, 0), Vector2(bed_r, 0), Vector2(bed_r, -BED_H), Vector2(bed_l + 6, -BED_H),
		Vector2(-86, -15), Vector2(-77, -10), Vector2(-85, -5), Vector2(-76, 0)])
	ci.draw_colored_polygon(side, Color("#4e3a2c"))
	for k in 3:   # plank seams
		var y := -6.0 - k * 5.5
		ci.draw_line(Vector2(-80 + k * 2, y), Vector2(bed_r, y), Color("#2a1f18"), 1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-76, 0), Vector2(-30, 0), Vector2(-38, -BED_H), Vector2(bed_l + 6, -BED_H),
		Vector2(-86, -15), Vector2(-77, -10), Vector2(-85, -5)]), Color(CHAR, 0.8))   # blackened where the fire took it
	ci.draw_line(Vector2(bed_l + 6, -BED_H), Vector2(bed_r, -BED_H), Color(MOON, 0.5), 1.5, true)   # moonlit top edge
	ci.draw_line(Vector2(-70, 1), Vector2(bed_r, 1), Color(0, 0, 0, 0.5), 3.0, true)   # shade under the bed
	ci.draw_line(Vector2(-70, 0), Vector2(bed_r, 0), Color(EMBER, 0.4 * flick), 1.5, true)   # ember-lit bottom edge
	for k in 5:   # smouldering patches where it burned through, each glowing on its own beat
		var g := 0.55 + 0.45 * sin(time * (2.0 + k * 0.7) + k * 1.9)
		var sp := Vector2(-80 + k * 10.0, -4.0 - fposmod(k * 7.0, 14.0))
		_ellipse(ci, sp, Vector2(7, 3), Color(EMBER, 0.18 * g))
		_ellipse(ci, sp, Vector2(3, 1.5), Color("#ffd08a", 0.8 * g))
	# The near back wheel, and the stub of the broken front axle.
	ci.draw_line(Vector2(-58, 0), Vector2(-50, 7), Color("#1d1612"), 5.0, true)
	ci.draw_circle(Vector2(-50, 7), 2.5, Color(EMBER, 0.7 * flick))
	_wheel(ci, Vector2(66, 4), Color("#4a3628"), flick)
	# The bows that held the cover: arches from the near board over to the far
	# one. The second snapped in the fire; the last three still carry a
	# tattered, burn-holed cover.
	for k in BOWS:
		_bow(ci, k, flick)
	_canvas(ci, time, flick)
	_canvas_flap(ci, time, flick)
	for k in range(2, BOWS):   # the near legs of the covered bows, over the canvas
		var pts := PackedVector2Array()
		for j in 5:
			pts.append(_bow_pt(k, j / 14.0))
		ci.draw_polyline(pts, CHAR, 4.0, true)
	_crow(ci, _bow_pt(0, 0.5), time)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Smoke: soft grey puffs rising from the bed, leaning with the wind.
	for k in 6:
		var life := fposmod(time * 0.12 + k / 6.0, 1.0)
		var p := Vector2(cx - 30 + k * 14.0 + life * 40.0, ground - 40 - life * 110.0)
		ci.draw_circle(p, 10.0 + life * 22.0, Color(ASH, 0.18 * (1.0 - life)))
	# The ash heap in front: grey mound, ember cracks glowing through it.
	var heap := Vector2(cx + 4, ground - 2)
	for k in 6:
		ci.draw_circle(heap + Vector2(0, -2), 34.0 + k * 6.0, Color(EMBER, 0.03 * flick))
	_ellipse(ci, heap, Vector2(70, 14), Color("#57504b"))
	_ellipse(ci, heap + Vector2(-6, -4), Vector2(52, 9), Color("#6e6660"))
	_ellipse(ci, heap + Vector2(-14, -7), Vector2(28, 4), Color(MOON, 0.12))   # moon on the heap's crown
	for k in 7:
		var a := Vector2(-56 + k * 17.0, -2 + (k % 3) * 2.0)
		ci.draw_line(heap + a, heap + a + Vector2(9, -2 + (k % 2) * 3), Color(EMBER, 0.75 * flick), 1.5, true)
	if _sifted:   # the dice in the ash: lit from below, a pale top face
		for i in _offer.size():
			if i == _taken:
				continue
			var dp := heap + Vector2(-34 + i * 34.0, -8 - (i % 2) * 3.0)
			var pulse := 0.6 + 0.4 * sin(time * 3.0 + i)
			ci.draw_circle(dp, 13.0, Color(EMBER, 0.16 * pulse))
			_ellipse(ci, dp + Vector2(0, 7), Vector2(9, 2.5), Color(0, 0, 0, 0.5))   # contact shadow
			ci.draw_rect(Rect2(dp - Vector2(7, 6), Vector2(14, 12)), Color("#3a302b"))   # sooty sides
			ci.draw_colored_polygon(PackedVector2Array([dp + Vector2(-7, -6), dp + Vector2(7, -6), dp + Vector2(4, -10), dp + Vector2(-4, -10)]), Color("#d8cfc4"))   # top
			ci.draw_line(dp + Vector2(-7, 6), dp + Vector2(7, 6), Color(EMBER, 0.6 * pulse), 1.5)   # warm bottom edge
			ci.draw_line(dp + Vector2(-2, -1), dp + Vector2(3, 3), Color(EMBER, 0.9 * pulse), 1.2, true)   # the crack
	for k in 3:   # a faint fog bank drifting in front of the wreck
		var fx := fposmod(cx - 260.0 + time * (10.0 + k * 4.0) + k * 170.0, sz.x + 200.0) - 100.0
		_ellipse(ci, Vector2(fx, ground - 4.0 - k * 6.0), Vector2(120.0, 10.0), Color(MOON, 0.07))


const DEPTH := Vector2(20, -14)   ## the wagon's far side, seen from a little above
const BED_H := 22.0               ## height of the bed's side boards
const BOW_H := 34.0               ## how far the bows rise over the bed
const BOWS := 5
const CANVAS := Color("#9a8c76")


## Point u (0 near board .. 1 far board) along bow k, in the wagon's frame.
func _bow_pt(k: int, u: float) -> Vector2:
	var x := -66.0 + k * 40.0
	return Vector2(x, -BED_H) + DEPTH * u + Vector2(0, -sin(u * PI) * BOW_H)


## A bow: an arch over the bed, charred, with moon on its crown. Bow 1
## snapped in the fire: a jagged stump with a live ember, its top fallen in.
func _bow(ci: CanvasItem, k: int, flick: float) -> void:
	var span := 0.42 if k == 1 else 1.0
	var pts := PackedVector2Array()
	for j in 15:
		pts.append(_bow_pt(k, span * j / 14.0))
	ci.draw_polyline(pts, Color("#1d1612"), 6.0, true)
	ci.draw_polyline(pts, CHAR, 4.0, true)
	ci.draw_polyline(pts.slice(int(4 * span), pts.size() if span < 1.0 else 11), Color(MOON, 0.35), 1.5, true)
	ci.draw_circle(pts[0], 2.5, Color(EMBER, 0.6 * flick))   # its foot still glowing
	if span < 1.0:
		var tip := pts[pts.size() - 1]
		ci.draw_line(tip, tip + Vector2(-2, -5), CHAR, 2.0, true)   # splinters
		ci.draw_line(tip, tip + Vector2(4, -3), CHAR, 2.0, true)
		ci.draw_circle(tip, 6.0, Color(EMBER, 0.2 * flick))
		ci.draw_circle(tip, 3.0, Color(EMBER, 0.85 * flick))
		var a := _bow_pt(k, 1.0) + Vector2(-18, 3)   # its top, fallen across the bed
		var b := _bow_pt(k, 1.0) + Vector2(4, 0)
		ci.draw_line(a, b, Color("#1d1612"), 5.0, true)
		ci.draw_line(a, b, CHAR, 3.0, true)
		ci.draw_circle(a, 2.0, Color(EMBER, 0.7 * flick))


## The tattered cover over bows 2-4: strips of canvas sagging between
## neighbouring bows, lit by the moon on top and the embers from below; a few
## strips burned away (their edges still glowing), the hem torn into tatters.
func _canvas(ci: CanvasItem, time: float, flick: float) -> void:
	var steps := 10
	for k in range(2, BOWS - 1):
		for j in range(steps - 1, -1, -1):   # far side first: the near side hides it
			var u0 := float(j) / steps
			var u1 := float(j + 1) / steps
			var hole := fposmod(sin(k * 12.9 + j * 78.2) * 43758.5, 1.0) < 0.2 or (k == 2 and j < 2)
			var q := PackedVector2Array([_bow_pt(k, u0), _sag(k, u0), _bow_pt(k + 1, u0),
				_bow_pt(k + 1, u1), _sag(k, u1), _bow_pt(k, u1)])
			if hole:   # burned through: the dark inside of the hood, a singed rim still glowing
				_strip(ci, q, Color("#150f0c"))
				ci.draw_polyline(PackedVector2Array([q[0], q[1], q[2]]), Color(EMBER, 0.6 * flick), 1.2, true)
				continue
			# Faces up near the crown (moonlit), down at the near side (dark, ember-warm);
			# each strip a touch different, like weathered cloth.
			var lit := pow(sin((u0 + u1) * 0.5 * PI), 1.5)
			var col := (CANVAS * (0.3 + 0.7 * lit) * (0.92 + 0.08 * sin(k * 3.1 + j * 1.7))).lerp(EMBER, 0.14 * (1.0 - lit))
			col.a = 1.0
			_strip(ci, q, col)
			ci.draw_polyline(PackedVector2Array([q[0], q[1], q[2]]), Color(0, 0, 0, 0.18), 1.0, true)   # the fold between strips
	for k in range(2, BOWS - 1):   # the bottom hem: sooty and torn into tatters
		var a := _bow_pt(k, 0.0)
		var b := _bow_pt(k + 1, 0.0)
		for t in 5:
			var x0 := a.lerp(b, t / 5.0)
			var x1 := a.lerp(b, (t + 1) / 5.0)
			var drop := 4.0 + fposmod(k * 5.3 + t * 3.7, 5.0) + sin(time * 1.6 + t + k) * 0.8
			ci.draw_primitive(PackedVector2Array([x0, x1, x0.lerp(x1, 0.5) + Vector2(0, drop)]), PackedColorArray([CANVAS * 0.32]), PackedVector2Array())
		ci.draw_line(a, b, Color(CHAR, 0.7), 2.0, true)


## One strip of cover (6 points: near bow, sag, far bow, then back) as two
## quads, drawn without triangulation, so a strip squeezed thin at the crown
## can't fail to draw.
static func _strip(ci: CanvasItem, q: PackedVector2Array, col: Color) -> void:
	var c := PackedColorArray([col])
	ci.draw_primitive(PackedVector2Array([q[0], q[1], q[4], q[5]]), c, PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([q[1], q[2], q[3], q[4]]), c, PackedVector2Array())


## Where the cover sags between bows k and k + 1 at point u (most at the crown).
func _sag(k: int, u: float) -> Vector2:
	return _bow_pt(k, u).lerp(_bow_pt(k + 1, u), 0.5) + Vector2(0, 2.0 + 5.0 * sin(u * PI))


## A ragged flap hanging off the last bow's near leg, stirring in the wind.
func _canvas_flap(ci: CanvasItem, time: float, flick: float) -> void:
	var top := _bow_pt(BOWS - 1, 0.28)
	var sway := sin(time * 1.3) * 3.0
	var flap := PackedVector2Array([top, _bow_pt(BOWS - 1, 0.05), Vector2(top.x + 2 + sway, -BED_H + 10),
		Vector2(top.x - 3 + sway * 0.7, -BED_H + 5), Vector2(top.x - 7 + sway * 0.5, -BED_H + 12), Vector2(top.x - 10 + sway * 0.3, top.y + 12)])
	for i in range(1, flap.size() - 1):   # a fan from the top: it sways, and a fan can't fail to draw
		ci.draw_primitive(PackedVector2Array([flap[0], flap[i], flap[i + 1]]), PackedColorArray([CANVAS * 0.55]), PackedVector2Array())
	ci.draw_polyline(flap.slice(2, 6), Color(EMBER, 0.6 * flick), 1.2, true)


## Something that stands out: a crow perched on the first bow, black against
## the sky, the embers caught in its eye. Every few seconds it turns its head.
func _crow(ci: CanvasItem, at: Vector2, time: float) -> void:
	var p := at + Vector2(0, -5)
	var look := -1.0 if fposmod(time, 5.0) < 2.6 else 1.0   # which way it faces
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-6 * look, 1), p + Vector2(-13 * look, 3), p + Vector2(-12 * look, 6), p + Vector2(-5 * look, 3)]), Color("#0b0a0d"))   # tail
	_ellipse(ci, p, Vector2(7, 4.5), Color("#0b0a0d"))   # body
	ci.draw_arc(p + Vector2(0, -1), 6.0, PI * 1.15, PI * 1.85, 8, Color(MOON, 0.45), 1.2, true)   # moon on its back
	var h := p + Vector2(5 * look, -4)
	ci.draw_circle(h, 3.2, Color("#0b0a0d"))   # head
	ci.draw_colored_polygon(PackedVector2Array([h + Vector2(2.5 * look, -1), h + Vector2(7 * look, 0.5), h + Vector2(2.5 * look, 1)]), Color("#2a2622"))   # beak
	ci.draw_circle(h + Vector2(1.2 * look, -0.8), 0.9, Color("#ffb060"))   # the ember in its eye
	ci.draw_line(p + Vector2(-1, 4), p + Vector2(-1, 6), Color("#0b0a0d"), 1.0)   # feet on the bow
	ci.draw_line(p + Vector2(2, 4), p + Vector2(2, 6), Color("#0b0a0d"), 1.0)


## A wagon wheel on the side plane (a true circle): rim, spokes, hub, a sliver
## of its thickness, moon on the top of the rim; ember on its underside.
func _wheel(ci: CanvasItem, c: Vector2, col: Color, flick: float) -> void:
	ci.draw_arc(c + DEPTH * 0.12, 18.0, 0.0, TAU, 28, col.darkened(0.45), 5.0, true)   # the rim's thickness
	ci.draw_arc(c, 18.0, 0.0, TAU, 28, col, 4.0, true)
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		ci.draw_line(c, c + Vector2(cos(a), sin(a)) * 16.0, col.lightened(0.1), 2.0, true)
	ci.draw_circle(c, 4.0, col.darkened(0.2))
	if flick > 0.0:
		ci.draw_arc(c, 18.0, PI * 1.15, PI * 1.6, 8, Color(MOON, 0.4), 1.5, true)
		ci.draw_arc(c, 18.0, PI * 0.2, PI * 0.7, 8, Color(EMBER, 0.45 * flick), 1.5, true)
