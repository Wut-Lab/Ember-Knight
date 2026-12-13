extends "res://scripts/game/events/road_event.gd"
## Road event: The Crossroads Scarecrow (Swamp Turnpike / Sunken Chapel pool).
## Four roads meet in a dead field under a storm; a scarecrow hangs at the
## crossing, and its head turns to follow the fire. Strike its bargain (max
## flame for good, for a boon), take its coat (a prize now, and tonight it
## comes down off its post), or burn it (flame now, for an easier night).

const DawnScreen := preload("res://scripts/game/screens/dawn_screen.gd")
const Board := preload("res://scripts/game/battle/board.gd")


func _ready() -> void:
	_build("The Crossroads Scarecrow", Color("#b9c98a"), "Four roads meet in a dead field under a boiling storm. The signposts' names are scratched away. At the crossing a scarecrow hangs on its post... and as the caravan passes, its head turns to follow the fire.", [
		["Strike a Bargain", "It knows what you need. It will name its price.", _bargain],
		["Take Its Coat", "Its pockets are heavy: Essence, and a die with two faces stitched over. It won't stay on its post.", _coat],
		["Burn It", "−%d flame. The crossing burns all night: tonight every wave brings %d fewer Wisps, and +1 gate if the map forks." % [roundi(Defs.share(Defs.SCARECROW_BURN_COST)), Defs.SCARECROW_BURN_FEWER], _burn],
	])


## Strike a Bargain: it names its price (max flame, for good) and offers two
## Oaths, a random unsworn Rare one or its own Hollow Watcher; or refuse.
func _bargain() -> void:
	var cut := _price()
	var opts := []
	var rare := Defs.scarecrow_rare(Run.rng, Run.oaths)
	if rare != "":
		opts.append([Defs.OATHS[rare]["name"], "Rare Oath. %s\n\nThe price: −%d max flame, for good." % [Defs.OATHS[rare]["short"], cut], _swear.bind(rare)])
	if not Run.has_oath("hollow_watcher"):
		var w: Dictionary = Defs.OATHS["hollow_watcher"]
		opts.append([w["name"], "Its own Oath. %s\n\nThe price: −%d max flame, for good." % [w["short"], cut], _swear.bind("hollow_watcher")])
	opts.append(["Refuse", "Keep your flame. Its grin doesn't change.", _refuse])
	_eyes_to = 1.0
	_reoffer("The burlap mouth doesn't move, but you hear it anyway. It knows what the fire needs... and what the fire can spare.", opts, 260.0)


## Max flame given up for the bargain (Defs.SCARECROW_PRICE, by leg).
func _price() -> int:
	return roundi(Run.max_flame * Defs.SCARECROW_PRICE[Defs.leg_of(Run.night)])


func _swear(id: String) -> void:
	var cut := _price()
	Run.max_flame -= cut
	Run.flame = minf(Run.flame, Run.max_flame)
	Run.oaths.append(id)
	_eyes_to = 0.0
	_gone = true
	AudioDirector.play_sfx("chime", -6.0)
	_result("A cold hand closes round the fire and takes its share (−%d max flame, for good). You swear the %s.\n\nWhen you look back, the post at the crossing is bare." % [cut, Defs.OATHS[id]["name"]])


func _refuse() -> void:
	_eyes_to = 0.0
	_result("You keep walking. The rain fills the silence where its answer should be... and the head turns, slowly, to watch you go.")


## Take Its Coat: Essence from its pockets now (Defs.SCARECROW_COAT, by leg)
## and a random die from its lining,
## and tonight it comes down off its post for it (wave 3, an elite).
func _coat() -> void:
	var gain: int = Defs.SCARECROW_COAT[Defs.leg_of(Run.night)]
	Profile.add_essence(gain)
	var found := ""
	var dice := Defs.dawn_dice(Run.rng, Run.pool, 1)   # and a die, rattling in the lining, two faces stitched over
	if not dice.is_empty():
		var faces: Array = Defs.DICE[dice[0]]["faces"]
		var have := faces.map(Defs.base_face)
		var new_faces := Defs.stitch_faces().filter(func(f): return not f in have)
		var spots := range(faces.size())
		var stitches := []
		for k in Defs.STITCH_FACES:
			if new_faces.is_empty():
				break
			var at: int = spots.pop_at(Run.rng.randi() % spots.size())
			stitches.append([at, new_faces[Run.rng.randi() % new_faces.size()]])   # the same face can come up twice
		found = Run.add_stitched(dice[0], stitches) if not stitches.is_empty() else dice[0]
		if stitches.is_empty():
			Run.pool.append(found)
	Run.scarecrow_walks = true
	_coatless = true
	_eyes_to = 1.0
	AudioDirector.play_sfx("gate_creak", -4.0, 0.0)
	var loot := "+%d Essence" % gain
	if found != "":
		loot += ", and a %s rattling in the lining:  %s" % [Run.die_name(found), DawnScreen._tally(Run.die_faces(found))]
	_result("You pull the coat off its shoulders. The pockets are heavy with old coins and something like teeth (%s).\n\nBehind you, wood creaks. When you look back, the post at the crossing is empty." % loot,
		false, "Onward", "Tonight, in the last wave, it comes for its coat.")


