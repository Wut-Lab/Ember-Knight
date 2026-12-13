extends Control
## One night at camp: 3 waves. Before each wave you roll dice and place them;
## then spirits drift out of the dark along the trails and the defenses and
## Char fight them off. Ends with night_over(true) at dawn, or
## night_over(false) if Char's flame goes out.
##
## Controls (touch, mouse and keyboard all work):
##   tap/click a die      hold it (kept on reroll) and select it for placing
##   tap/click a tile     place the selected die there
##   drag a die           place it directly on a tile (★ dice go on the fire)
##   Roll / Space         reroll every die that isn't held
##   Fight! / Enter       start the wave (also starts once every die is placed)
##   1-4                  same as tapping die 1-4;  Esc  pause / back

signal night_over(survived: bool)
signal save_and_quit
signal abandoned
signal oaths_requested

const Defs := preload("res://scripts/game/defs.gd")
const OathAltar := preload("res://scripts/game/battle/oath_altar.gd")
const Style := preload("res://scripts/ui/ui_style.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const EssenceTracker := preload("res://scripts/ui/essence_tracker.gd")
const VolumeSliders := preload("res://scripts/ui/volume_sliders.gd")
const Board := preload("res://scripts/game/battle/board.gd")
const EmberDrop := preload("res://scripts/game/battle/ember_drop.gd")
const BossBar := preload("res://scripts/game/battle/boss_bar.gd")
var _boss_bar
const HUD_SCALE := 1.2    ## the corner HUD clusters, drawn a size up
const TOP := 78.0         ## the map's top edge, under the HUD
const TOP_BOSS := 150.0   ## on a boss wave, the map eases down under the boss bar
var _top := TOP
const Spirit := preload("res://scripts/game/battle/spirit.gd")
const Defense := preload("res://scripts/game/battle/defense.gd")
const CharUnit := preload("res://scripts/game/battle/char_unit.gd")
const Projectile := preload("res://scripts/game/battle/projectile.gd")
const Fx := preload("res://scripts/game/battle/fx.gd")
const ChoiceCard := preload("res://scripts/ui/choice_card.gd")
const DieView := preload("res://scripts/ui/die_view.gd")
const Campfire := preload("res://scripts/title/campfire.gd")
const CampProp := preload("res://scripts/game/battle/camp_prop.gd")
const FlameBar := preload("res://scripts/game/battle/flame_bar.gd")
const DrawProxy := preload("res://scripts/ui/draw_proxy.gd")
const MemberFigure := preload("res://scripts/game/art/member_figure.gd")
const Bramble := preload("res://scripts/game/battle/bramble.gd")
const LitLamp := preload("res://scripts/game/battle/lit_lamp.gd")

enum Phase { PREP, FIGHT, DONE }

var phase := Phase.PREP
var fighting := false
var wave := 0
var spirits: Array = []
var defenses: Array = []
var _work_carry := 0     ## Work bond: rerolls carried into the next wave
var _watch_used := false  ## Watch bond: this wave's first Wisp has been slowed
var bramble = null        ## Wild bond: this wave's Bramble Patch
var _bramble_t := 0.0
var mina_vent = null   ## Mina's mist: a Steam Vent on her node, kept off the tile so it can still be built on

var board
var char_unit
var _world := Node2D.new()
var _entities := Node2D.new()
var _fx := Node2D.new()
var _campfire
var ambush := false      ## Fog Cloud ambush: one wave of Mist Wisps in the mist
var mist_mother := false ## A Weeping in the Mist: the ambush is two waves, Moira in the second
var _moira_fog: Array = []   ## world points where Moira's fog has settled (radius MOIRA_FOG_R)
var _moira_drop := -1.0      ## her trail distance at the last patch
var _fog_view: Control
var _veil_used := false      ## Mother's Veil: spent this wave
var veil_t := 0.0            ## ... seconds of its slow left
var mod := ""            ## this wave's modifier (Defs.WAVE_MODS id) or ""
var _swarm_lane := -1
var _gates_left := 0       ## gates Char can still cobble tonight
var _ap_gate_t := 0.0
var _mark_t := 0.0
var _planned: Array = []      # Carl, the Caravan Cat: next wave's spawn queue, lanes fixed in prep
var _carl_lanes: Array = []   # the lane(s) with the most spirits coming
var _carl_count: Array = []   # spirits coming down each lane (for the badges)
var _carl_view: Control       # the badge, over everything
var _carl_trail: Control      # the glowing lane, under spirits and Char
var _royal_road: Control      # the Ember King's carpet and dais
var _king_lane := -1          ## the Ember King's trail this wave (-1: no king)
var _star_road: Control       # Horace's bronze stars: where he leaps
var _mole_road: Control       # Monty: where he digs in and where he'll come up
var _mole_lane := -1          ## Monty's trail this wave (-1: no Monty)
var _mole_dig := 0.0          ## distance along it where he digs in
var _shed_told := false
var _mole_told := false
var altars: Array = []        ## Robert's Red Altars standing on the board (Spirit nodes, kept out of `spirits`)
var _altar_plan: Array = []   ## Robert's altars this night: [{pos, hp, max}], hp carried from wave 2 to 3
var _horace_lane := -1        ## Horace's starting trail this wave (-1: no Horace)
var _horace_leaps: Array = [] ## Horace's leaps: [[from the fire, to trail, landing along it], ...]
var _props: Array = []   ## the stagecoach and horse Char is guarding
var _spawn_queue: Array = []
var _spawn_timer := 0.0
var _dice: Array = []
var _rerolls := 0
var _wave_rerolls := 0   ## rerolls made this wave (Gambler unlock, Oath of the Gambler)
var _reroll_streak := 0  ## rerolls in a row with no die placed (Gambler: Char gets bored)
var _fire_heals := 0   ## Kindle/Pine heals on the fire this wave (Defs.FIRE_HEAL_FALLOFF)
var _sixth_used := false    ## Oath of the Sixth Face: used this wave
var _choose_btn: Button
var _choose_card: PanelContainer
var _selected = null
var _drag_die = null
var _drag_pos := Vector2.ZERO
var _ghost: Control
var _hover := -1
var _auto_begin := -1.0
var _ap_timer := 1.2
var _shift_ready := false  ## Oath of Shifting Embers: a move is available this prep
var _shift_free := false   ## lull reward Adjustment: the next move costs nothing
var _parts_view: Control     ## Terry, the Tinker: cog + pips above the Roll button
var _parts_pulse := 0.0
var _hella_left := 0          # Hella, the Caravan Hound: scares left this wave
var _badges := {}   ## rider id -> HUD badge (DrawProxy)
var _badge_pulse := {}
var _lamp = null
var _figures := {}   ## rider id -> MemberFigure by the fire
var _lull_rerolls := 0     ## lull reward Spare Luck: extra rerolls next prep
var banked := 0.0          ## Oath of the Banked Fire: + damage this wave (read by Defense, Char)
var shield := 0.0          ## Reliquaries on the fire: damage left to soak up this wave
var wards := 0             ## Ash Wards on the fire this wave, waiting to pulse
var ward_t := 0.0          ## seconds left on the Ash Ward slow
var _wave_banished := 0   ## spirits banished this wave (Tinderbox Die unlock)
var sparks := 0            ## Spark levels on the fire this wave (read by Defense and Char)
var spark_kills := 0       ## spirits banished this wave while a Spark burns
var pine_logs := 0         ## Pine Logs on the fire this wave (Torches reach farther; read by Defense)
var heavy := false         ## lull reward Heavy Support Fire: Char lobs mortar shots (read by CharUnit)
var stoked := false        ## lull reward Stoke: defenses fire faster (read by Defense)
var boss_wave := false     ## this wave brings the leg's boss
var _glare: ColorRect
var _glare_k := 0.0
var _sear_tick := 0.0
var final_wave := false    ## the last leg's boss wave: The Last Night (eclipse, entrance, final theme)
var _eclipse: Control       # the blood moon and red dark over the last night's boss wave
var _eclipse_k := 0.0
var _roar_t := 0.0          ## Last Stand: a red pulse over the screen, fading
var _title: Control         # the last boss's name, huge, as he arrives
var _boss_intro := false   ## the music has dropped out and the wind blown for the coming boss
const FINAL_INTRO := 2.6    ## the last night's boss: two heartbeats in silence first
const BOSS_INTRO := 1.1    ## seconds of wind, without music, before a boss arrives
var _lifted = null         ## the defense being moved, or null

# HUD
var _flame_bar
var _night_label: Label
var _wave_label: Label
var _banner: Label
var _hint: Label
var _tray: HBoxContainer
var _roll_btn: Button
var _fight_btn: Button
var _speed_btn: Button
var _pause_card: PanelContainer
var _glitch_told := false   # the Glitchy hint shown this battle
var _boss_slept := false   # the boss dozed off instead of being banished: no boss Essence
var _trick_told := false   # the Trickster hint shown this battle
var _gnaw_told := false   # the Shoo hint shown this battle
var _brief_card: PanelContainer   # the boss briefing (first meeting, or tap the boss bar in prep)
var _brief_dim: ColorRect
var _dim: ColorRect

var _mire_hit := -1   ## Mire being levelled (index into board.mires), or -1
var _ash_clouds := 0   ## Oath of Ash Clouds: spirits still to slow this wave
var _crown_ready := false   ## Oath of the Ember Crown: unused this wave
var _oath_altar = null      ## Oath of the Red Altar: this wave's altar (null: none)
var ash_queen := 0           ## Oath of the Ash Queen: Ashes dice counted this wave (read by Char)


func _ready() -> void:
	if Run.autoplay and Run.test_speed > 1.0:
		Engine.time_scale = Run.test_speed
		Engine.physics_ticks_per_second = roundi(60 * Run.test_speed)
		Engine.max_physics_steps_per_frame = 8 * ceili(Run.test_speed)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.make_theme()

	if not ambush:
		_warmth.call_deferred()
	if not ambush:   # tonight's numbers for the dawn recap
		Run.recap = {"flame": Run.flame, "banished": Run.spirits_banished,
			"essence": Profile.purse, "hits": 0, "low": Run.flame}
	board = Board.new()
	board.layout_seed = Run.layout_seed
	board.stop = Run.current_stop()
	board.spirits_ref = spirits   # the lake draws their reflections
	_world.add_child(board)
	_entities.y_sort_enabled = true
	_carl_trail = DrawProxy.new()
	_carl_trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carl_trail.draw_fn = _draw_carl_trail
	_world.add_child(_carl_trail)
	_royal_road = DrawProxy.new()
	_royal_road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_royal_road.draw_fn = _draw_royal_road
	_world.add_child(_royal_road)
	_star_road = DrawProxy.new()
	_star_road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_star_road.draw_fn = _draw_star_road
	_world.add_child(_star_road)
	_mole_road = DrawProxy.new()
	_mole_road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mole_road.draw_fn = _draw_mole_road
	_world.add_child(_mole_road)
	_fog_view = DrawProxy.new()
	_fog_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_view.draw_fn = _draw_moira_fog
	_world.add_child(_fog_view)
	_world.add_child(_entities)
	_world.add_child(_fx)
	_carl_view = DrawProxy.new()
	_carl_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carl_view.visible = false
	_carl_view.draw_fn = _draw_carl
	_world.add_child(_carl_view)
	add_child(_world)
	if ambush:   # the camp sits in the fog
		var mist := ColorRect.new()
		mist.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mist.color = Color(0.72, 0.8, 0.95, 0.16)
		mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(mist)

	_eclipse = DrawProxy.new()   # The Last Night: blood moon and red dark
	_eclipse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_eclipse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eclipse.draw_fn = _draw_eclipse
	add_child(_eclipse)

	_glare = ColorRect.new()   # Helio's glare, faded in while he sears the fire
	_glare.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glare.color = Color(1, 1, 1, 0)
	_glare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glare.material = add
	add_child(_glare)

	_campfire = Campfire.new()
	_entities.add_child(_campfire)
	for p in [["stagecoach", Vector2(10, -66)], ["horse", Vector2(94, 26)]]:
		var prop := CampProp.new()
		prop.setup(p[0], p[1], board)
		_entities.add_child(prop)
		_props.append(prop)
	char_unit = CharUnit.new()
	_entities.add_child(char_unit)
	char_unit.setup(self, board)
	if Run.has_rider("lamplighter"):   # Leopold's Lit Lamp
		var lamp := LitLamp.new()
		_entities.add_child(lamp)
		lamp.setup(self, board)
		_lamp = lamp
		_props.append(lamp)
	for t in Run.bonds():   # a bond rides along: its bonus shows on the cards from now on
		Profile.see_bond(t)
	var spots := [Vector2(70, 118), Vector2(170, -80)]   # seat spots, clear of lanes
	var seated: Array = Run.riders.duplicate()
	if seated.has("flier"):   # Fezziwig hovers between Char and the fire, not in a seat spot
		seated.erase("flier")
		var fz := MemberFigure.new()
		_entities.add_child(fz)
		fz.setup("flier", Vector2(-40, -6), board)
		_props.append(fz)
		_figures["flier"] = fz
	if seated.has("mystic"):   # Mina sits by her node, not in a seat spot
		seated.erase("mystic")
		_setup_mina()
	if seated.has("lamplighter"):   # Leopold stands nearer his lamp
		seated.erase("lamplighter")
		seated.push_front("lamplighter")
	for i in mini(seated.size(), spots.size()):
		var fig := MemberFigure.new()
		_entities.add_child(fig)
		fig.setup(seated[i], spots[i], board)
		_props.append(fig)
		_figures[seated[i]] = fig
	if Run.has_oath("forest_friend"):
		var dr := Dryad.new()
		_entities.add_child(dr)
		dr.setup(self, board)

	_build_hud()
	resized.connect(_layout)
	_layout()

	_start_prep.call_deferred()


func _exit_tree() -> void:
	AudioDirector.set_tension(false)
	AudioDirector.end_boss_music(0.8)
	Engine.time_scale = 1.0


# ------------------------------------------------------------ layout
func _layout() -> void:
	var s := size
	var top := _top
	var tray_h := 150.0
	var avail_h := s.y - top - tray_h
	var fit: Vector2 = Board.VIEW_FIT_HILL if board.stop == "hill" else Board.VIEW_FIT
	board.view_scale = clampf(minf(s.x * 0.5 / fit.x, avail_h * 0.5 / (fit.y * Board.K)), 0.6, 1.35)
	_world.position = Vector2(s.x / 2, top + avail_h * 0.5 + 6.0)
	_campfire.scale = Vector2.ONE * 0.36 * board.view_scale
	_campfire.position = board.proj(Vector2.ZERO)
	char_unit.position = board.proj(char_unit.world)
	for p in _props:
		p.position = board.proj(p.world)
	for d in defenses:
		d.position = board.proj(d.world)
	if _boss_bar:
		_boss_bar.position = Vector2((s.x - _boss_bar.size.x) / 2.0, 74.0)
	if _tray:
		_tray.reset_size()
		_tray.position = Vector2((s.x - _tray.size.x) / 2, s.y - _tray.size.y - 12)
		_hint.size = Vector2(s.x, 30)
		_hint.position = Vector2(0, _tray.position.y - 34)
		_banner.size = Vector2(s.x, 80)
		_banner.position = Vector2(0, s.y * 0.2)
	if _brief_card:
		_brief_card.reset_size()
		_brief_card.position = (s - _brief_card.size) / 2
		_brief_dim.size = s
	if _pause_card:
		_pause_card.reset_size()
		_pause_card.position = (s - _pause_card.size) / 2
		_dim.size = s


# ------------------------------------------------------------ phases
func _start_prep() -> void:
	phase = Phase.PREP
	if wave == 0:
		_gates_left = (Run.gates + (1 if Run.fog_tracks and not ambush else 0) + (1 if Run.field_burned and not ambush else 0)) if Defs.has_forks(Run.current_stop()) else 0   # Fog Cloud: wheel tracks
	fighting = false
	char_unit.set_mood("open")
	_rerolls = mini(Defs.MAX_REROLLS, Defs.REROLLS_PER_WAVE + Run.bonus_rerolls)
	var built := 0
	if Run.has_rider("tinker"):   # banked parts become free rerolls this wave
		built = Run.spare_parts / Run.tinker_parts()
		Run.spare_parts %= Run.tinker_parts()
		_rerolls += built
	_rerolls += _lull_rerolls   # Spare Luck goes past the cap
	if Run.bond("forge"):   # Forge bond (past the cap)
		_rerolls += Defs.BOND_FORGE
	if not ambush:   # the Font-Keeper's rest (past the cap too)
		_rerolls += Run.keeper_rerolls + (Run.keeper_first_rerolls if wave == 0 else 0)
	if Run.ferry_soaked and not ambush:   # forded the river: dice dry off by wave 3
		if wave == 0:
			_rerolls = 0
		elif wave == 1:
			_rerolls = mini(_rerolls, Defs.FERRY_SOAKED_W2)
	if wave == 0 and Run.ferry_blessed and not ambush and char_unit.kindle == 0:
		char_unit.kindle_up()   # the Ferryman's blessing
	_rerolls += _work_carry   # Work bond: last wave's spare reroll, use it or lose it
	_work_carry = 0
	_fire_heals = 0
	_wave_rerolls = 0
	_reroll_streak = 0
	_sixth_used = false
	_lull_rerolls = 0
	_hella_left = (Defs.FLIER_HOUND_SCARES if Run.cheered("hound") else Defs.HOUND_SCARES) if Run.has_rider("hound") else 0
	if wave == 0:
		member_react("cook")   # Carson's stew is on for the night
	var faces_in: Array = Run.dice.duplicate()
	if Run.fog_lamp and not ambush and wave == Defs.WAVES_PER_NIGHT - 1:   # Fog Cloud: the lamp's extra die
		faces_in.append(Array(Defs.DICE[Defs.LAMP_DIE]["faces"]).duplicate())
	var n: int = faces_in.size()
	for d in _dice:
		d.queue_free()
	_dice.clear()
	for i in n:
		var d := DieView.new()
		d.index = i
		d.faces = faces_in[i]
		d.tapped.connect(_on_die_tapped)
		d.drag_started.connect(_on_drag_started)
		d.drag_moved.connect(_on_drag_moved)
		d.drag_ended.connect(_on_drag_ended)
		_tray.add_child(d)
		_tray.move_child(d, i)
		_dice.append(d)
	_select(null)
	_lifted = null
	_shift_ready = (_shift_free or wave > 0 and Run.has_oath("shifting_embers")) and not defenses.is_empty()
	_roll(true)
	boss_wave = not ambush and Defs.is_boss_wave(Run.night, wave)
	final_wave = boss_wave and Defs.leg_of(Run.night) >= Defs.LEGS - 1
	_boss_bar.grand = final_wave
	if boss_wave:   # the bar waits, dormant, from prep, so the room it takes is plain
		var bd: Dictionary = Defs.SPIRITS[Run.boss_for(Run.night)]
		_boss_bar.reserve(bd["name"], bd.get("bar_color", bd["color"]))
	_boss_intro = false
	mod = "" if ambush or boss_wave else Defs.roll_wave_mod(Run.night, Run.rng)
	_swarm_lane = Run.rng.randi() % board.lane_count if mod == "swarmy" else -1
	_king_lane = -1
	if boss_wave and Defs.SPIRITS[Run.boss_for(Run.night)].has("dais_at"):   # the Ember King lays out his road
		_king_lane = Run.rng.randi() % board.lane_count
	_royal_road.queue_redraw()
	_mole_lane = -1
	if boss_wave and Defs.SPIRITS[Run.boss_for(Run.night)].has("dig_reach"):   # Monty picks his trail
		_mole_lane = Run.rng.randi() % board.lane_count
		_mole_dig = _snipe_spot(_mole_lane, Defs.SPIRITS[Run.boss_for(Run.night)]["dig_reach"])
	_mole_road.queue_redraw()
	_plan_horace()
	_plan_altars()
	_plan_carl()
	_maybe_brief.call_deferred()
	_update_hud()
	if ambush and mist_mother:
		_show_banner("Moira, the Mist Mother approaches!" if wave == 1 else "Wave 1 of 2  ·  Mist Wisps drift out of the fog")
		if wave == 1:
			_hint.text = "Moira leaves her fog wherever she passes: defenses inside it lose 30%% of their range.  Spread out, or banish her fast."
	elif ambush:
		_show_banner("Ambush in the fog!")
	elif boss_wave:
		_show_banner("Wave %d of %d  ·  %s approaches!" % [wave + 1, Defs.WAVES_PER_NIGHT, Defs.SPIRITS[Run.boss_for(Run.night)]["name"]])
	elif mod != "":
		_show_banner("Wave %d of %d  ·  %s!" % [wave + 1, Defs.WAVES_PER_NIGHT, Defs.WAVE_MODS[mod]["name"]])
	else:
		_show_banner("Wave %d of %d" % [wave + 1, Defs.WAVES_PER_NIGHT])
	if Run.night == 0 and wave == 0:
		_hint.text = "Tap a die to hold it, then tap a glowing tile.  Or drag it there.  Star and Pine Log dice go on the fire."
	elif not altars.is_empty() and not boss_wave:
		_hint.text = "Red Altars have risen, sealed until his wave.  Place defenses near them now: each altar shields tonight's boss."
	elif mod != "":
		_hint.text = "%s: %s  Place your dice, then Fight!" % [Defs.WAVE_MODS[mod]["name"], Defs.WAVE_MODS[mod]["desc"]]
	elif boss_wave:
		var bd: Dictionary = Defs.SPIRITS[Run.boss_for(Run.night)]
		_hint.text = "Boss wave!  %s %s.  Place your dice, then Fight!" % [bd["name"].get_slice(",", 0), bd["blurb"]]
	else:
		_hint.text = "Place your dice, then Fight!"
	if _gates_left > 0 and board.links.any(func(L): return not L["gate"]):
		_hint.text += "   Tap a glowing fork to cobble a gate (%d left)." % _gates_left
	if board.stop == "town" and wave == 0:
		_hint.text += "   Spirits stop to read the signposts: the town's gates are already hung."
	if _shift_ready:
		_hint.text += "   " + _shift_hint()
	if built > 0:
		_hint.text += "   %s built %s from spare parts." % [Defs.CARAVAN["tinker"]["name"], "a free reroll" if built == 1 else "%d free rerolls" % built]
	if Run.night == 0 and wave == 0 and Run.forge_text() != "":
		_hint.text += "   Simon, the Smith forged a %s." % Run.forge_text()
		member_react("smith")
	if not _carl_lanes.is_empty():
		_hint.text += "   Carl's ears twitch toward %s." % ("the glowing trail" if _carl_lanes.size() == 1 else "the glowing trails")
	elif not _planned.is_empty():
		_hint.text += "   Carl yawns: the Wisps are spread evenly."
	_layout.call_deferred()


func _roll(first := false) -> void:
	var any := false
	for d in _dice:
		if d.placed or (d.held and not first):
			continue
		var side: int = Run.rng.randi() % d.faces.size()
		if not first and Run.has_oath("steady_hands"):   # rerolls never land on Ashes
			var sides := []
			for i in d.faces.size():
				if d.faces[i] != "ashes":
					sides.append(i)
			if not sides.is_empty():
				side = sides[Run.rng.randi() % sides.size()]
		d.roll(side, 0.45 + 0.12 * d.index)
		d.rerolled = not first
		any = true
		if d.faces[side] == "ashes":
			Profile.add_stat("ashes_rolled")
		if Defs.is_ash(d.faces[side]):
			Profile.add_stat("ash_faces_rolled")
		if d.faces[side] == "ashes" and Run.has_rider("tinker"):
			Run.spare_parts += 1
			member_react("tinker")
			_parts_pulse = 1.0
	if any:
		AudioDirector.play_sfx("dice_roll", -3.0)
	if not first:
		if not _gambling():
			_rerolls -= 1
		_wave_rerolls += 1
		if _wave_rerolls == 3:
			Profile.add_stat("big_reroll_waves")
		_reroll_streak += 1
		if _gambling() and _reroll_streak % Defs.GAMBLER_BORED == 0:
			char_bubble(Defs.GAMBLER_BORED_LINES[(_reroll_streak / Defs.GAMBLER_BORED - 1) % Defs.GAMBLER_BORED_LINES.size()])
	_update_hud()


## Oath of the Gambler: rerolls are unlimited (unless the dice are soaked through).
func _gambling() -> bool:
	return Run.has_oath("gambler") and not (Run.ferry_soaked and not ambush and wave == 0)


## A speech bubble over Char's head.
func char_bubble(line: String) -> void:
	_add_fx("bubble", char_unit.world, Color("#f3e9dc"), 100.0, line)


func reroll() -> void:
	if phase != Phase.PREP or (_rerolls <= 0 and not _gambling()) or _any_rolling():
		return
	var can := false
	for d in _dice:
		if not d.placed and not d.held:
			can = true
	if can:
		_roll()


func begin_wave() -> void:
	if phase != Phase.PREP:
		return
	phase = Phase.FIGHT
	_work_carry = mini(Defs.BOND_WORK_CARRY, _rerolls) if Run.bond("work") and not _gambling() else 0
	_watch_used = false
	_sprout_bramble()
	_embers_this_wave = 0
	_wave_banished = 0
	fighting = true
	_auto_begin = -1.0
	_select(null)
	_drop_lift()
	_shift_ready = false
	_shift_free = false
	_crown_ready = Run.has_oath("ember_crown")
	_raise_oath_altar()
	ash_queen = 0
	if Run.has_oath("ash_queen"):
		for d in _dice:
			if not d.placed and Defs.is_ash(d.face):
				ash_queen += 1
		for df in defenses:   # Cinder Spitters on the board count too
			if is_instance_valid(df) and df.kind == "cinder":
				ash_queen += 1
		ash_queen = mini(ash_queen, Defs.ASH_QUEEN_MAX)
		if ash_queen > 0:
			_add_fx("text", Vector2(0, -125), Color("#d9d2c8"), 100.0, "Ash Queen +%d%%" % roundi(Defs.ASH_QUEEN * ash_queen * 100.0))
	_ash_clouds = 0
	if Run.has_oath("ash_clouds"):
		for d in _dice:
			if not d.placed and Defs.is_ash(d.face):
				_ash_clouds += 1
	_warm_ashes()
	if Run.has_oath("first_light") and not ambush and wave == 0:
		banked += Defs.FIRST_LIGHT
		_add_fx("text", Vector2(0, -155), Color("#ffe9a8"), 100.0, "First Light +%d%%" % roundi(Defs.FIRST_LIGHT * 100.0))
	if Run.has_oath("night_watch") and not ambush and wave == Defs.WAVES_PER_NIGHT - 1:
		banked += Defs.NIGHT_WATCH
		_add_fx("text", Vector2(0, -155), Color("#c9d4ff"), 100.0, "Night Watch +%d%%" % roundi(Defs.NIGHT_WATCH * 100.0))
	for d in _dice:
		if not d.placed:
			d.placed = true  # unused dice fade back into the bag
	_spawn_queue = _planned if not _planned.is_empty() else _plan_spawns(false)
	if Run.has_oath("gambler") and not ambush and _wave_rerolls > 1:   # the house always collects
		for i in _wave_rerolls - 1:
			_spawn_queue.insert(Run.rng.randi() % maxi(1, _spawn_queue.size()), ["wisp", -1, false])
		_add_fx("text", Vector2(0, -170), Color("#e8c66a"), 100.0, "+%d Wisps" % (_wave_rerolls - 1))
	_planned = []
	_carl_lanes = []
	_carl_view.visible = false
	_carl_trail.queue_redraw()
	_spawn_timer = 0.6
	if Run.autoplay and (ambush or mod != ""):
		print("  night %d wave %d: %s" % [Run.night + 1, wave + 1, "fog ambush" if ambush else mod])
	char_unit.set_mood("determined")
	_hint.text = ""
	_show_banner("Here they come!")
	AudioDirector.play_sfx("wave", -4.0)
	AudioDirector.set_tension(true)
	_update_hud()


func _wave_cleared() -> void:
	if Run.autoplay:
		var desc := []
		for d in defenses:
			desc.append("%s%d@%d" % [d.kind, d.level, d.tile])
		for w in board.walls:
			if is_instance_valid(w) and not w.broken:
				desc.append("wall%d(%d hp)" % [w.level, roundi(w.hp)])
		print("  night %d wave %d cleared  flame=%d  char_kindle=%d  defenses=%s" % [Run.night + 1, wave + 1, roundi(Run.flame), char_unit.kindle, desc])
	fighting = false
	if bramble != null and is_instance_valid(bramble):
		bramble.wither()
	bramble = null
	_store_altars()
	_clear_oath_altar()
	pine_logs = 0
	sparks = 0
	spark_kills = 0
	wards = 0
	shield = 0.0
	board.shield = 0.0
	ward_t = 0.0
	banked = 0.0
	AudioDirector.set_tension(false)
	AudioDirector.end_boss_music()
	wave += 1
	_veil_used = false
	veil_t = 0.0
	_moira_fog.clear()
	_moira_drop = -1.0
	if ambush and mist_mother and wave < 2:   # Moira's fight: she comes in the second wave
		_show_banner("The weeping grows louder…" + _news())
		get_tree().create_timer(1.1, false).timeout.connect(_start_prep)   # held while paused
	elif ambush:
		phase = Phase.DONE
		char_unit.set_mood("happy")
		_show_banner(("The mist lifts  ·  +%d flame" % roundi(Defs.MIST_HEAL) if mist_mother else "The mist lifts  ·  +%d Essence" % Defs.fog_call_essence(Run.night)) + _news())
		AudioDirector.play_sfx("chime", -2.0)
		get_tree().create_timer(2.0).timeout.connect(func(): night_over.emit(true))
	elif wave >= Defs.WAVES_PER_NIGHT:
		phase = Phase.DONE
		Run.nights_survived += 1
		Profile.add_stat("nights_won")
		Profile.add_stat("night_%d_won" % (Run.night + 1))
		if Run.loadout.filter(func(x): return Run.die_base(x) == "crazy").size() >= 2:
			Profile.add_stat("crazy_pair_nights")   # unlocks the Gambler's Set kit
		char_unit.set_mood("happy")
		var gained := Defs.essence_for_night(Run.flame, Run.night, not _boss_slept)
		if Run.current_stop() == "swamp":
			gained *= Defs.SWAMP_ESSENCE
			Profile.add_stat("swamp_nights_won")
		elif Run.current_stop() == "chapel":
			gained *= Defs.CHAPEL_ESSENCE
			Profile.add_stat("chapel_nights_won")   # for Paolo the Priest, later
		elif Defs.STOPS.get(Run.current_stop(), {}).has("essence"):   # Cliff Edge: Barren Ledge
			gained = maxi(1, roundi(gained * Defs.STOPS[Run.current_stop()]["essence"]))
		# Wayfarer's Set (hidden): a night survived at the swamp and one at the chapel, any runs.
		if Profile.stat("swamp_nights_won") > 0 and Profile.stat("chapel_nights_won") > 0 and not Profile.is_unlocked("wayfarers_set"):
			Profile.add_stat("wayfarer_nights")
		Profile.add_essence(gained + Run.quiet_gift)
		if Run.quiet_gift > 0:   # Forest Edge: Magical Edge, a night with no road event
			_show_banner("Dawn breaks!  +%d Essence  ·  the forest gives %d" % [gained, Run.quiet_gift])
		else:
			_show_banner("Dawn breaks!  +%d Essence" % gained)
		AudioDirector.play_sfx("chime", -2.0)
		get_tree().create_timer(2.0).timeout.connect(func(): night_over.emit(true))
	else:
		_show_banner("Wave cleared" + _news())
		var next := _show_lull if wave == Defs.WAVES_PER_NIGHT - 1 else _start_prep
		get_tree().create_timer(1.1, false).timeout.connect(next)   # held while paused


## "  ·  Something New!" once for unlocks earned (not hidden ones) since the
## last badge; shown between waves so it never interrupts a fight.
func _news() -> String:
	if Profile.fresh.is_empty():
		return ""
	Profile.fresh.clear()
	return "  ·  Something New!"


# ------------------------------------------------------------ the lull before wave 3
## Pick 1 of LULL_QUICK quick-use rewards and 1 permanent one, then prep wave 3.
func _show_lull() -> void:
	var quick_ok := ["second_wind", "spare_luck", "stoke"]
	for id in Defs.LOCKED_QUICK:
		if Profile.is_unlocked(id):
			quick_ok.append(id)
	if not defenses.is_empty() and board.tile_defense.has(null):
		quick_ok.append("adjustment")
	var hone_kinds := []
	for df in defenses:
		if Defs.HONE.has(df.kind) and not df.kind in hone_kinds:
			hone_kinds.append(df.kind)
	var offer := Defs.lull_offer(Run.rng, Run.perks, quick_ok, hone_kinds)
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.theme = Style.make_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 14)
	layer.add_child(root)
	var h := Label.new()
	h.text = "A Lull Before the Last Wave"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 48)
	h.add_theme_color_override("font_color", Color("#ffd58f"))
	root.add_child(h)
	var sub := Label.new()
	sub.text = "CHOOSE ONE"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Style.MUTE)
	sub.add_theme_font_size_override("font_size", 16)
	root.add_child(sub)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	root.add_child(row)
	var cards := []
	for o in offer:
		var title: String
		var desc: String
		if o["type"] == "quick":
			title = Defs.QUICK_REWARDS[o["id"]]["name"]
			desc = "Quick use:  " + Defs.QUICK_REWARDS[o["id"]]["desc"]
		elif o["id"] == "hone":
			var kname: String = Defs.FACE_INFO[o["kind"]]["name"]
			title = "Hone: " + kname
			desc = "Permanent:  " + Defs.PERKS["hone"]["desc"] % [kname, Defs.hone_text(o["kind"])]
		else:
			title = Defs.PERKS[o["id"]]["name"]
			desc = "Permanent:  " + Defs.PERKS[o["id"]]["desc"]
		var card := ChoiceCard.make(title, desc, 260.0)
		card.custom_minimum_size.y = 150
		card.pressed.connect(func():
			layer.queue_free()
			_take_lull(o))
		row.add_child(card)
		cards.append(card)
	add_child(layer)
	if cards.is_empty():
		layer.queue_free()
		_start_prep()
		return
	cards[0].grab_focus.call_deferred()
	if Run.autoplay:
		var pick: Button = cards[Run.rng.randi() % cards.size()]
		for i in offer.size():   # hone the focus face when offered
			if offer[i]["id"] == "hone" and offer[i].get("kind", "") == Defs.ap_focus():
				pick = cards[i]
		get_tree().create_timer(1.0).timeout.connect(pick.emit_signal.bind("pressed"))


