extends Node2D
## A spirit drifting out of the dark along a trail toward the fire.
## A little ball of light with a faded glow and two grumpy black eyes.
## It makes its own light, so it shows up even far out in the dark.
## The Mist Wisp is a smaller, hazy blue version wrapped in drifting puffs.

signal banished(spirit)
signal downed(sp)   ## Mud Wisp went down and will get back up
signal reached_fire(spirit)
signal zapped(spirit)
signal tricked(spirit, link)   ## a Trickster Wisp flipped a gate
signal sniped(spirit)          ## Sheldon's bolt hits the fire
signal dozed_off(spirit)       ## Sheldon fell asleep and drifted away (not banished)
signal surfaced(spirit, link)  ## Monty broke ground (link: the gate that brought him up, or null)
signal shed(spirit)             ## Ana sheds a scatter of Ash Wisps
signal summoned(spirit, count)   ## Helio calls up Midnight Sun Rays   ## a Charged Wisp hits the fire from range

const Defs := preload("res://scripts/game/defs.gd")
const Board := preload("res://scripts/game/battle/board.gd")
const Style := preload("res://scripts/ui/ui_style.gd")

var kind := "wisp"
var hp := 1.0
var max_hp := 1.0
var speed := 50.0
var damage := 5.0
var size_k := 1.0
var base_color := Color.WHITE
var path_idx := 0
var dist := 0.0
var world := Vector2.ZERO
var slow := 0.0            ## 0..1, set by the battle from nearby slowing defenses
var scorch_t := 0.0        ## Oath of Crossfire: time left scorched by a Mortar (Torches hit harder)
var smoulder_dps := 0.0   ## Ember Brazier burn: damage a second while smoulder_t lasts
var smoulder_t := 0.0
var wake_jumps := 0       ## Oath of the Ember Wake: jumps this burn has made
var smoke_t := 0.0         ## time left slowed by Smoke Signals
var watch_t := 0.0         ## Watch bond: time left slowed (the first Wisp of a wave)
var vine_t := 0.0          ## time left wrapped in the Forest Friend's vines
var stalk_r: Array = []    ## Crossroads Scarecrow: distances from the fire where it plants itself
var plant_time := 0.0
var lurch_mult := 1.0
var lurch_time := 0.0
var dread_range := 0.0     ## while planted, defenses this close fire `dread` slower
var dread := 0.0
var _stalk_i := 0          ## the next stalk_r it will plant at
var _plant_t := 0.0        ## time left planted
var _lurch_t := 0.0        ## time left lurching
var _lurch_dir := 1.0      ## screen side it leans toward as it lurches
var fear_t := 0.0          ## Oath of the Hollow Watcher: time left fleeing back up the trail
var feared := false        ## has had its fright (once each)
static var _fright_sfx_at := -1000   ## when a fright last shrieked (ms), shared
var dead := false
var revive_chance := 0.0   ## >0 (Mud Wisp): chance to get back up when banished (once)
var down_t := 0.0          ## time left lying in the mud before it gets back up
var revived := false
var mire_t := 0.0          ## time left slowed by a Mire patch
var mire_slow := 0.0
var ring_every := 0.0      ## >0 (Bellringer): tolls this often, hastening spirits nearby
var _ring_t := 0.0
var _toll := 0.0           ## time since the last toll (drives the swing and sound rings)
var tolled := false        ## set on the frame it tolls; the battle applies the haste
var haste := 0.0           ## speed bonus from a Bellringer's toll
var haste_t := 0.0
var gnaw_reach := 0.0      ## >0 (Gnawing Wisp): stops to chew a defense this close to it (once)
var gnaw_time := 0.0
var gnaw_t := 0.0          ## time left chewing (set by the battle)
var gnawed := false        ## has had its chew
var gnaw_def = null        ## the defense it's chewing
var snipe_every := 0.0     ## >0 (Sheldon): a bolt this often once on station
var snipe_at := 0.0        ## distance along his lane where he stops (set by the battle)
var aim_time := 1.5
var _snipe_t := 0.0        ## time to the next shot (counting down)
var _aim := -1.0           ## time into the current aim (-1: not aiming)
var _shots_left := 0
var _since_shot := 9.0     ## time since his last bolt (string slack, then reloaded)
var _doze_out := -1.0      ## time into his final doze (-1: still awake)
var dig_at := 0.0          ## >0 (Monty): distance along his lane where he digs in (set by the battle)
var mole := 0              ## Monty: 0 plodding in, 1 digging, 2 buried, 3 surfaced
var linger_t := 0.0         ## Lingering Mist: Vent slow left after leaving its cloud
var linger_slow := 0.0
var shed_t := 0.0          ## Ana: >0 while she stands shedding her ash
var _shed_i := 0           ## Ana: how many of her shed points she has passed
var buried := false        ## underground: nothing can target or hit him (burns still tick)
var _mole_fx := 9.0        ## time since his last change of state
var _clods: Array = []     ## [offset, velocity, size, life] dirt flung up as he digs or breaks ground
var shimmer_at: Array = []  ## Glitchy Wisp: shares of its trail where it stops to shimmer
var shimmer_time := 0.0
var _shim_i := 0
var _shim_t := 0.0         ## time left shimmering (still)
var hop_cd := 0.0          ## Glitchy Wisp: time until it can be hopped again
var _hop_fx := 9.0         ## time since its last lane hop
var trick_pause := 0.0     ## >0 (Trickster Wisp): stops this long at each gate, then flips it
var _trick_t := 0.0        ## time left fiddling with the gate
var _trick_link = null     ## the gate it's at
var _tricked: Array = []   ## gates it has flipped
var _sign_t := 0.0         ## Abandoned Town: time left reading a signpost
var _signed: Array = []    ## signposts it has read
var zap_range := 0.0       ## >0: stops this close to the fire and zaps it
var zap_every := 2.0
var _zap_t := 0.0
var _arc := 0.0            ## time left on the visible zap arc
var boss := false
var scare_fn: Callable   ## battle's Hella check: true = scared off instead of hurting the fire
var dim_range := 0.0       ## >0 (Dark Wisp): light defenses within this of aura_center() fire slower
var dim := 0.0
var dim_bob := 0.0
var dash_every := 0.0      ## >0 (Lantern Thief): dashes every dash_every seconds
var dash_time := 0.0
var dash_mult := 1.0
var snuff_range := 0.0
var snuff_time := 0.0
var _dash_t := 0.0         ## counts up; dashing while it's past dash_every - dash_time
var _trail: Array = []     ## recent screen positions while dashing (afterimages)
var summon_at: Array = []  ## Helio: trail shares where he stops to call Rays
var summon_pause := 0.0
var burn_range := 0.0      ## >0 (Helio): holds here and sears the fire steadily
var burn_dps := 0.0
var _summon_i := 0
var _pause_t := 0.0        ## time left on a summoning stop
var _rage_t := 0.0         ## time left on an angry shake
var _rage_cd := 2.0
var _flares: Array = []    ## Helio's dark orange wisps: [angle, age, life, len]
var halt_at := 0.0         ## >0 (Frederick): stops this far from the fire
var bolt_every := 0.0
var summon_every := 0.0
var decay := 0.0           ## share of max hp lost a second once halted
var fog_range := 0.0
var fog_boost := 1.0
var _bolt_t := 0.0
var _summon_t := 0.0
var _bolt := 0.0           ## time left on the visible phantom bolt
var hover_at := 0.0        ## >0 (Sierra): hovers this far from the fire, then dives
var hover_time := 0.0
var dive_mult := 1.0
var go_time: Array = []
var stop_time: Array = []
var _moving := true
var _fit_t := 0.0          ## time left on the current go or stop
var _hover := -1.0         ## time left hovering; -1 = not there yet
var diving := false
var block_chance := 0.0    ## >0 (Boris): chance a direct hit clangs off his buckler
var shield_every := 0.0    ## >0 (Boris): raises the buckler (Shield Wall) this often
var shield_time := 0.0
var shield_slow := 1.0
var _shield_t := 0.0       ## counts up; Shield Wall while it's past shield_every - shield_time
var _clang := 0.0          ## time left on the visible block flash
var _clang_cd := 0.0       ## keeps the clang sound from stacking
var boost := 1.0           ## speed multiplier set by the battle (Frederick's fog)
var studied := 0.0        ## >0 (Horace): takes this much less from the source that's hurt him most
var _taken := {}           ## Horace: damage taken per source
var studied_src := ""      ## Horace: the source he has Studied ("" for none yet)
var leaps: Array = []      ## Horace: [[from the fire, to trail, landing along it], ...] still to come (set by the battle)
var _studied_fx := 9.0     ## Horace: time since he Studied a new source
var _leap_t := -1.0        ## Horace: time into a leap (-1: not leaping)
var _leap_from := Vector2.ZERO
var _leap_to := Vector2.ZERO
var dais_at := 0.0         ## >0 (Ember King): halts this far (along the trail) from the fire to be crowned
var guards: Array = []     ## Ember King: his Crown Guards
var liege = null           ## Crown Guard: the king it circles
var orbit_a := 0.0
var orbit_r := 0.0
var _crown := -1.0         ## time left on the Coronation; -1 not yet, -2 over
var _crown_dmg := 0.0      ## damage taken during the Coronation
var crownless := false     ## the crown shattered
var _crown_fx := 0.0       ## time since the Coronation ended (burst / shatter flash)

var board
var _t := 0.0
var _flash := 0.0
var fade_time := 0.8       ## seconds to fade in when it appears
var _fade_in := 0.0
var _death := 0.0


## A still, animated portrait of a spirit (the boss briefing): no movement, and
## nothing drawn from the run's random numbers.
var portrait := false
var sealed := false         ## a Red Altar before Robert's wave: can't be harmed or targeted
var altar := false          ## a Red Altar: stands still, never reaches the fire
var elite := false          ## Defs.SPIRITS "elite": hit harder by the Giant-Slayer
var steamed := false        ## inside a Steam Vent's cloud this frame (Scalding Steam)
var dmg_mult := 1.0         ## Robert: set by the battle from his altars (Exalted / Fallen God)
var altars_up := -1         ## Robert: altars still standing (-1: none planned)
var _fall_fx := 9.0         ## Robert: time since his aureole shattered
func setup_portrait(b, k: String) -> void:
	board = b
	kind = k
	portrait = true
	var d: Dictionary = Defs.SPIRITS[k]
	boss = d.get("boss", false)
	max_hp = d["hp"]
	hp = max_hp
	size_k = d["size"]
	base_color = d["color"]
	for f in ["dais_at", "studied", "burn_range", "hover_at", "shield_every", "halt_at", "dim_range", "dash_every",
			"ring_every", "zap_range", "gnaw_reach", "trick_pause", "shimmer_time", "orbit_r", "dim_bob", "dash_time", "dash_mult", "hover_time", "shield_time", "block_chance"]:
		if d.has(f):
			set(f, d[f])
	_crown_fx = 9.0
	_fade_in = 1.0


func setup(b, k: String, path: int, hp_scale: float) -> void:
	board = b
	kind = k
	path_idx = path
	var d: Dictionary = Defs.SPIRITS[k]
	max_hp = d["hp"] * hp_scale
	hp = max_hp
	speed = d["speed"] * Run.rng.randf_range(0.92, 1.08)
	damage = d["damage"]
	size_k = d["size"]
	base_color = d["color"]
	zap_range = d.get("zap_range", 0.0)
	gnaw_reach = d.get("gnaw_reach", 0.0)
	trick_pause = d.get("trick_pause", 0.0)
	snipe_every = d.get("snipe_every", 0.0)
	if d.has("dig_reach"):
		mole = 0
	aim_time = d.get("aim_time", 1.5)
	_shots_left = d.get("snipe_shots", 0)
	_snipe_t = snipe_every * 0.6
	shimmer_at = d.get("shimmer_at", [])
	shimmer_time = d.get("shimmer_time", 0.0)
	gnaw_time = d.get("gnaw_time", 0.0)
	zap_every = d.get("zap_every", 2.0)
	boss = d.get("boss", false)
	dim_range = d.get("dim_range", 0.0)
	dim = d.get("dim", 0.0)
	dim_bob = d.get("dim_bob", 0.0)
	dash_every = d.get("dash_every", 0.0)
	dash_time = d.get("dash_time", 0.0)
	dash_mult = d.get("dash_mult", 1.0)
	snuff_range = d.get("snuff_range", 0.0)
	snuff_time = d.get("snuff_time", 0.0)
	summon_at = d.get("summon_at", [])
	halt_at = d.get("halt_at", 0.0)
	bolt_every = d.get("bolt_every", 0.0)
	summon_every = d.get("summon_every", 0.0)
	decay = d.get("decay", 0.0)
	fog_range = d.get("fog_range", 0.0)
	fog_boost = d.get("fog_boost", 1.0)
	_bolt_t = bolt_every * 0.6
	_summon_t = summon_every * 0.4
	summon_pause = d.get("summon_pause", 0.0)
	burn_range = d.get("burn_range", 0.0)
	burn_dps = d.get("burn_dps", 0.0)
	revive_chance = d.get("revive_chance", 0.0)
	block_chance = d.get("block_chance", 0.0)
	shield_every = d.get("shield_every", 0.0)
	shield_time = d.get("shield_time", 0.0)
	shield_slow = d.get("shield_slow", 1.0)
	elite = d.get("elite", false)
	stalk_r = d.get("stalk_r", [])
	plant_time = d.get("plant_time", 0.0)
	lurch_mult = d.get("lurch_mult", 1.0)
	lurch_time = d.get("lurch_time", 0.0)
	dread_range = d.get("dread_range", 0.0)
	dread = d.get("dread", 0.0)
	_shield_t = shield_every * 0.3
	dais_at = d.get("dais_at", 0.0)
	studied = d.get("studied", 0.0)
	orbit_r = d.get("orbit_r", 0.0)
	_crown_fx = 9.0
	hover_at = d.get("hover_at", 0.0)
	hover_time = d.get("hover_time", 0.0)
	dive_mult = d.get("dive_mult", 1.0)
	go_time = d.get("go_time", [])
	stop_time = d.get("stop_time", [])
	if not go_time.is_empty():
		_fit_t = Run.rng.randf_range(go_time[0], go_time[1])
	ring_every = d.get("ring_every", 0.0)
	_ring_t = ring_every * randf_range(0.4, 0.8)
	_toll = 9.0
	_zap_t = zap_every * 0.5
	_t = randf() * 10.0
	world = board.path_point(path_idx, 0.0)
	position = board.proj(world)


## Slow bob for the Dark Wisp: -1..1. His body and his dimming circle move with it.
func _bob_k() -> float:
	return sin(_t * 1.4)


## Centre of the dimming circle: the boss's spot, bobbed back and forth on the ground
## (up and down on screen).
func aura_center() -> Vector2:
	return world + Vector2(0, -dim_bob * (_bob_k() * 0.5 + 0.5))


## Helio: close enough to sear the fire?
func burning() -> bool:
	return burn_range > 0.0 and not dead and world.length() <= burn_range


## Hella scared it: back to the far start of `lane`, fading in again.
func scared_to(lane: int) -> void:
	path_idx = lane
	place_at(0.0)
	_fade_in = 0.0
	_trail.clear()
	queue_redraw()


## Start partway down a trail (Rays rise from Helio's spot).
## Sheldon on station: dozing, then a slow aim (red line), then a bolt. After his
## last bolt he nods off for good and fades away.
func _snipe_tick(delta: float) -> void:
	if _doze_out >= 0.0:
		_doze_out += delta
		if _doze_out >= Defs.SPIRITS[kind]["doze_fade"] and not dead:
			dead = true
			dozed_off.emit(self)
			queue_free()
		return
	if _aim >= 0.0:
		_aim += delta
		if _aim >= aim_time:
			_aim = -1.0
			_snipe_t = snipe_every
			_since_shot = 0.0
			_shots_left -= 1
			AudioDirector.play_sfx("crossbow_shot", -3.0)
			sniped.emit(self)
			if _shots_left <= 0:
				_doze_out = 0.0
		return
	_snipe_t -= delta
	if _snipe_t <= aim_time:   # wake up and take aim
		_aim = 0.0
		AudioDirector.play_sfx("crossbow_crank", -6.0)


## Sheldon: 0 asleep (dozing between shots), 1 wide (well, half) awake and aiming.
func _awake() -> float:
	if _doze_out >= 0.0:
		return 0.0
	if _aim >= 0.0:
		return clampf(_aim / 0.25, 0.0, 1.0)
	if snipe_at <= 0.0 or dist < snipe_at:   # still plodding in: eyes half open
		return 0.7
	return clampf(1.0 - (_since_shot - 0.3) / 0.3, 0.0, 1.0)   # blinks awake at the shot, then nods off


## Glitchy Wisp tapped: hop to lane `to`, keeping its distance to the fire.
func hop_to(to: int) -> void:
	var left: float = board.path_lengths[path_idx] - dist
	path_idx = to
	dist = maxf(0.0, board.path_lengths[to] - left)
	world = board.path_point(path_idx, dist)
	position = board.proj(world)
	hop_cd = Defs.GLITCH_TAP_CD
	_hop_fx = 0.0
	AudioDirector.play_sfx("glitch", -4.0)


## Where its body is drawn (board-local), for tapping it.
func body_pos() -> Vector2:
	return position + Vector2(0, -15.0 * size_k * board.view_scale * 1.9)


## Shooed off its defense: the chew ends and it's knocked back down the trail.
func shoo(back: float) -> void:
	gnaw_t = 0.0
	gnaw_def = null
	dist = maxf(0.0, dist - back)
	world = board.path_point(path_idx, dist)
	position = board.proj(world)
	_flash = 0.12


func place_at(d: float) -> void:
	dist = d
	world = board.path_point(path_idx, dist)
	position = board.proj(world)


## Lantern Thief: mid-dash right now?
func dashing() -> bool:
	return dash_every > 0.0 and _dash_t >= dash_every - dash_time


func progress() -> float:
	return dist / board.path_lengths[path_idx]


## Set smouldering (Ember Brazier): the strongest burn counts, a fresh hit restarts it.
func ignite(dps: float, t: float) -> void:
	if dead or dps <= 0.0:
		return
	if smoulder_t <= 0.0 or dps >= smoulder_dps:
		smoulder_dps = dps
	smoulder_t = maxf(smoulder_t, t)


func hit(amount: float, flash := true, src := "") -> void:
	if dead:
		return
	if down_t > 0.0:   # lying in the mud: nothing to hit
		return
	if sealed:
		return
	if buried and src != "burn":   # Monty underground: only a burn he already had reaches him
		return
	if dais_at > 0.0:
		amount = _king_hit(amount)
	amount *= dmg_mult
	if steamed and Run.has_oath("scalding_steam"):
		amount *= Defs.SCALD_MULT
	if elite and Run.has_oath("giant_slayer"):
		amount *= Defs.SLAYER_MULT
	if boss and Run.bond("spirit"):   # Spirit bond
		amount *= Defs.BOND_SPIRIT
	if studied > 0.0 and src != "":
		_taken[src] = _taken.get(src, 0.0) + amount
		if studied_src == "" or _taken[src] > _taken[studied_src]:
			if studied_src != src:
				studied_src = src
				_studied_fx = 0.0
		if src == studied_src:
			amount *= 1.0 - studied
	hp -= amount
	if flash:
		_flash = 0.12
	if kind == "ana":   # each quarter of her flame lost (and her fall) sheds Ash Wisps
		var sa: Array = Defs.SPIRITS[kind]["shed_at"]
		while _shed_i < sa.size() and hp <= max_hp * sa[_shed_i]:
			_shed_i += 1
			if hp > 0.0:
				shed_t = Defs.SPIRITS[kind]["shed_pause"]
			shed.emit(self)
	if hp <= 0.0 and not revived and revive_chance > 0.0 and Run.rng.randf() < revive_chance:
		var d: Dictionary = Defs.SPIRITS[kind]
		revived = true
		down_t = d["revive_time"]
		hp = max_hp * d["revive_hp"]
		speed *= d["revive_speed"]
		smoulder_t = 0.0
		downed.emit(self)
		return
	if hp <= 0.0:
		dead = true
		banished.emit(self)


func _process(delta: float) -> void:
	_t += delta
	if portrait:
		queue_redraw()
		return
	_fall_fx += delta
	_flash = maxf(0.0, _flash - delta)
	scorch_t = maxf(0.0, scorch_t - delta)
	_fade_in = minf(1.0, _fade_in + delta / fade_time)
	if dead:
		_death += delta
		if _death > 0.35:
			queue_free()
		queue_redraw()
		return
	if altar:   # a Red Altar just stands there
		position = board.proj(world)
		queue_redraw()
		return
	_arc = maxf(0.0, _arc - delta)
	_clang = maxf(0.0, _clang - delta)
	_clang_cd = maxf(0.0, _clang_cd - delta)
	if down_t > 0.0:   # sunk in the mud, hauling itself back up
		down_t -= delta
		queue_redraw()
		return
	_toll += delta
	if ring_every > 0.0:
		_ring_t -= delta
		if _ring_t <= 0.0:
			_ring_t = ring_every
			_toll = 0.0
			tolled = true
	if haste_t > 0.0:
		haste_t -= delta
	if smoulder_t > 0.0:
		smoulder_t -= delta
		hit(smoulder_dps * delta, false, "burn")
		if dead:
			return
	if liege != null:
		_guard_tick(delta)
		return
	if shed_t > 0.0:   # Ana stands still while the ash falls off her
		shed_t -= delta
		position = board.proj(world)
		queue_redraw()
		return
	if crowning():
		_crown -= delta
		if _crown <= 0.0:
			_crowned()
		queue_redraw()
		return
	_crown_fx += delta
	_studied_fx += delta
	if _leap_t >= 0.0:   # Horace in mid-leap
		_leap_t += delta
		var f := minf(1.0, _leap_t / Defs.SPIRITS[kind]["leap_time"])
		world = _leap_from.lerp(_leap_to, f * f * (3.0 - 2.0 * f))
		position = board.proj(world)
		if f >= 1.0:
			_leap_t = -1.0
		queue_redraw()
		return
	if not leaps.is_empty() and dist >= board.path_lengths[path_idx] - leaps[0][0]:
		var lp: Array = leaps.pop_front()   # a bronze star: leap to the next trail
		_leap_from = world
		path_idx = lp[1]
		dist = lp[2]
		_leap_to = board.path_point(path_idx, dist)
		_leap_t = 0.0
		AudioDirector.play_sfx("horace_leap", -4.0)
		queue_redraw()
		return
	if dais_at > 0.0 and _crown == -1.0 and dist >= board.path_lengths[path_idx] - dais_at:
		_crown = Defs.SPIRITS[kind]["crown_time"]   # on the dais: his Coronation
		_crown_dmg = 0.0
		AudioDirector.play_sfx("coronation", -3.0)
		for g in guards:   # "Clear the way!": the guard marches on
			if is_instance_valid(g) and not g.dead:
				g.liege = null
		guards.clear()
		queue_redraw()
		return
	if zap_range > 0.0 and world.length() <= zap_range:
		# In range: hold still and zap the fire.
		_zap_t -= delta
		if _zap_t <= 0.0:
			_zap_t = zap_every
			_arc = 0.18
			zapped.emit(self)
		queue_redraw()
		return
	if not stalk_r.is_empty():   # the Scarecrow: plant, stare, then lurch on
		if _plant_t > 0.0:
			_plant_t -= delta
			if _plant_t <= 0.0:
				_lurch_t = lurch_time
			queue_redraw()
			return
		if _stalk_i < stalk_r.size() and world.length() <= stalk_r[_stalk_i]:
			_stalk_i += 1
			_plant_t = plant_time
			AudioDirector.play_sfx("gate_creak", -7.0, 0.1)   # the post bites into the ground
			queue_redraw()
			return
	if halted():
		_haunt_tick(delta)
		queue_redraw()
		return
	if burn_range > 0.0:
		_helio_tick(delta)
		if burning() or _pause_t > 0.0:
			queue_redraw()
			return
	hop_cd = maxf(0.0, hop_cd - delta)
	_hop_fx += delta
	_since_shot += delta
	if dig_at > 0.0:
		_clods_tick(delta)
		if _mole_tick(delta):
			queue_redraw()
			return
	if snipe_every > 0.0 and snipe_at > 0.0 and dist >= snipe_at:   # on station: doze, aim, shoot
		_snipe_tick(delta)
		queue_redraw()
		return
	if _shim_t > 0.0:   # Glitchy Wisp: frozen mid-glitch
		_shim_t -= delta
		queue_redraw()
		return
	if _shim_i < shimmer_at.size() and path_idx < board.path_lengths.size() \
			and dist >= shimmer_at[_shim_i] * board.path_lengths[path_idx]:
		_shim_i += 1
		_shim_t = shimmer_time
		AudioDirector.play_sfx("glitch", -8.0)
		queue_redraw()
		return
	if _sign_t > 0.0:   # at a signpost, reading the way
		_sign_t -= delta
		queue_redraw()
		return
	if _trick_t > 0.0:   # at a gate, flipping it
		_trick_t -= delta
		if _trick_t <= 0.0:
			_trick_link["cross"] = not _trick_link["cross"]
			AudioDirector.play_sfx("gate_creak", -4.0)
			tricked.emit(self, _trick_link)
			_trick_link = null
		queue_redraw()
		return
	if gnaw_t > 0.0:   # chewing a defense: stays put
		gnaw_t -= delta
		if gnaw_t <= 0.0 or not is_instance_valid(gnaw_def):
			gnaw_t = 0.0
			gnaw_def = null
		queue_redraw()
		return
	var d0 := dist
	var burst := 1.0
	if shield_every > 0.0:
		_shield_tick(delta)
		if shielding():
			burst *= shield_slow
	if hover_at > 0.0:
		burst = _sierra_tick(delta)
		if burst <= 0.0:
			queue_redraw()
			return
	if dash_every > 0.0:
		_dash_t += delta
		if _dash_t >= dash_every:
			_dash_t -= dash_every
		if not dead and _dash_t >= dash_every - dash_time and _dash_t - delta < dash_every - dash_time:
			AudioDirector.play_sfx("dash", -5.0)
		if dashing():
			burst = dash_mult
			_trail.push_front(position)
		elif not _trail.is_empty():
			_trail.pop_back()
		if _trail.size() > 6:
			_trail.pop_back()
	if haste_t > 0.0:
		burst *= 1.0 + haste
	burst *= boost
	if not feared and world.length() < Defs.WATCHER_R and Run.has_oath("hollow_watcher"):   # it sees what watches the camp
		feared = true
		fear_t = Defs.WATCHER_FLINCH if boss else Defs.WATCHER_FEAR
		var now := Time.get_ticks_msec()
		if now - _fright_sfx_at > 250:   # one shriek for a crowd, not a choir
			_fright_sfx_at = now
			AudioDirector.play_sfx("fright", -7.0, 0.12)
	if _lurch_t > 0.0:   # the Scarecrow lurches
		_lurch_t -= delta
		burst *= lurch_mult
	if fear_t > 0.0:   # and runs
		fear_t -= delta
		burst = -Defs.WATCHER_FLEE
	elif feared:   # and comes back the worse for it
		burst *= 1.0 + Defs.WATCHER_RAGE
	dist += speed * burst * (1.0 - slow) * board.speed_at(world) * delta   # water slows them
	dist = maxf(dist, 0.0)
	if dig_at > 0.0 and mole == 0 and dist > dig_at:
		dist = dig_at
	for w in board.walls:   # an Ember Wall ahead: stop and burn through it
		if is_instance_valid(w) and w.blocks(world) \
				and board.path_point(path_idx, minf(dist, board.path_lengths[path_idx])).distance_to(w.world) < world.distance_to(w.world):
			dist = d0
			if buried:   # Monty runs into its footings: up he comes
				_surface(null)
			w.chew(damage * Defs.WALL_CHEW * delta)
			queue_redraw()
			return
	if not buried and path_idx < board.lane_count:   # a signpost ahead: stop and read it
		for L in board.links:
			if L.get("sign", false) and L["from"] == path_idx and d0 < L["at"] and dist >= L["at"] and not _signed.has(L):
				_signed.append(L)
				_sign_t = Defs.TOWN_SIGN_PAUSE
				dist = L["at"] - 0.1
				world = board.path_point(path_idx, dist)
				position = board.proj(world)
				queue_redraw()
				return
	if trick_pause > 0.0 and path_idx < board.lane_count:   # a gate ahead: stop and flip it
		for L in board.links:
			if L["gate"] and L["from"] == path_idx and d0 < L["at"] and dist >= L["at"] and not _tricked.has(L):
				_tricked.append(L)
				_trick_link = L
				_trick_t = trick_pause
				dist = L["at"] - 0.1
				world = board.path_point(path_idx, dist)
				position = board.proj(world)
				queue_redraw()
				return
	if snipe_every > 0.0 and snipe_at > 0.0 and dist > snipe_at:
		dist = snipe_at
	var gate = null
	if buried:
		gate = _mole_check(d0)
	if dais_at <= 0.0 and studied <= 0.0 and snipe_every <= 0.0:   # the Ember King, Horace and Sheldon keep to their own roads
		path_idx = board.route(path_idx, d0, dist)   # forks: pick a way (or the gate's)
	if gate != null:   # Monty took the gate's way; now he flips it behind him
		gate["cross"] = not gate["cross"]
		AudioDirector.play_sfx("gate_creak", -4.0)
		surfaced.emit(self, gate)
	if dist >= board.path_lengths[path_idx]:
		if scare_fn.is_valid() and scare_fn.call(self):   # Hella chased it off
			return
		dead = true
		reached_fire.emit(self)
		queue_free()
		return
	world = board.path_point(path_idx, dist)
	position = board.proj(world)
	queue_redraw()


