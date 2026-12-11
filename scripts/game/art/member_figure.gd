extends Node2D
## A riding caravan member, drawn in 2.5D beside the fire. Purely visual:
## an idle loop per member, and react() makes them hop and glow when their
## ability fires. Drawn facing +x and mirrored so they always face the fire,
## which lights their front.

var kind := "cook"
var world := Vector2.ZERO
var board
var _t := 0.0
var _pulse := 0.0   # 1 right after react(), fading
var _flip := 1.0
var _outline := false   # first pass: every solid shape drawn fat and dark, so only the silhouette shows
const OUTLINE := Color("#1a110c", 0.9)
var _u := 1.0       # current draw scale, so edge feathering stays ~1 screen pixel
var mist_at = null  # Mina: her node's world point (her mist ring is drawn there by its vent)


func setup(k: String, w: Vector2, bd) -> void:
	kind = k
	world = w
	board = bd
	_flip = -1.0 if w.x > 0.0 else 1.0
	_t = randf() * 10.0
	position = board.proj(world)


func react() -> void:
	_pulse = 1.0


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 1.4)
	queue_redraw()


# ------------------------------------------------------------ primitives
func _ell(c: Vector2, rx: float, ry: float, from := 0.0, to := TAU, n := 36) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n + 1:
		var a := lerpf(from, to, float(k) / n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _e(c: Vector2, rx: float, ry: float, col: Color) -> void:
	if _outline:
		if col.a >= 0.6:
			var o := 1.3 / _u
			draw_colored_polygon(_ell(c, rx + o, ry + o), OUTLINE)
		return
	var pts := _ell(c, rx, ry)
	draw_colored_polygon(pts, col)
	_soft_edge(pts, col)


## Fills have hard, stair-stepped edges; a hairline of the same colour round
## them, antialiased, smooths the silhouette.
func _soft_edge(pts: PackedVector2Array, col: Color) -> void:
	if col.a < 0.6:
		return
	var ring := pts.duplicate()
	if ring[0] != ring[ring.size() - 1]:
		ring.append(ring[0])
	draw_polyline(ring, col, 1.1 / _u, true)


## A rounded, fire-lit shape: a soft ramp from a shadowed back to a lit front,
## and a gentle sheen toward the fire.
func _blob(c: Vector2, rx: float, ry: float, col: Color) -> void:
	if _outline:
		_e(c, rx, ry, col)
		return
	var dark := col.darkened(0.45)
	var steps := 4
	for k in steps + 1:
		var f := float(k) / steps
		var sc := lerpf(1.0, 0.8, f)
		_e(c + Vector2(rx * 0.18, -ry * 0.1) * f, rx * sc, ry * lerpf(1.0, 0.86, f), dark.lerp(col, smoothstep(0.0, 1.0, f)))
	var hi := col.lightened(0.3)
	for k in 3:
		var f := float(k) / 2.0
		draw_colored_polygon(_ell(c + Vector2(rx * 0.38, -ry * 0.34), rx * lerpf(0.42, 0.22, f), ry * lerpf(0.36, 0.18, f)), Color(hi, 0.35 + 0.3 * f))


func _poly(pts: Array, col: Color) -> void:
	var p := PackedVector2Array(pts)
	if _outline:
		if col.a >= 0.6:
			var ring := p.duplicate()
			ring.append(p[0])
			draw_colored_polygon(p, OUTLINE)
			draw_polyline(ring, OUTLINE, 2.6 / _u, true)
		return
	draw_colored_polygon(p, col)
	_soft_edge(p, col)


func _dw_circle(c: Vector2, r: float, col: Color) -> void:
	if not _outline:
		draw_circle(c, r, col)


func _dw_arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w := -1.0, aa := false) -> void:
	if not _outline:
		draw_arc(c, r, a0, a1, n, col, w, aa)


func _dw_polyline(pts: PackedVector2Array, col: Color, w := -1.0, aa := false) -> void:
	if not _outline:
		draw_polyline(pts, col, w, aa)


func _dw_rect(r: Rect2, col: Color, filled := true, w := -1.0) -> void:
	if not _outline:
		draw_rect(r, col, filled, w)


func _line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	if _outline:
		if col.a >= 0.6 and w >= 1.2:
			draw_line(a, b, OUTLINE, w + 2.6 / _u, true)
		return
	draw_line(a, b, col, w, true)


## The shared upper half of the human members: torso, arms reaching to the
## given hands, and a head. Returns the head's centre for hats.
func _person(base: Vector2, coat: Color, hand_a: Vector2, hand_b: Vector2, wide := 1.0) -> Vector2:
	var skin := Color("#e0a77c")
	var sh := base + Vector2(1, -16)
	_line(sh + Vector2(-3, 0), hand_b, coat.darkened(0.5), 4.5)   # far arm
	draw_circle(hand_b, 2.2, skin.darkened(0.3))
	_blob(base + Vector2(0, -8), 10.0 * wide, 13.0, coat)
	var head := base + Vector2(2, -27)
	_e(head + Vector2(-0.5, 7), 4.0, 2.0, skin.darkened(0.5))      # neck
	_blob(head, 7.0, 7.5, skin)
	draw_circle(head + Vector2(4.6, -0.5), 1.0, Color("#2a1a14"))  # eye
	_e(head + Vector2(7, 1.5), 1.6, 1.3, skin.darkened(0.15))      # nose
	_line(sh + Vector2(3, 0), hand_a, coat.darkened(0.15), 4.5)    # near arm
	draw_circle(hand_a, 2.3, skin)
	return head


func _ring(u: float) -> void:
	if _pulse <= 0.0:
		return
	var r := 26.0 + 22.0 * (1.0 - _pulse)
	draw_polyline(_ell(Vector2.ZERO, r, r * 0.42, 0, TAU, 32), Color("#ffd58f", _pulse * 0.9), 2.0 / u, true)
	_e(Vector2.ZERO, r * 0.8, r * 0.33, Color("#ffb04a", _pulse * 0.18))


