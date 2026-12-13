extends Control
## Runs one game from Play to the end screen:
##   map (choose camp) -> night battle (3 waves) -> dawn (rest) -> map ...
##   -> after night 3, or if the flame goes out: end screen (Play again / Main Menu).

const Defs := preload("res://scripts/game/defs.gd")
const NightSky := preload("res://scripts/title/night_sky.gd")
const MapScreen := preload("res://scripts/game/screens/map_screen.gd")
const Battle := preload("res://scripts/game/battle/battle.gd")
const DawnScreen := preload("res://scripts/game/screens/dawn_screen.gd")
const EndScreen := preload("res://scripts/game/screens/end_screen.gd")
const LoadoutScreen := preload("res://scripts/game/screens/loadout_screen.gd")
const OathsMenu := preload("res://scripts/ui/oaths_menu.gd")
const FogEvent := preload("res://scripts/game/events/fog_event.gd")
const ShrineEvent := preload("res://scripts/game/events/shrine_event.gd")
const CoachEvent := preload("res://scripts/game/events/coach_event.gd")
const WagonEvent := preload("res://scripts/game/events/wagon_event.gd")
const WidowEvent := preload("res://scripts/game/events/widow_event.gd")
const FerryEvent := preload("res://scripts/game/events/ferry_event.gd")
const WoodsEvent := preload("res://scripts/game/events/woods_event.gd")
const MineEvent := preload("res://scripts/game/events/mine_event.gd")
const WeepEvent := preload("res://scripts/game/events/weep_event.gd")
const ScarecrowEvent := preload("res://scripts/game/events/scarecrow_event.gd")
## Friendly events by id (Defs.FRIENDLY_LIVE says which can show up).
const FRIENDLY := {
	"fonts": preload("res://scripts/game/events/fonts_event.gd"),
	"keeper": preload("res://scripts/game/events/keeper_event.gd"),
}
## Merchants by id (not road events: see _merchant_or_loadout).
const MERCHANTS := {
	"merchant": preload("res://scripts/game/events/merchant_event.gd"),
}
const RiderScreen := preload("res://scripts/game/screens/rider_screen.gd")
const KitScreen := preload("res://scripts/game/screens/kit_screen.gd")
const TravelScreen := preload("res://scripts/game/screens/travel_screen.gd")

const TITLE_SCENE := "res://scenes/title_screen.tscn"

var _screen: Control
var _fade := ColorRect.new()
var _sky: Control
var _ambush := false   ## Fog Cloud: fight a Mist Wisp ambush before the night
var _mist := false     ## A Weeping in the Mist: fight Moira (two waves) before the night


func _ready() -> void:
	# Clicks on the battle board must reach Battle._unhandled_input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky = NightSky.new()
	add_child(_sky)
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	AudioDirector.set_swells_enabled(false)
	AudioDirector.start_fire(0.5)
	AudioDirector.start_crickets(1.0)
	AudioDirector.start_music(1.0)
	var dev: Dictionary = Run.dev_setup
	Run.dev_setup = {}
	Run.dev_mode = not dev.is_empty()
	if Run.dev_mode:   # Dev Corner: straight into the chosen night and wave
		Run.resume = false
		Run.new_run()
		Run.apply_dev(dev)
		if dev.get("event", "") == "weep":   # test Moira's event straight away
			var we = WeepEvent.new()
			we.done.connect(func(ambush: bool):
				_ambush = ambush
				_mist = ambush and we.mist_fight
				_start_battle(0))
			_show(we)
			return
		_start_battle(int(dev["wave"]))
		return
	var fresh := not (Run.resume and Run.load_run())
	if fresh:
		Profile.bank_purse()   # an unfinished run's Essence, if a new run replaces it
		Run.clear_save()
		Run.new_run()
	Run.resume = false
	var kits: Array = Run.kit_offer() if fresh and not Run.autoplay else []
	if not kits.is_empty():
		var k := KitScreen.new()
		k.offer = kits
		k.done.connect(_after_kit)
		k.back.connect(_abandon)
		_show(k, false)
	else:
		_after_kit(false)