func _take_lull(o: Dictionary) -> void:
	AudioDirector.play_sfx("chime", -4.0)
	if Run.autoplay:
		print("  lull: %s %s" % [o["id"], o.get("kind", "")])
	if o["type"] == "perk":
		Run.take_perk(o)
	else:
		match o["id"]:
			"second_wind":
				Run.heal(Defs.LULL_HEAL)
				_add_fx("ring", Vector2.ZERO, Color("#fff0b0"), 130.0)
			"spare_luck":
				_lull_rerolls = Defs.LULL_REROLLS
			"stoke":
				stoked = true
			"heavy_support":
				heavy = true
			"adjustment":
				_shift_free = true
	_update_hud()
	_start_prep()


func _flame_out() -> void:
	if Run.has_rider("priest") and not Run.rites_used:   # Paolo's Last Rites: once per run
		Run.rites_used = true
		Run.flame = Run.max_flame * (Defs.FLIER_PRIEST_RITES if Run.cheered("priest") else Defs.PRIEST_RITES)
		member_react("priest")
		char_unit.set_mood("happy")
		_flame_bar.flash()
		_add_fx("ring", Vector2.ZERO, Color("#fff2c8"), 260.0)
		_add_fx("ring", Vector2.ZERO, Color("#ffd58f"), 160.0)
		AudioDirector.play_sfx("bell_toll", -4.0, 0.0)
		_show_banner("Last Rites!  Paolo relights Char's flame.")
		_update_hud()
		if Run.autoplay:
			print("  last rites: flame relit to %d" % roundi(Run.flame))
		return
	phase = Phase.DONE
	fighting = false
	AudioDirector.set_tension(false)
	AudioDirector.end_boss_music()
	char_unit.set_mood("hurt")
	Profile.add_essence(Defs.essence_for_lost_night(Run.night))
	_show_banner("Char's flame went out...")
	get_tree().create_timer(2.2).timeout.connect(func(): night_over.emit(false))


