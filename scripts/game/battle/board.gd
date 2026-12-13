extends Node2D
## The night camp clearing, drawn 2.5D: a lit dirt clearing fading into dark,
## three trails the spirits follow to the fire, and the stone tiles where dice
## become defenses. Gameplay runs in flat "world" units; `proj()` squashes
## them onto the screen (y * K) so the ground reads as seen from above at an angle.
## The node's origin is the fire.

const Defs := preload("res://scripts/game/defs.gd")

const K := 0.56                ## vertical squash of the ground plane
const FIRE_RADIUS := 70.0      ## a spirit this close hurts Char's flame
const SPAWN_RADIUS := 660.0
const LIGHT_RADIUS := 360.0
const TILE_RADIUS := 44.0
const FOUR_LANE_CHANCE := 0.5
## World half-extents the battle camera fits on screen. The hill pulls back a
## little so its downhill shortcuts (which start further out) stay in view.
const VIEW_FIT := Vector2(420.0, 330.0)
const VIEW_FIT_HILL := Vector2(500.0, 390.0)
const SHAPES := ["straight", "wavy", "curved"]

var view_scale := 0.85
var stop := "road"                    ## map stop id; set by the battle
var layout_seed := 0                  ## set by the battle (Run.layout_seed) before _ready
var shapes: Array[String] = []        ## per lane: straight / wavy / curved
var paths: Array[PackedVector2Array] = []
var path_lengths: Array[float] = []
var tiles: Array[Vector2] = []
var walls: Array = []                ## EmberWall nodes on the trails (set by the battle)
var mires: Array = []                ## Mire patches on the trails: {world, level} (set by the battle)
var tile_defense: Array = []          ## Defense node or null, per tile
var glow_face := ""                   ## face being placed: valid tiles glow
var hover_tile := -1
var lift_tile := -1                 ## defense being moved (Oath of Shifting Embers)
var shift_glow := false             ## a move is available: defenses / empty tiles glow
var shield := 0.0      ## set by the battle: a Reliquary's soak left this wave (gold ring)
var fire_glow := 1.0                  ## set by the battle (flicker, swells)

var _t := 0.0
var _tufts: Array = []


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 2024
	_build_layout()
	if Run.autoplay and stop == "lake":
		print("  lake: side %d, %d tiles, dock %s" % [lake_side, tiles.size(), not dock.is_empty()])
	if Run.autoplay:
		print("  map: %d lanes %s, %d forks %s" % [lane_count, shapes, links.size(), links.map(func(L): return snappedf(maxf(absf(L["pts"][0].x) / VIEW_FIT_HILL.x, absf(L["pts"][0].y) / VIEW_FIT_HILL.y), 0.01))])
	for i in 70:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * LIGHT_RADIUS * 1.05 + 60.0
		_tufts.append([Vector2(cos(a), sin(a)) * d, r.randf_range(0.7, 1.3), r.randi() % 3])


func _process(delta: float) -> void:
	_t += delta
	for L in links:
		L["cool"] = maxf(0.0, L["cool"] - delta)
	_update_layers()
	queue_redraw()


# ------------------------------------------------------------ geometry
func proj(w: Vector2) -> Vector2:
	return Vector2(w.x, w.y * K + _drop(w.length())) * view_scale


func unproj(local: Vector2) -> Vector2:
	var w := Vector2(local.x, local.y / K) / view_scale
	if stop == "hill":   # undo the hill's slope (converges: the slope stays gentle)
		for i in 8:
			w.y = (local.y / view_scale - _drop(w.length())) / K
	return w


## Hillside Clearing: the camp sits on the summit and the ground falls away
## all round it. Lower ground shows lower on screen (camera tilt ~34 deg, so
## height reads at cos ~0.83), squeezing the far slope and stretching the near.
const HILL_DROP := 0.0003
const TILT_COS := 0.83

func _drop(rad: float) -> float:
	return HILL_DROP * rad * rad * TILT_COS if stop == "hill" else 0.0


## World position `dist` units along path `i` (from the dark toward the fire).
func path_point(i: int, dist: float) -> Vector2:
	var pts := paths[i]
	var cum := _cum_lengths(i)
	if dist <= 0.0:
		return pts[0]
	var k := cum.bsearch(dist)   # first point at or past dist (a native search, not a walk)
	if k >= pts.size():
		return pts[pts.size() - 1]
	var seg := cum[k] - cum[k - 1]
	return pts[k - 1].lerp(pts[k], (dist - cum[k - 1]) / maxf(seg, 0.001))


var _cum: Array[PackedFloat64Array] = []

## Distance along trail i at each of its points (built once per trail).
func _cum_lengths(i: int) -> PackedFloat64Array:
	while _cum.size() < paths.size():
		_cum.append(PackedFloat64Array())
	if _cum[i].size() != paths[i].size():
		var pts := paths[i]
		var c := PackedFloat64Array()
		c.resize(pts.size())
		var acc := 0.0
		c[0] = 0.0
		for k in range(1, pts.size()):
			acc += pts[k].distance_to(pts[k - 1])
			c[k] = acc
		_cum[i] = c
	return _cum[i]


## How lit a world point is, 0 (dark) .. 1 (by the fire).
func light_at(w: Vector2) -> float:
	return clampf(1.0 - (w.length() - LIGHT_RADIUS * 0.55) / (LIGHT_RADIUS * 0.85), 0.0, 1.0)


func tile_at(local: Vector2) -> int:
	var w := unproj(local)
	var best := -1
	var best_d := TILE_RADIUS * 1.5
	for i in tiles.size():
		var d := tiles[i].distance_to(w)
		if d < best_d:
			best_d = d
			best = i
	return best


func is_fire_at(local: Vector2) -> bool:
	return unproj(local).length() < 95.0


## Can a die with this face go on tile i?
func can_place(face: String, i: int) -> bool:
	if not Defs.DEFENSES.has(face) or i < 0:
		return false
	var d = tile_defense[i]
	if d == null:
		return true
	return d.kind == face and d.level < 3


## Can a lifted defense be moved to tile i? Only onto an empty tile.
func can_move_to(i: int) -> bool:
	return lift_tile >= 0 and i >= 0 and i != lift_tile and tile_defense[i] == null


# ------------------------------------------------------------ layout

## Lane angle offset (radians) along the trail; f goes 0 at spawn .. 1 at the fire.
func _offset(shape: String, f: float, ph: float, dir: float) -> float:
	match shape:
		"wavy":
			return sin(f * PI * 2.4 + ph) * deg_to_rad(11.0) * (1.0 - f * 0.7)
		"water":   # dead straight across the lake
			return 0.0
		"shore":   # hugs the lakeshore (ph picks the precomputed table)
			var tb: PackedFloat32Array = _shore_tables[int(ph)]
			var kf := clampf(f, 0.0, 1.0) * 36.0
			var k := mini(int(kf), 35)
			return lerpf(tb[k], tb[k + 1], kf - k)
		"spiral":
			return dir * ph * (1.0 - f)   # ph holds the total wrap (radians)
		"curved":
			return dir * deg_to_rad(38.0) * pow(1.0 - f, 1.3)
	return sin(f * PI * 0.9 + ph) * deg_to_rad(5.0) * (1.0 - f)


func _f_at(rad: float) -> float:
	return (SPAWN_RADIUS - rad) / (SPAWN_RADIUS - FIRE_RADIUS + 6.0)


## 3-4 lanes, each a random shape; retried until no two lanes crowd each other.
func _build_layout() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed
	for attempt in 30:   # a hill reshapes its spiral until a shortcut fits
		for a in [paths, path_lengths, tiles, tile_defense, links, shapes, dock, tile_group, _patches, _slabs, pools, _setts, _houses, _ruins, _town_rubble]:
			a.clear()
		if not _build_once(r):
			continue
		if not links.is_empty() or not Defs.has_forks(stop):
			return
	# Every attempt failed (a lake that found no dock): keep the last layout
	# playable rather than leave its tiles without defense slots.
	if tile_defense.size() < tiles.size():
		while tile_defense.size() < tiles.size():
			tile_defense.append(null)
		group_count = (tiles.size() + 2) / 3


func _build_once(r: RandomNumberGenerator) -> bool:
	if stop == "cliff":
		return _build_cliff(r)
	if stop == "lake":
		return _build_lake(r)
	if stop == "town":
		return _build_town(r)
	var hill := stop == "hill"
	var n := 4 if r.randf() < FOUR_LANE_CHANCE else 3
	if hill:   # Hillside Clearing: 3 trails spiral round the camp, all the same way
		n = 3
	if stop == "chapel":   # Sunken Chapel: 3-5 aisles
		n = r.randi_range(3, 5)
	var wrap := deg_to_rad(r.randf_range(Defs.HILL_WRAP_MIN, Defs.HILL_WRAP_MAX))
	var spin := -1.0 if r.randf() < 0.5 else 1.0
	var min_gap := deg_to_rad(44.0 if n == 5 else 52.0 if n == 4 else 72.0)
	var lanes := []   # [base angle, shape, phase, dir]
	for attempt in 30:
		lanes.clear()
		var rot := r.randf() * TAU
		if hill:
			for i in n:
				lanes.append([rot + TAU * i / n, "spiral", wrap, spin])
			break
		for i in n:
			var shape: String = SHAPES[r.randi() % SHAPES.size()] if attempt < 25 else "straight"
			lanes.append([rot + TAU * i / n + deg_to_rad(r.randf_range(-8.0, 8.0)), shape,
				r.randf() * TAU, -1.0 if r.randf() < 0.5 else 1.0])
		var ok := true
		for k in 11:
			var f := k / 10.0
			for i in n:
				var a: Array = lanes[i]
				var b: Array = lanes[(i + 1) % n]
				var gap := wrapf(b[0] + _offset(b[1], f, b[2], b[3]) - a[0] - _offset(a[1], f, a[2], a[3]), 0.0, TAU)
				if gap < min_gap or gap > TAU - min_gap * (n - 1):
					ok = false
		if ok:
			break
	_lanes = lanes
	for L in lanes:
		shapes.append(L[1])
		var pts := PackedVector2Array()
		_steps = 72 if hill else 36
		var steps := _steps
		for k in steps + 1:
			var f := float(k) / steps
			var rad := lerpf(SPAWN_RADIUS, FIRE_RADIUS - 6.0, f)
			var a: float = L[0] + _offset(L[1], f, L[2], L[3])
			pts.append(Vector2(cos(a), sin(a)) * rad)
		paths.append(pts)
		var length := 0.0
		for k in range(1, pts.size()):
			length += pts[k].distance_to(pts[k - 1])
		path_lengths.append(length)
	lane_count = n
	if stop == "swamp":
		_build_pools(r)
	return _finish(r, mini(3 * n, 13))


## Cliff Edge: 2-3 trails fan in from the front and sides, none from behind
## (the drop). Lanes run right to left so each gap sits between i and i+1.
## Tile groups: one in each gap, plus one on the outer flank of each side trail.
func _build_cliff(r: RandomNumberGenerator) -> bool:
	var n := 3 if r.randf() < Defs.CLIFF_THREE_LANE_CHANCE else 2
	var lanes := []
	var ok := false
	for attempt in 40:
		lanes.clear()
		var lo := deg_to_rad(r.randf_range(2.0, 30.0))
		var hi := deg_to_rad(r.randf_range(150.0, 178.0))
		if n == 2 and r.randf() < 0.5:   # two trails: sometimes front + one side
			if r.randf() < 0.5:
				lo = deg_to_rad(r.randf_range(65.0, 100.0))
			else:
				hi = deg_to_rad(r.randf_range(80.0, 115.0))
		for i in n:
			var base := lerpf(lo, hi, float(i) / (n - 1))
			if n == 3 and i == 1:
				base += deg_to_rad(r.randf_range(-15.0, 15.0))
			var shape: String = SHAPES[r.randi() % SHAPES.size()] if attempt < 30 else "straight"
			lanes.append([base, shape, r.randf() * TAU, -1.0 if r.randf() < 0.5 else 1.0])
		ok = true
		for k in 21:
			var f := k / 20.0
			var rad := lerpf(SPAWN_RADIUS, FIRE_RADIUS - 6.0, f)
			for i in n:
				var L: Array = lanes[i]
				var a: float = L[0] + _offset(L[1], f, L[2], L[3])
				var p := Vector2(cos(a), sin(a)) * rad
				if rad > 120.0 and p.y < Defs.cliff_edge_y(p.x) + 70.0:
					ok = false
				if i + 1 < n:
					var M: Array = lanes[i + 1]
					var gap := wrapf(M[0] + _offset(M[1], f, M[2], M[3]) - a, -PI, PI)
					if gap < deg_to_rad(48.0):
						ok = false
		if ok:
			break
	if not ok:
		return false
	_lanes = lanes
	_steps = 36
	for L in lanes:
		shapes.append(L[1])
		var pts := PackedVector2Array()
		for k in _steps + 1:
			var f := float(k) / _steps
			var a: float = L[0] + _offset(L[1], f, L[2], L[3])
			pts.append(Vector2(cos(a), sin(a)) * lerpf(SPAWN_RADIUS, FIRE_RADIUS - 6.0, f))
		paths.append(pts)
		var length := 0.0
		for k in range(1, pts.size()):
			length += pts[k].distance_to(pts[k - 1])
		path_lengths.append(length)
	lane_count = n
	return _finish(r, 3 * (n + 1))


## Abandoned Town: 4-5 streets run in from the dark on a square grid, each
## turning one or two hard corners, and end in the courtyard round the camp.
func _build_town(r: RandomNumberGenerator) -> bool:
	var n := r.randi_range(4, 5)
	var streets := []
	for attempt in 40:
		streets.clear()
		var rot := r.randf() * TAU
		for i in n:
			var d := Vector2.from_angle(rot + TAU * i / n + deg_to_rad(r.randf_range(-10.0, 10.0)))
			streets.append(_resample(_street(d, r)))
		if _streets_apart(streets):
			break
		streets.clear()
	if streets.is_empty():
		return false
	for pts in streets:
		shapes.append("street")
		paths.append(pts)
		var length := 0.0
		for k in range(1, pts.size()):
			length += pts[k].distance_to(pts[k - 1])
		path_lengths.append(length)
	lane_count = n
	return _finish(r, mini(3 * n, 13))


## One street's corners, coming in from direction d: straight in along the
## nearer axis, a jog (or two, like steps) across, then into the courtyard.
func _street(d: Vector2, r: RandomNumberGenerator) -> PackedVector2Array:
	var hor := absf(d.x) >= absf(d.y)
	var ax := Vector2(signf(d.x), 0.0) if hor else Vector2(0.0, signf(d.y))   # out from camp
	var cx := Vector2(0.0, 1.0) if hor else Vector2(1.0, 0.0)                 # across
	var lim := VIEW_FIT.x if hor else VIEW_FIT.y
	var c := Defs.TOWN_COURT
	var s_al := maxf(absf(d.dot(ax)) * SPAWN_RADIUS * 0.9, lim + 120.0)
	var s_cr := clampf(d.dot(cx) * SPAWN_RADIUS * 0.9, -(VIEW_FIT.y if hor else VIEW_FIT.x) + 50.0, (VIEW_FIT.y if hor else VIEW_FIT.x) - 50.0)
	var e_cr := clampf(s_cr * 0.3 + r.randf_range(-25.0, 25.0), -c * 0.6, c * 0.6)
	var at := func(al: float, cr: float) -> Vector2: return ax * al + cx * cr
	var pts := PackedVector2Array([at.call(s_al, s_cr)])
	if absf(s_cr - e_cr) < 30.0 and absf(s_cr) < c * 0.6:   # lined up already: dead straight
		e_cr = s_cr
	if absf(s_cr - e_cr) >= 30.0:
		if absf(s_cr - e_cr) > 120.0 and r.randf() < 0.4:   # two jogs, like steps
			var j1 := r.randf_range(c + 150.0, lim - 30.0)
			var j2 := r.randf_range(c + 50.0, j1 - 80.0)
			var m := lerpf(s_cr, e_cr, r.randf_range(0.35, 0.65))
			pts.append_array(PackedVector2Array([at.call(j1, s_cr), at.call(j1, m), at.call(j2, m), at.call(j2, e_cr)]))
		else:
			var j := r.randf_range(c + 70.0, lim - 50.0)
			pts.append_array(PackedVector2Array([at.call(j, s_cr), at.call(j, e_cr)]))
	var e: Vector2 = at.call(c, e_cr)
	pts.append(e)
	pts.append(e.normalized() * (FIRE_RADIUS - 6.0))
	return pts


## Corners joined by points every ~15 units; the corners stay sharp.
func _resample(corners: PackedVector2Array) -> PackedVector2Array:
	var pts := PackedVector2Array([corners[0]])
	for k in range(1, corners.size()):
		var a := corners[k - 1]
		var b := corners[k]
		var steps := maxi(1, ceili(a.distance_to(b) / 15.0))
		for j in range(1, steps + 1):
			pts.append(a.lerp(b, float(j) / steps))
	return pts


## No two streets come within a block of each other outside the courtyard.
func _streets_apart(streets: Array) -> bool:
	var c := Defs.TOWN_COURT + 10.0
	for i in streets.size():
		for j in range(i + 1, streets.size()):
			for p: Vector2 in streets[i]:
				if maxf(absf(p.x), absf(p.y)) < c:
					continue
				for q: Vector2 in streets[j]:
					if maxf(absf(q.x), absf(q.y)) >= c and p.distance_to(q) < 90.0:
						return false
	return true


func _tile_spot_ok(p: Vector2) -> bool:
	if Defs.COACH_ZONE.grow(10.0).has_point(p):
		return false
	if stop == "cliff" and p.y < Defs.cliff_edge_y(p.x) + TILE_RADIUS + 25.0:
		return false
	if stop == "lake" and _near_lake(p, TILE_RADIUS + 12.0):
		return false
	if stop == "swamp" and _near_pool(p, TILE_RADIUS + 12.0):
		return false
	if absf(p.x) > VIEW_FIT.x - 10.0:
		return false
	for H in _houses:
		if _house_lot(H).grow(TILE_RADIUS + 8.0).has_point(p):
			return false
	for t in tiles:
		if p.distance_to(t) < TILE_RADIUS * 2.3:
			return false
	if absf(p.y) > VIEW_FIT.y - 10.0 or p.length() < 115.0:
		return false
	for pts in paths:   # trails and fork routes
		for q in pts:
			if p.distance_to(q) < TILE_RADIUS + 34.0:
				return false
	for L in links:
		for q in L["pts"]:
			if p.distance_to(q) < TILE_RADIUS + 34.0:
				return false
	if not dock.is_empty() and Geometry2D.get_closest_point_to_segment(p, dock[0], dock[1]).distance_to(p) < TILE_RADIUS + 20.0:
		return false
	return true


# ------------------------------------------------------------ tiles
const TILE_REACH := 180.0        ## just under the shortest defense range (Frost)
const TILE_MIN_COVER := 6        ## trail samples (15 units each) a tile must reach
const TILE_SPACING := TILE_RADIUS * 2.3

## Forks first, then tiles scattered round them. False if too few fit.
func _finish(r: RandomNumberGenerator, want: int) -> bool:
	if Defs.has_forks(stop):
		_build_forks(r)
	if stop == "town":
		_place_houses()
	_scatter_tiles(r, want)
	if tiles.size() < want - 1:
		return false
	_group_tiles()
	for t in tiles:
		tile_defense.append(null)
	return true


## Candidate spots on a jittered grid, each scored by how much trail lies
## within reach (bonus for reaching two trails). Picks are weighted-random,
## favouring trails and rings (near / far) that are still short of tiles.
func _scatter_tiles(r: RandomNumberGenerator, want: int) -> void:
	var samples := []   # [pos, trail id]
	for i in lane_count:
		var d := 0.0
		while d < path_lengths[i]:
			samples.append([path_point(i, d), i])
			d += 15.0
	for k in links.size():
		for q in links[k]["pts"]:
			samples.append([q, 100 + k])
	var cands := []   # [pos, cover, trail ids]
	var step := 26.0
	var x := -VIEW_FIT.x
	while x <= VIEW_FIT.x:
		var y := -VIEW_FIT.y
		while y <= VIEW_FIT.y:
			var p := Vector2(x, y) + Vector2(r.randf_range(-11.0, 11.0), r.randf_range(-11.0, 11.0))
			y += step
			if not _tile_spot_ok(p):
				continue
			var per := {}
			var cover := 0
			for sm in samples:
				if p.distance_to(sm[0]) < TILE_REACH:
					cover += 1
					per[sm[1]] = per.get(sm[1], 0) + 1
			if cover < TILE_MIN_COVER:
				continue
			var ids := []
			for id in per:
				if per[id] >= 3 and id < 100:
					ids.append(id)
			cands.append([p, cover, ids])
		x += step
	var lane_hits := {}
	var near := 0
	while tiles.size() < want:
		var weights := PackedFloat32Array()
		var total := 0.0
		var fair := float(tiles.size()) / maxf(1.0, lane_count)
		for c in cands:
			var p: Vector2 = c[0]
			var gap := INF
			var crowd := 0   # tiles already nearby: spread them over the clearing
			for t in tiles:
				var dt := p.distance_to(t)
				gap = minf(gap, dt)
				if dt < 240.0:
					crowd += 1
			var w := 0.0
			if gap >= TILE_SPACING:
				w = float(c[1]) / (1.0 + 1.3 * crowd) * (1.0 + 0.5 * maxf(0.0, c[2].size() - 1))
				for id in c[2]:
					if lane_hits.get(id, 0) < fair:
						w *= 1.7
						break
				var is_near := p.length() < 230.0
				if is_near != (near * 3 < tiles.size() + 1):
					w *= 0.6
			weights.append(w)
			total += w
		if total <= 0.0:
			return
		var roll := r.randf() * total
		var pick := 0
		for k in weights.size():
			roll -= weights[k]
			if roll <= 0.0 and weights[k] > 0.0:
				pick = k
				break
		var c: Array = cands[pick]
		tiles.append(c[0])
		for id in c[2]:
			lane_hits[id] = lane_hits.get(id, 0) + 1
		if c[0].length() < 230.0:
			near += 1


## Groups of 3 neighbouring tiles: the most outlying tile left takes its two
## nearest. A Guide Light or Bellows boosts every other defense in its group.
func _group_tiles() -> void:
	tile_group.clear()
	tile_group.resize(tiles.size())
	tile_group.fill(-1)
	group_count = 0
	var left := range(tiles.size())
	while not left.is_empty():
		var mid := Vector2.ZERO
		for i in left:
			mid += tiles[i]
		mid /= left.size()
		var seed_i: int = left[0]
		for i in left:
			if tiles[i].distance_to(mid) > tiles[seed_i].distance_to(mid):
				seed_i = i
		left.erase(seed_i)
		left.sort_custom(func(a, b): return tiles[a].distance_to(tiles[seed_i]) < tiles[b].distance_to(tiles[seed_i]))
		var members := [seed_i] + left.slice(0, 2)
		for i in members:
			tile_group[i] = group_count
			left.erase(i)
		group_count += 1


# ------------------------------------------------------------ lake
var lake_side := 1.0                 ## +1 lake on the right, -1 on the left
var lake_c := Vector2.ZERO           ## lake centre (world)
var _lake_ph := [0.0, 0.0]
var dock: Array = []                 ## [start, end] world points, or empty
var spirits_ref: Array = []          ## set by the battle, for reflections


func _lake_r(ang: float) -> float:
	return 1.0 + 0.06 * sin(3.0 * ang + _lake_ph[0]) + 0.04 * sin(5.0 * ang + _lake_ph[1])


func in_lake(w: Vector2) -> bool:
	if stop != "lake":
		return false
	var d := w - lake_c
	var q := Vector2(d.x / Defs.LAKE_RX, d.y / Defs.LAKE_RY)
	return q.length() < _lake_r(d.angle())


func _near_lake(w: Vector2, margin: float) -> bool:
	if in_lake(w):
		return true
	for k in 8:
		if in_lake(w + Vector2.from_angle(TAU * k / 8.0) * margin):
			return true
	return false


func lake_point(ang: float) -> Vector2:
	return lake_c + Vector2(cos(ang) * Defs.LAKE_RX, sin(ang) * Defs.LAKE_RY) * _lake_r(ang)


## Spirits drift slower over open water (and, under the Hollow Watcher's
## Oath, near the fire).
func speed_at(w: Vector2) -> float:
	var k := Defs.LAKE_WATER_SPEED if in_lake(w) else 1.0
	if w.length() < Defs.WATCHER_R and Run.has_oath("hollow_watcher"):
		k *= Defs.WATCHER_SLOW
	return k


## Quiet Lakeside: a lake fills one side. Lane 0 crosses the water dead
## straight; the trails either side of it run right along the shore, and with
## 4 lanes one more comes from the far side. Land gaps get tile groups (two in
## a wide gap); the shore gets just 1-2 tiles, grouped with the dock's one.
func _build_lake(r: RandomNumberGenerator) -> bool:
	lake_side = 1.0 if r.randf() < 0.5 else -1.0
	lake_c = Vector2(lake_side * (Defs.LAKE_SHORE + Defs.LAKE_RX), r.randf_range(-40.0, 60.0))
	_lake_ph = [r.randf() * TAU, r.randf() * TAU]
	var n := 4 if r.randf() < Defs.LAKE_FOUR_LANE_CHANCE else 3
	var water_a := (0.0 if lake_side > 0.0 else PI) + deg_to_rad(r.randf_range(-8.0, 8.0))
	_shore_tables = [_shore_table(water_a, 1.0), _shore_table(water_a, -1.0)]
	var lanes := []
	var ok := false
	for attempt in 40:
		lanes.clear()
		lanes.append([water_a, "water", 0.0, 1.0])
		lanes.append([water_a, "shore", 0.0, 1.0])
		if n == 4:
			var shape: String = SHAPES[r.randi() % SHAPES.size()] if attempt < 30 else "straight"
			lanes.append([water_a + PI + deg_to_rad(r.randf_range(-20.0, 20.0)), shape,
				r.randf() * TAU, -1.0 if r.randf() < 0.5 else 1.0])
		lanes.append([water_a, "shore", 1.0, 1.0])
		ok = true
		for k in 21:
			var f := k / 20.0
			var rad := lerpf(SPAWN_RADIUS, FIRE_RADIUS - 6.0, f)
			for i in n:
				var L: Array = lanes[i]
				var a: float = L[0] + _offset(L[1], f, L[2], L[3])
				if L[1] != "water" and _near_lake(Vector2.from_angle(a) * rad, 55.0):
					ok = false
				var M: Array = lanes[(i + 1) % n]
				if wrapf(M[0] + _offset(M[1], f, M[2], M[3]) - a, 0.0, TAU) < deg_to_rad(38.0):
					ok = false
		if ok:
			break
	if not ok:
		return false
	_lanes = lanes
	_steps = 36
	for L in lanes:
		shapes.append(L[1])
		var pts := PackedVector2Array()
		for k in _steps + 1:
			var f := float(k) / _steps
			var a: float = L[0] + _offset(L[1], f, L[2], L[3])
			pts.append(Vector2.from_angle(a) * lerpf(SPAWN_RADIUS, FIRE_RADIUS - 6.0, f))
		paths.append(pts)
		var length := 0.0
		for k in range(1, pts.size()):
			length += pts[k].distance_to(pts[k - 1])
		path_lengths.append(length)
	lane_count = n
	if not _build_dock(r):
		return false
	return _finish(r, 3 * (n - 1))


var _shore_tables := []   ## per shore trail: angle offset from the crossing, per step


