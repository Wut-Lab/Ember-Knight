extends Node
## The current run: which night it is, Char's flame, chosen stops,
## plus a few stats for the end screen. Autoloaded as `Run`.

const Defs := preload("res://scripts/game/defs.gd")

var night := 0                 ## 0-based; Defs.NIGHTS nights per run
var flame := Defs.MAX_FLAME
var max_flame := Defs.MAX_FLAME
var long_road := 0.0   ## max flame the Oath of the Long Road has added so far
var pool: Array = []           ## die kinds owned this run (Defs.DICE ids, repeats allowed)
var loadout: Array = []        ## die kinds in tonight's slots (Defs.LOADOUT_SIZE)
var forged: Array = []         ## Simon, the Smith: [die id, face index] forged "+" this run
var dice: Array = []           ## tonight's dice as face lists, built from the loadout
var oaths: Array = []          ## Defs.OATHS ids sworn this run
var stop_options: Array = []   ## per night: the stop_ids on offer
var chosen_stops: Array[String] = []
var spirits_banished := 0
var bonus_rerolls := 0         ## extra rerolls every wave (Ember Shrine)
var shrine_seen := false       ## the Ember Shrine shows up once per run
var gates := 1                ## gates Char can cobble tonight (Defs.GATES_FREE, +1 per traded slot)
var layout_seed := 0           ## tonight's battle map, rolled when the stop is chosen
var coach_seen := false        ## the Abandoned Stagecoach shows up once per run
var wagon_seen := false        ## the Burned Wagon shows up once per run
var widow_seen := false        ## the Forge Widow shows up once per run
var scarecrow_seen := false    ## so does the Crossroads Scarecrow
var quiet_nights := 0          ## nights in a row with no road event (each adds Defs.EVENT_PITY)
var fog_seen := false          ## the Fog Cloud has come this run (Moira's event needs it)
var moira_seen := false        ## A Weeping in the Mist shows up once per run
var friends_met: Array = []    ## friendly event ids met this run (each once per run)
var friend_flags: Dictionary = {}   ## whatever one friendly event leaves for its partner
## `-- --event=a,b`: from night 2, each night opens with the next of these road events (testing).
var test_event := ""
var mist_hurry := false        ## tonight every spirit is faster (hurried past Moira)
var woods_lost := false        ## lost in the woods (Lights in the Trees): no Oath pick at the next dawn
var ferry_soaked := false      ## tonight's dice are soaked (Ferryman: forded the river)
var ferry_blessed := false     ## tonight Char starts at Kindle level 1 (Ferryman's blessing)
var coach_haunt := false       ## tonight every wave has extra Wisps (Abandoned Stagecoach)
var char_burned := false       ## tonight Char deals less damage: he burned his hands (Burned Wagon)
var woods_wisp := false        ## tonight a bottled light takes the first hit on the fire (Lights in the Trees)
var fog_tracks := false        ## tonight: +1 gate (Fog Cloud: followed the wheel tracks)
var fog_lamp := false          ## tonight: an extra die slot in wave 3 (Fog Cloud: lit the lamp)
var keeper_rerolls := 0        ## tonight: extra rerolls every wave (rested with the Font-Keeper)
var keeper_first_rerolls := 0  ## tonight: extra rerolls on wave 1 (rested at the Fonts)
var shrine_curse := false      ## tonight's spirits are tougher (Ember Shrine)
var nights_survived := 0
var bosses: Array = []         ## boss id per leg (Defs.roll_bosses), rolled at the start of a run
var perks: Dictionary = {}       ## lull permanent rewards: id (or "hone_<kind>") -> times picked
var night_flames: Array = []   ## flame left at the end of each night cleared
var riders: Array = []         ## Defs.CARAVAN ids riding along this run
var mine_bonus := 0.0          ## Heart of the Mine: max flame gained from overflow this run
var dawn_rerolls: Array = []  ## Plentiful Dawn: row kinds ("die"/"oath") with a free reroll at the next dawn
var rites_used := false        ## Paolo, the Priest: Last Rites spent this run
var recap: Dictionary = {}     ## tonight's numbers for the dawn recap (set by Battle)
var hearth_healed := 0.0      ## flame the Hearth bond healed this dawn (for the dawn screen)
var cook_healed := 0.0        ## flame the Cook actually healed this dawn (for the dawn screen)
var spare_parts := 0           ## Terry, the Tinker: parts banked toward the next free reroll
var riders_picked := false     ## the seat pick has been made this run
var kit := ""                  ## Defs.KITS id picked at the start ("" = Default)
var merchant_again := -1      ## the night of the Merchant's second visit (-1: none booked)
var dust := {}                 ## Moth Dust: "<die id>~<n>" (its own bag slot) -> face indices dusted (a "+" each, max 2)
var charred := {}              ## Burned Wagon: "<die id>~<n>" (its own bag slot) -> the face index cracked to a Cinder face
var stitched := {}             ## Crossroads Scarecrow's coat: "<die id>~<n>" -> [[face index, new face], ...] (2 faces)
var fused := {}                ## Forge Widow: "<die id>~<n>" -> {"other": the second die's kind, "faces": its 6 faces}
var essence_earned := 0        ## Essence earned this run (History)
var best_wave := 0             ## most spirits banished in one wave this run (History)
var fell_to := ""              ## the last spirit kind to hurt the fire (History: what put it out)
var rng := RandomNumberGenerator.new()
## Dev Corner: a test setup waiting for the run screen ({night, wave, boss, dice, oaths}).
var dev_setup := {}
## This run came from the Dev Corner: nothing is saved and the profile is left alone.
var dev_mode := false
## `-- --autoplay`: the game plays itself (for previews and balance checks).
## `-- --autoplay --quit-at-end` also prints the result and quits.
var field_burned := false      ## burned the Crossroads Scarecrow: tonight +1 gate, and fewer Wisps every wave
var scarecrow_walks := false   ## took its coat: tonight's wave 3 brings the Crossroads Scarecrow
var quiet_gift := 0    ## Forest Edge: Essence paid at dawn tonight (no road event on the way)
var test_stop := ""   ## --stop=<id>: every night uses this map (testing)
var autoplay := "--autoplay" in OS.get_cmdline_user_args()
## `-- --autoplay --speed=6` runs battles faster (balance checks only).
var test_speed := 1.0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stop="):   # test: force every camp to this map
			test_stop = arg.trim_prefix("--stop=")
		if arg.begins_with("--event="):
			test_event = arg.trim_prefix("--event=")
		if arg.begins_with("--speed="):
			test_speed = maxf(1.0, arg.trim_prefix("--speed=").to_float())