## Burn It: Char spends flame (Defs.SCARECROW_BURN_COST) to set it alight.
## The crossing burns all night: tonight every wave brings fewer plain Wisps,
## and on a map that forks, the firelight shows a way for +1 gate.
func _burn() -> void:
	var cost := roundi(Defs.share(Defs.SCARECROW_BURN_COST))
	Run.flame = maxf(1.0, Run.flame - cost)
	Run.field_burned = true
	_burn_to = 1.0
	_eyes_to = 1.0
	AudioDirector.play_sfx("flare", -2.0)
	var text := "Char touches a burning hand to its coat (−%d flame). The straw goes up with a roar, and for a moment, inside the fire, it screams.\n\nThe crossing burns all night behind you. Fewer spirits will come near it" % cost
	if Board.fork_count(Run.current_stop(), Run.layout_seed) > 0:
		text += ", and by its light you find the way for one more gate (+1 gate tonight)."
	else:
		text += "."
	_result(text, false, "Onward", "Tonight every wave brings %d fewer Wisps." % Defs.SCARECROW_BURN_FEWER)


var _gone := false    ## it took its price: the post stands bare
var _blaze := 0.0       ## it's burning: 0 .. 1
var _burn_to := 0.0
var _coatless := false   ## its coat taken: it stands bare-shouldered, then is gone
var _eyes := 0.0      ## how hard its eyes burn: up while it bargains
var _eyes_to := 0.0


func _process(delta: float) -> void:
	_eyes = lerpf(_eyes, _eyes_to, minf(1.0, delta * 2.0))
	_blaze = move_toward(_blaze, _burn_to, delta * 0.8)
	if _coatless and _eyes > 0.95:   # it stares a moment longer... then the post is empty
		_gone = true
	super(delta)


const MOON := Color("#b8c4e0")
const BOLT := Color("#e8f0ff")
const SICK := Color("#c8e05a")     ## the light in its eyes, and in the storm
const STRAW := Color("#a88a4a")
const BURLAP := Color("#6b5a3e")
const COAT := Color("#2e2622")
const WOOD := Color("#3a2c22")
const LANTERN := Color("#ffb35a")  ## the caravan's lamps, off to the lower left


## Lightning: 0 most of the time, a double strobe every few seconds.
static func _flash(time: float) -> float:
	var c := fposmod(time, 6.7)
	if c < 0.09:
		return 1.0
	if c < 0.16:
		return 0.25
	if c < 0.24:
		return 0.85
	return clampf(1.0 - (c - 0.24) / 0.5, 0.0, 1.0) * 0.35


## Where tonight's bolt strikes (screen x as a share of the width); it moves each storm cycle.
static func _bolt_x(time: float) -> float:
	return [0.78, 0.22, 0.66, 0.31, 0.85][int(time / 6.7) % 5]


## The storm over the whole screen: boiling cloud banks, rain, lightning, and
## in the clouds, lit only by the flash, something vast with one eye open.
func _draw_ambient(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var f := _flash(time)
	ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.025, 0.03, 0.55))   # darker than the road
	for k in 9:   # cloud banks rolling slowly across the top
		var x := fposmod(k * 260.0 + time * (6.0 + k * 1.3), sz.x + 600.0) - 300.0
		var y := 30.0 + (k % 4) * 46.0
		var cloud := Color("#14131b").lerp(Color("#2a2836"), 0.3 * (k % 3)).lerp(Color("#6a6a80"), f * 0.5)
		for j in 3:   # each puff soft-edged: rings of faint fill, densest at the core
			var pc := Vector2(x + j * 70.0 - 70.0, y + sin(time * 0.3 + k + j) * 6.0)
			for ring in 4:
				_ellipse(ci, pc + Vector2(0, ring * 3.0), Vector2(170.0 - j * 20.0 - ring * 30.0, 52.0 - j * 6.0 - ring * 9.0), Color(cloud, 0.07))
	if f > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(BOLT, 0.12 * f))
	_draw_thing(ci, time, f)   # after the flash: a black shape against the lit sky
	for k in 70:   # rain, driven slant by the wind
		var life := fposmod(time * (1.1 + 0.15 * (k % 4)) + k * 0.0173, 1.0)
		var x := fposmod(k * 97.0 + life * 260.0, sz.x + 200.0) - 100.0
		var p := Vector2(x, life * (sz.y + 60.0) - 30.0)
		ci.draw_line(p, p + Vector2(-9, 22), Color(MOON.lerp(BOLT, f), 0.12 + 0.2 * f), 1.0)
	for k in 5:   # low fog over the field
		var x := fposmod(k * 380.0 + time * (12.0 + k * 3.0), sz.x + 600.0) - 300.0
		_ellipse(ci, Vector2(x, sz.y - 50.0 - (k % 3) * 40.0), Vector2(300.0, 36.0), Color(MOON, 0.018))
	for k in 6:   # the caravan's lamplight, low on the left
		_ellipse(ci, Vector2(-40.0, sz.y + 30.0), Vector2(sz.x * (0.1 + 0.05 * k), 80.0 + 30.0 * k), Color(LANTERN, 0.007))