## A trail hugging the shore: at each distance from the fire, the first angle
## (turning away from the crossing) that clears the water by a trail's width.
func _shore_table(water_a: float, sgn: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in 37:
		var rad := lerpf(SPAWN_RADIUS, FIRE_RADIUS - 6.0, k / 36.0)
		var d := 42.0
		for step in range(0, 170, 1):
			var a := water_a + sgn * deg_to_rad(step)
			if not _near_lake(Vector2.from_angle(a) * rad, 58.0):
				d = maxf(42.0, step)
				break
		out.append(sgn * deg_to_rad(d))
	for pass_ in 3:   # smooth out the corners
		var sm := out.duplicate()
		for k in range(1, 36):
			sm[k] = (out[k - 1] + out[k] * 2.0 + out[k + 1]) / 4.0
		out = sm
	return out


## A short dock out into the lake beside the crossing, with one tile at its end.
func _build_dock(r: RandomNumberGenerator) -> bool:
	var u := Vector2.from_angle(_lanes[0][0])
	var sides := [1.0, -1.0] if r.randf() < 0.5 else [-1.0, 1.0]
	for sd in sides:
		for dist_off in [108.0, 130.0, 90.0]:
			var off: Vector2 = u.orthogonal() * sd * dist_off
			var t0 := -1.0
			for t in range(60, 500, 5):
				if in_lake(off + u * t):
					t0 = t
					break
			if t0 < 0.0:
				continue
			var a := off + u * (t0 + 62.0)
			if absf(a.x) > VIEW_FIT.x - 40.0 or absf(a.y) > VIEW_FIT.y - 40.0 or Defs.COACH_ZONE.grow(40.0).has_point(a):
				continue
			var clear := true
			for t in tiles:
				if a.distance_to(t) < TILE_RADIUS * 2.2:
					clear = false
			for i in lane_count:
				for q in paths[i]:
					if a.distance_to(q) < TILE_RADIUS + 30.0:
						clear = false
					for k in 5:   # the planks stay clear of the trails too
						if (off + u * (t0 - 10.0 + k * 25.0)).distance_to(q) < 52.0 + 26.0 and i > 0:
							clear = false
			if not clear:
				continue
			tiles.append(a)
			dock = [off + u * (t0 - 10.0), off + u * (t0 + 108.0)]
			return true
	return false


var _lanes := []
var _steps := 36
var lane_count := 0          ## real trails; paths past this index are fork routes
var group_count := 0         ## tile groups of 3 neighbours
var tile_group: Array[int] = []   ## group id per tile
## One-way forks. Each: from (lane), to (lane), at (dist on `from` where it forks),
## path (index of the route that takes the fork), pts (connector, for drawing),
## gate (Char has cobbled one here), cross (gate sends spirits down the fork),
## cool (seconds until the gate can be switched again).
var links: Array = []


## How many bare forks (no gate hung yet) a stop's map gets with this seed
## (for the loadout screen).
static func fork_count(stop_id: String, seed_: int) -> int:
	var b = load("res://scripts/game/battle/board.gd").new()
	b.stop = stop_id
	b.layout_seed = seed_
	b._build_layout()
	var n: int = b.links.filter(func(L): return not L["gate"]).size()
	b.free()
	return n


func _lane_angle(i: int, f: float) -> float:
	var L: Array = _lanes[i]
	return L[0] + _offset(L[1], f, L[2], L[3])


func _lane_pos(i: int, f: float) -> Vector2:
	var a := _lane_angle(i, f)
	return Vector2(cos(a), sin(a)) * lerpf(SPAWN_RADIUS, FIRE_RADIUS - 6.0, f)


## Distance along lane i at fraction f (lane points are evenly spaced in f).
func _dist_at(i: int, f: float) -> float:
	var pts := paths[i]
	var kf := f * _steps
	var k := int(kf)
	var d := 0.0
	for j in range(1, k + 1):
		d += pts[j].distance_to(pts[j - 1])
	if k < _steps:
		d += pts[k].distance_to(pts[k + 1]) * (kf - k)
	return d


## 1-3 one-way forks. Each cuts across the gap between two neighbouring
## trails (or spiral arms), through the clear ring between the tile rows.
func _build_forks(r: RandomNumberGenerator) -> void:
	if stop == "lake":
		_build_lake_branches(r)
		return
	if stop == "town":
		_build_alleys(r)
		return
	var n := lane_count
	var want := r.randi_range(Defs.FORKS_MIN, Defs.FORKS_MAX)
	var order := range(n - 1 if stop == "cliff" else n)   # no gap across the drop
	for i in range(order.size() - 1, 0, -1):   # shuffle which gaps / arms get forks
		var j := r.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	for g in order:
		if links.size() >= want:
			break
		if stop == "hill":
			var rung := _hill_rung(g, r)
			if not rung.is_empty():
				_add_fork(rung)
			continue
		var a: int = g
		var b: int = (g + 1) % n
		if r.randf() < 0.5:
			var t := a
			a = b
			b = t
		var f1 := _f_at(Defs.FORK_RADIUS)
		var f2 := _f_at(Defs.MERGE_RADIUS)
		var a1 := _lane_angle(a, f1)
		var b2 := _lane_angle(b, f2)
		# Sweep through gap g itself (lane g to lane g+1 runs the positive way).
		var delta := wrapf(b2 - a1, 0.0, TAU) if a == g else -wrapf(a1 - b2, 0.0, TAU)
		var pts := PackedVector2Array()
		for k in 13:
			var t := k / 12.0
			var ang := a1 + delta * t
			pts.append(Vector2(cos(ang), sin(ang)) * lerpf(Defs.FORK_RADIUS, Defs.MERGE_RADIUS, t))
		var fk := [a, b, f1, f2, pts]   # from, to, f_from, f_to, connector
		if not _clear_of_tiles(fk[4]):
			continue
		_add_fork(fk)


## Hill fork: a straight shortcut down the slope, from arm i inward to the
## next arm, so it reads clearly against the curving spirals. Of those that
## clear the tiles, the one whose junction sits most in view wins.
func _hill_rung(i: int, r: RandomNumberGenerator) -> Array:
	var best := []
	var best_len := INF
	var off := r.randf()
	for k in 40:
		var f1 := lerpf(0.0, 0.7, (k + off) / 40.0)
		var p1 := _lane_pos(i, f1)
		var ang := p1.angle()
		var r1 := p1.length()
		var prev := {}
		var rad := r1 - 20.0
		while rad > FIRE_RADIUS + 60.0:
			var fb := _f_at(rad)
			var hit := -1
			for b in lane_count:
				if b == i:
					continue
				var diff := wrapf(_lane_angle(b, fb) - ang, -PI, PI)
				if prev.has(b) and signf(diff) != signf(prev[b]) and absf(diff) < 0.5:
					hit = b
				prev[b] = diff
			if hit >= 0:
				# Prefer the junction most in view (the screen is wider than tall).
				var seg_len := maxf(absf(p1.x) / VIEW_FIT_HILL.x, absf(p1.y) / VIEW_FIT_HILL.y)
				if seg_len < best_len and seg_len < 0.97:
					var pts := PackedVector2Array()
					for j in 9:
						pts.append(Vector2(cos(ang), sin(ang)) * lerpf(r1, rad, j / 8.0))
					if _clear_of_tiles(pts):
						best = [i, hit, f1, fb, pts]
						best_len = seg_len
				break
			rad -= 3.0
	return best


func _clear_of_tiles(pts: PackedVector2Array) -> bool:
	for p in pts:
		if Defs.COACH_ZONE.has_point(p):   # never hidden behind the stagecoach
			return false
		for t in tiles:
			if p.distance_to(t) < TILE_RADIUS + 22.0:
				return false
	return true


## Lake forks: out on the water the crossing splits, and a branch curves off
## to one side and runs on to the fire by itself (drawn as a dashed wake that
## turns from water-blue to trail-brown as it comes ashore).
func _build_lake_branches(r: RandomNumberGenerator) -> void:
	var want := r.randi_range(1, 2)
	var u := Vector2.from_angle(_lanes[0][0])
	var sides := [1.0, -1.0] if r.randf() < 0.5 else [-1.0, 1.0]
	var used_at := []
	for sd in sides:
		if links.size() >= want:
			break
		for attempt in 12:
			var f1 := _f_at(r.randf_range(300.0, 430.0))
			var p0 := _lane_pos(0, f1)
			if not in_lake(p0) or absf(p0.x) > VIEW_FIT.x - 20.0:
				continue
			var too_close := false
			for d in used_at:
				if absf(d - p0.length()) < 70.0:
					too_close = true
			if too_close:
				continue
			var end := Vector2.from_angle(_lanes[0][0] + sd * 0.35) * (FIRE_RADIUS - 6.0)
			var ctrl: Vector2 = p0 * 0.55 + u.orthogonal() * sd * r.randf_range(70.0, 120.0)
			var pts := PackedVector2Array()
			for k in 31:
				var t := k / 30.0
				pts.append(p0.lerp(ctrl, t).lerp(ctrl.lerp(end, t), t))
			if not _clear_of_tiles(pts.slice(0, 27)) or not _clear_of_trails(pts):
				continue
			_add_lake_branch(f1, pts)
			used_at.append(p0.length())
			break


func _clear_of_trails(pts: PackedVector2Array) -> bool:
	for p in pts:
		if p.length() < 140.0:
			continue
		for i in range(1, lane_count):
			for q in paths[i]:
				if p.distance_to(q) < 62.0:
					return false
		if _lane_dist(0, p) < 34.0 and p.distance_to(pts[0]) > 130.0:
			return false
		if not dock.is_empty() and Geometry2D.get_closest_point_to_segment(p, dock[0], dock[1]).distance_to(p) < 70.0:
			return false
	return true


func _lane_dist(i: int, p: Vector2) -> float:
	var best := INF
	var pts := paths[i]
	for k in range(1, pts.size()):
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, pts[k - 1], pts[k]).distance_to(p))
	return best


func _add_lake_branch(f1: float, pts: PackedVector2Array) -> void:
	var route := PackedVector2Array()
	var la := paths[0]
	for k in int(f1 * _steps) + 1:
		route.append(la[k])
	route.append_array(pts)
	paths.append(route)
	var length := 0.0
	for k in range(1, route.size()):
		length += route[k].distance_to(route[k - 1])
	path_lengths.append(length)
	links.append({"from": 0, "to": -1, "at": _dist_at(0, f1), "path": paths.size() - 1,
		"pts": pts, "gate": false, "cross": false, "cool": 0.0, "wake": true})


## The route a spirit takes down the fork: lane `from` up to the fork, the
## connector, then lane `to` on to the fire. It shares the lane's start, so a
## spirit can switch onto it without changing its distance travelled.
func _add_fork(fk: Array) -> void:
	var a: int = fk[0]
	var b: int = fk[1]
	var route := PackedVector2Array()
	var la := paths[a]
	var lb := paths[b]
	var ka := int(fk[2] * _steps)
	for k in ka + 1:
		route.append(la[k])
	route.append_array(fk[4])
	for k in range(int(fk[3] * _steps) + 1, lb.size()):
		route.append(lb[k])
	paths.append(route)
	var length := 0.0
	for k in range(1, route.size()):
		length += route[k].distance_to(route[k - 1])
	path_lengths.append(length)
	links.append({"from": a, "to": b, "at": _dist_at(a, fk[2]), "path": paths.size() - 1,
		"pts": fk[4], "gate": false, "cross": false, "cool": 0.0})


## Town forks: 1-2 alleys cut square across from a street to the next one
## (meeting it at a T, nearer the fire), each with its gate already hung and
## a signpost the spirits stop to read.
func _build_alleys(r: RandomNumberGenerator) -> void:
	var cands := []   # [from, point index, to, index past the merge, merge point]
	for a in lane_count:
		var pa := paths[a]
		for k in range(1, pa.size() - 1):
			var p := pa[k]
			if absf(p.x) > VIEW_FIT.x - 40.0 or absf(p.y) > VIEW_FIT.y - 40.0 or p.length() < 190.0:
				continue
			var along := (pa[k + 1] - pa[k - 1]).normalized()
			for u in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
				if absf(u.dot(along)) < 0.2:   # square off the street, never at a corner
					var hit := _alley_hit(a, p, u)
					if not hit.is_empty():
						cands.append([a, k] + hit)
	var want := r.randi_range(Defs.TOWN_ALLEYS_MIN, Defs.TOWN_ALLEYS_MAX)
	for attempt in 60:
		if links.size() >= want or cands.is_empty():
			break
		var c: Array = cands[r.randi() % cands.size()]
		var p: Vector2 = paths[c[0]][c[1]]
		var ok := true
		for L in links:   # a second alley: well apart, and never crossing the first
			var q: PackedVector2Array = L["pts"]
			if q[0].distance_to(p) < 130.0 or q[q.size() - 1].distance_to(c[4]) < 80.0 \
					or Geometry2D.segment_intersects_segment(p, c[4], q[0], q[q.size() - 1]) != null:
				ok = false
		if ok:
			_add_alley(c, r)


## Where an alley from p (on street a) heading u first meets another street,
## square on: [street, index past the merge, merge point], or [] if it doesn't.
func _alley_hit(a: int, p: Vector2, u: Vector2) -> Array:
	var best := []
	var best_t := 280.0
	for b in lane_count:
		var pb := paths[b]
		for k in range(1, pb.size()):
			var x = Geometry2D.segment_intersects_segment(p + u * 20.0, p + u * 280.0, pb[k - 1], pb[k])
			if x != null and p.distance_to(x) < best_t:
				best_t = p.distance_to(x)
				best = [b, k, x, absf(u.dot((pb[k] - pb[k - 1]).normalized()))]
	if best.is_empty() or best[0] == a or best_t < 70.0 or best[3] > 0.2:
		return []
	var x: Vector2 = best[2]
	if x.length() > p.length() - 30.0 or maxf(absf(x.x), absf(x.y)) < Defs.TOWN_COURT + 20.0:
		return []
	for j in 9:
		if Defs.COACH_ZONE.has_point(p.lerp(x, j / 8.0)):
			return []
	return best.slice(0, 3)


func _add_alley(c: Array, r: RandomNumberGenerator) -> void:
	var a: int = c[0]
	var ka: int = c[1]
	var b: int = c[2]
	var p := paths[a][ka]
	var x: Vector2 = c[4]
	var pts := _resample(PackedVector2Array([p, x]))
	var route := paths[a].slice(0, ka)
	route.append_array(pts)
	route.append_array(paths[b].slice(c[3]))
	paths.append(route)
	var length := 0.0
	for k in range(1, route.size()):
		length += route[k].distance_to(route[k - 1])
	path_lengths.append(length)
	var at := 0.0
	for k in range(1, ka + 1):
		at += paths[a][k].distance_to(paths[a][k - 1])
	links.append({"from": a, "to": b, "at": at, "path": paths.size() - 1,
		"pts": pts, "gate": true, "cross": r.randf() < 0.5, "cool": 0.0, "sign": true})


## Called by a spirit each step: does it hit a fork, and which way does it go?
func route(path_idx: int, d0: float, d1: float) -> int:
	if path_idx >= lane_count:
		return path_idx
	for L in links:
		if L["from"] == path_idx and d0 < L["at"] and d1 >= L["at"]:
			var cross: bool = L["cross"] if L["gate"] else Run.rng.randf() < 0.5
			return L["path"] if cross else path_idx
	return path_idx


## Index of the fork whose junction is near this local point, or -1.
func link_at(local: Vector2) -> int:
	var w := unproj(local)
	for i in links.size():
		if links[i]["pts"][0].distance_to(w) < 60.0:
			return i
	return -1


# ------------------------------------------------------------ cliff art
var _rim: PackedVector2Array = []   ## jagged cliff edge, world points
var _rocks: Array = []              ## [world pos, size, shape seed]
var _ridge: PackedVector2Array = []
var _pines: Array = []              ## [world x, height]
var _rail: Array = []               ## rope railing runs: [post points (world), leaning post]


func _build_cliff_art() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 77
	_rim.clear()
	var x := -1500.0
	while x <= 1500.0:
		var jag := r.randf_range(-9.0, 9.0) + sin(x * 0.013) * 10.0
		_rim.append(Vector2(x, Defs.cliff_edge_y(x) + jag))
		x += 22.0
	_rocks.clear()
	x = -900.0
	while x <= 900.0:
		var y := Defs.cliff_edge_y(x) + r.randf_range(4.0, 26.0)
		_rocks.append([Vector2(x, y), r.randf_range(12.0, 30.0), r.randi()])
		if r.randf() < 0.4:   # a smaller stone tucked beside it
			_rocks.append([Vector2(x + r.randf_range(14.0, 30.0), y + r.randf_range(8.0, 22.0)), r.randf_range(6.0, 12.0), r.randi()])
		x += r.randf_range(38.0, 80.0)
	_ridge.clear()
	_pines.clear()
	x = -900.0
	while x <= 900.0:
		var y := minf(-395.0 + sin(x * 0.006 + 1.3) * 22.0 + sin(x * 0.019) * 18.0, Defs.cliff_edge_y(x) - 110.0)
		_ridge.append(Vector2(x, y))
		if r.randf() < 0.5:
			_pines.append([x + r.randf_range(-10.0, 10.0), r.randf_range(26.0, 52.0)])
		x += 30.0
	_rail.clear()
	for attempt in 40:   # 1-2 runs of railing back from the lip
		if _rail.size() >= 2:
			break
		var x0 := r.randf_range(-VIEW_FIT.x + 20.0, VIEW_FIT.x - 140.0)
		var pts := PackedVector2Array()
		for k in r.randi_range(3, 5):
			var px := x0 + k * 40.0
			pts.append(Vector2(px, Defs.cliff_edge_y(px) + 34.0))
		var ok := pts[pts.size() - 1].x < VIEW_FIT.x - 10.0
		for p in pts:
			if not _scenery_clear(p, 4.0):
				ok = false
		for R in _rail:
			if absf(R[0][0].x - x0) < 260.0:
				ok = false
		if ok:
			_rail.append([pts, r.randi_range(0, pts.size() - 1)])


## Mist drifting in the chasm (live, over the baked cliff).
func _draw_cliff_mist() -> void:
	var s := view_scale
	for k in 9:
		var mx := -700.0 + k * 170.0 + sin(_t * 0.15 + k * 1.7) * 60.0
		var my := Defs.cliff_edge_y(mx) - 80.0 - (k % 3) * 30.0
		var a := 0.08 + 0.04 * sin(_t * 0.4 + k)
		_ellipse_xy(proj(Vector2(mx, my)), 150.0 * s, 26.0 * s, Color(0.55, 0.65, 0.85, a))


## Behind the stagecoach the ground ends at a rocky lip. Past it: a misty
## chasm and, far across, a dark ridge of pines.
func _draw_cliff() -> void:
	if _rim.is_empty():
		_build_cliff_art()
	var s := view_scale
	var far := -3000.0
	# The chasm.
	var void_pts := PackedVector2Array()
	for p in _rim:
		void_pts.append(proj(p))
	void_pts.append(proj(Vector2(_rim[_rim.size() - 1].x, far)))
	void_pts.append(proj(Vector2(_rim[0].x, far)))
	_ci.draw_colored_polygon(void_pts, Color("#070a12"))
	# Far ridge and pines, faintly moonlit.
	var ridge_col := Color("#1a2335")
	var rp := PackedVector2Array()
	for p in _ridge:
		rp.append(proj(p))
	rp.append(proj(Vector2(_ridge[_ridge.size() - 1].x, far)))
	rp.append(proj(Vector2(_ridge[0].x, far)))
	_ci.draw_colored_polygon(rp, ridge_col)
	for pn in _pines:
		var bx: float = pn[0]
		var by := proj(Vector2(bx, minf(-395.0 + sin(bx * 0.006 + 1.3) * 22.0 + sin(bx * 0.019) * 18.0, Defs.cliff_edge_y(bx) - 110.0)))
		var h: float = pn[1] * s * K
		var wdt := h * 0.42
		_ci.draw_colored_polygon(PackedVector2Array([by + Vector2(-wdt, 2), by + Vector2(0, -h), by + Vector2(wdt, 2)]), ridge_col)
	# The rock face dropping away below the lip, fading into the dark.
	for k in 5:
		var band := PackedVector2Array()
		var depth := 70.0 - k * 13.0
		for p in _rim:
			band.append(proj(p))
		for j in range(_rim.size() - 1, -1, -1):
			band.append(proj(_rim[j] + Vector2(0, -depth)))
		var fc := Color("#3a2e28").lerp(Color("#070a12"), 1.0 - k / 4.0)
		_ci.draw_colored_polygon(band, fc)
	for j in range(0, _rim.size(), 2):   # cracks down the face
		var p: Vector2 = _rim[j]
		var lit := light_at(p) * fire_glow
		var drop := 30.0 + float((j * 37) % 30)
		_ci.draw_line(proj(p + Vector2(0, -4)), proj(p + Vector2(((j * 13) % 9) - 4.0, -drop)),
			Color(0, 0, 0, 0.35 + 0.2 * lit), 2.0 * s, true)
	# The lip itself: a lit rim of rock.
	var lip := PackedVector2Array()
	for p in _rim:
		lip.append(proj(p))
	for j in range(_rim.size() - 1, -1, -1):
		lip.append(proj(_rim[j] + Vector2(0, 14.0)))
	_ci.draw_colored_polygon(lip, Color("#2a2523").lerp(Color("#6a5a4c"), light_at(Vector2(0, Defs.CLIFF_EDGE_Y)) * fire_glow))
	for k in range(1, _rim.size()):
		var lit := light_at(_rim[k]) * fire_glow
		_ci.draw_line(proj(_rim[k - 1]), proj(_rim[k]), Color("#3a3230").lerp(Color("#b08a66"), lit), 3.0 * s, true)
	# Boulders along the edge, and an old rope railing where the path nears it.
	for rk in _rocks:
		_boulder(rk[0], rk[1], rk[2], Color("#7e7a76"))
	for R in _rail:
		_draw_rail(R)


## A few weathered posts with a rope sagging between them; one post leans
## out over the drop and the last span hangs loose.
func _draw_rail(R: Array) -> void:
	var s := view_scale
	var pts: PackedVector2Array = R[0]
	var lit := maxf(light_at(pts[0]) * fire_glow, 0.2)
	var wood := Color("#2a1f18").lerp(Color("#7e6450"), lit)
	var rope := Color("#3a3024").lerp(Color("#b09670"), lit)
	var H := 30.0
	var tops := []
	for k in pts.size():
		var lean: float = -0.25 if k == R[1] else 0.03 * (k % 2)
		var b := proj(pts[k])
		_shadow_begin(b)
		_ci.draw_line(b, b + Vector2(lean * H, -H) * s, Color(0, 0, 0, 0.3), 5.0 * s)
		_shadow_end()
		tops.append(_post(pts[k], H, 5.0, wood, lean) + Vector2(0, 3 * s))
	for k in pts.size() - 1:
		var a: Vector2 = tops[k]
		var c: Vector2 = tops[k + 1]
		var sag := 7.0 * s
		if k == pts.size() - 2:   # the last span has come loose
			c = proj(pts[k + 1]) + Vector2(-6, -2) * s
			sag = 3.0 * s
		var line := PackedVector2Array()
		for j in 9:
			var f := j / 8.0
			line.append(a.lerp(c, f) + Vector2(0, sin(f * PI) * sag))
		_ci.draw_polyline(line, rope.darkened(0.3), 2.4 * s, true)
		_ci.draw_polyline(line, Color(rope, 0.6), 1.0 * s, true)


# ------------------------------------------------------------ hill art
var _hill_rocks: Array = []


## Hilltop at night: faint contour lines ring the summit (bunched up on the
## far slope, spread out on the near one), with a few rocks on the slope.
func _draw_hill() -> void:
	var s := view_scale
	if _hill_rocks.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = layout_seed + 31
		for i in 22:
			var a := r.randf() * TAU
			_hill_rocks.append([Vector2(cos(a), sin(a)) * r.randf_range(230.0, 640.0), r.randf_range(6.0, 13.0)])
	var ci := 0
	for rad in [215.0, 290.0, 365.0, 440.0, 515.0, 590.0, 665.0, 740.0]:
		ci += 1
		var line := PackedVector2Array()
		for j in 97:
			var a := TAU * j / 96.0
			var rr: float = rad * (1.0 + 0.04 * sin(3.0 * a + ci * 1.9 + layout_seed % 7) + 0.025 * sin(5.0 * a + ci * 0.7))
			line.append(proj(Vector2(cos(a), sin(a)) * rr))
		var lit := clampf(1.0 - (rad - 140.0) / (LIGHT_RADIUS * 1.4), 0.0, 1.0) * fire_glow
		_ci.draw_polyline(line, Color(0.0, 0.0, 0.0, 0.10), 3.0 * s, true)
		_ci.draw_polyline(line, Color(0.85, 0.62, 0.42, 0.03 + 0.07 * lit), 1.5 * s, true)
	for k in _hill_rocks.size():
		_boulder(_hill_rocks[k][0], _hill_rocks[k][1], layout_seed + k * 613, Color("#7a6a5e"))


# ------------------------------------------------------------ swamp
## Swamp Turnpike: 1-3 murky pools the trails may wade through (no tiles on
## them), 1-3 gnarled dead trees, a grey haze and a few faint drifting orbs.
var pools: Array = []        ## [centre (world), rx, ry, phase]
var _trees: Array = []       ## [world, height, lean, seed]
var _swamp_reeds: Array = [] ## [world, height]
var _orbs: Array = []        ## [phase x, phase y, speed, size]
var _stumps: Array = []      ## [world, radius, height, seed]
var _logs: Array = []        ## fallen, mossy: [end a, end b, radius]


func in_pool(w: Vector2) -> bool:
	for P in pools:
		var d: Vector2 = w - P[0]
		var q := Vector2(d.x / P[1], d.y / P[2])
		if q.length() < _pool_r(P, d.angle()):
			return true
	return false


func _pool_r(P: Array, ang: float) -> float:
	return 1.0 + 0.1 * sin(3.0 * ang + P[3]) + 0.06 * sin(5.0 * ang + P[3] * 1.7)


func _near_pool(w: Vector2, margin: float) -> bool:
	if in_pool(w):
		return true
	for k in 8:
		if in_pool(w + Vector2.from_angle(TAU * k / 8.0) * margin):
			return true
	return false


func pool_point(P: Array, ang: float) -> Vector2:
	return P[0] + Vector2(cos(ang) * P[1], sin(ang) * P[2]) * _pool_r(P, ang)


## The first pool sits across a trail; the rest anywhere clear of the camp.
func _build_pools(r: RandomNumberGenerator) -> void:
	var want := r.randi_range(Defs.SWAMP_POOLS_MIN, Defs.SWAMP_POOLS_MAX)
	for attempt in 60:
		if pools.size() >= want:
			break
		var c: Vector2
		if pools.is_empty():
			var pts: PackedVector2Array = paths[r.randi() % paths.size()]
			c = pts[int(pts.size() * r.randf_range(0.5, 0.68))]
		else:
			c = Vector2(r.randf_range(-VIEW_FIT.x, VIEW_FIT.x) * 0.85, r.randf_range(-VIEW_FIT.y, VIEW_FIT.y) * 0.8)
		var rx := r.randf_range(55.0, 95.0)
		var ry := rx * r.randf_range(0.6, 0.85)
		if c.length() < 210.0 or Defs.COACH_ZONE.grow(rx + 20.0).has_point(c):
			continue
		var ok := true
		for P in pools:
			if c.distance_to(P[0]) < rx + P[1] + 50.0:
				ok = false
		if ok:
			pools.append([c, rx, ry, r.randf() * TAU])


