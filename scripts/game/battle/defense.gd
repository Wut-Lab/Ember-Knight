extends Node2D
## A defense built from a die on a tile. Placing another die with the same
## face on it raises its level (max Defs.MAX_LEVEL).
##
## To add a defense kind:
##   1. Add its stats to Defs.DEFENSES and its face to Defs.DIE_FACES / FACE_INFO,
##      then put the face on a die (Defs.STARTER_DIE or a new die).
##   2. Add its behaviour to _act() and its look to _draw_kind() below.
## Helpers on the battle: pick_target(world, range), shoot(...),
## spirits_in_range(world, range), ring_fx(...). A "slow" stat is applied by the
## battle automatically.

const Defs := preload("res://scripts/game/defs.gd")

var kind := ""
var level := 1
var smoke_cd := 0.0   ## Oath of Smoke Signals: time to the next puff
var tile := -1
var world := Vector2.ZERO
var _dimmed := 0.0   ## 0..1, eased: how dimmed by a Dark Wisp this looks
var _snuffed := 0.0  ## seconds left snuffed out by the Lantern Thief (can't fire)
var gnawer = null    ## the Gnawing Wisp chewing on it (can't fire meanwhile)
var battle            ## the Battle node (targets, projectiles, passives)
var board

var _cool := 0.0
var _t := 0.0
var _pop := 0.0        ## build / level-up bounce
var _puff := 0.0       ## steam vent: 1 right after a puff, fades to 0
var phantom := false   ## Mina's mist vent: not on the tile, drawn as a mist ring


func setup(b, bd, k: String, tile_idx: int) -> void:
	battle = b
	board = bd
	kind = k
	tile = tile_idx
	world = board.tiles[tile_idx]
	position = board.proj(world)
	_pop = 1.0
	_cool = Run.rng.randf_range(0.1, 0.5)


## Oath of Shifting Embers: picked up and set down on another tile.
func move_to(tile_idx: int) -> void:
	tile = tile_idx
	world = board.tiles[tile_idx]
	position = board.proj(world)
	_pop = 1.0


func level_up() -> void:
	level = mini(level + 1, Defs.MAX_LEVEL)
	_pop = 1.0


## This defense's stats at its current level (passives can adjust them here).
var _st_frame := -1
var _st: Dictionary

## This defense's stats right now. Built once a frame and shared, so callers
## must not change the dictionary they get back.
func stats() -> Dictionary:
	var f := Engine.get_process_frames()
	if f != _st_frame:
		_st_frame = f
		_st = _stats()
	return _st