func new_run() -> void:
	rng.randomize()
	Defs.dev_boss_at = Vector2i(-1, -1)
	night = 0
	rites_used = false
	dawn_rerolls = []
	mine_bonus = 0.0
	max_flame = Defs.MAX_FLAME
	long_road = 0.0
	flame = max_flame
	pool.clear()
	for i in Defs.STARTING_DICE:
		pool.append("ember")
	for arg in OS.get_cmdline_user_args():   # `-- --dice=a,b`: start with these dice instead (tests)
		if arg.begins_with("--dice="):
			pool.assign(arg.trim_prefix("--dice=").split(",", false))
	loadout = pool.duplicate()
	apply_loadout()
	oaths.clear()
	for arg in OS.get_cmdline_user_args():   # `-- --oaths=a,b`: start sworn to these (tests)
		if arg.begins_with("--oaths="):
			oaths.append_array(arg.trim_prefix("--oaths=").split(",", false))
			if "ash_queen" in oaths:   # tests: the Ash Queen's Oath brings its die
				pool.append(Defs.ASH_QUEEN_DIE)
	chosen_stops.clear()
	spirits_banished = 0
	nights_survived = 0
	night_flames.clear()
	bonus_rerolls = 0
	perks = {}
	bosses = Defs.roll_bosses(rng)
	riders.clear()
	riders_picked = false
	for arg in OS.get_cmdline_user_args():   # `-- --riders=a,b`: these members ride along (tests)
		if arg.begins_with("--riders="):
			riders.assign(arg.trim_prefix("--riders=").split(",", false))
			riders_picked = true
	spare_parts = 0
	kit = ""
	essence_earned = 0
	dust = {}
	charred = {}
	stitched = {}
	fused = {}
	merchant_again = -1
	best_wave = 0
	fell_to = ""
	forged = []
	gates = Defs.GATES_FREE
	shrine_seen = false
	shrine_curse = false
	coach_seen = false
	coach_haunt = false
	wagon_seen = false
	widow_seen = false
	scarecrow_seen = false
	quiet_nights = 0
	char_burned = false
	woods_wisp = false
	fog_tracks = false
	fog_lamp = false
	keeper_rerolls = 0
	keeper_first_rerolls = 0
	woods_lost = false
	fog_seen = false
	moira_seen = false
	friends_met = []
	friend_flags = {}
	mist_hurry = false
	stop_options.clear()
	for n in Defs.NIGHTS:
		stop_options.append(roll_stop_options())