func _build_swamp_art() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 71
	var want := r.randi_range(1, 3)
	for attempt in 200:
		if _trees.size() >= want:
			break
		var w := Vector2(r.randf_range(-VIEW_FIT.x - 30.0, VIEW_FIT.x + 30.0), r.randf_range(-VIEW_FIT.y + 150.0, VIEW_FIT.y - 20.0))
		if w.length() < 190.0 or Defs.COACH_ZONE.grow(60.0).has_point(w) or _near_pool(w, 30.0):
			continue
		var h := r.randf_range(110.0, 160.0)
		var top := w - Vector2(0, h * 1.2 / K)   # the crown, in ground terms
		var ok := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, w, top).length() > 230.0
		for t in tiles:
			if Geometry2D.get_closest_point_to_segment(t, w, top).distance_to(t) < TILE_RADIUS + 50.0:
				ok = false
		for p in paths:
			for q in p:
				if q.distance_to(w) < 55.0:
					ok = false
		for T in _trees:
			if T[0].distance_to(w) < 200.0:
				ok = false
		if ok:
			_trees.append([w, h, r.randf_range(-0.25, 0.25), r.randi()])
	for P in pools:
		for k in 18:
			if r.randf() < 0.4:
				var e := pool_point(P, TAU * k / 18.0)
				if not _near_water_path(e):
					_swamp_reeds.append([e, r.randf_range(12.0, 24.0)])
	for attempt in 80:   # stumps and a fallen log
		if _stumps.size() >= 2 and not _logs.is_empty():
			break
		var w := Vector2(r.randf_range(-VIEW_FIT.x, VIEW_FIT.x), r.randf_range(-VIEW_FIT.y + 40.0, VIEW_FIT.y - 20.0))
		if not _scenery_clear(w, 22.0) or _near_pool(w, 14.0):
			continue
		if _logs.is_empty():
			var u := Vector2.from_angle(r.randf_range(-0.5, 0.5) + (PI if r.randf() < 0.5 else 0.0))
			var b := w + u * r.randf_range(70.0, 100.0)
			if _scenery_clear(b, 14.0) and _scenery_clear((w + b) / 2.0, 14.0) and not _near_pool(b, 10.0):
				_logs.append([w, b, r.randf_range(8.0, 11.0)])
		elif _stumps.size() < 2:
			_stumps.append([w, r.randf_range(13.0, 18.0), r.randf_range(18.0, 28.0), r.randi()])
	for k in Defs.SWAMP_ORBS:
		_orbs.append([r.randf() * TAU, r.randf() * TAU, r.randf_range(0.04, 0.08), r.randf_range(0.8, 1.2)])


func _draw_swamp_ground() -> void:
	if _orbs.is_empty():
		_build_swamp_art()
	var s := view_scale
	for P in pools:
		var bank := PackedVector2Array()
		var water := PackedVector2Array()
		for k in 65:
			var a := TAU * k / 64.0
			bank.append(proj(P[0] + (pool_point(P, a) - P[0]) * 1.08))
			water.append(proj(pool_point(P, a)))
		var lit := light_at(P[0]) * fire_glow
		_ci.draw_colored_polygon(bank, Color("#161812").lerp(Color("#3a3628"), lit * 0.8))
		_ci.draw_colored_polygon(water, Color("#0f1712").lerp(Color("#24302a"), lit * 0.6))
		var inner := PackedVector2Array()
		for k in 65:
			inner.append(proj(P[0] + (pool_point(P, TAU * k / 64.0) - P[0]) * 0.6))
		_ci.draw_colored_polygon(inner, Color(0.02, 0.04, 0.03, 0.35))
		var far := PackedVector2Array()   # the water sits below the bank: its far lip throws a shadow
		for k in range(32, 65):
			far.append(water[k] + Vector2(0, 4.0 * s))
		_ci.draw_polyline(far, Color(0, 0, 0, 0.35), 7.0 * s, true)
		# Scum and a slow bubble.
		for k in 3:
			var a: float = P[3] + k * 1.3
			var c := proj(P[0] + Vector2(cos(a) * P[1] * 0.5, sin(a) * P[2] * 0.45))
			_ellipse_xy(c, (14.0 + 4.0 * k) * s, (5.0 + k) * s * K, Color(0.3, 0.38, 0.24, 0.1 + 0.12 * lit))
		for k in range(1, water.size()):
			_ci.draw_line(water[k - 1], water[k], Color(0.5, 0.56, 0.48, 0.1 + 0.25 * lit), 1.6 * s, true)
	for rd in _swamp_reeds:
		var c := proj(rd[0])
		var h: float = rd[1] * s
		var lit := maxf(light_at(rd[0]) * fire_glow, 0.12)
		var col := Color("#1a1e16").lerp(Color("#5d5c3a"), lit)
		for b in 3:
			var lean := (b - 1.0) * 0.22
			_ci.draw_line(c + Vector2((b - 1) * 2.0 * s, 0), c + Vector2(sin(lean), -cos(lean)) * h * (0.8 + 0.1 * b), col, 1.5 * s, true)


## The moon's glint and a slow bubble on each pool (live, over the baked water).
func _draw_swamp_live() -> void:
	var s := view_scale
	for P in pools:
		var g := proj(P[0] + Vector2(-P[1] * 0.3, -P[2] * 0.35))
		draw_line(g - Vector2(16, 0) * s, g + Vector2(16, 0) * s, Color(MOON_RIM, 0.1 + 0.04 * sin(_t * 1.3 + P[3])), 2.0 * s, true)
		var ph := fmod(_t * 0.3 + P[3], 1.0)
		var bc := proj(P[0] + Vector2(P[1] * 0.2, -P[2] * 0.15))
		_ring(bc, (3.0 + ph * 18.0) * s, (3.0 + ph * 18.0) * s * K, Color(0.6, 0.7, 0.6, 0.16 * (1.0 - ph)), 1.3 * s)


## Dead trees and a grey haze over the ground, under the tiles.
func _draw_swamp_trees() -> void:
	for L in _logs:
		_lying(L[0], L[1], L[2], Color("#141310"), Color("#5a5040"), Color("#9a8460"))
		for k in 3:   # moss along the top
			var c := proj(L[0].lerp(L[1], 0.25 + 0.25 * k)) - Vector2(0, L[2] * 1.8 * view_scale)
			_ellipse_xy(c, 7.0 * view_scale, 2.6 * view_scale, Color("#2a3a1c").lerp(Color("#5a7030"), maxf(light_at(L[0]) * fire_glow, 0.2)))
	for S in _stumps:
		_draw_stump(S)
	for T in _trees:
		_draw_dead_tree(T)
	_ci.draw_rect(Rect2(-2000, -2000, 4000, 4000), Color(0.42, 0.46, 0.44, 0.07))


## A few faint orbs drifting listlessly over the board (just for mood).
func _draw_swamp_orbs() -> void:
	var s := view_scale
	for k in _orbs.size():
		var O: Array = _orbs[k]
		var w := Vector2(sin(_t * O[2] + O[0]) * VIEW_FIT.x * 1.05, cos(_t * O[2] * 0.8 + O[1]) * VIEW_FIT.y * 0.95)
		w += Vector2(sin(_t * 0.37 + k), cos(_t * 0.29 + k * 2.0)) * 30.0
		var c := proj(w) - Vector2(0, (30.0 + sin(_t * 0.5 + k) * 10.0) * s)
		var glow := 0.6 + 0.4 * sin(_t * 0.7 + k * 1.9)
		var sz: float = O[3] * s
		_ci.draw_circle(c, 14.0 * sz, Color(0.7, 0.9, 0.85, 0.035 * glow))
		_ci.draw_circle(c, 7.0 * sz, Color(0.75, 0.95, 0.9, 0.06 * glow))
		_ci.draw_circle(c, 2.4 * sz, Color(0.85, 1.0, 0.95, 0.22 * glow))


## A Mire patch: a dark, wet mud splat across the trail with slow bubbles.
func _draw_mire(m: Dictionary) -> void:
	var s := view_scale
	var r: float = Defs.MIRE[m["level"] - 1]["r"]
	var c := proj(m["world"])
	var lit := maxf(light_at(m["world"]) * fire_glow, 0.2)
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		var rr := r * (1.0 + 0.12 * sin(a * 3.0 + m["world"].x) + 0.08 * sin(a * 5.0))
		pts.append(c + Vector2(cos(a) * rr, sin(a) * rr * K) * s)
	_ci.draw_colored_polygon(pts, Color("#1e150c").lerp(Color("#5a4026"), lit))
	_ellipse_xy(c + Vector2(-r * 0.15, -r * 0.08 * K) * s, r * 0.6 * s, r * 0.6 * K * s, Color("#3a2a18").lerp(Color("#7a5a36"), lit * 0.7))


func _draw_mire_bubbles(m: Dictionary) -> void:
	var s := view_scale
	var r: float = Defs.MIRE[m["level"] - 1]["r"]
	var c := proj(m["world"])
	for k in 3:
		var ph := fmod(_t * 0.5 + k * 0.37 + m["world"].y * 0.01, 1.0)
		var bp := c + Vector2(cos(k * 2.1) * r * 0.45, sin(k * 2.1) * r * 0.45 * K) * s
		_ring(bp, (2.0 + ph * 7.0) * s, (2.0 + ph * 7.0) * K * s, Color(0.75, 0.62, 0.42, 0.35 * (1.0 - ph)), 1.2 * s)


## A gnarled dead tree: a twisted, tapering trunk splitting into crooked bare
## branches, with roots splayed into the mud. Drawn three times from the same
## seed: its shadow laid along the ground, the tree, then a moonlit edge.
func _draw_dead_tree(T: Array) -> void:
	var s := view_scale
	var base := proj(T[0])
	var lit := maxf(light_at(T[0]) * fire_glow, 0.3)
	var bark := Color("#1c1b18").lerp(Color("#6a6052"), lit)
	var r := RandomNumberGenerator.new()
	_ellipse_xy(base + Vector2(4.0 * s, 2.0 * s), 24.0 * s, 7.0 * s, Color(0, 0, 0, 0.35))   # contact
	for mode in 3:
		var col := bark
		if mode == 1:
			col = Color(0, 0, 0, 0.26)
			_shadow_begin(base)
		elif mode == 2:
			col = Color(MOON_RIM, 0.08 + 0.08 * lit)
		r.seed = T[3]
		for k in 4:   # roots
			var a := PI * (0.05 + 0.3 * k) + r.randf_range(-0.1, 0.1)
			var d := Vector2(cos(a) * 26.0, sin(a) * 7.0 - 2.0) * s
			if k >= 2:
				d.x = -d.x
			if mode == 0:
				_ci.draw_line(base, base + d, bark, 7.0 * s, true)
		_branch(r, base, -PI / 2 + T[2], T[1] * s, 18.0 * s, col, 0, [1, 0, 2][mode])
		if mode == 1:
			_shadow_end()


## mode 0 draws the limb, 1 its shadow (no knots, so the overlaps stay even),
## 2 a thin moonlit line down its left side.
func _branch(r: RandomNumberGenerator, from: Vector2, ang: float, length: float, width: float, col: Color, depth: int, mode := 0) -> void:
	var p := from
	var a := ang
	var segs := 4
	for k in segs:   # a crooked limb: a few kinked segments
		a += r.randf_range(-0.35, 0.35)
		var q := p + Vector2.from_angle(a) * length / segs
		var w := lerpf(width, width * 0.55, float(k + 1) / segs)
		if mode == 2:   # just the trunk and the main limbs
			if depth <= 1:
				_ci.draw_line(p + Vector2(-w * 0.3, 0), q + Vector2(-w * 0.3, 0), col, maxf(w * 0.22, 1.0), true)
		else:
			_ci.draw_line(p, q, col, w, true)
			if mode == 0:
				_ci.draw_circle(q, w * 0.5, col)
		if depth < 3 and k >= 1 and r.randf() < 0.55:
			var side := -1.0 if r.randf() < 0.5 else 1.0
			_branch(r, q, a + side * r.randf_range(0.5, 1.0), length * 0.45, w * 0.6, col, depth + 1, mode)
		p = q
	if depth < 3:   # fork at the tip
		_branch(r, p, a - r.randf_range(0.3, 0.6), length * 0.5, width * 0.45, col, depth + 1, mode)
		_branch(r, p, a + r.randf_range(0.3, 0.6), length * 0.45, width * 0.4, col, depth + 1, mode)


## A rotten stump: a short barrel of bark, a pale cut top with rings, a
## jagged lip where it snapped, moss on its shady side.
func _draw_stump(S: Array) -> void:
	var s := view_scale
	var w: Vector2 = S[0]
	var rr: float = S[1] * s
	var h: float = S[2] * s
	var b := proj(w)
	var lit := maxf(light_at(w) * fire_glow, 0.2)
	var bark := Color("#1a1814").lerp(Color("#5e5444"), lit)
	_shadow_begin(b)
	_ci.draw_rect(Rect2(b + Vector2(-rr, -h), Vector2(rr * 2.0, h)), Color(0, 0, 0, 0.28))
	_shadow_end()
	_ellipse_xy(b, rr * 1.15, rr * K * 0.8, Color(0, 0, 0, 0.35))
	_ellipse_xy(b, rr, rr * K * 0.6, bark.darkened(0.3))
	_ci.draw_rect(Rect2(b + Vector2(-rr, -h), Vector2(rr * 2.0, h)), bark.darkened(0.2))
	_ci.draw_rect(Rect2(b + Vector2(-rr, -h), Vector2(rr * 0.6, h)), bark.lerp(MOON_RIM, 0.06))   # lit flank
	for k in 3:   # bark furrows
		var x := lerpf(-rr * 0.6, rr * 0.7, k / 2.0)
		_ci.draw_line(b + Vector2(x, -h + 3 * s), b + Vector2(x + 1.5 * s, 0), Color(0, 0, 0, 0.3), 1.2 * s)
	var top := b - Vector2(0, h)
	_ellipse_xy(top, rr, rr * K * 0.6, Color("#3a3226").lerp(Color("#a8946e"), lit))
	_ring(top, rr * 0.55, rr * K * 0.33, Color(0, 0, 0, 0.25), 1.0 * s)
	_ring(top, rr * 0.25, rr * K * 0.15, Color(0, 0, 0, 0.25), 1.0 * s)
	var r := RandomNumberGenerator.new()
	r.seed = S[3]
	var jag := PackedVector2Array([top + Vector2(rr * 0.1, -rr * K * 0.5)])
	for k in 4:   # the snapped lip at the back
		jag.append(top + Vector2(rr * (0.2 + 0.2 * k), -rr * K * 0.55 - r.randf_range(4.0, 12.0) * s * (1.0 if k % 2 == 0 else 0.4)))
	jag.append(top + Vector2(rr * 0.98, -rr * K * 0.15))
	_ci.draw_colored_polygon(jag, bark.darkened(0.1))
	_ellipse_xy(b + Vector2(rr * 0.5, -h * 0.25), rr * 0.45, h * 0.3, Color("#2a3a1c").lerp(Color("#5a7030"), lit * 0.8))


# ------------------------------------------------------------ forest
## Forest Edge: an old wood fills about half the map, its ragged edge running
## past the camp. Trails on that side wind between the trunks. Pines and a few
## broad oaks, ferns along the edge, glowing mushrooms at the roots, a
## rune-cut standing stone, fireflies, and 1-3 pairs of eyes in the dark.
const FOREST_EDGE := 60.0   ## how far past the fire (world, along the wood's side) its edge runs
var _wood_dir := Vector2.ZERO   ## toward the wood (world, unit)
var _wood_ph := 0.0             ## phase of the edge's wobble
var _woods: Array = []    ## [world, height, kind (0 pine, 1 oak), seed]
var _ferns: Array = []    ## [world, size, seed]
var _shrooms: Array = []  ## [world, caps: [[offset (screen, unscaled), stem, cap width], ...], phase]
var _stone: Array = []    ## [world, height, seed] (empty if none fit)
var _motes: Array = []    ## [phase x, phase y, speed, size]
var _eyes: Array = []     ## [world, height, phase, colour]


## Is world point w in the wood? Its edge wobbles along its length.
func in_wood(w: Vector2) -> bool:
	return w.dot(_wood_dir) > FOREST_EDGE + sin(w.dot(_wood_dir.orthogonal()) * 0.011 + _wood_ph) * 40.0


## Is the trail system clear of w by m (world)?
func _trails_clear(w: Vector2, m: float) -> bool:
	var trails: Array = paths.duplicate()
	for L in links:
		trails.append(L["pts"])
	for p in trails:
		for q in p:
			if q.distance_to(w) < m:
				return false
	return true


func _build_forest_art() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 113
	_wood_dir = Vector2.from_angle(r.randi_range(0, 3) * PI / 2.0 + r.randf_range(-0.3, 0.3))   # creeping in from any edge
	_wood_ph = r.randf() * TAU
	for attempt in 1200:   # trees, clear of the camp, the tiles and the trails
		if _woods.size() >= 40:
			break
		var w := Vector2(r.randf_range(-VIEW_FIT.x - 80.0, VIEW_FIT.x + 80.0), r.randf_range(-VIEW_FIT.y - 40.0, VIEW_FIT.y + 40.0))
		if not in_wood(w) or w.length() < 200.0 or Defs.COACH_ZONE.grow(40.0).has_point(w):
			continue
		var h := r.randf_range(120.0, 185.0)
		var top := w - Vector2(0, h * 1.05 / K)   # the crown, in ground terms
		var ok := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, w, top).length() > 170.0 and _trails_clear(w, 40.0)
		for k in 5:   # the crown keeps off the coach
			if Defs.COACH_ZONE.grow(30.0).has_point(w.lerp(top, k / 4.0)):
				ok = false
		for t in tiles:
			if Geometry2D.get_closest_point_to_segment(t, w, top).distance_to(t) < TILE_RADIUS + 30.0:
				ok = false
		for T in _woods:
			if T[0].distance_to(w) < 50.0:
				ok = false
		if ok:
			_woods.append([w, h, 0 if r.randf() < 0.72 else 1, r.randi()])
	_woods.sort_custom(func(a, b): return a[0].y < b[0].y)   # back to front
	for attempt in 400:   # ferns along the edge
		if _ferns.size() >= 14:
			break
		var w := Vector2(r.randf_range(-VIEW_FIT.x, VIEW_FIT.x), r.randf_range(-VIEW_FIT.y + 40.0, VIEW_FIT.y - 10.0))
		var e := w.dot(_wood_dir) - FOREST_EDGE - sin(w.dot(_wood_dir.orthogonal()) * 0.011 + _wood_ph) * 40.0
		if absf(e) < 30.0 and _scenery_clear(w, 16.0):
			_ferns.append([w, r.randf_range(14.0, 22.0), r.randi()])
	var shade := _wood_rects()
	for attempt in 120:   # glowing mushrooms in front of a few roots, where no tree hides them
		if _shrooms.size() >= 3 or _woods.is_empty():
			break
		var T: Array = _woods[r.randi() % _woods.size()]
		if T[0].y < -VIEW_FIT.y + 90.0 or absf(T[0].x) > VIEW_FIT.x - 30.0:   # its trunk must be in view, or they'd sit in the open
			continue
		var w: Vector2 = T[0] + Vector2(r.randf_range(6.0, 16.0) * (1.0 if r.randf() < 0.5 else -1.0), r.randf_range(10.0, 18.0))
		var c := proj(w)
		var ok := _scenery_clear(w, 10.0) and absf(w.x) < VIEW_FIT.x - 20.0 and absf(w.y) < VIEW_FIT.y - 10.0
		for R in shade:   # a tree in front would hide them; one behind is fine
			if R[0] > c.y and (R[1].grow(4.0).has_point(c - Vector2(0, 8.0 * view_scale)) or R[2].grow(4.0).has_point(c - Vector2(0, 8.0 * view_scale))):
				ok = false
		if ok:
			var caps := []
			for k in r.randi_range(3, 5):
				caps.append([Vector2(r.randf_range(-10.0, 10.0), r.randf_range(-2.0, 3.0)), r.randf_range(4.0, 9.0), r.randf_range(3.0, 5.0)])
			caps.sort_custom(func(x, y): return x[0].y < y[0].y)
			_shrooms.append([w, caps, r.randf() * TAU])
	for attempt in 200:   # the standing stone, just inside the wood
		var w := Vector2(r.randf_range(-VIEW_FIT.x + 40.0, VIEW_FIT.x - 40.0), r.randf_range(-VIEW_FIT.y + 90.0, VIEW_FIT.y - 30.0))
		var ok := in_wood(w) and not in_wood(w - _wood_dir * 70.0) and _scenery_clear(w, 30.0)
		for T in _woods:
			if T[0].distance_to(w) < 50.0:
				ok = false
		if ok:
			_stone = [w, r.randf_range(52.0, 64.0), r.randi()]
			break
	var n_eyes := r.randi_range(1, 3)
	for attempt in 600:   # eyes low in the dark gaps between trunks, never on a tree
		if _eyes.size() >= n_eyes or _woods.is_empty():
			break
		var T: Array = _woods[r.randi() % _woods.size()]
		var w: Vector2 = T[0] + Vector2.from_angle(r.randf() * TAU) * r.randf_range(30.0, 90.0)
		var hgt := r.randf_range(10.0, 22.0)
		var c := proj(w) - Vector2(0, hgt * view_scale)
		var ok := in_wood(w) and light_at(w) < (0.45 if attempt < 300 else 0.65) and absf(w.y) < VIEW_FIT.y - 15.0 and _scenery_clear(w, 24.0)
		for R in shade:
			if R[1].grow(10.0 * view_scale).has_point(c) or R[2].grow(6.0 * view_scale).has_point(c):
				ok = false
		for E in _eyes:
			if E[0].distance_to(w) < 140.0:
				ok = false
		if ok:
			var col := Color("#ffcf5a") if r.randf() < 0.6 else Color("#9df0c8")
			_eyes.append([w, hgt, r.randf() * 20.0, col])
	if Run.autoplay:
		print("  forest: %d trees, %d mushrooms, %d eyes, stone %s" % [_woods.size(), _shrooms.size(), _eyes.size(), not _stone.is_empty()])
	for k in 10:
		_motes.append([r.randf() * TAU, r.randf() * TAU, r.randf_range(0.18, 0.4), r.randf_range(0.8, 1.2)])


## Fills the fan from `hub` across the run of points `rim` (a jagged outline
## the canvas won't triangulate as one polygon), one triangle at a time.
func _fan(hub: Vector2, rim: PackedVector2Array, col: Color) -> void:
	for k in range(1, rim.size()):
		_ci.draw_colored_polygon(PackedVector2Array([hub, rim[k - 1], rim[k]]), col)


## Each tree's screen boxes, for keeping live props off them:
## [base y, trunk box, crown box]. Under the lowest boughs is open.
func _wood_rects() -> Array:
	var out := []
	for T in _woods:
		var b := proj(T[0])
		var h: float = T[1] * view_scale
		var low := h * (0.24 * 0.7 if T[2] == 0 else 0.29) - 10.0 * view_scale   # the crown's lowest edge, above the base
		var tw := (8.0 if T[2] == 0 else 11.0) * view_scale
		out.append([b.y, Rect2(b.x - tw, b.y - h * 0.4, tw * 2.0, h * 0.4), Rect2(b.x - h * 0.42, b.y - h * 1.12, h * 0.84, h * 1.12 - low)])
	return out


## The wood's floor (darker, mossy), leaf litter where the firelight reaches.
func _draw_forest_ground() -> void:
	if _woods.is_empty() and _ferns.is_empty():
		_build_forest_art()
	var s := view_scale
	var u := _wood_dir.orthogonal()
	var edge := PackedVector2Array()
	for k in 41:
		var t := lerpf(-1100.0, 1100.0, k / 40.0)
		var p := u * t
		p += _wood_dir * (FOREST_EDGE + sin(p.dot(u) * 0.011 + _wood_ph) * 40.0)
		edge.append(p)
	for band in 3:   # a soft edge: three steps darker into the wood
		var floor := PackedVector2Array()
		for p in edge:
			floor.append(proj(p + _wood_dir * band * 26.0))
		floor.append(proj(edge[-1] + _wood_dir * 1600.0))
		floor.append(proj(edge[0] + _wood_dir * 1600.0))
		_ci.draw_colored_polygon(floor, Color(0.03, 0.06, 0.03, 0.24))
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 117
	for k in 140:   # leaves and needles
		var w := Vector2(r.randf_range(-VIEW_FIT.x - 40.0, VIEW_FIT.x + 40.0), r.randf_range(-VIEW_FIT.y, VIEW_FIT.y + 20.0))
		var tone := r.randf()
		if not in_wood(w):
			continue
		var lit := light_at(w) * fire_glow
		if lit < 0.06:
			continue
		var col := Color("#6a4a24").lerp(Color("#8a7a34"), tone)
		col.a = 0.55 * lit
		_ellipse_xy(proj(w), r.randf_range(2.0, 4.0) * s, r.randf_range(1.0, 2.0) * s, col)
	for F in _ferns:
		_draw_fern(F)


## A low fern: fronds arching out from the root, lit on the fire's side.
func _draw_fern(F: Array) -> void:
	var s := view_scale
	var c := proj(F[0])
	var sz: float = F[1] * s
	var lit := maxf(light_at(F[0]) * fire_glow, 0.12)
	var r := RandomNumberGenerator.new()
	r.seed = F[2]
	_ellipse_xy(c + Vector2(2.0, 1.0) * s, sz * 0.9, sz * 0.3, Color(0, 0, 0, 0.3))
	var warm_side := -signf(F[0].x)
	for k in 7:
		var a := lerpf(-PI * 0.92, -PI * 0.08, k / 6.0) + r.randf_range(-0.1, 0.1)
		var tip := c + Vector2(cos(a) * sz * 1.2, sin(a) * sz * 0.9)
		var mid := c.lerp(tip, 0.5) + Vector2(0, -sz * 0.25)
		var facing := clampf(cos(a) * warm_side, 0.0, 1.0)
		var col := Color("#0f1a0e").lerp(Color("#4d6a2c"), lit * (0.55 + 0.45 * facing))
		_ci.draw_polyline(PackedVector2Array([c, mid, tip]), col, 2.4 * s, true)
		if k < 3:   # moonlight on the fronds to the upper left
			_ci.draw_line(mid, tip, Color(MOON_RIM, 0.1 + 0.06 * lit), 1.0 * s, true)


## Trees, back to front: every cast shadow first (so none lies over a trunk),
## then each tree; then the standing stone.
func _draw_forest_trees() -> void:
	for T in _woods:
		_draw_tree(T, true)
	if not _stone.is_empty():
		_draw_stone(true)
	for T in _woods:
		_draw_tree(T, false)
	if not _stone.is_empty():
		_draw_stone(false)
	for M in _shrooms:
		_draw_shrooms(M)