## Monty's plod-in, dig and tunnel. True while he's busy digging (holds still).
func _mole_tick(delta: float) -> bool:
	_mole_fx += delta
	var d: Dictionary = Defs.SPIRITS[kind]
	if mole == 0 and dist >= dig_at:   # on his spot: shovel out
		mole = 1
		_mole_fx = 0.0
		AudioDirector.play_sfx("monty_dig", -3.0)
	if mole == 1:
		if _mole_fx >= d["dig_pause"]:
			mole = 2
			buried = true
			_mole_fx = 0.0
			speed *= d["dig_speed"] / d["speed"]
			_fling(10)
			return false
		if fmod(_mole_fx, 0.5) < delta:
			_fling(3)
		return true
	return false


## Buried and moving: did he reach the surfacing ring, a Mire or a gate? A gate
## is returned (he flips it once routed); the others surface him here.
func _mole_check(d0: float):
	var p: Vector2 = board.path_point(path_idx, minf(dist, board.path_lengths[path_idx]))
	if p.length() <= Defs.SPIRITS[kind]["surface_r"]:
		_surface(null)
		return null
	for m in board.mires:
		if m["world"].distance_to(p) <= Defs.MIRE[m["level"] - 1]["r"]:
			_surface(null)
			return null
	if path_idx < board.lane_count:
		for L in board.links:
			if L["gate"] and L["from"] == path_idx and d0 < L["at"] and dist >= L["at"]:
				_surface(L, false)
				return L
	return null


func _surface(link, announce := true) -> void:
	if not buried:
		return
	var d: Dictionary = Defs.SPIRITS[kind]
	buried = false
	mole = 3
	_mole_fx = 0.0
	speed *= d["up_speed"] / d["dig_speed"]
	_fling(16)
	AudioDirector.play_sfx("monty_surface", -2.0)
	if announce:
		surfaced.emit(self, link)


## Dirt clods thrown up round him.
func _fling(n: int) -> void:
	for i in n:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		var v := Vector2(cos(a), sin(a)) * randf_range(40.0, 110.0)
		_clods.append([Vector2(randf_range(-10.0, 10.0), 0.0), v, randf_range(2.0, 4.5), 0.0])


func _clods_tick(delta: float) -> void:
	for c in _clods:
		c[3] += delta
		c[1].y += 260.0 * delta
		c[0] += c[1] * delta
	_clods = _clods.filter(func(c): return c[3] < 0.7 and c[0].y < 4.0)


## The Ember King mid-Coronation (halted on his dais).
func crowning() -> bool:
	return _crown >= 0.0 and not dead


func living_guards() -> int:
	guards = guards.filter(func(g): return is_instance_valid(g) and not g.dead)
	return guards.size()


## The Ember King takes a hit: a Crownless king takes extra, and Coronation
## damage counts towards the shatter.
func _king_hit(amount: float) -> float:
	var d: Dictionary = Defs.SPIRITS[kind]
	if crownless:
		amount *= d["crownless_hurt"]
	elif crowning():
		_crown_dmg += amount
		if _crown_dmg >= max_hp * d["crown_break"]:
			_shatter()
	return amount


## The crown breaks: he charges on, Crownless.
func _shatter() -> void:
	_crown = -2.0
	_crown_fx = 0.0
	crownless = true
	speed *= Defs.SPIRITS[kind]["crownless_speed"]
	AudioDirector.play_sfx("crown_break", -2.0)
	for g in guards:
		if is_instance_valid(g) and not g.dead:
			g.hit(g.hp + 1.0, false)
	guards.clear()


## The Coronation finished: he heals and his guard is filled up again.
func _crowned() -> void:
	var d: Dictionary = Defs.SPIRITS[kind]
	_crown = -2.0
	_crown_fx = 0.0
	hp = minf(max_hp, hp + max_hp * d["crown_heal"])
	var n: int = d["guards"] - living_guards()
	if n > 0:
		summoned.emit(self, n)


## A Crown Guard circles its king and falls with him.
func _guard_tick(delta: float) -> void:
	if not is_instance_valid(liege) or liege.dead:
		hit(hp + 1.0, false)
		return
	orbit_a += delta * 0.8
	path_idx = liege.path_idx
	dist = liege.dist
	world = liege.world + Vector2(cos(orbit_a), sin(orbit_a)) * orbit_r
	position = board.proj(world)
	queue_redraw()


## Frederick, halted mid-trail: bolts the fire, raises Phantom Wisps, and fades.
## The Crossroads Scarecrow, planted at the edge of the light.
func planted() -> bool:
	return _plant_t > 0.0


func halted() -> bool:
	return halt_at > 0.0 and not dead and world.length() <= halt_at


func _haunt_tick(delta: float) -> void:
	_bolt = maxf(0.0, _bolt - delta)
	_bolt_t -= delta
	if _bolt_t <= 0.0:
		_bolt_t = bolt_every
		_bolt = 0.35
		zapped.emit(self)
	_summon_t -= delta
	if _summon_t <= 0.0:
		_summon_t = summon_every
		summoned.emit(self, 1)
	hit(max_hp * decay * delta, false)


## Boris's Shield Wall: up for the last shield_time of every shield_every seconds.
func shielding() -> bool:
	return shield_every > 0.0 and not dead and _shield_t >= shield_every - shield_time


func _shield_tick(delta: float) -> void:
	var was := shielding()
	_shield_t += delta
	if _shield_t >= shield_every:
		_shield_t -= shield_every
	if shielding() and not was:
		AudioDirector.play_sfx("shield_up", -4.0)


## Does Boris's buckler stop this direct hit? Callers skip the hit when true.
## Char's bolts never ask, so they always land.
func blocks() -> bool:
	if block_chance <= 0.0 or dead:
		return false
	if shielding() or randf() < block_chance:
		_clang = 0.25
		if _clang_cd <= 0.0:
			_clang_cd = 0.15
			AudioDirector.play_sfx("clang", -6.0)
		return true
	return false


## Sierra's fits and starts, hover and dive. Returns her speed multiplier (0 = still).
func _sierra_tick(delta: float) -> float:
	if diving:
		_trail.push_front(position)
		if _trail.size() > 6:
			_trail.pop_back()
		return dive_mult
	if world.length() <= hover_at:
		if _hover < 0.0:
			_hover = hover_time
			AudioDirector.play_sfx("sierra_hover", -3.0)
		_hover -= delta
		if _hover <= 0.0:
			diving = true
			AudioDirector.play_sfx("sierra_dive", -2.0)
			return dive_mult
		return 0.0
	_fit_t -= delta
	if _fit_t <= 0.0:
		_moving = not _moving
		var r: Array = go_time if _moving else stop_time
		_fit_t = Run.rng.randf_range(r[0], r[1])
	return 1.0 if _moving else 0.0


func hovering() -> bool:
	return _hover >= 0.0 and not diving


## Helio's moods: flares, angry shakes, summoning stops.
func _helio_tick(delta: float) -> void:
	for f in _flares:
		f[1] += delta
	_flares = _flares.filter(func(f): return f[1] < f[2])
	if randf() < delta * (5.0 if burning() else 2.2):   # semi-frequent dark orange wisps
		_flares.append([randf() * TAU, 0.0, randf_range(0.6, 1.0), randf_range(1.6, 2.4)])
	_rage_t = maxf(0.0, _rage_t - delta)
	_rage_cd -= delta
	if _rage_cd <= 0.0:
		_rage_cd = randf_range(2.5, 4.5) * (0.5 if burning() else 1.0)
		_rage_t = 0.6
	if _pause_t > 0.0:
		var was := _pause_t
		_pause_t -= delta
		if was > summon_pause * 0.5 and _pause_t <= summon_pause * 0.5:
			summoned.emit(self, 1 + Run.rng.randi() % 2)
		return
	if not burning() and _summon_i < summon_at.size() and progress() >= summon_at[_summon_i]:
		_summon_i += 1
		_pause_t = summon_pause
		_rage_t = summon_pause   # shakes while calling them up


func _draw() -> void:
	if smoulder_t > 0.0 and not dead:
		_draw_smoulder()
	if fear_t > 0.0 and not dead:
		_draw_fright()
	if dais_at > 0.0:
		_draw_king()
		return
	if studied > 0.0:
		_draw_horace()
		return
	if altar:
		_draw_altar()
		return
	if kind == "robert":
		_draw_robert()
		return
	if kind == "sheldon":
		_draw_sheldon()
		return
	if kind == "monty":
		_draw_monty()
		return
	if kind == "moira":
		_draw_moira()
		return
	if kind == "ana":
		_draw_ana()
		return
	if kind == "crown_guard":
		_draw_guard()
		return
	if kind == "scarecrow":
		_draw_scarecrow()
		return
	if burn_range > 0.0:
		_draw_helio()
		return
	if hover_at > 0.0:
		_draw_sierra()
		return
	if shield_every > 0.0:
		_draw_boris()
		return
	if halt_at > 0.0 or kind == "phantom_wisp":
		_draw_phantom()
		return
	if dim_range > 0.0:
		_draw_dark()
		return
	if dash_every > 0.0:
		_draw_thief()
		return
	var s: float = 15.0 * size_k * board.view_scale
	var bob: float = sin(_t * 3.0) * 4.0 * board.view_scale
	var lit: float = board.light_at(world)
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var mud := kind == "mud_wisp"
	var bell := ring_every > 0.0
	if down_t > 0.0:   # Mud Wisp down: sunk low and dim, rising as it recovers
		var k := clampf(down_t / Defs.SPIRITS[kind]["revive_time"], 0.0, 1.0)
		bob = s * 1.5 * k
		alpha *= 1.0 - 0.55 * k
		_oval(Vector2(0, 2), s * (1.0 + 0.4 * k), s * 0.3, Color("#3a2a18", 0.6 * _fade_in))
	var pulse := 1.0 + sin(_t * 4.0) * 0.06
	# Faint shadow, only visible near the fire.
	_oval(Vector2(0, 2), s * 0.7, s * 0.2, Color(0, 0, 0, 0.3 * lit * alpha))
	if scorch_t > 0.0:   # Oath of Crossfire: a smouldering ring while scorched
		draw_arc(Vector2(0, -s * 1.9 + bob), s * 1.25, 0.0, TAU, 24, Color(1.0, 0.45, 0.15, 0.7 * minf(1.0, scorch_t) * alpha), 2.5 * board.view_scale, true)
	if haste_t > 0.0:   # hastened by a toll: faint gold speed lines behind it
		var back: Vector2 = board.proj(board.path_point(path_idx, maxf(dist - 30.0, 0.0))) - position
		back = back.normalized() * s
		for k in 3:
			var o := Vector2(-back.y, back.x).normalized() * s * (k - 1) * 0.5
			var a0 := Vector2(0, -s * 1.9 + bob) + back * 1.1 + o
			draw_line(a0, a0 + back * (0.8 + 0.3 * k), Color(1.0, 0.85, 0.45, 0.45 * minf(haste_t, 1.0) * alpha), 1.6 * board.view_scale, true)
	if gnaw_t > 0.0 and is_instance_valid(gnaw_def):   # an ember tether to what it's chewing
		var to: Vector2 = gnaw_def.position - position
		var from := Vector2(0, -s * 1.9 + bob)
		var n := 8
		for i in n:
			if i % 2 == 0:
				var a := from.lerp(to, float(i) / n)
				var b := from.lerp(to, float(i + 1) / n)
				draw_line(a, b, Color(1.0, 0.48, 0.16, (0.55 + 0.35 * absf(sin(_t * 14.0))) * alpha), 3.0 * board.view_scale, true)
	if bell:
		_draw_bell(Vector2(0, -s * 1.9 + bob), s, alpha)
	# On death the ball swells and fades out.
	var grow := 1.0 + _death * 2.0
	draw_set_transform(Vector2(0, -s * 1.9 + bob), 0.0, Vector2.ONE * grow)
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.8)
	# Faded glow: a soft radial falloff around the ball.
	var mist := kind == "mist_wisp"
	var charged := kind == "charged_wisp"
	var gnaw := gnaw_reach > 0.0
	var trick := trick_pause > 0.0
	var glitch := shimmer_time > 0.0
	if glitch:   # mid-shimmer (or just hopped): steppy sideways jitter
		var g := _glitch_k()
		if g > 0.0:
			var step := floorf(_t * 18.0)
			draw_set_transform(Vector2((fposmod(sin(step * 12.9898) * 43758.5, 1.0) - 0.5) * s * 0.5 * g, -s * 1.9 + bob), 0.0, Vector2.ONE * grow)
	var gr: float = s * (3.4 if mist else 3.3 if mud else 3.0 if bell or gnaw or trick else 2.8) * pulse
	var glow_col: Color = Color("#ff9a3c") if charged else (Defs.SPIRITS[kind]["glow"] if mud or bell or gnaw or trick or glitch else col)
	if glitch:
		_draw_pixel_aura(s, glow_col, alpha)
	else:
		draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(glow_col, (0.4 if mist else 0.95 if mud else 0.8 if bell else 0.7 if charged else 0.55) * alpha))
	if mist:
		# Haze: soft puffs drifting slowly around the ball.
		for i in 5:
			var a := _t * 0.7 + TAU * i / 5.0
			var off := Vector2(cos(a), sin(a) * 0.6) * s * (0.9 + 0.25 * sin(_t * 1.3 + i))
			var pr := s * (0.9 + 0.2 * sin(_t * 2.0 + i * 1.7))
			draw_texture_rect(_glow_tex(), Rect2(off.x - pr, off.y - pr, pr * 2.0, pr * 2.0), false, Color(col, 0.45 * alpha))
	if glitch and _glitch_k() > 0.0:   # RGB-split ghosts either side
		var o := s * 0.22 * _glitch_k()
		draw_circle(Vector2(-o, 0), s, Color(1.0, 0.1, 0.8, 0.45 * alpha))
		draw_circle(Vector2(o, 0), s, Color(0.1, 0.9, 1.0, 0.45 * alpha))
	# The ball of light, brighter at its heart (fainter and see-through for mist).
	draw_circle(Vector2.ZERO, s, Color(col, (0.7 if mist else 0.95) * alpha))
	if glitch:   # white-hot heart
		draw_circle(Vector2(0, s * 0.3), s * 0.36, Color(1, 1, 1, 0.75 * alpha))
	draw_circle(Vector2(-s * 0.05, -s * 0.05), s * 0.78, Color(1, 1, 1, 0.25 * alpha))
	draw_circle(Vector2(-s * 0.42, -s * 0.48), s * 0.2, Color(1, 1, 1, 0.7 * alpha))
	if mud:
		_draw_skull(s, alpha)
	if kind == "charged_wisp":
		_draw_crackle(s, alpha)
	# Two grumpy black eyes, glancing toward the fire: ovals with the top
	# sliced off at a slant (low toward the middle) for a scowl.
	var look: Vector2 = (-world).normalized() * s * 0.07
	var ink := Color(0.04, 0.03, 0.07, alpha)
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon(Transform2D(0.0, Vector2(s, s), 0.0, Vector2(side * s * 0.34, s * 0.08) + look) * _eye(side), ink)
	if gnaw:
		_draw_teeth(s, look, alpha)
	if trick_pause > 0.0:
		_draw_jester_hat(s, alpha)
	if glitch:
		_draw_pixel_flakes(s, alpha)
	if kind == "ash_wisp":   # Ash Wisp: ember cracks through the ash and a glowing speck
		var eg := 0.7 + 0.3 * sin(_t * 5.0 + dist * 0.1)
		var ec := Color(1.0, 0.55, 0.2)
		var ep := Vector2(s * 0.38, s * 0.42)
		draw_texture_rect(_glow_tex(), Rect2(ep - Vector2.ONE * s * 0.8, Vector2.ONE * s * 1.6), false, Color(1.0, 0.45, 0.1, 0.8 * eg * alpha))
		for cr in [[Vector2(-s * 0.92, s * 0.32), Vector2(-s * 0.62, s * 0.48), Vector2(-s * 0.5, s * 0.78)],
				[ep, Vector2(s * 0.1, s * 0.62), Vector2(-s * 0.12, s * 0.78)],
				[ep, Vector2(s * 0.72, s * 0.18), Vector2(s * 0.86, -s * 0.12)]]:
			draw_polyline(PackedVector2Array(cr), Color(ec, 0.35 * eg * alpha), maxf(2.0, s * 0.2), true)
			draw_polyline(PackedVector2Array(cr), Color(1.0, 0.8, 0.45, 0.95 * eg * alpha), maxf(1.0, s * 0.07), true)
		draw_circle(ep, s * 0.17, Color(1.0, 0.82, 0.5, eg * alpha))
	if kind == "sun_ray":   # furious brows
		for side in [-1.0, 1.0]:
			draw_line(Vector2(side * s * 0.62, -s * 0.36) + look, Vector2(side * s * 0.08, -s * 0.08) + look, ink, maxf(2.0, s * 0.16))
	draw_set_transform(Vector2.ZERO)
	if _arc > 0.0 and not dead:
		_draw_arc(Vector2(0, -s * 1.9 + bob), board.proj(Vector2.ZERO) - position, s, alpha)
	# Health bar once hurt.
	if hp < max_hp and not dead:
		var w := s * 2.0
		var y: float = -s * 3.4 + bob
		draw_rect(Rect2(-w / 2, y, w, 4), Color(0, 0, 0, 0.6 * alpha))
		draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0, 1), 4), Color(1.0, 0.7, 0.3, alpha))


## Glitchy Wisp: how hard it's glitching (1 while shimmering, fading after a hop).
func _glitch_k() -> float:
	if _shim_t > 0.0:
		return 1.0
	return clampf(1.0 - _hop_fx / 0.5, 0.0, 1.0)


## A faint aura of square pixels on a grid, fading out from the ball and
## flickering cell by cell. Baked into a handful of frames (one draw each)
## so a crowd of Glitchy Wisps stays cheap.
func _draw_pixel_aura(s: float, gc: Color, alpha: float) -> void:
	var frames := _pixel_frames(gc)
	var r := s * 2.4 * (1.0 + 1.0 / 7.0)   # the grid reaches half a cell past the edge
	var tex: Texture2D = frames[int(floorf(_t * 8.0) + get_instance_id()) % frames.size()]
	draw_texture_rect(tex, Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(1, 1, 1, alpha))


static var _px_cache := {}

static func _pixel_frames(gc: Color) -> Array:
	var key := gc.to_html()
	if _px_cache.has(key):
		return _px_cache[key]
	var frames := []
	var n := 7               # cells each side of the middle (2.4 / 0.32)
	var cell := 8            # pixels per cell in the baked image
	var size := (2 * n + 1) * cell
	for f in 8:
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for gx in range(-n, n + 1):
			for gy in range(-n, n + 1):
				var d := Vector2(gx, gy).length() * 0.32 / 2.4
				var h := fposmod(sin(gx * 12.99 + gy * 78.23 + f * 3.1) * 43758.5, 1.0)
				if d > 1.0 or d < 0.35 or h < 0.5:   # sparse: about half the cells lit at a time
					continue
				var a := (1.0 - d) * (1.0 - d) * (0.5 + 0.5 * h)
				var c: Color = gc if h > 0.62 else Color(1, 1, 0.4)
				c.a = a * 0.55
				var x0 := (gx + n) * cell + 1
				var y0 := (gy + n) * cell + 1
				img.fill_rect(Rect2i(x0, y0, cell - 2, cell - 2), c)
		frames.append(ImageTexture.create_from_image(img))
	_px_cache[key] = frames
	return frames


static var _eyes := {}

## A Wisp's scowling eye at unit size: an oval with the top sliced off at a
## slant (low toward the middle). side -1 left, 1 right.
static func _eye(side: float) -> PackedVector2Array:
	if not _eyes.has(side):
		var pts := PackedVector2Array()
		for i in 28:
			var t := TAU * i / 28.0
			var p := Vector2(cos(t) * 0.16, sin(t) * 0.22)
			# Cut line: y = -0.02 at the inner edge, -0.26 at the outer edge.
			p.y = maxf(p.y, lerpf(-0.02, -0.26, (side * p.x / 0.16 + 1.0) / 2.0))
			pts.append(p)
		_eyes[side] = pts
	return _eyes[side]


## A few square pixels breaking off and drifting up and away, in neon yellow,
## green and white.
func _draw_pixel_flakes(s: float, alpha: float) -> void:
	var cols := [Color("#f4ff3a"), Color("#39ff8a"), Color.WHITE]
	for i in 8:
		var life := 1.6
		var f := fposmod(_t / life + i / 8.0, 1.0)
		var ang := i * 2.4 + floorf(_t / life + i / 6.0) * 1.7
		var p := Vector2(cos(ang), sin(ang) * 0.7 - 0.6) * s * (1.0 + 1.6 * f)
		var sz := s * 0.26 * (1.0 - f * 0.5)
		p = (p / (s * 0.25)).floor() * s * 0.25   # snap to a coarse grid
		draw_rect(Rect2(p - Vector2.ONE * sz * 0.5, Vector2.ONE * sz), Color(cols[i % 3], (1.0 - f) * 0.9 * alpha))


## Trickster Wisp: a floppy three-pointed jester's hat (purple, lime, gold
## prongs over a striped band) with a little bell on each tip. The prongs bob;
## they jingle hard while it's flipping a gate.
func _draw_jester_hat(s: float, alpha: float) -> void:
	var jig := 3.0 if _trick_t > 0.0 else 1.0
	var cols := [Color("#8b4dff"), Color("#7be04a"), Color("#ffc93a")]
	var y0 := -s * 0.72
	# Prongs: left, middle, right. Each is a curved fat triangle ending in a bell.
	var specs := [[-0.78, -0.12, Vector2(-1.45, -1.55)], [-0.32, 0.32, Vector2(0.0, -2.05)], [0.12, 0.78, Vector2(1.45, -1.55)]]
	for i in 3:
		var sp: Array = specs[i]
		var sway := sin(_t * 3.2 * jig + i * 1.9) * 0.12 * jig
		var tip: Vector2 = (sp[2] + Vector2(sway, absf(sway) * 0.5)) * s
		var a := Vector2(sp[0] * s, y0)
		var b := Vector2(sp[1] * s, y0)
		var mid := (a + b) * 0.5
		var pts := PackedVector2Array()
		for k in 9:   # left edge up to the tip, bowed outward
			var f := k / 8.0
			pts.append(a.lerp(tip, f) + (a - mid).normalized() * sin(f * PI) * s * 0.12)
		for k in range(7, -1, -1):
			var f := k / 8.0
			pts.append(b.lerp(tip, f) + (b - mid).normalized() * sin(f * PI) * s * 0.12)
		draw_colored_polygon(pts, Color(cols[i], alpha))
		draw_circle(tip, s * 0.17, Color(1.0, 0.86, 0.3, alpha))
		draw_circle(tip + Vector2(-s * 0.05, -s * 0.05), s * 0.06, Color(1, 1, 1, 0.8 * alpha))
	# Striped band across the brow.
	var band := PackedVector2Array([Vector2(-0.86 * s, y0 - s * 0.04), Vector2(0.86 * s, y0 - s * 0.04), Vector2(0.8 * s, y0 + s * 0.2), Vector2(-0.8 * s, y0 + s * 0.2)])
	draw_colored_polygon(band, Color("#2b1d4a", alpha))
	for k in 6:
		var x := lerpf(-0.74, 0.74, k / 5.0) * s
		draw_circle(Vector2(x, y0 + s * 0.08), s * 0.07, Color(cols[k % 3], alpha))


## Gnawing Wisp: a jagged mouth of ember-orange teeth under its eyes. It
## chomps (opens and shuts fast) while chewing a defense.
func _draw_teeth(s: float, look: Vector2, alpha: float) -> void:
	var open := 0.0
	if gnaw_t > 0.0:
		open = absf(sin(_t * 14.0))
	var c := Vector2(0, s * 0.48) + look
	var w := s * 0.62
	var gap := s * (0.06 + 0.22 * open)
	draw_rect(Rect2(c.x - w / 2, c.y - gap / 2, w, gap), Color(0.06, 0.02, 0.02, alpha))
	var n := 4
	for row in [-1.0, 1.0]:
		for i in n:
			var x0 := c.x - w / 2 + w * i / n
			var x1 := x0 + w / n
			var base: float = c.y + row * gap / 2
			var tip: Vector2 = Vector2((x0 + x1) / 2, base - row * s * 0.17)
			draw_colored_polygon(PackedVector2Array([Vector2(x0, base), Vector2(x1, base), tip]), Color(1.0, 0.55, 0.2, alpha))


## Carl, the Dark Wisp: a big black ball with a faint lavender glow, white and
## purple swirls that wrap around it every few seconds, and a dim circle on the
## ground that bobs up and down with him.
## Bellringer: a small bronze bell hung on a cord under the ball. It swings
## hard when it tolls, and rings of sound spread out to ring_range.
func _draw_bell(ball: Vector2, s: float, alpha: float) -> void:
	var vs: float = board.view_scale
	var swing := sin(_t * 2.0) * 0.12 + (sin(_toll * 18.0) * 0.6 * exp(-_toll * 2.5) if _toll < 2.0 else 0.0)
	var top := ball + Vector2(0, s * 0.9)
	var dir := Vector2(sin(swing), cos(swing))
	var nrm := Vector2(dir.y, -dir.x)
	var cord := top + dir * s * 0.55
	draw_line(top, cord, Color(0.25, 0.18, 0.1, 0.8 * alpha), 1.4 * vs, true)
	var h := s * 0.95
	var w := s * 0.55
	var bronze := Color("#b8862e")
	var pts := PackedVector2Array()
	for k in 9:   # dome
		var a := PI * k / 8.0
		pts.append(cord + dir * (h * 0.38 - sin(a) * h * 0.38) + nrm * cos(a) * w * 0.55)
	pts.append(cord + dir * h * 0.85 - nrm * w * 0.72)
	pts.append(cord + dir * h - nrm * w)
	pts.append(cord + dir * h + nrm * w)
	pts.append(cord + dir * h * 0.85 + nrm * w * 0.72)
	pts.reverse()
	draw_colored_polygon(pts, Color(bronze, alpha))
	draw_line(cord + dir * h * 0.7 - nrm * w * 0.6, cord + dir * h * 0.7 + nrm * w * 0.6, Color(bronze.lightened(0.35), 0.8 * alpha), 1.4 * vs, true)
	draw_line(cord + dir * h * 0.2 + nrm * w * 0.25, cord + dir * h * 0.75 + nrm * w * 0.5, Color(1, 0.95, 0.75, 0.6 * alpha), 1.2 * vs, true)
	draw_circle(cord + dir * h * 1.08 - nrm * sin(swing * 2.0) * w * 0.3, s * 0.13, Color(bronze.darkened(0.4), alpha))
	if _toll < 1.2:   # sound rings spreading from the bell
		var R: float = Defs.SPIRITS[kind]["ring_range"] * vs
		for k in 2:
			var f := clampf((_toll - k * 0.18) / 1.0, 0.0, 1.0)
			if f <= 0.0 or f >= 1.0:
				continue
			var rr := R * f
			draw_arc(Vector2(0, -s * 0.2), rr, 0.0, TAU, 40, Color(1.0, 0.86, 0.5, 0.5 * (1.0 - f) * alpha), 2.0 * vs, true)