func _process(delta: float) -> void:
	# The board's light follows the campfire's flicker.
	board.fire_glow = 0.9 + 0.1 * sin(Time.get_ticks_msec() * 0.006) * sin(Time.get_ticks_msec() * 0.0017)
	_eclipse_k = move_toward(_eclipse_k, 1.0 if final_wave and phase != Phase.DONE else 0.0, delta / 3.5)
	if _eclipse_k > 0.0:   # the last night: the fire gutters under the blood moon
		board.fire_glow *= 1.0 - 0.3 * _eclipse_k
		_campfire.swell = -0.35 * _eclipse_k
		_eclipse.queue_redraw()
	elif _eclipse.visible and _campfire.swell < 0.0:
		_campfire.swell = 0.0
	board.hover_tile = _hover
	for id in _badges:   # redrawn while pulsing (or the lamp's arc fills)
		if _badge_pulse[id] > 0.0 or (id == "lamplighter" and fighting):
			_badge_pulse[id] = maxf(0.0, _badge_pulse[id] - delta * 1.6)
			_badges[id].queue_redraw()
	if _parts_pulse > 0.0:
		_parts_pulse = maxf(0.0, _parts_pulse - delta * 2.5)
		_parts_view.queue_redraw()
	# Boss waves: ease the map down to make room for the boss bar.
	var top_to := TOP_BOSS if boss_wave else TOP
	if not is_equal_approx(_top, top_to):
		_top = move_toward(_top, top_to, delta * 120.0)
		_layout()
	# The boss bar fades back while a die is in hand or something's under it.
	if _boss_bar.visible:
		var r: Rect2 = _boss_bar.bar_rect()
		var under: bool = _drag_die != null or _selected != null
		for sp in spirits:
			if not sp.boss and r.grow(12).has_point(_world.position + sp.position - Vector2(0, 30)):
				under = true
				break
		for e in _embers:
			if r.grow(12).has_point(_world.position + e.position):
				under = true
		for a in altars:   # Robert's altars, the bar's height above their base
			if r.grow(12).has_point(_world.position + a.position - Vector2(0, 40)):
				under = true
		_boss_bar.dim(under)
	board.gates_left = _gates_left if phase == Phase.PREP else 0
	if Run.autoplay and phase == Phase.FIGHT:
		_autoplay_gates(delta)
	if Run.autoplay:
		_autoplay_embers()
		_autoplay_shoo()
		_autoplay_hop()
	board.glow_face = _drag_die.face if _drag_die else (_selected.face if _selected else "")
	board.shift_glow = _shift_ready and _selected == null and _drag_die == null
	if _ghost:
		_ghost.queue_redraw()
	if _auto_begin > 0.0:
		_auto_begin -= delta
		if _auto_begin <= 0.0:
			begin_wave()
	if Run.autoplay and phase == Phase.PREP:
		_autoplay_step(delta)
	if _king_lane >= 0 and (phase == Phase.PREP or _king_alive()):   # the carpet's drifting diamonds
		_royal_road.queue_redraw()
	if _horace_lane >= 0:
		_star_road.queue_redraw()
	if _mole_lane >= 0:
		_mole_road.queue_redraw()
	if _carl_view.visible:
		_carl_view.queue_redraw()
		_carl_trail.queue_redraw()
	if _swarm_lane >= 0 and phase == Phase.PREP:   # point out the swarm trail
		_mark_t -= delta
		if _mark_t <= 0.0:
			_mark_t = 0.25
			var p = board.path_point(_swarm_lane, randf() * board.path_lengths[_swarm_lane] * 0.85)
			_add_fx("ring", p, Color("#ff8f6b"), 40.0)
	if not fighting:
		return
	if wards > 0 and Run.flame <= Run.max_flame * Defs.WARD_AT:
		ward_t = Defs.WARD_TIME + Defs.WARD_EXTRA * (wards - 1)
		wards = 0
		_add_fx("ring", Vector2.ZERO, Color("#b9a8d8"), 900.0)
		if Run.has_oath("ashen_rampart"):
			_rampart()
		if Run.autoplay:
			print("  ash ward pulse (%.1fs)" % ward_t)
	if ward_t > 0.0:
		ward_t -= delta
	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		if not _boss_intro and Defs.SPIRITS[_spawn_queue[0][0]].get("boss", false) and _spawn_timer <= BOSS_INTRO:
			_boss_intro = true   # the music drops out and the wind blows by first
			_spawn_timer = FINAL_INTRO if final_wave else BOSS_INTRO
			AudioDirector.boss_intro(final_wave)
		if _spawn_timer <= 0.0:
			var e: Array = _spawn_queue.pop_front()
			_spawn(e[0], e[1], e[2])
			_spawn_timer = Defs.spawn_gap(Run.night, wave, Run.oaths.size()) * Run.rng.randf_range(0.8, 1.2)
			if e[1] >= 0:
				_spawn_timer *= Defs.SWARM_GAP
	# Robert's altars ward him: Exalted while any stand, a Fallen God once none do.
	if not _altar_plan.is_empty():
		var up := 0
		for a in _altar_plan:
			if a["hp"] > 0.0:
				up += 1
		for sp in spirits:
			if sp.kind == "robert":
				var d: Dictionary = Defs.SPIRITS["robert"]
				if up == 0 and sp.altars_up != 0:
					sp._fall_fx = 0.0
				sp.altars_up = up
				sp.dmg_mult = d["fallen"] if up == 0 else 1.0 - d["exalt"] * up / float(d["altars"])
	# Last Stand: the last night's boss, brought low, roars and the others surge.
	if final_wave:
		for b in spirits:
			if b.boss and not b.dead and not b.has_meta("last_stand") and b.hp < b.max_hp * Defs.LAST_STAND_AT:
				b.set_meta("last_stand", true)
				AudioDirector.play_sfx("final_roar", 0.0, 0.0)
				ring_fx(b.world, 260.0, Color("#ff3a2a"))
				_boss_bar._hit = 0.6
				_roar_t = 1.0
				for o in spirits:
					if o != b and not o.dead and not o.boss:
						o.haste = maxf(o.haste if o.haste_t > 0.0 else 0.0, Defs.LAST_STAND_HASTE)
						o.haste_t = maxf(o.haste_t, Defs.LAST_STAND_TIME)
	_roar_t = maxf(0.0, _roar_t - delta)
	# Bellringers' tolls hasten the other spirits around them.
	for b in spirits:
		if b.tolled:
			b.tolled = false
			if b.dead:
				continue
			var bd: Dictionary = Defs.SPIRITS[b.kind]
			for o in spirits:
				if o != b and not o.dead and not o.boss and o.world.distance_to(b.world) <= bd["ring_range"]:
					o.haste = bd["haste"]
					o.haste_t = bd["haste_time"]
	# Oath of Smoke Signals: Bellows and Guide Lights puff a damaging, slowing ring.
	if Run.has_oath("smoke_signals") and fighting:
		for d in defenses:
			if d.kind != "bellows" and d.kind != "guide" or d._snuffed > 0.0:
				continue
			d.smoke_cd -= delta
			if d.smoke_cd > 0.0:
				continue
			d.smoke_cd = Defs.SMOKE_EVERY
			ring_fx(d.world, Defs.SMOKE_R, Color(0.75, 0.75, 0.75, 0.35))
			for sp in spirits:
				if not sp.dead and d.world.distance_to(sp.world) <= Defs.SMOKE_R:
					sp.hit(Defs.SMOKE_DMG[clampi(d.level, 1, 3) - 1], false, "smoke")
					sp.smoke_t = Defs.SMOKE_SLOW_TIME
	_moira_tick(delta)
	_bramble_tick(delta)
	# Defenses with a "slow" stat slow spirits inside their reach (strongest wins).
	var slowers: Array = defenses if mina_vent == null else defenses + [mina_vent]
	for sp in spirits:
		var slow := 0.0
		sp.steamed = false
		for d in slowers:
			var st: Dictionary = d.stats()
			if st.get("slow", 0.0) > 0.0 and d.world.distance_to(sp.world) <= st["range"]:
				slow = maxf(slow, st["slow"])
				if d.kind == "vent":
					sp.steamed = true
					if Run.has_oath("lingering_mist"):   # the steam clings on after
						sp.linger_t = Defs.LINGER_TIME
						sp.linger_slow = maxf(sp.linger_slow, st["slow"])
		for m in board.mires:   # wading a Mire patch
			var ms: Dictionary = Defs.MIRE[m["level"] - 1]
			if m["world"].distance_to(sp.world) <= ms["r"]:
				sp.mire_t = ms["t"]
				sp.mire_slow = maxf(sp.mire_slow if sp.mire_t > 0.0 else 0.0, ms["slow"])
		if sp.mire_t > 0.0:
			sp.mire_t -= delta
			slow = maxf(slow, sp.mire_slow)
		for d in defenses:   # Wisp Lanterns: the leader of a pack in the light slows
			if d.kind != "lure" or sp.dead or d.world.distance_to(sp.world) > d.stats()["range"]:
				continue
			for o in spirits:
				if o != sp and not o.dead and o.path_idx == sp.path_idx and sp.dist - o.dist > Defs.LURE_GAP \
						and d.world.distance_to(o.world) <= d.stats()["range"]:
					slow = maxf(slow, d.stats()["lure"])
					break
		if sp.linger_t > 0.0:   # Lingering Mist
			if not sp.steamed:
				sp.linger_t -= delta
				slow = maxf(slow, sp.linger_slow)
			if sp.linger_t <= 0.0:
				sp.linger_slow = 0.0
		if sp.watch_t > 0.0:   # Watch bond
			sp.watch_t -= delta
			slow = maxf(slow, Defs.BOND_WATCH_SLOW)
		if sp.smoke_t > 0.0:   # Smoke Signals
			sp.smoke_t -= delta
			slow = maxf(slow, Defs.SMOKE_SLOW)
		if sp.vine_t > 0.0:   # wrapped by the Forest Friend's dryad
			sp.vine_t -= delta
			slow = maxf(slow, Defs.DRYAD_SLOW)
		if ward_t > 0.0:   # Ash Ward stacks with the rest
			slow = 1.0 - (1.0 - slow) * (1.0 - Defs.WARD_SLOW)
		if veil_t > 0.0:   # Mother's Veil stacks too
			slow = 1.0 - (1.0 - slow) * (1.0 - Defs.VEIL_SLOW)
		sp.slow = 0.0 if sp.buried else minf(slow, 1.0 - Defs.MIN_SPEED)   # underground, nothing slows Monty
	# A dashing Lantern Thief snuffs out every defense he passes.
	for sp in spirits:
		if sp.dashing() and not sp.dead:
			for d in defenses:
				if d.world.distance_to(sp.world) <= sp.snuff_range:
					d.snuff(sp.snuff_time)
	# Gnawing Wisps stop at the first defense they pass close to and chew it (once each).
	for sp in spirits:
		if sp.gnaw_reach <= 0.0 or sp.gnawed or sp.dead or sp.down_t > 0.0:
			continue
		for d in defenses:
			if d.gnawer == null and d.world.distance_to(sp.world) <= sp.gnaw_reach:
				sp.gnawed = true
				sp.gnaw_t = sp.gnaw_time
				sp.gnaw_def = d
				d.gnawer = sp
				AudioDirector.play_sfx("snuff", -9.0)
				if not _gnaw_told:
					_gnaw_told = true
					_hint.text = "A Gnawing Wisp is chewing your %s!  Tap it to Shoo the Wisp (−%d flame)." % [
						Defs.FACE_INFO[d.kind]["name"], roundi(Defs.GNAW_SHOO_COST)]
				break
	# Frederick's fog launches his Phantom Wisps toward the fire.
	for sp in spirits:
		if sp.kind == "phantom_wisp":
			sp.boost = 1.0
			for b in spirits:
				if b.fog_range > 0.0 and not b.dead and sp.world.distance_to(b.world) <= b.fog_range:
					sp.boost = b.fog_boost
	# Mist Wisps near Char slow its attacks (strongest wins, no stacking).
	var chill := 0.0
	for sp in spirits:
		var r: float = Defs.SPIRITS[sp.kind].get("chill_range", 0.0)
		if r > 0.0 and not sp.dead and sp.world.distance_to(char_unit.world) <= r:
			chill = maxf(chill, Defs.SPIRITS[sp.kind]["chill"])
	char_unit.chill = chill
	# Helio near the fire: the camp glares bright and the fire burns away steadily.
	var sear := 0.0
	for sp in spirits:
		if sp.burning():
			sear += sp.burn_dps
	_glare_k = move_toward(_glare_k, 1.0 if sear > 0.0 else 0.0, delta * 1.5)
	_glare.color = Color(1.0, 0.85, 0.45, 0.22 * _glare_k)
	if sear > 0.0 and phase != Phase.DONE:
		Run.flame = maxf(0.0, Run.flame - sear * delta)
		Run.fell_to = "helio"
		if Run.recap.has("low"):
			Run.recap["low"] = minf(Run.recap["low"], Run.flame)
		_sear_tick -= delta
		if _sear_tick <= 0.0:
			_sear_tick = 1.0
			_flame_bar.flash()
			_add_fx("ring", Vector2.ZERO, Color("#ffb238"), 90.0)
		_update_hud()
		if Run.flame <= 0.0:
			_flame_out()
	if _spawn_queue.is_empty() and spirits.is_empty():
		_wave_cleared()


## How much a planted Crossroads Scarecrow slows every defense at this spot
## (0 = not at all). Strongest wins.
func dread_at(at: Vector2) -> float:
	var d := 0.0
	for sp in spirits:
		if sp.dread > 0.0 and sp.planted() and not sp.dead and at.distance_to(sp.world) <= sp.dread_range:
			d = maxf(d, sp.dread)
	return d


## How much a Dark Wisp dims light at this spot (0 = not at all). Strongest wins.
func dim_at(at: Vector2) -> float:
	var dim := 0.0
	for sp in spirits:
		if sp.dim > 0.0 and not sp.dead and at.distance_to(sp.aura_center()) <= sp.dim_range:
			dim = maxf(dim, sp.dim)
	return dim


## Each queue entry: [kind, lane (-1 = random at spawn), hearty]. With
## fix_lanes every lane is picked now, so Carl can tell where they'll come.
func _plan_spawns(fix_lanes: bool) -> Array:
	var kinds: Array = (Defs.moira_spirits(Run.night) if wave == 1 else Defs.moira_wave1(Run.night)) if ambush and mist_mother \
		else Defs.ambush_spirits(Run.night) if ambush else Defs.wave_spirits(Run.night, wave, Run.current_stop(), Run.rng, Run.boss_for(Run.night), Run.oaths.size())
	if Run.coach_haunt and not ambush:   # the stagecoach's lost passengers follow
		for i in Defs.COACH_HAUNT_SPIRITS:
			kinds.append("wisp")
	if Run.scarecrow_walks and not ambush and wave == Defs.WAVES_PER_NIGHT - 1:   # it wants its coat back
		kinds.append("scarecrow")
	if Run.field_burned and not ambush:   # the crossing burns all night: some spirits give it a wide berth
		for i in Defs.SCARECROW_BURN_FEWER:
			if kinds.count("wisp") > 1:
				kinds.erase("wisp")
	var q := []
	for k in kinds:
		var lane := _swarm_lane if mod == "swarmy" and Run.rng.randf() < Defs.SWARM_SHARE else -1
		var hearty: bool = mod == "hearty" and Run.rng.randf() < Defs.HEARTY_SHARE
		if fix_lanes and lane < 0:
			lane = Run.rng.randi() % board.lane_count
		q.append([k, lane, hearty])
	return q


## Carl, the Caravan Cat: plan the wave now and point at its busiest lane(s).
func _plan_carl() -> void:
	_planned = []
	_carl_lanes = []
	_carl_count = []
	if not Run.has_rider("cat"):
		_carl_view.visible = false
		return
	_planned = _plan_spawns(true)
	var per := []
	per.resize(board.lane_count)
	per.fill(0)
	for e in _planned:
		per[e[1]] += 1
	_carl_count = per
	var top: int = per.max()
	for i in board.lane_count:
		if per[i] == top:
			_carl_lanes.append(i)
	if _carl_lanes.size() > 2:   # spread evenly: nothing worth pointing at
		_carl_lanes = []
	elif _carl_lanes.size() == 1 and Run.cheered("cat"):   # Fezziwig: the next-busiest lane too, if one stands out
		var second := []
		var next := 0
		for i in board.lane_count:
			if per[i] < top:
				next = maxi(next, per[i])
		for i in board.lane_count:
			if per[i] == next and next > 0:
				second.append(i)
		if second.size() == 1:
			_carl_lanes.append(second[0])
	_carl_view.visible = true
	_carl_view.queue_redraw()
	if not _carl_lanes.is_empty():
		member_react("cat")


## Carl's trail: a soft gold band down the lane (under the spirits and Char),
## fading in and out at the ends, with sparks drifting toward camp.
## The Ember King's road: a crimson carpet with gold edges down his trail, ending
## at a round gold dais where he'll halt to be crowned.
func _draw_royal_road(ci: CanvasItem) -> void:
	if _king_lane < 0:
		return
	var vs: float = board.view_scale
	var L: float = board.path_lengths[_king_lane]
	var end: float = L - Defs.SPIRITS[Run.boss_for(Run.night)]["dais_at"]
	var pts := PackedVector2Array()
	var d := 0.0
	while d < end:
		pts.append(board.proj(board.path_point(_king_lane, d)))
		d += 8.0
	pts.append(board.proj(board.path_point(_king_lane, end)))
	if pts.size() < 2:
		return
	var w := 30.0 * vs
	ci.draw_polyline(pts, Color(0.18, 0.02, 0.04, 0.55), w + 8.0 * vs, true)
	ci.draw_polyline(pts, Color("#d8a23a"), w + 3.0 * vs, true)
	ci.draw_polyline(pts, Color("#8e1622"), w - 3.0 * vs, true)
	ci.draw_polyline(pts, Color("#a8202c"), w * 0.45, true)
	var t := Time.get_ticks_msec() / 1000.0
	var step := 48.0
	var s := fmod(t * 20.0, step)
	while s < end - 20.0:   # gold diamonds down the middle, drifting toward the dais
		var p: Vector2 = board.proj(board.path_point(_king_lane, s))
		var r := 5.0 * vs
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 1.3, 0), p + Vector2(0, r), p + Vector2(-r * 1.3, 0)]), Color("#e6b44a"))
		s += step
	# The dais: a stepped round stone platform with a gold rim and a crown sigil.
	var c: Vector2 = board.proj(board.path_point(_king_lane, end))
	var K: float = Board.K
	for step_i in 2:
		var r := (62.0 - step_i * 14.0) * vs
		var y := -step_i * 7.0 * vs
		_ellipse(ci, c + Vector2(0, y + 6.0 * vs), r, r * K, Color(0.1, 0.07, 0.06, 0.9))
		_ellipse(ci, c + Vector2(0, y), r, r * K, Color("#4a3a33") if step_i == 0 else Color("#5c4a40"))
		var rim := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			rim.append(c + Vector2(cos(a) * r, y + sin(a) * r * K))
		ci.draw_polyline(rim, Color("#e0aa40"), 2.5 * vs, true)
	var top := c + Vector2(0, -7.0 * vs)
	_ellipse(ci, top, 30.0 * vs, 30.0 * vs * K, Color("#8e1622"))
	var g := 0.6 + 0.4 * sin(t * 2.0)
	var cw := 14.0 * vs   # a flat gold crown sigil on the cushion
	var ch := 9.0 * vs * K * 2.0
	ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-cw, ch * 0.4), top + Vector2(-cw, -ch * 0.4), top + Vector2(-cw * 0.5, 0),
		top + Vector2(0, -ch * 0.6), top + Vector2(cw * 0.5, 0), top + Vector2(cw, -ch * 0.4), top + Vector2(cw, ch * 0.4)]), Color(1.0, 0.8, 0.3, 0.7 + 0.3 * g))