## A cluster of glowing mushrooms: pale stems, luminous caps, shaded gills.
func _draw_shrooms(M: Array) -> void:
	var s := view_scale
	var c := proj(M[0])
	_ellipse_xy(c, 20.0 * s, 9.0 * s, Color(0.45, 0.9, 1.0, 0.08))   # the light they cast on the ground
	for C in M[1]:
		var p: Vector2 = c + C[0] * s
		var cap := p - Vector2(0, C[1] * s)
		var cw: float = C[2] * s
		_ellipse_xy(p + Vector2(1.5, 0.5) * s, cw * 0.8, cw * 0.25, Color(0, 0, 0, 0.35))   # contact
		_ci.draw_line(p, cap, Color("#c8d8d0"), 1.6 * s, true)
		_ellipse_xy(cap, cw, cw * 0.55, Color(0.4, 0.88, 0.97))
		_ellipse_xy(cap + Vector2(0, cw * 0.25), cw * 0.85, cw * 0.2, Color(0.1, 0.3, 0.35, 0.6))   # gills in shade
		_ellipse_xy(cap - Vector2(cw * 0.3, cw * 0.2), cw * 0.4, cw * 0.2, Color(0.85, 1.0, 1.0, 0.45))


## A pine (tiers of drooping boughs) or an oak (a cloud of leafy clumps) on a
## short trunk. Form shading: dark needles, the fire-facing flank warmed by
## the camp's light, a cold moonlit rim on the upper left. `shadow` draws only
## its shadow, cast along the ground away from the moon.
func _draw_tree(T: Array, shadow: bool) -> void:
	var s := view_scale
	var w: Vector2 = T[0]
	var base := proj(w)
	var h: float = T[1] * s
	var lit := maxf(light_at(w) * fire_glow, 0.1)
	var warm := -signf(w.x)   # screen side facing the fire
	var r := RandomNumberGenerator.new()
	r.seed = T[3]
	var dark := Color("#0a110c")
	var leaf := Color("#2f4a26") if T[2] == 0 else Color("#3a4f24")
	var fire_tint := Color("#b8743a")
	var bark := Color("#140f0c").lerp(Color("#5a4632"), lit)
	if shadow:
		_shadow_begin(base)
	else:
		_ellipse_xy(base + Vector2(3.0, 1.5) * s, 20.0 * s, 6.0 * s, Color(0, 0, 0, 0.45))   # contact
	var trunk_h := h * (0.24 if T[2] == 0 else 0.4)
	var tw := (6.0 if T[2] == 0 else 9.0) * s
	if shadow:
		_ci.draw_rect(Rect2(base + Vector2(-tw, -trunk_h), Vector2(tw * 2.0, trunk_h)), Color(0, 0, 0, 0.3))
	else:
		_ci.draw_rect(Rect2(base + Vector2(-tw, -trunk_h), Vector2(tw * 2.0, trunk_h)), bark)
		_ci.draw_rect(Rect2(base + Vector2(-tw, -trunk_h), Vector2(tw * 0.6, trunk_h)), bark.lerp(MOON_RIM, 0.1))
		if warm != 0.0:
			_ci.draw_rect(Rect2(base + Vector2(tw * 0.4 * warm - (tw * 0.6 if warm < 0 else 0.0), -trunk_h), Vector2(tw * 0.6, trunk_h)), Color(fire_tint, 0.25 * lit))
		for k in 2:   # roots
			var d := Vector2((k * 2 - 1) * tw * 1.8, tw * 0.3)
			_ci.draw_line(base + Vector2((k * 2 - 1) * tw * 0.6, -2.0 * s), base + d, bark.darkened(0.2), tw * 0.7, true)
	if T[2] == 0:   # pine: five tiers of drooping boughs, wide at the bottom
		var lean := r.randf_range(-0.04, 0.04) * h
		var needle := dark.lerp(leaf, lit * 0.55)
		if shadow:   # one even silhouette, top to the lowest boughs
			var y_low := base.y - trunk_h * 0.7
			var wl := h * 0.34
			_fan(Vector2(base.x + lean, y_low - h * 0.9), PackedVector2Array([Vector2(base.x + wl, y_low + 5.0 * s), Vector2(base.x, y_low + 9.0 * s), Vector2(base.x - wl, y_low + 5.0 * s)]), Color(0, 0, 0, 0.3))
		for i in (0 if shadow else 5):
			var y0 := base.y - trunk_h * 0.7 - h * 0.15 * i
			var wd := h * (0.34 - 0.055 * i) * r.randf_range(0.9, 1.08)
			var th := h * 0.3
			var cx := base.x + lean * i / 4.0 + r.randf_range(-0.015, 0.015) * h
			var apex := Vector2(cx, y0 - th)
			var teeth := PackedVector2Array()   # bough tips and the notches between, right to left
			var n := 7
			for k in n * 2 + 1:
				var f := 1.0 - float(k) / (n * 2)
				var x := cx + wd * (f * 2.0 - 1.0)
				var sag := (1.0 - pow(absf(f * 2.0 - 1.0), 2.0)) * 5.0 * s
				var y := y0 + sag + (r.randf_range(4.0, 9.0) * s if k % 2 == 0 else -r.randf_range(2.0, 5.0) * s)
				teeth.append(Vector2(x, y))
			_fan(apex, teeth, needle)
			var mid := apex.lerp(Vector2(cx, y0), 0.62)
			if warm != 0.0:   # the fire-facing flank, warmest at the bough tips
				var flank := PackedVector2Array()
				for k in teeth.size():
					if (teeth[k].x - cx) * warm > wd * 0.1:
						flank.append(teeth[k])
				_fan(apex, flank, Color(dark.lerp(leaf, lit).lerp(fire_tint, 0.3 * lit), 0.85))
			var crest := PackedVector2Array([apex, apex.lerp(teeth[n * 2], 0.55), mid])   # the moonlit shoulder
			_ci.draw_colored_polygon(crest, Color(leaf.lerp(MOON_RIM, 0.35), 0.16 + 0.12 * lit))
			for k in range(1, n * 2, 4):   # needle strokes down to the tips
				_ci.draw_line(apex.lerp(teeth[k], 0.45), teeth[k].lerp(apex, 0.08), Color(0, 0, 0, 0.22), 1.2 * s)
			_ci.draw_line(apex, teeth[n * 2], Color(MOON_RIM, 0.12 + 0.1 * lit), 1.3 * s, true)
			_ci.draw_polyline(teeth, Color(0, 0, 0, 0.28), 2.0 * s)   # each tier's shadowed underside
	else:   # oak: clumps round a crown, shadowed underneath
		var cc := base - Vector2(0, trunk_h + h * 0.26)
		var clumps := []
		for k in 8:
			var a := TAU * k / 8.0 + r.randf_range(-0.3, 0.3)
			clumps.append([cc + Vector2(cos(a) * h * 0.24, sin(a) * h * 0.17), h * r.randf_range(0.15, 0.2)])
		clumps.append([cc, h * 0.24])
		clumps.sort_custom(func(a, b): return a[0].y < b[0].y)
		for C in clumps:
			if shadow:
				_ci.draw_circle(C[0], C[1], Color(0, 0, 0, 0.3))
				continue
			_ci.draw_circle(C[0], C[1], dark.lerp(leaf, lit * 0.6))
			if warm != 0.0:
				_ci.draw_circle(C[0] + Vector2(C[1] * 0.3 * warm, C[1] * 0.15), C[1] * 0.65, Color(dark.lerp(leaf, lit).lerp(fire_tint, 0.3 * lit), 0.7))
			_ci.draw_circle(C[0] + Vector2(-C[1] * 0.35, -C[1] * 0.35), C[1] * 0.45, Color(MOON_RIM.lerp(leaf, 0.75), 0.18 + 0.12 * lit))
	if shadow:
		_shadow_end()


## A weathered standing stone, a rune cut in its face (lit live).
func _draw_stone(shadow: bool) -> void:
	var s := view_scale
	var w: Vector2 = _stone[0]
	var b := proj(w)
	var h: float = _stone[1] * s
	var hw := 14.0 * s
	var lit := maxf(light_at(w) * fire_glow, 0.15)
	var face := PackedVector2Array([b + Vector2(-hw, 0), b + Vector2(-hw * 0.8, -h * 0.8), b + Vector2(-hw * 0.2, -h), b + Vector2(hw * 0.7, -h * 0.9), b + Vector2(hw, 0)])
	if shadow:
		_shadow_begin(b)
		_ci.draw_colored_polygon(face, Color(0, 0, 0, 0.32))
		_shadow_end()
		return
	_ellipse_xy(b + Vector2(2.0, 1.0) * s, hw * 1.4, hw * 0.45, Color(0, 0, 0, 0.45))
	var side := PackedVector2Array([b + Vector2(hw, 0), b + Vector2(hw * 0.7, -h * 0.9), b + Vector2(hw * 1.35, -h * 0.82), b + Vector2(hw * 1.5, -3.0 * s)])
	var stone := Color("#1a1a1c").lerp(Color("#7a7468"), lit)
	_ci.draw_colored_polygon(side, stone.darkened(0.35))
	_ci.draw_colored_polygon(face, stone)
	_ci.draw_line(face[1], face[2], Color(MOON_RIM, 0.3), 1.5 * s, true)
	_ci.draw_line(face[0], face[1], Color(MOON_RIM, 0.18), 1.5 * s, true)
	_ellipse_xy(b + Vector2(-hw * 0.3, -h * 0.15), hw * 0.6, h * 0.12, Color("#2a3a1c").lerp(Color("#5a7030"), lit * 0.8))   # moss at the foot


## Live: the rune's slow glow, mushroom glow, fireflies and the eyes.
func _draw_forest_live() -> void:
	var s := view_scale
	if not _stone.is_empty():
		var b := proj(_stone[0]) - Vector2(0, _stone[1] * 0.55 * s)
		var g := 0.5 + 0.5 * sin(_t * 0.8)
		var rc := Color(0.55, 0.95, 0.85, 0.25 + 0.35 * g)
		_ci.draw_circle(b, 12.0 * s, Color(0.5, 0.95, 0.85, 0.06 * g))
		_ci.draw_polyline(PackedVector2Array([b + Vector2(-3, -9) * s, b + Vector2(0, 0), b + Vector2(-3, 8) * s]), rc, 1.6 * s, true)
		_ci.draw_line(b + Vector2(0, 0), b + Vector2(4, -4) * s, rc, 1.6 * s, true)
	for M in _shrooms:   # the caps are baked; just their glow breathes
		var g := 0.7 + 0.3 * sin(_t * 1.1 + M[2])
		_ellipse_xy(proj(M[0]) - Vector2(0, 4.0 * s), 18.0 * s, 10.0 * s, Color(0.45, 0.9, 1.0, 0.09 * g))
	for k in _motes.size():
		var M: Array = _motes[k]
		var w := Vector2(sin(_t * M[2] + M[0]) * VIEW_FIT.x, cos(_t * M[2] * 0.7 + M[1]) * VIEW_FIT.y)
		if not in_wood(w):
			continue
		var c := proj(w) - Vector2(0, (24.0 + 10.0 * sin(_t * 0.9 + k)) * s)
		var blink := clampf(sin(_t * 1.7 + k * 2.3) * 1.5 + 0.5, 0.0, 1.0)
		_ci.draw_circle(c, 7.0 * M[3] * s, Color(1.0, 0.9, 0.45, 0.06 * blink))
		_ci.draw_circle(c, 1.8 * M[3] * s, Color(1.0, 0.95, 0.6, 0.7 * blink))
	for E in _eyes:   # they open, look, blink, and now and then slip away
		var cyc := fmod(_t + E[2], 14.0)
		var a := clampf(minf(cyc - 1.0, 9.0 - cyc), 0.0, 1.0)   # gone for ~5 s of every 14
		if a <= 0.0:
			continue
		var open := 0.15 if fmod(cyc, 3.7) < 0.14 else 1.0
		var c := proj(E[0]) - Vector2(0, E[1] * s)
		var col: Color = E[3]
		var look := sin(_t * 0.5 + E[2]) * 1.2 * s
		_ellipse_xy(c, 16.0 * s, 9.0 * s, Color(0, 0, 0, 0.35 * a))   # the dark they peer out of
		for side in [-1.0, 1.0]:
			var p := c + Vector2(side * 6.5 * s + look, 0)
			_ci.draw_circle(p, 8.0 * s, Color(col, 0.1 * a))
			_ellipse_xy(p, 3.6 * s, 2.2 * s * open, Color(col, 0.95 * a))
			_ellipse_xy(p + Vector2(look * 0.4, 0), 1.0 * s, 1.7 * s * open, Color(0, 0, 0, 0.85 * a))


# ------------------------------------------------------------ chapel
## Sunken Chapel: a ruined nave half sunk in the earth. Flagstones, rows of
## broken pews, snapped pillars, candle clusters and shafts of stained-glass
## light falling through a roof that is no longer there.
var _pews: Array = []     ## [centre, width, tilt, broken, seed]
var _pillars: Array = []  ## [world, height, seed]
var _candles: Array = []  ## [world, height, phase]
var _shafts: Array = []   ## [world, rx, phase]
var _rubble: Array = []   ## [world, size, seed, (true: a fallen column drum)]
var _altar: Array = []    ## [world, seed] (empty if none fit)
const GLASS := [Color("#c0392b"), Color("#2e5aa8"), Color("#d9a13a"), Color("#3d8a5a"), Color("#7a3d9a"), Color("#2e5aa8")]


## Is there room for scenery `m` wide at w: clear of the camp, the tiles and
## every trail, and on screen?
func _scenery_clear(w: Vector2, m: float) -> bool:
	if w.length() < 190.0 or Defs.COACH_ZONE.grow(m).has_point(w):
		return false
	if absf(w.x) > VIEW_FIT.x + 60.0 or absf(w.y) > VIEW_FIT.y + 20.0:
		return false
	for t in tiles:
		if t.distance_to(w) < TILE_RADIUS + m:
			return false
	var trails: Array = paths.duplicate()
	for L in links:
		trails.append(L["pts"])
	for p in trails:
		for q in p:
			if q.distance_to(w) < 28.0 + m:
				return false
	return true


func _build_chapel_art() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 83
	# The broken altar first, ideally toward the back of the nave.
	for attempt in 300:
		var far := attempt < 120
		var w := Vector2(r.randf_range(-VIEW_FIT.x * 0.85, VIEW_FIT.x * 0.85),
			r.randf_range(-VIEW_FIT.y + 70.0, -120.0) if far else r.randf_range(-VIEW_FIT.y + 70.0, VIEW_FIT.y - 40.0))
		var m := 40.0 if attempt < 200 else 26.0
		if _scenery_clear(w, m) and _scenery_clear(w + Vector2(56, 0), m * 0.4) and _scenery_clear(w - Vector2(56, 0), m * 0.4):
			_altar = [w, r.randi()]
			break
	# Pews: a few blocks of 2-4 rows facing the same way.
	var blocks := r.randi_range(3, 5)
	for attempt in 120:
		if blocks <= 0:
			break
		var start := Vector2(r.randf_range(-VIEW_FIT.x, VIEW_FIT.x), r.randf_range(-VIEW_FIT.y + 40.0, VIEW_FIT.y - 30.0))
		var wid := r.randf_range(64.0, 92.0)
		var placed := 0
		for j in r.randi_range(2, 4):
			var c := start + Vector2(r.randf_range(-6.0, 6.0), 42.0 * j)
			var broken := 0
			if r.randf() < 0.35:
				broken = r.randi_range(1, 2)
			var half := wid * (0.6 if broken == 1 else 1.0) / 2.0
			var ok := _scenery_clear(c, 16.0) and _scenery_clear(c + Vector2(half, 0), 12.0) and _scenery_clear(c - Vector2(half, 0), 12.0)
			if not _altar.is_empty() and _altar[0].distance_to(c) < wid / 2.0 + 70.0:
				ok = false
			for P in _pews:
				if P[0].distance_to(c) < 36.0 or (absf(P[0].y - c.y) < 34.0 and absf(P[0].x - c.x) < (P[1] + wid) / 2.0 + 10.0):
					ok = false
			if ok:
				_pews.append([c, wid * (0.6 if broken == 1 else 1.0), r.randf_range(-0.35, 0.35) if broken == 1 else r.randf_range(-0.04, 0.04), broken, r.randi()])
				placed += 1
		if placed > 0:
			blocks -= 1
	# Pillars: snapped columns round the edge of the nave.
	var want := r.randi_range(2, 4)
	for attempt in 200:
		if _pillars.size() >= want:
			break
		var w := Vector2(r.randf_range(-VIEW_FIT.x - 20.0, VIEW_FIT.x + 20.0), r.randf_range(-VIEW_FIT.y + 120.0, VIEW_FIT.y - 10.0))
		if not _scenery_clear(w, 26.0):
			continue
		var h := r.randf_range(70.0, 150.0)
		var top := w - Vector2(0, h * 1.1 / K)
		var ok := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, w, top).length() > 230.0
		for t in tiles:
			if Geometry2D.get_closest_point_to_segment(t, w, top).distance_to(t) < TILE_RADIUS + 40.0:
				ok = false
		for P in _pillars:
			if P[0].distance_to(w) < 180.0:
				ok = false
		if not _altar.is_empty() and _altar[0].distance_to(w) < 110.0:
			ok = false
		for P in _pews:
			if P[0].distance_to(w) < P[1] / 2.0 + 30.0:
				ok = false
		if ok:
			_pillars.append([w, h, r.randi()])
			for k in r.randi_range(1, 3):   # fallen drums beside it
				var d := w + Vector2.from_angle(r.randf() * TAU) * r.randf_range(34.0, 60.0)
				if _scenery_clear(d, 10.0):
					_rubble.append([d, r.randf_range(9.0, 13.0), r.randi(), true])   # a fallen drum
	# Candles: little clusters by pew ends and pillar feet.
	var anchors: Array = []
	if not _altar.is_empty():   # always a few at the altar's foot
		anchors.append(_altar[0] + Vector2(-58.0, 16.0))
	for P in _pews:
		anchors.append(P[0] + Vector2((P[1] / 2.0 + 14.0) * (-1.0 if r.randf() < 0.5 else 1.0), 6.0))
	for P in _pillars:
		anchors.append(P[0] + Vector2(r.randf_range(-24.0, 24.0), 18.0))
	if anchors.size() > 1:
		var first = anchors.pop_front()
		anchors.shuffle()
		anchors.push_front(first)
	var clusters := 0
	for a in anchors:
		if clusters >= r.randi_range(3, 5):
			break
		if not _scenery_clear(a, 8.0):
			continue
		clusters += 1
		for k in r.randi_range(2, 4):
			_candles.append([a + Vector2(r.randf_range(-11.0, 11.0), r.randf_range(-5.0, 5.0)), r.randf_range(7.0, 16.0), r.randf() * TAU])
	# Light shafts: 2-3 pools of coloured light on the floor.
	for k in r.randi_range(2, 3):
		for attempt in 30:
			var w := Vector2(r.randf_range(-VIEW_FIT.x * 0.9, VIEW_FIT.x * 0.9), r.randf_range(-VIEW_FIT.y * 0.8, VIEW_FIT.y * 0.85))
			if w.length() < 170.0 or Defs.COACH_ZONE.grow(40.0).has_point(w):
				continue
			var ok := true
			for S in _shafts:
				if S[0].distance_to(w) < 220.0:
					ok = false
			if ok:
				_shafts.append([w, r.randf_range(48.0, 66.0), r.randf() * TAU])
				break
	for k in r.randi_range(4, 7):   # loose rubble
		var w := Vector2(r.randf_range(-VIEW_FIT.x, VIEW_FIT.x), r.randf_range(-VIEW_FIT.y, VIEW_FIT.y))
		if _scenery_clear(w, 8.0):
			_rubble.append([w, r.randf_range(4.0, 8.0), r.randi()])


## Flagstones in staggered rows; the grout shows only where the fire reaches.
func _draw_chapel_floor() -> void:
	if _shafts.is_empty() and _pews.is_empty():
		_build_chapel_art()
	var s := view_scale
	var g := 64.0
	for row in range(-8, 9):
		var y := row * g * 0.8
		for col in range(-10, 10):
			var x := col * g + (g * 0.5 if row % 2 != 0 else 0.0)
			var a := Vector2(x, y)
			var lit := light_at(a + Vector2(g / 2, g * 0.4)) * fire_glow
			if lit < 0.04:
				continue
			var gc := Color(0.04, 0.035, 0.05, 0.5 * lit)
			_ci.draw_line(proj(a), proj(a + Vector2(g, 0)), gc, 1.6 * s)
			_ci.draw_line(proj(a), proj(a + Vector2(0, g * 0.8)), gc, 1.6 * s)
			var h := hash(Vector2i(row, col))
			if h % 7 == 0:   # a cracked flag
				var c := a + Vector2(g * 0.3, g * 0.3)
				_ci.draw_polyline(PackedVector2Array([proj(c), proj(c + Vector2(12, 6)), proj(c + Vector2(18, 20)), proj(c + Vector2(30, 24))]), gc, 1.2 * s)
			elif h % 5 == 0:   # a darker, sunken flag
				var q := PackedVector2Array([proj(a + Vector2(3, 3)), proj(a + Vector2(g - 3, 3)), proj(a + Vector2(g - 3, g * 0.8 - 3)), proj(a + Vector2(3, g * 0.8 - 3))])
				_ci.draw_colored_polygon(q, Color(0, 0, 0, 0.12 * lit))


## Floor light pools, rubble, pews, pillars and candles, back to front.
func _draw_chapel_props() -> void:
	var s := view_scale
	for S in _shafts:
		_draw_glass_pool(S)
	var items: Array = []
	for P in _pews:
		items.append([P[0].y, 0, P])
	for P in _pillars:
		items.append([P[0].y, 1, P])
	for P in _rubble:
		items.append([P[0].y, 2, P])
	for P in _candles:
		items.append([P[0].y, 3, P])
	if not _altar.is_empty():
		items.append([_altar[0].y, 4, _altar])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		match it[1]:
			0: _draw_pew(it[2])
			1: _draw_pillar(it[2])
			2:
				var R: Array = it[2]
				if R.size() > 3:
					var u: Vector2 = Vector2.from_angle(float(R[2] % 628) / 100.0) * R[1] * 1.1
					_lying(R[0] - u, R[0] + u, R[1], Color("#18171c"), Color("#77727e"), Color("#9a95a2"))
				else:
					_boulder(R[0], R[1], R[2], Color("#7a7582"))
			3: _draw_candle(it[2])
			4: _draw_altar(it[2])
	_ci.draw_rect(Rect2(-2000, -2000, 4000, 4000), Color(0.36, 0.38, 0.5, 0.05))


func _draw_glass_pool(S: Array) -> void:
	var s := view_scale
	var c := proj(S[0])
	var rx: float = S[1] * s
	var shim := 0.9
	_ellipse_xy(c, rx * 1.15, rx * 1.15 * K, Color(1.0, 0.95, 0.8, 0.05 * shim))
	var n := GLASS.size()
	for k in n:   # a rose window, cast on the floor
		var a0: float = TAU * k / n + S[2]
		var pts := PackedVector2Array([c])
		for j in 7:
			var a: float = a0 + TAU / n * j / 6.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * rx * K))
		var gc: Color = GLASS[k]
		gc.a = 0.16 * shim
		_ci.draw_colored_polygon(pts, gc)
		_ci.draw_line(c, c + Vector2(cos(a0) * rx, sin(a0) * rx * K), Color(0, 0, 0, 0.18), 1.5 * s)
	_ring(c, rx * 0.35, rx * 0.35 * K, Color(0, 0, 0, 0.16), 1.5 * s)
	_ellipse_xy(c, rx * 0.32, rx * 0.32 * K, Color(1.0, 0.9, 0.6, 0.1 * shim))


## Faint slanting beams over everything, with dust turning in them.
func _draw_chapel_beams() -> void:
	var s := view_scale
	for S in _shafts:
		var c := proj(S[0])
		var rx: float = S[1] * s
		var shim := 0.8 + 0.2 * sin(_t * 0.6 + S[2])
		var up := Vector2(-260.0, -900.0) * s
		var base := Color(1.0, 0.94, 0.82, 0.07 * shim)
		var top := Color(1.0, 0.94, 0.82, 0.0)
		_ci.draw_polygon(PackedVector2Array([c - Vector2(rx, 0), c + Vector2(rx, 0), c + up + Vector2(rx * 0.7, 0), c + up - Vector2(rx * 0.7, 0)]),
			PackedColorArray([base, base, top, top]))
		for k in 6:   # dust motes
			var f := fmod(_t * 0.03 + k * 0.17 + S[2], 1.0)
			var p := c + up * f * 0.6 + Vector2(sin(_t * 0.4 + k * 2.3) * rx * 0.6, 0)
			_ci.draw_circle(p, 1.3 * s, Color(1.0, 0.95, 0.85, 0.3 * sin(f * PI) * shim))


## A pew: a bench with a high back and solid ends. Broken ones are short and
## skewed, or have lost half their back.
func _draw_pew(P: Array) -> void:
	var s := view_scale
	var w: float = P[1]
	var u := Vector2.from_angle(P[2])
	var v := Vector2(-u.y, u.x)
	var lit := maxf(light_at(P[0]) * fire_glow, 0.22)
	var wood := Color("#1a120d").lerp(Color("#6b4a30"), lit)
	var dark := wood.darkened(0.35)
	var seat_h := 10.0 * s
	var back_h := 22.0 * s
	var l: Vector2 = P[0] - u * w / 2.0
	var rr: Vector2 = P[0] + u * w / 2.0
	var d := v * 20.0   # seat depth (toward the viewer)
	var up := Vector2(0, -seat_h)
	var cut := 0.5 if P[3] == 2 else 1.0
	# Cast shadow of the bench and its back, falling right.
	var sh := PackedVector2Array()
	for e in [l, rr, l + d, rr + d]:
		sh.append(proj(e))
		sh.append(proj(e + SHADOW_OFF * 18.0))
	sh.append(proj(l.lerp(rr, cut) + SHADOW_OFF * 32.0))
	sh.append(proj(l + SHADOW_OFF * 32.0))
	_hull_fill(sh, Color(0, 0, 0, 0.32))
	# back panel (far edge), with a capping rail
	var bl := proj(l) + up
	var br := proj(rr) + up
	var bm := bl.lerp(br, cut)
	_prism(PackedVector2Array([bl, bm, bm + Vector2(0, -back_h), bl + Vector2(0, -back_h)]), 3.0 * s, dark.darkened(0.15), wood.lightened(0.1))
	_ci.draw_line(bl + Vector2(0, -back_h - 2.0 * s), bm + Vector2(0, -back_h - 2.0 * s), Color(MOON_RIM, 0.14 + 0.08 * lit), 1.2 * s)
	for k in 3:   # panel grooves
		var f := (k + 1) / 4.0 * cut
		var x := bl.lerp(br, f)
		_ci.draw_line(x + Vector2(0, -2.0 * s), x + Vector2(0, -back_h + 3.0 * s), Color(0, 0, 0, 0.22), 1.1 * s)
	if P[3] == 2:   # a jagged snapped end
		_ci.draw_line(bm, bm + Vector2(-4, -back_h * 0.7) * Vector2(s, 1), dark, 3.0 * s)
	# seat, with its front board
	var seat := PackedVector2Array([proj(l) + up, proj(rr) + up, proj(rr + d) + up, proj(l + d) + up])
	_ci.draw_colored_polygon(PackedVector2Array([proj(l), proj(rr), proj(rr + d), proj(l + d)]), Color(0, 0, 0, 0.3))   # dark under the bench
	_ci.draw_colored_polygon(seat, wood.lightened(0.12).lerp(Color("#c98a4e"), 0.12 * lit))
	_ci.draw_colored_polygon(PackedVector2Array([proj(l + d) + up, proj(rr + d) + up, proj(rr + d) + up * 0.55, proj(l + d) + up * 0.55]), dark)
	_ci.draw_line(proj(l + d) + up, proj(rr + d) + up, wood.lightened(0.18), 1.2 * s)
	# solid bench ends, the far one first
	for e in ([rr, l] if (rr - l).y < 0.0 else [l, rr]):
		var end := PackedVector2Array([proj(e), proj(e + d), proj(e + d) + up, proj(e) + up + Vector2(0, -back_h * (1.0 if e == l or cut == 1.0 else 0.0))])
		_hull_fill(end, dark.darkened(0.15) if e == rr else wood.darkened(0.1))
	_ci.draw_line(proj(l + d), proj(rr + d), Color(0, 0, 0, 0.45), 2.0 * s)   # contact