## Smouldering: a few sparks rising off the spirit.
## Mud Wisp: a faint skull outline in the light around its face (cranium,
## cheekbones narrowing to a jaw, a nose notch and a row of teeth).
func _draw_skull(s: float, alpha: float) -> void:
	var c := Color("#5a3f22", 0.35 * alpha)
	var w: float = 1.4 * board.view_scale
	draw_arc(Vector2(0, -s * 0.12), s * 0.62, PI * 1.08, PI * 1.92 + PI, 28, c, w, true)
	var jl := Vector2(-s * 0.36, s * 0.5)
	var jr := Vector2(s * 0.36, s * 0.5)
	var segs := PackedVector2Array([Vector2(-s * 0.6, s * 0.18), jl, Vector2(s * 0.6, s * 0.18), jr,
		jl, Vector2(-s * 0.24, s * 0.66), jr, Vector2(s * 0.24, s * 0.66),
		Vector2(-s * 0.24, s * 0.66), Vector2(s * 0.24, s * 0.66),
		Vector2(-s * 0.08, s * 0.38), Vector2(0, s * 0.27), Vector2(s * 0.08, s * 0.38), Vector2(0, s * 0.27)])
	for i in 4:
		var x := lerpf(-0.18, 0.18, i / 3.0) * s
		segs.append(Vector2(x, s * 0.5))
		segs.append(Vector2(x, s * 0.66))
	draw_multiline(segs, c, w)   # one batch instead of a dozen lines


## The Crossroads Scarecrow: it comes on its own post, hopping, the stake
## gouging the dirt, roots dragging behind. Sack head lumpy and tilted, one
## eye a torn hole and one a squint, both burning sickly green; a grin
## stitched too wide and hanging open; twig fingers far too long. Planted,
## the stake bites in, its arms spread, its fingers reach, and a ring of
## dread spreads over the ground round it. Lit by the fire on the side that
## faces it, by the moon on its upper left; a contact shadow and a long
## moon shadow falling right.
func _draw_scarecrow() -> void:
	var vs: float = board.view_scale
	var s: float = 15.0 * size_k * vs
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var lit: float = maxf(board.light_at(world), 0.15)
	var warm := -signf(position.x - board.proj(Vector2.ZERO).x)   # screen side facing the fire
	var moon := Color(0.78, 0.84, 1.0)
	var sick := Color("#c8e05a")
	var fire := Color("#ffb35a")
	var wood := Color("#1c1510").lerp(Color("#5a4632"), lit)
	var coat := Color("#141010").lerp(Color("#3e322a"), lit)
	var burlap := Color("#2a2418").lerp(Color("#7a6644"), lit)
	var straw := Color("#5a4a28").lerp(Color("#b8975a"), lit)
	var stand := planted()
	var dread_k := clampf(minf(_plant_t, plant_time - _plant_t) * 3.0, 0.0, 1.0) if stand else 0.0
	if stand:   # the ring of dread on the ground: where defenses falter
		var rx: float = (board.proj(world + Vector2(dread_range, 0)) - position).x
		var ry: float = (board.proj(world + Vector2(0, dread_range)) - position).y
		var pulse := 0.5 + 0.5 * sin(_t * 3.0)
		_oval(Vector2.ZERO, rx, ry, Color(0.05, 0.07, 0.02, 0.22 * dread_k * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, ry / rx))
		draw_arc(Vector2.ZERO, rx, 0.0, TAU, 48, Color(0.02, 0.03, 0.01, 0.6 * dread_k * alpha), 6.0 * vs, true)
		draw_arc(Vector2.ZERO, rx, 0.0, TAU, 48, Color(sick, (0.35 + 0.3 * pulse) * dread_k * alpha), 2.0 * vs, true)
		for k in 6:   # cracks of dark creeping in from the ring
			var a := TAU * k / 6.0 + _t * 0.15
			var p0 := Vector2(cos(a), sin(a)) * rx
			var p1 := p0 * (0.75 - 0.08 * sin(_t * 2.0 + k))
			draw_line(p0, p1, Color(0.02, 0.03, 0.01, 0.5 * dread_k * alpha), 2.0 * vs, true)
		draw_set_transform(Vector2.ZERO)
	var hop := 0.0 if stand else absf(sin(_t * 5.5)) * s * 0.45   # it hops on its stake
	var lean := 0.0
	if _lurch_t > 0.0:
		lean = 0.28 * signf(board.proj(Vector2.ZERO).x - position.x + 0.01)
	var H := s * 4.6
	# Shadows: the contact shadow, then a long moon shadow falling right.
	_oval(Vector2(0, 2), s * (0.9 - hop / s * 0.4), s * 0.25, Color(0, 0, 0, 0.5 * alpha))
	draw_line(Vector2(0, 1), Vector2(H * 0.55, H * 0.12), Color(0, 0, 0, 0.22 * alpha), s * 0.35, true)
	draw_line(Vector2(H * 0.3, H * 0.07), Vector2(H * 0.48, H * 0.02), Color(0, 0, 0, 0.18 * alpha), s * 0.3, true)
	_oval(Vector2(H * 0.58, H * 0.13), s * 0.6, s * 0.22, Color(0, 0, 0, 0.18 * alpha))
	if stand:   # the stake bitten into the dirt
		_oval(Vector2(0, 1), s * 0.45, s * 0.14, Color(0.08, 0.06, 0.04, 0.8 * alpha))
	draw_set_transform(Vector2(0, -hop), lean, Vector2.ONE)
	var col_k := 0.8 if _flash > 0.0 else 0.0   # struck: blanched for an instant
	# Roots dragging behind it, wet and black.
	for k in 4:
		var pts := PackedVector2Array()
		var dir := (-1.0 if k < 2 else 1.0) * (0.6 + 0.3 * (k % 2))
		for j in 7:
			var u := j / 6.0
			pts.append(Vector2(dir * s * 1.3 * u + sin(_t * 2.0 + k * 2.0 + u * 5.0) * s * 0.12,
				hop - s * 0.35 * (1.0 - u) + u * s * (0.28 if k % 2 == 0 else 0.08) + sin(u * PI) * s * 0.08))   # out from under the hem, down into the dirt
		draw_polyline(pts, Color(0.03, 0.03, 0.03, alpha), s * (0.14 - 0.05 * (k % 2)), true)
	# The stake.
	var top := Vector2(0, -H * 0.62)
	draw_line(Vector2(0, 0), top, wood.lerp(Color.WHITE, col_k), s * 0.2)
	draw_line(Vector2(-s * 0.07, 0), top + Vector2(-s * 0.07, 0), Color(moon, 0.25 * alpha), maxf(1.0, s * 0.05))
	# The coat, ragged at the hem, stirring.
	var arm_y := -H * 0.62
	var hem := PackedVector2Array()
	for k in 11:
		var u := k / 10.0
		var x := lerpf(s * 1.05, -s * 1.05, u)
		hem.append(Vector2(x + sin(_t * 2.0) * s * 0.06, -H * 0.2 + (s * 0.22 if k % 2 == 0 else -s * 0.1) + sin(_t * 3.0 + k) * s * 0.05))
	var coat_poly := PackedVector2Array([Vector2(-s * 0.85, arm_y - s * 0.1), Vector2(s * 0.85, arm_y - s * 0.1)])
	coat_poly.append_array(hem)
	draw_colored_polygon(coat_poly, Color(coat.lerp(Color.WHITE, col_k), alpha))
	var shade_side := -warm if warm != 0.0 else 1.0   # the side turned from the fire, in shadow
	draw_colored_polygon(PackedVector2Array([Vector2(0, arm_y), Vector2(shade_side * s * 0.85, arm_y - s * 0.1), hem[0 if shade_side > 0.0 else 10], hem[2 if shade_side > 0.0 else 8], Vector2(shade_side * s * 0.2, -H * 0.22)]), Color(0, 0, 0, 0.3 * alpha))
	if warm != 0.0:   # firelight up its near flank
		draw_line(Vector2(warm * s * 0.85, arm_y - s * 0.05), hem[10 if warm < 0.0 else 0], Color(fire, 0.35 * lit * alpha), maxf(1.2, s * 0.08), true)
	draw_line(Vector2(-s * 0.85, arm_y - s * 0.1), hem[10], Color(moon, 0.2 * alpha), maxf(1.0, s * 0.05), true)
	draw_line(Vector2(s * 0.05, arm_y + s * 0.1), Vector2(s * 0.1, -H * 0.24), Color(0, 0, 0, 0.6 * alpha), maxf(1.0, s * 0.06))   # the coat's dark opening
	draw_rect(Rect2(Vector2(-s * 0.6, -H * 0.42), Vector2(s * 0.35, s * 0.3)), Color(burlap.darkened(0.3), alpha))   # a patch
	# Arms out along the crossbar: sleeves, straw at the cuffs, fingers far too long.
	var reach := 1.0 + 0.5 * dread_k   # planted, the fingers stretch toward you
	for side in [-1.0, 1.0]:
		var cuff := Vector2(side * s * 1.85, arm_y + s * 0.05)
		draw_line(Vector2(side * s * 0.6, arm_y), cuff, Color(coat.lerp(Color.WHITE, col_k), alpha), s * 0.5, true)
		draw_line(Vector2(side * s * 0.6, arm_y - s * 0.22), cuff + Vector2(0, -s * 0.22), Color(moon, 0.15 * alpha), maxf(1.0, s * 0.05), true)
		for j in 5:   # straw bursting from the cuff
			var d := Vector2(side, 0).rotated(side * (-0.7 + j * 0.35) + sin(_t * 3.0 + j) * 0.1)
			draw_line(cuff, cuff + d * s * (0.4 + 0.15 * (j % 2)), Color(straw, alpha), maxf(1.0, s * 0.06), true)
		for j in 3:   # three jointed twig fingers, curling
			var p := cuff + Vector2(side * s * 0.25, s * 0.08)
			var ang: float = (0.0 if side > 0.0 else PI) + side * (0.35 + j * 0.4) + sin(_t * 1.6 + j * 1.3) * 0.15
			var q := p + Vector2.from_angle(ang) * s * 0.55 * reach
			var r := q + Vector2.from_angle(ang + side * 0.8) * s * 0.45 * reach
			var t2 := r + Vector2.from_angle(ang + side * 1.5) * s * 0.25 * reach
			draw_polyline(PackedVector2Array([p, q, r, t2]), Color(0.1, 0.08, 0.06, alpha), maxf(1.2, s * 0.08), true)
	# A crow that won't leave it, hunched on one arm.
	var cw := Vector2(s * 1.4, arm_y - s * 0.35)
	_oval(cw, s * 0.3, s * 0.2, Color(0.04, 0.04, 0.05, alpha))
	draw_circle(cw + Vector2(s * 0.25, -s * 0.2), s * 0.15, Color(0.04, 0.04, 0.05, alpha))
	draw_circle(cw + Vector2(s * 0.3, -s * 0.22), s * 0.04, Color(sick, 0.8 * alpha))
	# The head: a lumpy sack, tilted, twitching (worse while it stares).
	var tw := 0.0
	var cyc := fmod(_t + get_instance_id() % 7, 3.1 if stand else 5.0)
	if cyc < 0.25:
		tw = sin(cyc * 50.0) * (0.25 if stand else 0.12)
	var hc := Vector2(0, -H * 0.84)
	draw_set_transform(Vector2(0, -hop) + hc.rotated(lean), lean - 0.32 + sin(_t * 0.4) * 0.05 + tw, Vector2.ONE)
	var hr := s * 0.66
	var lump := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20.0
		var rr := 1.0 + 0.09 * sin(a * 3.0 + 1.0) + 0.07 * sin(a * 5.0) + (0.13 if a > 0.3 and a < 1.6 else 0.0)
		lump.append(Vector2(cos(a), sin(a) * 1.15) * hr * rr)
	draw_colored_polygon(lump, Color(burlap.darkened(0.35).lerp(Color.WHITE, col_k), alpha))
	_oval(Vector2(-hr * 0.12, -hr * 0.12), hr * 0.85, hr * 0.92, Color(burlap.lerp(Color.WHITE, col_k), alpha))
	_oval(Vector2(-hr * 0.45, -hr * 0.5), hr * 0.35, hr * 0.3, Color(moon, 0.15 * alpha))   # moon on its crown
	_oval(Vector2(hr * 0.4, hr * 0.25), hr * 0.5, hr * 0.6, Color(0, 0, 0, 0.3 * alpha))   # shade under the bulge
	var burn := 1.0 + 1.2 * dread_k
	var look := sin(_t * 0.7) * hr * 0.06
	_oval(Vector2(-hr * 0.42, -hr * 0.2), hr * 0.3, hr * 0.28, Color(0.03, 0.02, 0.02, alpha))   # the torn eye
	draw_line(Vector2(-hr * 0.62, 0), Vector2(-hr * 0.72, hr * 0.35), Color(0.03, 0.02, 0.02, alpha), maxf(1.0, s * 0.07), true)
	draw_circle(Vector2(-hr * 0.42 + look, -hr * 0.17), hr * 0.22 * burn, Color(sick, 0.18 * alpha))
	draw_circle(Vector2(-hr * 0.42 + look, -hr * 0.17), hr * 0.08, Color(sick, alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(hr * 0.08, -hr * 0.6), Vector2(hr * 0.52, -hr * 0.65), Vector2(hr * 0.48, -hr * 0.47), Vector2(hr * 0.12, -hr * 0.48)]), Color(0.03, 0.02, 0.02, alpha))   # the squint
	draw_circle(Vector2(hr * 0.3 + look * 0.6, -hr * 0.55), hr * 0.16 * burn, Color(sick, 0.18 * alpha))
	draw_circle(Vector2(hr * 0.3 + look * 0.6, -hr * 0.55), hr * 0.06, Color(sick, alpha))
	var upper := PackedVector2Array()   # the grin: torn up toward the squint, hanging open
	var lower := PackedVector2Array()
	var gape := 0.6 + 0.4 * sin(_t * 1.4) + 0.6 * dread_k
	for k in 9:
		var u := k / 8.0
		var y := hr * (0.25 + sin(u * PI) * 0.18 - pow(u, 3.0) * 0.7)
		upper.append(Vector2(hr * (-0.8 + 1.5 * u), y))
		lower.append(Vector2(hr * (-0.8 + 1.5 * u), y + hr * (0.25 - 0.2 * u) * gape))
	var mouth := upper.duplicate()
	for k in range(8, -1, -1):
		mouth.append(lower[k])
	draw_colored_polygon(mouth, Color(0.02, 0.01, 0.01, alpha))
	draw_polyline(upper, Color(0.08, 0.06, 0.04, alpha), maxf(1.0, s * 0.07), true)
	for k in range(1, 8, 2):   # stitches of no two lengths
		var hl := hr * (0.1 + fmod(k * 0.37, 0.12))
		draw_line(upper[k] + Vector2(0, -hl), lower[k] + Vector2(0, hl * 0.5), Color(0.16, 0.12, 0.08, alpha), maxf(1.0, s * 0.05))
	draw_line(Vector2(-hr * 0.7, hr * 0.95), Vector2(hr * 0.6, hr * 1.0), Color(0.22, 0.17, 0.12, alpha), maxf(1.5, s * 0.14), true)   # the rope at its neck
	for k in 4:
		draw_line(Vector2(hr * (-0.35 + 0.22 * k), hr * 1.0), Vector2(hr * (-0.45 + 0.3 * k), hr * (1.35 + 0.12 * (k % 2))), Color(straw, alpha), maxf(1.0, s * 0.06), true)
	var brim := PackedVector2Array([Vector2(-hr * 1.35, -hr * 0.95), Vector2(hr * 1.35, -hr * 1.05), Vector2(hr * 1.1, -hr * 0.8), Vector2(-hr * 1.1, -hr * 0.75)])
	draw_colored_polygon(brim, Color(0.07, 0.06, 0.06, alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(-hr * 0.6, -hr * 0.95), Vector2(-hr * 0.5, -hr * 1.75), Vector2(hr * 0.25, -hr * 1.95), Vector2(hr * 0.6, -hr * 1.0)]), Color(0.09, 0.08, 0.07, alpha))
	draw_line(brim[0], brim[1], Color(moon, 0.25 * alpha), maxf(1.0, s * 0.05), true)
	draw_set_transform(Vector2.ZERO)
	# Health bar once hurt, above the hat.
	if hp < max_hp and not dead:
		var w := s * 2.4
		var y := -H - s * 0.9 - hop
		draw_rect(Rect2(-w / 2, y, w, 4), Color(0, 0, 0, 0.6 * alpha))
		draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0, 1), 4), Color(sick, alpha))


## Hollow Watcher: the moment it sees: a cold ring bursting off it, shiver
## marks either side, and a few wisps of straw flung back the way it came.
func _draw_fright() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var total := Defs.WATCHER_FLINCH if boss else Defs.WATCHER_FEAR
	var e := clampf(1.0 - fear_t / total, 0.0, 1.0)   # 0 at the scare .. 1 as it turns back
	var burst := clampf(e * 4.0, 0.0, 1.0)
	var vs: float = board.view_scale
	if burst < 1.0:   # the cold of what it saw, bursting off it, the Watcher's sickly green
		draw_arc(Vector2.ZERO, s * (1.2 + 1.8 * burst), 0.0, TAU, 28, Color(0.05, 0.06, 0.03, 0.55 * (1.0 - burst)), 5.0 * vs, true)
		draw_arc(Vector2.ZERO, s * (1.2 + 1.8 * burst), 0.0, TAU, 28, Color(0.78, 0.88, 0.35, 0.9 * (1.0 - burst)), 2.2 * vs, true)
	var a := 1.0 - e
	var sh: float = sin(_t * 60.0) * 1.8 * vs
	for side in [-1.0, 1.0]:   # shiver marks, dark with a pale edge so they read on any glow
		for k in 2:
			var c := Vector2(side * s * (1.45 + 0.4 * k) + sh, -s * 0.15)
			var a0 := PI * (0.7 if side < 0.0 else -0.3)
			var a1 := PI * (1.3 if side < 0.0 else 0.3)
			draw_arc(c, s * (0.5 + 0.2 * k), a0, a1, 7, Color(0.05, 0.04, 0.06, 0.8 * a), 3.2 * vs, true)
			draw_arc(c, s * (0.5 + 0.2 * k), a0, a1, 7, Color(0.85, 0.92, 0.6, 0.85 * a), 1.3 * vs, true)
	for k in 5:   # straw flung loose
		var d := Vector2.from_angle(-PI * 0.5 + (k - 2.0) * 0.6)
		var p := d * s * (1.0 + 2.4 * burst) + Vector2(0, s * e * 1.5)
		draw_line(p, p + d.rotated(0.7) * 7.0 * vs, Color(0.2, 0.14, 0.05, 0.9 * a), 3.0 * vs, true)
		draw_line(p, p + d.rotated(0.7) * 7.0 * vs, Color(0.86, 0.7, 0.36, a), 1.6 * vs, true)


func _draw_smoulder() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var a := clampf(smoulder_t, 0.0, 1.0)
	for k in 4:
		var u := fmod(_t * 1.3 + k * 0.25, 1.0)
		var p := Vector2(sin(_t * 2.0 + k * 1.7) * s * 0.6, s * 0.3 - u * s * 1.8)
		draw_circle(p, (2.2 - 1.4 * u) * board.view_scale, Color(1.0, 0.55 + 0.3 * u, 0.2, (1.0 - u) * 0.85 * a))


func _draw_dark() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var lav := Color("#b9a3ff")
	# The dimming circle on the ground, centred on aura_center().
	if not dead:
		var c: Vector2 = aura_center()
		var ring := PackedVector2Array()
		for i in 49:
			var a := TAU * i / 48.0
			ring.append(board.proj(c + Vector2(cos(a), sin(a)) * dim_range) - position)
		draw_colored_polygon(ring, Color(0.05, 0.02, 0.12, 0.28 * alpha))
		draw_polyline(ring, Color(lav, 0.35 * alpha), 2.0, true)
	# The body rides the same bob (screen up = back on the ground).
	var lift: float = (board.proj(aura_center()) - position).y
	var y0: float = -s * 1.9 + lift
	_oval(Vector2(0, 2), s * 0.7, s * 0.2, Color(0, 0, 0, 0.35 * alpha))
	var grow := 1.0 + _death * 2.0
	draw_set_transform(Vector2(0, y0), 0.0, Vector2.ONE * grow)
	var pulse := 1.0 + sin(_t * 2.0) * 0.05
	var gr: float = s * 2.4 * pulse
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(lav, 0.32 * alpha))
	var body := Color(base_color, 0.97 * alpha)
	if _flash > 0.0:
		body = body.lerp(Color(lav, alpha), 0.6)
	draw_circle(Vector2.ZERO, s, body)
	draw_arc(Vector2.ZERO, s, 0, TAU, 48, Color(lav, 0.45 * alpha), 2.0, true)
	draw_circle(Vector2(-s * 0.4, -s * 0.45), s * 0.13, Color(lav, 0.35 * alpha))
	# Swirls: every ~4s, white and purple streaks wrap round him and fade.
	var cyc := fmod(_t, 4.0) / 4.0
	var sw := clampf(sin(cyc * PI) * 1.6 - 0.3, 0.0, 1.0)
	if sw > 0.0:
		for i in 2:
			var col := Color.WHITE if i == 0 else Color("#9b6bff")
			var rot := _t * 2.4 + PI * i
			var pts := PackedVector2Array()
			for j in 18:
				var a := rot + j * 0.16
				var r := s * (1.15 + 0.12 * sin(j * 0.5 + _t))
				pts.append(Vector2(cos(a) * r, sin(a) * r * 0.45))
			draw_polyline(pts, Color(col, 0.75 * sw * alpha), maxf(2.0, s * 0.09), true)
	# Pale glowing eyes with the same scowl as every Wisp.
	var look: Vector2 = (-world).normalized() * s * 0.07
	var eye := Color("#e9e0ff", alpha)
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon(Transform2D(0.0, Vector2(s, s), 0.0, Vector2(side * s * 0.34, s * 0.08) + look) * _eye(side), eye)
	draw_set_transform(Vector2.ZERO)
	# (Boss health shows in the HUD boss bar.)


## The Lantern Thief: a quick gold Wisp in a dark bandit's mask, with a pilfered
## lantern swinging below him. Mid-dash he leaves golden afterimages, and a ring
## shows how far his snuffing reaches.
func _draw_thief() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var bob: float = sin(_t * 5.0) * 3.0 * board.view_scale
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.8)
	var dash := dashing() and not dead
	# Afterimages along the trail.
	for i in _trail.size():
		var off: Vector2 = _trail[i] - position
		draw_circle(off + Vector2(0, -s * 1.9), s * (0.9 - i * 0.1), Color(col, 0.22 * (1.0 - i / 6.0) * alpha))
	if dash:   # snuff reach on the ground
		var ring := PackedVector2Array()
		for i in 41:
			var a := TAU * i / 40.0
			ring.append(board.proj(world + Vector2(cos(a), sin(a)) * snuff_range) - position)
		draw_polyline(ring, Color(col, 0.35 * alpha), 2.0, true)
	_oval(Vector2(0, 2), s * 0.7, s * 0.2, Color(0, 0, 0, 0.3 * alpha))
	var grow := 1.0 + _death * 2.0
	# Leans forward when dashing.
	draw_set_transform(Vector2(0, -s * 1.9 + bob), 0.25 if dash else 0.0, Vector2.ONE * grow)
	var gr: float = s * (3.2 if dash else 2.6)
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(col, 0.55 * alpha))
	# Stolen lantern swinging under him.
	var sw := sin(_t * 4.0) * 0.4
	var lp := Vector2(sin(sw), cos(sw)) * s * 1.35
	draw_line(Vector2(0, s * 0.8), lp, Color(0.2, 0.15, 0.1, alpha), 2.0, true)
	draw_rect(Rect2(lp + Vector2(-s * 0.18, 0), Vector2(s * 0.36, s * 0.42)), Color(0.25, 0.18, 0.1, alpha))
	draw_circle(lp + Vector2(0, s * 0.21), s * 0.12, Color("#fff0b0", alpha))
	draw_circle(Vector2.ZERO, s, Color(col, 0.95 * alpha))
	draw_circle(Vector2(-s * 0.42, -s * 0.48), s * 0.2, Color(1, 1, 1, 0.6 * alpha))
	# Bandit's mask: a dark band across the eyes, tails flapping behind.
	var mask := Color(0.12, 0.08, 0.1, alpha)
	draw_rect(Rect2(-s, -s * 0.12, s * 2.0, s * 0.42), mask)
	var flap := sin(_t * 9.0) * s * 0.1
	draw_colored_polygon(PackedVector2Array([Vector2(s * 0.9, -s * 0.05), Vector2(s * 1.55, -s * 0.2 + flap), Vector2(s * 1.5, s * 0.15 + flap), Vector2(s * 0.9, s * 0.25)]), mask)
	# Narrow sly eyes in the mask.
	var look: Vector2 = (-world).normalized() * s * 0.06
	for side in [-1.0, 1.0]:
		var c := Vector2(side * s * 0.36, s * 0.09) + look
		draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.17, 0), c + Vector2(s * 0.17, -side * s * 0.05), c + Vector2(0, s * 0.08)]), Color("#fff6d8", alpha))
	draw_set_transform(Vector2.ZERO)