# ------------------------------------------------------------ draw
func _draw() -> void:
	var u: float = board.view_scale * 1.6
	_u = u
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(u * _flip, u))
	var calm := kind == "lamplighter"   # his lamp fires often: the lantern flares instead
	if not calm:
		_ring(u)
	if kind == "flier":   # he's aloft: a small soft shadow that breathes with his bob
		var g := 1.0 - 0.12 * sin(_t * 2.2)
		_e(Vector2(0, 0), 12.0 * g, 3.8 * g, Color(0, 0, 0, 0.22))
		_e(Vector2(0.5, 0), 6.5 * g, 2.0 * g, Color(0, 0, 0, 0.3))   # a firmer core
	elif kind == "mystic":   # her robes pool wide on the ground; her mist ring round her
		_mist_ring()
		_e(Vector2(1, 0), 18.0, 5.5, Color(0, 0, 0, 0.36))
		_e(Vector2(2, 0), 11.0, 3.2, Color(0, 0, 0, 0.3))
	else:
		_e(Vector2(2, 0), 22.0, 6.5, Color(0, 0, 0, 0.32))   # shadow
	var hop := 0.0 if calm else -sin(PI * _pulse) * 5.0
	draw_set_transform(Vector2(0, hop * u), 0.0, Vector2(u * _flip, u))
	for pass_i in 2:   # outline pass, then the figure itself
		_outline = pass_i == 0
		_draw_member()
	_outline = false
	if kind != "flier" and Run.cheered(kind):   # Fezziwig's moth dust hangs about whoever he cheers on
		dust(self, Vector2(0, -2), 16.0, 44.0, _t, 0.9)


## Fezziwig's Good Cheer: a faint cloud of moth dust drifting up round
## someone. Seven soft motes, one glinting: cheap enough to draw every frame.
static func dust(ci: CanvasItem, c: Vector2, rx: float, h: float, t: float, s: float) -> void:
	for i in 7:
		var life := fmod(t * 0.22 + i / 7.0, 1.0)
		var x := sin(i * 2.39 + t * 0.5) * rx * (0.55 + 0.45 * life)
		var a := sin(life * PI) * (0.55 if i == 0 else 0.3)
		ci.draw_circle(c + Vector2(x, -life * h), s * (1.0 + 0.4 * sin(i * 1.7 + t * 2.0)), Color(0.93, 0.96, 0.76, a))


func _draw_member() -> void:
	match kind:
		"cook": _draw_cook()
		"tinker": _draw_tinker()
		"cat": _draw_cat()
		"hound": _draw_hound()
		"lamplighter": _draw_lamplighter()
		"smith": _draw_smith()
		"priest": _draw_priest()
		"flier": _draw_flier()
		"mystic": _draw_mystic()


## Carson: on a stool, stirring a stew pot over a little tripod fire.
func _draw_cook() -> void:
	var wood := Color("#6b4528")
	_line(Vector2(-6, 0), Vector2(-4, -11), wood.darkened(0.3), 2.5)
	_line(Vector2(6, 0), Vector2(4, -11), wood, 2.5)
	_e(Vector2(0, -11), 10.0, 3.0, wood.lightened(0.1))
	_e(Vector2(9, -1), 4.0, 2.0, Color("#2b2019"))   # boots
	_e(Vector2(12, 0), 4.0, 2.0, Color("#3a2a20"))
	_blob(Vector2(5, -12), 9.0, 5.0, Color("#4d5a73"))   # lap
	# the pot
	var p := Vector2(27, -6)
	_dw_circle(p + Vector2(0, 5), 4.0 + sin(_t * 9.0) * 0.6, Color("#ff9a3a", 0.85))
	_line(p + Vector2(-9, 6), p + Vector2(0, -16), Color("#3b3633"), 1.6)
	_line(p + Vector2(9, 6), p + Vector2(0, -16), Color("#3b3633"), 1.6)
	_blob(p + Vector2(0, -4), 9.0, 7.0, Color("#3a3634"))
	_e(p + Vector2(0, -10), 9.0, 2.6, Color("#5a5450"))
	_e(p + Vector2(0, -10), 7.6, 1.9, Color("#c9672e"))
	for i in 3:   # steam
		var k := fmod(_t * 0.5 + i / 3.0, 1.0)
		var s := p + Vector2(-4 + i * 4 + sin(_t * 2.0 + i) * 2.5, -13 - k * 18)
		_dw_circle(s, 2.0 + k * 2.5, Color(1, 1, 1, 0.22 * (1.0 - k)))
	var a := _t * 2.6
	var hand := p + Vector2(cos(a) * 4.0 - 2.0, -16 + sin(a) * 1.2)
	_line(hand, p + Vector2(cos(a) * 3.0, -10 + sin(a) * 1.0), Color("#b98a5a"), 1.6)
	var head := _person(Vector2(0, -12), Color("#4d5a73"), hand, Vector2(14, -17))
	_e(Vector2(4.5, -16), 4.5, 7.0, Color("#eee6da"))   # apron
	_e(Vector2(5.5, -17), 2.2, 4.0, Color("#ffffff", 0.35))
	# chef's hat
	_poly([head + Vector2(-6, -4), head + Vector2(6, -4), head + Vector2(6, -8), head + Vector2(-6, -8)], Color("#dcd6cc"))
	_blob(head + Vector2(0, -12), 7.5, 6.0, Color("#f4efe6"))


## Terry: kneeling, turning a brass gear in his hands; a toolbox beside him.
func _draw_tinker() -> void:
	var tb := Vector2(-17, -1)   # toolbox
	_poly([tb + Vector2(-8, 0), tb + Vector2(8, 0), tb + Vector2(8, -9), tb + Vector2(-8, -9)], Color("#7a2f22"))
	_poly([tb + Vector2(-8, -9), tb + Vector2(8, -9), tb + Vector2(10, -12), tb + Vector2(-6, -12)], Color("#a5443a"))
	_line(tb + Vector2(-3, -12), tb + Vector2(-2, -15), Color("#888"), 1.2)
	_line(tb + Vector2(-2, -15), tb + Vector2(4, -15), Color("#888"), 1.2)
	_line(tb + Vector2(4, -15), tb + Vector2(5, -12), Color("#888"), 1.2)
	_e(Vector2(10, -2), 9.0, 3.5, Color("#2e3a24"))   # kneeling legs
	_e(Vector2(15, -1), 3.5, 2.2, Color("#2b2019"))
	var g := Vector2(15, -16)
	var head := _person(Vector2(0, -4), Color("#4f6b3a"), g + Vector2(-2, 3), g + Vector2(3, -2))
	# the gear
	var rot := _t * 1.6
	var pts := []
	for k in 16:
		var a := rot + TAU * k / 16.0
		pts.append(g + Vector2.from_angle(a) * (6.5 if k % 2 == 0 else 4.8))
	_poly(pts, Color("#b8863a"))
	_dw_circle(g, 3.6, Color("#d9a94e"))
	_dw_circle(g, 1.4, Color("#5a3d1a"))
	if fmod(_t, 2.3) < 0.18:
		for i in 4:
			var d := Vector2.from_angle(i * 1.7 + _t * 3.0) * (6.0 + fmod(_t, 2.3) * 40.0)
			_dw_circle(g + d, 0.9, Color("#ffe6a0"))
	# cap with goggles
	_e(head + Vector2(0, -4), 7.6, 5.0, Color("#5b3d28"))
	_e(head + Vector2(5, -4), 4.5, 1.6, Color("#4a311f"))
	_dw_circle(head + Vector2(2, -3), 2.2, Color("#c99b45"))
	_dw_circle(head + Vector2(5.5, -3), 2.2, Color("#c99b45"))
	_dw_circle(head + Vector2(2, -3), 1.3, Color("#9fd7e8"))
	_dw_circle(head + Vector2(5.5, -3), 1.3, Color("#9fd7e8"))