## A snapped stone column on a square plinth, rounded by its shading (lit on
## the moon side, dark on the far one), with a jagged top and a long shadow.
func _draw_pillar(P: Array) -> void:
	var s := view_scale
	var base := proj(P[0])
	var h: float = P[1] * s
	var r := RandomNumberGenerator.new()
	r.seed = P[2]
	var lit := maxf(light_at(P[0]) * fire_glow, 0.25)
	var stone := Color("#1e1d22").lerp(Color("#7a7582"), lit)
	var shade := stone.darkened(0.35)
	var hw := 14.0 * s
	var top := PackedVector2Array()
	var n := 5
	for k in n + 1:   # jagged break
		top.append(base + Vector2(lerpf(hw, -hw, float(k) / n), -h + r.randf_range(-12.0, 6.0) * s))
	var body := PackedVector2Array([base + Vector2(-hw, -8.0 * s), base + Vector2(hw, -8.0 * s)])
	body.append_array(top)
	_shadow_begin(base)
	_ci.draw_colored_polygon(body, Color(0, 0, 0, 0.3))
	_ci.draw_rect(Rect2(base + Vector2(-hw * 1.5, -10.0 * s), Vector2(hw * 3.0, 10.0 * s)), Color(0, 0, 0, 0.3))
	_shadow_end()
	_prism(PackedVector2Array([base + Vector2(-hw * 1.5, 0), base + Vector2(hw * 1.5, 0), base + Vector2(hw * 1.5, -10.0 * s), base + Vector2(-hw * 1.5, -10.0 * s)]),
		6.0 * s, shade, stone.lightened(0.05))
	_ci.draw_colored_polygon(body, stone)
	var bands := [[-1.0, -0.55, 0.12], [0.15, 0.6, -0.2], [0.6, 1.0, -0.38]]   # x from, x to, brighten
	for B in bands:
		var x0: float = B[0] * hw
		var x1: float = B[1] * hw
		var f0: float = (B[0] + 1.0) / 2.0
		var f1: float = (B[1] + 1.0) / 2.0
		var band := PackedVector2Array([base + Vector2(x0, -8.0 * s), base + Vector2(x1, -8.0 * s),
			top[0].lerp(top[n], 1.0 - f1), top[0].lerp(top[n], 1.0 - f0)])
		band[2].y = maxf(band[2].y, top[int(round((1.0 - f1) * n))].y)
		band[3].y = maxf(band[3].y, top[int(round((1.0 - f0) * n))].y)
		var c: Color = stone.lightened(B[2]).lerp(MOON_RIM, 0.06) if B[2] > 0.0 else stone.darkened(-B[2])
		_hull_fill(band, c)
	for k in 4:   # fluting
		var x := lerpf(-hw * 0.7, hw * 0.5, k / 3.0)
		_ci.draw_line(base + Vector2(x, -10.0 * s), base + Vector2(x, -h + 12.0 * s), Color(0, 0, 0, 0.16), 1.4 * s)
	_ci.draw_polyline(top, stone.lightened(0.15), 1.4 * s)   # the broken face catches the light
	_ci.draw_line(base + Vector2(-hw * 1.5, 0), base + Vector2(hw * 1.5, 0), Color(0, 0, 0, 0.5), 2.5 * s)


## The broken altar: a heavy stone block split by a crack, its right end
## slumped and lower, a torn cloth over the top and chunks on the floor.
func _draw_altar(A: Array) -> void:
	var s := view_scale
	var r := RandomNumberGenerator.new()
	r.seed = A[1]
	var w: Vector2 = A[0]
	var lit := maxf(light_at(w) * fire_glow, 0.42)
	var stone := Color("#232128").lerp(Color("#8a8590"), lit)
	var front := stone.darkened(0.3)
	var side := stone.darkened(0.45)
	var hw := 54.0
	var dep := 24.0
	var H := 36.0 * s
	var c := proj(w)
	_ellipse_xy(c + Vector2(8, 6) * s, 62.0 * s, 16.0 * s, Color(0, 0, 0, 0.35))
	# step / plinth
	var st := PackedVector2Array([proj(w + Vector2(-hw - 10, -dep - 8)), proj(w + Vector2(hw + 10, -dep - 8)), proj(w + Vector2(hw + 10, 10)), proj(w + Vector2(-hw - 10, 10))])
	_ci.draw_colored_polygon(st, side)
	# the split: the left two-thirds stands, the right end has sunk and tipped
	var sx := 8.0   # crack x (world, from centre)
	var cr := [Vector2(sx, 0), Vector2(sx + 6, 0.35), Vector2(sx - 3, 0.65), Vector2(sx + 5, 1.0)]   # x, height fraction
	# left block: front face
	var lf := PackedVector2Array([proj(w + Vector2(-hw, 0)), proj(w + Vector2(-hw, 0)) + Vector2(0, -H)])
	for k in range(cr.size() - 1, -1, -1):
		lf.append(proj(w + Vector2(cr[k].x, 0)) + Vector2(0, -H * cr[k].y))
	_ci.draw_colored_polygon(lf, front)
	# left block: top
	var lt := PackedVector2Array([proj(w + Vector2(-hw, -dep)) + Vector2(0, -H), proj(w + Vector2(sx + 5, -dep)) + Vector2(0, -H),
		proj(w + Vector2(sx + 5, 0)) + Vector2(0, -H), proj(w + Vector2(-hw, 0)) + Vector2(0, -H)])
	_ci.draw_colored_polygon(lt, stone)
	_ci.draw_line(lt[3], lt[2], stone.lightened(0.15), 2.0 * s)
	# right chunk: lower and tilted
	var drop := Vector2(4.0 * s, H * 0.45)
	var rb := PackedVector2Array([proj(w + Vector2(sx + 10, 0)) + Vector2(0, -H * 0.55) + drop * 0.2, proj(w + Vector2(hw, 0)) + Vector2(0, -H) + drop,
		proj(w + Vector2(hw, 0)) + Vector2(2 * s, 0), proj(w + Vector2(sx + 12, 0))])
	_ci.draw_colored_polygon(rb, front.darkened(0.1))
	var rt := PackedVector2Array([rb[0], proj(w + Vector2(sx + 14, -dep)) + Vector2(0, -H * 0.6) + drop * 0.2,
		proj(w + Vector2(hw, -dep)) + Vector2(0, -H) + drop, rb[1]])
	_ci.draw_colored_polygon(rt, stone.darkened(0.08))
	# crack line
	var cl := PackedVector2Array()
	for k in cr.size():
		cl.append(proj(w + Vector2(cr[k].x, 0)) + Vector2(0, -H * cr[k].y))
	_ci.draw_polyline(cl, Color(0, 0, 0, 0.6), 2.2 * s)
	# carved band across the front
	_ci.draw_line(proj(w + Vector2(-hw + 6, 0)) + Vector2(0, -H * 0.5), proj(w + Vector2(sx - 6, 0)) + Vector2(0, -H * 0.5), Color(0, 0, 0, 0.22), 2.0 * s)
	# a torn, faded cloth hanging over the left end
	var cloth := Color("#3a1418").lerp(Color("#8a3a3a"), lit * 0.8)
	var c0 := proj(w + Vector2(-hw + 6, 0)) + Vector2(0, -H)
	var c1 := proj(w + Vector2(-8, 0)) + Vector2(0, -H)
	var torn := PackedVector2Array([c0 + Vector2(0, -2 * s), c1 + Vector2(0, -2 * s), c1 + Vector2(-2 * s, H * 0.45)])
	for k in 5:
		var f := 1.0 - (k + 1) / 6.0
		torn.append(c0.lerp(c1, f) + Vector2(0, H * (0.55 + 0.2 * r.randf())))
	torn.append(c0 + Vector2(0, H * 0.5))
	_ci.draw_colored_polygon(torn, cloth)
	_ci.draw_colored_polygon(PackedVector2Array([c0 + Vector2(0, -2 * s), c1 + Vector2(0, -2 * s), proj(w + Vector2(-8, -dep)) + Vector2(0, -H), proj(w + Vector2(-hw + 6, -dep)) + Vector2(0, -H)]), cloth.lightened(0.05))
	# fallen chunks on the floor
	for k in 3:
		var p := proj(w + Vector2(hw + 14 + k * 11, 10 - k * 9 + r.randf_range(-3, 3)))
		var sz := (8.0 - k * 2.0) * s
		_ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-sz, 0), p + Vector2(-sz * 0.5, -sz * 0.9), p + Vector2(sz * 0.7, -sz * 0.6), p + Vector2(sz, 0)]), front)


## A stub of candle with a small living flame; they light their own patch.
func _draw_candle(C: Array) -> void:
	var s := view_scale
	var c := proj(C[0])
	var h: float = C[1] * s
	_ci.draw_line(c, c + Vector2(0, -h), Color("#cfc4a8").darkened(0.25), 3.4 * s)
	_ci.draw_circle(c + Vector2(0, -h), 1.7 * s, Color("#cfc4a8"))


## A candle's flame and the light it throws (live, over the baked candle).
func _draw_candle_flame(C: Array) -> void:
	var s := view_scale
	var c := proj(C[0])
	var h: float = C[1] * s
	var fl := 0.75 + 0.25 * sin(_t * 9.0 + C[2]) * sin(_t * 5.3 + C[2] * 2.0)
	draw_circle(c + Vector2(0, -h), 22.0 * s * fl, Color(1.0, 0.7, 0.35, 0.05))
	_ellipse_xy(c, 9.0 * s, 4.0 * s, Color(1.0, 0.75, 0.4, 0.12 * fl))
	var tip := c + Vector2(sin(_t * 3.0 + C[2]) * 0.8 * s, -h - 7.0 * s * fl)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-2.2 * s, -h - 1.0 * s), tip, c + Vector2(2.2 * s, -h - 1.0 * s), c + Vector2(0, -h + 1.0 * s)]), Color(1.0, 0.78, 0.35, 0.95))
	draw_circle(c + Vector2(0, -h - 2.5 * s), 1.3 * s, Color(1.0, 0.97, 0.85))


# ------------------------------------------------------------ lake art
# ------------------------------------------------------------ town art
var _houses: Array = []   ## [front-centre base (world), width, depth, wall height, seed]
var _ruins: Array = []    ## broken walls round tiles: [tile, radius, start angle, span, seed]
var _setts: Array = []    ## cobbles on the streets and courtyard: [world, size, shade]
var _town_rubble: Array = []   ## [world, size]
var _street_d := PackedFloat32Array()   ## distance to the nearest street, per STREET_CELL cell (for placing props)
const STREET_CELL := 12.0
const STREET_ORIGIN := Vector2(-560.0, -500.0)
const STREET_GRID := Vector2i(94, 84)


## Stamps each street and alley point's distance into the cells round it.
func _build_street_field() -> void:
	_street_d.resize(STREET_GRID.x * STREET_GRID.y)
	_street_d.fill(INF)
	var trails: Array = paths.slice(0, lane_count)
	for L in links:
		trails.append(L["pts"])
	var reach := 6
	for p in trails:
		for q: Vector2 in p:
			var g := Vector2i(((q - STREET_ORIGIN) / STREET_CELL).floor())
			for gy in range(maxi(0, g.y - reach), mini(STREET_GRID.y, g.y + reach + 1)):
				for gx in range(maxi(0, g.x - reach), mini(STREET_GRID.x, g.x + reach + 1)):
					var k := gy * STREET_GRID.x + gx
					var d := q.distance_to(STREET_ORIGIN + (Vector2(gx, gy) + Vector2(0.5, 0.5)) * STREET_CELL)
					if d < _street_d[k]:
						_street_d[k] = d


## Is this spot clear of streets, tiles (but `own`), the courtyard and the coach?
func _town_clear(w: Vector2, m: float, own := -1) -> bool:
	if maxf(absf(w.x), absf(w.y)) < Defs.TOWN_COURT + m or Defs.COACH_ZONE.grow(m).has_point(w):
		return false
	if absf(w.x) > VIEW_FIT.x + 90.0 or absf(w.y) > VIEW_FIT.y + 30.0:
		return false
	for i in tiles.size():
		if i != own and tiles[i].distance_to(w) < TILE_RADIUS + m:
			return false
	var g := Vector2i(((w - STREET_ORIGIN) / STREET_CELL).floor())
	if g.x >= 0 and g.y >= 0 and g.x < STREET_GRID.x and g.y < STREET_GRID.y \
			and _street_d[g.y * STREET_GRID.x + g.x] < 26.0 + m + STREET_CELL * 0.71:
		return false
	for H in _houses:
		if _house_lot(H).grow(m).has_point(w):
			return false
	return true


## A house's footprint plus the ground its walls and roof hide on screen.
func _house_lot(H: Array) -> Rect2:
	var c: Vector2 = H[0]
	return Rect2(c.x - H[1] / 2.0, c.y - H[5], H[1], H[5])


## 1-2 empty houses, staked out once the streets and alleys are in and
## before the tiles, so the tiles keep clear of them (and of their roofs).
func _place_houses() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 59
	_build_street_field()
	# 1-2 empty houses, ideally set back behind the camp, with nothing hidden behind their roofs.
	var want := r.randi_range(1, 2)
	for attempt in 600:
		if _houses.size() >= want:
			break
		var wid := r.randf_range(96.0, 130.0)
		var dep := r.randf_range(50.0, 66.0)
		var h := r.randf_range(52.0, 70.0)
		var c := Vector2(r.randf_range(-VIEW_FIT.x + wid * 0.4, VIEW_FIT.x - wid * 0.4),
			r.randf_range(-VIEW_FIT.y + 110.0, -40.0) if attempt < 300 else r.randf_range(-VIEW_FIT.y + 110.0, VIEW_FIT.y - 10.0))
		var back := dep + (h + dep * K * 0.5 + 18.0) / K   # how far back its walls and roof reach on screen
		var ok := true
		for gx in 6:
			for gy in 5:
				var q := c + Vector2(lerpf(-wid / 2.0, wid / 2.0, gx / 5.0), -lerpf(0.0, back, gy / 4.0))
				if q.y > -VIEW_FIT.y - 20.0 and not _town_clear(q, 14.0 if gy < 2 else 2.0):
					ok = false
		if ok:
			_houses.append([c, wid, dep, h, r.randi(), back])


func _build_town_art() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 61
	# Broken walls on some tiles' far side from the street; scenery only.
	var order := range(tiles.size())
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	var walls_want := r.randi_range(3, 5)
	for i in order:
		if _ruins.size() >= walls_want:
			break
		var t := tiles[i]
		var near := Vector2.ZERO
		for p in paths.slice(0, lane_count):
			for q in p:
				if near == Vector2.ZERO or q.distance_to(t) < near.distance_to(t):
					near = q
		var span := deg_to_rad(r.randf_range(70.0, 130.0))
		var a0 := (t - near).angle() - span / 2.0
		var rad := TILE_RADIUS + 18.0
		var ok := true
		for k in 9:
			if not _town_clear(t + Vector2.from_angle(a0 + span * k / 8.0) * rad, 10.0, i):
				ok = false
		if ok:
			_ruins.append([t, rad, a0, span, r.randi()])
			for k in r.randi_range(1, 3):   # fallen stones by its broken ends
				var e := t + Vector2.from_angle(a0 + (span + r.randf_range(0.1, 0.4) if k % 2 else -r.randf_range(0.1, 0.4))) * (rad + r.randf_range(-6.0, 10.0))
				if _town_clear(e, 4.0, i):
					_town_rubble.append([e, r.randf_range(3.0, 6.0)])
	for attempt in 40:   # loose rubble about the town
		var e := Vector2(r.randf_range(-VIEW_FIT.x, VIEW_FIT.x), r.randf_range(-VIEW_FIT.y, VIEW_FIT.y))
		if _town_rubble.size() < 14 and _town_clear(e, 8.0):
			_town_rubble.append([e, r.randf_range(3.0, 6.5)])
	# Setts: rows across each street and alley, a staggered grid over the courtyard.
	var trails: Array = paths.slice(0, lane_count)
	for L in links:
		trails.append(L["pts"])
	var court := Defs.TOWN_COURT
	for p: PackedVector2Array in trails:
		for k in range(1, p.size()):
			var a := p[k - 1]
			var dir := (p[k] - a).normalized()
			var t := 0.0
			while t < a.distance_to(p[k]):
				for o in [-14.0, 0.0, 14.0]:
					var q: Vector2 = a + dir * t + dir.orthogonal() * (o + r.randf_range(-2.5, 2.5))
					if maxf(absf(q.x), absf(q.y)) > court and light_at(q) > 0.03:
						_setts.append([q, r.randf_range(4.2, 5.8), r.randf()])
				t += 12.0
	var row := 0
	var y := -court
	while y < court:
		var x := -court + (6.5 if row % 2 else 0.0)
		while x < court:
			_setts.append([Vector2(x, y) + Vector2(r.randf_range(-1.5, 1.5), r.randf_range(-1.5, 1.5)), r.randf_range(4.6, 6.0), r.randf()])
			x += 13.0
		y += 11.0
		row += 1


## The courtyard: a paved square round the camp, its edge set with kerbstones.
func _draw_town_ground() -> void:
	if _setts.is_empty():
		_build_town_art()
	var c := Defs.TOWN_COURT
	var lit := fire_glow
	var sq := PackedVector2Array([proj(Vector2(-c, -c)), proj(Vector2(c, -c)), proj(Vector2(c, c)), proj(Vector2(-c, c))])
	_ci.draw_colored_polygon(sq, Color(Color("#3b342c").lerp(Color("#6a5d4c"), clampf(lit, 0.0, 1.0)), 0.85))
	sq.append(sq[0])
	_ci.draw_polyline(sq, Color(0.08, 0.06, 0.05, 0.5), 5.0 * view_scale)
	_ci.draw_polyline(sq, Color(0.75, 0.68, 0.58, 0.18 * lit), 1.6 * view_scale)


## Setts over the streets and courtyard: a dark joint, a paler rounded top.
func _draw_cobbles() -> void:
	for S in _setts:
		var lit := light_at(S[0]) * fire_glow
		if lit < 0.04:
			continue
		var c := proj(S[0])
		var sz: float = S[1] * view_scale
		_sett(c, sz + 1.2 * view_scale, Color(0.06, 0.05, 0.05, 0.3 * lit), _ci)
		var top := Color("#5e5548").lerp(Color("#a6977f"), S[2] * 0.6 + 0.2)
		_sett(c + Vector2(0, -0.7 * view_scale), sz, top, _ci, 0.26 * lit)


## A little rounded cobble (an 8-sided ellipse, cheap to draw by the hundred).
func _sett(c: Vector2, rx: float, col: Color, ci: Object, alpha := -1.0) -> void:
	if alpha >= 0.0:
		col.a = alpha
	var pts := PackedVector2Array()
	for k in 8:
		var a := TAU * k / 8.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * rx * K))
	ci.draw_colored_polygon(pts, col)


## Houses, broken walls and rubble, back to front.
func _draw_town_props() -> void:
	if _setts.is_empty():
		_build_town_art()
	var s := view_scale
	var items: Array = []
	for H in _houses:
		items.append([H[0].y, 0, H])
	for R in _ruins:
		items.append([R[0].y - R[1] * 0.5, 1, R])
	for R in _town_rubble:
		items.append([R[0].y, 2, R])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		match it[1]:
			0: _draw_house(it[2])
			1: _draw_ruin(it[2])
			2:
				var R: Array = it[2]
				var lit := maxf(light_at(R[0]) * fire_glow, 0.2)
				var c := proj(R[0])
				_ellipse_xy(c + Vector2(2.5, 1.5) * s, R[1] * 1.15 * s, R[1] * 0.55 * s, Color(0, 0, 0, 0.35))
				_ellipse_xy(c, R[1] * s, R[1] * 0.75 * s, Color("#221e1c").lerp(Color("#7c7064"), lit))
				_ellipse_xy(c + Vector2(-0.8, -1.0) * s, R[1] * 0.55 * s, R[1] * 0.35 * s, Color(1, 0.95, 0.85, 0.12 * lit))


## An empty house: a stone plinth and timber-framed walls, the tops leaning
## out a touch as if seen from above the camp (so the side toward the fire
## shows), a sagging roof with a hole torn in it, dark doorway and windows.
## Moonlight from the upper left: shadows fall right; the fire warms the faces toward it.
func _draw_house(H: Array) -> void:
	var s := view_scale
	var c: Vector2 = H[0]
	var wid: float = H[1]
	var dep: float = H[2]
	var h: float = H[3] * s
	var r := RandomNumberGenerator.new()
	r.seed = H[4]
	var lit := maxf(light_at(c) * fire_glow, 0.22)
	var lean := Vector2(clampf(c.x / VIEW_FIT.x, -1.0, 1.0) * 0.16 * h, -h)
	var fl := proj(c + Vector2(-wid / 2.0, 0.0))
	var fr := proj(c + Vector2(wid / 2.0, 0.0))
	var bl := proj(c + Vector2(-wid / 2.0, -dep))
	var br := proj(c + Vector2(wid / 2.0, -dep))
	# Cast shadow (to the right and a little forward), then the contact shadow.
	var off := Vector2(H[3] * 0.55, H[3] * 0.12)
	var foot := [Vector2(-wid / 2.0, 0.0), Vector2(wid / 2.0, 0.0), Vector2(wid / 2.0, -dep), Vector2(-wid / 2.0, -dep)]
	var sh := PackedVector2Array()
	for f in foot:
		sh.append(proj(c + f))
		sh.append(proj(c + f + off))
	sh = Geometry2D.convex_hull(sh)
	sh.remove_at(sh.size() - 1)   # the hull repeats its first point
	_ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.38))
	var warm := 0.3 if c.y < 0.0 else 0.08   # facing the fire, its front catches the glow
	var plaster := Color("#2c2723").lerp(Color("#9c8a72"), lit).lerp(Color("#c98a4e"), warm * lit)
	var timber := Color("#1c140e").lerp(Color("#5a3e28"), lit)
	var stone := Color("#221f1d").lerp(Color("#6f665c"), lit)
	# The side toward the camp.
	var rh := (dep * K * 0.5 + 18.0) * s
	var high := lean * (1.0 + rh / h)   # the ridge leans out further, being higher
	var inner_l := c.x > 0.0
	var a := fl if inner_l else fr
	var b := bl if inner_l else br
	if absf(lean.x) > 1.0:
		var side := plaster.darkened(0.28).lerp(Color("#c98a4e"), 0.12 * lit)
		_ci.draw_colored_polygon(PackedVector2Array([a, b, b + lean, a + lean]), side)
		var ridge_side := a.lerp(b, 0.5) + high
		_ci.draw_colored_polygon(PackedVector2Array([a + lean, b + lean, ridge_side]), side.darkened(0.1))   # gable
		_ci.draw_line(a + lean, b + lean, timber, 2.5 * s)
		_ci.draw_line(b, b + lean, timber, 3.0 * s)
	# Front wall: plinth, plaster, timber frame.
	var F := func(u: float, v: float) -> Vector2: return fl.lerp(fr, u) + lean * v
	_ci.draw_colored_polygon(PackedVector2Array([fl, fr, fr + lean, fl + lean]), plaster)
	_ci.draw_colored_polygon(PackedVector2Array([fl, fr, F.call(1.0, 0.16), F.call(0.0, 0.16)]), stone)
	for k in 7:   # plinth joints
		var u := (k + 0.5) / 7.0
		_ci.draw_line(F.call(u, 0.0), F.call(u, 0.16), Color(0, 0, 0, 0.3), 1.2 * s)
	_ci.draw_line(F.call(0.0, 0.08), F.call(1.0, 0.08), Color(0, 0, 0, 0.25), 1.2 * s)
	_ci.draw_line(fl, fr, Color(0, 0, 0, 0.55), 3.5 * s)   # contact shadow
	for u in [0.0, 0.5, 1.0]:
		_ci.draw_line(F.call(u, 0.16), F.call(u, 1.0), timber, 4.0 * s)
	_ci.draw_line(F.call(0.0, 0.58), F.call(1.0, 0.58), timber, 3.0 * s)
	_ci.draw_line(F.call(0.0, 1.0), F.call(1.0, 1.0), timber, 4.0 * s)
	_ci.draw_line(F.call(0.04, 0.6), F.call(0.46, 0.96), timber, 2.4 * s)   # a brace
	# Doorway (its door hanging off one hinge), and windows, one boarded up.
	var du := r.randf_range(0.6, 0.72)
	var hole := Color("#0b0908")
	_ci.draw_colored_polygon(PackedVector2Array([F.call(du, 0.0), F.call(du + 0.14, 0.0), F.call(du + 0.14, 0.52), F.call(du, 0.52)]), hole)
	var door := timber.lightened(0.15)
	_ci.draw_colored_polygon(PackedVector2Array([F.call(du + 0.14, 0.5), F.call(du + 0.2, 0.44), F.call(du + 0.23, 0.02), F.call(du + 0.16, 0.06)]), door)
	_ci.draw_line(F.call(du + 0.16, 0.2), F.call(du + 0.22, 0.18), Color(0, 0, 0, 0.35), 1.2 * s)
	for k in 2:
		var wu := 0.12 + 0.22 * k
		_ci.draw_colored_polygon(PackedVector2Array([F.call(wu, 0.66), F.call(wu + 0.12, 0.66), F.call(wu + 0.12, 0.88), F.call(wu, 0.88)]), hole)
		_ci.draw_line(F.call(wu, 0.66), F.call(wu + 0.12, 0.66), timber, 2.5 * s)   # sill
		if k == 1 or r.randf() < 0.3:   # boarded across
			_ci.draw_line(F.call(wu - 0.02, 0.84), F.call(wu + 0.14, 0.7), door, 3.0 * s)
			_ci.draw_line(F.call(wu - 0.02, 0.72), F.call(wu + 0.14, 0.86), door.darkened(0.15), 3.0 * s)
		else:   # a cold glint on what glass is left
			_ci.draw_line(F.call(wu + 0.02, 0.86), F.call(wu + 0.05, 0.8), Color(0.75, 0.82, 1.0, 0.22), 1.4 * s)
	var crack := PackedVector2Array([F.call(0.28, 0.58), F.call(0.31, 0.45), F.call(0.27, 0.34), F.call(0.3, 0.2)])
	_ci.draw_polyline(crack, Color(0, 0, 0, 0.35), 1.3 * s)
	# Roof: front slope up to the ridge, one end sagging, a hole with rafters showing.
	var eave_l := fl + lean + Vector2(-8.0, 5.0) * s
	var eave_r := fr + lean + Vector2(8.0, 5.0) * s
	var ridge_l := fl.lerp(bl, 0.5) + high + Vector2(-8.0 * s, 0.0)
	var ridge_r := fr.lerp(br, 0.5) + high + Vector2(8.0 * s, 0.0)
	if r.randf() < 0.5:
		ridge_r.y += rh * 0.35
	else:
		ridge_l.y += rh * 0.35
	var R := func(u: float, t: float) -> Vector2: return eave_l.lerp(eave_r, u).lerp(ridge_l.lerp(ridge_r, u), t)
	var roof := Color("#1f1b1d").lerp(Color("#62555a"), lit)
	_ci.draw_colored_polygon(PackedVector2Array([eave_l, eave_r, ridge_r, ridge_l]), roof)
	for t in [0.22, 0.44, 0.66, 0.86]:   # rows of slates
		_ci.draw_line(R.call(0.0, t), R.call(1.0, t), Color(0, 0, 0, 0.28), 1.3 * s)
	_ci.draw_colored_polygon(PackedVector2Array([R.call(0.0, 0.8), R.call(1.0, 0.8), ridge_r, ridge_l]), Color(0.72, 0.8, 1.0, 0.08))   # moonlit near the ridge
	var hu := r.randf_range(0.22, 0.6)
	var torn := PackedVector2Array()
	for k in 10:
		var ang := TAU * k / 10.0
		var j := r.randf_range(0.7, 1.15)
		torn.append(R.call(hu + cos(ang) * 0.13 * j, 0.52 + sin(ang) * 0.3 * j))
	_ci.draw_colored_polygon(torn, Color("#0a0708"))
	for k in 3:   # bare rafters across the hole
		var ru := hu - 0.08 + 0.08 * k
		_ci.draw_line(R.call(ru, 0.24), R.call(ru + 0.02, 0.8), timber.lightened(0.1), 2.2 * s)
	_ci.draw_line(eave_l, eave_r, timber, 3.0 * s)
	_ci.draw_line(ridge_l, ridge_r, Color(0.78, 0.84, 1.0, 0.3 * lit + 0.1), 1.6 * s)   # rim of moonlight
	# A stone chimney at the sound end of the ridge, its top crumbled.
	var ch := (ridge_l if ridge_r.y > ridge_l.y else ridge_r).lerp(ridge_l.lerp(ridge_r, 0.5), 0.25)
	var cw := 9.0 * s
	_ci.draw_colored_polygon(PackedVector2Array([ch + Vector2(-cw, 6 * s), ch + Vector2(cw, 6 * s), ch + Vector2(cw, -14 * s), ch + Vector2(cw * 0.2, -18 * s), ch + Vector2(-cw, -15 * s)]), stone)
	_ci.draw_colored_polygon(PackedVector2Array([ch + Vector2(cw * 0.3, 6 * s), ch + Vector2(cw, 6 * s), ch + Vector2(cw, -14 * s), ch + Vector2(cw * 0.3, -16 * s)]), stone.darkened(0.3))