## The crossing: two dirt roads in an X across a dead cornfield, a leaning
## signpost with its names scratched out, broken fence rails, and the
## scarecrow on its post at the centre: burlap head stitched into a grin far
## too wide, pinpoint lights in its eyes that follow the fire, twig fingers
## too long, and something black and rootlike moving under its coat's hem.
## Lit by a drowned moon (top left), the caravan's lamps (low left), and
## each lightning flash, which throws hard shadows away from the bolt.
func _draw_art(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var f := _flash(time)
	var ground := sz.y - 8.0
	var cx := sz.x * 0.5
	var wind := sin(time * 0.9) * 0.6 + sin(time * 2.3) * 0.25
	var bx := sz.x * _bolt_x(time)
	var away := signf(cx - bx)   # flash shadows fall this way along the ground
	var lit := MOON.lerp(BOLT, f)
	# The horizon: a far treeline of dead trunks, only shapes against the sky.
	var hz := ground - 46.0
	for k in 5:   # the field, fading out at the edges rather than ending in a box
		_ellipse(ci, Vector2(cx, ground - 8.0), Vector2(sz.x * (0.5 - k * 0.05), 46.0 - k * 4.0), Color("#15140f", 0.35))
	for k in 12:
		var x := 40.0 + k * 34.0 + fposmod(k * 23.0, 17.0)
		var h := 12.0 + fposmod(k * 7.3, 14.0)
		ci.draw_line(Vector2(x, hz + 2), Vector2(x + 1, hz - h), Color("#0d0d10"), 2.0)
		ci.draw_line(Vector2(x + 1, hz - h * 0.6), Vector2(x + 6, hz - h * 0.9), Color("#0d0d10"), 1.2)
	ci.draw_line(Vector2(30, hz), Vector2(sz.x - 30, hz), Color(lit, 0.06 + 0.2 * f), 1.0)
	if f > 0.6:   # the bolt itself, forking down to the far field
		var p := Vector2(bx, -90)
		var r := RandomNumberGenerator.new()
		r.seed = int(time / 6.7) * 31 + 7
		var pts := PackedVector2Array([p])
		while p.y < hz:
			p += Vector2(r.randf_range(-12.0, 12.0), r.randf_range(10.0, 18.0))
			pts.append(p)
			if r.randf() < 0.2:
				ci.draw_line(p, p + Vector2(r.randf_range(-24.0, 24.0), r.randf_range(10.0, 22.0)), Color(BOLT, 0.6 * f), 1.2, true)
		ci.draw_polyline(pts, Color(BOLT, 0.35 * f), 6.0, true)
		ci.draw_polyline(pts, Color(BOLT, f), 1.8, true)
	# The roads: two dirt tracks crossing in an X, ruts full of rainwater.
	var X := Vector2(cx, ground - 18.0)
	for d in [-1.0, 1.0]:
		var near := Vector2(cx - d * 250.0, ground + 12.0)
		var far := Vector2(cx + d * 150.0, hz + 2.0)
		var poly := PackedVector2Array([near + Vector2(-34, 0), X + Vector2(-16, 0), far + Vector2(-3, 0), far + Vector2(3, 0), X + Vector2(16, 0), near + Vector2(34, 0)])
		ci.draw_colored_polygon(poly, Color("#2c2319"))
		for side in [-0.45, 0.45]:   # ruts, puddled: a sliver of sky in them
			var a := near + Vector2(34.0 * side, 0)
			var b := far + Vector2(3.0 * side, 0)
			ci.draw_line(a, b, Color("#1a1510"), 2.0, true)
			ci.draw_line(a.lerp(b, 0.15), a.lerp(b, 0.45), Color(lit, 0.08 + 0.35 * f), 1.0, true)
	# The dead corn, row on row behind and beside the roads, bent by the wind.
	for row in 3:
		var y := hz + 8.0 + row * 12.0
		for k in 30:
			var x := k * 16.5 + fposmod(k * 11.0 + row * 7.0, 9.0) - 4.0
			if absf(x - cx) > sz.x * (0.44 - row * 0.03):   # the rows thin out toward the edges
				continue
			if absf(x - cx) < 40.0 + row * 30.0 and row > 0:
				continue
			var h := 18.0 + fposmod(k * 5.3 + row * 3.0, 10.0) + row * 5.0
			var lean := (wind + sin(time * 1.7 + k * 0.6) * 0.25) * (5.0 + row * 2.0)
			var top := Vector2(x + lean, y - h)
			var stalk := Color("#2a251a").lerp(Color("#5a4c30"), 0.15 + row * 0.12)
			if f > 0.0 and row == 2:   # flash: their shadows lash across the field
				ci.draw_line(Vector2(x, y), Vector2(x + away * h * 0.9, y + 3), Color(0, 0, 0, 0.3 * f), 2.0)
			ci.draw_line(Vector2(x, y), top, stalk, 1.6, true)
			ci.draw_line(top.lerp(Vector2(x, y), 0.4), top.lerp(Vector2(x, y), 0.4) + Vector2(6 + lean * 0.5, 2), stalk, 1.2, true)   # a dry leaf
			ci.draw_line(top.lerp(Vector2(x, y), 0.65), top.lerp(Vector2(x, y), 0.65) + Vector2(-5 + lean * 0.5, 3), stalk, 1.2, true)
			ci.draw_line(top, top + Vector2(-1, 3), Color(lit, 0.15 + 0.4 * f), 1.0)   # moon on the tassel
	# Broken fence rails along the near road.
	for k in 4:
		var p := Vector2(cx - 210.0 + k * 34.0, ground - 4.0 + k * 1.5)
		_ellipse(ci, p + Vector2(3, 1), Vector2(6, 2), Color(0, 0, 0, 0.5))
		ci.draw_line(p, p - Vector2(0, 16 - (k % 2) * 5), WOOD, 3.0)
		ci.draw_line(p - Vector2(1, 15 - (k % 2) * 5), p - Vector2(2, 16), Color(lit, 0.3 + 0.4 * f), 1.0)
		if k < 3 and k != 1:
			ci.draw_line(p - Vector2(0, 10), p + Vector2(34, -9 + (k % 2) * 4), WOOD.lightened(0.05), 2.2, true)
	# The signpost, leaning, its boards pointing every way, names gouged out.
	var sp := Vector2(cx - 92.0, ground - 10.0)
	_ellipse(ci, sp + Vector2(4, 1), Vector2(10, 3), Color(0, 0, 0, 0.55))
	_shadow_line(ci, sp, 58.0, f, away)
	var st := sp + Vector2(6, -58)
	ci.draw_line(sp, st, WOOD, 4.0, true)
	ci.draw_line(sp + Vector2(-1.5, 0), st + Vector2(-1.5, 0), Color(lit, 0.18 + 0.4 * f), 1.0, true)
	for k in 3:
		var y := 8.0 + k * 13.0
		var root := sp.lerp(st, 1.0 - y / 58.0)
		var dir: float = [1.0, -1.0, 1.0][k]
		var tilt: float = [-0.12, 0.2, 0.35][k]
		var tip := root + Vector2(dir * 30.0, dir * 30.0 * tilt)
		var board := PackedVector2Array([root + Vector2(0, -4), tip + Vector2(0, -4), tip + Vector2(dir * 5, 0), tip + Vector2(0, 4), root + Vector2(0, 4)])
		ci.draw_colored_polygon(board, Color("#4a3a2c"))
		ci.draw_line(root + Vector2(0, -4), tip + Vector2(0, -4), Color(lit, 0.2 + 0.4 * f), 1.0, true)
		for j in 4:   # the gouges
			var g := root.lerp(tip, 0.2 + 0.18 * j)
			ci.draw_line(g + Vector2(-2, -2), g + Vector2(3, 2), Color("#1a1410"), 1.3)
	# The scarecrow.
	var base := Vector2(cx + 6.0, ground - 20.0)
	var post_h := 112.0
	var top := base - Vector2(0, post_h)
	var arm_y := top.y + 26.0
	_ellipse(ci, base + Vector2(5, 1), Vector2(22, 5), Color(0, 0, 0, 0.6))   # contact
	for k in 4:   # its moon shadow, long and soft, falling right
		_ellipse(ci, base + Vector2(40.0 + k * 14.0, 1.5), Vector2(36.0 - k * 4.0, 3.5), Color(0, 0, 0, 0.09))
	if f > 0.0:   # the flash flings its shape across the crossing, arms and all
		var sh := base + Vector2(away * 120.0, 4.0)
		ci.draw_line(base, sh, Color(0, 0, 0, 0.45 * f), 5.0, true)
		ci.draw_line(sh - Vector2(away * 30.0, 2.0) + Vector2(0, -1), sh - Vector2(away * 30.0, 2.0) + Vector2(away * 16.0, -10), Color(0, 0, 0, 0.4 * f), 4.0, true)
		ci.draw_line(sh - Vector2(away * 30.0, 2.0), sh - Vector2(away * 50.0, 10), Color(0, 0, 0, 0.4 * f), 4.0, true)
		_ellipse(ci, sh + Vector2(away * 10.0, -2), Vector2(12, 5), Color(0, 0, 0, 0.45 * f))
	# Roots: black, wet, too many, slithering out from under the hem.
	for k in (0 if _gone else 7):
		var pts := PackedVector2Array()
		var dir := -1.0 + 2.0 * k / 6.0
		for j in 9:
			var u := j / 8.0
			pts.append(base + Vector2(dir * 60.0 * u + sin(time * 1.3 + k * 2.0 + u * 5.0) * 5.0 * u, -18.0 + 20.0 * u + sin(u * PI) * -4.0))
		ci.draw_polyline(pts, Color("#0b0a0c"), 4.0 - 2.5 * float(k % 2), true)
		ci.draw_polyline(pts.slice(2, 6), Color(lit, 0.08 + 0.3 * f), 1.0, true)   # wet sheen
	ci.draw_line(base, top, WOOD, 6.0)   # the post
	ci.draw_line(base + Vector2(-2, 0), top + Vector2(-2, 0), Color(lit, 0.15 + 0.4 * f), 1.4)
	ci.draw_line(Vector2(cx - 50.0, arm_y), Vector2(cx + 62.0, arm_y - 3.0), WOOD, 5.0, true)   # the crossbar
	if _gone:   # it took its price and left: just the post, a rag of rope
		ci.draw_line(Vector2(base.x, arm_y + 2), Vector2(base.x + 3, arm_y + 14), Color("#3a2f22"), 2.0, true)
		return
	# Its coat: tattered, hanging off the crossbar, hem ragged and stirring.
	if not _coatless:   # taken: bare sticks and straw where it hung
		var coat := PackedVector2Array([Vector2(base.x - 22, arm_y - 6), Vector2(base.x + 24, arm_y - 7)])
		for k in 11:
			var u := 1.0 - k / 10.0
			var x := base.x - 30.0 + 62.0 * u
			var y := base.y - 34.0 + (6.0 if k % 2 == 0 else -4.0) + sin(time * 3.0 + k) * 2.0 * (1.0 + absf(wind))
			coat.append(Vector2(x + wind * 4.0, y))
		ci.draw_colored_polygon(coat, COAT)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(base.x + 4, arm_y - 6), Vector2(base.x + 24, arm_y - 7), coat[2], coat[4], Vector2(base.x + 8, base.y - 40)]), Color(0, 0, 0, 0.3))   # its shaded side
		ci.draw_rect(Rect2(base + Vector2(-16, -70), Vector2(10, 9)), Color("#4a3a30"))   # a patch
		ci.draw_line(base + Vector2(-16, -70), base + Vector2(-6, -61), Color("#1a1410"), 1.0)
		ci.draw_line(Vector2(base.x - 22, arm_y - 6), coat[coat.size() - 1], Color(lit, 0.12 + 0.35 * f), 1.2, true)   # the lit edge
		ci.draw_line(Vector2(base.x - 4, arm_y - 2), Vector2(base.x - 2, base.y - 34), Color("#120f0e"), 1.5)   # the coat's opening, dark inside
	if _coatless:   # its straw ribs, bare
		for k in 5:
			ci.draw_line(Vector2(base.x - 14 + k * 7, arm_y - 2), Vector2(base.x - 18 + k * 9, base.y - 40 + (k % 2) * 6), STRAW, 1.3, true)
	for side in [-1.0, 1.0]:   # sleeves along the crossbar, straw bursting from the cuffs, twig fingers too long
		var sh := Vector2(base.x + side * 20.0, arm_y - 4.0)
		var cuff := Vector2(base.x + side * (50.0 if side < 0.0 else 58.0), arm_y - 2.0 - side * 1.5)
		ci.draw_line(sh, cuff, COAT, 11.0, true)
		ci.draw_line(sh + Vector2(0, -5), cuff + Vector2(0, -5), Color(lit, 0.1 + 0.3 * f), 1.0, true)
		for j in 5:
			var a := Vector2(side, 0).rotated(side * (-0.6 + j * 0.3) + sin(time * 2.0 + j) * 0.08)
			ci.draw_line(cuff, cuff + a * (8.0 + (j % 2) * 4.0), STRAW, 1.3, true)
		for j in 3:   # fingers: long, jointed, curling
			var p := cuff + Vector2(side * 4.0, 2.0)
			var ang: float = (0.0 if side > 0.0 else PI) + side * (0.5 + j * 0.35) + sin(time * 0.8 + j * 1.3) * 0.1
			var q := p + Vector2.from_angle(ang) * 11.0
			var r2 := q + Vector2.from_angle(ang + side * 0.7) * 9.0
			ci.draw_polyline(PackedVector2Array([p, q, r2]), Color("#2a221c"), 1.4, true)
	# A crow on the right arm, hunched against the rain.
	var cw := Vector2(cx + 54.0, arm_y - 5.0)
	_ellipse(ci, cw, Vector2(6, 4), Color("#0c0b0d"))
	ci.draw_circle(cw + Vector2(5, -4), 3.0, Color("#0c0b0d"))
	ci.draw_line(cw + Vector2(7, -4), cw + Vector2(11, -3), Color("#2a2a2a"), 1.4)
	ci.draw_line(cw + Vector2(-5, 0), cw + Vector2(-10, 3), Color("#0c0b0d"), 2.0)
	ci.draw_circle(cw + Vector2(6, -5), 0.8, Color(SICK, 0.7))
	# The head: a burlap sack, cinched with rope, tilted, twitching.
	var tw := 0.0
	var cyc := fposmod(time, 5.3)
	if cyc > 4.9:   # a sudden jerk, then still again
		tw = sin((cyc - 4.9) * 40.0) * 0.12
	var tilt := -0.34 + sin(time * 0.35) * 0.06 + tw
	var hc := top + Vector2(2, 10)
	ci.draw_set_transform(hc, tilt, Vector2.ONE)
	var lump := PackedVector2Array()   # a lumpy sack, bulging low on one side
	for k in 24:
		var ang := TAU * k / 24.0
		var rr := 1.0 + 0.08 * sin(ang * 3.0 + 1.0) + 0.06 * sin(ang * 5.0) + (0.12 if ang > 0.3 and ang < 1.6 else 0.0)
		lump.append(Vector2(-2, -5) + Vector2(cos(ang) * 16.0, sin(ang) * 19.0) * rr)
	ci.draw_colored_polygon(lump, BURLAP.darkened(0.3))
	_ellipse(ci, Vector2(-3, -7), Vector2(14, 16), BURLAP)
	_ellipse(ci, Vector2(-8, -13), Vector2(6, 6), Color(lit, 0.08 + 0.3 * f))   # moon on its crown
	_ellipse(ci, Vector2(7, 3), Vector2(10, 13), Color(0, 0, 0, 0.28))   # shade under the bulge
	for k in 5:   # coarse weave, warped round the lumps
		ci.draw_polyline(PackedVector2Array([Vector2(-15, -18 + k * 6), Vector2(-2, -17 + k * 6 + sin(k) * 2.0), Vector2(13, -18 + k * 6 + k * 0.8)]), Color(0, 0, 0, 0.12), 1.0)
	var burn := 1.0 + 1.5 * _eyes
	var look := sin(time * 0.5) * 1.5 - 1.5   # its gaze slides after the fire, low left
	# Its eyes don't match: the left a torn, sagging hole, the right a squint.
	_ellipse(ci, Vector2(-8, -6), Vector2(5.5, 5.0), Color("#0a0806"))
	ci.draw_line(Vector2(-12, -2), Vector2(-14, 4), Color("#0a0806"), 1.6, true)   # the tear running down from it
	ci.draw_circle(Vector2(-8 + look, -5), 3.6 * burn, Color(SICK, 0.1 + 0.12 * f))
	ci.draw_circle(Vector2(-8 + look, -5), 1.4, Color(SICK, 0.95))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(1, -12), Vector2(9, -13), Vector2(8, -10), Vector2(2, -10)]), Color("#0a0806"))
	ci.draw_circle(Vector2(5 + look * 0.6, -11.5), 2.6 * burn, Color(SICK, 0.1 + 0.12 * f))
	ci.draw_circle(Vector2(5 + look * 0.6, -11.5), 0.9, Color(SICK, 0.95))
	# The grin: stitched, uneven, sagging open on the left and torn up toward the right eye.
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for k in 13:
		var u := k / 12.0
		var y := 4.0 + sin(u * PI) * 3.0 - pow(u, 3.0) * 13.0
		upper.append(Vector2(-14.0 + 27.0 * u, y))
		lower.append(Vector2(-14.0 + 27.0 * u, y + (4.5 - 3.5 * u) * (0.7 + 0.3 * sin(time * 1.3))))
	var mouth := upper.duplicate()
	for k in range(12, -1, -1):
		mouth.append(lower[k])
	ci.draw_colored_polygon(mouth, Color("#070504"))   # the dark inside
	ci.draw_polyline(upper, Color("#150f0b"), 1.6, true)
	for k in range(1, 12, 2):   # stitches of no two lengths
		var hl := 2.0 + fposmod(k * 1.7, 2.5)
		ci.draw_line(upper[k] + Vector2(0, -hl), lower[k] + Vector2(0, hl * 0.6), Color("#2a2016"), 1.1)
	ci.draw_line(Vector2(9, -2), Vector2(12, 4), Color("#0a0806"), 2.0, true)   # a rip in the cheek, straw poking out
	ci.draw_line(Vector2(11, 1), Vector2(15, 0), STRAW, 1.0)
	ci.draw_line(Vector2(-13, 13), Vector2(12, 15), Color("#3a2f22"), 3.0, true)   # the rope at the neck, cinched askew
	for k in 4:   # straw spilling from the neck
		ci.draw_line(Vector2(-6 + k * 4, 14), Vector2(-8 + k * 5, 21 + (k % 2) * 3), STRAW, 1.2, true)
	# The hat: a wide, sagging brim and a crooked crown.
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-24, -19), Vector2(24, -21), Vector2(20, -16), Vector2(-20, -15)]), Color("#1c1816"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-11, -19), Vector2(-9, -34), Vector2(4, -38), Vector2(11, -20)]), Color("#221d1a"))
	ci.draw_line(Vector2(-24, -19), Vector2(24, -21), Color(lit, 0.14 + 0.4 * f), 1.0, true)
	ci.draw_line(Vector2(-9, -34), Vector2(4, -38), Color(lit, 0.14 + 0.4 * f), 1.0, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The caravan's lamplight just catches its lower left.
	ci.draw_line(Vector2(base.x - 22, arm_y - 4), Vector2(base.x - 30, base.y - 36), Color(LANTERN, 0.18), 1.5, true)
	if _blaze > 0.0:
		_draw_blaze(ci, base, top, arm_y, time)


## Burn It: the scarecrow ablaze, flames climbing it as _blaze rises, the
## field lit orange round it, smoke and sparks pouring off into the rain.
func _draw_blaze(ci: CanvasItem, base: Vector2, top: Vector2, arm_y: float, time: float) -> void:
	var b := _blaze
	var flick := 0.8 + 0.2 * sin(time * 13.0) * sin(time * 7.1)
	for k in 5:   # firelight on the ground and the corn round it
		_ellipse(ci, base + Vector2(0, 6), Vector2(60.0 + k * 34.0, 10.0 + k * 6.0), Color(1.0, 0.55, 0.2, 0.05 * b * flick))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(base.x - 24, arm_y - 6), Vector2(base.x + 24, arm_y - 7), Vector2(base.x + 30, base.y - 30), Vector2(base.x - 30, base.y - 30)]), Color(0.05, 0.03, 0.02, 0.6 * b))   # charring
	for k in 4:   # the blaze's own glow, swallowing the figure
		_ellipse(ci, Vector2(base.x, (arm_y + base.y) * 0.5 - 10.0), Vector2(46.0 + k * 16.0, 56.0 + k * 14.0), Color(1.0, 0.45, 0.12, 0.07 * b * flick))
	for i in 26:   # tongues of flame over its whole shape, catching from the hem up
		var u := float(i) / 26.0
		var on := clampf(b * 1.5 - u, 0.0, 1.0)
		if on <= 0.0:
			continue
		var p: Vector2
		if i % 3 == 2:   # along the arms
			p = Vector2(base.x + (-48.0 + fposmod(i * 37.0, 100.0)), arm_y + 2.0)
		else:   # up the coat and head
			p = Vector2(base.x + sin(i * 2.7) * 22.0 * (1.0 - u * 0.5), lerpf(base.y - 28.0, top.y + 14.0, u))
		var h := (22.0 + 12.0 * fposmod(i * 0.61, 1.0)) * on * (0.8 + 0.2 * sin(time * 11.0 + i * 1.7))
		var w := h * 0.42
		var sway := sin(time * 6.0 + i * 1.3) * 4.0 + 5.0   # the wind bends it
		for layer in 3:   # deep red outside, orange, a white-gold core
			var k := 1.0 - layer * 0.3
			var col: Color = [Color(0.85, 0.2, 0.05, 0.75), Color(1.0, 0.55, 0.12, 0.85), Color(1.0, 0.9, 0.55, 0.95)][layer]
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-w * k, 2), p + Vector2(-w * k * 0.5, -h * k * 0.5), p + Vector2(sway * k, -h * k), p + Vector2(w * k * 0.5, -h * k * 0.45), p + Vector2(w * k, 2)]), Color(col, col.a * on))
	for k in 8:   # smoke, bent by the wind, and sparks
		var life := fposmod(time * 0.25 + k / 8.0, 1.0)
		var p := top + Vector2(life * 70.0 + sin(time + k) * 6.0, -life * 90.0)
		ci.draw_circle(p, 8.0 + life * 20.0, Color(0.25, 0.22, 0.22, 0.25 * (1.0 - life) * b))
		var sp := top + Vector2(sin(k * 2.3 + time) * 18.0 + life * 30.0, 20.0 - life * 110.0)
		ci.draw_circle(sp, 1.4, Color(1.0, 0.75, 0.35, (1.0 - life) * b))