## Helio, the Midnight Sun: a big yellow ball in an orange glow, dark orange
## wisps curling off him, furious slanted eyes under heavy brows. He shakes with
## rage now and then (all through a summoning stop, and more often when searing).
func _draw_helio() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var bob: float = sin(_t * 2.2) * 3.0 * board.view_scale
	var shake := Vector2.ZERO
	if _rage_t > 0.0 and not dead:
		shake = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * s * 0.07
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.8)
	var sear := burning()
	_oval(Vector2(0, 2), s * 0.75, s * 0.22, Color(0, 0, 0, 0.3 * alpha))
	var grow := 1.0 + _death * 2.0
	draw_set_transform(Vector2(0, -s * 1.7 + bob) + shake, 0.0, Vector2.ONE * grow)
	var pulse := 1.0 + sin(_t * (7.0 if sear else 3.0)) * 0.06
	var gr: float = s * (3.6 if sear else 3.0) * pulse
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(1.0, 0.55, 0.12, (0.85 if sear else 0.65) * alpha))
	# Dark orange sun rays: straight tapered spikes that shoot out from his rim,
	# stretch, and fade, turning slowly with him.
	for f in _flares:
		var k: float = f[1] / f[2]
		var a: float = f[0] + _t * 0.15
		var dir := Vector2(cos(a), sin(a))
		var side := dir.orthogonal()
		var tip: float = s * (1.15 + (f[3] - 0.7) * sqrt(k))   # shoots out fast, then eases
		var fa := sin(k * PI) * alpha
		var w := s * 0.2
		# Soft outer glow, then the ray itself, then a bright core line.
		draw_colored_polygon(PackedVector2Array([dir * s * 0.85 + side * w * 1.8, dir * (tip + s * 0.15), dir * s * 0.85 - side * w * 1.8]), Color(1.0, 0.5, 0.1, 0.22 * fa))
		draw_colored_polygon(PackedVector2Array([dir * s * 0.9 + side * w, dir * tip, dir * s * 0.9 - side * w]), Color(0.85, 0.33, 0.04, 0.9 * fa))
		draw_line(dir * s * 0.95, dir * lerpf(s, tip, 0.7), Color(1.0, 0.65, 0.2, 0.7 * fa), maxf(1.0, s * 0.05), true)
	draw_circle(Vector2.ZERO, s, Color(col, 0.97 * alpha))
	draw_circle(Vector2(0, s * 0.1), s * 0.85, Color(1.0, 0.62, 0.15, 0.35 * alpha))
	draw_circle(Vector2(-s * 0.08, -s * 0.1), s * 0.7, Color(1, 1, 0.85, 0.3 * alpha))
	draw_circle(Vector2(-s * 0.42, -s * 0.48), s * 0.18, Color(1, 1, 1, 0.7 * alpha))
	# Extra angry eyes: glowing red slits under heavy V brows, glaring at the fire.
	var look: Vector2 = (-world).normalized() * s * 0.06
	var ink := Color(0.18, 0.05, 0.02, alpha)
	for side in [-1.0, 1.0]:
		var c := Vector2(side * s * 0.36, s * 0.05) + look
		var eye := PackedVector2Array([c + Vector2(-side * s * 0.05, -s * 0.06), c + Vector2(side * s * 0.26, -s * 0.2),
			c + Vector2(side * s * 0.22, s * 0.1), c + Vector2(-side * s * 0.06, s * 0.08)])
		draw_colored_polygon(eye, ink)
		draw_circle(c + Vector2(side * s * 0.08, -s * 0.01), s * 0.06, Color(1.0, 0.25, 0.1, alpha))
		draw_line(Vector2(side * s * 0.75, -s * 0.5) + look, Vector2(side * s * 0.06, -s * 0.12) + look, ink, maxf(3.0, s * 0.15))
	# A scowling mouth.
	draw_polyline(PackedVector2Array([Vector2(-s * 0.3, s * 0.52), Vector2(0, s * 0.4), Vector2(s * 0.3, s * 0.52)]), ink, maxf(2.0, s * 0.08), true)
	draw_set_transform(Vector2.ZERO)


## Boris, the Beast: a deep red Wisp with turning green swirls in a green aura,
## angry eyes behind the spectacle guard of an iron Gjermundbu helmet, and a round
## wooden buckler with an iron boss orbiting him. In Shield Wall the buckler swings
## in front of him, larger; a block flashes it white with a burst of sparks.
## Sheldon, the Sleepy Sniper: a slate-blue ball with a soft bronze core under a
## chainmail coif: a rounded mail hood that drapes into an aventail over his
## lower half, ending in a scalloped hem, with an oval face opening edged in
## leather. Tired, heavy-lidded bronze eyes look out of it; asleep they close and
## z's drift up. A heavy crossbow hangs in front of him, raised toward the fire
## to aim (a red line runs to the fire) and slung low while he dozes.
var _mail_f := 0.0   ## Monty: the facing his mail was laid out for
var _mail: Array = []   ## coif ring centres (local, in units of s) and row index, built once

func _draw_sheldon() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	if _doze_out >= 0.0:   # asleep for good: fading into the dark
		alpha *= clampf(1.0 - _doze_out / Defs.SPIRITS[kind]["doze_fade"], 0.0, 1.0)
	var bob: float = sin(_t * 1.1) * 2.0 * board.view_scale
	_oval(Vector2(0, 2), s * 0.85, s * 0.25, Color(0, 0, 0, 0.32 * alpha))
	draw_set_transform(Vector2(0, -s * 1.7 + bob), 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	var gr: float = s * 2.6 * (1.0 + sin(_t * 1.5) * 0.05)
	var wr: float = s * 2.2
	draw_texture_rect(_glow_tex(), Rect2(-wr, -wr, wr * 2.0, wr * 2.0), false, Color(1, 1, 1, 0.3 * alpha))   # faint white glow: he stands out on the dark map
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(0.79, 0.54, 0.23, 0.3 * alpha))
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.7)
	draw_circle(Vector2.ZERO, s, Color(col, 0.98 * alpha))
	# The coif's outline: a rounded hood over the top, falling straight down the
	# sides into a flared aventail with a scalloped hem.
	var coif := _coif_outline(s)
	draw_colored_polygon(coif, Color(0.06, 0.06, 0.08, alpha))   # dark between the rings
	_draw_mail(s, coif, alpha)
	draw_polyline(coif + PackedVector2Array([coif[0]]), Color(0.05, 0.05, 0.07, alpha), maxf(1.2, s * 0.025), true)
	# Face opening: his slate-blue face, the bronze core glowing up from below.
	var fc := Vector2(0, s * 0.02)
	var face := PackedVector2Array()
	for i in 36:
		var t := TAU * i / 36.0
		face.append(fc + Vector2(cos(t) * s * 0.54, sin(t) * s * 0.42))
	draw_colored_polygon(face, Color(col, alpha))
	var core := s * 0.55 * (1.0 + sin(_t * 1.5) * 0.04)
	draw_texture_rect(_glow_tex(), Rect2(-core, s * 0.72 - core, core * 2.0, core * 2.0), false, Color(0.95, 0.66, 0.3, 0.4 * alpha))
	# Shadow cast by the hood onto the top of his face.
	var sh := PackedVector2Array()
	for i in 19:
		var t := lerpf(PI, TAU, i / 18.0)
		sh.append(fc + Vector2(cos(t) * s * 0.54, sin(t) * s * 0.42))
	for i in 19:
		var t := lerpf(TAU, PI, i / 18.0)
		sh.append(fc + Vector2(cos(t) * s * 0.5, sin(t) * s * 0.12 - s * 0.14))
	draw_colored_polygon(sh, Color(0.05, 0.06, 0.09, 0.5 * alpha))
	# A thin leather edge round the opening, where the mail is laced on.
	draw_polyline(face + PackedVector2Array([face[0]]), Color(0.3, 0.19, 0.11, alpha), maxf(1.6, s * 0.05), true)
	draw_polyline(face + PackedVector2Array([face[0]]), Color(0.48, 0.32, 0.18, 0.6 * alpha), maxf(0.8, s * 0.018), true)
	# Eyes: pale bronze under heavy lids. Awake (aiming) they open to a sleepy
	# squint; dozing they close to soft downturned curves.
	var fwd: Vector2 = board.proj(Vector2.ZERO) - board.proj(world)
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector2(0.4, 0.9)
	var look: Vector2 = fwd * s * 0.04
	var awake := _awake()
	var ink := Color(0.06, 0.07, 0.1, alpha)
	for side in [-1.0, 1.0]:
		var c := Vector2(side * s * 0.23, s * 0.04) + look * awake
		if awake > 0.05:
			var lid := lerpf(0.06, -0.01, awake)   # how far down the lid sits
			var pts := PackedVector2Array()
			for i in 24:
				var t := TAU * i / 24.0
				var p := Vector2(cos(t) * s * 0.15, sin(t) * s * 0.13)
				p.y = maxf(p.y, s * lid + side * p.x * 0.12)   # heavy lid, drooping outward
				pts.append(c + p)
			draw_colored_polygon(pts, Color(1.0, 0.84, 0.55, 0.95 * alpha))
			draw_circle(c + Vector2(0, s * 0.06), s * 0.05 * awake, Color(0.15, 0.08, 0.03, alpha))
			draw_line(c + Vector2(-s * 0.15, s * lid - side * s * 0.018), c + Vector2(s * 0.15, s * lid + side * s * 0.018), ink, maxf(1.5, s * 0.045), true)
		else:   # asleep: a closed lid line with lashes
			var arc := PackedVector2Array()
			for i in 9:
				var t := lerpf(0.15 * PI, 0.85 * PI, i / 8.0)
				arc.append(c + Vector2(cos(t) * s * 0.14, sin(t) * s * 0.05 + s * 0.02))
			draw_polyline(arc, ink, maxf(1.5, s * 0.035), true)
	# A yawn just before he wakes to aim; a small slack mouth while dozing.
	var yawn := 0.0
	if _aim < 0.0 and _doze_out < 0.0 and snipe_at > 0.0 and dist >= snipe_at and _snipe_t < aim_time + 0.8:
		yawn = sin(clampf((aim_time + 0.8 - _snipe_t) / 0.8, 0.0, 1.0) * PI)
	var mc := Vector2(0, s * 0.27)
	if yawn > 0.05:
		var m := PackedVector2Array()
		for i in 18:
			var t := TAU * i / 18.0
			m.append(mc + Vector2(cos(t) * s * (0.07 + 0.03 * yawn), sin(t) * s * (0.03 + 0.09 * yawn)))
		draw_colored_polygon(m, Color(0.12, 0.05, 0.06, alpha))
	draw_set_transform(Vector2.ZERO)
	_draw_crossbow(s, bob, fwd, alpha)
	_draw_zzz(s, bob, awake, alpha)


## Sheldon's crossbow, hung in front of his lower half. It swings up to point at
## the fire while he aims, and hangs slung low, tipped down, while he dozes.
## Walnut tiller with grain and a rounded butt, a steel prod lashed on with cord,
## an iron stirrup at the nose, a brass nut, a long trigger lever under the stock,
## a twisted string, and a quarrel (iron head, red and bone fletching) when spanned.
func _draw_crossbow(s: float, bob: float, fwd: Vector2, alpha: float) -> void:
	var raise := 0.0
	if _aim >= 0.0:
		raise = clampf(_aim / 0.35, 0.0, 1.0)
	elif _since_shot < 0.7:
		raise = 1.0 - clampf((_since_shot - 0.35) / 0.35, 0.0, 1.0)
	var aim_dir := fwd.angle()
	# Slung: lying level across his lower half, nose dipped, pointing the way he faces.
	var slung := (PI - 0.3) if fwd.x < 0.0 else 0.3
	slung += sin(_t * 1.1) * 0.04
	var ang := lerp_angle(slung, aim_dir, raise * raise * (3.0 - 2.0 * raise))
	var L := s * 1.3
	var base := Vector2(0, -s * 1.7 + bob) + Vector2(0, s * 0.9) + fwd * s * 0.2 * raise
	var X := Vector2.RIGHT.rotated(ang)
	var Y := X.orthogonal()
	if Y.y < 0.0:   # keep the trigger side down on screen
		Y = -Y
	var P := func(u: float, v: float) -> Vector2:
		return base + X * (u * L) + Y * (v * L)
	var spanned := _since_shot > 0.6 or _aim >= 0.0   # reloaded between shots
	# Stock: a tapered walnut beam, wide at the rounded butt.
	var wood := Color(0.56, 0.35, 0.18, alpha)
	var wood_lt := Color(0.78, 0.55, 0.3, alpha)
	var wood_dk := Color(0.24, 0.14, 0.07, alpha)
	var stock := PackedVector2Array()
	for i in 9:   # top edge, butt to nose
		var u := lerpf(-0.62, 0.48, i / 8.0)
		stock.append(P.call(u, -lerpf(0.085, 0.045, (u + 0.62) / 1.1)))
	for i in 9:   # bottom edge, nose back to the butt (it swells into a cheek)
		var u := lerpf(0.48, -0.62, i / 8.0)
		var swell := 0.045 + 0.06 * clampf((-u - 0.15) / 0.47, 0.0, 1.0)
		stock.append(P.call(u, swell))
	for i in 7:   # rounded butt
		var t := lerpf(PI * 0.5, PI * 1.5, i / 6.0)
		stock.append(P.call(-0.62 + cos(t) * 0.05, 0.01 + sin(t) * 0.085))
	draw_colored_polygon(stock, wood)
	draw_polyline(PackedVector2Array([P.call(-0.6, -0.06), P.call(0.47, -0.03)]), wood_lt, maxf(1.0, s * 0.03), true)   # lit top edge
	for g in [0.0, 0.03]:   # grain
		draw_polyline(PackedVector2Array([P.call(-0.55, 0.01 + g), P.call(-0.2, 0.0 + g), P.call(0.1, 0.008 + g), P.call(0.4, -0.002 + g)]), Color(wood_dk, 0.55 * alpha), maxf(0.8, s * 0.012), true)
	draw_polyline(stock + PackedVector2Array([stock[0]]), Color(0.12, 0.07, 0.03, alpha), maxf(1.0, s * 0.018), true)
	# Trigger lever: a long iron tickler hinged under the stock, swept back.
	var iron := Color(0.36, 0.37, 0.41, alpha)
	var iron_lt := Color(0.62, 0.64, 0.68, alpha)
	var pull := 0.03 if _since_shot < 0.3 else 0.0
	draw_polyline(PackedVector2Array([P.call(-0.08, 0.05), P.call(-0.22, 0.13 - pull), P.call(-0.42, 0.15 - pull)]), iron, maxf(1.5, s * 0.03), true)
	draw_circle(P.call(-0.08, 0.05), s * 0.03, iron_lt)
	# Prod: a steel bow lashed across the nose, the limbs swept forward; bent
	# back hard while spanned, straighter once loosed.
	var bend := 0.12 if spanned else 0.05
	var span := 0.34
	var tipL: Vector2 = P.call(0.4 - bend, -span)
	var tipR: Vector2 = P.call(0.4 - bend, span)
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 9:
			var f := i / 8.0
			pts.append(P.call(0.42 - bend * f * f + 0.015 * sin(f * PI), side * span * f))
		for i in range(pts.size() - 1):   # thick at the middle, tapering to the tips
			var w := lerpf(0.09, 0.04, float(i) / (pts.size() - 1)) * L
			draw_line(pts[i], pts[i + 1], Color(0.1, 0.1, 0.12, alpha), maxf(1.6, w + s * 0.03), true)   # dark outline
			draw_line(pts[i], pts[i + 1], Color(0.5, 0.52, 0.57, alpha), maxf(1.2, w), true)
			draw_line(pts[i] - Y * w * 0.15, pts[i + 1] - Y * w * 0.15, Color(0.85, 0.87, 0.9, 0.7 * alpha), maxf(0.8, w * 0.3), true)
		draw_circle(pts[-1], maxf(1.2, s * 0.035), Color(0.2, 0.2, 0.23, alpha))   # horn nocks
		draw_circle(pts[-1], maxf(0.8, s * 0.02), Color(0.55, 0.45, 0.32, alpha))
	# Cord lashing binding the prod to the stock.
	for k in 4:
		var u := 0.37 + k * 0.025
		draw_line(P.call(u, -0.06), P.call(u + 0.012, 0.06), Color(0.72, 0.62, 0.45, alpha), maxf(1.0, s * 0.018), true)
	# Stirrup: an iron D-loop out past the prod, for the foot when spanning.
	var stir := PackedVector2Array()
	for i in 11:
		var t := lerpf(-PI * 0.5, PI * 0.5, i / 10.0)
		stir.append(P.call(0.48 + cos(t) * 0.12, sin(t) * 0.07))
	draw_polyline(stir, Color(0.1, 0.1, 0.12, alpha), maxf(1.6, s * 0.05), true)
	draw_polyline(stir, iron_lt, maxf(1.2, s * 0.028), true)
	# Brass nut that holds the string, and the string itself.
	var nut: Vector2 = P.call(-0.02, -0.01)
	var string := Color(0.62, 0.56, 0.44, alpha)
	if spanned:
		draw_line(tipL, nut, string, maxf(1.0, s * 0.01), true)
		draw_line(tipR, nut, string, maxf(1.0, s * 0.01), true)
		# The quarrel in its groove: shaft, iron bodkin head, fletching at the nut.
		var tail: Vector2 = P.call(-0.01, -0.04)
		var tip: Vector2 = P.call(0.62, -0.04)
		draw_line(tail, tip, Color(0.7, 0.55, 0.36, alpha), maxf(1.2, s * 0.022), true)
		draw_colored_polygon(PackedVector2Array([tip + X * L * 0.07, tip + Y * L * 0.022, tip - X * L * 0.01, tip - Y * L * 0.022]), iron_lt)
		for side in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([tail + X * L * 0.02, tail + X * L * 0.12, tail + X * L * 0.02 + Y * side * L * 0.04]), Color(0.75, 0.2, 0.15, alpha) if side < 0 else Color(0.92, 0.88, 0.78, alpha))
	else:   # loosed: the string hums straight across
		var hum := sin(_t * 60.0) * s * 0.02 * clampf(1.0 - _since_shot / 0.5, 0.0, 1.0)
		draw_line(tipL, (tipL + tipR) * 0.5 + X * hum, string, maxf(1.0, s * 0.01), true)
		draw_line((tipL + tipR) * 0.5 + X * hum, tipR, string, maxf(1.0, s * 0.01), true)
	draw_circle(nut, s * 0.04, Color(0.78, 0.6, 0.28, alpha))
	draw_circle(nut + Vector2(-s * 0.01, -s * 0.012), s * 0.015, Color(1, 0.9, 0.6, alpha))
	# Aiming: a thin red line from the bolt's tip to the fire, brightening, with a
	# shrinking red ring on the fire. Just loosed: a streak racing to the fire.
	var muzzle: Vector2 = P.call(0.68, -0.04)
	var fire: Vector2 = board.proj(Vector2.ZERO) - position
	if _aim >= 0.0:
		var k := clampf(_aim / aim_time, 0.0, 1.0)
		var blink := 1.0 if k < 0.8 else (0.5 + 0.5 * sin(_t * 40.0))
		var n := 26
		for i in n:   # dashes creeping toward the fire
			var f0 := (i + fmod(_t * 3.0, 1.0)) / n
			var f1 := f0 + 0.5 / n
			if f1 > 1.0:
				continue
			draw_line(muzzle.lerp(fire, f0), muzzle.lerp(fire, f1), Color(1.0, 0.2, 0.15, (0.15 + 0.6 * k) * blink * alpha), maxf(1.0, s * 0.025), true)
		var rr := s * lerpf(1.2, 0.35, k)
		draw_arc(fire, rr, 0, TAU, 32, Color(1.0, 0.25, 0.2, (0.2 + 0.6 * k) * blink * alpha), maxf(1.2, s * 0.03), true)
		for q in 4:
			var d := Vector2.RIGHT.rotated(q * PI * 0.5)
			draw_line(fire + d * rr * 0.7, fire + d * rr * 1.25, Color(1.0, 0.25, 0.2, (0.2 + 0.6 * k) * blink * alpha), maxf(1.0, s * 0.025), true)
	elif _since_shot < 0.22:
		var f := _since_shot / 0.22
		var head := muzzle.lerp(fire, f)
		draw_line(muzzle.lerp(fire, maxf(0.0, f - 0.25)), head, Color(1.0, 0.85, 0.6, 0.9 * alpha), maxf(1.5, s * 0.04), true)
		draw_circle(head, s * 0.05, Color(1, 0.95, 0.8, alpha))


## Sheldon dozing: soft "z"s drifting up and away from his hood, growing and
## fading; more of them once he's asleep for good.
func _draw_zzz(s: float, bob: float, awake: float, alpha: float) -> void:
	var on := 1.0 - awake
	if on <= 0.02 or snipe_at <= 0.0 and not portrait:
		return
	var n := 4 if _doze_out >= 0.0 else 3
	for i in n:
		var f := fposmod(_t * 0.35 + float(i) / n, 1.0)
		var p := Vector2(s * (0.7 + 0.9 * f) + sin(f * 6.0 + i) * s * 0.1, -s * (2.5 + 1.6 * f) + bob)
		var z := s * (0.12 + 0.2 * f)
		var a := sin(f * PI) * on * alpha
		var pts := PackedVector2Array([p + Vector2(-z, -z), p + Vector2(z, -z), p + Vector2(-z, z), p + Vector2(z, z)])
		draw_polyline(pts, Color(0.85, 0.9, 1.0, 0.85 * a), maxf(1.5, s * 0.05), true)


## The coif's outline (local to his centre): a hood over the top of his head,
## falling down his sides into a short shoulder cape (the aventail) that flares
## out past him, with a scalloped hem across his middle.
func _coif_outline(s: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for j in 29:   # hood: from the left side over the crown to the right side
		var a := lerpf(PI * 0.95, PI * 2.05, j / 28.0)
		pts.append(Vector2(cos(a) * s * 1.08, sin(a) * s * 1.1 - s * 0.06))
	pts.append(Vector2(s * 1.12, s * 0.3))    # the right side drapes down and out
	pts.append(Vector2(s * 1.22, s * 0.56))
	var n := 8
	for k in n:   # scalloped hem, right to left: each section sags a little
		var x0 := lerpf(1.22, -1.22, float(k) / n) * s
		var x1 := lerpf(1.22, -1.22, float(k + 1) / n) * s
		for m in range(1, 5):
			var f := m / 4.0
			var x := lerpf(x0, x1, f)
			var curve := s * (0.56 + 0.12 * (1.0 - pow(x / (s * 1.22), 2.0)))   # hem bows down in the middle
			pts.append(Vector2(x, curve + sin(f * PI) * s * 0.06))
	pts.append(Vector2(-s * 1.12, s * 0.3))
	return pts


## Mail: staggered rows of small interlocking rings, each row tilted the other
## way from the one above (so the rows weave like 4-in-1 mail), each ring lit by
## how its patch of the rounded hood faces the light (upper left): a bright
## glint on its upper rim, the lower rim tucked in shadow under the next row,
## dark showing through the middle. Rows bend with the hood.
func _draw_mail(s: float, coif: PackedVector2Array, alpha: float) -> void:
	if _mail.is_empty():
		var dy := 0.072
		var dx := 0.1
		var row := 0
		var y := -1.2
		while y < 0.8:
			var x := -1.3 + (dx * 0.5 if row % 2 == 1 else 0.0)
			while x < 1.3:
				var p := Vector2(x, y + 0.07 * x * x)   # rows sag toward the sides (the hood curves away)
				var inface := pow(p.x / 0.56, 2.0) + pow((p.y - 0.02) / 0.44, 2.0) < 1.0
				var inside := true
				for o in [Vector2(0.06, 0), Vector2(-0.06, 0), Vector2(0, 0.05), Vector2(0, -0.05)]:
					inside = inside and Geometry2D.is_point_in_polygon((p + o) * s, coif)
				if not inface and inside:
					_mail.append([p, row])
				x += dx
			y += dy
			row += 1
	draw_mesh(_mail_mesh("sh%.1f" % s, func(ci): _sheldon_rings(ci, s, 1.0)), null, Transform2D.IDENTITY, Color(1, 1, 1, alpha))



var _mail_meshes := {}   ## key -> ArrayMesh

## Detail that never changes (a boss's chainmail: hundreds of rings) is built
## once into a mesh, then drawn each frame as a single draw.
func _mail_mesh(key: String, fn: Callable) -> ArrayMesh:
	if not _mail_meshes.has(key):
		if _mail_meshes.size() >= 4:   # resized a lot: start over
			_mail_meshes.clear()
		_mail_meshes[key] = Board.Painter.to_mesh(fn)
	return _mail_meshes[key]


func _sheldon_rings(ci: Object, s: float, alpha: float) -> void:
	var light := Vector2(-0.5, -0.86)
	for m in _mail:
		var p: Vector2 = m[0]
		var n := Vector2(p.x / 1.15, clampf(p.y, -1.15, 0.2) / 1.15)
		var lit := clampf(0.4 + 0.65 * n.dot(light), 0.05, 1.0)
		if p.y > 0.25:   # the cape hangs straight down: lit from above, darker as it falls
			lit *= lerpf(1.0, 0.6, clampf((p.y - 0.25) / 0.5, 0.0, 1.0))
		var edge := clampf(1.0 - pow(absf(p.x) / 1.25, 4.0), 0.4, 1.0)   # side-on near the hood's edge
		var tilt := 0.45 if int(m[1]) % 2 == 0 else -0.45
		var c := p * s
		var rx := s * 0.056 * edge
		var ry := s * 0.042
		var glint := 0.5 + 0.5 * sin(p.x * 3.0 - p.y * 4.0)   # fixed: the mail is built once
		_mail_ring(ci, c, rx, ry, tilt, lit, glint, s, alpha)


## One mail ring, lit by `lit` (0..1): a solid steel ring with its hole punched
## through, a lit upper wire, a shadowed underside, a dark outline and a glint.
func _mail_ring(ci: Object, c: Vector2, rx: float, ry: float, tilt: float, lit: float, glint: float, s: float, alpha: float) -> void:
	var steel := Color(0.2, 0.21, 0.24).lerp(Color(0.72, 0.74, 0.79), lit)
	# A solid steel ring with its hole punched through (dark), the hole set a
	# little low so the ring's upper wire looks thicker (seen from above).
	var outer := PackedVector2Array()
	var hole := PackedVector2Array()
	for i in 12:
		var t := TAU * i / 12.0
		outer.append(c + Vector2(cos(t) * rx, sin(t) * ry).rotated(tilt))
		hole.append(c + Vector2(cos(t) * rx * 0.6, sin(t) * ry * 0.52 + ry * 0.12).rotated(tilt))
	ci.draw_colored_polygon(outer, Color(steel.darkened(0.18), alpha))
	var upper := PackedVector2Array()   # the lit upper half of the wire
	for i in 7:
		var t := lerpf(PI, TAU, i / 6.0)
		upper.append(c + Vector2(cos(t) * rx * 0.86, sin(t) * ry * 0.8).rotated(tilt))
	ci.draw_polyline(upper, Color(steel, alpha), maxf(1.0, s * 0.018), true)
	ci.draw_colored_polygon(hole, Color(0.04, 0.04, 0.06, alpha))
	var lower := PackedVector2Array()   # the wire's underside, in shadow
	for i in 7:
		var t := lerpf(0.0, PI, i / 6.0)
		lower.append(c + Vector2(cos(t) * rx * 0.85, sin(t) * ry * 0.82).rotated(tilt))
	ci.draw_polyline(lower, Color(steel.darkened(0.6), alpha), maxf(1.0, s * 0.014), true)
	ci.draw_polyline(outer + PackedVector2Array([outer[0]]), Color(0.03, 0.03, 0.05, 0.85 * alpha), maxf(0.8, s * 0.01), true)
	var hi := PackedVector2Array()   # a glint on the upper-left of the wire
	for i in 4:
		var t := lerpf(1.15 * PI, 1.5 * PI, i / 3.0)
		hi.append(c + Vector2(cos(t) * rx * 0.8, sin(t) * ry * 0.75).rotated(tilt))
	ci.draw_polyline(hi, Color(1, 0.97, 0.9, (0.3 + 0.6 * glint) * lit * alpha), maxf(0.8, s * 0.012), true)


## Monty, the Mole: a big earthy wisp (brown, stone grey, moss green) in an
## earthy aura with a tan glow behind it, wearing a hounskull bascinet (pointed
## skull, pig-snout visor on side pivots, eye slit, breaths, mail aventail) and
## leaning on a spade (ash shaft, T-grip, oak blade shod with iron).
## Buried, he's a moving molehill with a furrow behind it.
func _draw_monty() -> void:
	var vs: float = board.view_scale
	var s: float = 15.0 * size_k * vs
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var fwd: Vector2 = board.proj(Vector2.ZERO) - board.proj(world)
	var f := -1.0 if fwd.x < -0.01 else 1.0
	var pause: float = Defs.SPIRITS[kind]["dig_pause"]
	var sink := 0.0   # 0 standing .. 1 gone under
	if mole == 1:
		sink = clampf((_mole_fx - (pause - 0.7)) / 0.7, 0.0, 1.0)
	elif mole == 3:
		sink = clampf(1.0 - _mole_fx / 0.45, 0.0, 1.0)
	if mole == 2:
		_draw_molehill(s, alpha)
		_draw_clods(vs, alpha)
		return
	_oval(Vector2(0, 2), s * 0.95, s * 0.28, Color(0, 0, 0, 0.32 * alpha * (1.0 - sink)))
	var bob: float = sin(_t * 1.4) * 2.0 * vs
	var a2 := alpha * (1.0 - sink * 0.85)
	draw_set_transform(Vector2(0, -s * 1.7 + bob + sink * s * 1.9), 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	# Aura: a tan glow behind, then an earthy green-brown haze, then drifting grit.
	var tr: float = s * 2.3
	draw_texture_rect(_glow_tex(), Rect2(-tr, -tr, tr * 2.0, tr * 2.0), false, Color(0.86, 0.74, 0.52, 0.5 * a2))
	var gr: float = s * 2.7 * (1.0 + sin(_t * 1.3) * 0.05)
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(0.45, 0.5, 0.28, 0.3 * a2))
	for i in 9:
		var a := _t * (0.35 + 0.04 * i) + TAU * i / 9.0
		var rr := s * (1.3 + 0.18 * sin(_t * 0.9 + i * 1.7))
		var p := Vector2(cos(a) * rr, sin(a) * rr * 0.7)
		var gc := Color("#8a6f4c") if i % 3 == 0 else (Color("#7c8a52") if i % 3 == 1 else Color("#8c8a84"))
		draw_circle(p, s * (0.045 + 0.02 * (i % 2)), Color(gc, 0.8 * a2))
	# Body: a soil-brown ball, darker underneath, with stones and moss.
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.7)
	var core := s * 1.15
	draw_texture_rect(_glow_tex(), Rect2(-core, -core, core * 2.0, core * 2.0), false, Color(1.0, 0.9, 0.7, 0.35 * a2))
	var bc := Vector2(0, s * 0.12)
	draw_circle(bc, s * 0.98, Color(0.12, 0.09, 0.06, a2))   # dark outline
	draw_circle(bc, s * 0.94, Color(col.darkened(0.3), a2))
	draw_circle(bc + Vector2(-f * s * 0.07, -s * 0.08), s * 0.82, Color(col, a2))
	draw_circle(bc + Vector2(f * s * 0.3, s * 0.22), s * 0.34, Color(col.lightened(0.15), 0.7 * a2))
	draw_arc(bc, s * 0.9, PI * 1.05, PI * 1.6, 16, Color(0.95, 0.85, 0.62, 0.7 * a2), maxf(1.5, s * 0.06))   # tan rim light
	for st in [[-0.36, 0.86, 0.13], [0.36, 0.88, 0.11], [0.0, 0.98, 0.09]]:
		var c := Vector2(st[0] * f * s, st[1] * s)
		_oval(c, st[2] * s, st[2] * s * 0.7, Color(0.48, 0.47, 0.45, a2))
		_oval(c - Vector2(0, st[2] * s * 0.2), st[2] * s * 0.7, st[2] * s * 0.4, Color(0.62, 0.61, 0.58, a2))
	for m in [[0.55, 0.78, 0.13], [-0.16, 0.94, 0.12], [0.18, 0.84, 0.1], [-0.56, 0.78, 0.11]]:
		var c := Vector2(m[0] * f * s, m[1] * s)
		for k in 5:
			var o := Vector2(cos(k * 2.4) * m[2] * 0.6, sin(k * 2.4) * m[2] * 0.4) * s
			draw_circle(c + o, m[2] * s * 0.55, Color(0.33, 0.45, 0.2, 0.9 * a2))
		draw_circle(c - Vector2(0, m[2] * s * 0.25), m[2] * s * 0.35, Color(0.48, 0.62, 0.28, 0.8 * a2))
	_draw_hounskull(s, f, a2)
	draw_set_transform(Vector2.ZERO)
	_draw_spade(s, f, bob + sink * s * 1.9, a2)
	if sink > 0.0:   # the hole he's going into (or coming out of)
		_oval(Vector2(0, 0), s * 1.1, s * 0.34, Color(0.16, 0.11, 0.07, alpha * minf(1.0, sink * 3.0)))
		_draw_mound(Vector2(0, s * 0.1), s * 0.9, alpha * minf(1.0, sink * 3.0))
	_draw_clods(vs, alpha)