## A broken stone wall arcing part-way round a tile: ragged top, a gap knocked
## out of it, the face toward the viewer shaded, joints picked out.
func _draw_ruin(R: Array) -> void:
	var s := view_scale
	var rnd := RandomNumberGenerator.new()
	rnd.seed = R[4]
	var t: Vector2 = R[0]
	var rad: float = R[1]
	var span: float = R[3]
	var n := maxi(4, int(span / 0.15))
	var lit := maxf(light_at(t) * fire_glow, 0.22)
	var stone := Color("#24211f").lerp(Color("#857868"), lit)
	var hs := []
	for k in n + 1:
		var f := float(k) / n
		hs.append((7.0 + 9.0 * sin(f * PI) + rnd.randf_range(-3.0, 3.0)) * s * (0.4 if k == 0 or k == n else 1.0))
	var gap := rnd.randi_range(1, n - 2) if rnd.randf() < 0.6 else -1
	var segs := []
	for k in n:
		if k != gap:
			segs.append(k)
	segs.sort_custom(func(x, y): return sin(R[2] + span * (x + 0.5) / n) < sin(R[2] + span * (y + 0.5) / n))
	for k in segs:
		var a0: float = R[2] + span * k / n
		var a1: float = R[2] + span * (k + 1) / n
		var out := Vector2.from_angle((a0 + a1) / 2.0)
		var th := 4.0 if out.y > 0.0 else -4.0   # thickness toward the viewer
		var p0 := proj(t + Vector2.from_angle(a0) * (rad + th))
		var p1 := proj(t + Vector2.from_angle(a1) * (rad + th))
		var q0 := proj(t + Vector2.from_angle(a0) * (rad - th))
		var q1 := proj(t + Vector2.from_angle(a1) * (rad - th))
		var h0: float = hs[k]
		var h1: float = hs[k + 1]
		_ci.draw_line(p0 + Vector2(5, 2) * s, p1 + Vector2(5, 2) * s, Color(0, 0, 0, 0.3), 6.0 * s)   # cast shadow
		var up0 := Vector2(0, -h0)
		var up1 := Vector2(0, -h1)
		var face := stone.darkened(0.22 if out.x > 0.0 else 0.08)
		if absf(p1.x - p0.x) > 0.5:   # edge-on, the face is just a line
			_ci.draw_colored_polygon(PackedVector2Array([p0, p1, p1 + up1, p0 + up0]), face)
		_ci.draw_line(p0.lerp(p0 + up0, 0.5), p1.lerp(p1 + up1, 0.5), Color(0, 0, 0, 0.25), 1.1 * s)
		_ci.draw_line(p0, p0 + up0, Color(0, 0, 0, 0.22), 1.1 * s)
		_ci.draw_line(p0, p1, Color(0, 0, 0, 0.45), 2.0 * s)   # contact
		var cap := Geometry2D.convex_hull(PackedVector2Array([p0 + up0, p1 + up1, q1 + up1, q0 + up0]))
		cap.remove_at(cap.size() - 1)   # the hull repeats its first point
		if cap.size() >= 3:
			_ci.draw_colored_polygon(cap, stone.lightened(0.12))


## Abandoned Town: a signpost at the alley's mouth, across the street from it,
## one arm pointing on down the street and one down the alley.
func _draw_signpost(L: Dictionary, lit: float) -> void:
	var s := view_scale
	var pts: PackedVector2Array = L["pts"]
	var w := pts[0]
	var u := (pts[1] - pts[0]).normalized()
	var base := proj(w - u * 60.0)
	var wood := Color("#3e2a1c").lerp(Color("#b07a48"), lit)
	var top := base - Vector2(0, 52 * s)
	_ellipse_xy(base + Vector2(10, 3) * s, 17 * s, 5 * s, Color(0, 0, 0, 0.3))   # cast shadow
	_ellipse_xy(base, 5 * s, 2 * s, Color(0, 0, 0, 0.5))                         # contact
	_ci.draw_line(base, top, wood.darkened(0.35), 5 * s, true)
	_ci.draw_line(base + Vector2(-1.4 * s, 0), top + Vector2(-1.4 * s, 0), Color(0.78, 0.84, 1.0, 0.18 * lit + 0.06), 1.2 * s)   # moonlit edge
	_ci.draw_line(top + Vector2(-4 * s, 0), top + Vector2(4 * s, 0), wood.darkened(0.45), 3 * s)
	var c := proj(w)
	var dirs := [proj(path_point(L["from"], L["at"] + 40.0)) - c, proj(pts[2]) - c]
	for j in 2:
		var sx := 1.0 if dirs[j].x >= 0.0 else -1.0
		var y := (-44.0 + 12.0 * j) * s
		var o := base + Vector2(-sx * 5 * s, y)
		var ln := 30.0 * s
		var board := PackedVector2Array([o + Vector2(0, -4.5 * s), o + Vector2(sx * ln, -4.5 * s), o + Vector2(sx * (ln + 7 * s), 0),
			o + Vector2(sx * ln, 4.5 * s), o + Vector2(0, 4.5 * s)])
		_ci.draw_colored_polygon(board, wood.darkened(0.12 * j))
		_ci.draw_line(board[0], board[1], Color(1, 0.92, 0.75, 0.25 * lit), 1.2 * s)   # top edge catching the light
		_ci.draw_line(board[4], board[3], Color(0, 0, 0, 0.35), 1.2 * s)
		_ci.draw_line(o + Vector2(sx * 8 * s, 0), o + Vector2(sx * 22 * s, 0), Color(0.08, 0.05, 0.03, 0.55), 1.4 * s)   # carved letters
		_ci.draw_circle(o + Vector2(sx * 3 * s, 0), 1.1 * s, Color(0.75, 0.7, 0.6, 0.6))   # nail


var _pads: Array = []      ## lily pads: [world, size, has flower]
var _reeds: Array = []     ## reed clumps: [world, height]
var _ripples: Array = []   ## [world, phase]
var _boat: Array = []      ## moored rowboat: [centre (world), heading, seed] (empty if none fit)


func _build_lake_art() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 53
	for k in 64:
		var a := TAU * k / 64.0
		var shore := lake_point(a)
		var by_dock := not dock.is_empty() and Geometry2D.get_closest_point_to_segment(shore, dock[0], dock[1]).distance_to(shore) < 75.0
		if r.randf() < 0.45 and not by_dock:
			_reeds.append([shore + (lake_c - shore).normalized() * r.randf_range(-6.0, 10.0), r.randf_range(16.0, 30.0)])
		if r.randf() < 0.22:
			var w := lake_c + (shore - lake_c) * r.randf_range(0.7, 0.9)
			if not _near_water_path(w):
				_pads.append([w, r.randf_range(9.0, 15.0), r.randf() < 0.3])
	for k in 6:
		var w := lake_c + Vector2(r.randf_range(-0.8, 0.8) * Defs.LAKE_RX, r.randf_range(-0.7, 0.7) * Defs.LAKE_RY)
		if in_lake(w):
			_ripples.append([w, r.randf()])
	for k in 20:   # stones along the waterline, half in the water
		var shore := lake_point(TAU * (k + r.randf_range(-0.3, 0.3)) / 20.0)
		if r.randf() < 0.5 and not _near_water_path(shore) and _scenery_clear(shore + (shore - lake_c).normalized() * 10.0, 4.0):
			_stones.append([shore, r.randf_range(7.0, 15.0), r.randi(), Color("#7c7670")])
	for attempt in 60:   # a rowboat moored a little way out
		var shore := lake_point(r.randf() * TAU)
		var w := shore + (lake_c - shore).normalized() * 46.0
		var u := (lake_c - shore).normalized().orthogonal().rotated(r.randf_range(-0.35, 0.35))
		var ok := absf(w.x) < VIEW_FIT.x + 10.0 and absf(w.y) < VIEW_FIT.y - 20.0
		if attempt < 40 and absf(u.x) < 0.7:   # broadside on reads best
			ok = false
		for q in [w, w + u * 34.0, w - u * 34.0]:
			if not in_lake(q) or _near_water_path(q):
				ok = false
		if ok:
			_boat = [w, u.angle(), r.randi()]
			break


func _near_water_path(w: Vector2) -> bool:
	for p in paths:
		for q in p:
			if q.distance_to(w) < 40.0:
				return true
	return not dock.is_empty() and Geometry2D.get_closest_point_to_segment(w, dock[0], dock[1]).distance_to(w) < 70.0


## A calm lake: dark still water with the moon and the campfire mirrored in
## it, reeds and lily pads round the shore, slow ripples, a little dock, and
## fireflies; spirits drifting over it leave a reflection and a wake.
func _draw_lake() -> void:
	if _reeds.is_empty():
		_build_lake_art()
	var s := view_scale
	var shore := PackedVector2Array()
	for k in 97:
		shore.append(proj(lake_point(TAU * k / 96.0)))
	# Muddy bank, then the water, deepening toward the middle.
	var bank := PackedVector2Array()
	for k in 97:
		var a := TAU * k / 96.0
		bank.append(proj(lake_c + (lake_point(a) - lake_c) * 1.05))
	_ci.draw_colored_polygon(bank, Color("#1c1915").lerp(Color("#3a3024"), light_at(lake_point(PI if lake_side > 0 else 0.0)) * fire_glow * 0.8))
	_ci.draw_colored_polygon(shore, Color("#0c1422"))
	for k in 3:
		var inner := PackedVector2Array()
		for j in 97:
			var a := TAU * j / 96.0
			inner.append(proj(lake_c + (lake_point(a) - lake_c) * (0.82 - k * 0.2)))
		_ci.draw_colored_polygon(inner, Color(0.02, 0.04, 0.08, 0.35))
	# Wet edge of the shore.
	for k in range(1, shore.size()):
		var lit := light_at(lake_point(TAU * k / 96.0)) * fire_glow
		_ci.draw_line(shore[k - 1], shore[k], Color(0.45, 0.5, 0.6, 0.12 + 0.3 * lit), 2.0 * s, true)
	# Lily pads.
	for pd in _pads:
		var c := proj(pd[0])
		var sz: float = pd[1] * s
		var lit := maxf(light_at(pd[0]) * fire_glow, 0.15)
		_ellipse_xy(c, sz, sz * K, Color("#16261a").lerp(Color("#3f6a3a"), lit))
		_ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(sz, -sz * K * 0.35), c + Vector2(sz, sz * K * 0.35)]), Color("#0c1422"))
		if pd[2]:
			_ci.draw_circle(c - Vector2(sz * 0.2, sz * 0.3), sz * 0.3, Color(0.95, 0.85, 0.9, 0.35 + 0.5 * lit))
	# Stones at the water's edge, the rowboat, the dock.
	for S in _stones:
		_boulder(S[0], S[1], S[2], S[3])
	if not _boat.is_empty():
		_draw_boat()
	if not dock.is_empty():
		_draw_dock()
	# Reeds round the shore.
	for rd in _reeds:
		var c := proj(rd[0])
		var h: float = rd[1] * s
		var lit := maxf(light_at(rd[0]) * fire_glow, 0.12)
		var col := Color("#1e2418").lerp(Color("#6d6a3a"), lit)
		for b in 4:
			var lean := (b - 1.5) * 0.18
			var tip := c + Vector2(sin(lean), -cos(lean)) * h * (0.75 + 0.1 * b)
			_ci.draw_line(c + Vector2((b - 1.5) * 2.0 * s, 0), tip, col, 1.6 * s, true)
			if b == 1:   # a cattail head
				_ci.draw_line(tip + Vector2(0, h * 0.05), tip + Vector2(0, h * 0.25), Color("#3a2a1c").lerp(Color("#7a5232"), lit), 3.5 * s, true)


## What moves on the lake every frame: the moon and fire on the water, ripples,
## spirits' reflections and wakes, fireflies.
func _draw_lake_live() -> void:
	var s := view_scale
	# Moon on the water: a broken shimmering column.
	var moon := lake_c + Vector2(-lake_side * Defs.LAKE_RX * 0.5, -Defs.LAKE_RY * 0.5)
	for k in 9:
		var w := moon + Vector2(sin(_t * 1.3 + k * 1.7) * 6.0, k * 26.0)
		if not in_lake(w):
			continue
		var half := (34.0 - k * 2.5) * (0.7 + 0.3 * sin(_t * 2.1 + k))
		var c := proj(w)
		_ci.draw_line(c - Vector2(half * s, 0), c + Vector2(half * s, 0), Color(0.75, 0.82, 1.0, 0.16 - k * 0.012), 3.0 * s, true)
	# The campfire's glow mirrored by the near shore.
	var near := lake_point(PI if lake_side > 0 else 0.0)
	for k in 6:
		var w := near + Vector2(lake_side * (24.0 + k * 22.0), sin(_t * 1.7 + k) * 5.0)
		var half := (26.0 - k * 3.0) * (0.75 + 0.25 * sin(_t * 3.0 + k * 2.0))
		var c := proj(w)
		_ci.draw_line(c - Vector2(half * s, 0), c + Vector2(half * s, 0), Color(1.0, 0.6, 0.25, (0.3 - k * 0.045) * fire_glow), 3.0 * s, true)
	# Slow ripples.
	for rp in _ripples:
		var ph := fmod(_t * 0.25 + rp[1], 1.0)
		var c := proj(rp[0])
		_ring(c, (6.0 + ph * 40.0) * s, (6.0 + ph * 40.0) * s * K, Color(0.6, 0.72, 0.95, 0.14 * (1.0 - ph)), 1.5 * s)
	# Spirits on the water: a faint reflection and a wake.
	for sp in spirits_ref:
		if not is_instance_valid(sp) or sp.dead or not in_lake(sp.world):
			continue
		var c := proj(sp.world)
		var col: Color = Defs.SPIRITS[sp.kind]["color"]
		var sz: float = 15.0 * sp.size_k * s
		_ellipse_xy(c + Vector2(0, sz * 1.6), sz * 0.8, sz * 0.5, Color(col, 0.16))
		var ph := fmod(_t * 0.9 + sp.dist * 0.01, 1.0)
		_ring(c + Vector2(0, sz * 0.6), sz * (1.0 + ph * 1.4), sz * (1.0 + ph * 1.4) * K, Color(0.7, 0.8, 1.0, 0.22 * (1.0 - ph)), 1.5 * s)
	# Fireflies over the water.
	for k in 10:
		var w := lake_c + Vector2(sin(_t * 0.31 + k * 2.3) * Defs.LAKE_RX * 0.75, cos(_t * 0.23 + k * 1.1) * Defs.LAKE_RY * 0.6)
		var c := proj(w) - Vector2(0, (18.0 + sin(_t + k) * 6.0) * s)
		var glow := 0.5 + 0.5 * sin(_t * 2.3 + k * 1.9)
		_ci.draw_circle(c, 5.0 * s, Color(0.85, 1.0, 0.45, 0.12 * glow))
		_ci.draw_circle(c, 1.8 * s, Color(0.9, 1.0, 0.6, 0.35 + 0.5 * glow))


## A lake branch: a dashed line all the way to the fire, water-blue on the
## lake, warming to the trail's brown over a short stretch once ashore.
func _draw_wake(p: PackedVector2Array) -> void:
	var blue := 1.0
	for k in range(1, p.size()):
		var mid := (p[k] + p[k - 1]) / 2.0
		blue = 1.0 if in_lake(mid) else maxf(0.0, blue - 0.12)
		if k % 2 == 1:
			continue
		var lit := light_at(mid) * fire_glow
		var brown := Color("#3a2a1e").lerp(Color("#a8744a"), clampf(lit, 0.0, 1.0))
		var dc := brown.lerp(Color(0.7, 0.82, 1.0), blue)
		dc.a = lerpf(0.75, 0.3 + 0.25 * lit, blue)
		_ci.draw_line(proj(p[k - 1]), proj(p[k]), Color(dc, dc.a * 0.35), 16.0 * view_scale, true)
		_ci.draw_line(proj(p[k - 1]), proj(p[k]), dc, 7.0 * view_scale, true)


func _draw_dock() -> void:
	var s := view_scale
	var a: Vector2 = dock[0]
	var b: Vector2 = dock[1]
	var u := (b - a).normalized()
	var n := u.orthogonal() * 52.0
	var lit := maxf(light_at((a + b) / 2.0) * fire_glow, 0.15)
	var wood := Color("#3a2618").lerp(Color("#a0703f"), lit)
	# Posts standing in the water.
	for t in [0.35, 0.68, 1.0]:
		for sd in [-1.0, 1.0]:
			var w: Vector2 = a.lerp(b, t) + n * sd * 0.92
			var c := proj(w)
			if in_lake(w):
				_ring(c + Vector2(0, 10 * s), 9 * s, 9 * s * K, Color(0.6, 0.72, 0.95, 0.18), 1.5 * s)
			_ci.draw_line(c, c + Vector2(0, 12 * s), wood.darkened(0.5), 6 * s, true)
	var deck := PackedVector2Array([proj(a + n), proj(b + n), proj(b - n), proj(a - n)])
	var shadow := PackedVector2Array()
	var edge := PackedVector2Array()
	for p in deck:
		shadow.append(p + Vector2(10, 9) * s)
		edge.append(p + Vector2(0, 6 * s))
	_ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.32))   # cast on the water, away from the moon
	_hull_fill(deck + edge, wood.darkened(0.45))           # the deck's thickness
	_ci.draw_colored_polygon(deck, wood)
	var steps := int(a.distance_to(b) / 17.0)
	for k in range(1, steps):
		var w := a + u * k * 17.0
		_ci.draw_line(proj(w + n), proj(w - n), wood.darkened(0.35), 1.5 * s, true)
	_ci.draw_polyline(PackedVector2Array([proj(a + n), proj(b + n), proj(b - n), proj(a - n)]), wood.lightened(0.15), 1.5 * s, true)
	for k in range(1, steps, 3):   # nail heads
		var w := a + u * (k * 17.0 + 8.0)
		for sd in [-0.75, 0.75]:
			_ci.draw_circle(proj(w + n * sd), 1.0 * s, Color(0.1, 0.08, 0.06, 0.6))


## A little rowboat moored off the shore: a clinker hull sitting in the water,
## two thwarts, an oar shipped over the side, and its reflection below.
func _draw_boat() -> void:
	var s := view_scale
	var c: Vector2 = _boat[0]
	var u := Vector2.from_angle(_boat[1])
	var v := u.orthogonal()
	var lit := maxf(light_at(c) * fire_glow, 0.18)
	var wood := Color("#2a1c12").lerp(Color("#8a5e3a"), lit)
	var bob := 0.0
	var L := 34.0
	var B := 12.0
	var up := Vector2(0, -9.0 * s + bob)
	var rim := PackedVector2Array()
	var keel := PackedVector2Array()
	for k in 25:   # around the gunwale: bow at +u, a square transom at -u
		var t := cos(PI * k / 12.0)
		var hw := B * pow(maxf(1.0 - t * t, 0.0), 0.5 if t > 0.0 else 0.25)
		if t < -0.9:
			hw = maxf(hw, B * 0.55)
		var side := 1.0 if k <= 12 else -1.0
		var q := c + u * t * L + v * side * hw
		rim.append(proj(q) + up)
		keel.append(proj(c + u * t * L * 0.85 + v * side * hw * 0.55) + Vector2(0, bob))
	var refl := PackedVector2Array()
	for p in rim:
		refl.append(Vector2(p.x, 2.0 * (proj(c).y + bob) - p.y))
	_hull_fill(refl, Color(0.3, 0.2, 0.12, 0.18))   # reflection
	_ring(proj(c) + Vector2(0, bob), (absf(u.x) * L + B) * s, (absf(u.y) * L + B) * s * K, Color(0.6, 0.72, 0.95, 0.12), 1.4 * s)
	_hull_fill(keel + rim, wood.darkened(0.4))   # the hull
	for k in 2:   # clinker strakes along the near side
		var line := PackedVector2Array()
		for j in range(1, 12):
			line.append(rim[j].lerp(keel[j], 0.35 + 0.3 * k))
		_ci.draw_polyline(line, Color(0, 0, 0, 0.3), 1.1 * s, true)
	var inner := PackedVector2Array()
	var mid := proj(c) + up
	for p in rim:
		inner.append(mid + (p - mid) * 0.84)
	_ci.draw_colored_polygon(rim, wood)
	_ci.draw_colored_polygon(inner, wood.darkened(0.55))
	for t in [-0.35, 0.3]:   # thwarts
		_ci.draw_line(proj(c + u * t * L + v * B * 0.82) + up, proj(c + u * t * L - v * B * 0.82) + up, wood.lightened(0.05), 3.0 * s)
	var rl := PackedVector2Array()   # moonlit gunwale along the far side
	for k in range(12, 25):
		rl.append(rim[k])
	_ci.draw_polyline(rl, Color(MOON_RIM, 0.2 + 0.1 * lit), 1.3 * s, true)
	var oar0 := proj(c - u * L * 0.1) + up   # an oar over the side, blade in the water
	var oar1 := proj(c - u * L * 0.45 + v * (B + 26.0)) + Vector2(0, bob)
	_ci.draw_line(oar0, oar1, wood.lightened(0.1), 2.2 * s, true)
	_ellipse_xy(oar1, 6.0 * s, 2.5 * s, wood)
	_ci.draw_circle(proj(c + u * L * 0.95) + up, 1.6 * s, Color(0.75, 0.7, 0.6, 0.7))   # mooring ring


# ------------------------------------------------------------ scenery
## Shared 2.5D props. The moon hangs to the upper left, so cast shadows fall
## to the right and a little forward; faces turned toward the camp warm up in
## the firelight; edges facing the moon catch a cold rim.
const MOON_DIR := Vector2(-0.6, -0.8)     ## toward the moon, along the ground (world)
const SHADOW_OFF := Vector2(0.55, 0.12)   ## cast shadow per unit of height (world)
const MOON_RIM := Color(0.78, 0.84, 1.0)

var _stones: Array = []   ## boulders: [world, radius, seed, tone]


## Everything drawn until _shadow_end() is laid flat along the ground as the
## shadow of something standing at `base` (screen): x shears away from the
## moon and heights flatten to a short forward smear.
func _shadow_begin(base: Vector2) -> void:
	var a := SHADOW_OFF.x
	var b := SHADOW_OFF.y * K
	_ci.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-a, -b), Vector2(a * base.y, (1.0 + b) * base.y)))


func _shadow_end() -> void:
	_ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Fills the convex hull of pts (skipping slivers, which fail to triangulate).
func _hull_fill(pts: PackedVector2Array, col: Color) -> void:
	var h := Geometry2D.convex_hull(pts)
	if h.size() < 4:
		return
	h.remove_at(h.size() - 1)   # the hull repeats its first point
	var area := 0.0
	for k in h.size():
		area += h[k].cross(h[(k + 1) % h.size()])
	if absf(area) > 2.0:
		_ci.draw_colored_polygon(h, col)


## A flat face pushed back into the scene by `depth` (screen px): the hull of
## the face and its far copy shows as the top and sides, then the face itself.
func _prism(face: PackedVector2Array, depth: float, face_col: Color, top_col: Color) -> void:
	var all := face.duplicate()
	for p in face:
		all.append(p - Vector2(0, depth))
	_hull_fill(all, top_col)
	_ci.draw_colored_polygon(face, face_col)


## A faceted boulder: a ring of ground points and a raised crown, each facet
## shaded by how it faces the moon and the fire. `sz` is its radius (world).
func _boulder(w: Vector2, sz: float, sd: int, tone: Color) -> void:
	var s := view_scale
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var lit := maxf(light_at(w) * fire_glow, 0.12)
	var n := 7
	var h := sz * r.randf_range(0.65, 0.95)
	var rot := r.randf() * TAU
	var shift := Vector2(r.randf_range(-0.15, 0.15), r.randf_range(-0.1, 0.1)) * sz
	var g := PackedVector2Array()
	var top := PackedVector2Array()
	for k in n:
		var d := Vector2.from_angle(rot + TAU * (k + r.randf_range(-0.2, 0.2)) / n) * sz * r.randf_range(0.82, 1.1)
		g.append(w + d)
		top.append(proj(w + shift + d * r.randf_range(0.42, 0.58)) - Vector2(0, h * s))
	var sh := PackedVector2Array()
	for p in g:
		sh.append(proj(p))
		sh.append(proj(p + SHADOW_OFF * h * 1.3))
	_hull_fill(sh, Color(0, 0, 0, 0.32))
	var dark := Color("#141213")
	var to_fire := -w.normalized()
	var order := range(n)
	order.sort_custom(func(a, b): return g[a].y + g[(a + 1) % n].y < g[b].y + g[(b + 1) % n].y)
	for k: int in order:
		var k2 := (k + 1) % n
		var nrm := ((g[k] + g[k2]) / 2.0 - w).normalized()
		var col := dark.lerp(tone, lit * (0.55 + 0.45 * maxf(0.0, nrm.dot(to_fire))))
		col = col.lerp(MOON_RIM, 0.1 * maxf(0.0, nrm.dot(MOON_DIR)))
		_hull_fill(PackedVector2Array([proj(g[k]), proj(g[k2]), top[k2], top[k]]), col)
	_hull_fill(top, dark.lerp(tone, 0.2 + 0.75 * lit).lerp(MOON_RIM, 0.12))
	for k in n:   # moonlit rim along the crown's far-left edges
		var k2 := (k + 1) % n
		var mid := (top[k] + top[k2]) / 2.0 - proj(w + shift) + Vector2(0, h * s)
		if mid.x < 0.0 and mid.y < 0.0:
			_ci.draw_line(top[k], top[k2], Color(MOON_RIM, 0.22), 1.3 * s, true)
	for k in n:   # contact shadow along the front
		var k2 := (k + 1) % n
		if g[k].y > w.y - sz * 0.2 and g[k2].y > w.y - sz * 0.2:
			_ci.draw_line(proj(g[k]), proj(g[k2]), Color(0, 0, 0, 0.45), 2.0 * s, true)