## Carl: curled up asleep on a crate; ears twitch now and then.
func _draw_cat() -> void:
	var wood := Color("#8a5f36")
	_poly([Vector2(-13, 0), Vector2(11, 0), Vector2(11, -16), Vector2(-13, -16)], wood.darkened(0.2))
	_poly([Vector2(11, 0), Vector2(16, -4), Vector2(16, -20), Vector2(11, -16)], wood.darkened(0.5))
	_poly([Vector2(-13, -16), Vector2(11, -16), Vector2(16, -20), Vector2(-8, -20)], wood.lightened(0.1))
	for y in [-5.5, -10.5]:
		_line(Vector2(-13, y), Vector2(11, y), wood.darkened(0.45), 0.8)
	_line(Vector2(-13, -16), Vector2(11, 0), wood.darkened(0.4), 1.0)
	var fur := Color("#c98a4b")
	var awake := _pulse > 0.0
	var tail := _t * 1.2
	var tp := []
	for k in 9:
		var a := lerpf(2.6, 5.2, k / 8.0)
		tp.append(Vector2(-1, -22) + Vector2(cos(a) * 11.0, sin(a) * 4.5 + sin(tail + k * 0.5) * 0.5 * k / 8.0))
	_dw_polyline(PackedVector2Array(tp), fur.darkened(0.35), 3.2, true)
	_blob(Vector2(-1, -24), 10.5, 5.5, fur)
	for x in [-6, -2, 2]:   # stripes
		_line(Vector2(x, -29), Vector2(x + 1.5, -25), fur.darkened(0.35), 1.2)
	var hd := Vector2(8, -26 - (3.0 if awake else 0.0))
	var tw := 0.0
	if awake or fmod(_t, 3.1) < 0.25:
		tw = 1.0
	_poly([hd + Vector2(-4, -2), hd + Vector2(-3 - tw, -8), hd + Vector2(0, -3)], fur.darkened(0.2))
	_poly([hd + Vector2(1, -3), hd + Vector2(3 + tw, -8.5), hd + Vector2(5, -2)], fur)
	_poly([hd + Vector2(1.8, -3.5), hd + Vector2(3 + tw, -7), hd + Vector2(4, -3)], Color("#e8a0a0"))
	_blob(hd, 5.5, 4.6, fur)
	_e(hd + Vector2(3.5, 1.2), 2.4, 1.6, Color("#f0d4b0"))
	_dw_circle(hd + Vector2(5.4, 0.6), 0.8, Color("#d77"))
	if awake:
		_dw_circle(hd + Vector2(2.5, -1.2), 1.1, Color("#9be05a"))
	else:
		_line(hd + Vector2(1.2, -1.0), hd + Vector2(3.6, -0.8), Color("#3a2414"), 0.8)
		var z := fmod(_t * 0.4, 1.0)
		if not _outline:
			draw_string(ThemeDB.fallback_font, hd + Vector2(-2 + z * 4, -10 - z * 10), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.5 * (1.0 - z)))


## Hella: lying by the fire, head up, tail thumping; barks on react().
func _draw_hound() -> void:
	var fur := Color("#8b5a32")
	var wag := sin(_t * (9.0 if _pulse > 0.0 else 3.0)) * 0.5
	var tail_end := Vector2(-16, -8) + Vector2.from_angle(PI + 0.3 + wag) * 10.0
	_line(Vector2(-14, -8), tail_end, fur.darkened(0.3), 3.0)
	_blob(Vector2(-2, -7), 16.0, 7.0, fur)
	_e(Vector2(-6, -11), 6.0, 2.0, fur.lightened(0.15))
	_e(Vector2(20, -1.5), 5.0, 2.0, fur.darkened(0.15))   # paws
	_e(Vector2(15, 0), 5.0, 2.0, fur)
	_e(Vector2(10, -7), 3.6, 3.4, Color("#d9b58a"))   # chest
	var up := 4.0 if _pulse > 0.0 else 0.0
	var hd := Vector2(14, -15 - up)
	_line(Vector2(10, -10), hd + Vector2(-1, 4), Color("#b8322a"), 2.0)   # collar
	_blob(hd, 6.5, 5.5, fur)
	_blob(hd + Vector2(6.5, 2), 4.2, 2.8, Color("#c89868"))
	_dw_circle(hd + Vector2(10.5, 0.8), 1.4, Color("#1c1210"))
	_dw_circle(hd + Vector2(2.5, -1.8), 1.0, Color("#1c1210"))
	_e(hd + Vector2(-2.5, 1.5), 2.6, 4.8, fur.darkened(0.4))   # floppy ear
	if _pulse > 0.4:   # bark
		_poly([hd + Vector2(5, 4), hd + Vector2(10, 4), hd + Vector2(8, 7)], Color("#5a1f1f"))
		for i in 3:
			var r := 6.0 + i * 4.0 + (1.0 - _pulse) * 10.0
			_dw_arc(hd + Vector2(12, 1), r, -0.6, 0.6, 8, Color("#ffd58f", _pulse * 0.8), 1.2, true)