## Robert's night: from wave 2 on, his Red Altars stand beside the trails. Their
## spots are chosen once (each within reach of a tile, on different trails where
## possible) and their damage carries over to his wave.
func _altar_night() -> bool:
	return not ambush and Run.boss_for(Run.night) == "robert" and Defs.is_boss_wave(Run.night, Defs.WAVES_PER_NIGHT - 1)


func _plan_altars() -> void:
	if not _altar_night() or wave < 1:
		return
	var d: Dictionary = Defs.SPIRITS["robert"]
	if _altar_plan.is_empty():
		var full: float = Defs.SPIRITS["robert"]["hp"] * Defs.boss_hp_scale(Run.night, Run.current_stop(), Run.oaths.size()) \
			* (Defs.SHRINE_CURSE_HP if Run.shrine_curse else 1.0) * d["altar_share"]
		var used := []
		for i in int(d["altars"]):   # the best free spot on any trail, spread out, different trails where possible
			var best := [INF, Vector2.ZERO, 0]
			for lane in board.lane_count:
				var L: float = board.path_lengths[lane]
				var dd := 0.0
				while dd < L:
					var from_fire := L - dd
					if from_fire >= 210.0 and from_fire <= 430.0:
						var p: Vector2 = board.path_point(lane, dd)
						var near := INF
						var tile := Vector2.ZERO
						for tw in board.tiles:
							if tw.distance_to(p) < near:
								near = tw.distance_to(p)
								tile = tw
						var crowd := 0.0
						for a in _altar_plan:
							var gap: float = a["pos"].distance_to(p)
							if gap < 90.0:
								crowd = INF   # never on top of another
							elif gap < 170.0:
								crowd = maxf(crowd, 1000.0 - gap)
						var sp_: Vector2 = board.proj(p)   # keep clear of the HUD and the screen edges
						var high := 3000.0 if sp_.y < -90.0 * board.view_scale or absf(sp_.x) > 540.0 else 0.0
						var again := 60.0 * used.count(lane)
						var score := absf(near - 150.0) + crowd + high + again
						if score < best[0]:
							best = [score, p + (tile - p).normalized() * 34.0, lane]
					dd += 10.0
			used.append(best[2])
			_altar_plan.append({"pos": best[1], "hp": full, "max": full})
		AudioDirector.play_sfx("bell_toll", -4.0, 0.0)   # they rise
	if not altars.is_empty():
		return
	for a in _altar_plan:
		if a["hp"] <= 0.0:
			continue
		var sp := Spirit.new()
		_entities.add_child(sp)
		sp.setup_portrait(board, "red_altar")
		sp.portrait = false
		sp.altar = true
		sp.boss = false
		sp.max_hp = a["max"]
		sp.hp = a["hp"]
		sp.world = a["pos"]
		sp.position = board.proj(sp.world)
		sp._fade_in = 0.0
		sp.sealed = not boss_wave   # sealed until Robert's own wave
		sp.set_meta("plan", a)
		sp.banished.connect(_on_altar_broken)
		altars.append(sp)


## After a wave: the altars' damage is kept for the next wave.
func _store_altars() -> void:
	for a in altars:
		if is_instance_valid(a):
			a.get_meta("plan")["hp"] = 0.0 if a.dead else a.hp
			a.queue_free()
	altars.clear()


func _on_altar_broken(a) -> void:
	a.get_meta("plan")["hp"] = 0.0
	altars.erase(a)
	_add_fx("ring", a.world, Color("#ff4a3a"), 120.0)
	AudioDirector.play_sfx("altar_break", -2.0, 0.05)
	var up := 0
	for p in _altar_plan:
		if p["hp"] > 0.0:
			up += 1
	_add_fx("text", a.world + Vector2(0, -60), Color("#ffb0a0"), 100.0, "Altar broken" if up > 0 else "The god can bleed!")
	if up == 0:
		AudioDirector.play_sfx("crown_break", 0.0, 0.0)


## Horace's road, set in prep: a start trail and 1-2 leaps, each at a share of
## the shortest trail's length from the fire, to a different trail.
func _plan_horace() -> void:
	_horace_lane = -1
	_horace_leaps = []
	if boss_wave and Defs.SPIRITS[Run.boss_for(Run.night)].has("leaps") and board.lane_count >= 2:
		var d: Dictionary = Defs.SPIRITS[Run.boss_for(Run.night)]
		var short := INF
		for i in board.lane_count:
			short = minf(short, board.path_lengths[i])
		_horace_lane = Run.rng.randi() % board.lane_count
		var cur := _horace_lane
		var plan: Array = d["leaps"][Run.rng.randi() % d["leaps"].size()]
		for f in plan:   # leap to a nearby trail: the nearest, or a near-tie at random
			var at: Vector2 = board.path_point(cur, board.path_lengths[cur] - f * short)
			var near := []
			for i in board.lane_count:
				if i != cur:
					var best := [INF, 0.0]
					var dd := 0.0
					while dd < board.path_lengths[i] - 120.0:
						var gap: float = board.path_point(i, dd).distance_to(at)
						if gap < best[0]:
							best = [gap, dd]
						dd += 10.0
					near.append([best[0], i, best[1]])
			near.sort_custom(func(x, y): return x[0] < y[0])
			var pick: Array = near[0]
			if near.size() > 1 and near[1][0] < near[0][0] * 1.3 and Run.rng.randf() < 0.5:
				pick = near[1]
			_horace_leaps.append([f * short, pick[1], pick[2]])
			cur = pick[1]
	_star_road.queue_redraw()


func _horace_alive() -> bool:
	for sp in spirits:
		if sp.studied > 0.0 and not sp.dead:
			return true
	return _spawn_queue.size() > 0


## Horace's road: a dotted bronze line along the way he'll go, a star where he
## enters, and at each leap a bronze star, a dashed arc and a ringed landing star.
func _draw_star_road(ci: CanvasItem) -> void:
	if _horace_lane < 0 or not (phase == Phase.PREP or _horace_alive()):
		return
	var vs: float = board.view_scale
	var bronze := Color("#c08a4a")
	var t := Time.get_ticks_msec() / 1000.0
	var lane := _horace_lane
	var from := 0.0
	var stars := [[lane, 30.0, false]]
	for lp in _horace_leaps + [[0.0, -1, 0.0]]:
		var L: float = board.path_lengths[lane]
		var to_d: float = L - lp[0]
		var d := from
		while d < to_d:   # dotted line along this stretch
			ci.draw_circle(board.proj(board.path_point(lane, d)), 2.4 * vs, Color(bronze, 0.55))
			d += 22.0
		if lp[1] < 0:
			break
		var a: Vector2 = board.proj(board.path_point(lane, to_d))
		var nl: int = lp[1]
		var land: float = lp[2]
		var b: Vector2 = board.proj(board.path_point(nl, land))
		var mid := (a + b) * 0.5 + Vector2(0, -a.distance_to(b) * 0.35)
		for j in 24:   # dashed arc
			if j % 2 == 0:
				var f0 := j / 24.0
				var f1 := (j + 1) / 24.0
				ci.draw_line(a.lerp(mid, f0).lerp(mid.lerp(b, f0), f0), a.lerp(mid, f1).lerp(mid.lerp(b, f1), f1), Color(bronze, 0.8), 2.5 * vs, true)
		stars.append([lane, to_d, false])
		stars.append([nl, land, true])
		lane = nl
		from = land
	for st in stars:
		var c: Vector2 = board.proj(board.path_point(st[0], st[1]))
		var r := 14.0 * vs * (1.0 + 0.08 * sin(t * 2.0))
		var pts := PackedVector2Array()
		for i in 10:
			var an := -PI * 0.5 + i * PI / 5.0
			pts.append(c + Vector2(cos(an), sin(an) * Board.K * 1.6) * (r if i % 2 == 0 else r * 0.42))
		ci.draw_colored_polygon(pts, Color(0.3, 0.18, 0.08, 0.6) if st[2] else Color(bronze, 0.9))
		pts.append(pts[0])
		ci.draw_polyline(pts, Color("#e6b67a"), 1.5 * vs, true)


func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


func _king_alive() -> bool:
	for sp in spirits:
		if sp.dais_at > 0.0 and not sp.dead:
			return true
	return _spawn_queue.size() > 0


func _draw_carl_trail(ci: CanvasItem) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var gold := Color("#ffd58f")
	var breathe := 0.85 + 0.15 * sin(t * 2.2)
	for i in _carl_lanes:
		var L: float = board.path_lengths[i] * 0.93
		var pts := PackedVector2Array()
		var outer := PackedColorArray()
		var inner := PackedColorArray()
		var d := 0.0
		while d <= L:
			var f := clampf(minf(d / 160.0, (L - d) / 90.0), 0.0, 1.0)
			pts.append(board.path_point(i, d))
			outer.append(Color(gold, 0.13 * f * breathe))
			inner.append(Color(gold, 0.26 * f * breathe))
			d += 10.0
		if pts.size() < 2:
			continue
		ci.draw_polyline_colors(pts, outer, 46.0, true)
		ci.draw_polyline_colors(pts, inner, 16.0, true)
		var gap := 110.0
		var s := fmod(t * 70.0, gap)
		while s < L:
			var f := clampf(minf(s / 160.0, (L - s) / 90.0), 0.0, 1.0)
			var p: Vector2 = board.path_point(i, s)
			ci.draw_circle(p, 7.0, Color(gold, 0.18 * f))
			ci.draw_circle(p, 3.5, Color(1, 0.95, 0.8, 0.75 * f))
			s += gap


func _draw_carl(ci: CanvasItem) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var gold := Color("#ffd58f")
	for i in _carl_lanes:
		var L: float = board.path_lengths[i]
		# Badge at the first spot on the trail that sits well inside the screen.
		var xf: Transform2D = _carl_view.get_global_transform_with_canvas()
		var safe := Rect2(Vector2.ZERO, get_viewport_rect().size).grow_individual(-80, -110, -80, -240)
		var at: Vector2 = board.path_point(i, L * 0.5)
		var s := 0.0
		while s < L * 0.9:
			if safe.has_point(xf * board.path_point(i, s)):
				at = board.path_point(i, s)
				break
			s += 20.0
		ci.draw_circle(at, 30.0, Color(0, 0, 0, 0.6))
		ci.draw_arc(at, 30.0, 0, TAU, 32, gold, 2.0)
		Icons.draw(ci, "cat", at + Vector2(0, -4), 40.0, gold)
		ci.draw_string(ThemeDB.fallback_font, at + Vector2(-40, 50), "×%d" % _carl_count[i],
			HORIZONTAL_ALIGNMENT_CENTER, 80, 22, gold)


func _spawn(kind: String, lane := -1, hearty := false):
	if kind == "glitchy_wisp" and board.lane_count < 2:   # nowhere to hop: a plain Wisp
		kind = "wisp"
	if kind == "trickster_wisp":   # only lanes with a gate; none built, it comes as a plain Wisp
		var gated := []
		for L in board.links:
			if L["gate"] and L["from"] < board.lane_count and not gated.has(L["from"]):
				gated.append(L["from"])
		if gated.is_empty():
			kind = "wisp"
		elif not gated.has(lane):
			lane = gated[Run.rng.randi() % gated.size()]
	var sp := Spirit.new()
	_entities.add_child(sp)
	if lane < 0:
		lane = Run.rng.randi() % board.lane_count
	var hp_scale := Defs.spirit_hp_scale(Run.night, Run.current_stop(), Run.oaths.size(), wave)
	if Defs.SPIRITS[kind].has("dais_at") and _king_lane >= 0:
		lane = _king_lane   # he walks his carpet
	if Defs.SPIRITS[kind].has("leaps") and _horace_lane >= 0:
		lane = _horace_lane   # he starts at his first star
	if Defs.SPIRITS[kind].has("dig_reach") and _mole_lane >= 0:
		lane = _mole_lane
	if Defs.SPIRITS[kind].get("boss", false):
		hp_scale = Defs.boss_hp_scale(Run.night, Run.current_stop(), Run.oaths.size())
	if Run.shrine_curse:
		hp_scale *= Defs.SHRINE_CURSE_HP
	sp.setup(board, kind, lane, hp_scale * (Defs.HEARTY_HP if hearty else 1.0))
	if Defs.SPIRITS[kind].has("leaps") and _horace_lane >= 0:
		sp.leaps = _horace_leaps.duplicate(true)
	if hearty:
		sp.size_k *= 1.2
	if mod == "angry":
		sp.speed *= Defs.ANGRY_SPEED
	if Run.has_oath("urgency") and Run.rng.randf() < Defs.URGENCY_SHARE:
		sp.speed *= Defs.URGENCY_SPEED
	if board.stop == "hill":
		sp.speed *= Defs.HILL_SPEED
	if Run.mist_hurry and not ambush:   # hurried past Moira: the mist follows
		sp.speed *= Defs.MIST_HURRY
	if _ash_clouds > 0 and not sp.boss:
		_ash_clouds -= 1
		sp.speed *= Defs.ASH_CLOUD_SLOW
	sp.banished.connect(_on_banished)
	sp.downed.connect(_on_downed)
	sp.reached_fire.connect(_on_reached_fire)
	sp.scare_fn = _hella_scare
	sp.zapped.connect(_on_zapped)
	sp.tricked.connect(_on_tricked)
	sp.sniped.connect(_on_sniped)
	sp.dozed_off.connect(_on_dozed_off)
	sp.surfaced.connect(_on_surfaced)
	if Defs.SPIRITS[kind].has("dig_reach"):
		sp.dig_at = _mole_dig if lane == _mole_lane else _snipe_spot(lane, Defs.SPIRITS[kind]["dig_reach"])
	if Defs.SPIRITS[kind].has("snipe_every"):
		sp.snipe_at = _snipe_spot(lane, Defs.SPIRITS[kind]["snipe_reach"])
	sp.summoned.connect(_on_summoned)
	sp.shed.connect(_on_shed)
	if sp.zap_range > 0.0:
		AudioDirector.play_sfx("charge_hum", -5.0)
	if kind == "scarecrow":   # far off, wood creaks in the storm
		AudioDirector.play_sfx("gate_creak", -3.0, 0.0)
	if sp.ring_every > 0.0:   # a Bellringer drifts in tolling
		AudioDirector.play_sfx("bell_toll", -6.0, 0.03)
	if sp.boss:
		AudioDirector.play_sfx(Defs.SPIRITS[kind].get("arrive_sfx", "charge_hum"), -4.0, 0.0)
		if not Defs.SPIRITS[kind].get("sub_boss", false):   # a sub-boss: just her sting, no boss theme
			AudioDirector.start_boss_music(final_wave)
		var bd: Dictionary = Defs.SPIRITS[kind]
		if final_wave:   # he rises slowly out of the dark, and his name fills the screen
			sp.fade_time = 2.4
			_show_title(bd["name"])
		_boss_bar.lesser = bd.get("sub_boss", false)
		_boss_bar.show_boss(sp, bd["name"], bd.get("bar_color", bd["color"]))
		Profile.see_boss(sp.kind)   # met: his briefing shows in full from now on
		Profile.note_fought(sp.kind)
		if Run.autoplay:
			print("  boss: %s (%d hp)" % [kind, roundi(sp.max_hp)])
	if Run.bond("watch") and not _watch_used and not sp.boss and fighting:   # Watch bond: the first Wisp of the wave
		_watch_used = true
		sp.watch_t = Defs.BOND_WATCH_TIME
		_add_fx("ring", sp.world, Defs.TAGS["watch"]["color"], 36.0)
	spirits.append(sp)
	if sp.boss and Defs.SPIRITS[kind].has("guards"):   # the Ember King walks in with his guard
		_on_summoned(sp, Defs.SPIRITS[kind]["guards"])
	return sp


## Helio stops and calls up Midnight Sun Rays from his spot.
func _on_summoned(boss, count: int) -> void:
	if phase == Phase.DONE:
		return
	var bd: Dictionary = Defs.SPIRITS[boss.kind]
	_add_fx("ring", boss.world, bd.get("bar_color", bd["color"]), 70.0)
	AudioDirector.play_sfx(bd.get("summon_sfx", "charge_hum"), -6.0)
	for i in count:
		var r = _spawn(bd.get("minion", "sun_ray"), boss.path_idx)
		r.place_at(maxf(0.0, boss.dist - 6.0 * i))
		if r.orbit_r > 0.0:   # Crown Guards circle their king
			r.liege = boss
			r.orbit_a = TAU * i / count + randf() * 0.4
			boss.guards.append(r)
			r._guard_tick(0.0)


## Ana sheds 3 Ash Wisps: one on her lane, one on each lane beside it (an edge
## lane's share stays on hers), each the same distance from the fire as she is.
func _on_shed(boss) -> void:
	if phase == Phase.DONE:
		return
	var bd: Dictionary = Defs.SPIRITS[boss.kind]
	_add_fx("ring", boss.world, bd["bar_color"], 90.0)
	_add_fx("poof", boss.world, Color("#c9c1b8"))
	AudioDirector.play_sfx(bd.get("shed_sfx", "charge_hum"), -4.0)
	var lane: int = boss.path_idx
	if lane >= board.lane_count:   # on a fork's route: count from the lane it split off
		for L in board.links:
			if L["path"] == lane:
				lane = L["from"]
	var left: float = board.path_lengths[boss.path_idx] - boss.dist
	for nb in [lane - 1, -1, lane + 1]:
		var on: int = boss.path_idx if nb < 0 or nb >= board.lane_count else nb
		var w = _spawn(bd["minion"], on)
		w.place_at(maxf(0.0, board.path_lengths[on] - left - Run.rng.randf() * 8.0))
	if not _shed_told:
		_shed_told = true
		_hint.text = "Ana sheds her ash!  Ash Wisps scatter onto the lanes beside her."