## Boulders scattered where they fit, `want` of them, radius lo..hi.
func _scatter_stones(r: RandomNumberGenerator, want: int, lo: float, hi: float, tone: Color) -> void:
	var placed := 0
	for attempt in 200:
		if placed >= want:
			break
		var w := Vector2(r.randf_range(-VIEW_FIT.x - 20.0, VIEW_FIT.x + 20.0), r.randf_range(-VIEW_FIT.y + 30.0, VIEW_FIT.y))
		var sz := r.randf_range(lo, hi)
		if not _scenery_clear(w, sz + 6.0):
			continue
		var ok := true
		for S in _stones:
			if S[0].distance_to(w) < S[1] + sz + 60.0:
				ok = false
		if ok:
			_stones.append([w, sz, r.randi(), tone])
			placed += 1
			if r.randf() < 0.5:   # a smaller one tucked beside it
				var d := w + Vector2.from_angle(r.randf() * TAU) * (sz + 8.0)
				if _scenery_clear(d, 8.0):
					_stones.append([d, sz * r.randf_range(0.35, 0.5), r.randi(), tone])


## A wooden post standing at w, `h` tall (world): the face, a moonlit edge.
func _post(w: Vector2, h: float, wid: float, wood: Color, lean := 0.0) -> Vector2:
	var s := view_scale
	var b := proj(w)
	var t := b + Vector2(lean * h, -h) * s
	_ci.draw_line(b, t, wood.darkened(0.35), wid * s, true)
	_ci.draw_line(b + Vector2(-wid * 0.3 * s, 0), t + Vector2(-wid * 0.3 * s, 0), Color(MOON_RIM, 0.16), 1.2 * s)
	_ci.draw_line(t + Vector2(-wid * 0.5 * s, 0), t + Vector2(wid * 0.5 * s, 0), wood.lightened(0.1), 1.6 * s)
	return t


## A log or stone drum lying from a to b, `rr` thick (world): a shaded body,
## the cut end toward the viewer showing its rings, and its shadow.
func _lying(a: Vector2, b: Vector2, rr: float, dark: Color, lit_c: Color, cut: Color) -> void:
	var s := view_scale
	var lit := maxf(light_at((a + b) / 2.0) * fire_glow, 0.15)
	var up := Vector2(0, -rr * s)
	var pa := proj(a)
	var pb := proj(b)
	var off := Vector2(rr * 1.2, rr * 0.3)
	_ci.draw_line(proj(a + off), proj(b + off), Color(0, 0, 0, 0.3), rr * 2.2 * s, true)
	var body := dark.lerp(lit_c, lit * 0.8)
	_ci.draw_line(pa + up, pb + up, body.darkened(0.3), rr * 2.0 * s, true)
	_ci.draw_line(pa + up * 1.35, pb + up * 1.35, body, rr * 1.1 * s, true)
	_ci.draw_line(pa + up * 1.75, pb + up * 1.75, Color(MOON_RIM, 0.14 + 0.1 * lit), 1.4 * s, true)
	_ci.draw_line(pa, pb, Color(0, 0, 0, 0.45), 2.0 * s, true)   # contact
	var e := pa if pa.y > pb.y else pb   # the nearer end
	var u := (pb - pa).normalized()
	var rx := maxf(absf(u.y), 0.35) * rr * s
	_ellipse_xy(e + up, rx, rr * s, cut.darkened(0.25).lerp(cut, lit))
	_ring(e + up, rx * 0.55, rr * s * 0.55, Color(0, 0, 0, 0.25), 1.0 * s)


# ------------------------------------------------------------ road art
## Old Road: twin wheel ruts down each trail, milestones at the verge, a
## wayside shrine with a candle in its niche, a run of split-rail fence and
## a few fieldstones.
var _miles: Array = []    ## [world, height, seed]
var _shrine: Array = []   ## [world, seed] (empty if none fit)
var _fences: Array = []   ## [post points (world), broken rail index, seed]


func _build_road_art() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 97
	var verge := func(i: int, d: float, side: float) -> Vector2:
		var p := path_point(i, d)
		var u := (path_point(i, d + 10.0) - p).normalized()
		return p + u.orthogonal() * side
	var inside := func(w: Vector2) -> bool:   # clear of the screen edges and the top bar
		return absf(w.x) < VIEW_FIT.x - 30.0 and w.y > -VIEW_FIT.y + 70.0 and w.y < VIEW_FIT.y - 10.0
	for attempt in 40:   # a milestone beside each of two trails
		if _miles.size() >= 2:
			break
		var i := r.randi() % lane_count
		var w: Vector2 = verge.call(i, path_lengths[i] - r.randf_range(250.0, 420.0), 48.0 * (1.0 if r.randf() < 0.5 else -1.0))
		var ok: bool = _scenery_clear(w, 10.0) and inside.call(w)
		for M in _miles:
			if M[0].distance_to(w) < 200.0:
				ok = false
		if ok:
			_miles.append([w, r.randf_range(30.0, 38.0), r.randi()])
	for attempt in 150:   # the shrine, set back from a trail
		var i := r.randi() % lane_count
		var w: Vector2 = verge.call(i, path_lengths[i] - r.randf_range(230.0, 400.0), 78.0 * (1.0 if r.randf() < 0.5 else -1.0))
		var ok: bool = _scenery_clear(w, 30.0) and _scenery_clear(w + Vector2(0, -30), 24.0) and inside.call(w)
		for M in _miles:
			if M[0].distance_to(w) < 90.0:
				ok = false
		if ok:
			_shrine = [w, r.randi()]
			break
	for attempt in 60:   # a run of fence along a verge
		if not _fences.is_empty():
			break
		var i := r.randi() % lane_count
		var side := 56.0 * (1.0 if r.randf() < 0.5 else -1.0)
		var d0 := path_lengths[i] - r.randf_range(300.0, 520.0)
		var pts := PackedVector2Array()
		for k in r.randi_range(4, 6):
			pts.append(verge.call(i, d0 + k * 34.0, side))
		var ok := true
		for p in pts:
			if not _scenery_clear(p, 4.0) or not inside.call(p) or (not _shrine.is_empty() and p.distance_to(_shrine[0]) < 70.0):
				ok = false
		if ok:
			_fences.append([pts, r.randi_range(0, pts.size() - 2), r.randi()])
	_scatter_stones(r, r.randi_range(2, 4), 14.0, 26.0, Color("#8d7c6a"))


## Two worn ruts down each trail, with a pale crown of packed earth between.
func _draw_ruts() -> void:
	var s := view_scale
	for i in lane_count:
		var p: PackedVector2Array = paths[i]
		for k in range(1, p.size()):
			var mid := (p[k] + p[k - 1]) / 2.0
			var lit := light_at(mid) * fire_glow
			if lit < 0.04 or mid.length() < FIRE_RADIUS + 40.0:
				continue
			var n := (p[k] - p[k - 1]).normalized().orthogonal()
			for side in [-1.0, 1.0]:
				var o: Vector2 = n * side * 11.0
				_ci.draw_line(proj(p[k - 1] + o), proj(p[k] + o), Color(0.1, 0.06, 0.04, 0.32 * lit), 4.0 * s, true)
				_ci.draw_line(proj(p[k - 1] + o + Vector2(0, 3.5)), proj(p[k] + o + Vector2(0, 3.5)), Color(1.0, 0.85, 0.65, 0.07 * lit), 1.4 * s, true)


func _draw_road_props() -> void:
	if _miles.is_empty() and _stones.is_empty() and _fences.is_empty():
		_build_road_art()
	var items: Array = []
	for M in _miles:
		items.append([M[0].y, 0, M])
	if not _shrine.is_empty():
		items.append([_shrine[0].y, 1, _shrine])
	for F in _fences:
		items.append([F[0][0].y, 2, F])
	for S in _stones:
		items.append([S[0].y, 3, S])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		match it[1]:
			0: _draw_milestone(it[2])
			1: _draw_shrine(it[2])
			2: _draw_fence(it[2])
			3: _boulder(it[2][0], it[2][1], it[2][2], it[2][3])


## A milestone: a squat post with a rounded head and a carved mark, its face
## turned to the road, moss at its foot.
func _draw_milestone(M: Array) -> void:
	var s := view_scale
	var w: Vector2 = M[0]
	var h: float = M[1] * s
	var hw := 8.0 * s
	var b := proj(w)
	var lit := maxf(light_at(w) * fire_glow, 0.18)
	var stone := Color("#211e1d").lerp(Color("#8d8070"), lit)
	var face := PackedVector2Array([b + Vector2(-hw, 0), b + Vector2(hw, 0)])
	for k in 9:   # the rounded head
		var a := TAU * k / 16.0
		face.append(b + Vector2(cos(a) * hw, -h + hw - sin(a) * hw))
	_shadow_begin(b)
	_ci.draw_colored_polygon(face, Color(0, 0, 0, 0.32))
	_shadow_end()
	_prism(face, 7.0 * s, stone.darkened(0.15 if w.y > 0.0 else 0.0), stone.lightened(0.12).lerp(MOON_RIM, 0.08))
	var mark := b + Vector2(0, -h * 0.55)
	_ci.draw_line(mark + Vector2(-3.5, -4) * s, mark + Vector2(-3.5, 4) * s, Color(0, 0, 0, 0.45), 1.6 * s)
	_ci.draw_line(mark + Vector2(0, -4) * s, mark + Vector2(3.5, 4) * s, Color(0, 0, 0, 0.45), 1.6 * s)
	_ci.draw_line(mark + Vector2(3.5, 4) * s, mark + Vector2(7, -4) * s, Color(0, 0, 0, 0.45), 1.6 * s)
	_ci.draw_line(b + Vector2(-hw, -1), b + Vector2(-hw, -h + hw), Color(MOON_RIM, 0.2), 1.2 * s)
	_ci.draw_line(b + Vector2(-hw, 0), b + Vector2(hw, 0), Color(0, 0, 0, 0.5), 2.5 * s)
	for k in 3:   # moss round the foot
		_ellipse_xy(b + Vector2((k - 1) * 6.0, 1.0) * s, 5.0 * s, 2.4 * s, Color("#2c3a1a").lerp(Color("#5e7230"), lit))


## A wayside shrine: a stone niche with a little gabled roof on a plinth,
## a candle burning inside and a few offerings at its foot.
## The candle in the shrine's niche, flickering (drawn live over the shrine).
func _draw_shrine_flame(S: Array) -> void:
	var s := view_scale
	var w: Vector2 = S[0]
	var fl := 0.75 + 0.25 * sin(_t * 8.0 + w.x) * sin(_t * 4.7)
	var nc := proj(w) + Vector2(0, -12.0 * s - 26.0 * s * 0.45)
	draw_circle(nc + Vector2(0, 2 * s), 9.0 * s * fl, Color(1.0, 0.7, 0.35, 0.18))
	draw_line(nc + Vector2(0, 8 * s), nc + Vector2(0, 3 * s), Color("#d8ccb0"), 2.4 * s)
	draw_circle(nc + Vector2(sin(_t * 3.0) * 0.4 * s, 1.0 * s - 2.0 * s * fl), 1.6 * s, Color(1.0, 0.85, 0.45))


func _draw_shrine(S: Array) -> void:
	var s := view_scale
	var w: Vector2 = S[0]
	var b := proj(w)
	var lit := maxf(light_at(w) * fire_glow, 0.25)
	var stone := Color("#1f1c1c").lerp(Color("#857a6e"), lit)
	var fl := 0.875   # the flame itself is live: _draw_shrine_flame
	var pw := 22.0 * s
	var ph := 12.0 * s
	var nw := 15.0 * s
	var nh := 26.0 * s
	var plinth := PackedVector2Array([b + Vector2(-pw, 0), b + Vector2(pw, 0), b + Vector2(pw, -ph), b + Vector2(-pw, -ph)])
	var top := b + Vector2(0, -ph)
	var house := PackedVector2Array([top + Vector2(-nw, 0), top + Vector2(nw, 0), top + Vector2(nw, -nh), top + Vector2(0, -nh - 12.0 * s), top + Vector2(-nw, -nh)])
	_shadow_begin(b)
	_ci.draw_colored_polygon(plinth, Color(0, 0, 0, 0.32))
	_ci.draw_colored_polygon(house, Color(0, 0, 0, 0.32))
	_shadow_end()
	_ellipse_xy(b + Vector2(0, 2 * s), 36.0 * s, 10.0 * s, Color(1.0, 0.72, 0.38, 0.08 * fl))   # candlelight on the ground
	_prism(plinth, 14.0 * s, stone.darkened(0.2), stone.lightened(0.05))
	_prism(house, 12.0 * s, stone.darkened(0.08), stone.darkened(0.25).lerp(MOON_RIM, 0.1))
	# roof: a thicker slab overhanging the gable
	var roof_l := PackedVector2Array([top + Vector2(-nw - 4 * s, -nh + 2 * s), top + Vector2(0, -nh - 15.0 * s), top + Vector2(0, -nh - 10.0 * s), top + Vector2(-nw - 4 * s, -nh + 6 * s)])
	var roof_r := PackedVector2Array([top + Vector2(nw + 4 * s, -nh + 2 * s), top + Vector2(0, -nh - 15.0 * s), top + Vector2(0, -nh - 10.0 * s), top + Vector2(nw + 4 * s, -nh + 6 * s)])
	_ci.draw_colored_polygon(roof_l, stone.lightened(0.1).lerp(MOON_RIM, 0.15))
	_ci.draw_colored_polygon(roof_r, stone.darkened(0.3))
	# the niche, lit from inside
	var nc := top + Vector2(0, -nh * 0.45)
	var niche := PackedVector2Array()
	for k in 9:
		var a := PI + PI * k / 8.0
		niche.append(nc + Vector2(cos(a) * 7.0 * s, sin(a) * 7.0 * s))
	niche.append(nc + Vector2(7.0 * s, 9.0 * s))
	niche.append(nc + Vector2(-7.0 * s, 9.0 * s))
	_ci.draw_colored_polygon(niche, Color("#120c08"))
	_ci.draw_line(plinth[0] + Vector2(0, -1), plinth[3], Color(MOON_RIM, 0.18), 1.2 * s)
	_ci.draw_line(house[0] + Vector2(0, -1), house[4], Color(MOON_RIM, 0.18), 1.2 * s)
	_ci.draw_line(plinth[3].lerp(plinth[0], 0.5), plinth[2].lerp(plinth[1], 0.5), Color(0, 0, 0, 0.22), 1.1 * s)   # block joints
	for k in 3:
		var x := -pw + pw * 2.0 * (k + (0.25 if k % 2 == 0 else 0.6)) / 3.0
		_ci.draw_line(b + Vector2(x, -ph * (0.5 if k % 2 == 0 else 0.0)), b + Vector2(x, -ph * (1.0 if k % 2 == 0 else 0.5)), Color(0, 0, 0, 0.22), 1.1 * s)
	for k in 2:   # moss creeping up the corners
		_ellipse_xy(plinth[k] + Vector2((1 - 2 * k) * 3.0, -2.0) * s, 5.0 * s, 3.0 * s, Color("#2c3a1a").lerp(Color("#5e7230"), lit))
	_ci.draw_line(plinth[0], plinth[1], Color(0, 0, 0, 0.5), 2.5 * s)
	for k in 3:   # offerings: a posy and two pebbles
		var o := b + Vector2(-14.0 + k * 13.0, 6.0) * s
		if k == 1:
			_ci.draw_line(o, o + Vector2(-2, -7) * s, Color("#4e6a2e"), 1.2 * s)
			_ci.draw_circle(o + Vector2(-2, -8) * s, 2.2 * s, Color("#c9a0b8").lerp(Color("#f0d8e4"), lit))
		else:
			_ellipse_xy(o, 3.0 * s, 1.8 * s, stone.lightened(0.1))


## A run of split-rail fence along the verge: posts, two rails between each
## pair, one rail fallen into the grass.
func _draw_fence(F: Array) -> void:
	var s := view_scale
	var pts: PackedVector2Array = F[0]
	var lit := maxf(light_at(pts[0]) * fire_glow, 0.2)
	var wood := Color("#2a1d14").lerp(Color("#8a6646"), lit)
	var r := RandomNumberGenerator.new()
	r.seed = F[2]
	var leans := []
	for k in pts.size():
		leans.append(r.randf_range(-0.08, 0.08))
	var H := 26.0
	for pass_ in 2:   # shadows first, then the fence
		var tops := []
		for k in pts.size():
			var b := proj(pts[k])
			var t := b + Vector2(leans[k] * H, -H) * s
			if pass_ == 0:
				_shadow_begin(b)
				_ci.draw_line(b, t, Color(0, 0, 0, 0.28), 4.0 * s)
				_shadow_end()
			else:
				_post(pts[k], H, 4.5, wood, leans[k])
			tops.append(t)
		for k in pts.size() - 1:
			for f in [0.45, 0.85]:
				var a: Vector2 = proj(pts[k]).lerp(tops[k], f)
				var c: Vector2 = proj(pts[k + 1]).lerp(tops[k + 1], f)
				if k == F[1] and f == 0.85:   # fallen: one end in the grass
					c = proj(pts[k + 1]) + Vector2(-4, 2) * s
				if pass_ == 0:
					var ba := proj(pts[k])
					var bc := proj(pts[k + 1])
					var sa := ba + Vector2(SHADOW_OFF.x, SHADOW_OFF.y * K) * (ba.y - a.y)
					var sc := bc + Vector2(SHADOW_OFF.x, SHADOW_OFF.y * K) * (bc.y - c.y)
					_ci.draw_line(sa, sc, Color(0, 0, 0, 0.22), 3.0 * s)
				else:
					_ci.draw_line(a, c, wood.darkened(0.15), 3.4 * s, true)
					_ci.draw_line(a + Vector2(0, -1.2 * s), c + Vector2(0, -1.2 * s), Color(MOON_RIM, 0.12 + 0.06 * lit), 1.0 * s, true)


# ------------------------------------------------------------ hill props
var _cairn: Array = []   ## [world, seed] (empty if none fit)


func _build_hill_props() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed + 37
	_scatter_stones(r, r.randi_range(3, 5), 16.0, 30.0, Color("#8d846e"))
	for attempt in 120:
		var w := Vector2(r.randf_range(-VIEW_FIT_HILL.x, VIEW_FIT_HILL.x) * 0.85, r.randf_range(-VIEW_FIT_HILL.y, VIEW_FIT_HILL.y) * 0.7)
		if _scenery_clear(w, 24.0) and _scenery_clear(w + Vector2(0, -40), 20.0):
			_cairn = [w, r.randi()]
			break


## Hillside props: boulders, and a cairn left by travellers on the summit path.
func _draw_hill_props() -> void:
	if _stones.is_empty() and _cairn.is_empty():
		_build_hill_props()
	var items: Array = []
	for S in _stones:
		items.append([S[0].y, S])
	if not _cairn.is_empty():
		items.append([_cairn[0].y, _cairn])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		var A: Array = it[1]
		if A.size() == 2:
			_draw_cairn(A)
		else:
			_boulder(A[0], A[1], A[2], A[3])


## A cairn: flat stones stacked smaller toward the top, each a thick disc.
func _draw_cairn(C: Array) -> void:
	var s := view_scale
	var w: Vector2 = C[0]
	var r := RandomNumberGenerator.new()
	r.seed = C[1]
	var b := proj(w)
	var lit := maxf(light_at(w) * fire_glow, 0.2)
	var stones := []
	var y := 0.0
	var x := 0.0
	for k in 5:
		var rx := (17.0 - k * 2.8) * r.randf_range(0.9, 1.1) * s
		var th := (7.0 - k * 0.7) * s
		x += r.randf_range(-2.0, 2.0) * s
		stones.append([b + Vector2(x, -y), rx, th])
		y += th + 1.0 * s
	_shadow_begin(b)
	for St in stones:
		_ci.draw_rect(Rect2(St[0] - Vector2(St[1], St[2]), Vector2(St[1] * 2.0, St[2])), Color(0, 0, 0, 0.3))
	_shadow_end()
	for k in stones.size():
		var St: Array = stones[k]
		var c: Vector2 = St[0]
		var rx: float = St[1]
		var th: float = St[2]
		var col := Color("#1c1a18").lerp(Color("#8a8070").darkened(0.08 * k), lit)
		_ellipse_xy(c, rx, rx * K * 0.6, col.darkened(0.35))
		_ci.draw_rect(Rect2(c + Vector2(-rx, -th), Vector2(rx * 2.0, th)), col.darkened(0.35))
		_ellipse_xy(c - Vector2(0, th), rx, rx * K * 0.6, col.lerp(MOON_RIM, 0.08))
		_ci.draw_line(c + Vector2(-rx, -th), c + Vector2(-rx, 0), Color(MOON_RIM, 0.15), 1.2 * s)
	_ci.draw_line(b + Vector2(-16, 0) * s, b + Vector2(16, 0) * s, Color(0, 0, 0, 0.4), 2.0 * s)


# ------------------------------------------------------------ drawing
## The board draws in layers so most of it is drawn once, not every frame:
## `_low` holds the ground (dirt rings, still terrain, trodden patches, trails,
## grass) and `_scene` what stands on it (cliff, lake and swamp terrain, mires,
## props, the tile slabs). Both sit behind the board, keep their drawing between
## frames, and are redrawn only when the layout changes; they're drawn at full
## light and dimmed with the fire's flicker. (Plain canvas layers on purpose:
## baking them into SubViewport textures left stale glows and scrambled art on
## some browsers.) The board itself draws only what moves every frame: mist,
## water, flames, glows, embers, forks.
var _ci: Object = self   ## where the shared drawing helpers draw: the board, or a Painter
var _low: Node2D
var _scene: Node2D
var _low_sig := 0
var _scene_sig := 0


func _animated_terrain() -> bool:
	return stop in ["cliff", "lake", "swamp"]


func _update_layers() -> void:
	if _low == null:
		_low = _layer(_draw_low)
		_scene = _layer(_draw_scene)
	var sig := hash([stop, lane_count, links.size(), view_scale, group_count, tiles, paths, layout_seed])
	var scene_sig := hash([sig, mires.map(func(m): return [m["world"], m["level"]])])
	if sig != _low_sig:
		_low_sig = sig
		_low.queue_redraw()
	if scene_sig != _scene_sig:
		_scene_sig = scene_sig
		_scene.queue_redraw()
	var g := fire_glow
	_low.modulate = Color(g, g, g)
	_scene.modulate = _low.modulate


func _layer(draw_fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.show_behind_parent = true
	n.draw.connect(draw_fn)
	add_child(n)
	return n


## Draws `fn` onto a cached layer, at full light, through a Painter.
func _draw_on(layer: CanvasItem, fn: Callable) -> void:
	var glow := fire_glow
	fire_glow = 1.0
	var painter := Painter.new(layer)
	_ci = painter
	fn.call()
	painter.flush()
	_ci = self
	fire_glow = glow


## Draws like a CanvasItem, but gathers every shape (polygons, circles, rects,
## lines and outlines, smoothed edges included) into one triangle list, sent as
## a single draw. A cached layer is thousands of small shapes, and each would
## otherwise be its own GPU draw call. Smoothed lines get a 1-unit fade at their
## edges, as Godot's own do. Only hairlines (no width) and transforms flush the
## list and go straight to the canvas, so the drawing order is kept.
class Painter:
	const BATCH_VERTS := 16000
	var ci: CanvasItem
	var _pts := PackedVector2Array()
	var _cols := PackedColorArray()
	var _idx := PackedInt32Array()
	var _mesh: ArrayMesh   ## to_mesh(): batches become its surfaces instead

	func _init(target: CanvasItem) -> void:
		ci = target

	## Runs `fn(painter)` and keeps what it draws as a mesh (one surface per
	## batch), for art drawn many frames over with draw_mesh(). Hairlines and
	## transforms can't be kept: use only shapes with a width.
	static func to_mesh(fn: Callable) -> ArrayMesh:
		var p := Painter.new(null)
		p._mesh = ArrayMesh.new()
		fn.call(p)
		p.flush()
		return p._mesh

	## Keeps each draw well under 16-bit index range, which some GPUs need.
	func _room(verts: int) -> void:
		if _pts.size() + verts > BATCH_VERTS:
			flush()

	func flush() -> void:
		if _idx.is_empty():
			return
		if _mesh:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = _pts
			arr[Mesh.ARRAY_COLOR] = _cols
			arr[Mesh.ARRAY_INDEX] = _idx
			_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		else:
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _idx, _pts, _cols)
		_pts = PackedVector2Array()
		_cols = PackedColorArray()
		_idx = PackedInt32Array()

	func _add(poly: PackedVector2Array, cols: PackedColorArray) -> void:
		_room(poly.size())
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			return
		var base := _pts.size()
		_pts.append_array(poly)
		_cols.append_array(cols)
		for i in tri:
			_idx.append(base + i)

	func _flat(poly: PackedVector2Array, col: Color) -> void:
		var cols := PackedColorArray()
		cols.resize(poly.size())
		cols.fill(col)
		_add(poly, cols)

	func draw_colored_polygon(poly: PackedVector2Array, col: Color) -> void:
		if col.a > 0.0:
			_flat(poly, col)

	func draw_polygon(poly: PackedVector2Array, cols: PackedColorArray) -> void:
		_add(poly, cols)

	func draw_circle(c: Vector2, r: float, col: Color) -> void:
		if col.a <= 0.0 or r <= 0.0:
			return
		var n := clampi(int(r * 0.8), 10, 48)
		var poly := PackedVector2Array()
		poly.resize(n)
		for i in n:
			poly[i] = c + Vector2.from_angle(TAU * i / n) * r
		_flat(poly, col)

	func draw_rect(r: Rect2, col: Color, filled := true, width := -1.0) -> void:
		var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		if filled:
			if col.a > 0.0:
				_flat(box, col)
		else:
			box.append(r.position)
			draw_polyline(box, col, width)

	func draw_line(a: Vector2, b: Vector2, col: Color, width := -1.0, aa := false) -> void:
		draw_polyline(PackedVector2Array([a, b]), col, width, aa)

	func draw_polyline(pts: PackedVector2Array, col: Color, width := -1.0, aa := false) -> void:
		if width <= 0.0:   # a hairline: the canvas draws those
			flush()
			ci.draw_polyline(pts, col, width, aa)
			return
		if col.a <= 0.0 or pts.size() < 2:
			return
		var half := width * 0.5
		var clear := Color(col, 0.0)
		if aa:   # Godot's smoothed lines: the solid core, then a 1-unit fade
			half = maxf(half - 0.5, 0.25)
			_strip(pts, half, half + 1.0, col, clear)
			_strip(pts, -half, -half - 1.0, col, clear)
		_strip(pts, -half, half, col, col)

	## A band along the polyline from offset `o1` to `o2` (either side of it),
	## mitred at the joints so no part is covered twice.
	func _strip(pts: PackedVector2Array, o1: float, o2: float, c1: Color, c2: Color) -> void:
		var n := pts.size()
		_room(n * 2)
		var base := _pts.size()
		for i in n:
			var prev := (pts[i] - pts[maxi(i - 1, 0)]).normalized()
			var next := (pts[mini(i + 1, n - 1)] - pts[i]).normalized()
			var dir := (prev + next).normalized() if (prev + next) != Vector2.ZERO else next
			var nrm := dir.orthogonal()
			var seg := (next if next != Vector2.ZERO else prev).orthogonal()
			var k := 1.0 / maxf(nrm.dot(seg), 0.5)   # mitre, capped on sharp turns
			_pts.append(pts[i] + nrm * o1 * k)
			_pts.append(pts[i] + nrm * o2 * k)
			_cols.append(c1)
			_cols.append(c2)
		for i in n - 1:
			var j := base + i * 2
			_idx.append_array([j, j + 1, j + 3, j, j + 3, j + 2])

	func draw_set_transform_matrix(xf: Transform2D) -> void:
		flush()
		ci.draw_set_transform_matrix(xf)