## The thing in the storm, high on the right: a heaving mass, barely there
## in the dark and laid bare by each flash, its limbs growing out of it and
## one reaching all the way down to the scarecrow; in its middle, one eye.
func _draw_thing(ci: CanvasItem, time: float, f: float) -> void:
	var sz := _ambient.size
	var a := 0.05 + 0.5 * f
	var c := Vector2(sz.x * 0.8 + sin(time * 0.05) * 20.0, sz.y * 0.12)
	var flesh := Color(0.035, 0.03, 0.05)
	var rim := Color(BOLT, 0.25 * f)
	for k in 6:   # limbs, rooted deep in the mass so they grow out of it
		var base := PI * (-0.1 + 1.2 * k / 5.0)
		var pts := PackedVector2Array()
		for j in 16:
			var u := j / 15.0
			var ang := base + sin(time * 0.5 + k * 1.7 + u * 3.5) * 0.45 * u
			pts.append(c + Vector2(cos(ang), -sin(ang) * 0.5 + 0.3 * u) * (30.0 + 380.0 * u))
		_limb(ci, pts, 40.0, Color(flesh, a), rim, f)
	var tgt := _ambient.get_global_transform().affine_inverse() * (_art.get_global_transform() * Vector2(ART_SIZE.x * 0.5 + 6.0, -10.0))
	var reach := PackedVector2Array()   # the one that reaches: down out of the clouds, over the field, curling round the scarecrow's hat
	for j in 24:
		var u := j / 23.0
		var p := c.lerp(tgt, u) + Vector2(0, -sin(u * PI) * 120.0) + Vector2(sin(time * 0.7 + u * 6.0), cos(time * 0.6 + u * 5.0)) * 14.0 * u
		if u > 0.85:   # the tip curls
			var cu := (u - 0.85) / 0.15
			p = tgt + Vector2(cos(cu * PI * 1.6 + PI) * 26.0, sin(cu * PI * 1.6 + PI) * 12.0 - 8.0)
		reach.append(p)
	_limb(ci, reach, 34.0, Color(flesh, a), rim, f)
	for k in 7:   # the mass: soft-edged, layered, heaving slowly
		var o := Vector2(cos(k * 2.4), sin(k * 1.9) * 0.6) * (40.0 + 14.0 * (k % 3)) + Vector2(0, sin(time * 0.4 + k) * 5.0)
		for ring in 3:
			_ellipse(ci, c + o, Vector2(120.0 - k * 6.0 - ring * 26.0, 60.0 - k * 3.0 - ring * 12.0), Color(flesh, a * (0.3 + 0.25 * ring)))
	if f > 0.0:   # folds in its hide catch the flash
		for k in 5:
			var p := c + Vector2(-110.0 + k * 50.0, -36.0 + (k % 2) * 10.0)
			ci.draw_arc(p, 30.0, PI * 1.1, PI * 1.8, 10, Color(BOLT, 0.12 * f), 2.0, true)
	_thing_eye(ci, c + Vector2(-6, 6), clampf(0.1 + 0.65 * f, 0.0, 1.0), time)