## Moira leaves a patch of fog every MOIRA_FOG_STEP along her trail; it stays
## until she is banished. Mother's Veil: the first spirit near the fire each
## wave rolls in a mist that slows them all.
func _moira_tick(delta: float) -> void:
	if veil_t > 0.0:
		veil_t -= delta
	if Run.has_oath("mothers_veil") and not _veil_used and fighting:
		for sp in spirits:
			if not sp.dead and sp.world.length() <= Defs.VEIL_R:
				_veil_used = true
				veil_t = Defs.VEIL_TIME
				_add_fx("ring", Vector2.ZERO, Color("#cfe0ff"), Defs.VEIL_R * 1.6)
				AudioDirector.play_sfx("wind", -6.0)
				break
	var moira = null
	for sp in spirits:
		if sp.kind == "moira" and not sp.dead:
			moira = sp
	if moira == null:
		if not _moira_fog.is_empty():   # banished: her fog lifts
			_moira_fog.clear()
			_fog_view.queue_redraw()
		return
	if _moira_drop < 0.0 or moira.dist - _moira_drop >= Defs.MOIRA_FOG_STEP:
		_moira_drop = moira.dist
		_moira_fog.append(moira.world)
	_fog_view.queue_redraw()


## Is this spot inside Moira's fog?
func fogged(at: Vector2) -> bool:
	for p in _moira_fog:
		if at.distance_to(p) <= Defs.MOIRA_FOG_R:
			return true
	return false


func _draw_moira_fog(ci: CanvasItem) -> void:
	var vs: float = board.view_scale
	var t := Time.get_ticks_msec() * 0.001
	for i in _moira_fog.size():
		var c: Vector2 = board.proj(_moira_fog[i])
		var r: float = Defs.MOIRA_FOG_R * vs
		for k in 4:
			var o := Vector2(cos(t * 0.3 + i + k * 1.7), sin(t * 0.4 + i * 1.3 + k)) * r * 0.25
			var f := 1.0 - k * 0.18
			_ellipse(ci, c + o, r * f, r * Board.K * f, Color(0.78, 0.86, 1.0, 0.1))
	for d in defenses:   # a pale ring on each defense the fog has swallowed
		if is_instance_valid(d) and fogged(d.world):
			var p: Vector2 = board.proj(d.world)
			_ellipse(ci, p, 30.0 * vs, 30.0 * vs * Board.K, Color(0.85, 0.9, 1.0, 0.22))


## A Mud Wisp sinks into the mud; it will get back up, slower.
func _on_downed(sp) -> void:
	_add_fx("ring", sp.world, Color("#7a5530"), 50.0)


func _on_banished(sp) -> void:
	spirits.erase(sp)
	if sp.kind == "mud_wisp":
		Profile.add_essence(Defs.MUD_ESSENCE)
		_add_fx("text", sp.world, Color("#9fd0ff"), 100.0, "+%d" % Defs.MUD_ESSENCE)
	var mend := 0.0   # Votive Candles: the strongest one in reach mends the fire
	for d in defenses:
		if d.kind == "votive" and d.world.distance_to(sp.world) <= d.stats()["range"]:
			mend = maxf(mend, d.stats()["heal"])
	if mend > 0.0 and phase != Phase.DONE:
		Run.heal(mend)
		_add_fx("text", sp.world + Vector2(0, -20), Color("#ffd98a"), 100.0, "+%s" % str(mend).trim_suffix(".0"))
		_update_hud()
	if sp.kind == "scarecrow":
		Profile.add_essence(Defs.SCARECROW_ESSENCE)
		_add_fx("text", sp.world + Vector2(0, -60), Color("#9fd0ff"), 100.0, "+%d" % Defs.SCARECROW_ESSENCE)
	if sp.kind == "bellringer":
		Profile.add_essence(Defs.BELL_ESSENCE)
		_add_fx("text", sp.world, Color("#9fd0ff"), 100.0, "+%d" % Defs.BELL_ESSENCE)
	if sp.smoulder_t > 0.0 and Run.has_oath("smouldering_wake"):   # the burn jumps on
		var best = null
		for o in spirits:
			if not o.dead and o.world.distance_to(sp.world) <= Defs.WAKE_RANGE and (best == null or o.world.distance_to(sp.world) < best.world.distance_to(sp.world)):
				best = o
		if best != null and sp.wake_jumps < Defs.WAKE_MAX_JUMPS:
			best.wake_jumps = sp.wake_jumps + 1
			best.smoulder_t = 0.0
			best.ignite(sp.smoulder_dps, Defs.DEFENSES["brazier"][0]["burn_t"])
			_add_fx("spark", best.world, Color("#ff7a3a"))
	Run.spirits_banished += 1
	var firsts := Profile.note_banished(sp.kind)
	if firsts > 0:   # a new bestiary entry
		_add_fx("text", sp.world + Vector2(0, -34), Color("#9fd0ff"), 100.0, "New! +%d" % firsts)
	if sparks > 0 and fighting:
		spark_kills += 1
	if fighting:
		_wave_banished += 1
		Run.best_wave = maxi(Run.best_wave, _wave_banished)
		if _wave_banished == Defs.TINDERBOX_BANISH:
			Profile.add_stat("big_banish_waves")
	_add_fx("poof", sp.world, Color("#bfc8ff"))
	AudioDirector.play_sfx("pop", -6.0)
	if _embers_this_wave < Defs.EMBER_MAX_PER_WAVE and Run.rng.randf() < Defs.EMBER_DROP_CHANCE:
		_embers_this_wave += 1
		_drop_ember(sp.world)


# ------------------------------------------------------------ ember drops
var _embers: Array = []
var _embers_this_wave := 0   ## drops so far this wave (capped)

func _drop_ember(at: Vector2) -> void:
	var e := EmberDrop.new()
	_fx.add_child(e)
	e.setup(board, at)
	e.tree_exited.connect(func(): _embers.erase(e))
	_embers.append(e)
	if Run.autoplay:   # the bot is a decent but not perfect collector
		e.set_meta("ap_at", Defs.EMBER_LIFE - randf_range(0.8, 2.5) if randf() < 0.75 else -99.0)


## Tap an ember: heal, a little burst, then it's gone.
func _try_pick_ember(local: Vector2) -> bool:
	if phase == Phase.DONE:
		return false
	for e in _embers:
		if e.hit(local):
			_pick_ember(e)
			return true
	return false


func _pick_ember(e) -> void:
	e.picked = true
	var heal := Defs.EMBER_HEAL + (Defs.WARM_COALS_BONUS if Run.has_oath("warm_coals") else 0.0)
	Run.heal(heal)
	_add_fx("ring", e.world, Color("#ffb238"), 40.0)
	_add_fx("text", e.world, Color("#ffd27a"), 100.0, "+%d" % int(heal))
	AudioDirector.play_sfx("ember_pickup", -3.0)
	_flame_bar.flash()
	_update_hud()
	e.queue_free()


## The bot Shoos about half the Gnawing Wisps, a beat after they start chewing.
func _autoplay_shoo() -> void:
	for d in defenses:
		if d.gnawed():
			var sp = d.gnawer
			if not sp.has_meta("ap_shoo"):
				sp.set_meta("ap_shoo", randf() < 0.5)
			if sp.get_meta("ap_shoo") and sp.gnaw_t < sp.gnaw_time - 0.8:
				_try_shoo(d.tile)


func _autoplay_embers() -> void:
	for e in _embers.duplicate():
		if not e.picked and e.life <= e.get_meta("ap_at", -99.0):
			_pick_ember(e)


## Hella, the Caravan Hound: the first Wisp to reach the fire each wave
## (not a boss) is scared back to the start of a random lane.
func _hella_scare(sp) -> bool:
	if _hella_left <= 0 or sp.boss or phase != Phase.FIGHT:
		return false
	_hella_left -= 1
	member_react("hound")
	_add_fx("ring", sp.world, Color("#e0b07a"), 70.0)
	_add_fx("ring", Vector2.ZERO, Color("#e0b07a"), 140.0)
	_add_fx("text", sp.world, Color("#ffd58f"), 100.0, "Scared!")
	AudioDirector.play_sfx("hound", -2.0)
	sp.scared_to(Run.rng.randi() % board.lane_count)
	return true


func _on_reached_fire(sp) -> void:
	spirits.erase(sp)
	_hurt_fire(sp)


## A Charged Wisp's zap: the same hurt as reaching the fire, but it stays.
func _on_zapped(sp) -> void:
	_hurt_fire(sp, Defs.SPIRITS[sp.kind].get("zap_sfx", "zap"))


func _hurt_fire(sp, sfx := "hurt") -> void:
	if phase == Phase.DONE:
		return
	Run.fell_to = sp.kind
	var dmg: float = sp.damage
	if _crown_ready:   # Oath of the Ember Crown
		_crown_ready = false
		dmg *= Defs.CROWN_SOAK
		_add_fx("text", Vector2(0, -155), Color("#ffc94a"), 100.0, "Ember Crown")
	if Run.woods_wisp and not ambush:   # Lights in the Trees: the bottled light takes it
		Run.woods_wisp = false
		_add_fx("ring", Vector2.ZERO, Color("#d8e8ff"), 130.0)
		_add_fx("text", Vector2(0, -155), Color("#d8e8ff"), 100.0, "Bottled Light")
		AudioDirector.play_sfx("chime", -6.0)
		_update_hud()
		return
	if Run.has_oath("red_altar"):   # standing: weaker hits; broken: stronger, till the wave ends
		var fallen: bool = _oath_altar != null and _oath_altar.broken
		dmg *= Defs.ALTAR_FALLEN if fallen else Defs.ALTAR_STANDING
	if shield > 0.0:   # the Reliquary takes it first
		var soak := minf(shield, dmg)
		shield -= soak
		dmg -= soak
		board.shield = shield
		_add_fx("ring", Vector2.ZERO, Color("#ffe39a"), 120.0)
		if dmg <= 0.0:
			AudioDirector.play_sfx("chime", -8.0)
			return
	Run.flame = maxf(0.0, Run.flame - dmg)
	if not ambush and Run.recap.has("hits"):
		Run.recap["hits"] += 1
		Run.recap["low"] = minf(Run.recap["low"], Run.flame)
	char_unit.hurt()
	_flame_bar.flash()
	_add_fx("ring", Vector2.ZERO, Color("#8fa0ff"), 110.0)
	AudioDirector.play_sfx(sfx, -2.0 if sfx == "hurt" else -4.0)
	_update_hud()
	if Run.flame <= 0.0:
		_flame_out()


# ------------------------------------------------------------ targeting (used by defenses & Char)
## The spirit in range that is closest to reaching the fire.
func pick_target(from: Vector2, rng: float):
	var best = null
	var best_p := -1.0
	for sp in spirits:
		if sp.dead or sp.down_t > 0.0 or sp.buried:
			continue
		if sp.world.distance_to(from) <= rng and sp.progress() > best_p:
			best_p = sp.progress()
			best = sp
	return best if best != null else _altar_in(from, 0.0, rng)


## Robert's altars are shot only when no spirit is in reach: the nearest in range.
func _altar_in(from: Vector2, lo: float, hi: float):
	var best = null
	for a in altars:
		if not a.dead and not a.sealed and a.world.distance_to(from) >= lo and a.world.distance_to(from) <= hi \
				and (best == null or a.world.distance_to(from) < best.world.distance_to(from)):
			best = a
	return best


## Cinder Mortar: the spirit farthest back on its trail between lo and hi.
func pick_rear_target(from: Vector2, lo: float, hi: float):
	var best = null
	var best_p := 2.0
	for sp in spirits:
		if sp.dead or sp.down_t > 0.0 or sp.buried:
			continue
		var d: float = sp.world.distance_to(from)
		if d >= lo and d <= hi and sp.progress() < best_p:
			best_p = sp.progress()
			best = sp
	return best if best != null else _altar_in(from, lo, hi)


func spirits_in_range(at: Vector2, rng: float) -> Array:
	var out := []
	for sp in spirits:
		if not sp.dead and sp.down_t <= 0.0 and not sp.buried and sp.world.distance_to(at) <= rng:
			out.append(sp)
	for a in altars:   # splash and steam reach the altars too
		if not a.dead and not a.sealed and a.world.distance_to(at) <= rng:
			out.append(a)
	return out


func shoot(origin_world: Vector2, muzzle: Vector2, target, damage: float, style: String, splash := 0.0, burn := Vector2.ZERO, src := "") -> void:
	var p := Projectile.new()
	_fx.add_child(p)
	p.setup(self, board, origin_world + Vector2(muzzle.x / board.view_scale, 0), -muzzle.y / board.view_scale, target, damage, style)
	p.splash = splash
	if src != "":
		p.src = src
	p.burn = burn
	p.position = board.proj(p.world) + Vector2(0, muzzle.y)
	AudioDirector.play_sfx("bolt", -12.0 if style == "bolt" else -14.0)


func add_lamp_shot(s) -> void:
	_fx.add_child(s)


func lamp_spark(at: Vector2) -> void:
	_add_fx("spark", at, Color.WHITE)


func ring_fx(at: Vector2, r: float, col: Color) -> void:
	_add_fx("ring", at, col, r)


func spark_fx(at: Vector2, style: String) -> void:
	_add_fx("spark", at, Color("#ffb238") if style == "bolt" else Color("#ffd27a"))


func _add_fx(kind: String, at: Vector2, col: Color, r := 100.0, txt := "") -> void:
	var f := Fx.new()
	_fx.add_child(f)
	f.setup(board, kind, at, col, r, txt)


## Oath of the Immortals: a spirit Char banished himself may heal him.
func char_kill(at: Vector2) -> void:
	if Run.has_oath("immortals") and Run.rng.randf() < Defs.IMMORTAL_CHANCE:
		Run.heal(Defs.IMMORTAL_HEAL)
		_add_fx("text", at, Color("#ffd27a"), 100.0, "+%d" % int(Defs.IMMORTAL_HEAL))
		_update_hud()


## Oath of the Sixth Face: pick which face the selected die shows.
func _open_choose() -> void:
	var d = _selected
	if _sixth_used or d == null or d.placed or phase != Phase.PREP:
		return
	if _choose_card:
		_choose_card.queue_free()
	_choose_card = PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var h := Label.new()
	h.text = "Choose a face"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 40)
	h.add_theme_color_override("font_color", Style.ACCENT)
	box.add_child(h)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var seen := {}
	for i in d.faces.size():
		var f: String = d.faces[i]
		if seen.has(f):
			continue
		seen[f] = true
		var b := Button.new()
		b.text = Defs.FACE_INFO[Defs.base_face(f)]["name"] + "+".repeat(Defs.face_levels(f) - 1)
		b.custom_minimum_size = Vector2(200, 56)
		b.pressed.connect(_choose_face.bind(d, i))
		grid.add_child(b)
	box.add_child(grid)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(200, 52)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(_close_choose)
	box.add_child(cancel)
	_choose_card.add_child(box)
	add_child(_choose_card)
	_choose_card.reset_size()
	_choose_card.position = (size - _choose_card.size) * 0.5


func _close_choose() -> void:
	if _choose_card:
		_choose_card.queue_free()
		_choose_card = null


func _choose_face(d, i: int) -> void:
	_close_choose()
	if not is_instance_valid(d) or d.placed or phase != Phase.PREP:
		return
	d.roll(i, 0.25)
	_sixth_used = true
	AudioDirector.play_sfx("tap", -6.0)
	_select(d)
	_update_hud()


## Ash Oaths, for each Ashes die still showing when the wave starts:
## Healing Ash may heal, Ash Buckets heals 1, Banked Fire adds damage.
func _warm_ashes() -> void:
	var left := 0
	for d in _dice:
		if not d.placed and Defs.is_ash(d.face):
			left += 1
	if left > 0 and Run.has_oath("ash_buckets"):
		Run.heal(Defs.ASH_BUCKET_HEAL * left)
		_add_fx("text", Vector2(0, -110), Color("#ffd27a"), 100.0, "+%d" % int(Defs.ASH_BUCKET_HEAL * left))
	if left > 0 and Run.has_oath(Defs.MINE_OATH):
		Run.heal(Defs.MINE_ASH_HEAL * left)
		_add_fx("text", Vector2(30, -125), Color("#ff9a3a"), 100.0, "+%d" % int(Defs.MINE_ASH_HEAL * left))
	if left > 0 and Run.has_oath("banked_fire"):
		banked = minf(Defs.BANKED_CAP, Defs.BANKED_PER_ASH * left)
		_add_fx("text", Vector2(0, -140), Color("#ff8a4c"), 100.0, "+%d%% damage" % roundi(banked * 100.0))
	var heal := Run.face_mod("ashes", "heal")
	if heal <= 0.0:
		return
	var chance := Run.face_mod("ashes", "heal_chance")
	var n := 0
	for d in _dice:
		if d.placed or not Defs.is_ash(d.face):
			continue
		var at := Vector2(-40.0 + 40.0 * n, -60.0 - 22.0 * n)
		n += 1
		if Run.rng.randf() < chance:
			Run.heal(heal)
			_add_fx("text", at, Color("#ffd27a"), 100.0, "+%d" % int(heal))
		else:
			_add_fx("text", at, Color("#8a8078"), 100.0, "fizzle")


# ------------------------------------------------------------ dice placement
func _on_die_tapped(d) -> void:
	if phase != Phase.PREP:
		return
	AudioDirector.play_sfx("tap", -8.0)
	if d.held:
		d.held = false
		if _selected == d:
			_select(null)
			for o in _dice:
				if o.held and not o.placed:
					_select(o)
	else:
		d.held = true
		_select(d)
	_update_hud()


func _select(d) -> void:
	if d:
		_drop_lift()
	if _selected:
		_selected.selected = false
	_selected = d
	if d:
		d.selected = true
		var info: Dictionary = Defs.FACE_INFO[d.face]
		_hint.text = "%s: %s" % [info["name"], info["desc"]]


func _on_drag_started(d) -> void:
	if phase != Phase.PREP:
		return
	_drag_die = d
	_select(d)


func _on_drag_moved(_d, pos: Vector2) -> void:
	_drag_pos = pos
	_hover = _target_at(board.get_global_transform_with_canvas().affine_inverse() * pos, _drag_die.face if _drag_die else "")