func _stats() -> Dictionary:
	var st: Dictionary = Defs.DEFENSES[kind][level - 1].duplicate()
	for stat in st:
		if typeof(st[stat]) in [TYPE_FLOAT, TYPE_INT]:
			st[stat] += Run.face_mod(kind, stat)
	if kind == "torch" and battle.pine_logs > 0:   # Pine Logs on the fire this wave
		st["range"] *= 1.0 + Defs.PINE_TORCH_RANGE * battle.pine_logs
	if kind == "torch" and Run.has_oath("gathered_flame"):
		st["damage"] += Run.copies(Defs.GATHERED_FLAME_DIE)
	if kind == "mortar" and Run.has_oath("crossfire"):
		st["damage"] += Defs.CROSSFIRE_MORTAR
	if kind == "mortar" and Run.has_oath("decimation"):
		var vents := 0
		for o in battle.defenses:
			if is_instance_valid(o) and o.kind == "vent":
				vents += o.level
		st["min"] *= 1.0 - minf(Defs.DECIMATION_CAP, Defs.DECIMATION_PER_VENT * vents)
	var ded := Run.dedication(kind) + mw(level)   # Oath of Dedication, Masterwork
	if ded > 0.0:
		if st.has("damage") and kind != "vent":
			st["damage"] *= 1.0 + ded
		if st.has("slow"):
			st["slow"] *= 1.0 + ded
	if Run.has_oath("urgency") and st.has("rate") and not kind in Defs.SUPPORT_FACES:   # every defense that fires
		st["rate"] *= Defs.URGENCY_RATE
	if battle.sparks > 0 and st.has("rate") and not kind in Defs.SUPPORT_FACES:   # Spark: faster with each banishing
		st["rate"] *= 1.0 + battle.spark_haste()
	if st.has("slow"):
		st["slow"] = minf(st["slow"], Defs.SLOW_CAP)
	if st.has("rate") and kind in Defs.LIGHT_DEFENSES:   # a Dark Wisp's dimming
		st["rate"] *= 1.0 - battle.dim_at(world)
	if st.has("rate"):   # a planted Scarecrow's dread
		st["rate"] *= 1.0 - battle.dread_at(world)
	if battle.banked > 0.0 and st.has("damage"):   # Oath of the Banked Fire
		st["damage"] *= 1.0 + battle.banked
	if battle.stoked and st.has("rate"):   # lull reward: Stoke
		st["rate"] *= Defs.STOKE_RATE
	var bw := group_best("bellows", "haste")
	if not bw.is_empty() and st.has("rate"):
		st["rate"] *= 1.0 + (bw["haste"] - 1.0) * (1.0 + Run.dedication("bellows") + mw(bw["_lv"]))   # Dedication: more haste
	var br := group_best("brazier", "burn_dps")
	if not br.is_empty():
		st["burn"] = Vector2(br["burn_dps"] * (1.0 + Run.dedication("brazier") + mw(br["_lv"])), br["burn_t"] * (Defs.DEEP_BURN if Run.has_oath("deep_burns") else 1.0))   # Dedication: hotter burn
	if Run.has_oath("endless_fog"):   # wide Vent clouds, short Torches
		if kind == "vent":
			st["range"] *= Defs.FOG_VENT_RANGE
		elif kind == "torch":
			st["range"] *= Defs.FOG_TORCH_RANGE
	if st.has("range") and Run.current_stop() == "hill" and world.length() < Defs.HILL_REACH_R:   # High Ground
		st["range"] *= 1.0 + Defs.HILL_REACH
	if st.has("range") and battle.fogged(world):   # inside Moira's fog
		st["range"] *= 1.0 - Defs.MOIRA_FOG_RANGE
	var g := guide_bonus()
	if not g.is_empty():
		st["range"] *= g["boost"]
		if st.has("min"):
			st["min"] *= g["min_mult"]
		if st.has("damage"):
			st["damage"] += Run.face_mod("guide", "group_damage")
	return st


## The best Guide Light elsewhere in this tile's group ({} if none). Guides don't
## boost each other.
func guide_bonus() -> Dictionary:
	var g := group_best("guide", "boost")
	var ded := Run.dedication("guide") + (mw(g["_lv"]) if not g.is_empty() else 0.0)   # Dedication, Masterwork: more reach
	if not g.is_empty() and ded > 0.0:
		g = g.duplicate()
		g["boost"] = 1.0 + (g["boost"] - 1.0) * (1.0 + ded)
	return g


## The best `src` support (Guide Light, Bellows) elsewhere in this tile's
## group, compared by `key` ({} if none). Supports don't boost each other.
func group_best(src: String, key: String) -> Dictionary:
	if kind in Defs.SUPPORT_FACES:
		return {}
	var best := {}
	for o in battle.defenses:
		if o == self or o.kind != src or board.tile_group[o.tile] != board.tile_group[tile]:
			continue
		var g: Dictionary = Defs.DEFENSES[src][o.level - 1]
		if best.is_empty() or g[key] > best[key]:
			best = g.duplicate()
			best["_lv"] = o.level
	return best


## Oath of Masterwork: +15% to a level-3 defense's main stat.
static func mw(lv: int) -> float:
	return Defs.MASTERWORK if lv >= 3 and Run.has_oath("masterwork") else 0.0


