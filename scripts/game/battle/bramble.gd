extends Node2D
## Wild bond (Hella + Mina): a Bramble Patch that sprouts on an empty node by
## a trail at the start of each wave and pricks spirits passing within
## Defs.BRAMBLE_R. Drawn as a low thorny clump in the board's 2.5D: a soft
## contact shadow under it, a cast shadow thrown away from the fire, canes
## drawn back to front, lit on the side facing the fire. A handful of shapes a
## frame and no particles, so it stays cheap.

const Defs := preload("res://scripts/game/defs.gd")

var world := Vector2.ZERO
var board
var _t := 0.0
var _grow := 0.0      ## 0..1 as it sprouts
var _wither := -1.0   ## counts up once the wave is over; freed at 1
var _rustle := 0.0    ## a shake when it pricks something
var _canes := []      ## [base x, base y, tip x, tip y, bend, shade] in local units
var _leaves := []     ## [cane index, t along it, side]
var _berries := []    ## [x, y]
var _fire := Vector2.LEFT   ## screen direction toward the fire (for lighting)

const SIZE := 1.7   ## the clump's size over the board's scale
const STEM := Color("#3a2a1c")
const CANE_DARK := Color("#2a1a1e")
const CANE := Color("#5e3530")
const CANE_LIT := Color("#b8784a")
const LEAF := Color("#2f5226")
const LEAF_LIT := Color("#7a9a48")
const THORN := Color("#c4a878")
const BERRY := Color("#7a1a2a")


func setup(w: Vector2, bd, seed_v: int) -> void:
	world = w
	board = bd
	position = board.proj(world)
	var f := -w
	_fire = Vector2(f.x, f.y * board.K).normalized() if f.length() > 1.0 else Vector2.LEFT
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var n := 9
	for i in n:   # canes fan out round the clump; sorted back (up-screen) to front
		var a := TAU * i / n + r.randf_range(-0.3, 0.3)
		var bx := cos(a) * r.randf_range(3.0, 9.0)
		var by := sin(a) * r.randf_range(2.0, 5.0)
		var reach := r.randf_range(18.0, 28.0)   # canes arch up and over, tips drooping outward
		var tx := bx + cos(a) * reach
		var ty := by + sin(a) * reach * 0.45 - r.randf_range(3.0, 10.0)
		_canes.append([bx, by, tx, ty, r.randf_range(-4.0, 4.0), r.randf_range(0.0, 1.0), r.randf_range(22.0, 34.0)])
	_canes.sort_custom(func(p, q): return p[1] < q[1])
	for i in n:
		for j in 2:
			_leaves.append([i, r.randf_range(0.3, 0.85), -1.0 if r.randf() < 0.5 else 1.0])
	for i in 3:
		_berries.append([r.randf_range(-10.0, 10.0), r.randf_range(-20.0, -8.0)])


func rustle() -> void:
	_rustle = 1.0


func wither() -> void:
	if _wither < 0.0:
		_wither = 0.0


func _process(delta: float) -> void:
	_t += delta
	_grow = minf(1.0, _grow + delta * 1.8)
	_rustle = maxf(0.0, _rustle - delta * 4.0)
	if _wither >= 0.0:
		_wither += delta * 1.5
		if _wither >= 1.0:
			queue_free()
			return
	queue_redraw()


func _cane_pt(c: Array, t: float, g: float, sway: float) -> Vector2:
	var b := Vector2(c[0], c[1])
	var tip := Vector2(c[2] + sway, c[3]) * g + b * (1.0 - g)
	var mid := b.lerp(tip, 0.35) + Vector2(c[4], -c[6]) * g
	return b.lerp(mid, t).lerp(mid.lerp(tip, t), t)


