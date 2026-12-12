extends "res://scripts/game/events/road_event.gd"
## Road event: Fog Cloud (repeatable). Follow the Wheel Tracks for an extra
## gate (sometimes they end at a wreck, whose event follows), Light the Lamp
## for an extra die in wave 3, or Call into the Fog: a lost spirit's gift, or a
## Mist Wisp ambush that pays Essence.

const Board := preload("res://scripts/game/battle/board.gd")

var wreck := ""   ## the event the wheel tracks led to ("coach" / "wagon"), read by the run screen


func _ready() -> void:
	var lamp := ceili(Run.max_flame * Defs.LAMP_COST)
	_build("Fog Cloud", Color("#bcd2ff"), "A thick fog rolls over the road. Something drifts inside it.", [
		["Follow the Wheel Tracks", ("Fresh ruts lead off through the fog. Reach camp early: +1 gate tonight."
			if Board.fork_count(Run.current_stop(), Run.layout_seed) > 0 else
			"Fresh ruts lead off through the fog. Reach camp early and rest (+%d flame)." % roundi(Defs.share(Defs.TRACKS_HEAL)))
			+ ("\nSomeone else came this way..." if not (Run.coach_seen and Run.wagon_seen) else ""), _follow],
		["Light the Lamp", "Burn %d flame to light the way. Tonight's third wave: an extra die slot, holding a %s."
			% [lamp, Defs.DICE[Defs.LAMP_DIE]["name"]], _light.bind(lamp)],
		["Call into the Fog", "Something might answer. A lost spirit with a gift, or Mist Wisps (a fight for Essence).", _call],
	])


func _follow() -> void:
	var text := "You follow the ruts and reach camp early, "
	if Board.fork_count(Run.current_stop(), Run.layout_seed) > 0:
		Run.fog_tracks = true
		text += "with time to cobble an extra gate (+1 gate tonight)."
	else:
		Run.heal(Defs.share(Defs.TRACKS_HEAL))
		text += "with time to rest (+%d flame)." % roundi(Defs.share(Defs.TRACKS_HEAL))
	var wrecks := []
	if not Run.coach_seen:
		wrecks.append("coach")
	if not Run.wagon_seen:
		wrecks.append("wagon")
	if not wrecks.is_empty() and Run.rng.randf() < Defs.TRACKS_WRECK_CHANCE:
		wreck = wrecks[Run.rng.randi() % wrecks.size()]
		text += "\nBut first, where the tracks end, a shape looms out of the fog..."
		_result(text, false, "Take a Look", "See what's waiting at the end of the tracks.")
		return
	_result(text)


func _light(cost: int) -> void:
	Run.flame = maxf(1.0, Run.flame - cost)
	Run.fog_lamp = true
	AudioDirector.play_sfx("chime", -6.0)
	_result("The lamp burns bright and steady. Its light will still be with you when the night is darkest (wave 3: +1 %s)."
		% Defs.DICE[Defs.LAMP_DIE]["name"])


func _call() -> void:
	if Run.rng.randf() >= Defs.CALL_GIFT_CHANCE:
		_result("Mist Wisps drift out of the fog toward your voice!", true, "Fight Them Off",
			"One wave, Mist Wisps only. Banish them for +%d Essence." % Defs.fog_call_essence(Run.night))
		return
	Run.heal(Defs.share(Defs.CALL_HEAL))
	var die: Dictionary = Defs.DICE[Defs.CALL_DIE]
	if Run.copies(Defs.CALL_DIE) >= Defs.MAX_DIE_COPIES:
		_result("A lost spirit drifts close and warms itself by your fire, then fades (+%d flame)." % roundi(Defs.share(Defs.CALL_HEAL)))
		return
	_reoffer("A lost spirit drifts close and warms itself by your fire (+%d flame). It holds out something grey with ash: a %s."
		% [roundi(Defs.share(Defs.CALL_HEAL)), die["name"]], [
		["Take the %s" % die["name"], "New die:  %s." % DawnScreen._tally(die["faces"]), _take_gift],
		["Leave It", "Thank the spirit, and let it keep its gift.", _leave_gift],
	])


func _take_gift() -> void:
	Run.pool.append(Defs.CALL_DIE)
	_result("You take the %s. The spirit smiles, and is gone." % Defs.DICE[Defs.CALL_DIE]["name"])


func _leave_gift() -> void:
	_result("The spirit bows its head and drifts back into the fog.")


const DawnScreen := preload("res://scripts/game/screens/dawn_screen.gd")
const MIST := Color("#bcd2ff")


