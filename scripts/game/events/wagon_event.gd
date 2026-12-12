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
const CHAR := Color("#1b1513")


## Warm light from the embers along the bottom, cold moonlight above, and ash
## and sparks drifting up across the screen.
func _draw_ambient(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var flick := 0.85 + 0.15 * sin(time * 2.3) * sin(time * 3.7)
	for k in 12:   # ember glow rising from below
		_ellipse(ci, Vector2(sz.x * 0.5, sz.y + 40.0), Vector2(sz.x * (0.18 + 0.05 * k), 90.0 + 30.0 * k), Color(EMBER, 0.008 * flick))
	for k in 10:   # moonlight from the top left
		_ellipse(ci, Vector2(sz.x * 0.2, -60.0), Vector2(sz.x * (0.1 + 0.04 * k), 100.0 + 24.0 * k), Color(MOON, 0.006))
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
	# Ground, scorched dark round the wreck, and its contact shadow.
	ci.draw_line(Vector2(cx - 230, ground), Vector2(cx + 230, ground), Color("#2a2420"), 3.0)
	_ellipse(ci, Vector2(cx, ground + 1), Vector2(200, 14), Color("#140f0d", 0.8))
	_ellipse(ci, Vector2(cx - 10, ground), Vector2(150, 9), Color(0, 0, 0, 0.55))
	for k in 12:   # grass tufts, only beyond the scorch
		var x := cx - 228 + k * 40.0 + fposmod(k * 17.0, 13.0)
		if absf(x - cx) < 190.0:
			continue
		for b in 3:
			ci.draw_line(Vector2(x + b * 3, ground), Vector2(x + b * 3 + (b - 1) * 3, ground - 6 - (k + b) % 4 * 2), Color("#3c4a2a"), 1.5, true)
	# The fallen wheel, flat in the ash at the back, spokes burned to stubs.
	_ellipse(ci, Vector2(cx - 150, ground - 3), Vector2(30, 8), CHAR)
	ci.draw_arc(Vector2(cx - 150, ground - 4), 26.0, 0.0, TAU, 28, Color("#3a2a20"), 3.0, true)
	for k in 5:
		var a := TAU * k / 5.0 + 0.4
		ci.draw_line(Vector2(cx - 150, ground - 4), Vector2(cx - 150, ground - 4) + Vector2(cos(a) * 14, sin(a) * 4), Color("#2a1e16"), 2.0, true)
	# The wagon, tipped onto its burned-out front.
	ci.draw_set_transform(Vector2(cx - 20, ground - 22), deg_to_rad(-7.0), Vector2.ONE)
	ci.draw_arc(Vector2(66, 8), 20.0, 0.0, TAU, 28, Color("#1e1612"), 5.0, true)   # the surviving back wheel
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		ci.draw_line(Vector2(66, 8), Vector2(66, 8) + Vector2(cos(a), sin(a)) * 18.0, Color("#33251b"), 2.0, true)
	ci.draw_circle(Vector2(66, 8), 4.0, Color("#3a2c22"))
	# The bed: charred planks, darker toward the front where it burned through.
	var bed := PackedVector2Array([Vector2(-90, -2), Vector2(96, -2), Vector2(100, -26), Vector2(-84, -26)])
	ci.draw_colored_polygon(bed, Color("#2b1f18"))
	for k in 4:   # plank seams
		var y := -6.0 - k * 5.0
		ci.draw_line(Vector2(-88 + k, y), Vector2(97 + k, y), Color("#120d0b"), 1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-90, -2), Vector2(-40, -2), Vector2(-46, -26), Vector2(-84, -26)]), Color(CHAR, 0.85))
	ci.draw_line(Vector2(-84, -26), Vector2(100, -26), Color(MOON, 0.25), 1.5, true)   # moonlit top edge
	ci.draw_line(Vector2(-90, -2), Vector2(96, -2), Color(EMBER, 0.45 * flick), 2.0, true)   # ember-lit underside
	# Bare hoops of the canvas cover, a scrap of canvas still clinging to one.
	for k in 4:
		var hx := -60.0 + k * 46.0
		ci.draw_arc(Vector2(hx, -26), 30.0 - (3 - k) * 2.0, PI, TAU, 18, CHAR, 4.0, true)
		ci.draw_arc(Vector2(hx, -27), 30.0 - (3 - k) * 2.0, PI * 1.15, PI * 1.6, 8, Color(MOON, 0.22), 1.5, true)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(68, -50), Vector2(94, -40), Vector2(90, -30), Vector2(74, -36)]), Color("#5a5048"))
	ci.draw_polyline(PackedVector2Array([Vector2(74, -36), Vector2(80, -33), Vector2(84, -36), Vector2(90, -30)]), Color(EMBER, 0.7 * flick), 1.5, true)   # its burning edge
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Smoke: soft grey puffs rising from the bed, leaning with the wind.
	for k in 6:
		var life := fposmod(time * 0.12 + k / 6.0, 1.0)
		var p := Vector2(cx - 30 + k * 14.0 + life * 40.0, ground - 40 - life * 110.0)
		ci.draw_circle(p, 10.0 + life * 22.0, Color(ASH, 0.12 * (1.0 - life)))
	# The ash heap in front: grey mound, ember cracks glowing through it.
	var heap := Vector2(cx + 4, ground - 2)
	for k in 6:
		ci.draw_circle(heap + Vector2(0, -2), 34.0 + k * 6.0, Color(EMBER, 0.03 * flick))
	_ellipse(ci, heap, Vector2(70, 14), Color("#3a3431"))
	_ellipse(ci, heap + Vector2(-6, -4), Vector2(52, 9), Color("#4c4541"))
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