func _on_drag_ended(d, pos: Vector2) -> void:
	_drag_die = null
	_hover = -1
	if phase != Phase.PREP:
		return
	var local: Vector2 = board.get_global_transform_with_canvas().affine_inverse() * pos
	if not _try_place(d, local):
		_select(d if d.held else null)


## Tile index under a point, -2 for the fire (★ dice), -1 for nothing valid.
var _wall_at := Vector2.ZERO     ## where a dropped wall die would go (world)
var _wall_tan := Vector2.RIGHT
var _wall_hit = null             ## an existing wall it would level up


## Ember Wall: the nearest trail point to `local`, if a wall can go there.
## Returns -3 when it can (sets _wall_at/_wall_tan/_wall_hit), else -1.
func _wall_target(local: Vector2) -> int:
	var p: Vector2 = board.unproj(local)
	_wall_hit = null
	for w in board.walls:
		if is_instance_valid(w) and not w.broken and w.world.distance_to(p) < 40.0:
			if w.level >= 3 or w.get("oath_altar") == true:
				return -1
			_wall_hit = w
			return -3
	var best := 45.0
	var found := false
	for pts in board.paths:
		for k in range(1, pts.size()):
			var q := Geometry2D.get_closest_point_to_segment(p, pts[k - 1], pts[k])
			var dd := q.distance_to(p)
			if dd < best and q.length() > Defs.WALL_MIN_R and q.length() < Defs.WALL_MAX_R:
				best = dd
				_wall_at = q
				_wall_tan = pts[k] - pts[k - 1]
				found = true
	if not found:
		return -1
	for w in board.walls:
		if is_instance_valid(w) and not w.broken and w.world.distance_to(_wall_at) < Defs.WALL_GAP:
			return -1
	return -3


func _build_wall(levels: int) -> void:
	if _wall_hit:
		for i in levels:
			_wall_hit.level_up()
		_add_fx("ring", _wall_hit.world, Color("#d9743a"), 50.0)
		return
	var w := EmberWall.new()
	_entities.add_child(w)
	w.setup(self, board, _wall_at, _wall_tan)
	for i in levels - 1:
		w.level_up()
	# Crumbled walls free themselves: drop them first, as touching a freed one
	# (outside the editor's debugger) reads freed memory and can crash the game.
	board.walls = board.walls.filter(func(x): return is_instance_valid(x))
	board.walls.append(w)
	_add_fx("ring", _wall_at, Color("#d9743a"), 50.0)
	if board.walls.filter(func(x): return x.get("oath_altar") != true).size() >= 3:
		_stalwart_feat()


## Oath of the Red Altar: a weak altar-wall across a random trail at a random
## spot where a wall could go, clear of other walls. None if there's no room.
func _raise_oath_altar() -> void:
	_clear_oath_altar()
	if not Run.has_oath("red_altar") or board.lane_count == 0:
		return
	for attempt in 12:
		var lane: int = Run.rng.randi() % board.lane_count
		var L: float = board.path_lengths[lane]
		var d := L - Run.rng.randf_range(Defs.WALL_MIN_R + 40.0, minf(Defs.WALL_MAX_R - 40.0, L - 20.0))
		if d <= 0.0:
			continue
		var at: Vector2 = board.path_point(lane, d)
		var clear := at.length() > Defs.WALL_MIN_R and at.length() < Defs.WALL_MAX_R
		for w in board.walls:
			if is_instance_valid(w) and not w.broken and w.world.distance_to(at) < Defs.WALL_GAP:
				clear = false
		if not clear:
			continue
		var a := OathAltar.new()
		_entities.add_child(a)
		a.setup(self, board, at, board.path_point(lane, d + 5.0) - at)
		board.walls.append(a)
		_oath_altar = a
		_add_fx("ring", at, Color("#e8423a"), 50.0)
		AudioDirector.play_sfx("bell_toll", -10.0, 0.0)
		return


func _clear_oath_altar() -> void:
	if _oath_altar != null:
		board.walls.erase(_oath_altar)
		if is_instance_valid(_oath_altar):
			_oath_altar.queue_free()
	_oath_altar = null


## A floating text at a board spot (for entities outside the battle script).
func add_fx_text(at: Vector2, col: Color, txt: String) -> void:
	_add_fx("text", at, col, 100.0, txt)


## Unlocks the Stalwart Die: 3 Ember Walls in one night, or a level-3 Steam Vent.
func _stalwart_feat() -> void:
	if not Profile.is_unlocked("stalwart"):
		Profile.add_stat("stalwart_feats")


## Mire: a spot on a trail (like a Wall), or an existing patch to level up.
## Returns -4, or -1 if nowhere fits.
func _mire_target(local: Vector2) -> int:
	var p: Vector2 = board.unproj(local)
	_mire_hit = -1
	for i in board.mires.size():
		if board.mires[i]["world"].distance_to(p) < 45.0:
			if board.mires[i]["level"] >= 3:
				return -1
			_mire_hit = i
			return -4
	if _wall_target(local) != -3 or _wall_hit != null:
		return -1
	for m in board.mires:
		if m["world"].distance_to(_wall_at) < Defs.WALL_GAP * 1.5:
			return -1
	return -4


func _build_mire(levels: int) -> void:
	if _mire_hit >= 0:
		var m: Dictionary = board.mires[_mire_hit]
		m["level"] = mini(3, m["level"] + levels)
		_add_fx("ring", m["world"], Color("#8a6a3e"), 55.0)
		return
	board.mires.append({"world": _wall_at, "level": mini(3, levels)})
	_add_fx("ring", _wall_at, Color("#8a6a3e"), 55.0)


func _target_at(local: Vector2, face: String) -> int:
	if face == "wall":
		return _wall_target(local)
	if face == "mire":
		return _mire_target(local)
	if face in Defs.FIRE_FACES:
		return -2 if (board.is_fire_at(local) or char_unit.world.distance_to(board.unproj(local)) < 70.0) else -1
	var t: int = board.tile_at(local)
	return t if board.can_place(face, t) else -1


## Heals from dice on the fire fall off within a wave, so stacking healers
## can't outpace a whole wave of damage.
func _fire_heal(amount: float) -> void:
	if Run.has_oath("masterwork") and char_unit and char_unit.kindle >= 3:
		amount *= 1.0 + Defs.MASTERWORK
	Run.heal(amount * maxf(Defs.FIRE_HEAL_FLOOR, 1.0 - Defs.FIRE_HEAL_FALLOFF * _fire_heals))
	_fire_heals += 1


func _try_place(d, local: Vector2) -> bool:
	if d == null or d.placed or d.is_rolling():
		return false
	var target := _target_at(local, d.face)
	if target == -1:
		return false
	var lv: int = d.levels
	if lv > 1 and Run.has_oath("fine_wares"):   # every "+" face works one level higher
		lv += 1
	if target == -2 and d.face == "pine":
		pine_logs += 1
		_fire_heal(Run.pine_heal() * (1.0 + Defs.PINE_PLUS_HEAL * (lv - 1)))
		_add_fx("ring", Vector2.ZERO, Defs.FIRE_GLOW["pine"], 130.0)
	elif target == -2 and d.face == "mend":
		_fire_heal(Defs.MEND_HEAL)
		_add_fx("ring", Vector2.ZERO, Defs.FIRE_GLOW["mend"], 130.0)
	elif target == -2 and d.face == "reliquary":
		shield += Defs.RELIQUARY[mini(lv, 3) - 1]
		board.shield = shield
		_add_fx("ring", Vector2.ZERO, Defs.FIRE_GLOW["reliquary"], 130.0)
	elif target == -2 and d.face == "spark":
		sparks += lv
		_add_fx("ring", Vector2.ZERO, Defs.FIRE_GLOW["spark"], 130.0)
		for i in 8:   # a quick crackle round the ring
			_add_fx("spark", Vector2(0, -90).rotated(TAU * i / 8.0), Color("#fff3c0"))
		d.placed = true   # so it can't reroll itself
		_spark_reroll()
	elif target == -2 and d.face == "ward":
		wards += lv
		_add_fx("ring", Vector2.ZERO, Defs.FIRE_GLOW["ward"], 130.0)
	elif target == -2:
		char_unit.kindle_up()
		_fire_heal(Run.kindle_heal() * (Defs.GAMBLER_KINDLE if d.rerolled and Run.has_oath("gambler") else 1.0))
		_add_fx("ring", Vector2.ZERO, Defs.FIRE_GLOW["kindle"], 130.0)
	elif target == -3:
		_build_wall(lv)
	elif target == -4:
		_build_mire(lv)
	else:
		_build_defense(d.face, target, lv)
	d.placed = true
	d.held = false
	_reroll_streak = 0
	if _selected == d:
		_select(null)
	AudioDirector.play_sfx("place", -3.0)
	_hover = -1
	_update_hud()
	var all_placed := true
	for o in _dice:
		if not o.placed and o.face != "ashes":
			all_placed = false
	if all_placed:
		_auto_begin = 0.7
	return true


## Oath of the Ashen Rampart: on a Ward pulse, mend every Ember Wall and raise
## a level-1 wall across each trail that has none, RAMPART_AT from the fire.
func _rampart() -> void:
	for w in board.walls:
		if is_instance_valid(w) and not w.broken:
			w.hp = w.max_hp
			_add_fx("ring", w.world, Color("#d9743a"), 50.0)
	for i in board.paths.size():
		var pts: PackedVector2Array = board.paths[i]
		var walled := false
		for w in board.walls:
			if not is_instance_valid(w) or w.broken:
				continue
			for k in range(1, pts.size()):
				if Geometry2D.get_closest_point_to_segment(w.world, pts[k - 1], pts[k]).distance_to(w.world) < 12.0:
					walled = true
					break
			if walled:
				break
		if walled:
			continue
		var d: float = board.path_lengths[i] - Defs.RAMPART_AT
		var at: Vector2 = board.path_point(i, d)
		var clear := true
		for w in board.walls:
			if is_instance_valid(w) and not w.broken and w.world.distance_to(at) < Defs.WALL_GAP:
				clear = false
		if not clear:
			continue
		_wall_hit = null
		_wall_at = at
		_wall_tan = board.path_point(i, d + 4.0) - at
		_build_wall(1)


## Oath of Warmth: the fire heals for each owned die with an Ember Mend face.
func _warmth() -> void:
	if not Run.has_oath("warmth"):
		return
	var n := 0
	for id in Run.pool:
		if "mend" in Run.die_faces(id):
			n += 1
	if n > 0:
		Run.heal(Defs.WARMTH_HEAL * n)
		_add_fx("text", Vector2(0, -155), Color("#ff7a5c"), 100.0, "Warmth +%d" % roundi(Defs.WARMTH_HEAL * n))
		_update_hud()


## Spark: each Spark adds +1% attack speed per spirit banished this wave, up to +15%.
func spark_haste() -> float:
	var cap := Defs.SPARK_CAP
	if Run.has_oath("dry_kindling"):   # each Pine Log on Char lets the Sparks climb higher
		cap += minf(Defs.DRY_KINDLING * pine_logs, Defs.DRY_KINDLING_MAX)
	return sparks * minf(Defs.SPARK_PER_KILL * spark_kills, cap)


## Spark: reroll one unused, unheld die, from the lowest group that has one
## (Ashes, then non-attacking, then slows, then attacks). Not a reroll for
## the Gambler: no Wisp, and a Kindle it lands on heals in full.
func _spark_reroll() -> void:
	var free := []
	for o in _dice:
		if not o.placed and not o.held and not o.is_rolling():
			free.append(o)
	if free.is_empty():
		return
	var pick := []
	for grp in Defs.SPARK_ORDER:
		for o in free:
			if o.face in grp:
				pick.append(o)
		if not pick.is_empty():
			break
	if pick.is_empty():
		pick = free
	var d = pick[Run.rng.randi() % pick.size()]
	var side: int = Run.rng.randi() % d.faces.size()
	d.roll(side, 0.45)
	d.rerolled = false
	if Defs.is_ash(d.faces[side]):
		Profile.add_stat("ash_faces_rolled")
	if d.faces[side] == "ashes":
		Profile.add_stat("ashes_rolled")
		if Run.has_rider("tinker"):
			Run.spare_parts += 1
			member_react("tinker")
			_parts_pulse = 1.0
	AudioDirector.play_sfx("dice_roll", -3.0)


func _build_defense(face: String, tile: int, levels := 1) -> void:
	var existing = board.tile_defense[tile]
	if existing:
		for i in levels:
			existing.level_up()
		_add_fx("ring", existing.world, Color("#ffb238"), 60.0)
		if existing.kind == "vent" and existing.level >= Defs.MAX_LEVEL:
			_stalwart_feat()
		return
	var df := Defense.new()
	_entities.add_child(df)
	df.setup(self, board, face, tile)
	for i in levels - 1:
		df.level_up()
	board.tile_defense[tile] = df
	defenses.append(df)
	if face == "vent" and df.level >= Defs.MAX_LEVEL:   # Vent++
		_stalwart_feat()
	_add_fx("ring", df.world, Color("#ffb238"), 60.0)


# ------------------------------------------------------------ Wild bond: the Bramble Patch
## Each wave a Bramble Patch sprouts on a random empty node by a trail and
## pricks every spirit within Defs.BRAMBLE_R; it withers when the wave ends.
func _sprout_bramble() -> void:
	if not Run.bond("wild"):
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([board.layout_seed, Run.night, wave, "bramble"])
	var near := []
	var all := []
	for i in board.tiles.size():
		if board.tile_defense[i] != null or (mina_vent != null and mina_vent.tile == i):
			continue
		var d := _trail_dist(board.tiles[i])
		all.append([d, i])
		if d <= Defs.BRAMBLE_TRAIL and board.tiles[i].length() > 70.0:
			near.append(i)
	if near.is_empty():   # none close enough: one of the three nearest a trail
		all.sort_custom(func(a, b): return a[0] < b[0])
		for j in mini(3, all.size()):
			near.append(all[j][1])
	if near.is_empty():
		return
	var tile: int = near[r.randi() % near.size()]
	bramble = Bramble.new()
	_entities.add_child(bramble)
	bramble.setup(board.tiles[tile], board, r.randi())
	_bramble_t = Defs.BRAMBLE_EVERY


func _bramble_tick(delta: float) -> void:
	if bramble == null or not is_instance_valid(bramble) or not fighting:
		return
	_bramble_t -= delta
	if _bramble_t > 0.0:
		return
	_bramble_t += Defs.BRAMBLE_EVERY
	var pricked := false
	for sp in spirits:
		if not sp.dead and sp.world.distance_to(bramble.world) <= Defs.BRAMBLE_R:
			sp.hit(Defs.BRAMBLE_DMG, false, "bramble")
			pricked = true
	if pricked:
		bramble.rustle()


# ------------------------------------------------------------ Mina, the Swamp Mystic
## Mina sits by a random node near a trail and within Defs.MYSTIC_REACH of the
## fire; her mist works there as a Steam Vent all night (vent Oaths and Hone
## apply; a Guide Light or Bellows on its patch too). It isn't on the tile:
## the player can still build there.
func _setup_mina() -> void:
	var tile := _mina_tile()
	if tile < 0:
		return
	var v := Defense.new()
	v.phantom = true
	_entities.add_child(v)
	v.setup(self, board, "vent", tile)
	if Run.cheered("mystic"):   # Fezziwig cheers her on
		v.level = Defs.FLIER_MYSTIC_LEVEL
	mina_vent = v
	var w: Vector2 = board.tiles[tile]
	var fig := MemberFigure.new()
	_entities.add_child(fig)
	fig.setup("mystic", _mina_seat(w), board)
	fig.mist_at = w
	_props.append(fig)
	_figures["mystic"] = fig


func _trail_dist(w: Vector2) -> float:
	var best := INF
	for i in board.lane_count:
		for p in board.paths[i]:
			best = minf(best, p.distance_to(w))
	return best


func _mina_tile() -> int:
	var r := RandomNumberGenerator.new()
	r.seed = hash([board.layout_seed, Run.night, "mina"])
	var near := []
	var closest := -1
	for i in board.tiles.size():
		var d: float = board.tiles[i].length()
		if closest < 0 or d < board.tiles[closest].length():
			closest = i
		if d <= Defs.MYSTIC_REACH and _trail_dist(board.tiles[i]) <= Defs.MYSTIC_TRAIL:
			near.append(i)
	return near[r.randi() % near.size()] if not near.is_empty() else closest


## Her seat beside the node: the side that keeps clearest of trails, other
## nodes and the fire.
func _mina_seat(w: Vector2) -> Vector2:
	var best := w + Vector2(44, 0)
	var score := -INF
	for k in 12:
		var p := w + Vector2.from_angle(k * TAU / 12.0) * 44.0
		var sc := minf(_trail_dist(p), p.length() - 60.0)
		for t in board.tiles:
			if t != w:
				sc = minf(sc, t.distance_to(p) * 0.8)
		for q in [[char_unit.world, 45.0], [Vector2(10, -66), 80.0], [Vector2(94, 26), 80.0], [Vector2(70, 118), 75.0], [Vector2(170, -80), 75.0], [Vector2(-40, -6), 35.0]]:   # Char, coach, horse, seats (room for Hella lying down), Fezziwig
			sc = minf(sc, q[0].distance_to(p) - q[1])
		if sc > score:
			score = sc
			best = p
	return best


# ------------------------------------------------------------ Oath of Shifting Embers
## Tap a defense to lift it, tap an empty tile to move it there (costs flame),
## tap it again to put it back.
func _try_shift(tile: int) -> bool:
	if tile < 0:
		return false
	if _lifted == null:
		var df = board.tile_defense[tile]
		if df == null:
			return false
		if Run.flame <= _shift_cost() and _shift_cost() > 0.0:
			_hint.text = "Char's flame is too low to move a defense."
			return true
		_lifted = df
		board.lift_tile = tile
		_hint.text = "Tap an empty glowing tile to move the %s there%s.  Tap it again to cancel." % [
			Defs.FACE_INFO[df.kind]["name"], _cost_text()]
		AudioDirector.play_sfx("tap", -8.0)
		return true
	if tile == _lifted.tile:
		_drop_lift()
		_hint.text = _shift_hint()
		return true
	if not board.can_move_to(tile):
		return false
	var df = _lifted
	_drop_lift()
	board.tile_defense[df.tile] = null
	board.tile_defense[tile] = df
	df.move_to(tile)
	Run.flame -= _shift_cost()
	if _shift_free:   # Adjustment used; the Oath's paid move is still there
		_shift_free = false
		_shift_ready = wave > 0 and Run.has_oath("shifting_embers")
	else:
		_shift_ready = false
	_add_fx("ring", df.world, Color("#ffb238"), 60.0)
	AudioDirector.play_sfx("place", -3.0)
	_hint.text = "Moved.  Place your dice, then Fight!"
	_update_hud()
	return true