func _draw_low() -> void:
	_draw_on(_low, func():
		_draw_ground_rings()
		if not _animated_terrain():
			_draw_ground_on())


func _draw_scene() -> void:
	_draw_on(_scene, func():
		if _animated_terrain():
			_draw_ground_on()
		for m in mires:
			_draw_mire(m)
		if stop == "swamp":
			_draw_swamp_trees()
		elif stop == "forest":
			_draw_forest_trees()
		elif stop == "chapel":
			_draw_chapel_props()
		elif stop == "town":
			_draw_town_props()
		elif stop == "road":
			_draw_road_props()
		elif stop == "hill":
			_draw_hill_props()
		for i in tiles.size():   # flat stone slabs
			_draw_slab(i, tiles[i], maxf(light_at(tiles[i]), 0.35)))


func _draw_ground_rings() -> void:
	# Ground: rings from deep night to the warm lit dirt by the fire.
	if stop == "hill":   # the slope falls away past the outer ring: all dark
		_ci.draw_rect(Rect2(-4000, -4000, 8000, 8000), Color("#0a080b"))
	var rings := 22
	for k in rings:
		var f := 1.0 - float(k) / rings          # 1 outer .. small inner
		var rad := lerpf(120.0, SPAWN_RADIUS * 1.25, f)
		var lit := clampf(1.0 - (rad - 140.0) / (LIGHT_RADIUS * 1.15), 0.0, 1.0)
		lit = pow(lit, 1.4) * fire_glow
		var col := Color("#0a080b").lerp(Color("#5e3d26"), clampf(lit, 0.0, 1.0))
		if stop == "swamp":   # boggy, grey-green murk
			col = Color("#0a0c0b").lerp(Color("#4a4434"), clampf(lit, 0.0, 1.0))
		elif stop == "chapel":   # cold old stone
			col = Color("#09090c").lerp(Color("#4d4742"), clampf(lit, 0.0, 1.0))
		elif stop == "forest":   # dark loam, a little greener
			col = Color("#09090a").lerp(Color("#4e3e28"), clampf(lit, 0.0, 1.0))
		elif stop == "town":   # dusty yards and old paving
			col = Color("#0a090b").lerp(Color("#554839"), clampf(lit, 0.0, 1.0))
		_ellipse(Vector2.ZERO, rad, col)


## Terrain, patches, trails and grass: everything between the rings and the mires.
func _draw_ground_on() -> void:
	if stop == "cliff":
		_draw_cliff()
	elif stop == "hill":
		_draw_hill()
	elif stop == "lake":
		_draw_lake()
	elif stop == "swamp":
		_draw_swamp_ground()
	elif stop == "chapel":
		_draw_chapel_floor()
	elif stop == "town":
		_draw_town_ground()
	elif stop == "forest":
		_draw_forest_ground()
	_draw_group_patches()
	# Trails, lighter packed dirt, fading into the dark.
	var trails: Array = paths.slice(0, lane_count)
	if stop == "lake":   # the water crossing stays a dashed wake all the way in
		trails.remove_at(0)
		_draw_wake(paths[0])
	for L in links:
		if not L.get("wake", false):
			trails.append(L["pts"])
	for p: PackedVector2Array in trails:
		for k in range(1, p.size()):
			var mid := (p[k] + p[k - 1]) / 2.0
			var lit := light_at(mid) * fire_glow
			var col := Color("#17110f").lerp(Color("#7a5236"), clampf(lit, 0.0, 1.0))
			col.a = 0.55 + 0.45 * lit
			if stop == "town":   # packed grey streets
				col = Color("#141214").lerp(Color("#6f6352"), clampf(lit, 0.0, 1.0))
				col.a = 0.6 + 0.4 * lit
			if stop == "chapel":   # dusty aisles worn into the flagstones
				col = Color("#121116").lerp(Color("#6e6658"), clampf(lit, 0.0, 1.0))
				col.a = 0.5 + 0.4 * lit
			if stop == "swamp":   # murkier, greyer trails
				col = Color("#121412").lerp(Color("#5e5444"), clampf(lit, 0.0, 1.0))
				col.a = 0.55 + 0.45 * lit
				if in_pool(mid):   # wading through a pool: a faint dashed wake
					if k % 2 == 0:
						_ci.draw_line(proj(p[k - 1]), proj(p[k]), Color(0.62, 0.7, 0.6, 0.18 + 0.2 * lit), 6.0 * view_scale, true)
					continue
			if stop == "lake" and in_lake(mid):   # crossing the water: a faint wake
				if k % 2 == 0:
					var dc := Color(0.7, 0.82, 1.0, 0.3 + 0.25 * lit)
					_ci.draw_line(proj(p[k - 1]), proj(p[k]), Color(dc, dc.a * 0.35), 16.0 * view_scale, true)
					_ci.draw_line(proj(p[k - 1]), proj(p[k]), dc, 7.0 * view_scale, true)
				continue
			_ci.draw_line(proj(p[k - 1]), proj(p[k]), col, 46.0 * view_scale, true)
			_ci.draw_circle(proj(p[k]), 23.0 * view_scale * Vector2(1, K).length() * 0.72, col)
	for L in links:
		if L.get("wake", false):
			_draw_wake(L["pts"])
	if stop == "town":
		_draw_cobbles()
	elif stop in ["road", "forest"]:   # wagon ruts (the Forest Edge is still on the road)
		_draw_ruts()
	# Grass tufts and pebbles, only seen where the light reaches.
	for tf in _tufts:
		var w: Vector2 = tf[0]
		var lit := light_at(w) * fire_glow
		if lit < 0.05 or (stop == "cliff" and w.y < Defs.cliff_edge_y(w.x) + 20.0) or _near_lake(w, 14.0) or _near_pool(w, 14.0):
			continue
		var p := proj(w)
		var s: float = tf[1] * view_scale
		if tf[2] == 0:
			_ci.draw_circle(p, 2.6 * s, Color("#8a6446", 0.6 * lit))
		else:
			var g := Color("#4f5a2c").lerp(Color("#7d8a3c"), 0.5).darkened(0.3)
			g.a = 0.8 * lit
			for b in 3:
				var ang := -PI / 2 + (b - 1) * 0.45
				_ci.draw_line(p, p + Vector2(cos(ang), sin(ang)) * 9.0 * s, g, 2.0 * s, true)


func _draw() -> void:
	if stop == "cliff":
		_draw_cliff_mist()
	elif stop == "lake":
		_draw_lake_live()
	elif stop == "swamp":
		_draw_swamp_live()
	elif stop == "chapel":
		for C in _candles:
			_draw_candle_flame(C)
	for m in mires:
		_draw_mire_bubbles(m)
	if stop == "road" and not _shrine.is_empty():
		_draw_shrine_flame(_shrine)
	# Tiles: embers glint on the slabs; valid ones glow while a die is being placed.
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	for i in tiles.size():
		var w := tiles[i]
		var c := proj(w)
		var rx := TILE_RADIUS * view_scale
		_draw_slab_ember(i)
		var ok := glow_face != "" and can_place(glow_face, i)
		if lift_tile >= 0:
			ok = can_move_to(i)
		if i == lift_tile or (shift_glow and lift_tile < 0 and tile_defense[i] != null):
			var lc := Color("#fff0b0")
			lc.a = 0.3 + 0.4 * pulse if i == lift_tile else 0.12 + 0.18 * pulse
			_ring(c, rx * 1.2, rx * K * 1.2, lc, 3.0 * view_scale)
		if ok:
			var gc := Color("#ffb238")
			gc.a = 0.35 + 0.35 * pulse + (0.3 if i == hover_tile else 0.0)
			_ring(c, rx * 1.12, rx * K * 1.12, gc, 4.0 * view_scale)
			if i == hover_tile:
				var rng_r: float = _preview_range(glow_face if lift_tile < 0 else tile_defense[lift_tile].kind, i)
				if rng_r > 0.0:
					_ring(Vector2.ZERO + c, rng_r * view_scale, rng_r * view_scale * K, Color(1, 0.75, 0.35, 0.35), 2.0)
				var face_now: String = glow_face if lift_tile < 0 else tile_defense[lift_tile].kind
				if Defs.DEFENSES.has(face_now) and Defs.DEFENSES[face_now][0].has("min"):
					var mn: float = Defs.DEFENSES[face_now][0]["min"] * guide_boost_at(i, face_now).get("min_mult", 1.0)
					_ring(c, mn * view_scale, mn * view_scale * K, Color(1, 0.4, 0.3, 0.3), 2.0)
				if face_now in Defs.SUPPORT_FACES:   # light up the tiles it would boost
					for j in tiles.size():
						if j != i and tile_group[j] == tile_group[i]:
							var cj := proj(tiles[j])
							_ring(cj, rx * 1.3, rx * K * 1.3, Color(1, 0.92, 0.6, 0.45), 2.5 * view_scale)
	if stop == "swamp":
		_draw_swamp_orbs()
	elif stop == "forest":
		_draw_forest_live()
	elif stop == "chapel":
		_draw_chapel_beams()
	_draw_forks(pulse)
	# Fire target ring for the Kindle (★) die.
	if glow_face in ["wall", "mire"]:   # the stretch of each trail a wall (or mire) can go on
		var wc := Color("#d9743a", 0.25 + 0.35 * pulse)
		for pts in paths:
			var last := Vector2.INF
			for k in range(1, pts.size()):
				var q: Vector2 = pts[k]
				if q.length() < Defs.WALL_MIN_R or q.length() > Defs.WALL_MAX_R:
					last = Vector2.INF
					continue
				if last != Vector2.INF:
					_ci.draw_line(proj(last), proj(q), wc, 7.0 * view_scale)
				last = q
	if shield > 0.0:   # a Reliquary on the fire: a faint golden shield ring
		var sr := (78.0 + 2.0 * sin(_t * 2.0)) * view_scale
		var sa := clampf(shield / 8.0, 0.35, 1.0)
		_ring(Vector2.ZERO, sr, sr * K, Color(1.0, 0.85, 0.45, 0.45 * sa), 3.0 * view_scale)
		_ring(Vector2.ZERO, sr * 1.08, sr * 1.08 * K, Color(1.0, 0.9, 0.6, 0.15 * sa), 6.0 * view_scale)
	if glow_face in Defs.FIRE_FACES:
		var gc: Color = Defs.FIRE_GLOW.get(glow_face, Color("#fff0b0"))
		gc.a = 0.35 + 0.4 * pulse + (0.25 if hover_tile == -2 else 0.0)
		_ring(Vector2.ZERO, 92.0 * view_scale, 92.0 * view_scale * K, gc, 4.0 * view_scale)


var gates_left := 0          ## set by the battle: junctions glow while gates remain


## Junction markers, and Char's gates with their cooldown flame.
var _patches: Array = []   ## per group: [4 hulls outer to inner, centre, flecks] (world)

## Each group of 3 sits on a patch of trodden-down ground, so the groups
## (and which defenses a Guide Light or Bellows boosts) read at a glance.
func _draw_group_patches() -> void:
	if _patches.size() != group_count:
		_patches.clear()
		var r := RandomNumberGenerator.new()
		r.seed = layout_seed + 77
		for g in group_count:
			var hulls := []
			var mid := Vector2.ZERO
			var n := 0
			for i in tiles.size():
				if tile_group[i] == g:
					mid += tiles[i]
					n += 1
			var ph := r.randf() * TAU
			for rad in [TILE_RADIUS * 1.75, TILE_RADIUS * 1.5, TILE_RADIUS * 1.25, TILE_RADIUS * 1.0]:
				var pts := PackedVector2Array()
				for i in tiles.size():
					if tile_group[i] == g:
						for k in 18:
							pts.append(tiles[i] + Vector2.from_angle(TAU * k / 18.0) * rad)
				var hull := Geometry2D.convex_hull(pts)
				hull.remove_at(hull.size() - 1)
				for k in hull.size():   # a gently uneven, trodden edge
					var out := (hull[k] - mid / n).normalized()
					hull[k] += out * 6.0 * sin(out.angle() * 4.0 + ph)
				hulls.append(hull)
			hulls.append(mid / maxf(n, 1))   # P[4]
			var flecks := []   # P[5]: [world, size, pale]
			var inner: PackedVector2Array = hulls[1]
			for k in 26:
				var q: Vector2 = hulls[4] + Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)) * TILE_RADIUS * 2.6
				if Geometry2D.is_point_in_polygon(q, inner):
					flecks.append([q, r.randf_range(1.2, 2.6), r.randf() < 0.65])
			hulls.append(flecks)
			_patches.append(hulls)
	for P in _patches:
		var lit := light_at(P[4]) * fire_glow
		for h in 4:   # stacked soft layers: darkest in the middle
			var poly := PackedVector2Array()
			for w in P[h]:
				poly.append(proj(w))
			var ash := Color("#2a221d").lerp(Color("#5e5750"), float(h) / 3.0)   # charred rim, grey ash middle
			ash.a = (0.26 if h == 0 else 0.11) * clampf(lit + 0.4, 0.0, 1.0)
			_ci.draw_colored_polygon(poly, ash)
		for f in P[5]:   # flecks of ash and char
			var fc := Color("#8d867d") if f[2] else Color("#17110d")
			fc.a = 0.55 * clampf(lit + 0.3, 0.0, 1.0)
			_ci.draw_circle(proj(f[0]), f[1] * view_scale, fc)


var _slabs: Array = []   ## per tile: {edge, cracks, moss, ember} offsets (world)

## An irregular flat stone: a lumpy outline at a random turn, a worn top face,
## a crack or two, and now and then moss or a stray ember.
func _slab_shape(i: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = layout_seed * 131 + i * 7919
	var n := r.randi_range(7, 10)
	var rot := r.randf() * TAU
	var edge := PackedVector2Array()
	for k in n:
		var a := rot + TAU * (k + r.randf_range(-0.25, 0.25)) / n
		var lump := r.randf_range(0.95, 1.02) if _is_dock_tile(i) else r.randf_range(0.86, 1.06)
		edge.append(Vector2.from_angle(a) * TILE_RADIUS * lump)
	var cracks := []
	for k in r.randi_range(1, 2):
		var p0: Vector2 = edge[r.randi() % n] * 0.78
		var line := PackedVector2Array([p0])
		var dir := -p0.normalized().rotated(r.randf_range(-0.6, 0.6))
		for s in 3:
			line.append(line[line.size() - 1] + dir.rotated(r.randf_range(-0.5, 0.5)) * TILE_RADIUS * r.randf_range(0.14, 0.24))
		cracks.append(line)
	var moss := []
	if r.randf() < (0.0 if _is_dock_tile(i) else {"hill": 0.75, "cliff": 0.55}.get(stop, 0.4)):
		var at := Vector2.from_angle(r.randf() * TAU) * TILE_RADIUS * 0.62
		for k in r.randi_range(3, 5):
			moss.append([at + Vector2(r.randf_range(-9, 9), r.randf_range(-6, 6)), r.randf_range(2.5, 5.0)])
	var ember = null
	if r.randf() < 0.18:
		ember = Vector2.from_angle(r.randf() * TAU) * TILE_RADIUS * r.randf_range(0.2, 0.6)
	var setts := []   # Abandoned Town: a faint cobbled top
	if stop == "town":
		for gy in range(-3, 4):
			for gx in range(-3, 4):
				var q := Vector2(gx * 12.0 + (6.0 if gy % 2 != 0 else 0.0), gy * 10.4) + Vector2(r.randf_range(-1.5, 1.5), r.randf_range(-1.5, 1.5))
				if q.length() < TILE_RADIUS * 0.66:
					setts.append([q, r.randf_range(4.2, 5.4)])
	return {"edge": edge, "cracks": cracks, "moss": moss, "ember": ember, "rot": rot, "setts": setts}


## Tile look per map: [side dark, side lit, top dark, top lit, moss dark, moss lit].
const SLAB_LOOK := {
	"road": ["#2e2725", "#6b5b4f", "#463c37", "#93806f", "#3e4a22", "#6d7d34"],   # warm fieldstone
	"cliff": ["#262a30", "#56606a", "#3a4048", "#8a939c", "#6b6a4c", "#aaa77a"],  # cold slate, pale lichen
	"hill": ["#2b2a22", "#5b5844", "#3d3c2f", "#837d5f", "#3d5222", "#73923a"],   # weathered, mossy
	"forest": ["#24241f", "#55574a", "#34362e", "#7c7d68", "#2f4a20", "#638a34"],  # damp, thick with moss
	"lake": ["#272624", "#5c5650", "#3b3936", "#8c8379", "#34472a", "#5f7a3e"],   # damp river stone
	"chapel": ["#26252b", "#5e5a64", "#38363e", "#8a8590", "#2c2f38", "#4c5468"],  # worn grey marble, dusty
	"swamp": ["#22241f", "#4e5148", "#33362f", "#74776a", "#2c3a22", "#55693a"],  # grey bog stone, thick moss
	"town": ["#2a2624", "#615850", "#3f3934", "#8e8274", "#3a4424", "#66763a"],   # worn setts
	"dock": ["#2a1d14", "#5e4430", "#3e2b1d", "#8a6644", "", ""],                # wooden decking
}


func _draw_slab(i: int, w: Vector2, lit: float) -> void:
	if _slabs.size() != tiles.size():
		_slabs.clear()
		for k in tiles.size():
			_slabs.append(_slab_shape(k))
	var S: Dictionary = _slabs[i]
	var up := Vector2(0, -2.0 * view_scale)
	var side := PackedVector2Array()
	var top := PackedVector2Array()
	var shadow := PackedVector2Array()
	for e in S["edge"]:
		var q := proj(w + e)
		side.append(q)
		shadow.append(q + Vector2(2.0, 5.0) * view_scale)
		top.append(proj(w + e * 0.86) + up)
	var deck := _is_dock_tile(i)
	var look: Array = SLAB_LOOK["dock"] if deck else SLAB_LOOK.get(stop, SLAB_LOOK["road"])
	_ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.45))
	_ci.draw_colored_polygon(side, Color(look[0]).lerp(Color(look[1]), lit))
	_ci.draw_colored_polygon(top, Color(look[2]).lerp(Color(look[3]), lit))
	if deck:
		_draw_planks(S, w, up, lit)
		return
	var hi := PackedVector2Array()   # a paler worn patch on the top face
	for e in S["edge"]:
		hi.append(proj(w + e * 0.5 + Vector2(-6, -4)) + up)
	_ci.draw_colored_polygon(hi, Color(1, 0.95, 0.85, 0.07 * lit))
	for st in S["setts"]:
		var sc := proj(w + st[0]) + up
		_sett(sc, (st[1] + 1.3) * view_scale, Color(0.1, 0.08, 0.07, 0.16), _ci)
		_sett(sc + Vector2(0, -0.6) * view_scale, st[1] * view_scale, Color(look[3]).lerp(Color(1, 0.95, 0.85), 0.25), _ci, 0.1 * lit)
	var crack_c := Color("#241d1a", 0.75)
	for L in S["cracks"]:
		var pts := PackedVector2Array()
		for e in L:
			pts.append(proj(w + e) + up)
		_ci.draw_polyline(pts, crack_c, 1.4 * view_scale, true)
	for m in S["moss"]:
		var mc := Color(look[4]).lerp(Color(look[5]), lit)
		_ellipse_xy(proj(w + m[0]) + up, m[1] * view_scale, m[1] * view_scale * K, mc)


## A live ember caught in a slab's top, glinting.
func _draw_slab_ember(i: int) -> void:
	if i >= _slabs.size() or _slabs[i]["ember"] == null:
		return
	var ec := Color("#ff8a3a", 0.5 + 0.35 * sin(_t * 2.3 + i))
	draw_circle(proj(tiles[i] + _slabs[i]["ember"]) + Vector2(0, -2.0 * view_scale), 1.8 * view_scale, ec)


## The dock's tile is built first, so it is tile 0.
func _is_dock_tile(i: int) -> bool:
	return i == 0 and stop == "lake" and not dock.is_empty()


## The dock's tile is a little wooden deck: planks with dark seams and nails.
func _draw_planks(S: Dictionary, w: Vector2, up: Vector2, lit: float) -> void:
	var poly := PackedVector2Array()
	for e in S["edge"]:
		poly.append(e * 0.86)
	var u := Vector2.from_angle(S["rot"])
	var v := u.orthogonal()
	var seam := Color("#1c130c", 0.8)
	var nail := Color("#c8b9a0", 0.5 * lit + 0.15)
	var k := 0
	var t := -TILE_RADIUS
	while t <= TILE_RADIUS:
		var cut := PackedVector2Array([v * t - u * TILE_RADIUS * 1.2, v * t + u * TILE_RADIUS * 1.2])
		for seg in Geometry2D.intersect_polyline_with_polygon(cut, poly):
			var a: Vector2 = seg[0]
			var b: Vector2 = seg[seg.size() - 1]
			_ci.draw_line(proj(w + a) + up, proj(w + b) + up, seam, 1.6 * view_scale, true)
			if k % 2 == 0:   # nails along the plank's ends, just inside the seam
				for q in [a.lerp(b, 0.12), b.lerp(a, 0.12)]:
					_ci.draw_circle(proj(w + q + v * 6.0) + up, 1.3 * view_scale, nail)
		# a lighter grain streak on every other plank
		if k % 2 == 1:
			var g := PackedVector2Array([v * (t - 7.0) - u * TILE_RADIUS * 1.2, v * (t - 7.0) + u * TILE_RADIUS * 1.2])
			for seg in Geometry2D.intersect_polyline_with_polygon(g, poly):
				_ci.draw_line(proj(w + seg[0] * 0.9) + up, proj(w + seg[seg.size() - 1] * 0.9) + up,
					Color(1, 0.9, 0.7, 0.07 * lit), 2.0 * view_scale, true)
		t += 15.0
		k += 1


func _draw_forks(pulse: float) -> void:
	for L in links:
		var pts: PackedVector2Array = L["pts"]
		var w := pts[0]
		var c := proj(w)
		var lit := maxf(light_at(w), 0.45)
		var s := view_scale
		# Little arrows down the fork show which way it runs.
		var mid: Vector2 = pts[pts.size() / 2]
		var dir: Vector2 = (proj(pts[pts.size() / 2 + 1]) - proj(mid)).normalized()
		var tip := proj(mid)
		var arrow := Color(1, 0.85, 0.6, 0.35 * lit)
		_ci.draw_line(tip, tip - dir.rotated(0.6) * 12 * s, arrow, 3 * s, true)
		_ci.draw_line(tip, tip - dir.rotated(-0.6) * 12 * s, arrow, 3 * s, true)
		if L.get("sign", false):
			_draw_signpost(L, lit)
		if not L["gate"]:
			var gc := Color("#ffb238")
			gc.a = (0.3 + 0.4 * pulse) if gates_left > 0 else 0.25
			_ring(c, 30 * s, 30 * s * K, gc, 3 * s)
			continue
		# The gate: two posts and a plank barring the way not taken.
		var lane_dir: Vector2 = (proj(path_point(L["from"], L["at"] + 30.0)) - c).normalized()
		var fork_dir: Vector2 = (proj(pts[2]) - c).normalized()
		var barred: Vector2 = lane_dir if L["cross"] else fork_dir
		var open: Vector2 = fork_dir if L["cross"] else lane_dir
		var wood := Color("#8a5a32").lerp(Color("#c88a50"), lit)
		var across := barred.orthogonal()
		var bc := c + barred * 26 * s
		for side in [-1.0, 1.0]:
			var post: Vector2 = bc + across * 20 * s * side
			_ci.draw_line(post, post - Vector2(0, 22 * s), wood.darkened(0.3), 5 * s, true)
		_ci.draw_line(bc - across * 22 * s - Vector2(0, 8 * s), bc + across * 22 * s - Vector2(0, 8 * s), wood, 6 * s, true)
		_ci.draw_line(bc - across * 22 * s - Vector2(0, 17 * s), bc + across * 22 * s - Vector2(0, 17 * s), wood, 5 * s, true)
		var go := c + open * 30 * s
		var ac := Color("#ffd27a", 0.8)
		_ci.draw_line(go, go - open.rotated(0.6) * 14 * s, ac, 4 * s, true)
		_ci.draw_line(go, go - open.rotated(-0.6) * 14 * s, ac, 4 * s, true)
		# Cooldown: the ring round the fork burns fire-bright when the gate is
		# ready, snuffs out when it's switched, then warms back up.
		var ready := 1.0 - clampf(L["cool"] / Defs.GATE_COOLDOWN, 0.0, 1.0)
		var hot := Color("#ff9a3c")
		var rc := Color("#3b3532").lerp(Color("#a8582a"), ready * 0.85)
		if ready >= 1.0:
			rc = hot
			_ellipse_xy(c, 44 * s, 44 * s * K, Color(1, 0.6, 0.25, 0.10 + 0.10 * pulse))
			_ring(c, 38 * s, 38 * s * K, Color(1, 0.7, 0.3, 0.25 + 0.2 * pulse), 9 * s)
		_ring(c, 36 * s, 36 * s * K, rc, 4.5 * s)


func _preview_range(face: String, i: int) -> float:
	if not Defs.DEFENSES.has(face):
		return 0.0
	var lvl := 0
	if lift_tile >= 0:
		lvl = tile_defense[lift_tile].level - 1   # moving keeps its level
	elif tile_defense[i] != null:
		lvl = tile_defense[i].level
	return Defs.DEFENSES[face][mini(lvl, 2)]["range"] * guide_boost_at(i, face).get("boost", 1.0)


## The best Guide Light boost a `face` defense on tile i would get from the
## rest of its group ({} if none). The tile being moved off doesn't count.
func guide_boost_at(i: int, face: String) -> Dictionary:
	if face in Defs.SUPPORT_FACES or i < 0 or i >= tile_group.size():
		return {}
	var best := {}
	for j in tiles.size():
		var o = tile_defense[j]
		if j == i or j == lift_tile or o == null or o.kind != "guide" or tile_group[j] != tile_group[i]:
			continue
		var g: Dictionary = Defs.DEFENSES["guide"][o.level - 1]
		if best.is_empty() or g["boost"] > best["boost"]:
			best = g
	return best


func _ellipse(c: Vector2, r: float, col: Color) -> void:
	# On the hill a ring round the summit sits at one height: shift it down by it.
	_ellipse_xy(proj(c) + Vector2(0, _drop(c.length() + r) - _drop(c.length())) * view_scale, r * view_scale, r * view_scale * K, col)


func _ellipse_xy(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_ci.draw_colored_polygon(pts, col)


func _ring(c: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_ci.draw_polyline(pts, col, width, true)