func _process(delta: float) -> void:
	_t += delta
	_pop = maxf(0.0, _pop - delta * 3.0)
	_puff = maxf(0.0, _puff - delta * 1.5)
	# Dimmed by a Dark Wisp: fade to a cold, dark purple-grey while inside his circle.
	var was := _snuffed
	_snuffed = maxf(0.0, _snuffed - delta)
	if was > 0.0 and _snuffed == 0.0:
		_pop = 0.6   # relit
	var chewed := gnawed()
	if not chewed:
		gnawer = null
	# Being chewed: a nervous shake.
	position = board.proj(world) + (Vector2(sin(_t * 47.0), cos(_t * 39.0)) * 1.6 * board.view_scale if chewed else Vector2.ZERO)
	var dimmed: float = 1.0 if chewed or _snuffed > 0.0 or kind in Defs.LIGHT_DEFENSES and battle.dim_at(world) > 0.0 or battle.dread_at(world) > 0.0 else 0.0
	_dimmed = move_toward(_dimmed, dimmed, delta * 3.0)
	modulate = Color.WHITE.lerp(Color(0.42, 0.38, 0.58), _dimmed)
	queue_redraw()
	if battle.fighting and _snuffed <= 0.0 and not chewed:
		_act(delta, stats())


## A Gnawing Wisp is chewing it right now (it can't fire).
func gnawed() -> bool:
	return gnawer != null and is_instance_valid(gnawer) and not gnawer.dead and gnawer.gnaw_t > 0.0


## The Lantern Thief dashes past: no firing for t seconds.
func snuff(t: float) -> void:
	if _snuffed <= 0.0:
		_puff = 1.0
		AudioDirector.play_sfx("snuff", -9.0)
	_snuffed = maxf(_snuffed, t)


## Per-kind behaviour while a wave is on.
func _act(delta: float, st: Dictionary) -> void:
	match kind:
		"torch":
			_cool -= delta
			if _cool <= 0.0:
				var target = battle.pick_target(world, st["range"])
				if target:
					battle.shoot(world, Vector2(0, -46.0 * board.view_scale * _scale()), target, st["damage"], "torch", 0.0, st.get("burn", Vector2.ZERO))
					_cool = 1.0 / st["rate"]
		"vent":
			_cool -= delta
			if _cool <= 0.0:
				var near: Array = battle.spirits_in_range(world, st["range"])
				if not near.is_empty():
					for sp in near:
						sp.hit(st["damage"], true, "vent")
						var bn: Vector2 = st.get("burn", Vector2.ZERO)
						sp.ignite(bn.x, bn.y)
					battle.ring_fx(world, st["range"], Color("#cfeee9"))
					_puff = 1.0
					_cool = 1.0 / st["rate"]
		"cinder":   # a spread of small embers: the lead spirit and those nearest it
			_cool -= delta
			if _cool <= 0.0:
				var lead = battle.pick_target(world, st["range"])
				if lead:
					var near: Array = battle.spirits_in_range(world, st["range"])
					near.erase(lead)
					near.sort_custom(func(x, y): return x.world.distance_to(lead.world) < y.world.distance_to(lead.world))
					var aims := [lead]
					for sp in near:
						if aims.size() >= Defs.CINDER_SHOTS:
							break
						aims.append(sp)
					var burn := Vector2(st["burn_dps"], st["burn_t"])
					var br: Vector2 = st.get("burn", Vector2.ZERO)
					if br.x > burn.x:
						burn = br
					for k in Defs.CINDER_SHOTS:
						battle.shoot(world, Vector2(0, -30.0 * board.view_scale * _scale()), aims[k % aims.size()], st["damage"], "cinder", 0.0, burn, "cinder")
					_puff = 1.0
					_cool = 1.0 / st["rate"]
		"mortar":
			_cool -= delta
			if _cool <= 0.0:
				var target = battle.pick_rear_target(world, st["min"], st["range"])
				if target:
					battle.shoot(world, Vector2(0, -30.0 * board.view_scale * _scale()), target, st["damage"], "mortar", st["splash"], st.get("burn", Vector2.ZERO))
					_puff = 1.0
					_cool = 1.0 / st["rate"]


func _scale() -> float:
	return (0.9 + 0.12 * level) * (1.0 + 0.25 * sin(_pop * PI))


func _draw() -> void:
	if phantom:
		_draw_mist()
		return
	var v: float = board.view_scale * _scale()
	var lit: float = maxf(board.light_at(world), 0.4)
	_draw_kind(v, lit)
	# Level pips on the slab.
	for i in level:
		var x: float = (i - (level - 1) / 2.0) * 10.0 * board.view_scale
		draw_circle(Vector2(x, 12.0 * board.view_scale), 3.2 * board.view_scale, Color("#ffb238"))
	if gnawed():   # chew bar: how long until it's free (tap to Shoo)
		var w: float = 34.0 * board.view_scale
		var y: float = 20.0 * board.view_scale
		var k: float = clampf(gnawer.gnaw_t / gnawer.gnaw_time, 0.0, 1.0)
		draw_rect(Rect2(-w / 2, y, w, 5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2, y, w * k, 5), Color("#ff7a2a"))