## Leopold: tall in a top hat, his lamplighter's pole, a small hand lantern.
func _draw_lamplighter() -> void:
	var coat := Color("#2f4a45")
	_line(Vector2(-3, 0), Vector2(-2, -14), Color("#2a2420"), 3.5)
	_line(Vector2(3, 0), Vector2(3, -14), Color("#34302a"), 3.5)
	_e(Vector2(-2, 0), 3.5, 1.6, Color("#1d1814"))
	_e(Vector2(5, 0.5), 3.5, 1.6, Color("#1d1814"))
	_poly([Vector2(-8, -12), Vector2(9, -12), Vector2(7, -30), Vector2(-6, -30)], coat.darkened(0.2))
	_poly([Vector2(1, -12), Vector2(9, -12), Vector2(7, -30), Vector2(2, -30)], coat)
	var sway := sin(_t * 1.7) * 0.18
	var lh := Vector2(11, -20)
	var lc := lh + Vector2.from_angle(PI / 2 + sway) * 8.0
	var pole_hand := Vector2(-6, -26)
	var head := _person(Vector2(0, -18), coat, lh, pole_hand, 0.85)
	_line(Vector2(-9, -2), Vector2(-3, -60), Color("#6b4a2a"), 1.6)   # pole
	_dw_arc(Vector2(-1.5, -60), 2.5, PI, TAU + 0.6, 8, Color("#c99b45"), 1.2, true)
	_line(lh, lc + Vector2(0, -3.5), Color("#333"), 0.8)
	var glow := 0.55 + 0.1 * sin(_t * 13.0) + _pulse * 0.5
	_dw_circle(lc, 9.0, Color("#ffb04a", 0.16 * glow))
	_poly([lc + Vector2(-3, -3.5), lc + Vector2(3, -3.5), lc + Vector2(3, 3), lc + Vector2(-3, 3)], Color("#2a2622"))
	_poly([lc + Vector2(-2, -2.5), lc + Vector2(2, -2.5), lc + Vector2(2, 2), lc + Vector2(-2, 2)], Color("#ffd27a").lerp(Color.WHITE, _pulse * 0.6))
	_poly([lc + Vector2(-4, -3.5), lc + Vector2(4, -3.5), lc + Vector2(0, -6)], Color("#2a2622"))
	# top hat
	_e(head + Vector2(0, -5), 9.0, 2.2, Color("#151313"))
	_poly([head + Vector2(-5.5, -5), head + Vector2(5.5, -5), head + Vector2(5, -17), head + Vector2(-5, -17)], Color("#1d1a1a"))
	_poly([head + Vector2(1.5, -5), head + Vector2(5.5, -5), head + Vector2(5, -17), head + Vector2(2, -17)], Color("#2c2826"))
	_poly([head + Vector2(-5.4, -6), head + Vector2(5.4, -6), head + Vector2(5.3, -8.5), head + Vector2(-5.3, -8.5)], Color("#7a2a22"))


## Simon: a burly smith at his anvil; the hammer rings now and then.
func _draw_smith() -> void:
	var cyc := fmod(_t, 1.6)
	var strike := cyc > 1.35 and cyc < 1.5
	var ang := lerpf(-0.2, -2.2, smoothstep(0.0, 1.25, cyc)) if cyc < 1.25 else lerpf(-2.2, 0.15, smoothstep(1.25, 1.4, cyc))
	_line(Vector2(-4, 0), Vector2(-3, -12), Color("#3b2f26"), 4.5)
	_line(Vector2(4, 0), Vector2(4, -12), Color("#4a3a2e"), 4.5)
	_e(Vector2(-3, 0), 4.0, 1.8, Color("#1d1814"))
	_e(Vector2(6, 0.5), 4.0, 1.8, Color("#1d1814"))
	# anvil
	var an := Vector2(24, 0)
	_poly([an + Vector2(-4, 0), an + Vector2(4, 0), an + Vector2(3, -8), an + Vector2(-3, -8)], Color("#3a3a3e"))
	_poly([an + Vector2(-8, -8), an + Vector2(7, -8), an + Vector2(13, -11), an + Vector2(7, -12), an + Vector2(-8, -12)], Color("#55565c"))
	_poly([an + Vector2(-8, -12), an + Vector2(7, -12), an + Vector2(13, -11), an + Vector2(6, -13.5), an + Vector2(-7, -13.5)], Color("#8a8c94"))
	_e(an + Vector2(0, -13.5), 4.0, 1.2, Color("#ff8a2a"))
	_dw_circle(an + Vector2(0, -14), 5.0, Color("#ff9a3a", 0.18))
	var sh := Vector2(2, -27)
	var hand := sh + Vector2.from_angle(ang) * 10.0 + Vector2(4, 2)
	var head := _person(Vector2(0, -12), Color("#7a5236"), hand, an + Vector2(-6, -15), 1.25)
	_poly([Vector2(-3, -6), Vector2(9, -6), Vector2(8, -24), Vector2(2, -24)], Color("#4a3020"))   # leather apron
	_e(head + Vector2(3, 5), 5.5, 4.0, Color("#3a2416"))   # beard
	_e(head + Vector2(-1, -4.5), 6.5, 3.0, Color("#3a2416"))   # hair
	var hd := hand + Vector2.from_angle(ang - PI / 2) * -9.0
	_line(hand, hd, Color("#6b4a2a"), 1.8)
	var hx := Vector2.from_angle(ang) * 3.5
	_line(hd - hx, hd + hx, Color("#4a4a50"), 4.5)
	if strike or _pulse > 0.5:
		for i in 6:
			var d := Vector2.from_angle(-PI * (0.1 + 0.8 * i / 5.0)) * (5.0 + (cyc - 1.35) * 90.0)
			_dw_circle(an + Vector2(0, -14) + d, 0.9, Color("#ffd27a"))