## After the kit pick (or none): who rides along, then the map.
func _after_kit(fade := true) -> void:
	if not Run.riders_picked and not Profile.members.is_empty() and not Run.autoplay:
		var r := RiderScreen.new()
		r.done.connect(func(): _show(_make_map()))
		r.back.connect(_abandon)
		_show(r, fade)
	else:
		Run.riders_picked = true
		_show(_make_map(), fade)


func _show(screen: Control, fade := true) -> void:
	# Battles swap the backdrop, so they dip through black. Every other screen
	# crossfades over the night sky: the old one dims out, the new one fades in.
	var dip := fade and (screen is Battle or _screen is Battle or _screen == null)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP   # no clicks mid-transition
	if dip:
		var t := create_tween()
		t.tween_property(_fade, "color:a", 1.0, 0.35)
		await t.finished
	elif fade:
		var t := create_tween()
		t.tween_property(_screen, "modulate:a", 0.0, 0.22)
		await t.finished
	if _screen:
		_screen.queue_free()
	_screen = screen
	add_child(screen)
	move_child(_fade, -1)
	_sky.visible = not (screen is Battle)
	_sky.dawn = screen is DawnScreen and screen.get("mist") != true
	var t2 := create_tween()
	if fade and not dip:
		screen.modulate.a = 0.0
		t2.tween_property(screen, "modulate:a", 1.0, 0.32).set_ease(Tween.EASE_OUT)
	else:
		t2.tween_property(_fade, "color:a", 0.0, 0.45)
	t2.finished.connect(func(): _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE)


func _make_map() -> Control:
	Run.checkpoint()
	var m := MapScreen.new()
	m.stop_chosen.connect(_on_stop_chosen)
	m.save_and_quit.connect(_save_and_quit)
	m.oaths_requested.connect(show_oaths)
	return m


func _on_stop_chosen(id: String) -> void:
	Run.chosen_stops.append(id)
	Profile.add_stat("routes_chosen")
	Run.layout_seed = Run.rng.randi()   # tonight's map, known before the loadout
	_ambush = false
	_mist = false
	Run.mist_hurry = false
	Run.shrine_curse = false
	Run.coach_haunt = false
	Run.char_burned = false
	Run.woods_wisp = false
	Run.scarecrow_walks = false
	Run.field_burned = false
	Run.fog_tracks = false
	Run.fog_lamp = false
	Run.ferry_soaked = false
	Run.ferry_blessed = false
	Run.keeper_rerolls = 0
	Run.keeper_first_rerolls = 0
	# Road events from night 2 on: one roll for whether an event happens (more
	# likely after quiet nights), then one picked from the shared pool or this
	# stop's pair pool (Defs.EVENT_SHARED_SHARE; once-per-run events drop out once seen).
	var events := []
	var stop: Dictionary = Defs.STOPS[Run.current_stop()]
	var chance: float = stop.get("event_chance", Defs.EVENT_CHANCE) + Defs.EVENT_PITY * Run.quiet_nights   # Old Road: Well Travelled
	if Run.night > 0 and Run.rng.randf() < chance:
		var ids: Array = Defs.EVENT_POOLS[stop.pool]
		if Run.rng.randf() < stop.get("wild", 0.0):   # Old Road: every pair pool at once
			ids = []
			for pool in Defs.EVENT_POOLS.values():
				for e in pool:
					if not e in ids:
						ids.append(e)
		var shared := Defs.EVENT_SHARED.filter(_can_happen)
		var pair := ids.filter(_can_happen)
		var use_shared := pair.is_empty() or not shared.is_empty() and Run.rng.randf() < Defs.EVENT_SHARED_SHARE
		events = (shared if use_shared else pair).map(_event_script)
	if Run.test_event != "" and Run.night > 0:   # testing: force events, one per night in turn
		var names := Run.test_event.split(",")
		var pick := names[(Run.night - 1) % names.size()]
		var forced = FRIENDLY.get(pick, MERCHANTS.get(pick, _event_by_name(pick)))
		if forced != null:
			events = [forced]
	if Run.night > 0:
		Run.quiet_nights = 0 if not events.is_empty() else Run.quiet_nights + 1
	Run.quiet_gift = stop.get("quiet_essence", 0) if events.is_empty() else 0   # Forest Edge: Magical Edge
	if events.is_empty():
		_travel(_merchant_or_loadout)
		return
	var fonts_w: float = stop.get("fonts_weight", 1.0)   # Forest Edge: Magical Edge
	var weights := events.map(func(e): return Defs.MIST_WEIGHT if e == WeepEvent else Defs.FOG_WEIGHT if e == FogEvent \
			else fonts_w if e == FRIENDLY["fonts"] or e == FRIENDLY["keeper"] else 1.0)
	var ev: Script = events[Run.rng.rand_weighted(PackedFloat32Array(weights))]
	_travel(func(): _show(_make_event(ev)))