## A smooth closed curve through control points (Catmull-Rom).
func _cr(ctrl: Array, per := 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := ctrl.size()
	for i in n:
		var p0: Vector2 = ctrl[(i - 1 + n) % n]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[(i + 1) % n]
		var p3: Vector2 = ctrl[(i + 2) % n]
		for k in per:
			var t := float(k) / per
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	return out


## The hounskull: a bascinet whose skull rises to a point toward the back, a
## conical "pig-face" visor hinged on side pivots, a flanged eye slit between
## brow and visor, rows of round breaths on the snout, vervelles along the
## lower edge and a mail aventail hanging from them. Seen three-quarter, the
## snout pointing toward the fire (f = +1 right, -1 left).
func _draw_hounskull(s: float, f: float, alpha: float) -> void:
	var h := s * 0.84
	var o := Vector2(f * s * 0.04, -s * 0.5)
	var H := func(x: float, y: float) -> Vector2: return o + Vector2(x * f * h * 1.15, y * h)   # a little wider than tall
	var steel := Color(0.56, 0.58, 0.62, alpha)
	var steel_dk := Color(0.3, 0.31, 0.35, alpha)
	var steel_lt := Color(0.86, 0.88, 0.92, alpha)
	var ink := Color(0.06, 0.06, 0.08, alpha)
	# Aventail: mail hanging from the helm's lower edge over the shoulders.
	# Like a coif's cape: it falls from the helm's edge, flares over his sides and
	# ends in a scalloped hem across his middle.
	var ctrl := [H.call(-0.92, 0.2), H.call(-0.5, 0.42), H.call(0.1, 0.48), H.call(0.62, 0.38),
		H.call(0.98, 0.6), H.call(1.12, 0.92), H.call(1.16, 1.24)]
	var hx := 1.18
	while hx > -1.36:   # the hem, right to left, a scallop per ring-span
		ctrl.append(H.call(hx, 1.32 + 0.07 * absf(sin(hx * PI / 0.24))))
		hx -= 0.06
	ctrl.append_array([H.call(-1.36, 1.24), H.call(-1.28, 0.9), H.call(-1.1, 0.5)])
	var av := _cr(ctrl, 2)
	# Its shadow on his body just below the hem, so it sits on him rather than over him.
	var sh := PackedVector2Array()
	for p in av:
		sh.append(p + Vector2(0, h * 0.1))
	draw_colored_polygon(sh, Color(0.1, 0.07, 0.04, 0.45 * alpha))
	draw_colored_polygon(av, Color(0.2, 0.21, 0.24, alpha))   # steel between the rings, not a black void
	if _mail.is_empty() or _mail_f != f:   # ring centres (in s units, screen x) and row, built once per facing
		_mail.clear()
		_mail_f = f
		var ry := 0.24
		var row := 0
		while ry < 1.6:
			var rx := -1.5 + (0.055 if row % 2 else 0.0)
			while rx < 1.3:
				var p: Vector2 = H.call(rx, ry)
				var inside := true
				for d in [Vector2(h * 0.05, 0), Vector2(-h * 0.05, 0), Vector2(0, h * 0.04), Vector2(0, -h * 0.04)]:
					inside = inside and Geometry2D.is_point_in_polygon(p + d, av)
				if inside:
					_mail.append([p / s, row, ry])
				rx += 0.11
			ry += 0.08
			row += 1
	draw_mesh(_mail_mesh("mo%.1f/%d" % [s, int(f)], func(ci): _monty_rings(ci, s, o, 1.0)), null, Transform2D.IDENTITY, Color(1, 1, 1, alpha))

	_monty_after_mail(s, h, H, alpha, av, ink, steel, steel_dk, steel_lt, f)


func _monty_rings(ci: Object, s: float, o: Vector2, alpha: float) -> void:
	var light := Vector2(-0.5, -0.86)
	for m in _mail:
		var p: Vector2 = m[0]
		var ry: float = m[2]
		var n := Vector2((p.x - o.x / s) / 1.2, clampf((ry - 0.9) / 0.8, -0.9, 0.4))
		var lit := clampf(0.7 + 0.6 * n.dot(light), 0.15, 1.0)
		lit *= lerpf(1.0, 0.72, clampf((ry - 0.8) / 0.6, 0.0, 1.0))   # darker as it falls
		var edge := clampf(1.0 - pow(absf(p.x - o.x / s) / 1.25, 4.0), 0.4, 1.0)   # side-on where it wraps round him
		var tilt := 0.45 if int(m[1]) % 2 == 0 else -0.45
		var glint := 0.5 + 0.5 * sin(p.x * 3.0 - p.y * 4.0)   # fixed: the mail is built once
		_mail_ring(ci, p * s, s * 0.06 * edge, s * 0.046, tilt, lit, glint, s, alpha)


func _monty_after_mail(s: float, h: float, H: Callable, alpha: float, av: PackedVector2Array, ink: Color, steel: Color, steel_dk: Color, steel_lt: Color, f: float) -> void:
	draw_polyline(av + PackedVector2Array([av[0]]), ink, maxf(1.0, h * 0.02), true)
	# Skull: rounded, rising to a point toward the back.
	var skull := _cr([H.call(0.66, -0.6), H.call(0.3, -0.95), H.call(-0.18, -1.2), H.call(-0.34, -1.3),
		H.call(-0.6, -1.02), H.call(-0.88, -0.55), H.call(-0.98, -0.05), H.call(-0.9, 0.28),
		H.call(-0.45, 0.44), H.call(0.12, 0.46), H.call(0.62, 0.3), H.call(0.8, -0.15)], 6)
	draw_colored_polygon(skull, steel)
	# Shading: the far side and underside in shadow, a bright lit band.
	var shade := _cr([H.call(-0.98, -0.05), H.call(-0.9, 0.28), H.call(-0.45, 0.44), H.call(0.12, 0.46),
		H.call(0.1, 0.2), H.call(-0.4, 0.15), H.call(-0.75, -0.15), H.call(-0.75, -0.55)], 5)
	draw_colored_polygon(shade, Color(steel_dk, 0.75 * alpha))
	var hl := PackedVector2Array([H.call(0.45, -0.78), H.call(0.1, -1.0), H.call(-0.22, -1.15), H.call(-0.32, -1.22)])
	draw_polyline(hl, Color(steel_lt, 0.85 * alpha), maxf(1.5, h * 0.07), true)
	draw_polyline(PackedVector2Array([H.call(0.62, -0.5), H.call(0.5, -0.7)]), Color(steel_lt, 0.6 * alpha), maxf(1.0, h * 0.04), true)
	draw_polyline(skull + PackedVector2Array([skull[0]]), ink, maxf(1.2, h * 0.03), true)
	# Vervelles: little staples along the lower edge that hold the aventail.
	for i in 7:
		var x := lerpf(-0.82, 0.5, i / 6.0)
		var y := 0.3 + 0.16 * sin(lerpf(0.2, 2.6, i / 6.0))
		draw_rect(Rect2(H.call(x, y) - Vector2(h * 0.025, h * 0.04), Vector2(h * 0.05, h * 0.08)), Color(0.72, 0.74, 0.78, alpha))
		draw_circle(H.call(x, y), h * 0.012, ink)
	# Visor: a long cone ending in a blunt snout, hinged at the temple.
	var visor := _cr([H.call(-0.08, -0.42), H.call(0.45, -0.5), H.call(0.98, -0.36), H.call(1.4, -0.14),
		H.call(1.66, 0.0), H.call(1.62, 0.12), H.call(1.3, 0.24), H.call(0.85, 0.4), H.call(0.35, 0.5),
		H.call(-0.02, 0.36), H.call(-0.16, 0.0)], 6)
	draw_colored_polygon(visor, steel)
	var under := _cr([H.call(1.62, 0.1), H.call(1.3, 0.24), H.call(0.85, 0.4), H.call(0.35, 0.5),
		H.call(-0.02, 0.36), H.call(0.1, 0.22), H.call(0.6, 0.18), H.call(1.15, 0.06)], 5)
	draw_colored_polygon(under, Color(steel_dk, 0.85 * alpha))
	# The ridge down the snout catches the light; the flange over the slit too.
	draw_polyline(PackedVector2Array([H.call(0.1, -0.3), H.call(0.6, -0.3), H.call(1.1, -0.17), H.call(1.5, -0.03)]), Color(steel_lt, 0.9 * alpha), maxf(1.4, h * 0.06), true)
	draw_polyline(PackedVector2Array([H.call(-0.05, -0.43), H.call(0.45, -0.51), H.call(0.98, -0.37)]), Color(0.78, 0.8, 0.84, alpha), maxf(1.2, h * 0.035), true)
	draw_circle(H.call(1.64, 0.05), h * 0.05, Color(0.8, 0.82, 0.86, 0.7 * alpha))   # the snout's blunt tip
	# The sight: one slit cut across the visor's upper face, wrapping round it,
	# under a raised lip that catches the light; seen in profile, one eye glows inside.
	for sl in [[0.1, 0.92, -0.33, 0.085, 0.07]]:   # [from, to, y, height, rise]
		var top := PackedVector2Array()
		var bot := PackedVector2Array()
		for i in 9:
			var u := i / 8.0
			var x: float = lerpf(sl[0], sl[1], u)
			var y: float = sl[2] + sl[4] * u   # follows the visor down toward the snout
			var th: float = sl[3] * sin(PI * clampf(u * 1.1, 0.06, 0.94)) + 0.008
			top.append(H.call(x, y - th * 0.5))
			bot.append(H.call(x, y + th * 0.5))
		var hole := top.duplicate()
		for i in range(bot.size() - 1, -1, -1):
			hole.append(bot[i])
		draw_colored_polygon(hole, Color(0.02, 0.02, 0.03, alpha))
		for ey in [[0.32, 1.0]]:   # [along the slit, size]: in profile, just the near eye
			var e: Vector2 = H.call(lerpf(sl[0], sl[1], ey[0]), sl[2] + sl[4] * ey[0])
			draw_texture_rect(_glow_tex(), Rect2(e - Vector2(h * 0.16, h * 0.08) * ey[1], Vector2(h * 0.32, h * 0.16) * ey[1]), false, Color(0.85, 0.95, 0.45, 0.6 * alpha))
			_oval(e, h * 0.07 * ey[1], h * sl[3] * 0.3, Color(0.95, 1.0, 0.65, alpha))
		var lip := PackedVector2Array()   # the flange over the slit: lit on top, a shadow line under it
		for q in top:
			lip.append(q - Vector2(0, h * 0.03))
		draw_polyline(lip, Color(0.92, 0.94, 0.97, alpha), maxf(1.2, h * 0.035), true)
		draw_polyline(top, Color(0.16, 0.16, 0.19, alpha), maxf(0.8, h * 0.018), true)
	# Breaths: rows of round holes along the lower snout.
	for rr in 3:
		for k in 5 - rr:
			var p: Vector2 = H.call(0.55 + k * 0.17 + rr * 0.08, 0.1 + rr * 0.1 - k * 0.025)
			draw_circle(p, h * 0.03, Color(0.04, 0.04, 0.05, alpha))
			draw_circle(p, h * 0.018, Color(0.85, 0.95, 0.45, (0.55 + 0.25 * sin(_t * 2.0 + k)) * alpha))   # his light, seen through the holes
			draw_arc(p, h * 0.03, 0.2, PI - 0.2, 5, Color(0.8, 0.82, 0.86, 0.6 * alpha), maxf(0.6, h * 0.01))
	draw_polyline(visor + PackedVector2Array([visor[0]]), ink, maxf(1.2, h * 0.03), true)
	# Side pivot: a domed rivet on a little hinge plate, and the lifting peg.
	var pv: Vector2 = H.call(-0.06, -0.08)
	_oval(pv, h * 0.13, h * 0.11, Color(0.42, 0.43, 0.47, alpha))
	draw_circle(pv, h * 0.07, Color(0.7, 0.72, 0.76, alpha))
	draw_circle(pv - Vector2(f * h * 0.02, h * 0.025), h * 0.025, steel_lt)
	draw_arc(pv, h * 0.07, 0.0, TAU, 10, ink, maxf(0.8, h * 0.015))
	var peg: Vector2 = H.call(0.95, 0.3)
	draw_line(peg, H.call(1.0, 0.42), Color(0.45, 0.46, 0.5, alpha), maxf(1.5, h * 0.05), true)
	draw_circle(H.call(1.0, 0.42), h * 0.035, Color(0.7, 0.72, 0.76, alpha))


## Monty's spade, leaning at his back: an ash shaft with a T-grip, iron straps
## riveted down to an oak blade, and an iron shoe nailed round its lower edge.
## While digging it bites into the ground and comes back up.
func _draw_spade(s: float, f: float, lift: float, alpha: float) -> void:
	var c := Vector2(0, -s * 1.7 + lift)
	var dig := 0.0
	if mole == 1:
		dig = maxf(0.0, sin(_mole_fx * TAU * 2.0))
	var grip := c + Vector2(-f * s * (1.2 - 0.5 * dig), -s * (1.35 - 0.3 * dig))
	var sock := c + Vector2(-f * s * (1.02 - 0.55 * dig), s * (0.82 + 0.15 * dig))
	var u := (sock - grip).normalized()   # down the shaft
	var v := Vector2(-u.y, u.x)
	var ink := Color(0.1, 0.07, 0.04, alpha)
	var ash := Color(0.78, 0.65, 0.45, alpha)
	var wsh := s * 0.085
	# Shaft: outlined, a lit edge and a line of grain.
	draw_line(grip, sock, ink, wsh + s * 0.04, true)
	draw_line(grip, sock, ash, wsh, true)
	draw_line(grip + v * wsh * 0.25, sock + v * wsh * 0.25, Color(0.92, 0.82, 0.62, 0.8 * alpha), wsh * 0.25, true)
	draw_line(grip - v * wsh * 0.2 + u * s * 0.3, sock - v * wsh * 0.2 - u * s * 0.4, Color(0.55, 0.42, 0.26, 0.7 * alpha), maxf(0.6, s * 0.012), true)
	# T-grip: a short crosspiece pegged through the top of the shaft.
	var gl := s * 0.2
	draw_line(grip - v * gl, grip + v * gl, ink, wsh * 1.15 + s * 0.04, true)
	draw_line(grip - v * gl, grip + v * gl, ash, wsh * 1.15, true)
	draw_line(grip - v * gl - u * wsh * 0.2, grip + v * gl - u * wsh * 0.2, Color(0.92, 0.82, 0.62, 0.8 * alpha), wsh * 0.3, true)
	draw_circle(grip, s * 0.03, Color(0.45, 0.32, 0.18, alpha))
	# Blade: oak, flat-topped with sloped shoulders, slightly tapered, rounded foot.
	var B := func(x: float, y: float) -> Vector2: return sock + v * x * s + u * y * s
	var blade := PackedVector2Array([B.call(-0.12, 0.0), B.call(-0.27, 0.08), B.call(-0.25, 0.55),
		B.call(-0.2, 0.68), B.call(-0.08, 0.75), B.call(0.08, 0.75), B.call(0.2, 0.68), B.call(0.25, 0.55),
		B.call(0.27, 0.08), B.call(0.12, 0.0)])
	draw_colored_polygon(blade, Color(0.32, 0.33, 0.36, alpha))   # the iron shoe shows round the edge
	var wood := PackedVector2Array([B.call(-0.12, 0.0), B.call(-0.27, 0.08), B.call(-0.21, 0.4),
		B.call(-0.14, 0.54), B.call(0.0, 0.58), B.call(0.14, 0.54), B.call(0.21, 0.4), B.call(0.27, 0.08), B.call(0.12, 0.0)])
	draw_colored_polygon(wood, Color(0.55, 0.4, 0.24, alpha))
	for g in [-0.12, 0.0, 0.12]:   # oak grain
		draw_line(B.call(g, 0.06), B.call(g * 0.8, 0.5), Color(0.4, 0.28, 0.15, 0.7 * alpha), maxf(0.6, s * 0.012), true)
	draw_polyline(PackedVector2Array([B.call(-0.24, 0.3), B.call(-0.21, 0.4), B.call(-0.14, 0.54), B.call(0.0, 0.58), B.call(0.14, 0.54), B.call(0.21, 0.4), B.call(0.24, 0.3)]), Color(0.2, 0.2, 0.22, alpha), maxf(0.8, s * 0.018), true)
	draw_polyline(PackedVector2Array([B.call(-0.16, 0.7), B.call(0.0, 0.74), B.call(0.16, 0.7)]), Color(0.82, 0.84, 0.88, 0.8 * alpha), maxf(0.8, s * 0.02), true)   # worn bright edge
	for n in [[-0.22, 0.38], [-0.15, 0.6], [0.0, 0.66], [0.15, 0.6], [0.22, 0.38]]:   # shoe nails
		draw_circle(B.call(n[0], n[1]), s * 0.018, Color(0.75, 0.77, 0.8, alpha))
	if mole == 1:   # dirt on the blade from digging
		draw_colored_polygon(PackedVector2Array([B.call(-0.2, 0.62), B.call(-0.05, 0.5), B.call(0.12, 0.56), B.call(0.18, 0.68), B.call(0.0, 0.74)]), Color(0.3, 0.2, 0.12, alpha))
	draw_polyline(blade + PackedVector2Array([blade[0]]), ink, maxf(1.0, s * 0.025), true)
	# Iron straps riveted up the shaft from the blade's top.
	for side in [-1.0, 1.0]:
		draw_line(B.call(side * 0.06, 0.04), sock - u * s * 0.32 + v * side * wsh * 0.45, Color(0.4, 0.41, 0.45, alpha), maxf(1.0, s * 0.03), true)
	for r in [0.08, 0.22]:
		draw_circle(sock - u * s * r, s * 0.02, Color(0.78, 0.8, 0.84, alpha))


## A heap of loose earth with a few clods and stones.
func _draw_mound(c: Vector2, r: float, alpha: float) -> void:
	_oval(c + Vector2(0, r * 0.05), r, r * 0.4, Color(0.2, 0.14, 0.09, alpha))
	_oval(c - Vector2(0, r * 0.12), r * 0.8, r * 0.38, Color(0.36, 0.26, 0.17, alpha))
	_oval(c - Vector2(r * 0.15, r * 0.25), r * 0.45, r * 0.2, Color(0.47, 0.35, 0.23, alpha))
	for k in 5:
		var p := c + Vector2(cos(k * 2.3) * r * 0.6, -r * 0.05 + sin(k * 2.3) * r * 0.18)
		draw_circle(p, r * 0.07, Color(0.27, 0.19, 0.12, alpha) if k % 2 else Color(0.5, 0.49, 0.46, alpha))


## Monty tunnelling: a molehill heaving along the trail, a furrow of turned
## earth behind it, a faint tan glow so it reads on a dark map.
func _draw_molehill(s: float, alpha: float) -> void:
	for k in range(7, 0, -1):
		var d := dist - k * 16.0
		if d < 0.0:
			continue
		var p: Vector2 = board.proj(board.path_point(path_idx, d)) - position
		var a := alpha * (1.0 - k / 8.0)
		_oval(p, s * (0.45 - k * 0.03), s * 0.16, Color(0.3, 0.21, 0.13, 0.85 * a))
		_oval(p - Vector2(0, s * 0.05), s * (0.3 - k * 0.02), s * 0.09, Color(0.43, 0.31, 0.2, 0.85 * a))
	var tr := s * 1.6
	draw_texture_rect(_glow_tex(), Rect2(-tr, -tr * 0.6, tr * 2.0, tr * 1.2), false, Color(0.86, 0.74, 0.52, 0.35 * alpha))
	var heave := 1.0 + 0.08 * sin(_t * 9.0)
	_draw_mound(Vector2(0, 0), s * 0.95 * heave, alpha)
	for k in 3:   # a little dust kicked up ahead of it
		var a := fmod(_t * 1.5 + k * 0.33, 1.0)
		draw_circle(Vector2((k - 1) * s * 0.4, -s * 0.2 - a * s * 0.5), s * 0.06 * (1.0 - a), Color(0.6, 0.5, 0.36, 0.6 * (1.0 - a) * alpha))


func _draw_clods(vs: float, alpha: float) -> void:
	for c in _clods:
		var k: float = 1.0 - c[3] / 0.7
		draw_circle(c[0] * vs, c[2] * vs, Color(0.33, 0.23, 0.14, alpha * k))


## Ana, Queen of Ash: a tall ash-grey Wisp cracked with glowing ember seams, in
## a long tattered gown and veil of ash crumbling into flakes at the hem, a
## crown of charred thorned branches with ember tips, pale sorrowful eyes, and
## an iron thurible swinging on a chain, pouring ash smoke. Ash drifts up off
## her all the time.
## Moira, the Mist Mother: a tall, see-through mist-blue Wisp under a long
## mourning veil of mist that falls past her and frays into fog. A thin silver
## circlet with a teardrop moonstone; closed, downcast eyes with long lashes and
## glowing tear trails, drops falling now and then; two little Mist Wisps, her
## children, drifting in her haze; fog pouring off her hem.
func _draw_moira() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var t := _t
	var bob: float = sin(t * 1.4) * s * 0.06
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.7)
	var deep := Color("#5d78b8")
	var pale := Color("#e4eeff")
	var silver := Color("#d8dde8")
	_oval(Vector2(0, 2), s * 1.0, s * 0.28, Color(0, 0, 0, 0.25 * alpha))
	# Fog pouring off her, along the ground.
	for i in 7:
		var u := fposmod(t * 0.25 + i / 7.0, 1.0)
		var x := (i - 3) * s * 0.32 + sin(t * 0.8 + i) * s * 0.15
		var pr := s * (0.6 + 0.9 * u)
		draw_texture_rect(_glow_tex(), Rect2(x - pr, -s * 0.5 - pr * 0.6 + u * s * 0.4, pr * 2.0, pr * 1.2), false, Color(pale, 0.3 * (1.0 - u) * alpha))
	draw_set_transform(Vector2(0, -s * 1.8 + bob), 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	var gr := s * 3.4 * (1.0 + sin(t * 1.1) * 0.05)
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(col, 0.38 * alpha))
	for i in 6:   # haze drifting round her
		var a := t * 0.45 + TAU * i / 6.0
		var off := Vector2(cos(a) * 1.3, sin(a) * 0.7) * s
		var pr := s * (0.95 + 0.2 * sin(t * 1.7 + i))
		draw_texture_rect(_glow_tex(), Rect2(off.x - pr, off.y - pr, pr * 2.0, pr * 2.0), false, Color(pale, 0.22 * alpha))
	# The veil behind her: from the crown, falling wide past her sides to a
	# long hem that frays into fog.
	var back := []
	back.append(Vector2(0, -1.22))
	for k in [[-0.72, -1.05], [-1.12, -0.5], [-1.26, 0.3], [-1.34, 1.1]]:
		back.append(Vector2(k[0], k[1]))
	var nh := 8
	for i in nh + 1:
		var u := float(i) / nh
		var x := lerpf(-1.34, 1.34, u)
		var y := 1.55 - 0.25 * x * x + (0.14 if i % 2 == 0 else -0.02) + 0.05 * sin(t * 1.8 + i * 1.3)
		back.append(Vector2(x, y))
	for k in [[1.26, 0.3], [1.12, -0.5], [0.72, -1.05]]:
		back.append(Vector2(k[0], k[1]))
	var vb := PackedVector2Array()
	for v in back:
		vb.append(v * s + Vector2(sin(t * 1.2 + v.y * 2.0) * s * 0.04 * maxf(0.0, v.y), 0))
	draw_colored_polygon(vb, Color(deep.lerp(col, 0.35), 0.55 * alpha))
	var vb2 := vb.duplicate()
	vb2.append(vb[0])
	draw_polyline(vb2, Color(pale, 0.35 * alpha), maxf(1.0, s * 0.03), true)
	for i in range(6, 6 + nh + 1, 2):   # the hem dissolving into fog
		var pr := s * 0.32
		draw_texture_rect(_glow_tex(), Rect2(vb[i].x - pr, vb[i].y - pr * 0.6, pr * 2.0, pr * 2.0), false, Color(pale, 0.4 * alpha))
	for k in 4:   # long soft folds down the veil
		var x0: float = [-1.0, -0.82, 0.82, 1.0][k]
		draw_line(Vector2(x0 * 0.7, -0.6) * s, Vector2(x0 * 1.15, 1.3) * s, Color(deep, 0.35 * alpha), maxf(1.0, s * 0.035), true)
	# Her body: a big see-through ball of mist, brighter at its heart.
	draw_circle(Vector2.ZERO, s, Color(col, 0.78 * alpha))
	draw_circle(Vector2(0, s * 0.1), s * 0.75, Color(pale, 0.22 * alpha))
	draw_arc(Vector2.ZERO, s, 0.0, TAU, 48, Color(deep, 0.55 * alpha), maxf(1.0, s * 0.03), true)
	# The hood of the veil over her brow, framing her face.
	var hood := PackedVector2Array()
	for i in 21:
		var a := lerpf(PI + 0.15, TAU - 0.15, i / 20.0)
		hood.append(Vector2(cos(a) * s * 1.08, sin(a) * s * 1.12 - s * 0.02))
	for i in 21:
		var u := i / 20.0
		var x := lerpf(0.98, -0.98, u)
		hood.append(Vector2(x * s, (-0.36 - 0.12 * (1.0 - x * x) + 0.5 * pow(absf(x), 3.0)) * s))
	draw_colored_polygon(hood, Color(deep.lerp(col, 0.25), 0.88 * alpha))
	var he := PackedVector2Array()
	for i in range(21, 42):
		he.append(hood[i])
	draw_polyline(he, Color(pale, 0.6 * alpha), maxf(1.0, s * 0.04), true)
	for k in 3:   # folds in the hood
		var x0: float = [-0.45, 0.0, 0.45][k]
		draw_line(Vector2(x0 * 0.5, -1.0) * s, Vector2(x0, -0.5) * s, Color(deep.darkened(0.2), 0.45 * alpha), maxf(1.0, s * 0.03), true)
	# A thin silver circlet across the hood, a teardrop moonstone at its heart.
	var circ := PackedVector2Array()
	for i in 17:
		var x := lerpf(-0.9, 0.9, i / 16.0)
		circ.append(Vector2(x, -0.55 - 0.1 * (1.0 - x * x) + 0.45 * pow(absf(x), 3.0)) * s)
	draw_polyline(circ, Color(silver.darkened(0.4), alpha), maxf(1.6, s * 0.07), true)
	draw_polyline(circ, Color(silver, alpha), maxf(1.0, s * 0.035), true)
	var ms := Vector2(0, -0.6) * s
	var tear := PackedVector2Array([ms + Vector2(0, -0.14) * s, ms + Vector2(0.08, 0.02) * s, ms + Vector2(0, 0.1) * s, ms + Vector2(-0.08, 0.02) * s])
	var mg := 0.7 + 0.3 * sin(t * 2.0)
	draw_texture_rect(_glow_tex(), Rect2(ms - Vector2.ONE * s * 0.3, Vector2.ONE * s * 0.6), false, Color(pale, 0.7 * mg * alpha))
	draw_colored_polygon(tear, Color(Color("#cfe8ff"), alpha))
	draw_polyline(PackedVector2Array([tear[0], tear[1], tear[2], tear[3], tear[0]]), Color(silver.darkened(0.3), alpha), maxf(1.0, s * 0.025), true)
	draw_circle(ms + Vector2(-0.025, -0.03) * s, s * 0.025, Color(1, 1, 1, alpha))
	# Closed, downcast eyes: soft curved lids with long lashes, and tear trails.
	var ink := Color("#1c2440")
	for side in [-1.0, 1.0]:
		var c := Vector2(side * 0.32, 0.02) * s
		var lid := PackedVector2Array()
		for i in 9:
			var u := lerpf(-1.0, 1.0, i / 8.0)
			lid.append(c + Vector2(u * 0.15, 0.05 * (1.0 - u * u)) * s)
		draw_polyline(lid, Color(ink, alpha), maxf(1.4, s * 0.045), true)
		for k in 4:   # lashes, sweeping down and out
			var u: float = lerpf(-0.4, 0.95, k / 3.0) * side
			var p0 := c + Vector2(u * 0.15, 0.05 * (1.0 - u * u)) * s
			draw_line(p0, p0 + Vector2(side * 0.03 + u * 0.03, 0.07) * s, Color(ink, alpha), maxf(1.0, s * 0.022), true)
		var brow := PackedVector2Array([c + Vector2(side * 0.19, -0.07) * s, c + Vector2(side * 0.05, -0.15) * s, c + Vector2(-side * 0.08, -0.23) * s])
		draw_polyline(brow, Color(ink, 0.7 * alpha), maxf(1.0, s * 0.022), true)   # thin brows, lifted at the middle: sorrow
		var tp := c + Vector2(side * 0.1, 0.1) * s   # the tear trail
		var tr := PackedVector2Array([tp, tp + Vector2(side * 0.02, 0.15) * s, tp + Vector2(0, 0.32) * s])
		draw_polyline(tr, Color(pale, 0.55 * alpha), maxf(1.4, s * 0.05), true)
		draw_polyline(tr, Color(1, 1, 1, 0.8 * alpha), maxf(0.8, s * 0.018), true)
		var dk := fposmod(t * 0.5 + (0.5 if side > 0 else 0.0), 1.0)   # a drop slides down and falls
		var dp := tp + Vector2(side * 0.01, 0.32 + dk * 0.7) * s
		draw_circle(dp, s * 0.035 * (1.0 - dk * 0.5), Color(Color("#dff0ff"), (1.0 - dk) * alpha))
	# Her little ones: two tiny Mist Wisps drifting in her haze.
	for i in 2:
		var a := t * 0.6 + PI * i
		var p := Vector2(cos(a) * 1.5, 0.5 + sin(a) * 0.35) * s
		var r := s * 0.2
		draw_texture_rect(_glow_tex(), Rect2(p - Vector2.ONE * r * 2.5, Vector2.ONE * r * 5.0), false, Color(Color("#8fb8ff"), 0.4 * alpha))
		draw_circle(p, r, Color(Color("#8fb8ff"), 0.85 * alpha))
		draw_circle(p + Vector2(-0.35, -0.4) * r, r * 0.22, Color(1, 1, 1, 0.7 * alpha))
		for e in [-1.0, 1.0]:
			draw_circle(p + Vector2(e * 0.33, 0.1) * r, r * 0.13, Color(ink, alpha))
	draw_set_transform(Vector2.ZERO)
	if hp < max_hp and not dead:
		var w := s * 2.2
		var y := -s * 3.6
		draw_rect(Rect2(-w / 2, y, w, 4), Color(0, 0, 0, 0.5 * alpha))
		draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0, 1), 4), Color(pale, alpha))