## Paolo: a hooded priest in a grey-brown robe, swinging a smoking censer on
## a chain. Rounded, fire-lit volumes like the others: a bell-shaped robe with
## a lit front, a cowl around his face, a shoulder cape. Once his Last Rites
## are spent the censer burns low.
func _draw_priest() -> void:
	var robe := Color("#5e5048")
	var skin := Color("#e0a77c")
	var spent: bool = Run.rites_used
	_e(Vector2(-2, 0.5), 3.5, 1.6, Color("#1d1814"))   # toes peeking out
	_e(Vector2(6, 1), 3.5, 1.6, Color("#1d1814"))
	# bell-shaped robe: a curved hem, shadowed back, lit front, a sheen down the front
	var hem := _ell(Vector2(0.5, -1), 11.0, 3.4, 0.0, PI, 14)
	var body := PackedVector2Array([Vector2(-6, -28), Vector2(7, -28)])
	body.append_array(hem)
	_poly(Array(body), robe.darkened(0.45))
	var front := PackedVector2Array([Vector2(-2, -28), Vector2(7, -28)])
	front.append_array(_ell(Vector2(2.5, -1), 9.0, 3.0, 0.0, PI * 0.62, 10))
	_poly(Array(front), robe)
	_poly([Vector2(5.5, -27), Vector2(7, -27), Vector2(10, -3), Vector2(7.5, -2)], robe.lightened(0.22))
	_dw_polyline(_ell(Vector2(0.5, -1), 11.0, 3.4, 0.0, PI, 14), robe.darkened(0.6), 1.0, true)   # hem edge
	_line(Vector2(-6, -15), Vector2(8.5, -15), Color("#c9b48a"), 1.5)   # rope belt
	_line(Vector2(6, -15), Vector2(7.5, -5), Color("#c9b48a"), 1.0)
	_dw_circle(Vector2(7.6, -4.5), 1.0, Color("#c9b48a"))
	var swing := sin(_t * 1.8) * 0.5
	var hand := Vector2(11, -19)
	var cz := hand + Vector2.from_angle(PI / 2 - swing) * 13.0
	var head := _person(Vector2(0, -16), robe, hand, Vector2(-5, -18), 0.9)
	_blob(Vector2(1, -27), 9.5, 5.5, robe)   # shoulder cape
	# cowl: a rounded hood, the face set back in its opening
	_blob(head + Vector2(-1, -0.5), 8.5, 9.0, robe.darkened(0.08))
	_e(head + Vector2(3.2, 1.2), 4.4, 5.6, Color("#1e1916"))           # shadow inside the hood
	_e(head + Vector2(4.0, 1.6), 3.4, 4.6, skin.darkened(0.25))
	_e(head + Vector2(4.6, 1.2), 2.4, 3.6, skin)
	_dw_circle(head + Vector2(5.2, 0.4), 0.9, Color("#2a1a14"))       # eye
	_e(head + Vector2(7.0, 2.2), 1.3, 1.1, skin.darkened(0.15))        # nose
	_dw_arc(head + Vector2(3.2, 1.2), 5.0, -PI * 0.55, PI * 0.5, 12, robe.lightened(0.3), 1.2, true)   # lit hood rim
	# censer: chain, a little brass pot with a lid, its coals and smoke
	_line(hand, cz + Vector2(0, -4), Color("#8a7a5a"), 0.7)
	var brass := Color("#b8902e")
	_e(cz + Vector2(0, 0.5), 3.8, 3.2, brass.darkened(0.4))
	_e(cz + Vector2(0.6, 0.2), 3.0, 2.6, brass)
	_e(cz + Vector2(1.4, -0.6), 1.0, 0.8, brass.lightened(0.5))
	_poly([cz + Vector2(-2.8, -2.0), cz + Vector2(2.8, -2.0), cz + Vector2(0.4, -5.2)], Color("#d9ae4a"))
	_dw_circle(cz + Vector2(0, 0.5), 5.0, Color("#ff9a3a", 0.0 if spent else 0.12 + 0.25 * _pulse))
	for k in 3:
		var f := fmod(_t * 0.35 + k / 3.0, 1.0)
		var sp := cz + Vector2(sin(_t + k * 2.0) * 3.0 + f * 4.0, -5.0 - f * 22.0)
		_dw_circle(sp, 1.5 + f * 3.0, Color(0.85, 0.82, 0.78, (0.12 if spent else 0.3) * (1.0 - f)))