## Builds tonight's dice from the loadout.
## Starting kits: swap the starter dice for a kit's ("" keeps the Default).
func apply_kit(id: String) -> void:
	if not Defs.KITS.has(id):
		return
	kit = id
	pool.assign(Defs.KITS[id]["dice"])
	loadout = pool.slice(0, Defs.LOADOUT_SIZE)
	apply_loadout()


## Up to Defs.KIT_CHOICES kits to offer at the start of a run (empty until
## Starting Kits is unlocked).
func kit_offer() -> Array:
	if not Profile.is_unlocked("starting_kits"):
		return []
	var ids := []
	for id in Defs.KITS:
		var k: Dictionary = Defs.KITS[id]
		if k.has("cost"):   # bought in the Caravan's Dice tab
			if id in Profile.kits:
				ids.append(id)
		elif k.get("unlock", "") == "" or Profile.is_unlocked(k["unlock"]):
			ids.append(id)
	for i in range(ids.size() - 1, 0, -1):   # shuffle with the run's rng
		var j := rng.randi_range(0, i)
		var t = ids[i]; ids[i] = ids[j]; ids[j] = t
	return ids.slice(0, Defs.KIT_CHOICES)


func apply_loadout() -> void:
	dice.clear()
	for id in loadout:
		dice.append(die_faces(id))
	_apply_forge()


## Simon, the Smith: one random face on one of the run's dice gets a "+"
## (two faces with Fezziwig). `forged` holds [die id, face index] pairs, flat.
## Picked once; a pick is redrawn only if its die leaves the loadout.
func _apply_forge() -> void:
	if not has_rider("smith"):
		return
	var want: int = Defs.FLIER_SMITH_FACES if cheered("smith") else 1
	var kept := []
	for i in range(0, forged.size() - 1, 2):
		if kept.size() < want * 2 and forged[i] in loadout and _forgeable(die_faces(forged[i])[int(forged[i + 1])]):
			kept.append_array([forged[i], int(forged[i + 1])])
	forged = kept
	if forged.size() < want * 2:
		var options := []
		for id in loadout:
			var faces: Array = die_faces(id)
			for j in faces.size():
				if _forgeable(faces[j]) and not [id, j] in options and not _is_forged(id, j):
					options.append([id, j])
		while forged.size() < want * 2 and not options.is_empty():
			forged.append_array(options.pop_at(rng.randi() % options.size()))
	for i in range(0, forged.size() - 1, 2):
		dice[loadout.find(forged[i])][int(forged[i + 1])] += "+"


func _is_forged(id: String, j: int) -> bool:
	for i in range(0, forged.size() - 1, 2):
		if forged[i] == id and int(forged[i + 1]) == j:
			return true
	return false


static func _forgeable(f: String) -> bool:
	return Defs.base_face(f) in Defs.SMITH_FACES and Defs.face_levels(f) < 3


## "Torch+ on an Ember Die" (two joined with "and" with Fezziwig), for the hint.
func forge_text() -> String:
	var parts := []
	for i in range(0, forged.size() - 1, 2):
		var f: String = die_faces(forged[i])[int(forged[i + 1])] + "+"
		var die: String = die_name(forged[i])
		parts.append("%s%s on %s %s" % [Defs.FACE_INFO[Defs.base_face(f)]["name"], "+".repeat(Defs.face_levels(f) - 1),
			"an" if die[0] in "AEIOU" else "a", die])
	return " and ".join(parts)


## Bag entries exactly matching id (a dusted die is its own entry).
func owned(id: String) -> int:
	return pool.count(id)


## Dice of this kind in the bag, dusted copies included (the 3-copy rule). A
## fused die counts for both kinds it was made from.
func copies(kind: String) -> int:
	return pool.filter(func(x): return die_base(x) == kind or fused.get(x, {}).get("other", "") == kind).size()


## A bag entry's die kind: "torch~2" (a dusted Torchbearer Die) -> "torch".
static func die_base(id: String) -> String:
	return id.get_slice("~", 0)