## Mina's mist on her node: a soft flat ring of swamp mist on the ground,
## swelling a little when it puffs, with a glint now and then. A few
## shapes a frame, no particles.
func _draw_mist() -> void:
	var v: float = board.view_scale
	var k: float = board.K
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, k))
	var r := (40.0 + 4.0 * sin(_t * 0.9) + 6.0 * _puff) * v
	var mist := Color("#cfe4d6")
	draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(mist, 0.16 + 0.12 * _puff), 10.0 * v, true)
	draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(mist, 0.42 + 0.2 * _puff), 2.2 * v, true)
	for i in 5:   # drifting puffs along the ring
		var a := _t * 0.35 + i * TAU / 5.0
		draw_circle(Vector2.from_angle(a) * r, (5.0 + 2.0 * sin(_t * 1.3 + i)) * v, Color(mist, 0.12))
	draw_set_transform(Vector2.ZERO)
	var g := fmod(_t * 0.5, 1.0)   # a sparkle every couple of seconds
	if g < 0.22:
		var a: float = floor(_t * 0.5) * 2.4
		var p := Vector2(cos(a) * r, sin(a) * r * k) + Vector2(0, -6.0 * v * g / 0.22)
		var s := sin(g / 0.22 * PI) * 3.5 * v
		draw_line(p - Vector2(s, 0), p + Vector2(s, 0), Color(1, 1, 0.9, 0.85), 1.2, true)
		draw_line(p - Vector2(0, s), p + Vector2(0, s), Color(1, 1, 0.9, 0.85), 1.2, true)