## Fezziwig, the Friendly Flier: a little moth-folk in the merchant's mould,
## Luna-moth pale green wings (rounded, with long swallow tails and eyespots),
## a fluffy ruff, feathery antennae, a green tunic with maroon trim and a
## brown hem, a simple belt and brown tights. He hovers, wings beating, and
## waves. Lit from the fire (+x): a shadowed back, a lit front, cast shadows
## under the head, ruff and hem.
func _draw_flier() -> void:
	var c := Vector2(0, -34 + sin(_t * 2.2) * 3.0)   # hovering
	var flap := 0.72 + 0.28 * sin(_t * 9.0)
	var wing := Color("#c2eaa4")
	var edge := Color("#8e4a3e")   # the Luna moth's maroon leading edge
	var maroon := Color("#6e2430")
	var fur := Color("#f6e7c6")
	var fur_d := Color("#b9a27c")
	var shade := Color(0.08, 0.04, 0.06, 0.4)   # cast shadows
	# Wings: far (left) behind and in shadow, near (right) lit by the fire.
	for side: float in [-1.0, 1.0]:
		var col := wing.darkened(0.38) if side < 0 else wing
		var s := c + Vector2(side * 2.0, -6)
		var k := Vector2(side * flap, 1.0)
		var hind := _wing_shape([Vector2(0, 2), Vector2(11, 1), Vector2(15, 7), Vector2(13, 13), Vector2(9, 17), Vector2(10, 24),
			Vector2(12, 29), Vector2(12, 29), Vector2(8, 26), Vector2(5, 19), Vector2(2, 11)], s, k)
		var fore := _wing_shape([Vector2(0, 1), Vector2(4, -9), Vector2(12, -16), Vector2(20, -15), Vector2(21, -8), Vector2(15, 0), Vector2(5, 4)], s, k)
		for w in [hind, fore]:
			var under := []
			for p: Vector2 in w:
				under.append(p + Vector2(0, 1.0))
			_poly(under, col.darkened(0.5))   # the wing's edge: it has thickness
			_poly(w, col if w == fore else col.darkened(0.08))
			if not _outline:
				var inner := PackedVector2Array()   # darker toward the body, where the wing folds in
				for p: Vector2 in w:
					inner.append(s + (p - s) * 0.5)
				draw_colored_polygon(inner, Color(col.darkened(0.35), 0.45))
		if not _outline:
			_dw_polyline(PackedVector2Array(fore.slice(1, fore.size() / 2)), edge, 1.4, true)
			if side > 0:   # firelight along the near wings' outer rims
				_dw_polyline(PackedVector2Array(fore.slice(fore.size() / 2 - 2, fore.size() * 3 / 4)), Color("#fff2c8", 0.6), 0.8, true)
				_dw_polyline(PackedVector2Array(hind.slice(2, hind.size() / 2)), Color("#fff2c8", 0.5), 0.7, true)
			for v in 3:   # veins
				draw_line(s + Vector2(1, 1) * k, s + Vector2(10 + v * 3, -10 + v * 4) * k, Color(col.darkened(0.3), 0.5), 0.5, true)
			for e in [[Vector2(12, -7), 2.2], [Vector2(9, 8), 2.4]]:   # eyespots
				var ep: Vector2 = s + e[0] * k
				var r: float = e[1]
				_e(ep, r * flap, r, Color("#e8c45a") if side > 0 else Color("#a88a3e"))
				_e(ep, r * 0.6 * flap, r * 0.6, Color("#5a2e22"))
				draw_circle(ep + Vector2(-0.4, -0.5), 0.45, Color(1, 1, 1, 0.7 if side > 0 else 0.3))
	# Legs in brown tights, dangling and swaying; little dark slippers.
	var tights := Color("#6e4b31")
	for side: float in [-1.0, 1.0]:
		var hip := c + Vector2(side * 2.5, 8)
		var sway := sin(_t * 2.2 + side) * 1.5
		var foot := hip + Vector2(sway + 1.0, 13)
		_line(hip, foot, tights.darkened(0.4) if side < 0 else tights, 2.6)
		if side > 0 and not _outline:   # lit down the front of the near leg
			draw_line(hip + Vector2(1.0, 2), foot + Vector2(0.9, -1), Color(tights.lightened(0.3), 0.7), 0.6, true)
		_e(foot + Vector2(1.2, 0.6), 2.0, 1.1, Color("#2b1d14"))
	_dw_polyline(_ell(c + Vector2(0, 10.5), 6.5, 1.6, 0.0, PI, 10), shade, 2.0, true)   # the hem's shadow on his legs
	# Tunic: green in three tones (shadowed back, body, lit front), maroon trim, a brown hem, a belt.
	var green := Color("#4f8a3c")
	_poly([c + Vector2(-5.5, -7), c + Vector2(5.5, -7), c + Vector2(7.5, 9), c + Vector2(-7.5, 9)], green.darkened(0.5))
	_poly([c + Vector2(-1.5, -7), c + Vector2(5.5, -7), c + Vector2(7.5, 9), c + Vector2(0.5, 9)], green)
	_poly([c + Vector2(3.6, -7), c + Vector2(5.5, -7), c + Vector2(7.5, 9), c + Vector2(5.4, 9)], green.lightened(0.18))
	var brown := Color("#6b4528")
	_poly([c + Vector2(-7.5, 7), c + Vector2(7.5, 7), c + Vector2(8, 10), c + Vector2(-8, 10)], brown.darkened(0.4))
	_poly([c + Vector2(0.5, 7), c + Vector2(7.5, 7), c + Vector2(8, 10), c + Vector2(1, 10)], brown)
	if not _outline:
		for i in 4:   # its scalloped edge
			draw_circle(c + Vector2(-5.6 + i * 3.7, 10), 1.3, brown if i >= 2 else brown.darkened(0.4))
		draw_polyline(PackedVector2Array([c + Vector2(-4.5, -7), c + Vector2(0, -2), c + Vector2(4.5, -7)]), maroon, 1.6, true)   # maroon collar
		draw_line(c + Vector2(-7, 7), c + Vector2(7, 7), maroon, 0.9, true)   # maroon trim above the hem
		draw_line(c + Vector2(-6.6, 2), c + Vector2(6.6, 2), Color("#2e1f15"), 1.6, true)   # belt
		draw_line(c + Vector2(-6.4, 3.0), c + Vector2(6.4, 3.0), Color(shade, 0.25), 0.8, true)   # its shadow
		draw_rect(Rect2(c + Vector2(0.8, 0.8), Vector2(2.4, 2.4)), Color("#c9a24a"), false, 0.7)   # buckle
	# Far arm, in shadow behind him.
	_line(c + Vector2(-5, -5), c + Vector2(-8, 3), green.darkened(0.55), 2.6)
	_e(c + Vector2(-8, 3.5), 1.6, 1.6, fur_d)
	_dw_polyline(_ell(c + Vector2(0.5, -5.6), 6.0, 1.5, 0.0, PI, 10), shade, 1.6, true)   # the ruff's shadow on his chest
	# A fluffy ruff, shadowed at the back.
	for i in 9:
		var a := PI + i * PI / 8.0
		var p := c + Vector2(cos(a) * 6.5, -7 + sin(a) * -1.6)
		_e(p, 2.4, 2.0, fur if cos(a) > -0.2 else fur_d)
	# The head: a round, fuzzy sphere lit from the front, its shadow on the ruff.
	var head := c + Vector2(0.8, -13)
	_dw_polyline(_ell(head + Vector2(0, 5.2), 4.2, 1.1, 0.0, PI, 8), shade, 1.4, true)
	_e(head, 6.0, 5.8, fur_d.darkened(0.15))
	_e(head + Vector2(0.8, -0.2), 5.2, 5.1, fur)
	if not _outline:
		draw_colored_polygon(_ell(head + Vector2(2.4, -2.0), 2.2, 1.8), Color(1, 1, 1, 0.3))   # highlight: it's a sphere
		draw_arc(head + Vector2(0.8, -0.2), 5.0, -1.0, 0.9, 10, Color("#fff2c8", 0.7), 0.7, true)   # firelit rim
		for side: float in [-1.0, 1.0]:
			var ep := head + Vector2(1.2 + side * 2.4, 0.0)
			draw_colored_polygon(_ell(ep, 1.45, 1.8), Color("#3a2418"))
			draw_circle(ep + Vector2(-0.4, -0.7), 0.6, Color(1, 1, 1, 0.95))   # a bright glint: kind eyes
			draw_circle(ep + Vector2(0.5, 0.6), 0.3, Color(1, 1, 1, 0.6))
		for side: float in [-1.0, 1.0]:   # rosy cheeks
			draw_circle(head + Vector2(1.2 + side * 3.9, 2.0), 1.0, Color("#ee9a86", 0.6))
	# The near arm, raised in a friendly wave.
	var wave := sin(_t * 5.0) * 0.4
	var elbow := c + Vector2(9, -6)
	var hand := elbow + Vector2.from_angle(-PI / 2.4 + wave) * 6.0
	_line(c + Vector2(5, -5), elbow, green.lightened(0.05), 2.6)
	_line(elbow, hand, green.lightened(0.05), 2.3)
	_e(hand, 1.9, 1.9, fur)
	# Feathery antennae, twitching now and then.
	for side: float in [-1.0, 1.0]:
		var twitch := sin(_t * 2.3 + side) * 0.06 + (0.15 if fmod(_t + side * 1.7, 5.0) < 0.2 else 0.0)
		var prev := head + Vector2(side * 2.2 + 0.8, -4.6)
		var ac := Color("#b8924a") if side > 0 else Color("#8a6a34")
		for i in 7:
			var f := (i + 1) / 7.0
			var a := -PI / 2 + side * (0.3 + f * 0.8 + twitch)
			var p := prev + Vector2(cos(a), sin(a)) * 1.6
			_line(prev, p, ac, 0.8)
			if not _outline:
				var fl := 2.2 * sin(f * PI) + 0.4
				var n := Vector2(cos(a + PI / 2), sin(a + PI / 2))
				draw_line(p, p + n * fl, Color(ac.lightened(0.25), 0.85), 0.4, true)
				draw_line(p, p - n * fl, Color(ac.lightened(0.25), 0.85), 0.4, true)
			prev = p