func _shift_cost() -> float:
	return 0.0 if _shift_free else Defs.SHIFT_COST


func _cost_text() -> String:
	return " (free)" if _shift_free else " (−%d flame)" % roundi(Defs.SHIFT_COST)


func _shift_hint() -> String:
	return "Tap a defense to move it%s." % _cost_text()


func _drop_lift() -> void:
	_lifted = null
	board.lift_tile = -1


func _any_rolling() -> bool:
	for d in _dice:
		if d.is_rolling():
			return true
	return false


# ------------------------------------------------------------ autoplay
## A simple stand-in player: ★ on the fire, otherwise upgrade a matching
## defense or build on the nearest empty tile. With `--idle` it places
## nothing and just starts each wave.
func _autoplay_step(delta: float) -> void:
	if _any_rolling():
		return
	_ap_timer -= delta
	if _ap_timer > 0.0:
		return
	_ap_timer = 0.7
	if "--idle" in OS.get_cmdline_user_args():   # do nothing, just start waves
		begin_wave()
		return
	for i in board.links.size():
		if _gates_left > 0 and not board.links[i]["gate"]:
			_tap_fork(i)
			board.links[i]["cross"] = _fork_score(board.links[i]["path"]) > _fork_score(board.links[i]["from"])
			return
	if (_rerolls > 0 and not _gambling()) or (_gambling() and _wave_rerolls < 3):   # reroll blanks, keeping the rest
		var blanks := false
		for d in _dice:
			if not d.placed:
				d.held = d.face != "ashes"
				blanks = blanks or d.face == "ashes"
		if blanks:
			reroll()
			return
	for d in _dice:   # Sparks first, so their reroll has dice to work on
		if not d.placed and d.face == "spark":
			_try_place(d, board.proj(Vector2.ZERO))
			return
	for d in _dice:
		if d.placed or d.face == "ashes":
			continue
		if d.face in Defs.FIRE_FACES:
			_try_place(d, board.proj(Vector2.ZERO))
			return
		if d.face in ["wall", "mire"]:   # across a trail, ~230 out (a Mire a little farther)
			var spots := []
			for i in board.paths.size():
				spots.append(board.path_point(i, board.path_lengths[i] - (230.0 if d.face == "wall" else 300.0)))
			spots.shuffle()
			for s in spots:
				if _target_at(board.proj(s), d.face) in [-3, -4]:
					_try_place(d, board.proj(s))
					return
			d.placed = true   # nowhere left: let it go
			return
		var best := -1
		var best_cover := -1.0
		for i in board.tiles.size():   # upgrade the best-placed match
			var t = board.tile_defense[i]
			if t != null and t.kind == d.face and t.level < 3 and _tile_cover(i, d.face) > best_cover:
				best = i
				best_cover = _tile_cover(i, d.face)
		if best == -1 and Defs.base_face(d.face) in Defs.SUPPORT_FACES:   # next to an existing defense
			for i in board.tiles.size():
				if board.tile_defense[i] == null and _has_neighbour(i):
					best = i
					break
		if best == -1:   # the empty tile that covers the most trail
			for i in board.tiles.size():
				if board.tile_defense[i] == null and _tile_cover(i, d.face) > best_cover:
					best = i
					best_cover = _tile_cover(i, d.face)
		if best != -1:
			_try_place(d, board.proj(board.tiles[best]))
		else:
			begin_wave()
		return
	begin_wave()   # only Ashes left


## Autoplay: how much trail a defense of this face would reach from tile i
## (trail near the fire counts a little more), with a nudge toward the fire.
func _tile_cover(i: int, face: String) -> float:
	var kind := Defs.base_face(face)
	var r: float = Defs.DEFENSES[kind][0]["range"] if Defs.DEFENSES.has(kind) else 120.0
	var at: Vector2 = board.tiles[i]
	var score := 0.0
	for pts in board.paths:
		for p in pts:
			if p.distance_to(at) < r:
				score += 1.0 + 200.0 / (200.0 + p.length())
	return score - at.length() * 0.002


## Autoplay: how much defense covers a route past the forks.
func _fork_score(path_idx: int) -> float:
	var score := 0.0
	var pts: PackedVector2Array = board.paths[path_idx]
	for df in defenses:
		var rng_r: float = Defs.DEFENSES[df.kind][mini(df.level - 1, 2)]["range"] if Defs.DEFENSES.has(df.kind) else 0.0
		for p in pts:
			if p.distance_to(df.world) < rng_r:
				score += df.level
	return score


## Autoplay: now and then, point a ready gate at the better-covered way.
func _autoplay_gates(delta: float) -> void:
	_ap_gate_t -= delta
	if _ap_gate_t > 0.0:
		return
	_ap_gate_t = 1.5
	for i in board.links.size():
		var L: Dictionary = board.links[i]
		if L["gate"] and L["cool"] <= 0.0:
			var want := _fork_score(L["path"]) > _fork_score(L["from"])
			if want != L["cross"] or Run.rng.randf() < 0.15:
				_tap_fork(i)
				return


func _has_neighbour(i: int) -> bool:
	for df in defenses:
		if not df.kind in Defs.SUPPORT_FACES and board.tile_group[df.tile] == board.tile_group[i]:
			return true
	return false


# ------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if _brief_card and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		_close_brief()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and boss_wave and phase == Phase.PREP and _brief_card == null and _boss_bar.visible \
			and _boss_bar.bar_rect().has_point(event.position):   # tap the boss bar: the briefing again
		_show_brief()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				reroll()
			KEY_ENTER, KEY_KP_ENTER:
				begin_wave()
			KEY_1, KEY_2, KEY_3, KEY_4:
				var i: int = event.keycode - KEY_1
				if i < _dice.size() and not _dice[i].placed and not _dice[i].is_rolling():
					_on_die_tapped(_dice[i])
		return
	var local: Vector2
	if event is InputEventMouseMotion:
		local = board.get_global_transform_with_canvas().affine_inverse() * event.position
		if _lifted:
			var t: int = board.tile_at(local)
			_hover = t if board.can_move_to(t) else -1
		else:
			_hover = _target_at(local, _selected.face) if _selected else -1
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		local = board.get_global_transform_with_canvas().affine_inverse() * event.position
		if _try_pick_ember(local):   # embers first: they don't wait
			get_viewport().set_input_as_handled()
		elif _try_hop(local):
			get_viewport().set_input_as_handled()
		elif _try_shoo(board.tile_at(local)):
			get_viewport().set_input_as_handled()
		elif _selected and phase == Phase.PREP:
			if _try_place(_selected, local):
				get_viewport().set_input_as_handled()
		elif _tap_fork(board.link_at(local)):
			get_viewport().set_input_as_handled()
		elif _shift_ready and phase == Phase.PREP:
			if _try_shift(board.tile_at(local)):
				get_viewport().set_input_as_handled()


## In a wave: tap a Glitchy Wisp to hop it one lane clockwise.
func _try_hop(local: Vector2) -> bool:
	if phase != Phase.FIGHT:
		return false
	for sp in spirits:
		if sp.shimmer_time > 0.0 and not sp.dead and sp.body_pos().distance_to(local) <= Defs.GLITCH_TAP_R * board.view_scale:
			if sp.hop_cd <= 0.0:
				_hop(sp)
			return true
	return false


func _hop(sp) -> void:
	var lane: int = sp.path_idx
	if lane >= board.lane_count:   # on a fork's route: count from the lane it split off
		for L in board.links:
			if L["path"] == lane:
				lane = L["from"]
	var to := _clockwise_lane(lane)
	_add_fx("ring", sp.world, Color("#39ff8a"), 40.0)
	sp.hop_to(to)
	_add_fx("ring", sp.world, Color("#f4ff3a"), 50.0)
	if not _glitch_told:
		_glitch_told = true
		_hint.text = "Glitchy Wisps hit hard.  Tap one to send it to the next lane clockwise."


## The next lane clockwise round the fire, by where each lane enters.
func _clockwise_lane(lane: int) -> int:
	var ang := func(i: int) -> float:
		var p: Vector2 = board.path_point(i, 0.0)
		return atan2(p.y, p.x)
	var me: float = ang.call(lane)
	var best := -1
	var best_d := INF
	for i in board.lane_count:
		if i == lane:
			continue
		var d := fposmod(ang.call(i) - me, TAU)   # screen y points down: growing angle turns clockwise
		if d < best_d:
			best_d = d
			best = i
	return best if best >= 0 else lane


## The bot hops each Glitchy Wisp toward its best-covered lane.
func _autoplay_hop() -> void:
	for sp in spirits:
		if sp.shimmer_time > 0.0 and not sp.dead and sp.hop_cd <= 0.0 and sp.path_idx < board.lane_count:
			var best: int = sp.path_idx
			for i in board.lane_count:
				if _fork_score(i) > _fork_score(best):
					best = i
			if best != sp.path_idx:
				_hop(sp)


## Sheldon's station: the point on his lane farthest from the fire that is still
## within `reach` of some tile, so the outer tiles (or Mortars) can always hit him.
## Never closer than 150 from the trail's end, and always on screen.
## Monty digs in at the same spot.
func _snipe_spot(lane: int, reach: float) -> float:
	var length: float = board.path_lengths[lane]
	var d := 0.0
	var fit: Vector2 = (Board.VIEW_FIT_HILL if board.stop == "hill" else Board.VIEW_FIT) - Vector2(30.0, 30.0)
	while d < length - 150.0:
		var p: Vector2 = board.path_point(lane, d)
		if absf(p.x) > fit.x or p.y < -fit.y + 50.0 or p.y > fit.y:   # stay where the camera sees him (tall: more room on top)
			d += 8.0
			continue
		for t in board.tiles:
			if p.distance_to(t) <= reach:
				return d
		d += 8.0
	return length * 0.5


## Sheldon's bolt lands: the fire takes his damage.
func _on_sniped(sp) -> void:
	_hurt_fire(sp)
	_add_fx("ring", Vector2.ZERO, Color("#ff5a40"), 70.0)


## Sheldon fell asleep and drifted off: gone, but not banished. The night still
## counts; the boss's Essence bonus is lost.
func _on_dozed_off(sp) -> void:
	spirits.erase(sp)
	_boss_slept = true
	_add_fx("text", sp.world, Color("#c9d4ff"), 100.0, "Zzz…")
	_hint.text = "%s dozed off and drifted away.  You keep the night, but not the boss's Essence." % Defs.SPIRITS[sp.kind]["name"].split(",")[0]


## Monty broke ground: a burst of earth (and the gate he flipped, if one brought him up).
func _on_surfaced(sp, L) -> void:
	_add_fx("ring", sp.world, Color("#c9a46a"), 80.0)
	if L != null:
		_add_fx("ring", L["pts"][0], Color("#c9a46a"), 60.0)
		_add_fx("text", L["pts"][0], Color("#e8d2a8"), 100.0, "Flipped!")
	if not _mole_told:
		_mole_told = true
		_hint.text = "Monty broke ground!  Hit him while he's up." if L == null else "Monty came up at your gate, and flipped it behind him."


## Monty's plan, shown in prep and while he's under: a shovel mark where he'll
## dig in, a dotted line of turned earth along his trail, and a dirt ring where
## he'll come up 200 from the fire unless something brings him up sooner.
func _draw_mole_road(ci: CanvasItem) -> void:
	if _mole_lane < 0:
		return
	var monty = null
	for sp in spirits:
		if sp.dig_at > 0.0 and not sp.dead:
			monty = sp
	if phase != Phase.PREP and (monty == null or monty.mole >= 3):
		return
	var vs: float = board.view_scale
	var lane := _mole_lane if monty == null else int(monty.path_idx)
	var L: float = board.path_lengths[lane]
	var r: float = Defs.SPIRITS["monty"]["surface_r"]
	var up := _mole_dig
	while up < L and board.path_point(lane, up).length() > r:
		up += 4.0
	var t := Time.get_ticks_msec() / 1000.0
	var d := _mole_dig + 14.0
	while d < up - 14.0:   # turned earth, every so often
		var p: Vector2 = board.proj(board.path_point(lane, d))
		_ellipse(ci, p, 5.0 * vs, 2.5 * vs, Color(0.62, 0.48, 0.3, 0.55))
		d += 22.0
	# The dig spot: two crossed spade marks in the dirt.
	var a: Vector2 = board.proj(board.path_point(lane, _mole_dig))
	for sgn in [-1.0, 1.0]:
		ci.draw_line(a + Vector2(-9.0, -5.0 * sgn) * vs, a + Vector2(9.0, 5.0 * sgn) * vs, Color(0.82, 0.66, 0.42, 0.9), 3.0 * vs, true)
	# Where he comes up: a pulsing ring of loose earth.
	var c: Vector2 = board.proj(board.path_point(lane, up))
	var k := 0.5 + 0.5 * sin(t * 3.0)
	var rr := (20.0 + 3.0 * k) * vs
	var ring := PackedVector2Array()
	for i in 33:
		var ang := TAU * i / 32.0
		ring.append(c + Vector2(cos(ang) * rr, sin(ang) * rr * Board.K))
	ci.draw_polyline(ring, Color(0.86, 0.7, 0.45, 0.55 + 0.35 * k), 3.0 * vs, true)
	for i in 6:
		var ang := TAU * i / 6.0 + 0.4
		_ellipse(ci, c + Vector2(cos(ang) * rr * 0.6, sin(ang) * rr * 0.6 * Board.K), 4.0 * vs, 2.5 * vs, Color(0.45, 0.33, 0.21, 0.85))


## A Trickster Wisp flipped a gate: a flash at the fork (and a hint the first time).
func _on_tricked(_sp, L: Dictionary) -> void:
	_add_fx("ring", L["pts"][0], Color("#ff6fbf"), 60.0)
	_add_fx("text", L["pts"][0], Color("#ffb3e0"), 100.0, "Flipped!")
	if not _trick_told:
		_trick_told = true
		_hint.text = "A Trickster Wisp flipped your gate!  Tap the gate to flip it back."


## In a wave: tap a defense a Gnawing Wisp is chewing to Shoo it off (costs flame).
func _try_shoo(tile: int) -> bool:
	if tile < 0 or phase != Phase.FIGHT:
		return false
	var df = board.tile_defense[tile]
	if df == null or not df.gnawed():
		return false
	if Run.flame <= Defs.GNAW_SHOO_COST:
		_hint.text = "Char's flame is too low to Shoo it."
		AudioDirector.play_sfx("tap", -10.0)
		return true
	Run.flame -= Defs.GNAW_SHOO_COST
	var sp = df.gnawer
	df.gnawer = null
	sp.shoo(Defs.GNAW_KNOCK)
	df._pop = 0.6
	_add_fx("ring", df.world, Color("#ff7a2a"), 50.0)
	_add_fx("text", df.world, Color("#ffb27a"), 100.0, "Shoo! −%d" % roundi(Defs.GNAW_SHOO_COST))
	AudioDirector.play_sfx("tap", -4.0)
	_flame_bar.flash()
	_update_hud()
	return true


## Prep: cobble a gate on a bare fork, or flip one for free. In a wave: flip
## a gate if its flame has filled, then it cools down again.
func _tap_fork(i: int) -> bool:
	if i < 0 or phase == Phase.DONE:
		return false
	var L: Dictionary = board.links[i]
	if not L["gate"]:
		if phase != Phase.PREP or _gates_left <= 0:
			return false
		L["gate"] = true
		L["cross"] = true
		_gates_left -= 1
		AudioDirector.play_sfx("place", -4.0)
		_start_hint_refresh()
		return true
	if phase == Phase.FIGHT and L["cool"] > 0.0:
		AudioDirector.play_sfx("tap", -10.0)
		return true
	L["cross"] = not L["cross"]
	if phase == Phase.FIGHT:
		L["cool"] = Defs.GATE_COOLDOWN
	AudioDirector.play_sfx("tap", -4.0)
	return true


func _start_hint_refresh() -> void:
	_hint.text = _hint.text.split("   Tap a glowing fork")[0]
	if _gates_left > 0:
		_hint.text += "   Tap a glowing fork to cobble a gate (%d left)." % _gates_left


# ------------------------------------------------------------ HUD
func _build_hud() -> void:
	var tl := Control.new()   # top-left cluster: flame bar and rider badges
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.position = Vector2(20, 14)
	tl.scale = Vector2.ONE * HUD_SCALE
	add_child(tl)
	_flame_bar = FlameBar.new()
	tl.add_child(_flame_bar)
	for i in mini(Run.riders.size(), Defs.CARAVAN_SEATS):   # a badge per riding member
		var id: String = Run.riders[i]
		var bv := DrawProxy.new()
		bv.position = Vector2(308 + i * 46, 0)
		bv.size = Vector2(40, 40)
		bv.draw_fn = _draw_badge.bind(id)
		bv.tooltip_text = Defs.CARAVAN[id]["name"]
		tl.add_child(bv)
		_badges[id] = bv
		_badge_pulse[id] = 0.0
	_boss_bar = BossBar.new()
	add_child(_boss_bar)

	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", -6)
	_night_label = Label.new()
	_night_label.add_theme_font_override("font", Style.display_font())
	_night_label.add_theme_font_size_override("font_size", 40)
	_night_label.add_theme_color_override("font_color", Style.ACCENT)
	_night_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_night_label)
	_wave_label = Label.new()
	_wave_label.add_theme_color_override("font_color", Style.MUTE)
	_wave_label.add_theme_font_size_override("font_size", 22)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_wave_label)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 8
	add_child(top)

	var right := HBoxContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.offset_right = -16
	right.offset_top = 14
	right.add_theme_constant_override("separation", 10)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var purse := EssenceTracker.new()
	purse.run_purse = true
	right.add_child(purse)
	var oaths := _small_button("Oaths", func(): oaths_requested.emit())
	oaths.custom_minimum_size.x = 96
	right.add_child(oaths)
	_speed_btn = _small_button("1×", _toggle_speed)
	right.add_child(_speed_btn)
	right.add_child(_small_button("II", _toggle_pause))
	add_child(right)
	right.scale = Vector2.ONE * HUD_SCALE   # grow from the top-right corner
	var pin := func(): right.pivot_offset = Vector2(right.size.x, 0)
	right.resized.connect(pin)
	pin.call_deferred()

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)

	_tray = HBoxContainer.new()
	_tray.add_theme_constant_override("separation", 12)
	_tray.alignment = BoxContainer.ALIGNMENT_CENTER
	_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(16, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(gap)
	_roll_btn = Button.new()
	_roll_btn.custom_minimum_size = Vector2(176, 74)
	_roll_btn.pressed.connect(reroll)
	_roll_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	_tray.add_child(_roll_btn)
	_parts_view = DrawProxy.new()
	_parts_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parts_view.position = Vector2(0, -30)
	_parts_view.size = Vector2(150, 26)
	_parts_view.draw_fn = _draw_parts
	_parts_view.tooltip_text = "Spare parts"
	_roll_btn.add_child(_parts_view)
	_choose_btn = Button.new()   # Oath of the Sixth Face
	_choose_btn.text = "Choose"
	_choose_btn.custom_minimum_size = Vector2(150, 74)
	_choose_btn.pressed.connect(_open_choose)
	_choose_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	_choose_btn.visible = false
	_tray.add_child(_choose_btn)
	var fight_gap := Control.new()   # keeps Fight! clear of the dice and Reroll, against mis-taps
	fight_gap.custom_minimum_size = Vector2(48, 0)
	fight_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(fight_gap)
	_fight_btn = Button.new()
	_fight_btn.text = "Fight!"
	_fight_btn.custom_minimum_size = Vector2(176, 74)
	_fight_btn.pressed.connect(begin_wave)
	_fight_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	_tray.add_child(_fight_btn)
	for b in [_roll_btn, _choose_btn, _fight_btn]:
		b.add_theme_font_size_override("font_size", 27)
	add_child(_tray)

	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_override("font", Style.display_font())
	_banner.add_theme_font_size_override("font_size", 60)
	_banner.add_theme_color_override("font_color", Style.ACCENT)
	_banner.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_banner.add_theme_constant_override("shadow_outline_size", 10)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	add_child(_banner)

	_ghost = DrawProxy.new()
	_ghost.draw_fn = _draw_ghost
	_ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ghost)