## Per-kind look. Until a kind has art, it shows as a plain marker post.
func _draw_kind(v: float, lit: float) -> void:
	var wood := Color("#3b2416").lerp(Color("#8b5a3a"), lit)
	match kind:
		"torch":
			# Post, iron cup and a flickering flame that grows with level.
			draw_rect(Rect2(-3.5 * v, -36 * v, 7 * v, 38 * v), wood)
			draw_rect(Rect2(-7 * v, -40 * v, 14 * v, 5 * v), Color("#4a4038"))
			var f := 1.0 + 0.08 * sin(_t * 11.0) + 0.05 * sin(_t * 17.0)
			var h := (12.0 + 3.0 * level) * v * f
			var sway := 1.5 * v * sin(_t * 5.0)
			draw_colored_polygon(PackedVector2Array([Vector2(-6 * v, -40 * v), Vector2(sway, -40 * v - h * 1.6), Vector2(6 * v, -40 * v)]), Color("#ff7a1e"))
			draw_colored_polygon(PackedVector2Array([Vector2(-3 * v, -40 * v), Vector2(sway * 0.6, -40 * v - h), Vector2(3 * v, -40 * v)]), Color("#ffe27a"))
		"cinder":
			# A squat ash heap on a stub post, glowing cracks, a puff of ash after firing.
			draw_rect(Rect2(-3 * v, -16 * v, 6 * v, 18 * v), wood)
			var heap := PackedVector2Array()
			for k in 13:
				var ang := PI + PI * k / 12.0
				heap.append(Vector2(cos(ang) * 12.0 * v, -16 * v + sin(ang) * (9.0 + level) * v))
			draw_colored_polygon(heap, Color("#5a524c").lerp(Color("#8a8078"), lit))
			var glow := 0.6 + 0.3 * sin(_t * 4.0) + 0.4 * _puff
			for k in 3:
				var x := (k - 1) * 6.0 * v
				draw_circle(Vector2(x, -20 * v - (1 - absi(k - 1)) * 3.0 * v), 2.2 * v, Color(1.0, 0.5, 0.2, clampf(glow, 0.0, 1.0)))
			if _puff > 0.05:
				draw_circle(Vector2(0, -30 * v - 10 * v * (1.0 - _puff)), (4.0 + 6.0 * (1.0 - _puff)) * v, Color(0.6, 0.56, 0.52, 0.5 * _puff))
		"vent":
			# Brass boiler with a pressure gauge and a chimney; steam after a puff.
			var brass := Color("#5a4220").lerp(Color("#c9973f"), lit)
			draw_rect(Rect2(-11 * v, -26 * v, 22 * v, 28 * v), brass)
			draw_rect(Rect2(-11 * v, -28 * v, 22 * v, 3 * v), brass.darkened(0.3))
			draw_rect(Rect2(3 * v, -42 * v, 6 * v, 15 * v), Color("#4a4038"))
			draw_circle(Vector2(-3 * v, -13 * v), 5 * v, Color("#e8e2d0"))
			var a := -PI * 0.75 + PI * 1.5 * (0.3 + 0.7 * _puff)
			draw_line(Vector2(-3 * v, -13 * v), Vector2(-3 * v, -13 * v) + Vector2.from_angle(a) * 4 * v, Color("#a02a1a"), 1.2 * v)
			for k in 3:
				var age := fmod(_t * 0.6 + k / 3.0, 1.0)
				var alpha := 0.15 + 0.55 * _puff
				var r := (3.0 + 6.0 * age + 2.0 * level) * v
				draw_circle(Vector2(6 * v + 4 * v * sin(_t * 2.0 + k), -44 * v - 22 * v * age), r, Color(0.92, 0.96, 0.95, alpha * (1.0 - age)))
		"mortar":
			# Wooden block with a fat iron barrel angled up; recoils and glows after a shot.
			var iron := Color("#4a4440").lerp(Color("#9a8f86"), lit)
			draw_rect(Rect2(-14 * v, -10 * v, 28 * v, 12 * v), wood)
			draw_rect(Rect2(-14 * v, -10 * v, 28 * v, 2.5 * v), wood.lightened(0.2))
			var kick := 3.0 * v * _puff
			var dir := Vector2(0.55, -1.0).normalized()
			var nrm := Vector2(-dir.y, dir.x)
			var base := Vector2(-2 * v, -10 * v + kick)
			var w := (8.0 + level) * v
			var tip := base + dir * (22.0 + 2.0 * level) * v
			draw_colored_polygon(PackedVector2Array([base - nrm * w, tip - nrm * w * 1.15, tip + nrm * w * 1.15, base + nrm * w]), iron)
			draw_line(base - nrm * w * 0.6 + dir * 6 * v, tip - nrm * w * 0.8, iron.lightened(0.35), 2.0 * v)
			draw_circle(base, w, iron.darkened(0.15))
			draw_circle(tip, w * 1.15, iron.darkened(0.45))
			draw_circle(tip, w * 0.75, Color("#ff7a1e").lerp(Color("#5a2410"), 0.7 - 0.7 * _puff))
		"votive":
			# An iron candle stand: a tiered rack of small candles, more with level.
			var iron := Color("#2e2a28").lerp(Color("#5a5048"), lit)
			draw_line(Vector2(0, 2 * v), Vector2(0, -24 * v), iron, 3 * v)
			for lx in [-9.0, 9.0]:
				draw_line(Vector2(lx * v, 2 * v), Vector2(0, -6 * v), iron, 2 * v)
			var rows := [[-24.0, 3 + level], [-34.0, 1 + level]]
			var g := 0.8 + 0.2 * sin(_t * 3.0)
			draw_circle(Vector2(0, -36 * v), (26.0 + 4.0 * level) * v, Color(1.0, 0.8, 0.45, 0.07 * g))
			for R in rows:
				var n: int = R[1]
				var hw := (n - 1) * 4.5 * v
				draw_line(Vector2(-hw - 3 * v, R[0] * v), Vector2(hw + 3 * v, R[0] * v), iron, 2.5 * v)
				for k in n:
					var x := -hw + k * 9.0 * v
					var h := (6.0 + 2.0 * sin(k * 2.3 + R[0])) * v
					var base := Vector2(x, R[0] * v)
					draw_line(base, base - Vector2(0, h), Color("#e8dcc0"), 3 * v)
					var fl := 0.8 + 0.2 * sin(_t * 9.0 + k * 1.7 + R[0])
					draw_circle(base - Vector2(0, h + 3 * v * fl), 2.2 * v * fl, Color(1.0, 0.8, 0.35, 0.95))
					draw_circle(base - Vector2(0, h + 2.5 * v), 1.0 * v, Color(1.0, 0.97, 0.85))
		"lure":
			# A crooked pole with a hook; a caught swamp orb bobs in a wire cage.
			draw_line(Vector2(0, 2 * v), Vector2(-2 * v, -50 * v), wood, 5 * v)
			draw_line(Vector2(-2 * v, -50 * v), Vector2(12 * v, -56 * v), wood, 3 * v)
			var op := Vector2(12 * v, -40 * v + sin(_t * 1.6) * 2.5 * v)
			draw_line(Vector2(12 * v, -56 * v), op + Vector2(0, -9 * v), Color("#4a4038"), 1.5 * v)
			var g := 0.75 + 0.25 * sin(_t * 1.1)
			draw_circle(op, (20.0 + 4.0 * level) * v, Color(0.7, 0.95, 0.85, 0.08 * g))
			draw_circle(op, 9 * v, Color(0.75, 0.95, 0.88, 0.25 * g))
			draw_circle(op, 5 * v, Color(0.88, 1.0, 0.95, 0.85 * g))
			draw_arc(op, 8 * v, 0.0, TAU, 16, Color("#4a4038"), 1.3 * v)
			draw_line(op + Vector2(0, -8 * v), op + Vector2(0, 8 * v), Color("#4a4038"), 1.2 * v)
		"guide":
			# Tall pole with a hanging lantern and a soft halo.
			draw_rect(Rect2(-2.5 * v, -54 * v, 5 * v, 56 * v), wood)
			draw_line(Vector2(0, -54 * v), Vector2(9 * v, -54 * v), wood, 3 * v)
			var lp := Vector2(9 * v, -44 * v)
			var f := 1.0 + 0.06 * sin(_t * 4.0)
			draw_circle(lp, (16.0 + 4.0 * level) * v * f, Color(1.0, 0.92, 0.6, 0.12))
			draw_rect(Rect2(lp + Vector2(-5 * v, -7 * v), Vector2(10 * v, 13 * v)), Color("#4a4038"))
			draw_rect(Rect2(lp + Vector2(-3.5 * v, -5 * v), Vector2(7 * v, 9 * v)), Color("#ffe9a8"))
		"brazier":
			# An iron bowl on three legs, heaped with glowing coals and
			# flickering flames that grow with its level.
			var iron := Color("#3a3330")
			for lx in [-11.0, 0.0, 11.0]:
				draw_line(Vector2(lx * 0.6 * v, -18 * v), Vector2(lx * v, 2 * v), iron, 2.5 * v)
			var bowl := PackedVector2Array()
			for k in 9:
				var a := PI * k / 8.0
				bowl.append(Vector2(cos(a) * 15 * v, -20 * v + sin(a) * 8 * v))
			draw_colored_polygon(bowl, iron)
			var rim := PackedVector2Array()
			for k in 16:
				rim.append(Vector2(cos(TAU * k / 16.0) * 15 * v, -20 * v + sin(TAU * k / 16.0) * 5 * v))
			draw_colored_polygon(rim, Color("#5a2410"))
			for k in 6:   # coals
				var cx := (-10.0 + k * 4.0) * v
				var glow := 0.6 + 0.4 * sin(_t * 3.0 + k * 1.3)
				draw_circle(Vector2(cx, -21 * v + (k % 2) * 2 * v), 2.6 * v, Color("#ff5a1e").lerp(Color("#ffc46a"), glow * 0.6))
			var fh := (10.0 + 4.0 * level) * v
			for k in 3:   # flames
				var fx := (-6.0 + k * 6.0) * v
				var h := fh * (0.75 + 0.25 * sin(_t * 7.0 + k * 2.1)) * (1.0 if k == 1 else 0.7)
				draw_colored_polygon(PackedVector2Array([Vector2(fx - 4 * v, -22 * v), Vector2(fx, -22 * v - h), Vector2(fx + 4 * v, -22 * v)]),
					Color(1.0, 0.55 + 0.15 * k, 0.15, 0.85))
			draw_circle(Vector2(0, -24 * v), (18.0 + 3.0 * level) * v, Color(1.0, 0.5, 0.2, 0.08))
		"bellows":
			# Two hinged boards with a leather middle on a little stand,
			# pumping (fast while a wave is on) toward an iron nozzle.
			var u := v * 1.75
			var pump := 0.5 + 0.5 * sin(_t * (9.0 if battle.fighting else 2.0))
			var leather := Color("#3f271a")
			draw_rect(Rect2(-12 * u, -14 * u, 3 * u, 16 * u), wood)
			draw_rect(Rect2(9 * u, -14 * u, 3 * u, 16 * u), wood)
			var hinge := Vector2(13 * u, -20 * u)
			var back := Vector2(-15 * u, -20 * u)
			var open_ := (4.0 + 6.0 * pump) * u
			var top := PackedVector2Array([hinge, back + Vector2(0, -open_), back + Vector2(0, -open_ - 3 * u), hinge + Vector2(0, -3 * u)])
			var bot := PackedVector2Array([hinge, back + Vector2(0, open_ * 0.4), back + Vector2(0, open_ * 0.4 + 3 * u), hinge + Vector2(0, 3 * u)])
			# The leather accordion: pleats that bulge out at the back and
			# alternate lit / shadowed faces, outlined dark.
			var pleats := 5
			var outline := PackedVector2Array([hinge])
			for k in range(pleats, -1, -1):
				var f := float(k) / pleats * 0.62
				var x := lerpf(back.x, hinge.x, f)
				var h := lerpf(open_, 0.0, f) + (1.6 * u if k % 2 == 0 else -0.4 * u)
				outline.append(Vector2(x - (1.5 * u if k % 2 == 0 else 0.0), back.y - h))
			for k in range(0, pleats + 1):
				var f := float(k) / pleats * 0.62
				var x := lerpf(back.x, hinge.x, f)
				var h := lerpf(open_ * 0.4, 0.0, f) + (1.0 * u if k % 2 == 0 else -0.3 * u)
				outline.append(Vector2(x - (1.5 * u if k % 2 == 0 else 0.0), back.y + h))
			draw_colored_polygon(outline, leather)
			for k in pleats:
				var f0 := float(k) / pleats * 0.62
				var f1 := float(k + 1) / pleats * 0.62
				var x0 := lerpf(back.x, hinge.x, f0)
				var x1 := lerpf(back.x, hinge.x, f1)
				var h0 := lerpf(open_, 0.0, f0)
				var h1 := lerpf(open_, 0.0, f1)
				var face := PackedVector2Array([Vector2(x0, back.y - h0), Vector2(x1, back.y - h1),
					Vector2(x1, back.y + h1 * 0.4), Vector2(x0, back.y + h0 * 0.4)])
				draw_colored_polygon(face, leather.lightened(0.18) if k % 2 == 0 else leather.darkened(0.3))
				draw_line(Vector2(x0, back.y - h0), Vector2(x0, back.y + h0 * 0.4), Color("#1a0f09"), 1.0 * u)
			draw_polyline(outline + PackedVector2Array([outline[0]]), Color("#1a0f09"), 1.2 * u, true)
			draw_colored_polygon(top, wood.lightened(0.1))
			draw_colored_polygon(bot, wood.darkened(0.1))
			draw_line(back + Vector2(0, -open_ - 1.5 * u), back + Vector2(-7 * u, -open_ - 5 * u), wood, 2.5 * u)   # handle
			draw_rect(Rect2(hinge + Vector2(0, -2 * u), Vector2(7 * u, 4 * u)), Color("#4a4038"))   # nozzle
			for k in level - 1:   # brass bands per level
				var x := lerpf(back.x, hinge.x, 0.55 + 0.15 * k)
				draw_line(Vector2(x, back.y - open_ * 0.5 - 2 * u), Vector2(x, back.y - open_ * 0.5 + 1 * u), Color("#d9b45a"), 2.0 * u)
			if battle.fighting and pump < 0.3:   # a puff of air
				draw_circle(hinge + Vector2(12 * u, 0), (2.0 + 3.0 * (0.3 - pump) * 10.0) * u, Color(1, 0.9, 0.75, 0.18))
		_:
			draw_rect(Rect2(-4 * v, -40 * v, 8 * v, 42 * v), wood)