## A wing outline from control points, rounded (Chaikin), mirrored/flapped by k
## and set at the shoulder s. A repeated point keeps its corner (the tail tip).
func _wing_shape(ctrl: Array, s: Vector2, k: Vector2) -> Array:
	var pts := ctrl.duplicate()
	for it in 3:
		var nxt := []
		for i in pts.size():
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			if a == b:
				nxt.append(a)
				continue
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		pts = nxt
	var out := []
	for p: Vector2 in pts:
		out.append(s + p * k)
	return out


## Mina's own mist: a soft flat ring on the ground round her, with a glint
## now and then (her node's ring is drawn by its vent).
func _mist_ring() -> void:
	var mist := Color("#cfe4d6")
	var r := 22.0 + 2.0 * sin(_t * 0.8)
	_dw_polyline(_ell(Vector2(1, 0), r, r * 0.34, 0, TAU, 32), Color(mist, 0.12), 5.0, true)
	_dw_polyline(_ell(Vector2(1, 0), r, r * 0.34, 0, TAU, 32), Color(mist, 0.3), 1.0, true)
	var g := fmod(_t * 0.45 + 0.5, 1.0)
	if g < 0.22 and not _outline:
		var a: float = floor(_t * 0.45 + 0.5) * 2.1
		var p := Vector2(1 + cos(a) * r, sin(a) * r * 0.34 - 4.0 * g / 0.22)
		var sz := sin(g / 0.22 * PI) * 2.2
		draw_line(p - Vector2(sz, 0), p + Vector2(sz, 0), Color(1, 1, 0.9, 0.85), 0.6, true)
		draw_line(p - Vector2(0, sz), p + Vector2(0, sz), Color(1, 1, 0.9, 0.85), 0.6, true)