## A road event, marked seen, wired to go on to the Merchant or the loadout
## when it's done (or first to the wreck a Fog Cloud's wheel tracks led to).
func _make_event(ev: Script) -> Control:
	if ev == ShrineEvent:
		Run.shrine_seen = true
	if ev == CoachEvent:
		Run.coach_seen = true
	if ev == WagonEvent:
		Run.wagon_seen = true
	if ev == WidowEvent:
		Run.widow_seen = true
	if ev == ScarecrowEvent:
		Run.scarecrow_seen = true
	if ev == FogEvent:
		Run.fog_seen = true
	if ev == WeepEvent:
		Run.moira_seen = true
	for fid in FRIENDLY:
		if ev == FRIENDLY[fid] and not fid in Run.friends_met:
			Run.friends_met.append(fid)
	var e = ev.new()
	e.done.connect(func(ambush: bool):
		_ambush = ambush
		_mist = ambush and e.get("mist_fight") == true
		var wreck: String = str(e.get("wreck")) if e.get("wreck") != null else ""
		if wreck != "":
			_show(_make_event(_event_by_name(wreck)))
		else:
			_merchant_or_loadout())
	return e


## "Traveling...": a tip on the road (once a night, right after the stop is
## picked), then on to what comes next.
func _travel(then: Callable) -> void:
	var t := TravelScreen.new()
	t.done.connect(then)
	_show(t)


## The Merchant, after any road event: always right after night 6, and maybe
## (MERCHANT_SECOND_CHANCE, rolled then) once more, smaller, on a later night.
func _merchant_or_loadout() -> void:
	var second := Run.night == Run.merchant_again
	if Run.night != Defs.MERCHANT_NIGHT and not second or Run.test_event != "":   # tests force him with --event=merchant
		_to_loadout()
		return
	if not second and Run.rng.randf() < Defs.MERCHANT_SECOND_CHANCE:
		Run.merchant_again = Run.rng.randi_range(Defs.MERCHANT_NIGHT + 1, Defs.NIGHTS - 1)
	var m = MERCHANTS["merchant"].new()
	m.second = second
	m.done.connect(func(ambush: bool):
		_ambush = _ambush or ambush
		_to_loadout())
	_show(m)


## Testing (--event=<name>): the road event script for a short name.
## The Forge Widow needs two plain dice of different kinds, and a bag that
## still fills tonight's slots once two dice become one.
func _can_fuse() -> bool:
	var kinds := Run.bag_kinds().filter(Run.fusable)
	return kinds.size() >= 2 and Run.pool.size() > Defs.dice_slots(Run.night)


## Whether road event `e` (an id from Defs.EVENT_SHARED / EVENT_POOLS) can
## happen tonight: once-per-run ones not yet seen, and their own conditions.
func _can_happen(e: String) -> bool:
	match e:
		"shrine": return not Run.shrine_seen
		"coach": return not Run.coach_seen
		"wagon": return not Run.wagon_seen
		"scarecrow": return not Run.scarecrow_seen
		"widow": return not Run.widow_seen and _can_fuse()   # fusing leaves one die fewer: keep enough for tonight's slots
		# Moira's event: legs 2-3, not a boss night (nor the final night), once a run, only after the Fog Cloud.
		"weep": return Run.fog_seen and not Run.moira_seen and Defs.leg_of(Run.night) >= 1 \
				and not Defs.ends_leg(Run.night) and Run.night < Defs.NIGHTS - 1
	if FRIENDLY.has(e):
		return e in Defs.FRIENDLY_LIVE and not e in Run.friends_met
	return true