func _draw_ana() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var t := _t
	var fwd: Vector2 = board.proj(Vector2.ZERO) - board.proj(world)
	var f := -1.0 if fwd.x < -0.01 else 1.0
	var bob: float = sin(t * 1.1) * s * 0.04
	_oval(Vector2(0, 2), s * 1.1, s * 0.3, Color(0, 0, 0, 0.35 * alpha))
	draw_set_transform(Vector2(0, -s * 1.7 + bob), 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	var ember := Color(1.0, 0.52, 0.18)
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.7)
	# Glow: pale ash-white all round, a smouldering ember glow low down.
	var gr := s * 2.8 * (1.0 + sin(t * 1.2) * 0.04)
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr * 1.1, gr * 2.0, gr * 2.2), false, Color(0.92, 0.9, 0.86, 0.3 * alpha))
	var er := s * 1.7
	draw_texture_rect(_glow_tex(), Rect2(-er, s * 0.9 - er, er * 2.0, er * 2.0), false, Color(ember, 0.28 * alpha))
	# High collar: a fan of stiff ash rising behind her, ribbed, ember-edged.
	var hc := Vector2.ZERO
	var hr := s
	var fan := PackedVector2Array([hc + Vector2(-hr * 0.78, hr * 0.2)])
	for i in 13:
		var a := lerpf(PI * 1.02, PI * 1.98, i / 12.0)
		var rr := hr * (1.48 + 0.04 * (1 if i % 2 == 0 else -1))
		fan.append(hc + Vector2(cos(a) * rr, sin(a) * rr * 0.92 + hr * 0.1))
	fan.append(hc + Vector2(hr * 0.78, hr * 0.2))
	draw_colored_polygon(fan, Color(col.darkened(0.4), alpha))
	for i in range(1, fan.size() - 1):
		draw_line(hc + Vector2(0, hr * 0.15), fan[i], Color(0.14, 0.12, 0.11, 0.7 * alpha), maxf(1.0, s * 0.025), true)
	draw_polyline(fan, Color(ember, 0.5 * alpha), maxf(1.0, s * 0.028), true)
	# Body: an ash-grey wisp, like any other, cracked with ember seams.
	draw_circle(hc, hr * 1.04, Color(0.1, 0.09, 0.09, alpha))
	draw_circle(hc, hr, Color(col, alpha))
	draw_circle(hc + Vector2(-f * hr * 0.25, -hr * 0.3), hr * 0.5, Color(col.lightened(0.18), 0.7 * alpha))
	# Ember cracks: glowing seams through the ash, each a soft wide glow laid in
	# a few passes under a thin bright core, with small branches, so they sink in.
	var pulse := 0.6 + 0.4 * sin(t * 1.8) + shed_t * 1.2   # flares as she sheds
	var seams := [
		[Vector2(-0.98, -0.12), Vector2(-0.78, -0.02), Vector2(-0.74, 0.22), Vector2(-0.58, 0.36)],
		[Vector2(0.96, -0.24), Vector2(0.78, -0.04), Vector2(0.82, 0.2), Vector2(0.66, 0.38)],
		[Vector2(-0.62, -0.78), Vector2(-0.5, -0.6), Vector2(-0.6, -0.46)],
		[Vector2(0.55, -0.82), Vector2(0.5, -0.62), Vector2(0.64, -0.48)],
		[Vector2(-0.3, 0.42), Vector2(-0.12, 0.3), Vector2(0.04, 0.4)],
		[Vector2(0.88, 0.42), Vector2(0.7, 0.5)],
		[Vector2(-0.9, 0.45), Vector2(-0.76, 0.5)],
	]
	var branches := [[0, 1, Vector2(-0.88, 0.1)], [1, 2, Vector2(0.95, 0.3)], [3, 1, Vector2(0.38, -0.56)], [4, 1, Vector2(-0.16, 0.18)]]
	for bi in branches:
		seams.append([seams[bi[0]][bi[1]], bi[2]])
	for k in seams.size():
		var seam: Array = seams[k]
		var pts := PackedVector2Array()
		for q in seam:
			pts.append(hc + q * hr)
		var gk := pulse * (0.85 + 0.15 * sin(t * 2.3 + k * 1.9))
		for pass_i in 3:   # the soft glow, widest and faintest first
			var wd := s * (0.2 - pass_i * 0.055)
			draw_polyline(pts, Color(ember, (0.08 + pass_i * 0.07) * gk * alpha), maxf(2.0, wd), true)
		draw_polyline(pts, Color(1.0, 0.68, 0.32, 0.8 * gk * alpha), maxf(1.2, s * 0.04), true)
		draw_polyline(pts, Color(1.0, 0.88, 0.6, 0.7 * gk * alpha), maxf(0.6, s * 0.015), true)
	# What's left of the gown: a short ash shawl wrapped round her lower half,
	# its ragged edge smouldering.
	var sh := PackedVector2Array()
	for i in 13:   # the top edge, a soft curve across her middle
		var u := i / 12.0
		var x := lerpf(-0.97, 0.97, u)
		sh.append(hc + Vector2(x * hr * 0.9, hr * (0.45 + 0.08 * (1.0 - pow(x, 2.0)))))
	var n := 12
	for i in n + 1:   # the hem, right to left: tatters that flutter
		var u := float(i) / n
		var x := lerpf(1.0, -1.0, u)
		var drop := (0.08 if i % 2 == 0 else -0.04) + 0.03 * sin(t * 2.2 + i * 1.7)
		var y := 1.12 - 0.22 * x * x + drop
		sh.append(hc + Vector2(x * hr * 1.32, y * hr))
	draw_colored_polygon(sh, Color(col.darkened(0.32), alpha))
	for k in 3:   # folds, one with a thread of ember
		var x0 := lerpf(-0.5, 0.5, k / 2.0)
		var a := hc + Vector2(x0 * hr, hr * 0.56)
		var b := hc + Vector2(x0 * hr * 1.9, hr * 1.06)
		draw_line(a, b, Color(0.18, 0.16, 0.15, 0.5 * alpha), maxf(1.2, s * 0.04), true)
		if k == 1:
			draw_line(a, b, Color(ember, (0.4 + 0.3 * pulse) * alpha), maxf(0.8, s * 0.015), true)
	var sh_out := sh.duplicate()
	sh_out.append(sh[0])   # close it: the left side, hem back up to the top edge
	draw_polyline(sh_out, Color(0.1, 0.09, 0.09, 0.9 * alpha), maxf(1.0, s * 0.025), true)
	for i in range(14, sh.size(), 2):
		var g := 0.5 + 0.5 * sin(t * 3.0 + i * 2.1)
		draw_circle(sh[i] - Vector2(0, s * 0.02), s * 0.03, Color(ember, (0.35 + 0.5 * g) * alpha))
	# Face: pale almond eyes, pointed at the corners, with grey irises, a soft
	# smoky lid, and a lash line that flicks out at the outer corner, under brows
	# raised at the middle (sorrow).
	var look := Vector2(f * hr * 0.04, 0)
	for side in [-1.0, 1.0]:
		var c: Vector2 = hc + Vector2(side * hr * 0.3, -hr * 0.1) + look
		var w := hr * 0.16
		var eh := hr * 0.085
		var top := PackedVector2Array()
		var bot := PackedVector2Array()
		for i in 13:
			var x := lerpf(-1.0, 1.0, i / 12.0)
			top.append(c + Vector2(x * w, -eh * (1.0 - x * x) + side * x * eh * 0.15))
			bot.append(c + Vector2(x * w, eh * 0.75 * (1.0 - x * x) + side * x * eh * 0.15))
		var lid := PackedVector2Array()   # eyeshadow: a soft band over the whole lid, corner to corner
		for i in 13:
			var x := lerpf(-1.08, 1.08, i / 12.0)
			lid.append(c + Vector2(x * w, -eh * (1.0 - minf(1.0, x * x)) + side * x * eh * 0.15 + eh * 0.1))
		for i in range(12, -1, -1):
			var x := lerpf(-1.08, 1.08, i / 12.0)
			lid.append(c + Vector2(x * w, -eh * (1.0 - minf(1.0, x * x)) + side * x * eh * 0.15 - eh * (0.75 + 0.6 * (1.0 - minf(1.0, x * x)))))
		draw_colored_polygon(lid, Color(0.45, 0.36, 0.45, 0.45 * alpha))
		draw_colored_polygon(lid, Color(0.45, 0.36, 0.45, 0.45 * alpha))
		var eye := top.duplicate()
		for i in range(bot.size() - 1, -1, -1):
			eye.append(bot[i])
		draw_colored_polygon(eye, Color(0.97, 0.96, 0.94, alpha))
		draw_circle(c + look * 0.5 + Vector2(0, eh * 0.05), eh * 0.7, Color(0.5, 0.52, 0.58, alpha))   # iris
		draw_circle(c + look * 0.5 + Vector2(0, eh * 0.05), eh * 0.32, Color(0.12, 0.11, 0.13, alpha))
		draw_circle(c + look * 0.5 + Vector2(-eh * 0.25, -eh * 0.2), eh * 0.15, Color(1, 1, 1, 0.9 * alpha))   # catchlight
		var liner := top.duplicate()   # inner corner to outer, then the wing
		if side < 0.0:
			liner.reverse()
		liner.resize(liner.size() - 1)   # leave the corner off: the wing sweeps out from the lid line
		liner.append(c + Vector2(side * w * 1.36, -eh * 0.45))
		draw_polyline(liner, Color(0.08, 0.06, 0.07, alpha), maxf(1.4, s * 0.032), true)
		draw_polyline(bot, Color(0.2, 0.18, 0.2, 0.5 * alpha), maxf(0.8, s * 0.015), true)
		draw_line(c + Vector2(-side * hr * 0.1, -hr * 0.3), c + Vector2(side * hr * 0.18, -hr * 0.23), Color(0.12, 0.1, 0.1, alpha), maxf(1.4, s * 0.035), true)   # inner end raised: sorrow
	# Crown: a circlet of charred branches round her brow, its tines fanning out
	# (tallest in the middle, forked, with side thorns), the tips glowing like embers.
	var bandc := hc + Vector2(0, -hr * 0.58)
	var band := PackedVector2Array()
	for i in 25:
		var a := lerpf(0.0, PI, i / 24.0)
		band.append(bandc + Vector2(cos(a) * hr * 0.86, sin(a) * hr * 0.16))
	draw_polyline(band, Color(0.1, 0.08, 0.07, alpha), maxf(2.5, s * 0.09), true)
	draw_polyline(band, Color(0.34, 0.25, 0.2, alpha), maxf(1.0, s * 0.03), true)
	for i in 7:
		var u := (i - 3) / 3.0   # -1 .. 1 across the brow
		var base := bandc + Vector2(u * hr * 0.8, hr * 0.16 * sqrt(maxf(0.0, 1.0 - u * u)) - hr * 0.02)
		var ln := hr * (0.62 - 0.24 * absf(u)) * (1.0 if i % 2 == 1 or i == 3 else 0.85)
		var dir := Vector2(u * 0.55, -1.0).normalized()
		var tip := base + dir * ln
		var mid := base + dir * ln * 0.55 + Vector2(-dir.y, dir.x) * hr * 0.04 * (1 if i % 2 else -1)
		var dark := Color(0.1, 0.08, 0.07, alpha)
		draw_polyline(PackedVector2Array([base, mid, tip]), dark, maxf(1.8, s * 0.06), true)
		draw_polyline(PackedVector2Array([base, mid, tip]), Color(0.36, 0.27, 0.22, alpha), maxf(0.7, s * 0.02), true)
		var tips := [tip]
		if absf(u) < 0.5:   # the middle three fork near the top
			var fk := mid.lerp(tip, 0.5)
			var tip2 := fk + (dir.rotated(0.6 if u >= 0.0 else -0.6)) * ln * 0.35
			draw_line(fk, tip2, dark, maxf(1.4, s * 0.045), true)
			tips.append(tip2)
		var th := mid + dir.rotated(-1.1 if u <= 0.0 else 1.1) * hr * 0.14   # a side thorn
		draw_line(mid, th, dark, maxf(1.2, s * 0.035), true)
		for tp in tips:
			var g := 0.55 + 0.45 * sin(t * 2.4 + u * 5.0)
			draw_texture_rect(_glow_tex(), Rect2(tp - Vector2.ONE * s * 0.13, Vector2.ONE * s * 0.26), false, Color(ember, 0.6 * g * alpha))
			draw_circle(tp, s * 0.032, Color(1.0, 0.8, 0.45, (0.6 + 0.4 * g) * alpha))
	draw_set_transform(Vector2.ZERO)
	_draw_thurible(s, f, bob, alpha)
	_draw_ash_flakes(s, bob, alpha)


## Ana's thurible: a pierced iron censer on a chain, swinging at her side; ember
## light shows through its holes and ash smoke curls up out of it.
func _draw_thurible(s: float, f: float, bob: float, alpha: float) -> void:
	var c := Vector2(0, -s * 1.7 + bob)
	var hang := c + Vector2(f * s * 1.1, -s * 0.05)
	var sw := sin(_t * 1.6) * 0.32
	var down := Vector2(sin(sw), cos(sw))
	var L := s * 1.05
	var pot := hang + down * L
	var iron := Color(0.28, 0.27, 0.28, alpha)
	var iron_lt := Color(0.55, 0.53, 0.52, alpha)
	var ember := Color(1.0, 0.55, 0.2)
	for i in 9:   # chain links, alternately face-on and edge-on
		var p := hang + down * L * (i + 0.5) / 9.0
		if i % 2 == 0:
			draw_arc(p, s * 0.045, 0.0, TAU, 8, iron_lt, maxf(1.0, s * 0.02))
		else:
			draw_line(p - down * s * 0.05, p + down * s * 0.05, iron_lt, maxf(1.0, s * 0.025), true)
	draw_circle(hang, s * 0.06, iron)
	var r := s * 0.26
	var side := Vector2(down.y, -down.x)
	# Smoke: grey puffs rising and spreading from the lid.
	for k in 7:
		var a := fmod(_t * 0.45 + k / 7.0, 1.0)
		var p := pot - down * r + Vector2(sin(_t * 1.2 + k * 1.3) * s * 0.25 * a, -a * s * 1.8)
		draw_circle(p, s * (0.08 + 0.2 * a), Color(0.6, 0.58, 0.56, 0.35 * (1.0 - a) * alpha))
	draw_texture_rect(_glow_tex(), Rect2(pot - Vector2.ONE * r * 2.2, Vector2.ONE * r * 4.4), false, Color(ember, 0.35 * alpha))
	# The bowl: an iron sphere, its upper half a pierced lid with a finial.
	draw_circle(pot, r * 1.06, Color(0.08, 0.07, 0.07, alpha))
	draw_circle(pot, r, iron)
	draw_arc(pot, r * 0.8, PI * 1.1, PI * 1.55, 8, Color(0.7, 0.68, 0.66, 0.8 * alpha), maxf(1.0, r * 0.12))
	draw_line(pot - side * r, pot + side * r, Color(0.12, 0.11, 0.11, alpha), maxf(1.2, r * 0.1), true)   # the lid's rim
	for i in 5:   # pierced holes in the lid, glowing
		var u := (i - 2) * 0.36
		var hp := pot + side * u * r - down * r * (0.45 + 0.12 * (1.0 - absf(u)))
		var g := 0.6 + 0.4 * sin(_t * 4.0 + i)
		draw_circle(hp, r * 0.11, Color(1.0, 0.7, 0.3, g * alpha))
	for i in 3:
		var hp := pot + side * (i - 1) * r * 0.45 + down * r * 0.45
		draw_circle(hp, r * 0.08, Color(1.0, 0.6, 0.25, 0.7 * alpha))
	draw_circle(pot - down * r * 1.08, r * 0.14, iron_lt)   # finial
	draw_line(pot + down * r * 0.95, pot + down * r * 1.25, iron, maxf(1.5, r * 0.25), true)   # foot
	draw_line(pot + down * r * 1.25 - side * r * 0.3, pot + down * r * 1.25 + side * r * 0.3, iron, maxf(1.5, r * 0.15), true)


## Ash flakes and a few embers drifting up off her.
func _draw_ash_flakes(s: float, bob: float, alpha: float) -> void:
	var c := Vector2(0, -s * 1.7 + bob)
	for i in 16:
		var a := fmod(_t * (0.18 + 0.02 * (i % 4)) + i * 0.137, 1.0)
		var x := sin(i * 7.3) * s * 1.2 + sin(_t * 1.1 + i) * s * 0.2
		var p := c + Vector2(x, s * 1.4 - a * s * 4.0)
		var k := sin(PI * a)
		if i % 5 == 0:
			draw_circle(p, s * 0.03, Color(1.0, 0.6, 0.25, 0.8 * k * alpha))
		else:
			var rot := _t * 2.0 + i
			var d := Vector2(cos(rot), sin(rot)) * s * 0.05
			var e := Vector2(-d.y, d.x) * 0.5
			draw_colored_polygon(PackedVector2Array([p - d, p - e, p + d, p + e]), Color(0.72, 0.7, 0.67, 0.75 * k * alpha))


func _draw_boris() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var bob: float = sin(_t * 1.6) * 2.5 * board.view_scale
	var wall := shielding()
	_oval(Vector2(0, 2), s * 0.75, s * 0.22, Color(0, 0, 0, 0.3 * alpha))
	draw_set_transform(Vector2(0, -s * 1.7 + bob), 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	var pulse := 1.0 + sin(_t * 2.4) * 0.07
	var gr: float = s * 2.8 * pulse
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(0.3, 0.95, 0.4, 0.55 * alpha))
	# Where the buckler sits: orbiting slowly, or swung out front (towards the fire) in Shield Wall.
	var fwd: Vector2 = board.proj(Vector2.ZERO) - board.proj(world)
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector2.DOWN
	var orbit := Vector2(cos(_t * 1.3), sin(_t * 1.3) * 0.45)
	var bpos: Vector2 = (fwd * Vector2(1.0, 0.45) * s * 0.95 + Vector2(0, s * 0.55)) if wall else orbit * s * 1.45
	var brad := s * (0.6 if wall else 0.4)
	var behind := not wall and orbit.y < 0.0
	if behind:
		_draw_buckler(bpos, brad, alpha)
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.8)
	draw_circle(Vector2.ZERO, s, Color(col, 0.97 * alpha))
	# Green swirls blended into the red: three spiral arms of soft, overlapping
	# blobs that fade in from the core and turn slowly.
	for i in 3:
		var a0 := _t * 0.7 + i * TAU / 3.0
		for j in 30:
			var f := j / 29.0
			var a := a0 + f * 4.6
			var r := s * lerpf(0.06, 0.72, f)
			var blob := s * lerpf(0.05, 0.15, f)
			var g := Color(0.3, 0.9, 0.35).lerp(Color(0.55, 1.0, 0.5), f)
			draw_circle(Vector2(0, s * 0.15) + Vector2(cos(a), sin(a) * 0.85) * r, blob, Color(g, 0.32 * sin(PI * minf(1.0, f * 1.15)) * alpha))
			draw_circle(Vector2(0, s * 0.15) + Vector2(cos(a), sin(a) * 0.85) * r, blob * 2.0, Color(g, 0.08 * sin(PI * minf(1.0, f * 1.15)) * alpha))
	draw_circle(Vector2(-s * 0.35, -s * 0.05), s * 0.5, Color(1, 0.5, 0.4, 0.1 * alpha))
	# Gjermundbu helmet: a rounded iron cap with a ridge strap and a short spike
	# on top, a broad brow band, and below it the spectacle guard: two rounded eye
	# openings ringed in thick iron, meeting in a V over a nose plate that runs
	# down to a point.
	var iron := Color(0.5, 0.52, 0.56, alpha)
	var mid := Color(0.38, 0.39, 0.43, alpha)
	var dark := Color(0.2, 0.2, 0.23, alpha)
	var rim := -s * 0.38   # bottom of the brow band
	var band := s * 0.2
	var cap := PackedVector2Array()
	var top := rim - band
	for j in 19:
		var a := lerpf(PI + asin(-top / s), TAU - asin(-top / s), j / 18.0)
		cap.append(Vector2(cos(a) * s * 1.05, sin(a) * s * 1.05))
	draw_colored_polygon(cap, iron)
	var bw := sqrt(maxf(0.0, s * s - rim * rim)) * 1.05
	var tw := sqrt(maxf(0.0, s * s - top * top)) * 1.05
	draw_colored_polygon(PackedVector2Array([Vector2(-tw, top), Vector2(tw, top), Vector2(bw, rim), Vector2(-bw, rim)]), mid)
	draw_line(Vector2(-tw, top), Vector2(tw, top), dark, maxf(1.5, s * 0.04))
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.09, -s * 1.04), Vector2(s * 0.09, -s * 1.04), Vector2(s * 0.09, top), Vector2(-s * 0.09, top)]), mid)   # ridge strap
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.05, -s * 1.03), Vector2(0, -s * 1.3), Vector2(s * 0.05, -s * 1.03)]), mid)   # spike
	draw_circle(Vector2(-s * 0.42, -s * 0.78), s * 0.09, Color(1, 1, 1, 0.3 * alpha))
	var look: Vector2 = fwd * s * 0.04
	# The guard plate: from the band, round under each eye, to a point under the nose.
	var plate := PackedVector2Array()
	plate.append(Vector2(-s * 0.8, rim))
	for j in 9:
		var a := lerpf(PI, PI * 0.5, j / 8.0)
		plate.append(Vector2(-s * 0.36, rim + s * 0.08) + Vector2(cos(a) * s * 0.44, sin(a) * s * 0.42))
	plate.append(Vector2(0, rim + s * 0.62))
	for j in 9:
		var a := lerpf(PI * 0.5, 0.0, j / 8.0)
		plate.append(Vector2(s * 0.36, rim + s * 0.08) + Vector2(cos(a) * s * 0.44, sin(a) * s * 0.42))
	plate.append(Vector2(s * 0.8, rim))
	draw_colored_polygon(plate, mid)
	draw_polyline(plate, dark, maxf(1.5, s * 0.04), true)
	var ink := Color(0.1, 0.02, 0.02, alpha)
	for side in [-1.0, 1.0]:
		# The eye opening: rounded below, pointed up into the V by the nose.
		var c := Vector2(side * s * 0.36, rim + s * 0.12)
		var hole := PackedVector2Array()
		for j in 13:
			var a := lerpf(-0.15 * PI, 1.15 * PI, j / 12.0)
			hole.append(c + Vector2(cos(a) * s * 0.27 * side, sin(a) * s * 0.22))
		hole.append(c + Vector2(-side * s * 0.25, -s * 0.13))
		hole.append(c + Vector2(-side * s * 0.05, -s * 0.2))
		hole.append(c + Vector2(side * s * 0.25, -s * 0.12))
		draw_colored_polygon(hole, Color(0.16, 0.02, 0.03, alpha))
		draw_polyline(hole + PackedVector2Array([hole[0]]), dark, maxf(1.5, s * 0.05), true)
		# Angry eyes glowing in the dark: a hard lid slanting down to the nose.
		var e := c + look + Vector2(0, s * 0.02)
		var eg := s * 0.32
		draw_texture_rect(_glow_tex(), Rect2(e.x - eg, e.y - eg, eg * 2.0, eg * 2.0), false, Color(0.8, 1.0, 0.3, 0.55 * alpha))
		var eye := PackedVector2Array([e + Vector2(side * s * 0.23, -s * 0.1), e + Vector2(-side * s * 0.2, s * 0.02),
			e + Vector2(-side * s * 0.12, s * 0.12), e + Vector2(side * s * 0.05, s * 0.14), e + Vector2(side * s * 0.2, s * 0.06)])
		draw_colored_polygon(eye, Color(0.95, 1.0, 0.5, alpha))
		draw_circle(e + Vector2(side * s * 0.0, s * 0.06), s * 0.055, ink)
		draw_line(e + Vector2(side * s * 0.27, -s * 0.15), e + Vector2(-side * s * 0.24, s * 0.0), ink, maxf(3.0, s * 0.09))
	if not behind:
		_draw_buckler(bpos, brad, alpha)
	draw_set_transform(Vector2.ZERO)