## Mina, the Swamp Mystic: seated, in tattered swamp-grey robes that pool on
## the ground in hanging folds, a rope belt, a satchel slung across her body,
## long dark hair and a bandage wound over her eyes. One hand rests on her
## knee; the other is held out, palm up, with a curl of mist above it.
## Lit from the fire (+x): a shadowed back, folds catching the light in front.
func _draw_mystic() -> void:
	var robe := Color("#6c7160")
	var dark := robe.darkened(0.5)
	var skin := Color("#d9a57e")
	var hair := Color("#2a2129")
	var shade := Color(0.06, 0.05, 0.05, 0.38)
	var breathe := sin(_t * 1.2) * 0.4
	# Hair falls long down her back, behind everything.
	_poly([Vector2(-4, -44 + breathe), Vector2(3, -45 + breathe), Vector2(-1, -26), Vector2(-7, -20), Vector2(-9, -30)], hair)
	# The robe pooled on the ground: a wide skirt with a tattered hem.
	var hem := []
	for i in 11:   # ragged hem, right to left, jagged teeth
		var x := 16.0 - i * 3.2
		hem.append(Vector2(x, 0.8 if i % 2 == 0 else -1.8 + 0.6 * sin(i * 1.9)))
	var skirt := [Vector2(-8, -19), Vector2(8, -19)]
	skirt.append_array(hem)
	_poly(skirt, dark)
	var lit := [Vector2(-1, -19), Vector2(8, -19)]
	for p: Vector2 in hem.slice(0, 6):
		lit.append(p)
	lit.append(Vector2(-0.5, 0))
	_poly(lit, robe)
	if not _outline:
		# Hanging folds: dark troughs between lit ridges, fanning from the waist.
		for i in 7:
			var top := Vector2(-6.0 + i * 2.2, -18.5)
			var bot := Vector2(-14.0 + i * 4.6, -0.5)
			var mid := top.lerp(bot, 0.55) + Vector2(0.6 * sin(i * 2.3), 0)
			var front := bot.x > -1.0
			var trough := Color(robe.darkened(0.55), 0.55 if front else 0.4)
			draw_polyline(PackedVector2Array([top, mid, bot]), trough, 0.9, true)
			if front:   # the ridge beside it catches the firelight
				draw_polyline(PackedVector2Array([top + Vector2(0.9, 0), mid + Vector2(1.2, 0), bot + Vector2(1.6, 0)]), Color(robe.lightened(0.28), 0.6), 0.6, true)
		for i in 4:   # torn strips trailing from the hem
			var x := -10.0 + i * 7.0
			draw_line(Vector2(x, 0), Vector2(x + 1.5, 2.2), Color(robe if x > 0 else dark, 0.9), 1.0, true)
		draw_polyline(PackedVector2Array([Vector2(8, -19), Vector2(16, 0.5)]), Color("#fff2c8", 0.35), 0.7, true)   # firelit edge
	# Her lap: crossed legs under the robe, jutting toward the fire, the cloth
	# draped over the knee and falling to the ground in front.
	_poly([Vector2(1, -18), Vector2(9, -15.5), Vector2(15.5, -11.5), Vector2(17, -7), Vector2(15, -4.5), Vector2(4, -9)], robe)
	if not _outline:
		draw_polyline(PackedVector2Array([Vector2(2, -17.6), Vector2(9, -15.2), Vector2(15.4, -11.2), Vector2(16.8, -7.2)]), Color(robe.lightened(0.3), 0.8), 0.8, true)   # lit along the top
		draw_colored_polygon(PackedVector2Array([Vector2(4, -9), Vector2(15, -4.5), Vector2(14, -2.5), Vector2(5, -6)]), shade)   # its shadow on the drape below
		draw_polyline(PackedVector2Array([Vector2(6, -14), Vector2(11, -10.5), Vector2(14, -6)]), Color(robe.darkened(0.45), 0.5), 0.7, true)   # a fold over the knee
	# Torso: a rounded robe body, shadowed behind, lit in front.
	_blob(Vector2(0, -26 + breathe), 8.0, 10.0, robe)
	_poly([Vector2(-7, -33 + breathe), Vector2(-2, -34 + breathe), Vector2(-3, -18), Vector2(-8, -19)], Color(dark, 0.7))
	# Satchel strap across her body (far shoulder to near hip), the bag at her hip.
	var strap := Color("#5a3d27")
	_line(Vector2(-4, -33 + breathe), Vector2(7, -16), strap, 1.6)
	if not _outline:
		draw_line(Vector2(-3.4, -32.4 + breathe), Vector2(7.4, -15.6), Color(strap.lightened(0.3), 0.6), 0.5, true)
	_blob(Vector2(9, -14), 4.2, 3.6, strap)
	_poly([Vector2(5.2, -16.6), Vector2(12.8, -16.6), Vector2(12, -13.6), Vector2(6, -13.6)], strap.darkened(0.3))   # its flap
	_dw_circle(Vector2(9, -14), 0.7, Color("#c9a24a"))
	_dw_polyline(_ell(Vector2(9, -10.2), 4.0, 0.9, 0, PI, 8), shade, 1.0, true)
	# Rope belt with a knot and hanging ends.
	var rope := Color("#b8a070")
	_line(Vector2(-7, -19.5), Vector2(8, -19), rope, 1.4)
	if not _outline:
		for i in 6:   # its twist
			var x := -6.0 + i * 2.5
			draw_line(Vector2(x, -20.2), Vector2(x + 0.9, -18.6), rope.darkened(0.35), 0.5, true)
	_dw_circle(Vector2(5, -19), 1.3, rope.darkened(0.1))
	_line(Vector2(5, -18.5), Vector2(4, -12), rope.darkened(0.15), 0.9)
	_line(Vector2(5.6, -18.5), Vector2(6.4, -13), rope, 0.9)
	# Far arm, in shadow, resting on her far knee.
	_line(Vector2(-4, -31 + breathe), Vector2(2, -15), dark, 3.4)   # its sleeve covers the hand
	# Near arm held out, palm up, mist curling over the hand.
	var lift := sin(_t * 0.9) * 0.8
	var hand := Vector2(15, -22 + lift)
	_line(Vector2(4, -31 + breathe), Vector2(9, -23), robe.lightened(0.05), 3.4)   # sleeve
	_line(Vector2(9, -23), hand + Vector2(-2, 0.5), robe.lightened(0.05), 3.0)
	_poly([Vector2(7.5, -21), Vector2(12, -20), Vector2(10, -17.5)], robe.darkened(0.15))   # the sleeve hangs open
	_e(hand, 2.3, 1.2, skin)
	if not _outline:
		for k in 3:   # a curl of mist rising from her palm
			var f := fmod(_t * 0.4 + k / 3.0, 1.0)
			var mp := hand + Vector2(sin(_t * 1.5 + k * 2.0) * 2.0 + f * 2.0, -2.0 - f * 12.0)
			draw_circle(mp, 1.0 + f * 2.0, Color(0.9, 0.96, 0.92, 0.5 * (1.0 - f)))
	# Head: tilted a little toward the fire; the bandage over her eyes.
	var head := Vector2(2, -40 + breathe)
	_dw_polyline(_ell(head + Vector2(0, 6.4), 4.4, 1.2, 0, PI, 8), shade, 1.6, true)   # the head's shadow on her shoulders
	_e(head + Vector2(-0.5, 6), 2.6, 2.0, skin.darkened(0.45))   # neck
	_blob(head, 6.4, 6.8, skin)
	_poly([head + Vector2(-6.6, -1), head + Vector2(-2, -7.4), head + Vector2(4, -6.6), head + Vector2(6.2, -3.4), head + Vector2(1, -5), head + Vector2(-4, 1.5)], hair)   # hair over the crown
	_poly([head + Vector2(-6.8, -2), head + Vector2(-4, 2), head + Vector2(-6, 9), head + Vector2(-8.2, 4)], hair)   # and down behind her ear
	var band := Color("#e4dccb")
	_poly([head + Vector2(-5.4, -2.0), head + Vector2(6.6, -2.0), head + Vector2(6.6, 0.8), head + Vector2(-5.6, 0.6)], band)
	if not _outline:
		draw_line(head + Vector2(-5, -0.7), head + Vector2(6.4, -0.6), band.darkened(0.25), 0.4, true)   # its wraps
		draw_line(head + Vector2(-1, -2.5), head + Vector2(1.5, 1.1), band.darkened(0.2), 0.45, true)
		draw_line(head + Vector2(3, -2.4), head + Vector2(5, 1.2), band.darkened(0.2), 0.45, true)
		draw_line(head + Vector2(-4, 1.0), head + Vector2(5.8, 1.2), Color(shade, 0.3), 0.6, true)   # its shadow on her cheek
		draw_polyline(PackedVector2Array([head + Vector2(6.4, -2.6), head + Vector2(6.8, 1.2)]), Color("#fff2c8", 0.55), 0.6, true)
	_line(head + Vector2(-5.4, -0.8), head + Vector2(-8.5, 3.5 + sin(_t * 1.4) * 0.6), band.darkened(0.15), 0.7)   # trailing ends
	_line(head + Vector2(-5.4, -0.2), head + Vector2(-7.5, 5.5 + sin(_t * 1.4 + 0.8) * 0.6), band.darkened(0.25), 0.6)
	_e(head + Vector2(6.6, 2.6), 1.2, 1.0, skin.darkened(0.12))   # nose
	if not _outline:
		draw_arc(head, 6.2, -0.9, 0.9, 10, Color("#fff2c8", 0.4), 0.7, true)   # firelit cheek