## Slow banks of mist rolling across the whole screen.
func _draw_ambient(ci: CanvasItem, sz: Vector2, time: float) -> void:
	for k in 9:
		var speed := 14.0 + 9.0 * (k % 3)
		var w := sz.x * (0.35 + 0.08 * (k % 4))
		var x := fposmod(k * 397.0 + time * speed, sz.x + w * 2.0) - w
		var y := sz.y * (0.12 + 0.11 * k) + sin(time * 0.4 + k) * 14.0
		_soft(ci, Vector2(x, y), Vector2(w * 0.5, 46.0 + 10.0 * (k % 3)), 0.03)


## A road vanishing into fog, with something pale hanging in the murk.
func _draw_art(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var vp := Vector2(sz.x * 0.5, sz.y * 0.42)
	# a dirt wagon trail: two wheel ruts with a grassy hump between, bending
	# off into the fog
	var steps := 14
	var dirt := Color("#3b3226")
	var rut := Color("#1f1a16")
	var grass := Color("#6f7d5e")
	var cx := func(f: float) -> float: return vp.x + 70.0 * f * f   # the bend
	var half := func(f: float) -> float: return lerpf(150.0, 6.0, f)
	for k in steps:
		var a := float(k) / steps
		var b := float(k + 1) / steps
		var ya := lerpf(sz.y, vp.y, a)
		var yb := lerpf(sz.y, vp.y, b)
		var fade := 1.0 - a
		var xa: float = cx.call(a)
		var xb: float = cx.call(b)
		var wa: float = half.call(a)
		var wb: float = half.call(b)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(xa - wa, ya), Vector2(xa + wa, ya),
			Vector2(xb + wb, yb), Vector2(xb - wb, yb)]), Color(dirt, 0.95 * fade))
		for side in [-0.5, 0.5]:   # the ruts
			ci.draw_line(Vector2(xa + side * wa, ya), Vector2(xb + side * wb, yb), Color(rut, 0.9 * fade), lerpf(9.0, 1.0, a), true)
	# clumps of grass along the edges and down the middle, each its own size
	for k in 34:
		var f := _rand(k, 1) * 0.86
		var lane: float = [-1.1, 0.0, 1.1][k % 3] + (_rand(k, 2) - 0.5) * 0.35
		var p := Vector2(cx.call(f) + lane * half.call(f), lerpf(sz.y, vp.y, f))
		var near := 1.0 - f
		var h := lerpf(3.0, 17.0, near) * (0.6 + 0.8 * _rand(k, 3))
		var blades := 4 + int(_rand(k, 4) * 5.0)
		var spread := h * (0.6 + 0.6 * _rand(k, 5))
		for j in blades:
			var u := (float(j) / (blades - 1)) - 0.5 if blades > 1 else 0.0
			var lean := u * spread + (_rand(k * 7 + j, 6) - 0.5) * h * 0.4
			var bh := h * (0.55 + 0.45 * _rand(k * 7 + j, 7))
			var root := p + Vector2(u * h * 0.35, 0)
			var shade := grass.lerp(Color("#8e9a6c"), _rand(k * 7 + j, 8))
			ci.draw_line(root, root + Vector2(lean, -bh), Color(shade, 0.8 * near), maxf(1.0, 2.6 * near), true)
	# the wisp, half lost in the fog
	var wp := vp + Vector2(sin(time * 0.7) * 50.0, -34.0 + sin(time * 1.3) * 5.0)
	for r in [26.0, 18.0, 12.0]:
		ci.draw_circle(wp, r, Color(MIST, 0.1))
	ci.draw_circle(wp, 9.0, Color(1, 1, 1, 0.5))
	ci.draw_circle(wp + Vector2(-3.5, -1), 1.6, Color("#1d2233"))
	ci.draw_circle(wp + Vector2(3.5, -1), 1.6, Color("#1d2233"))
	# mist swallowing the far end of the road, and bands drifting in front
	_soft(ci, vp + Vector2(0, -6), Vector2(190.0, 34.0), 0.13)
	for k in 4:
		var x := fposmod(k * 151.0 + time * (18.0 + 6.0 * k), sz.x + 260.0) - 130.0
		var y := sz.y * (0.3 + 0.18 * k)
		_soft(ci, Vector2(x, y), Vector2(130.0, 14.0 + 3.0 * k), 0.09)


## Mist: a few stacked ellipses so the edges feather out.
func _soft(ci: CanvasItem, c: Vector2, r: Vector2, alpha: float) -> void:
	for k in 3:
		var f := 1.0 - k * 0.25
		_ellipse(ci, c, r * f, Color(MIST, alpha))


## A steady pseudo-random 0..1 per (index, salt), so the clumps never jump.
static func _rand(i: int, salt: int) -> float:
	var x := sin(float(i) * 12.9898 + float(salt) * 78.233) * 43758.5453
	return x - floorf(x)