## A limb tapering from `w0` at its root to a point, rim-lit along its top by
## the flash, a row of pale suckers underneath.
func _limb(ci: CanvasItem, pts: PackedVector2Array, w0: float, col: Color, rim: Color, f: float) -> void:
	var n := pts.size()
	for j in range(1, n):
		var u := float(j) / (n - 1)
		ci.draw_line(pts[j - 1], pts[j], col, lerpf(w0, 3.0, u), true)
	if f > 0.0:
		for j in range(2, n - 1):
			var u := float(j) / (n - 1)
			var d := (pts[j] - pts[j - 1]).normalized()
			var up := d.orthogonal() * (1.0 if d.orthogonal().y < 0.0 else -1.0)
			var w := lerpf(w0, 3.0, u)
			ci.draw_line(pts[j - 1] + up * w * 0.42, pts[j] + up * w * 0.42, rim, 1.5, true)
			if j % 2 == 0 and w > 8.0:
				ci.draw_circle(pts[j] - up * w * 0.3, w * 0.09, Color(0.8, 0.75, 0.85, 0.3 * f))


## One vast eye, set deep in folds of hide: a wet, almond-shaped eyeball,
## shaded round like a sphere, a veined sickly sclera, a ringed and striated
## iris, a slit pupil turned toward the crossing, the upper lid's shadow
## across its top, and a glint of the storm in it. `vis` 0..1.
func _thing_eye(ci: CanvasItem, c: Vector2, vis: float, time: float) -> void:
	var W := 70.0
	var H := 24.0
	var cyc := fposmod(time, 9.0)
	var open := 1.0 - clampf(1.0 - absf(cyc - 8.6) / 0.25, 0.0, 1.0)   # a slow blink now and then
	H *= maxf(open, 0.08)
	_ellipse(ci, c + Vector2(0, 3), Vector2(W * 1.3, 24.0 * 1.7), Color(0, 0, 0, 0.5 * vis))   # the socket
	var lid := Color("#2a2030")
	_ellipse(ci, c + Vector2(0, -10), Vector2(W * 1.15, 22.0), Color(lid, 0.9 * vis))   # upper lid, heavy
	_ellipse(ci, c + Vector2(0, 12), Vector2(W * 1.05, 14.0), Color(lid.darkened(0.2), 0.9 * vis))   # lower lid
	var almond := PackedVector2Array()
	for k in 33:
		var u := k / 32.0
		if u <= 0.5:   # along the top, left to right
			var x := -W + 4.0 * W * u
			almond.append(c + Vector2(x, -H * sqrt(maxf(0.0, 1.0 - pow(x / W, 2.0)))))
		else:   # and back along the bottom
			var x := W - 4.0 * W * (u - 0.5)
			almond.append(c + Vector2(x, H * 0.85 * sqrt(maxf(0.0, 1.0 - pow(x / W, 2.0)))))
	ci.draw_colored_polygon(almond, Color("#6e6a40", vis))   # the sclera's shaded edge
	_ellipse(ci, c + Vector2(-4, -2), Vector2(W * 0.82, H * 0.75), Color("#a8a466", vis))
	_ellipse(ci, c + Vector2(-8, -4), Vector2(W * 0.5, H * 0.5), Color("#c6c288", vis))   # rounded toward the light
	for side in [-1.0, 1.0]:   # corners deep in shadow, veins crawling in from them
		_ellipse(ci, c + Vector2(side * W * 0.86, 0), Vector2(W * 0.16, H * 0.55), Color("#3a3020", 0.8 * vis))
		for v in 3:
			var p0 := c + Vector2(side * W * 0.8, (v - 1) * H * 0.3)
			var p1 := p0 + Vector2(-side * 14.0, sin(v * 2.0) * 4.0)
			var p2 := p1 + Vector2(-side * 10.0, cos(v * 3.0) * 4.0)
			ci.draw_polyline(PackedVector2Array([p0, p1, p2]), Color("#7a2a2a", 0.55 * vis), 1.0, true)
	var look := Vector2(-14.0 + sin(time * 0.3) * 4.0, 4.0)   # turned toward the crossing below
	var ir := minf(H * 0.92, 21.0)
	if ir > 3.0:
		ci.draw_circle(c + look, ir, Color("#2e3a10", vis))   # the limbal ring
		ci.draw_circle(c + look, ir * 0.88, Color("#7a9a22", vis))
		ci.draw_circle(c + look + Vector2(-2, -2), ir * 0.6, Color(SICK, vis))
		for k in 16:   # striations
			var d := Vector2.from_angle(TAU * k / 16.0)
			ci.draw_line(c + look + d * ir * 0.25, c + look + d * ir * 0.85, Color("#3e4e12", 0.5 * vis), 1.0, true)
		var slit := PackedVector2Array([c + look + Vector2(0, -ir * 0.85), c + look + Vector2(3.2, 0), c + look + Vector2(0, ir * 0.85), c + look + Vector2(-3.2, 0)])
		ci.draw_colored_polygon(slit, Color(0, 0, 0, vis))
	var shade := PackedVector2Array()   # the upper lid's shadow across the top of the eyeball
	for k in 17:
		var x := -W + 2.0 * W * k / 16.0
		shade.append(c + Vector2(x, -H * sqrt(maxf(0.0, 1.0 - pow(x / W, 2.0)))))
	for k in range(16, -1, -1):
		var x := -W + 2.0 * W * k / 16.0
		shade.append(c + Vector2(x, -H * sqrt(maxf(0.0, 1.0 - pow(x / W, 2.0))) + H * 0.35))
	_fan(ci, shade, Color(0, 0, 0, 0.35 * vis))
	ci.draw_polyline(almond.slice(17, 33), Color(1, 1, 1, 0.25 * vis), 1.2, true)   # wet lower rim
	_ellipse(ci, c + look + Vector2(-ir * 0.45, -ir * 0.4), Vector2(4.0, 2.6), Color(1, 1, 1, 0.85 * vis))   # a glint of the storm
	_ellipse(ci, c + look + Vector2(ir * 0.3, ir * 0.35), Vector2(1.6, 1.0), Color(1, 1, 1, 0.5 * vis))


## Fills a band (top edge, then bottom edge back) as quads, so a curved band
## never fails to triangulate.
static func _fan(ci: CanvasItem, band: PackedVector2Array, col: Color) -> void:
	var n := band.size() / 2
	for k in range(n - 1):
		ci.draw_colored_polygon(PackedVector2Array([band[k], band[k + 1], band[band.size() - 2 - k], band[band.size() - 1 - k]]), col)


## A thin post's shadow when the lightning flashes.
static func _shadow_line(ci: CanvasItem, at: Vector2, h: float, f: float, away: float) -> void:
	if f > 0.0:
		ci.draw_line(at, at + Vector2(away * h * 1.4, 3.0), Color(0, 0, 0, 0.4 * f), 3.0, true)