func _draw() -> void:
	var v: float = board.view_scale
	var k: float = board.K
	var g: float = 1.0 - pow(1.0 - _grow, 3.0)   # ease out
	if g < 0.1:   # still a seed: nothing to draw yet
		return
	var fade := 1.0 - maxf(_wither, 0.0)
	var lit: float = maxf(board.light_at(world), 0.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(v, v))
	# The reach: a faint ring of thorn ticks on the ground.
	var R: float = Defs.BRAMBLE_R   # world units (the transform scales by v)
	var ring := Color(0.62, 0.78, 0.42, 0.22 * fade * g)
	for i in 24:
		var a := TAU * i / 24.0 + _t * 0.05
		var p := Vector2(cos(a), sin(a) * k) * R
		var q := Vector2(cos(a), sin(a) * k) * (R - 5.0)
		draw_line(p, q, ring, 1.4, true)
	# Cast shadow, thrown away from the fire, longer the dimmer the light.
	var S := v * SIZE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	var gdir := Vector2(-_fire.x, -_fire.y / k).normalized()   # away from the fire, on the ground
	var sh := PackedVector2Array()
	var len := (22.0 + 12.0 * (1.0 - lit)) * g
	for i in 20:
		var a := TAU * i / 20.0
		var e := Vector2(cos(a) * len, sin(a) * 7.0 * g).rotated(gdir.angle()) + gdir * len * 0.6
		sh.append(Vector2(e.x, e.y * k))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.28 * fade))
	# Contact shadow right under the clump: firmer core.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S * k))
	draw_circle(Vector2.ZERO, 15.0 * g, Color(0, 0, 0, 0.22 * fade))
	draw_circle(Vector2.ZERO, 9.0 * g, Color(0, 0, 0, 0.3 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	# The leafy heart of the clump: a dark mass, lit on the side facing the fire.
	var core := Vector2(0, -12.0 * g)
	draw_set_transform(core * S, 0.0, Vector2(S, S * 0.8))
	draw_circle(Vector2.ZERO, 13.0 * g, Color(LEAF.darkened(0.45), fade))
	draw_circle(Vector2(_fire.x, _fire.y) * 4.0 * g, 9.5 * g, Color(LEAF.darkened(0.15), fade))
	draw_circle(Vector2(_fire.x, _fire.y - 0.4) * 7.0 * g, 5.0 * g, Color(LEAF.lerp(LEAF_LIT, 0.45 * lit), fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	# A mound of dark earth and roots the canes rise from.
	var mound := PackedVector2Array()
	for i in 16:
		var a := PI + PI * i / 15.0
		mound.append(Vector2(cos(a) * 11.0, sin(a) * 4.5) * g)
	draw_colored_polygon(mound, Color(STEM, fade))
	# Canes, back to front: the back ones darker, each lit on its fire side.
	var shake := sin(_t * 40.0) * 2.0 * _rustle
	for i in _canes.size():
		var c: Array = _canes[i]
		var depth := clampf((c[1] + 5.0) / 10.0, 0.0, 1.0)   # 0 back .. 1 front
		var facing := clampf(0.5 + 0.5 * Vector2(c[2] - c[0], 0).normalized().dot(_fire), 0.0, 1.0)
		var base := CANE_DARK.lerp(CANE, depth * 0.7 + 0.3 * c[5]).lerp(CANE_LIT, facing * lit * 0.45)
		var sway := sin(_t * 1.6 + i) * 1.2 + shake
		var prev := _cane_pt(c, 0.0, g, sway)
		for s in range(1, 9):
			var t := s / 8.0
			var p := _cane_pt(c, t, g, sway)
			var w := lerpf(3.2, 0.9, t)
			draw_line(prev, p, Color(base.darkened(0.35), fade), w + 1.2, true)   # dark edge
			draw_line(prev, p, Color(base, fade), w, true)
			if s % 2 == 0 and s < 8:   # thorns, hooked back down the cane
				var d := (p - prev).normalized()
				var nrm := Vector2(-d.y, d.x) * (1.0 if s % 4 == 0 else -1.0)
				draw_colored_polygon(PackedVector2Array([p - d * 1.2, p + d * 0.6, p + nrm * 2.4 - d * 1.4]), Color(THORN.darkened(0.2 * (1.0 - lit)), fade))
			prev = p
		# Firelit rim along the upper cane.
		var r0 := _cane_pt(c, 0.45, g, sway)
		var r1 := _cane_pt(c, 0.85, g, sway)
		draw_line(r0 + _fire * 0.8, r1 + _fire * 0.8, Color(1.0, 0.78, 0.45, 0.35 * lit * facing * fade), 0.9, true)
	# Leaves: a dark underside, a lit top toward the fire.
	for l in _leaves:
		var c: Array = _canes[l[0]]
		var p := _cane_pt(c, l[1], g, sin(_t * 1.6 + l[0]) * 1.2 + shake)
		var dir := Vector2(l[2] * 6.5, -2.0) * g
		var pts := PackedVector2Array([p, p + dir * 0.5 + Vector2(0, -3.0), p + dir, p + dir * 0.5 + Vector2(0, 2.2)])
		draw_colored_polygon(pts, Color(LEAF, fade))
		var top := PackedVector2Array([p, p + dir * 0.5 + Vector2(0, -3.0), p + dir])
		var lf := clampf(0.5 + 0.5 * dir.normalized().dot(_fire), 0.0, 1.0)
		draw_colored_polygon(top, Color(LEAF.lerp(LEAF_LIT, lf * lit), fade))
	# A few dark berries with a firelit glint.
	for b in _berries:
		var p := Vector2(b[0], b[1]) * g
		draw_circle(p, 1.9 * g, Color(BERRY, fade))
		draw_circle(p + _fire * 0.7 + Vector2(0, -0.6), 0.6 * g, Color(1, 0.8, 0.7, 0.7 * lit * fade))
	draw_set_transform(Vector2.ZERO)