## Cinderhal, the Ember King: a huge charcoal Wisp with molten gold streaks glowing
## through him, in an embroidered crimson velvet mantle with an ermine hem and
## shoulder cape, a gold chain and medallion, stern gold eyes and a tall gold crown
## sat on his head. Mid-Coronation the crown blazes and gold rings rise; Crownless
## the crown is gone, his streaks burn red and he shakes.
## Robert, the Red God: a deep crimson Wisp with a pulsing molten-gold core, a
## great gold aureole of rays turning behind him (cracking as his altars fall,
## shattering when the last does), a floating gold ring above his head, two
## short horns of flame, blazing white eyes under fierce brows, and red embers
## drifting down off him.
func _draw_robert() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var t := _t
	var bob: float = sin(t * 1.4) * s * 0.05
	_oval(Vector2(0, 2), s * 0.9, s * 0.25, Color(0, 0, 0, 0.32 * alpha))
	draw_set_transform(Vector2(0, -s * 1.7 + bob), 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	var gold := Color(1.0, 0.78, 0.3)
	# The aureole: a gold disc of rays, turning; cracked per fallen altar.
	var up := altars_up if altars_up >= 0 else 3
	if up > 0:
		var gr := s * 3.0
		draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(1.0, 0.55, 0.2, 0.35 * alpha))
		var rot := t * 0.1
		draw_circle(Vector2.ZERO, s * 1.55, Color(1.0, 0.72, 0.3, 0.16 * alpha))   # a soft gold disc
		for i in 16:   # slender rays, long and short in turn
			var a := rot + i * TAU / 16.0
			var dir := Vector2(cos(a), sin(a))
			var nrm := Vector2(-dir.y, dir.x)
			var ln := s * (2.15 if i % 2 == 0 else 1.8)
			var w := s * (0.06 if i % 2 == 0 else 0.04)
			draw_colored_polygon(PackedVector2Array([dir * s * 1.3 + nrm * w, dir * ln, dir * s * 1.3 - nrm * w]), Color(gold, (0.7 if i % 2 == 0 else 0.45) * alpha))
		draw_arc(Vector2.ZERO, s * 1.3, 0.0, TAU, 64, Color(gold, 0.9 * alpha), maxf(2.0, s * 0.08), true)
		draw_arc(Vector2.ZERO, s * 1.55, 0.0, TAU, 64, Color(gold, 0.45 * alpha), maxf(1.5, s * 0.035), true)
		for c in 3 - up:   # cracks: a dark jagged split across the ring band
			var a := -0.4 + c * 2.3
			var pts := PackedVector2Array()
			for j in 4:
				var aa := a + (0.07 if j % 2 else -0.07)
				pts.append(Vector2(cos(aa), sin(aa)) * s * (1.2 + j * 0.13))
			draw_polyline(pts, Color(0.2, 0.03, 0.02, 0.95 * alpha), maxf(2.0, s * 0.07), true)
	elif _fall_fx < 1.6:   # shattered: gold shards flying out and fading
		var f := _fall_fx / 1.6
		for i in 16:
			var a := i * TAU / 16.0 + 0.2
			var p := Vector2(cos(a), sin(a)) * s * (1.3 + f * 2.4) + Vector2(0, f * f * s * 1.5)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.08, 0), p + Vector2(0, -s * 0.16), p + Vector2(s * 0.08, 0.02 * s)]), Color(gold, (1.0 - f) * alpha))
	# A red glow, deeper once he has fallen.
	var rg := s * 2.1 * (1.0 + 0.06 * sin(t * 2.2))
	draw_texture_rect(_glow_tex(), Rect2(-rg, -rg, rg * 2.0, rg * 2.0), false, Color(0.9, 0.1, 0.08, 0.5 * alpha))
	# Horns of flame.
	for side in [-1.0, 1.0]:
		var base := Vector2(side * s * 0.55, -s * 0.72)
		var flick := sin(t * 7.0 + side) * s * 0.06
		var tip := base + Vector2(side * s * 0.38 + flick, -s * 0.62)
		var mid := base + Vector2(side * s * 0.05, -s * 0.35)
		draw_colored_polygon(PackedVector2Array([base - Vector2(side * s * 0.2, 0), mid + Vector2(side * s * 0.12, 0), tip, base + Vector2(side * s * 0.14, s * 0.06)]), Color(1.0, 0.35, 0.1, alpha))
		draw_colored_polygon(PackedVector2Array([base - Vector2(side * s * 0.08, -s * 0.02), base.lerp(tip, 0.75), base + Vector2(side * s * 0.08, s * 0.04)]), Color(1.0, 0.8, 0.35, alpha))
	# The body: deep crimson over a pulsing molten-gold core.
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color(1.0, 0.8, 0.6), 0.3)
	draw_circle(Vector2.ZERO, s, Color(col, alpha))
	var core := 0.5 + 0.25 * sin(t * 2.2)   # the molten core: a soft glow deep inside, low in his body
	var cr := s * 0.95
	draw_texture_rect(_glow_tex(), Rect2(Vector2(-cr, -cr + s * 0.3), Vector2(cr, cr) * 2.0), false, Color(1.0, 0.55, 0.12, core * 0.45 * alpha))
	draw_circle(Vector2(-s * 0.35, -s * 0.42), s * 0.36, Color(1, 0.8, 0.75, 0.08 * alpha))
	# Blazing white eyes under fierce brows.
	var fwd: Vector2 = board.proj(Vector2.ZERO) - board.proj(world)
	var look: Vector2 = (fwd.normalized() if fwd.length() > 0.01 else Vector2.DOWN) * s * 0.03
	var ink := Color(0.12, 0.0, 0.02, alpha)
	for side in [-1.0, 1.0]:
		var e := Vector2(side * s * 0.3, -s * 0.16) + look
		var eg := s * 0.3
		draw_texture_rect(_glow_tex(), Rect2(e.x - eg, e.y - eg, eg * 2.0, eg * 2.0), false, Color(1, 0.95, 0.85, 0.6 * alpha))
		draw_colored_polygon(PackedVector2Array([e + Vector2(-side * s * 0.18, -s * 0.02), e + Vector2(side * s * 0.16, -s * 0.07),
			e + Vector2(side * s * 0.2, s * 0.02), e + Vector2(-side * s * 0.08, s * 0.07)]), Color(1, 1, 0.95, alpha))
		draw_line(e + Vector2(-side * s * 0.26, -s * 0.06), e + Vector2(side * s * 0.24, -s * 0.2), ink, maxf(3.0, s * 0.09))
	# A gold crown-circlet on his brow, between his horns: a ring with five points on its front.
	var ry := -s * 0.86 + sin(t * 1.8) * s * 0.02
	var rx := s * 0.56
	var rz := s * 0.14
	_oval_ring(Vector2(0, ry), rx, rz, Color(gold, alpha))
	for i in 5:
		var a := PI * (0.15 + 0.7 * i / 4.0)
		var b := Vector2(cos(a) * rx, ry + sin(a) * rz)
		var hgt := s * (0.34 if i == 2 else (0.26 if i % 2 else 0.2))
		draw_colored_polygon(PackedVector2Array([b + Vector2(-s * 0.05, 0), b + Vector2(0, -hgt), b + Vector2(s * 0.05, 0)]), Color(gold, alpha))
	draw_circle(Vector2(0, ry + rz - s * 0.24), s * 0.035, Color(1.0, 0.3, 0.2, alpha))
	# Embers drifting down off him.
	for i in 6:
		var f := fmod(t * 0.35 + i / 6.0, 1.0)
		var x := sin(i * 2.7 + t * 0.6) * s * 0.9
		draw_circle(Vector2(x, s * 0.4 + f * s * 1.6), s * 0.04 * (1.0 - f), Color(1.0, 0.35, 0.15, (1.0 - f) * alpha))
	draw_set_transform(Vector2.ZERO)


## A Red Altar: a stepped stone plinth holding a small crimson-and-gold statue of
## Robert (an orb under a gold halo), glowing; cracks spread through it as it
## weakens, and it bursts apart when broken.
func _draw_altar() -> void:
	var s: float = 19.5 * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var dmg := 1.0 - hp / max_hp
	var t := _t
	_oval(Vector2(0, 3), s * 1.5, s * 0.45, Color(0, 0, 0, 0.35 * alpha))
	var gr := s * 2.4 * (1.0 + 0.05 * sin(t * 2.0))
	draw_texture_rect(_glow_tex(), Rect2(Vector2(-gr, -gr - s * 1.6), Vector2(gr, gr) * 2.0), false, Color(0.9, 0.12, 0.1, 0.35 * alpha))
	var stone := Color(0.32, 0.26, 0.26).lerp(Color(1, 0.9, 0.85), 0.25 if _flash > 0.0 else 0.0)
	# Two steps and a pillar.
	draw_rect(Rect2(-s * 1.2, -s * 0.5, s * 2.4, s * 0.5), Color(stone.darkened(0.25), alpha))
	draw_rect(Rect2(-s * 0.9, -s * 1.0, s * 1.8, s * 0.5), Color(stone, alpha))
	draw_rect(Rect2(-s * 0.55, -s * 2.0, s * 1.1, s * 1.0), Color(stone.lightened(0.08), alpha))
	draw_rect(Rect2(-s * 0.9, -s * 1.0, s * 1.8, s * 0.08), Color(1.0, 0.75, 0.3, 0.8 * alpha))
	draw_rect(Rect2(-s * 0.65, -s * 2.1, s * 1.3, s * 0.12), Color(1.0, 0.75, 0.3, 0.9 * alpha))
	# The statue: a crimson orb with a gold halo of rays.
	var c := Vector2(0, -s * 2.75)
	for i in 12:
		var a := i * TAU / 12.0 + t * 0.2
		draw_line(c + Vector2(cos(a), sin(a)) * s * 0.55, c + Vector2(cos(a), sin(a)) * s * 0.85, Color(1.0, 0.78, 0.3, 0.85 * alpha), maxf(1.5, s * 0.08))
	draw_circle(c, s * 0.55, Color(0.63, 0.07, 0.11, alpha))
	draw_circle(c + Vector2(0, s * 0.08), s * 0.24, Color(1.0, 0.65, 0.2, (0.55 + 0.25 * sin(t * 2.4)) * alpha))
	# Cracks spread as it weakens.
	var cracks := int(dmg * 5.0)
	for i in cracks:
		var x := -s * 0.4 + i * s * 0.22
		draw_polyline(PackedVector2Array([Vector2(x, -s * 2.0), Vector2(x + s * 0.12, -s * 1.6), Vector2(x - s * 0.05, -s * 1.25), Vector2(x + s * 0.1, -s * 0.9)]),
			Color(0.08, 0.02, 0.02, 0.9 * alpha), maxf(1.5, s * 0.07))
	if sealed:   # a red ward over it, runes turning, until Robert's wave
		var c2 := Vector2(0, -s * 1.7)
		var rr := s * 2.0
		draw_circle(c2, rr, Color(0.9, 0.15, 0.12, (0.12 + 0.04 * sin(t * 2.5)) * alpha))
		draw_arc(c2, rr, 0.0, TAU, 48, Color(1.0, 0.45, 0.3, 0.7 * alpha), maxf(1.5, s * 0.07), true)
		for i in 8:
			var a := t * 0.6 + i * TAU / 8.0
			var p := c2 + Vector2(cos(a), sin(a)) * rr * 0.86
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.14), p + Vector2(s * 0.1, 0), p + Vector2(0, s * 0.14), p + Vector2(-s * 0.1, 0)]), Color(1.0, 0.7, 0.35, 0.8 * alpha))
	# A small health bar.
	if hp < max_hp and not dead:
		var w := s * 2.2
		draw_rect(Rect2(-w / 2.0, -s * 3.75, w, s * 0.22), Color(0, 0, 0, 0.7 * alpha))
		draw_rect(Rect2(-w / 2.0, -s * 3.75, w * hp / max_hp, s * 0.22), Color(0.95, 0.3, 0.25, alpha))


## Horace, the Skilled: a gold Wisp with a deep orange swirl turning round his
## face, a flickering silver and red aura, steady determined eyes, and a faint
## bronze star behind him. Arcs through the air on a leap; his Studied source
## shows on a small bronze plate under him.
func _draw_horace() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var t := _t
	var bob: float = sin(t * 2.2) * s * 0.06
	var lift := 0.0
	if _leap_t >= 0.0:
		var f: float = minf(1.0, _leap_t / Defs.SPIRITS[kind]["leap_time"])
		lift = 4.0 * f * (1.0 - f) * s * 2.2
	_oval(Vector2(0, 2), s * 0.85 * (1.0 - lift / (s * 5.0)), s * 0.24, Color(0, 0, 0, 0.32 * alpha))
	draw_set_transform(Vector2(0, -s * 1.7 + bob - lift), 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	# A faint bronze star behind him, slowly turning.
	var star := PackedVector2Array()
	for i in 10:
		var a := t * 0.15 - PI * 0.5 + i * PI / 5.0
		star.append(Vector2(cos(a), sin(a)) * s * (2.05 if i % 2 == 0 else 0.85))
	draw_colored_polygon(star, Color(0.69, 0.47, 0.23, 0.11 * alpha))
	# Aura: a red inner glow and a silver outer one, breathing out of step.
	var gs := s * 2.4 * (1.0 + 0.07 * sin(t * 2.0 + PI))
	draw_texture_rect(_glow_tex(), Rect2(-gs, -gs, gs * 2.0, gs * 2.0), false, Color(0.85, 0.88, 0.95, 0.32 * alpha))
	var gr := s * 1.75 * (1.0 + 0.07 * sin(t * 2.0))
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(1.0, 0.18, 0.12, 0.55 * alpha))
	for i in 14:   # flickering tongues, silver and red in turn
		var a := i * TAU / 14.0 + t * 0.4
		var ln := s * (0.28 + 0.14 * sin(t * 3.0 + i * 1.7))
		var base := Vector2(cos(a), sin(a)) * s * 0.96
		var tip := Vector2(cos(a + 0.12), sin(a + 0.12)) * (s * 0.96 + ln)
		var c := Color(1.0, 0.22, 0.16) if i % 2 == 0 else Color(0.88, 0.9, 1.0)
		var side := Vector2(-sin(a), cos(a)) * s * 0.18
		draw_colored_polygon(PackedVector2Array([base - side, tip, base + side]), Color(c, 0.21 * alpha))
		var g := s * 0.32
		var m := (base + tip) * 0.5
		draw_texture_rect(_glow_tex(), Rect2(m.x - g, m.y - g, g * 2.0, g * 2.0), false, Color(c, 0.07 * alpha))
	# The golden body, with the deep orange swirl turning round his face.
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color(1.0, 0.95, 0.8), 0.35)
	draw_circle(Vector2.ZERO, s, Color(col, alpha))
	draw_circle(Vector2(0, s * 0.18), s * 0.92, Color(0.85, 0.6, 0.15, 0.55 * alpha))
	for k in 3:
		var pts := PackedVector2Array()
		var a0 := t * 0.9 + k * TAU / 3.0
		for j in 26:
			var f := j / 25.0
			var a := a0 + f * 1.9
			pts.append(Vector2(cos(a), sin(a) * 0.95) * s * (0.9 - f * 0.22))
		_streak(pts, s * 0.34, Color(0.88, 0.36, 0.06, 0.28 * alpha))
		_streak(pts, s * 0.16, Color(0.95, 0.42, 0.08, 0.55 * alpha))
		_streak(pts, s * 0.05, Color(1.0, 0.62, 0.22, 0.7 * alpha))
	draw_circle(Vector2(0, s * 0.02), s * 0.5, Color(col, 0.85 * alpha))
	draw_circle(Vector2(-s * 0.36, -s * 0.42), s * 0.36, Color(1, 0.97, 0.8, 0.18 * alpha))
	# Determined eyes: narrowed and steady, brows angled in hard; a set mouth.
	var fwd: Vector2 = board.proj(Vector2.ZERO) - board.proj(world)
	var look: Vector2 = (fwd.normalized() if fwd.length() > 0.01 else Vector2.DOWN) * s * 0.03
	var ink := Color(0.12, 0.05, 0.02, alpha)
	for side in [-1.0, 1.0]:
		var e := Vector2(side * s * 0.27, -s * 0.06)
		var eg := s * 0.26
		draw_texture_rect(_glow_tex(), Rect2(e.x - eg, e.y - eg, eg * 2.0, eg * 2.0), false, Color(1, 1, 0.95, 0.35 * alpha))
		draw_colored_polygon(PackedVector2Array([e + Vector2(-side * s * 0.21, s * 0.01), e + Vector2(-side * s * 0.08, -s * 0.07),
			e + Vector2(side * s * 0.15, -s * 0.08), e + Vector2(side * s * 0.22, -s * 0.01),
			e + Vector2(side * s * 0.06, s * 0.09), e + Vector2(-side * s * 0.11, s * 0.08)]), Color(1.0, 0.98, 0.88, alpha))
		draw_circle(e + look + Vector2(-side * s * 0.02, 0), s * 0.07, ink)
		draw_circle(e + look + Vector2(-side * s * 0.035, -s * 0.02), s * 0.016, Color(1, 1, 1, alpha))
		draw_line(e + Vector2(-side * s * 0.24, -s * 0.08), e + Vector2(side * s * 0.24, -s * 0.2), ink, maxf(3.0, s * 0.075))
	draw_line(Vector2(-s * 0.13, s * 0.3), Vector2(s * 0.13, s * 0.3), Color(ink, 0.8 * alpha), maxf(2.0, s * 0.045))
	if _studied_fx < 0.7:   # just Studied a new source: a silver ring snaps out
		var f := _studied_fx / 0.7
		draw_arc(Vector2.ZERO, s * (1.0 + f * 1.4), 0.0, TAU, 40, Color(0.9, 0.92, 1.0, (1.0 - f) * alpha), maxf(2.0, s * 0.1 * (1.0 - f)), true)
	draw_set_transform(Vector2.ZERO)
	if studied_src != "" and not dead:   # Studied: a bronze plate naming the source
		var txt := "Studied: %s" % Defs.STUDIED_NAMES.get(studied_src, studied_src)
		var fs := 15
		var font: Font = Style.BODY_MEDIUM
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y := s * 0.55
		draw_rect(Rect2(-w * 0.5 - 7.0, y, w + 14.0, fs + 8.0), Color(0.16, 0.1, 0.05, 0.82 * alpha))
		draw_rect(Rect2(-w * 0.5 - 7.0, y, w + 14.0, fs + 8.0), Color(0.75, 0.5, 0.25, 0.9 * alpha), false, 1.5)
		draw_string(font, Vector2(-w * 0.5, y + fs + 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.86, 0.6, alpha))


func _draw_king() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var bob: float = sin(_t * 1.2) * 2.5 * board.view_scale
	var ck := 0.0   # Coronation progress 0..1
	if crowning():
		ck = 1.0 - _crown / Defs.SPIRITS[kind]["crown_time"]
	var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * s * 0.03 if crownless else Vector2.ZERO
	_oval(Vector2(0, 2), s * 0.9, s * 0.25, Color(0, 0, 0, 0.32 * alpha))
	if crowning():   # gold rings rising off the dais
		for i in 3:
			var f := fmod(_t * 0.8 + i / 3.0, 1.0)
			_oval_ring(Vector2(0, 2 - f * s * 0.6), s * (0.9 + f * 0.9), s * (0.26 + f * 0.26), Color(1, 0.8, 0.3, (1.0 - f) * 0.7 * alpha))
	draw_set_transform(Vector2(0, -s * 1.7 + bob) + shake, 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	var pulse := 1.0 + sin(_t * 1.8) * 0.06
	var gc := Color(1.0, 0.35, 0.15) if crownless else Color(1.0, 0.78, 0.3)
	var gr: float = s * (2.7 + ck * 0.8) * pulse
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(gc, (0.5 + ck * 0.35) * alpha))
	_draw_mantle(s, alpha)
	# The body, with molten streaks glowing through it.
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color(1.0, 0.8, 0.55), 0.25)
	draw_circle(Vector2.ZERO, s, Color(col, 0.98 * alpha))
	var lava := Color(1.0, 0.38, 0.14) if crownless else Color(1.0, 0.72, 0.26)
	var glow_k := 0.6 + 0.3 * sin(_t * 1.6) + ck * 0.3
	for st in [[Vector2(-0.95, -0.3), Vector2(-0.3, 0.0), Vector2(0.35, 0.78), 0.0],
			[Vector2(-0.99, 0.12), Vector2(-0.7, 0.4), Vector2(-0.35, 0.82), 1.7],
			[Vector2(0.95, -0.18), Vector2(0.72, 0.2), Vector2(0.58, 0.75), 0.9],
			[Vector2(0.9, -0.52), Vector2(0.74, -0.44), Vector2(0.58, -0.3), 2.6]]:
		var pts := PackedVector2Array()
		for j in 21:   # a quadratic curve through the three points
			var f := j / 20.0
			pts.append((st[0] * (1.0 - f) * (1.0 - f) + st[1] * 2.0 * f * (1.0 - f) + st[2] * f * f) * s)
		var k: float = glow_k * (0.8 + 0.2 * sin(_t * 1.4 + st[3]))
		_streak(pts, s * 0.4, Color(lava, 0.1 * k * alpha))
		_streak(pts, s * 0.2, Color(lava, 0.2 * k * alpha))
		_streak(pts, s * 0.09, Color(lava, 0.4 * k * alpha))
		_streak(pts, s * 0.035, Color(lava.lerp(Color(1, 0.95, 0.8), 0.35), 0.6 * k * alpha))
	draw_circle(Vector2(-s * 0.35, -s * 0.38), s * 0.42, Color(1, 0.85, 0.6, 0.06 * alpha))
	_draw_ermine_cape(s, alpha)
	# Stern eyes: gold almonds under a heavy level lid (slanted and red when Crownless).
	var fwd: Vector2 = board.proj(Vector2.ZERO) - board.proj(world)
	var look: Vector2 = (fwd.normalized() if fwd.length() > 0.01 else Vector2.DOWN) * s * 0.04
	var ink := Color(0.06, 0.03, 0.02, alpha)
	var eyec := Color(1.0, 0.55, 0.3, alpha) if crownless else Color(1.0, 0.9, 0.55, alpha)
	for side in [-1.0, 1.0]:
		var e := Vector2(side * s * 0.34, -s * 0.12) + look
		var eg := s * 0.3
		draw_texture_rect(_glow_tex(), Rect2(e.x - eg, e.y - eg, eg * 2.0, eg * 2.0), false, Color(eyec, 0.45 * alpha))
		var eye := PackedVector2Array([e + Vector2(-s * 0.2, 0), e + Vector2(-s * 0.08, -s * 0.07), e + Vector2(s * 0.1, -s * 0.07),
			e + Vector2(s * 0.2, 0), e + Vector2(s * 0.06, s * 0.08), e + Vector2(-s * 0.08, s * 0.08)])
		draw_colored_polygon(eye, eyec)
		draw_circle(e + Vector2(0, s * 0.01), s * 0.05, ink)
		var tilt := s * 0.09 if crownless else 0.0
		draw_line(e + Vector2(-s * 0.25, -s * 0.07 + tilt * side), e + Vector2(s * 0.25, -s * 0.07 - tilt * side), ink, maxf(3.0, s * 0.08))
	if not crownless:
		_draw_crown(s, alpha, ck)
	elif _crown_fx < 0.9:   # shards flying off
		var f := _crown_fx / 0.9
		for i in 9:
			var a := -PI * 0.5 + (i - 4) * 0.35
			var p := Vector2(0, -s * 0.8) + Vector2(cos(a), sin(a)) * s * (0.3 + f * 1.6) + Vector2(0, f * f * s * 1.2)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.06, 0), p + Vector2(0, -s * 0.12), p + Vector2(s * 0.06, 0)]), Color(1, 0.8, 0.3, (1.0 - f) * alpha))
	if _crown_fx < 0.8 and not crownless:   # crowned: a gold burst
		var f := _crown_fx / 0.8
		draw_arc(Vector2.ZERO, s * (1.0 + f * 1.8), 0.0, TAU, 40, Color(1, 0.85, 0.35, (1.0 - f) * alpha), maxf(2.0, s * 0.12 * (1.0 - f)), true)
	draw_set_transform(Vector2.ZERO)


## A glowing streak along `pts`: a smooth ribbon, widest in the middle and
## tapering to points at both ends.
func _streak(pts: PackedVector2Array, w: float, col: Color) -> void:
	var n := pts.size() - 1
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for j in pts.size():
		var tan: Vector2 = pts[mini(j + 1, n)] - pts[maxi(j - 1, 0)]
		var nrm := Vector2(-tan.y, tan.x).normalized()
		var half := w * 0.5 * sin(PI * float(j) / n)
		left.append(pts[j] + nrm * half)
		right.append(pts[j] - nrm * half)
	right.reverse()
	left.append_array(right)
	draw_colored_polygon(left, col)