func _small_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(60, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _draw_ghost(ci: CanvasItem) -> void:
	if _drag_die:
		DieView.draw_die(ci, _drag_pos - ci.get_global_transform().origin, 80.0, _drag_die.faces, _drag_die.side, true, false, 0.0)


func _update_hud() -> void:
	_flame_bar.set_value(Run.flame, Run.max_flame)
	for id in _badges:
		_badges[id].queue_redraw()
	var stop_name: String = Defs.STOPS[Run.current_stop()]["name"]
	_night_label.text = "Leg %d · Night %d/%d" % [Defs.leg_of(Run.night) + 1, Run.night + 1, Defs.NIGHTS]
	_wave_label.text = "%s  ·  Wave %d/%d" % [stop_name, mini(wave + 1, Defs.WAVES_PER_NIGHT), Defs.WAVES_PER_NIGHT]
	if ambush and mist_mother:
		_wave_label.text = "Weeping Mist  ·  Wave %d/2" % mini(wave + 1, 2)
	elif ambush:
		_wave_label.text = "Fog Camp  ·  Ambush"
	elif mod != "":
		_wave_label.text += "  ·  " + Defs.WAVE_MODS[mod]["name"]
	if Run.shrine_curse:
		_wave_label.text += "  ·  Shrine's Wrath"
	if Run.coach_haunt and not ambush:
		_wave_label.text += "  ·  Lost Passengers"
	if Run.scarecrow_walks and not ambush and wave == Defs.WAVES_PER_NIGHT - 1:
		_wave_label.text += "  ·  The Scarecrow Walks"
	if Run.field_burned and not ambush:
		_wave_label.text += "  ·  The Field Burns"
	if Run.char_burned and not ambush:
		_wave_label.text += "  ·  Burned Hands"
	if Run.woods_wisp and not ambush:
		_wave_label.text += "  ·  Bottled Light"
	if Run.fog_lamp and not ambush and wave == Defs.WAVES_PER_NIGHT - 1:
		_wave_label.text += "  ·  Lamplight"
	if Run.ferry_soaked and not ambush and wave < 2:
		_wave_label.text += "  ·  Soaked Dice"
	if Run.ferry_blessed and not ambush:
		_wave_label.text += "  ·  Ferryman's Blessing"
	var prep := phase == Phase.PREP
	_roll_btn.text = "Roll (∞)" if _gambling() else "Roll (%d)" % _rerolls
	_roll_btn.disabled = not prep or (_rerolls <= 0 and not _gambling())
	_fight_btn.disabled = not prep
	_roll_btn.visible = prep
	_parts_view.visible = prep and Run.has_rider("tinker")
	_parts_view.queue_redraw()
	_choose_btn.visible = prep and Run.has_oath("sixth_face")
	_choose_btn.disabled = _sixth_used or _selected == null or _selected.placed or _selected.is_rolling()
	_fight_btn.visible = prep


func _show_banner(text: String) -> void:
	_banner.text = text
	var t := create_tween()
	t.tween_property(_banner, "modulate:a", 1.0, 0.25)
	t.tween_interval(1.0)
	t.tween_property(_banner, "modulate:a", 0.0, 0.5)


func _toggle_speed() -> void:
	Engine.time_scale = 2.0 if Engine.time_scale < 1.5 else 1.0
	_speed_btn.text = "2×" if Engine.time_scale > 1.5 else "1×"


func _toggle_pause() -> void:
	if phase == Phase.DONE:
		return
	if _pause_card and _pause_card.has_meta("sub"):
		_show_pause_menu()   # Esc in Options goes back to the pause menu
		return
	if _pause_card:
		_close_pause()
		return
	get_tree().paused = true
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.55)
	_dim.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_dim)
	_layout()
	_show_pause_menu()


## Pause menu: Back, Options, Abandon Run, Save and Quit.
func _show_pause_menu() -> void:
	var box := _pause_panel("Paused")
	for item in [["Back", _close_pause], ["Options", _show_pause_options],
			["Abandon Run", _abandon], ["Save and Quit", _save_quit]]:
		box.add_child(_pause_button(item[0], item[1]))
	(box.get_child(1) as Button).grab_focus()


## Same volume sliders as the main menu's Options.
func _show_pause_options() -> void:
	var box := _pause_panel("Options")
	_pause_card.set_meta("sub", true)
	box.add_child(VolumeSliders.build())
	var back := _pause_button("Back", _show_pause_menu)
	box.add_child(back)
	back.grab_focus()


## Dread: the last night's boss is on the field (Char's reach shrinks a little).
func dread() -> bool:
	if not final_wave:
		return false
	for sp in spirits:
		if sp.boss and not sp.dead:
			return true
	return false


## The Last Night: a red dark closing in from the edges and a blood moon
## risen over the camp, easing in over the first seconds of prep.
var _vignette: GradientTexture2D
func _draw_eclipse(ci: CanvasItem) -> void:
	if _eclipse_k <= 0.0:
		return
	var s := size
	var k := _eclipse_k * _eclipse_k * (3.0 - 2.0 * _eclipse_k)
	var t := Time.get_ticks_msec() / 1000.0
	if _vignette == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.25, 0.0, 0.02, 0.0))
		g.set_color(1, Color(0.1, 0.0, 0.01, 0.92))
		g.add_point(0.55, Color(0.3, 0.0, 0.03, 0.12))
		_vignette = GradientTexture2D.new()
		_vignette.gradient = g
		_vignette.fill = GradientTexture2D.FILL_RADIAL
		_vignette.fill_from = Vector2(0.5, 0.55)
		_vignette.fill_to = Vector2(1.05, 0.55)
	ci.draw_texture_rect(_vignette, Rect2(Vector2.ZERO, s), false, Color(1, 1, 1, k))
	ci.draw_rect(Rect2(Vector2.ZERO, s), Color(0.35, 0.0, 0.04, 0.10 * k + 0.3 * _roar_t * _roar_t))
	# The blood moon, risen in the dark at the upper left.
	var r := 46.0
	var c := Vector2(s.x * 0.1 + r, 150.0 + r + (1.0 - k) * 90.0)
	var glow := Spirit._glow_tex()
	var gr := r * (3.4 + 0.15 * sin(t * 0.8))
	ci.draw_texture_rect(glow, Rect2(c - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, Color(0.75, 0.06, 0.04, 0.55 * k))
	ci.draw_circle(c, r, Color(0.42, 0.05, 0.04, k))
	ci.draw_circle(c + Vector2(-r * 0.12, -r * 0.1), r * 0.86, Color(0.58, 0.1, 0.06, k))
	for m in [[Vector2(-0.3, -0.25), 0.22], [Vector2(0.28, 0.1), 0.16], [Vector2(-0.05, 0.38), 0.12], [Vector2(0.35, -0.38), 0.09]]:
		ci.draw_circle(c + m[0] * r, r * m[1], Color(0.33, 0.04, 0.03, 0.8 * k))
	ci.draw_arc(c, r, -2.4, -0.6, 32, Color(1.0, 0.45, 0.3, 0.5 * k), 2.5, true)   # a lit rim
	ci.draw_circle(c, r * 1.02, Color(0.1, 0.0, 0.0, 0.25 * k), false, 3.0)


## The last boss's name fills the screen as he arrives, then fades.
func _show_title(full: String) -> void:
	if _title:
		_title.queue_free()
	var parts := full.split(", ", false, 1)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -6)
	for i in parts.size():
		var l := Label.new()
		l.text = parts[i].to_upper() if i == 0 else parts[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", Style.display_font())
		l.add_theme_font_size_override("font_size", 104 if i == 0 else 44)
		l.add_theme_color_override("font_color", Color("#ffd9c9") if i == 0 else Color("#e8b0a0"))
		l.add_theme_color_override("font_outline_color", Color(0.25, 0.0, 0.03))
		l.add_theme_constant_override("outline_size", 14 if i == 0 else 8)
		l.add_theme_color_override("font_shadow_color", Color(0.8, 0.05, 0.08, 0.6))
		l.add_theme_constant_override("shadow_outline_size", 28)
		box.add_child(l)
	box.modulate.a = 0.0
	box.scale = Vector2.ONE * 1.08
	add_child(box)
	box.reset_size()
	box.position = (size - box.size) / 2.0 + Vector2(0, -40)
	box.pivot_offset = box.size / 2.0
	_title = box
	var tw := create_tween().set_parallel()
	tw.tween_property(box, "modulate:a", 1.0, 0.9).set_delay(0.4)
	tw.tween_property(box, "scale", Vector2.ONE, 3.2).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_property(box, "modulate:a", 0.0, 1.2).set_delay(1.4)
	tw.chain().tween_callback(box.queue_free)


## The boss briefing: shown in prep the first time a profile meets a boss (and
## every time in the Dev Corner), and again whenever the boss bar is tapped in prep.
func _maybe_brief() -> void:
	if not boss_wave or phase != Phase.PREP or Run.autoplay:
		return
	var id: String = Run.boss_for(Run.night)
	if Run.dev_mode or not Profile.seen_boss(id):
		_show_brief()


func _show_brief() -> void:
	_close_brief()
	var id: String = Run.boss_for(Run.night)
	var d: Dictionary = Defs.SPIRITS[id]
	var known := Profile.seen_boss(id)   # met before: portrait and full rules; else "?" and hints
	_brief_dim = ColorRect.new()
	_brief_dim.color = Color(0, 0, 0, 0.6)
	_brief_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_brief_dim)
	_brief_card = PanelContainer.new()
	_brief_card.set_meta("boss", id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	# Portrait: the boss himself, drawn live as in battle.
	var pic := Panel.new()   # a framed picture
	pic.custom_minimum_size = Vector2(190, 230)
	pic.clip_contents = true
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#110e17")
	frame.border_color = Style.LINE
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(10)
	pic.add_theme_stylebox_override("panel", frame)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if known:
		var holder := Node2D.new()
		var sp := Spirit.new()
		sp.setup_portrait(board, id)
		var r := 52.0
		var k: float = r / (15.0 * sp.size_k * board.view_scale)
		holder.scale = Vector2(k, k)
		holder.position = Vector2(95, 115 + 1.7 * r)
		holder.add_child(sp)
		pic.add_child(holder)
	else:   # not met yet: just a question mark
		var q := Label.new()
		q.text = "?"
		q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q.add_theme_font_override("font", Style.display_font())
		q.add_theme_font_size_override("font_size", 120)
		q.add_theme_color_override("font_color", Color(Style.ACCENT, 0.85))
		pic.add_child(q)
	row.add_child(pic)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var tag := Label.new()
	var title := "Final boss" if Defs.leg_of(Run.night) >= Defs.LEGS - 1 else "Boss"
	tag.text = title + ("" if known else "  ·  first meeting")
	tag.add_theme_font_size_override("font_size", 17)
	tag.add_theme_color_override("font_color", Style.MUTE)
	box.add_child(tag)
	var h := Label.new()
	h.text = d["name"]
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 42)
	h.add_theme_color_override("font_color", Style.ACCENT)
	box.add_child(h)
	var lines: Array = d.get("brief" if known else "hint", [d.get("blurb", "")]).duplicate()
	if final_wave:   # every final boss: Dread and Last Stand
		lines.append("The Last Night: while he lives, the guttering fire shrinks Char's reach a little. Brought below a quarter of his health, he roars and the other spirits surge forward." if known
			else "The Last Night: the fire gutters while he lives, and he won't fall quietly.")
	for line in lines:
		var l := Label.new()
		l.text = "•  " + line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(440, 0)
		l.add_theme_font_size_override("font_size", 21)
		l.add_theme_color_override("font_color", Style.FG)
		box.add_child(l)
	var hint := Label.new()
	hint.text = "Tap the boss bar during prep to read this again." if known \
		else "Face this boss once to learn more. Tap the boss bar during prep to read this again."
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Style.MUTE)
	box.add_child(hint)
	var ok := Button.new()
	ok.text = "Got it"
	ok.custom_minimum_size = Vector2(180, 56)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.pressed.connect(_close_brief)
	box.add_child(ok)
	row.add_child(box)
	_brief_card.add_child(row)
	add_child(_brief_card)
	ok.grab_focus.call_deferred()
	_layout.call_deferred()


func _close_brief() -> void:
	if _brief_card == null:
		return
	_brief_card.queue_free()
	_brief_dim.queue_free()
	_brief_card = null
	_brief_dim = null


## Replaces whatever pause card is showing with a fresh one; returns its column.
func _pause_panel(heading: String) -> VBoxContainer:
	if _pause_card:
		_pause_card.queue_free()
	_pause_card = PanelContainer.new()
	_pause_card.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_card.custom_minimum_size = Vector2(520, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	var h := Label.new()
	h.text = heading
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_override("font", Style.display_font())
	h.add_theme_font_size_override("font_size", 52)
	h.add_theme_color_override("font_color", Style.ACCENT)
	box.add_child(h)
	_pause_card.add_child(box)
	add_child(_pause_card)
	_layout.call_deferred()
	return box


func _pause_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 60)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(cb)
	return b


func _close_pause() -> void:
	get_tree().paused = false
	if _pause_card:
		_pause_card.queue_free()
		_dim.queue_free()
		_pause_card = null


func _abandon() -> void:
	_close_pause()
	phase = Phase.DONE
	abandoned.emit()


func _save_quit() -> void:
	_close_pause()
	phase = Phase.DONE
	save_and_quit.emit()


## Terry, the Tinker: a cog, one pip per part toward the next reroll, and
## "+N" for rerolls already built for next wave. Pulses on a new part.
func _draw_parts(ci: Control) -> void:
	var ready := Run.spare_parts / Run.tinker_parts()
	var rem := Run.spare_parts % Run.tinker_parts()
	var col := Color("#d9cbb8")
	var cy := 13.0
	var x0 := ci.size.x / 2 - 22.0 - Run.tinker_parts() * 9.0
	Icons.draw(ci, "tinker", Vector2(x0, cy), 22.0 * (1.0 + 0.25 * _parts_pulse), Style.ACCENT if ready > 0 else col)
	for i in Run.tinker_parts():
		var p := Vector2(x0 + 22.0 + i * 18.0, cy)
		ci.draw_circle(p, 6.0, Color(0, 0, 0, 0.45))
		if i < rem:
			ci.draw_circle(p, 4.5 + (1.5 * _parts_pulse if i == rem - 1 else 0.0), col)
	if ready > 0:
		ci.draw_string(Style.BODY_FONT, Vector2(x0 + 14.0 + Run.tinker_parts() * 18.0, cy + 6.0), "+%d roll" % ready, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Style.ACCENT)


## A riding member's badge: their icon on a warm disc. It rings when their
## ability fires; Hella's dims once her scare is spent, and Leopold's fills
## like a clock toward the lamp's next volley.
func _draw_badge(ci: CanvasItem, id: String) -> void:
	var c := Vector2(20, 18)
	var p: float = _badge_pulse.get(id, 0.0)
	var on := not (id == "hound" and _hella_left <= 0) and not (id == "priest" and Run.rites_used)
	ci.draw_circle(c + Vector2(0, 2), 19.0, Color(0, 0, 0, 0.35))
	ci.draw_circle(c, 18.0, Color("#3a2418"))
	ci.draw_circle(c + Vector2(-2, -3), 13.0, Color("#5a3820", 0.8))
	if id == "lamplighter" and _lamp != null and fighting:
		var f: float = _lamp.progress()
		ci.draw_arc(c, 15.0, -PI / 2, -PI / 2 + TAU * f, 32, Color("#fff2c8", 0.55), 3.0, true)
	ci.draw_arc(c, 18.0, 0, TAU, 40, Style.ACCENT.lerp(Color.WHITE, p * 0.6) if on else Color(0.4, 0.34, 0.3), 2.0, true)
	if p > 0.0:
		ci.draw_arc(c, 18.0 + 12.0 * (1.0 - p), 0, TAU, 40, Color("#ffd58f", p), 2.0, true)
	var col: Color = Color("#ffe3b0").lerp(Color.WHITE, p) if on else Color(0.55, 0.5, 0.45, 0.6)
	Icons.draw(ci, Defs.CARAVAN[id]["icon"], c, 24.0 * (1.0 + 0.15 * sin(PI * p)), col)


## A riding member's figure hops and glows (their ability just fired).
func member_react(id: String) -> void:
	if _figures.has(id):
		_figures[id].react()
	if Run.cheered(id) and id != "flier":   # Fezziwig cheers them on
		member_react("flier")
	if _badges.has(id):
		_badge_pulse[id] = 1.0