## A bag entry's faces: a Forge Widow fusion, a Burned Wagon crack and Moth
## Dust included.
func die_faces(id: String) -> Array:
	var faces: Array = Array(fused[id]["faces"] if fused.has(id) else Defs.DICE.get(die_base(id), {}).get("faces", [])).duplicate()
	for sf in stitched.get(id, []):
		faces[int(sf[0])] = sf[1]
	if charred.has(id):
		faces[int(charred[id])] = "cinder"
	for i in dust.get(id, []):
		faces[int(i)] += "+"
	return faces


## A bag entry's name: "Torchbearer Die+" once dusted, "++" twice;
## "Charred Torchbearer Die" from the Burned Wagon.
## "Blazing–Mason Die" from the Forge Widow (two lines on a bag card).
func die_name(id: String) -> String:
	var name: String = Defs.DICE[die_base(id)]["name"]
	if fused.has(id):
		name = "%s–%s" % [name.trim_suffix(" Die"), Defs.DICE[fused[id]["other"]]["name"]]
	return ("Charred " if charred.has(id) else "") + ("Stitched " if stitched.has(id) else "") + name + "+".repeat(dust.get(id, []).size())


## A bag entry changed from its kind (dusted or charred): it has its own slot,
## and the dice screen lists it under Modified Dice.
func is_modified(id: String) -> bool:
	return dust.has(id) or charred.has(id) or fused.has(id) or stitched.has(id)


## Can the Forge Widow weld this bag entry? Anything but a Charred or an
## already fused die (a Stitched or dusted die's faces go into the weld as
## they are, "+"s and all).
func fusable(id: String) -> bool:
	return not charred.has(id) and not fused.has(id)


## Unique bag entries, in the game's die order (dusted copies after their kind).
func bag_kinds() -> Array:
	var out := []
	for k in Defs.DICE.keys():
		for id in pool:
			if die_base(id) == k and not id in out:
				out.append(id)
	return out


## Moth Dust: one face of one bag die gains a "+". The die becomes its own
## entry (its own bag slot) if it wasn't already. Returns the entry's id.
func dust_face(id: String, face: int) -> String:
	var tag := id
	if not is_modified(id):
		tag = _new_tag(die_base(id))
		pool[pool.find(id)] = tag
		var li := loadout.find(id)
		for fi in range(0, forged.size() - 1, 2):   # the Smith's "+" stays on this copy
			if forged[fi] == id and li != -1:
				forged[fi] = tag
		if li != -1:
			loadout[li] = tag
	if not dust.has(tag):
		dust[tag] = []
	dust[tag].append(face)
	apply_loadout()
	return tag


## Burned Wagon: a new die of this kind with one face cracked to a Cinder
## face, added to the bag as its own entry. Returns the entry's id.
func add_charred(kind: String, face: int) -> String:
	var tag := _new_tag(kind)
	charred[tag] = face
	pool.append(tag)
	return tag


## Crossroads Scarecrow's coat: a new die of this kind with two faces
## stitched over (`faces`: [[index, face], ...]). Returns its id.
func add_stitched(kind: String, faces: Array) -> String:
	var tag := _new_tag(kind)
	stitched[tag] = faces
	pool.append(tag)
	return tag


## Forge Widow: plain dice `a` and `b` leave the bag and a fused die with these
## faces takes their place (its own entry, named for both). Returns its id.
func add_fused(a: String, b: String, faces: Array) -> String:
	for id in [a, b]:
		pool.erase(id)
		loadout.erase(id)
	var tag := _new_tag(a)
	for id in [a, b]:   # stitches and dust are in `faces` now
		stitched.erase(id)
		dust.erase(id)
	fused[tag] = {"other": b, "faces": faces}
	pool.append(tag)
	return tag


## An unused bag id for a modified copy of this kind: "torch~1", "torch~2", ...
func _new_tag(kind: String) -> String:
	var n := 1
	while ("%s~%d" % [kind, n]) in pool or dust.has("%s~%d" % [kind, n]) or charred.has("%s~%d" % [kind, n]) or fused.has("%s~%d" % [kind, n]) or stitched.has("%s~%d" % [kind, n]):
		n += 1
	return "%s~%d" % [kind, n]


func has_rider(id: String) -> bool:
	return id in riders


## Terry, the Tinker: parts per free reroll (fewer with Fezziwig).
func tinker_parts() -> int:
	return Defs.FLIER_TINKER_PARTS if cheered("tinker") else Defs.TINKER_PARTS