func _event_script(e: String) -> Script:
	return FRIENDLY.get(e, _event_by_name(e))


func _event_by_name(n: String):
	return {"fog": FogEvent, "shrine": ShrineEvent, "coach": CoachEvent, "ferry": FerryEvent,
		"woods": WoodsEvent, "mine": MineEvent, "weep": WeepEvent, "wagon": WagonEvent, "widow": WidowEvent,
		"scarecrow": ScarecrowEvent}.get(n)


func _to_loadout() -> void:
	var l := LoadoutScreen.new()
	l.confirmed.connect(_start_battle)
	l.oaths_requested.connect(show_oaths)
	_show(l)


## Opens the Oaths menu over whatever is showing.
func show_oaths() -> void:
	add_child(OathsMenu.new())


func _start_battle(first_wave := 0) -> void:
	var b := Battle.new()
	b.wave = first_wave
	b.ambush = _ambush
	b.mist_mother = _mist
	b.night_over.connect(_on_ambush_over if _ambush else _on_night_over)
	b.save_and_quit.connect(_save_and_quit)
	b.abandoned.connect(_abandon)
	b.oaths_requested.connect(show_oaths)
	_show(b)


func _on_night_over(survived: bool) -> void:
	if not survived:
		_end(false)
		return
	Run.night_flames.append(roundi(Run.flame))
	if Run.night + 1 >= Defs.NIGHTS:
		_end(true)
		return
	Run.walk_long_road()
	Run.heal(Run.dawn_heal())
	if Defs.ends_leg(Run.night):   # leg done: +1 slot from next night, a die to fill it, and a big heal
		Run.pool.append(Defs.LEG_REWARD_DIE)
		Run.heal(Defs.BOSS_DAWN_HEAL)
	var before := Run.flame
	Run.heal(Run.cook_heal())
	Run.cook_healed = Run.flame - before
	before = Run.flame
	if Run.bond("hearth"):   # Hearth bond
		Run.heal(Defs.BOND_HEARTH)
	Run.hearth_healed = Run.flame - before
	var d := DawnScreen.new()
	d.continued.connect(_on_dawn_done)
	_show(d)


## The Fog Cloud ambush is over: heal, then the real night starts (same loadout).
func _on_ambush_over(survived: bool) -> void:
	_ambush = false
	if not survived:
		_end(false)
		return
	if _mist:   # Moira banished: a heal, then her gifts of the mist
		_mist = false
		Profile.add_stat("moira_banished")
		Run.heal(Defs.MIST_HEAL)
		var d := DawnScreen.new()
		d.mist = true
		d.continued.connect(_start_battle)
		_show(d)
		return
	Profile.add_essence(Defs.fog_call_essence(Run.night))   # Call into the Fog: the ambush pays
	_start_battle()


func _on_dawn_done() -> void:
	Run.night += 1
	_show(_make_map())


func _save_and_quit() -> void:
	Run.save_run()
	_to_title()


func _abandon() -> void:
	Profile.bank_purse()
	Run.clear_save()
	_to_title()


func _end(won: bool) -> void:
	Run.clear_save()
	Profile.record_run(won)
	var e := EndScreen.new()
	e.won = won
	e.banked = Profile.bank_purse()
	e.play_again.connect(func():
		Run.new_run()
		Run.clear_save()
		var kits: Array = Run.kit_offer()
		if kits.is_empty():
			_show(_make_map())
		else:
			var k := KitScreen.new()
			k.offer = kits
			k.done.connect(func(): _show(_make_map()))
			k.back.connect(_abandon)
			_show(k))
	e.main_menu.connect(_to_title)
	_show(e)
	if Run.autoplay:
		print("RESULT won=%s nights=%d flame=%d/%d banished=%d stops=%s" % [won, Run.nights_survived,
			roundi(Run.flame), roundi(Run.max_flame), Run.spirits_banished, Run.chosen_stops])
		if "--quit-at-end" in OS.get_cmdline_user_args():
			get_tree().quit()


func _to_title() -> void:
	Engine.time_scale = 1.0
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 0.4)
	await t.finished
	get_tree().change_scene_to_file(TITLE_SCENE)