## His crimson velvet mantle: a dark wine lining, shaded folds, a gold embroidered
## border with ember motifs, and an ermine hem with black tails.
func _draw_mantle(s: float, alpha: float) -> void:
	var sway := sin(_t * 1.5)
	var hem := PackedVector2Array()
	for j in 17:
		var f := j / 16.0
		hem.append(Vector2(lerpf(s * 1.42, -s * 1.42, f), s * 1.3 + sin(f * PI) * s * 0.2 + sin(_t * 1.5 + f * 6.0) * s * 0.04))
	# Outline: rounded velvet shoulders hugging his sides, falling to a flared hem.
	var edge := []   # [left side points top to bottom]
	for j in 12:   # left shoulder: tucked behind his head, swelling out round his side
		var f := j / 11.0
		var a := lerpf(PI * 1.5, PI * 1.0, f)
		edge.append(Vector2(cos(a), sin(a)) * s * lerpf(0.9, 1.1, smoothstep(0.35, 0.8, f)))
	for j in range(1, 7):   # then down, flaring out to the hem
		var f := j / 6.0
		edge.append(Vector2(-s * lerpf(1.1, 1.42, f * f) , lerpf(0.0, s * 1.3, f)))
	var shape := PackedVector2Array()
	for v in edge:
		shape.append(v)
	for j in range(hem.size() - 2, 0, -1):   # the hem's ends are the sides' last points
		shape.append(hem[j])
	for j in range(edge.size() - 1, 0, -1):   # mirrored side, without repeating the top point
		shape.append(Vector2(-edge[j].x, edge[j].y))
	var lining := PackedVector2Array()
	for v in shape:
		lining.append(v * 1.04 + Vector2(0, s * 0.02))
	draw_colored_polygon(lining, Color(0.24, 0.03, 0.07, alpha))
	draw_colored_polygon(shape, Color(0.55, 0.07, 0.12, alpha))
	# Velvet sheen: a lighter band down each side of the middle.
	for side in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(side * s * 0.45, -s * 0.2), Vector2(side * s * 0.75, -s * 0.1),
			Vector2(side * s * 1.15, s * 1.3), Vector2(side * s * 0.7, s * 1.38)]), Color(0.78, 0.16, 0.22, 0.35 * alpha))
	# Folds: curved shadows with a thin highlight beside each.
	for x in [-1.05, -0.55, 0.0, 0.55, 1.05]:
		var fold := PackedVector2Array()
		var lit := PackedVector2Array()
		for j in 9:
			var f := j / 8.0
			var p := Vector2(lerpf(x * 0.8, x * 1.1, f) + sway * f * f * 0.05, lerpf(-0.2, 1.32 + sin((x + 1.42) / 2.84 * PI) * 0.18, f)) * s
			fold.append(p)
			lit.append(p + Vector2(s * 0.07, 0))
		draw_polyline(fold, Color(0.25, 0.02, 0.06, 0.8 * alpha), maxf(2.0, s * 0.09), true)
		draw_polyline(lit, Color(0.9, 0.3, 0.32, 0.3 * alpha), maxf(1.0, s * 0.03), true)
	# Gold embroidered border down both front edges, beaded, with ember motifs between.
	var gold := Color(1.0, 0.78, 0.3, alpha)
	for side in [-1.0, 1.0]:   # gold braid along each shoulder and side, beaded inside
		var trim := PackedVector2Array()
		for v in edge:
			trim.append(Vector2(v.x * side * -1.0, v.y) * 0.94 + Vector2(0, s * 0.03))
		draw_polyline(trim, Color(0.55, 0.35, 0.08, alpha), maxf(2.0, s * 0.08), true)
		draw_polyline(trim, gold, maxf(1.0, s * 0.035), true)
		for j in range(1, trim.size() - 1):
			draw_circle(trim[j] * 0.93, s * 0.022, gold)
	for m in [Vector2(-1.1, 0.75), Vector2(1.1, 0.75), Vector2(-0.95, 1.08), Vector2(0.95, 1.08), Vector2(-0.6, 1.2), Vector2(0.6, 1.2), Vector2(-1.15, 0.35), Vector2(1.15, 0.35)]:
		var c: Vector2 = m * s
		var r := s * 0.07
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.6), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), Color(1.0, 0.75, 0.28, 0.85 * alpha))
		draw_circle(c + Vector2(0, -r * 0.1), r * 0.35, Color(1.0, 0.45, 0.15, alpha))
	draw_polyline(hem, gold, maxf(2.0, s * 0.34), true)   # a gold band just above the fur
	# Ermine hem: thick white fur with black tails.
	draw_polyline(hem, Color(0.72, 0.7, 0.68, alpha), maxf(4.0, s * 0.26), true)
	draw_polyline(hem, Color(0.97, 0.95, 0.91, alpha), maxf(3.0, s * 0.2), true)
	for j in range(1, 16, 2):
		_ermine_tail(hem[j] + Vector2(0, -s * 0.02), s)


## A black ermine tail: a little teardrop hanging point-down.
func _ermine_tail(c: Vector2, s: float) -> void:
	var alpha := _fade_in * (1.0 - _death / 0.35)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.035, -s * 0.03), c + Vector2(s * 0.035, -s * 0.03), c + Vector2(0, s * 0.08)]), Color(0.07, 0.05, 0.05, alpha))
	draw_circle(c + Vector2(0, -s * 0.03), s * 0.035, Color(0.07, 0.05, 0.05, alpha))


## The ermine shoulder cape over his lower front, a gold chain and an ember medallion.
func _draw_ermine_cape(s: float, alpha: float) -> void:
	var cape := PackedVector2Array()
	for j in 21:   # top edge follows the body
		var a := lerpf(PI * 0.1, PI * 0.9, j / 20.0)
		cape.append(Vector2(cos(a), sin(a)) * s * 0.8)
	for j in 21:   # scalloped bottom edge, just outside the body
		var a := lerpf(PI * 0.9, PI * 0.1, j / 20.0)
		cape.append(Vector2(cos(a), sin(a)) * s * (1.06 + 0.04 * cos(j * PI)))
	draw_colored_polygon(cape, Color(0.97, 0.95, 0.91, alpha))
	var shade := PackedVector2Array()
	for j in 21:
		var a := lerpf(PI * 0.1, PI * 0.9, j / 20.0)
		shade.append(Vector2(cos(a), sin(a)) * s * 0.8)
	draw_polyline(shade, Color(0.7, 0.68, 0.66, alpha), maxf(1.5, s * 0.05), true)
	for j in 6:
		var a := lerpf(PI * 0.2, PI * 0.8, j / 5.0)
		_ermine_tail(Vector2(cos(a), sin(a)) * s * (0.93 if j % 2 == 0 else 0.88), s)
	# Gold chain sagging across the cape to an ember medallion.
	var chain := PackedVector2Array()
	for j in 15:
		var f := j / 14.0
		var x := lerpf(-s * 0.62, s * 0.62, f)
		chain.append(Vector2(x, s * 0.62 + sin(f * PI) * s * 0.3))
	for j in chain.size():
		draw_circle(chain[j], s * 0.03, Color(1.0, 0.8, 0.32, alpha) if j % 2 == 0 else Color(0.75, 0.5, 0.12, alpha))
	var m := Vector2(0, s * 0.98)
	draw_circle(m, s * 0.14, Color(0.7, 0.45, 0.1, alpha))
	draw_circle(m, s * 0.115, Color(1.0, 0.8, 0.3, alpha))
	var eg := s * 0.22
	draw_texture_rect(_glow_tex(), Rect2(m.x - eg, m.y - eg, eg * 2.0, eg * 2.0), false, Color(1, 0.45, 0.15, 0.6 * alpha))
	draw_circle(m, s * 0.06, Color(0.9, 0.2, 0.08, alpha))


## His crown, sat on his head: a gold band that curves round his brow and five points
## tipped with embers. It blazes mid-Coronation (`blaze` 0..1).
func _draw_crown(s: float, alpha: float, blaze: float) -> void:
	var gold := Color(1.0, 0.78, 0.25, alpha).lerp(Color(1, 0.97, 0.8, alpha), blaze * 0.6)
	var deep := Color(0.62, 0.4, 0.08, alpha)
	var base := -s * 0.5          # bottom of the band at its middle
	var band := s * 0.17
	var w := s * 0.8              # half-width: the head's width there
	if blaze > 0.0:
		var g := s * (0.9 + blaze * 0.6)
		draw_texture_rect(_glow_tex(), Rect2(-g, base - s * 0.45 - g, g * 2.0, g * 2.0), false, Color(1, 0.85, 0.4, 0.7 * blaze * alpha))
	var curve := func(x: float) -> float: return s * 0.1 * (1.0 - (x / w) * (x / w))   # band dips in the middle: round the head
	draw_colored_polygon(PackedVector2Array([Vector2(-w, base), Vector2(w, base), Vector2(w * 0.85, base + s * 0.12), Vector2(-w * 0.85, base + s * 0.12)]), Color(0, 0, 0, 0.35 * alpha))   # its shadow on his brow
	var pts := PackedVector2Array()
	var tips := []
	for j in 11:   # top edge of the band, with the points rising from it
		var x := lerpf(-w, w, j / 10.0)
		pts.append(Vector2(x, base - band + curve.call(x)))
	var outline := PackedVector2Array()
	outline.append(Vector2(-w, base + curve.call(-w)))
	outline.append(Vector2(-w, base - band + curve.call(-w)))
	for i in 5:
		var x := lerpf(-w, w, (i + 0.5) / 5.0)
		var h := s * (0.6 if i == 2 else (0.46 if i % 2 == 1 else 0.36))
		var y: float = base - band + curve.call(x)
		outline.append(Vector2(x - w * 0.15, y))
		outline.append(Vector2(x, y - h))
		tips.append(Vector2(x, y - h))
		outline.append(Vector2(x + w * 0.15, y))
	outline.append(Vector2(w, base - band + curve.call(w)))
	for j in 11:   # bottom edge, right to left
		var x := lerpf(w, -w, j / 10.0)
		outline.append(Vector2(x, base + curve.call(x)))
	draw_colored_polygon(outline, gold)
	draw_polyline(outline + PackedVector2Array([outline[0]]), deep, maxf(1.5, s * 0.035), true)
	draw_polyline(pts, deep, maxf(1.0, s * 0.025), true)
	for i in 5:   # jewels round the band
		var x := lerpf(-w * 0.7, w * 0.7, i / 4.0)
		var j := Vector2(x, base - band * 0.5 + curve.call(x))
		draw_circle(j, s * 0.05, Color(0.8, 0.1, 0.12, alpha) if i % 2 == 0 else Color(0.2, 0.4, 0.9, alpha))
		draw_circle(j + Vector2(-s * 0.015, -s * 0.015), s * 0.015, Color(1, 1, 1, 0.6 * alpha))
	for t in tips:   # ember tips
		var eg := s * (0.14 + blaze * 0.1)
		draw_texture_rect(_glow_tex(), Rect2(t.x - eg, t.y - eg, eg * 2.0, eg * 2.0), false, Color(1, 0.5, 0.15, 0.8 * alpha))
		draw_circle(t, s * 0.05, Color(1, 0.6, 0.2, alpha))


## A Crown Guard: a small pale-gold Wisp in a steel kettle helm with a little spear.
## Marching (no king to circle) it leans forward, spear lowered like a lance.
func _draw_guard() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var march: bool = liege == null
	var y: float = -s * 1.7 + sin(_t * (6.0 if march else 3.0) + orbit_a) * 3.0 * board.view_scale
	_oval(Vector2(0, 2), s * 0.6, s * 0.18, Color(0, 0, 0, 0.3 * alpha))
	draw_set_transform(Vector2(0, y), 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	var gr := s * 2.2
	draw_texture_rect(_glow_tex(), Rect2(-gr, -gr, gr * 2.0, gr * 2.0), false, Color(1, 0.85, 0.45, 0.45 * alpha))
	# Spear: upright beside it, or lowered towards the fire like a lance on the march.
	var steel := Color(0.75, 0.78, 0.82, alpha)
	var wood := Color(0.45, 0.3, 0.15, alpha)
	var fdir: Vector2 = board.proj(Vector2.ZERO) - position
	fdir = fdir.normalized() if fdir.length() > 0.01 else Vector2.DOWN
	var a0 := Vector2(s * 0.95, s * 0.9) if not march else -fdir * s * 1.2 + Vector2(0, s * 0.4)
	var a1 := Vector2(s * 0.95, -s * 1.5) if not march else fdir * s * 1.5 + Vector2(0, s * 0.2)
	draw_line(a0, a1, wood, maxf(1.5, s * 0.1))
	var dir := (a1 - a0).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([a1 + nrm * s * 0.12, a1 + dir * s * 0.4, a1 - nrm * s * 0.12]), steel)
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.8)
	draw_circle(Vector2.ZERO, s, Color(col, 0.95 * alpha))
	# Kettle helm: a steel dome with a wide brim.
	var dome := PackedVector2Array()
	for j in 13:
		var a := lerpf(PI, TAU, j / 12.0)
		dome.append(Vector2(cos(a) * s * 0.82, -s * 0.3 + sin(a) * s * 0.75))
	draw_colored_polygon(dome, steel)
	draw_line(Vector2(-s * 1.15, -s * 0.28), Vector2(s * 1.15, -s * 0.28), Color(0.55, 0.58, 0.62, alpha), maxf(2.0, s * 0.16))
	draw_circle(Vector2(-s * 0.3, -s * 0.75), s * 0.1, Color(1, 1, 1, 0.4 * alpha))
	var ink := Color(0.1, 0.07, 0.03, alpha)
	for side in [-1.0, 1.0]:
		draw_circle(Vector2(side * s * 0.35, 0.0), s * 0.13, ink)
		if march:   # grim, determined brows
			draw_line(Vector2(side * s * 0.55, -s * 0.22), Vector2(side * s * 0.15, -s * 0.12), ink, maxf(1.5, s * 0.08))
	draw_set_transform(Vector2.ZERO)


func _draw_buckler(c: Vector2, r: float, alpha: float) -> void:
	var hit := _clang / 0.25
	draw_circle(c, r, Color(0.45, 0.29, 0.16, alpha).lerp(Color.WHITE, 0.7 * hit))
	for j in 3:   # planks
		draw_line(c + Vector2(-r * 0.9, (j - 1) * r * 0.5), c + Vector2(r * 0.9, (j - 1) * r * 0.5), Color(0.3, 0.18, 0.1, 0.6 * alpha), maxf(1.0, r * 0.06))
	draw_arc(c, r, 0.0, TAU, 24, Color(0.4, 0.42, 0.46, alpha), maxf(2.0, r * 0.16), true)
	draw_circle(c, r * 0.32, Color(0.6, 0.62, 0.66, alpha).lerp(Color.WHITE, hit))
	draw_circle(c + Vector2(-r * 0.1, -r * 0.1), r * 0.12, Color(1, 1, 1, 0.5 * alpha))
	if hit > 0.0:   # sparks off a block
		for j in 6:
			var a := j * TAU / 6.0 + 0.4
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * r * (1.0 + 0.2 * (1.0 - hit)), c + d * r * (1.5 + 0.6 * (1.0 - hit)), Color(1.0, 0.85, 0.4, hit * alpha), maxf(1.5, r * 0.08))


## Sierra, the Sun-catcher: a Wisp whose body slowly cycles through the rainbow,
## inside a pulsing rainbow glow, with cheerful closed-crescent eyes and no mouth.
## Hovering by the fire, her glow swells and pulses faster; diving, she leaves
## rainbow afterimages.
func _draw_sierra() -> void:
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var hov := hovering()
	var charge := 0.0 if not hov else 1.0 - _hover / hover_time
	var hue := fmod(_t * 0.12, 1.0)
	var bob: float = sin(_t * 3.0) * 3.0 * board.view_scale
	var shake := Vector2.ZERO
	if hov:
		shake = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * s * 0.05 * charge
	# Rainbow afterimages behind a dive.
	for i in _trail.size():
		var a := (1.0 - float(i) / _trail.size()) * 0.4 * alpha
		draw_circle(_trail[i] - position + Vector2(0, -s * 1.7), s * (0.9 - i * 0.08), Color.from_hsv(fmod(hue + i * 0.12, 1.0), 0.6, 1.0, a))
	_oval(Vector2(0, 2), s * 0.75, s * 0.22, Color(0, 0, 0, 0.3 * alpha))
	draw_set_transform(Vector2(0, -s * 1.7 + bob) + shake, 0.0, Vector2.ONE * (1.0 + _death * 2.0))
	# Pulsing rainbow glow: a corona of soft glows in every hue, turning slowly,
	# breathing in and out (faster and wider while she hovers).
	var rate := 2.5 + 9.0 * charge
	var k := 1.0 + sin(_t * rate) * (0.12 + 0.1 * charge)
	for i in 6:
		var a := _t * 0.5 + i * TAU / 6.0
		var gr: float = s * (1.9 + 0.9 * charge) * k
		var at := Vector2(cos(a), sin(a)) * s * 0.75 * k
		draw_texture_rect(_glow_tex(), Rect2(at.x - gr, at.y - gr, gr * 2.0, gr * 2.0), false,
			Color.from_hsv(fmod(i / 6.0 + _t * 0.05, 1.0), 0.9, 1.0, (0.45 + 0.3 * charge) * alpha))
	# A rainbow halo hugging her rim.
	var segs := 36
	for j in segs:
		draw_arc(Vector2.ZERO, s * 1.16 * k, j * TAU / segs + _t * 0.5, (j + 1.15) * TAU / segs + _t * 0.5, 3,
			Color.from_hsv(fmod(float(j) / segs + _t * 0.05, 1.0), 0.85, 1.0, (0.5 + 0.35 * charge) * alpha), maxf(2.0, s * 0.14), true)
	# Body: a rainbow sphere, bands of colour drifting round her.
	var col := Color.from_hsv(hue, 0.7, 1.0)
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.8)
	draw_circle(Vector2.ZERO, s, Color(col, 0.97 * alpha))
	for i in 5:
		var a := _t * 0.9 + i * TAU / 5.0
		draw_circle(Vector2(cos(a), sin(a)) * s * 0.45, s * 0.48, Color.from_hsv(fmod(hue + 0.2 * (i + 1), 1.0), 0.8, 1.0, 0.55 * alpha))
	draw_circle(Vector2(-s * 0.08, -s * 0.1), s * 0.7, Color(1, 1, 1, (0.25 + 0.3 * charge) * alpha))
	draw_circle(Vector2(-s * 0.42, -s * 0.48), s * 0.18, Color(1, 1, 1, 0.75 * alpha))
	# Cheerful eyes: happy upturned crescents, with a tiny sparkle by each.
	var look: Vector2 = (-world).normalized() * s * 0.06
	var ink := Color(0.22, 0.1, 0.25, alpha)
	for side in [-1.0, 1.0]:
		var c := Vector2(side * s * 0.34, s * 0.02) + look
		draw_arc(c, s * 0.22, PI * 1.1, PI * 1.9, 14, ink, maxf(3.0, s * 0.12), true)
		draw_circle(c + Vector2(side * s * 0.26, -s * 0.24), s * 0.05, Color(1, 1, 1, 0.9 * alpha))
	draw_set_transform(Vector2.ZERO)


## Frederick, the Phantom (and, small and faint, his Phantom Wisps): a hazy
## pale-blue ghost with a faint skull inside, glowing eyes and no mouth, pale blue
## and lavender streams curling slowly round him. Frederick drags a wide fog cloud
## and, once halted, sends a wavering phantom bolt to the fire.
func _draw_phantom() -> void:
	var big := halt_at > 0.0
	var s: float = 15.0 * size_k * board.view_scale
	var alpha := _fade_in * (1.0 - _death / 0.35)
	var bob: float = sin(_t * 1.8) * 4.0 * board.view_scale
	var sway := 0.0 if big else sin(_t * 2.3 + get_instance_id() % 7) * s * 0.5
	var col := base_color
	if _flash > 0.0:
		col = col.lerp(Color.WHITE, 0.8)
	var lav := Color("#b9a3ff")
	if big and not dead:   # the fog cloud, drifting puffs on the ground around him
		for i in 9:
			var a := TAU * i / 9.0 + _t * 0.12
			var rr := fog_range * (0.45 + 0.4 * (0.5 + 0.5 * sin(_t * 0.5 + i * 1.9)))
			var p: Vector2 = board.proj(world + Vector2(cos(a), sin(a)) * rr) - position
			var pr: float = fog_range * board.view_scale * (0.55 + 0.15 * sin(_t * 0.7 + i))
			draw_texture_rect(_glow_tex(), Rect2(p.x - pr, p.y - pr * 0.6, pr * 2.0, pr * 1.2), false, Color(0.72, 0.78, 0.92, 0.24 * alpha))
		draw_texture_rect(_glow_tex(), Rect2(-s * 6, -s * 3.2, s * 12, s * 6.4), false, Color(0.75, 0.8, 0.95, 0.2 * alpha))
	_oval(Vector2(0, 2), s * 0.6, s * 0.18, Color(0, 0, 0, 0.2 * alpha))
	var grow := 1.0 + _death * 2.0
	draw_set_transform(Vector2(sway, -s * 1.9 + bob), 0.0, Vector2.ONE * grow)
	var see := 1.0 if big else 0.55   # Phantom Wisps are see-through
	draw_texture_rect(_glow_tex(), Rect2(-s * 3, -s * 3, s * 6, s * 6), false, Color(col.lerp(lav, 0.3), 0.5 * see * alpha))
	# A wispy tail trailing under the body.
	var tail := PackedVector2Array()
	for i in 9:
		var u := i / 8.0
		tail.append(Vector2(sin(_t * 3.0 + u * 4.0) * s * 0.35 * u, s * (0.5 + 1.2 * u)))
	for i in 9:   # soft overlapping puffs, thinning toward the tip
		var u := 1.0 - i / 9.0
		draw_circle(tail[i], s * 0.55 * u + 1.0, Color(col, 0.35 * u * see * alpha))
	draw_circle(Vector2.ZERO, s, Color(col, 0.78 * see * alpha))
	draw_circle(Vector2(-s * 0.1, -s * 0.1), s * 0.75, Color(1, 1, 1, 0.18 * see * alpha))
	# The faint skull: cranium, cheek-and-jaw, nose. No mouth.
	var bone := Color(0.32, 0.3, 0.52, 0.32 * see * alpha)
	draw_circle(Vector2(0, -s * 0.12), s * 0.62, bone)
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.45, s * 0.1), Vector2(s * 0.45, s * 0.1), Vector2(s * 0.3, s * 0.62), Vector2(-s * 0.3, s * 0.62)]), bone)
	draw_colored_polygon(PackedVector2Array([Vector2(0, s * 0.12), Vector2(-s * 0.09, s * 0.3), Vector2(s * 0.09, s * 0.3)]), Color(0.12, 0.1, 0.25, 0.45 * see * alpha))
	# Hollow sockets with glowing eyes, looking toward the fire.
	var look: Vector2 = (-world).normalized() * s * 0.05
	for side in [-1.0, 1.0]:
		var c := Vector2(side * s * 0.25, -s * 0.08) + look
		draw_circle(c, s * 0.2, Color(0.1, 0.08, 0.22, 0.75 * see * alpha))
		draw_texture_rect(_glow_tex(), Rect2(c.x - s * 0.3, c.y - s * 0.3, s * 0.6, s * 0.6), false, Color(0.75, 0.9, 1.0, 0.7 * alpha))
		draw_circle(c, s * 0.08, Color(0.92, 0.97, 1.0, alpha))
	# Pale blue and lavender streams curling slowly round him.
	var n := 3 if big else 2
	for i in n:
		var a0 := _t * (0.6 + 0.15 * i) + TAU * i / n
		var pts := PackedVector2Array()
		for k in 12:
			var a := a0 + k * 0.16
			var rr := s * (1.25 + 0.15 * sin(_t * 1.3 + i + k * 0.3))
			pts.append(Vector2(cos(a) * rr, sin(a) * rr * 0.75))
		var sc := Color("#9fd0ff") if i % 2 == 0 else lav
		for k in 11:
			var u := sin(PI * k / 11.0)
			draw_line(pts[k], pts[k + 1], Color(sc, 0.75 * u * see * alpha), maxf(1.5, s * 0.12 * u), true)
	draw_set_transform(Vector2.ZERO)
	if _bolt > 0.0 and not dead:   # a wavering lavender bolt to the fire
		var from := Vector2(0, -s * 1.9 + bob)
		var to: Vector2 = board.proj(Vector2.ZERO) - position
		var side_v := (to - from).orthogonal().normalized()
		var pts := PackedVector2Array()
		for i in 13:
			var f := i / 12.0
			pts.append(from.lerp(to, f) + side_v * sin(f * 9.0 - _t * 20.0) * s * 0.35 * sin(f * PI))
		var k: float = _bolt / 0.35
		draw_polyline(pts, Color(lav, 0.4 * k * alpha), s * 0.45, true)
		draw_polyline(pts, Color(0.9, 0.95, 1.0, 0.9 * k * alpha), maxf(1.5, s * 0.12), true)
	# Phantom Wisps: a small health bar once hurt.
	if not big and hp < max_hp and not dead:
		var w := s * 2.0
		var y: float = -s * 3.4 + bob
		draw_rect(Rect2(-w / 2, y, w, 4), Color(0, 0, 0, 0.6 * alpha))
		draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0, 1), 4), Color(lav, alpha))


## Red crackle: short jagged bolts flicking around the ball, re-drawn every
## 0.07s. They grow and brighten in the half second before a zap.
func _draw_crackle(s: float, alpha: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(_t / 0.07) * 7919 + get_instance_id()
	var charge := 1.0
	if zap_range > 0.0 and world.length() <= zap_range:
		charge = 1.0 + clampf(1.0 - _zap_t / 0.5, 0.0, 1.0)
	for i in 3:
		# Each bolt hugs the surface: it creeps around the ball, hopping out and back.
		var a := r.randf() * TAU
		var dir := 1.0 if r.randf() < 0.5 else -1.0
		var pts := PackedVector2Array()
		for k in 4:
			var rad := s * (0.95 + (r.randf_range(0.1, 0.35) * charge if k % 2 == 1 else 0.0))
			pts.append(Vector2(cos(a), sin(a)) * rad)
			a += dir * r.randf_range(0.18, 0.32)
		draw_polyline(pts, Color(1.0, 0.25, 0.1, 0.35 * alpha), maxf(3.0, s * 0.22))
		draw_polyline(pts, Color(1.0, 0.18, 0.1, 0.95 * alpha), maxf(1.5, s * 0.08))


## The zap: a jagged red-white bolt from the ball to the fire.
func _draw_arc(from: Vector2, to: Vector2, s: float, alpha: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(_t / 0.05)
	var pts := PackedVector2Array()
	var n := 7
	var side := (to - from).orthogonal().normalized()
	for i in n + 1:
		var f := float(i) / n
		var j := 0.0 if i == 0 or i == n else r.randf_range(-1.0, 1.0) * s * 0.5
		pts.append(from.lerp(to, f) + side * j)
	draw_polyline(pts, Color(1.0, 0.3, 0.15, 0.8 * alpha), s * 0.22)
	draw_polyline(pts, Color(1.0, 0.95, 0.8, alpha), maxf(1.5, s * 0.08))


static var _glow: Texture2D

static func _glow_tex() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.45))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_glow = t
	return _glow


static var _circle24 := PackedVector2Array()

func _oval(c: Vector2, rx: float, ry: float, col: Color) -> void:
	if _circle24.is_empty():
		for i in 24:
			var a := TAU * i / 24.0
			_circle24.append(Vector2(cos(a), sin(a)))
	draw_colored_polygon(Transform2D(0.0, Vector2(rx, ry), 0.0, c) * _circle24, col)


func _oval_ring(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, maxf(1.5, 2.5 * board.view_scale), true)