## Fezziwig, the Friendly Flier: true when he rides beside member `id`,
## whose ability he boosts (Defs.FLIER_*).
func cheered(id: String) -> bool:
	return has_rider("flier") and has_rider(id)


## Caravan bonds: tags shared by two riders (Defs.TAGS).
func bonds() -> Array:
	var out := []
	for t in Defs.TAGS:
		var n := 0
		for id in riders:
			if t in Defs.MEMBER_TAGS.get(id, []):
				n += 1
		if n >= 2:
			out.append(t)
	return out


func bond(tag: String) -> bool:
	return tag in bonds()


## Carson, the Cook: his own dawn heal, kept apart from dawn_heal() so it
## can be tuned (and boosted) on its own.
func cook_heal() -> float:
	return (Defs.FLIER_COOK_HEAL if cheered("cook") else Defs.COOK_HEAL) if has_rider("cook") else 0.0


## Every heal goes through here. Normally capped at max flame; with the Oath
## of the Heart of the Mine, half of what spills over raises max flame (up to
## MINE_MAX_BONUS over the run). Returns the flame actually gained.
var _heal_carry := 0.0   ## healed flame not yet counted toward the "flame_healed" stat

func heal(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var before := flame
	var over := flame + amount - max_flame
	if over > 0.0 and has_oath(Defs.MINE_OATH) and mine_bonus < Defs.MINE_MAX_BONUS:
		var grow := minf(over * Defs.MINE_OVERFLOW, Defs.MINE_MAX_BONUS - mine_bonus)
		mine_bonus += grow
		max_flame += grow
	flame = minf(max_flame, flame + amount)
	_heal_carry += flame - before   # toward the Mender's Die unlock
	if _heal_carry >= 1.0:
		Profile.add_stat("flame_healed", int(_heal_carry))
		_heal_carry -= int(_heal_carry)
	return flame - before


func has_oath(id: String) -> bool:
	return id in oaths


## Sum of one face_mods stat across all sworn Oaths (0 if none).
func face_mod(face: String, stat: String) -> float:
	var total := 0.0
	for id in oaths:
		var fm: Dictionary = Defs.OATHS.get(id, {}).get("face_mods", {})
		total += float(fm.get(face, {}).get(stat, 0.0))
	if Defs.HONE.has(face):   # lull reward: Hone
		total += float(Defs.HONE[face].get(stat, 0.0)) * int(perks.get("hone_" + face, 0))
	return total


## The boss of the leg this 0-based night is in.
func boss_for(n: int) -> String:
	var leg := Defs.leg_of(n)
	return bosses[leg] if leg < bosses.size() else Defs.BOSS_POOLS[0][0]


func perk(id: String) -> int:
	return int(perks.get(id, 0))


## Applies a lull's permanent reward ({"id", "kind"}).
func take_perk(o: Dictionary) -> void:
	var key: String = "hone_" + o["kind"] if o["id"] == "hone" else o["id"]
	perks[key] = perk(key) + 1
	match o["id"]:
		"steady_hand":
			bonus_rerolls += 1
		"deep_embers":
			max_flame += Defs.DEEP_EMBERS_FLAME
			heal(Defs.DEEP_EMBERS_FLAME)


## Flame healed by one Kindle die (Hearth-Bound adds to it).
## Flame for skipping a dawn offering.
func skip_flame() -> float:
	return Defs.PLENTY_SKIP_FLAME if has_oath("plentiful_dawn") else Defs.SKIP_FLAME


func kindle_heal() -> float:
	return (Defs.KINDLE_HEAL + (Defs.HEARTH_KINDLE_BONUS if has_oath("hearth_bound") else 0.0) + healthy_bonus()) * (1.0 + dedication("kindle"))


## Flame healed by one Pine Log.
func pine_heal() -> float:
	return (Defs.PINE_HEAL + healthy_bonus()) * (1.0 + dedication("pine"))


## Oath of Dedication: the bonus share for a base face (0 unless it is the
## face found on the most of tonight's dice; ties go to the earlier die).
func dedication(face: String) -> float:
	if not has_oath("dedication"):
		return 0.0
	var counts := {}
	var order := []
	for faces in dice:
		var seen := []
		for f in faces:
			var b := Defs.base_face(f)
			if b != "ashes" and not b in seen:
				seen.append(b)
				counts[b] = counts.get(b, 0) + 1
				if not b in order:
					order.append(b)
	var best := ""
	for b in order:
		if best == "" or counts[b] > counts[best]:
			best = b
	return Defs.DEDICATION_PER_DIE * counts[best] if best == face else 0.0


## Oath of Healthy Nights: +1 per two nights passed, between 1 and the cap.
func healthy_bonus() -> float:
	if not has_oath("healthy_nights"):
		return 0.0
	return clampf(floorf(night / 2.0), 1.0, Defs.HEALTHY_NIGHTS_MAX)


## Oath of the Long Road: max flame grows a little each dawn, up to its cap.
func walk_long_road() -> void:
	if has_oath("long_road") and long_road < Defs.LONG_ROAD_CAP:
		var g := minf(Defs.LONG_ROAD_GAIN, Defs.LONG_ROAD_CAP - long_road)
		long_road += g
		max_flame += g


## Flame healed at dawn (Hearth-Bound takes from it). Quiet Lakeside's Still
## Water comes on top of the cap.
func dawn_heal() -> float:
	return minf(Defs.DAWN_HEAL_MAX, Defs.DAWN_HEAL - (Defs.HEARTH_DAWN_PENALTY if has_oath("hearth_bound") else 0.0) \
		+ Defs.HEARTHSTONE_HEAL * perk("hearthstones") \
		+ (Defs.SIMPLICITY_DAWN * (Defs.leg_of(night) + 1) if has_oath("simplicity") else 0.0) \
		+ (Defs.CHAPEL_DAWN_HEAL if current_stop() == "chapel" else 0.0)) \
		+ Defs.STOPS.get(current_stop(), {}).get("dawn_heal", 0.0)


## 2-3 camps drawn at random from the pool of stops (Defs.STOPS).
func roll_stop_options() -> Array:
	var ids: Array = Defs.STOPS.keys().filter(func(id):
		var S: Dictionary = Defs.STOPS[id]
		return night >= int(S.get("min_night", 0)) and (not S.has("unlock") or Profile.is_unlocked(S["unlock"])))
	for i in range(ids.size() - 1, 0, -1):   # shuffle with the run's RNG
		var j := rng.randi_range(0, i)
		var t = ids[i]; ids[i] = ids[j]; ids[j] = t
	var n := mini(ids.size(), rng.randi_range(Defs.STOP_CHOICES_MIN, Defs.STOP_CHOICES_MAX))
	return ids.slice(0, n)


func current_stop() -> String:
	if test_stop != "":
		return test_stop
	return chosen_stops[night] if night < chosen_stops.size() else "road"


# ------------------------------------------------------------ saving
## A run is saved as it stood at the camp choice of the current night, so
## Save and Quit mid-battle resumes at that night's camp choice.
const SAVE_PATH := "user://run.save"
const SAVE_KEYS := ["night", "flame", "max_flame", "stop_options", "chosen_stops",
	"spirits_banished", "nights_survived"]
## Newer keys: older saves load without them.
const EXTRA_KEYS := ["bonus_rerolls", "shrine_seen", "coach_seen", "gates", "spare_parts", "forged", "rites_used", "mine_bonus", "dawn_rerolls", "kit", "essence_earned", "best_wave", "fog_seen", "moira_seen", "friends_met", "friend_flags", "long_road", "dust", "merchant_again", "charred", "stitched", "wagon_seen", "fused", "widow_seen", "scarecrow_seen", "quiet_nights"]

var resume := false   ## set by the menu's Continue; read by the run screen
var _checkpoint := {}


## Called when the camp choice for a night is shown.
func checkpoint() -> void:
	if dev_mode:
		return
	_checkpoint = {}
	for k in SAVE_KEYS:
		_checkpoint[k] = get(k).duplicate() if get(k) is Array else get(k)
	_checkpoint["pool"] = pool.duplicate()
	_checkpoint["loadout"] = loadout.duplicate()
	_checkpoint["oaths"] = oaths.duplicate()
	_checkpoint["perks"] = perks.duplicate()
	_checkpoint["bosses"] = bosses.duplicate()
	_checkpoint["night_flames"] = night_flames.duplicate()
	_checkpoint["riders"] = riders.duplicate()
	for k in EXTRA_KEYS:
		_checkpoint[k] = get(k).duplicate(true) if get(k) is Array or get(k) is Dictionary else get(k)
	_checkpoint["purse"] = Profile.purse   # replaying a night from the save can't earn its Essence twice
	# The RNG is saved too, so Save and Quit can't reroll anything (fog, ambush,
	# wave modifiers, spawns, dice). Strings: JSON would round 64-bit ints.
	_checkpoint["rng_seed"] = str(rng.seed)
	_checkpoint["rng_state"] = str(rng.state)


func save_run() -> void:
	if dev_mode:
		return
	if _checkpoint.is_empty():
		checkpoint()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_checkpoint))


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_run() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		return false
	for k in SAVE_KEYS:
		if not d.has(k):
			return false
	night = int(d["night"])
	flame = float(d["flame"])
	max_flame = float(d["max_flame"])
	stop_options = d["stop_options"]
	while stop_options.size() < Defs.NIGHTS:   # saves from shorter runs
		stop_options.append(roll_stop_options())
	chosen_stops.assign(d["chosen_stops"])
	spirits_banished = int(d["spirits_banished"])
	nights_survived = int(d["nights_survived"])
	dust = Dictionary(d.get("dust", {}))
	charred = Dictionary(d.get("charred", {}))
	stitched = Dictionary(d.get("stitched", {}))
	fused = Dictionary(d.get("fused", {}))
	merchant_again = int(d.get("merchant_again", -1))
	if d.has("purse"):
		Profile.purse = int(d["purse"])
	pool.clear()
	for id in d.get("pool", []):  # older saves have no pool: use the starter set
		if Defs.DICE.has(die_base(id)):
			pool.append(id)
	if pool.size() < Defs.LOADOUT_SIZE:
		pool.clear()
		for i in Defs.STARTING_DICE:
			pool.append("ember")
	loadout = Array(d.get("loadout", pool.slice(0, Defs.LOADOUT_SIZE)))
	apply_loadout()
	oaths = Array(d.get("oaths", []))
	night_flames = Array(d.get("night_flames", []))
	bonus_rerolls = int(d.get("bonus_rerolls", 0))
	perks = Dictionary(d.get("perks", {}))
	bosses = Array(d.get("bosses", []))
	riders = Array(d.get("riders", []))
	spare_parts = int(d.get("spare_parts", 0))
	forged = Array(d.get("forged", []))
	dawn_rerolls = Array(d.get("dawn_rerolls", []))
	kit = str(d.get("kit", ""))
	essence_earned = int(d.get("essence_earned", 0))
	best_wave = int(d.get("best_wave", 0))
	apply_loadout()   # again, now riders and the Smith's forge are known
	riders_picked = true
	shrine_seen = bool(d.get("shrine_seen", false))
	shrine_curse = false
	coach_seen = bool(d.get("coach_seen", false))
	wagon_seen = bool(d.get("wagon_seen", false))
	widow_seen = bool(d.get("widow_seen", false))
	scarecrow_seen = bool(d.get("scarecrow_seen", false))
	quiet_nights = int(d.get("quiet_nights", 0))
	fog_seen = bool(d.get("fog_seen", false))
	moira_seen = bool(d.get("moira_seen", false))
	friends_met = Array(d.get("friends_met", []))
	friend_flags = Dictionary(d.get("friend_flags", {}))
	mist_hurry = false
	coach_haunt = false
	char_burned = false
	woods_wisp = false
	fog_tracks = false
	fog_lamp = false
	keeper_rerolls = 0
	keeper_first_rerolls = 0
	if d.has("rng_seed") and d.has("rng_state"):
		rng.seed = int(d["rng_seed"])
		rng.state = int(d["rng_state"])
	if bosses.size() < Defs.LEGS:   # saves from before the boss pool
		bosses = Defs.roll_bosses(rng)
	checkpoint()
	return true


func clear_save() -> void:
	if dev_mode:
		return
	_checkpoint = {}
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


## Dev Corner: jump straight to a night with the chosen dice, oaths and boss.
func apply_dev(d: Dictionary) -> void:
	night = int(d["night"])
	nights_survived = night
	pool.assign(d["dice"])
	loadout = pool.duplicate()
	apply_loadout()
	oaths.assign(d["oaths"])
	riders_picked = true
	chosen_stops.clear()
	for n in night + 1:
		chosen_stops.append("road")
	layout_seed = rng.randi()
	var boss: String = d.get("boss", "")
	if boss != "":
		bosses[Defs.leg_of(night)] = boss
		Defs.dev_boss_at = Vector2i(night, int(d["wave"]))
