extends Node
## What the player keeps between runs: Essence, unlocks (Defs.UNLOCKS ids) and
## the stats that unlock them. Saved to disk whenever it changes. Autoloaded
## as `Profile`.

signal essence_changed(total: int, gained: int)
signal purse_changed(total: int, gained: int)   ## the run's Essence
signal unlocked(id: String)

const Defs := preload("res://scripts/game/defs.gd")
const SAVE_PATH := "user://profile.save"

var essence := 0
var purse := 0              ## Essence earned this run, not yet banked: spent at the merchant,
							## added to `essence` when the run ends (won, lost or abandoned)
var unlocks: Array = []      ## Defs.UNLOCKS ids earned
var fresh: Array = []        ## non-hidden unlocks earned since the last "Something New!" (not saved)
var stats := {}             ## stat name -> count, for unlock progress
var members: Array = []     ## Defs.CARAVAN ids hired
var riders: Array = []      ## last run's riders, offered again next run
var outfits: Array = []     ## Defs.OUTFITS ids bought
var dice_bought: Array = []   ## Defs.SHOP_DICE ids bought in the Caravan's Dice tab
var kits: Array = []        ## Defs.KITS ids bought in the Caravan's Dice tab
var outfit := "ember"       ## the one Char wears
var bosses_seen: Array = [] ## bosses whose briefing has been shown
var runs: Array = []        ## History: the last Defs.HISTORY_RUNS finished runs, newest first
var banished := {}          ## History: spirit kind -> times banished (the bestiary)
var fought := {}            ## History: boss id -> times met in battle
var bonds_seen: Array = []  ## Defs.TAGS whose bond has fired: their bonus shows on the cards


func _ready() -> void:
	_load()
	if purse > 0 and not Run.has_save():   # the app closed mid-run with no save: keep what it earned
		bank_purse()


## Essence earned during a run goes into the run's purse (bank_purse adds it
## to the pool when the run ends).
func add_essence(n: int) -> void:
	if n <= 0 or Run.dev_mode:   # Dev Corner runs earn nothing
		return
	purse += n
	Run.essence_earned += n
	_save()
	purse_changed.emit(purse, n)


## Spends n of the run's purse if there is enough; returns whether it did.
func spend_purse(n: int) -> bool:
	if purse < n:
		return false
	purse -= n
	_save()
	purse_changed.emit(purse, 0)
	return true


## The run is over: what's left in the purse joins the pool. Returns it.
func bank_purse() -> int:
	var n := purse
	purse = 0
	essence += n
	_save()
	if n > 0:
		essence_changed.emit(essence, n)
	return n


## Spends n Essence if there is enough; returns whether it did.
func spend_essence(n: int) -> bool:
	if essence < n:
		return false
	essence -= n
	_save()
	essence_changed.emit(essence, 0)
	return true


## Hires a caravan member if there is enough Essence; returns whether it did.
func hire(id: String) -> bool:
	if id in members or not Defs.CARAVAN.has(id):
		return false
	if Defs.CARAVAN[id].has("unlock") and not is_unlocked(Defs.CARAVAN[id]["unlock"]):
		return false
	if not spend_essence(int(Defs.CARAVAN[id]["cost"])):
		return false
	members.append(id)
	_save()
	return true


## Buys an outfit for Char if there is enough Essence; returns whether it did.
func buy_outfit(id: String) -> bool:
	if has_outfit(id) or not Defs.OUTFITS.has(id) or not Defs.outfit_open(id, unlocks):
		return false
	if not spend_essence(int(Defs.OUTFITS[id]["cost"])):
		return false
	outfits.append(id)
	_save()
	return true


## Buys a single die (Defs.SHOP_DICE) so it can turn up in the Dawn Offerings.
func buy_die(id: String) -> bool:
	if id in dice_bought or not Defs.SHOP_DICE.has(id):
		return false
	if not spend_essence(int(Defs.SHOP_DICE[id]["cost"])):
		return false
	dice_bought.append(id)
	var oath: String = Defs.SHOP_DICE[id].get("unlocks", "")   # some dice bring an Oath with them
	if oath != "" and not oath in unlocks:
		unlocks.append(oath)
	_save()
	return true


## Buys a starting kit (one with a "cost") once Starting Kits is unlocked.
func buy_kit(id: String) -> bool:
	if id in kits or not Defs.KITS.has(id) or not Defs.KITS[id].has("cost") or not is_unlocked("starting_kits"):
		return false
	if not spend_essence(int(Defs.KITS[id]["cost"])):
		return false
	kits.append(id)
	_save()
	return true


var _dev_seen: Array = []   ## bosses met in Dev Corner runs this session (never saved)


## A boss has been met (it appeared in a battle). Dev Corner meetings last
## only until the game closes.
func see_boss(id: String) -> void:
	if seen_boss(id):
		return
	if Run.dev_mode:
		_dev_seen.append(id)
		return
	bosses_seen.append(id)
	_save()


# ------------------------------------------------------------ history
## Recorded from the very first run; the History page itself unlocks (quietly)
## once a run is finished. Dev Corner runs leave it alone.
## Counts a banish; the first of each bestiary entry pays Essence, and so does
## filling a whole tab. Returns the Essence paid (0 nearly always).
func note_banished(kind: String) -> int:
	if Run.dev_mode:
		return 0
	var first := int(banished.get(kind, 0)) == 0
	banished[kind] = int(banished.get(kind, 0)) + 1   # saved with the next _save()
	var boss: bool = Defs.SPIRITS.get(kind, {}).get("boss", false)
	if not first or not (boss or Defs.BESTIARY.has(kind)):
		return 0
	var pay: int = Defs.FIRST_BOSS_ESSENCE if boss else Defs.FIRST_BANISH_ESSENCE
	var tab := "bosses_done" if boss else "enemies_done"
	if stat(tab) == 0 and bestiary_left(boss) == 0:
		stats[tab] = 1
		pay += Defs.BOSSES_DONE_ESSENCE if boss else Defs.ENEMIES_DONE_ESSENCE
	add_essence(pay)
	return pay


static func boss_ids() -> Array:
	var out := []
	for pool in Defs.BOSS_POOLS:
		out.append_array(pool)
	return out


## Bestiary entries (enemies or bosses) not yet banished.
func bestiary_left(bosses: bool) -> int:
	var n := 0
	for id in (boss_ids() if bosses else Defs.BESTIARY.keys()):
		if int(banished.get(id, 0)) == 0:
			n += 1
	return n


## 0 = none, 1 = bronze, 2 = silver, 3 = gold.
func bestiary_tier(id: String) -> int:
	var tiers: Array = Defs.BOSS_TIERS if Defs.SPIRITS.get(id, {}).get("boss", false) else Defs.BESTIARY_TIERS
	var t := 0
	for goal in tiers:
		if int(banished.get(id, 0)) >= goal:
			t += 1
	return t


func note_fought(id: String) -> void:
	if not Run.dev_mode:
		fought[id] = int(fought.get(id, 0)) + 1
		_save()


## Raises a "best" stat to v if v beats it.
func best(name: String, v: int) -> void:
	if not Run.dev_mode and v > stat(name):
		stats[name] = v


## A run just ended: keep it (newest first, Defs.HISTORY_RUNS at most) and
## add it to the lifetime totals.
var prev_best_nights := 0   ## the furthest night before the run just recorded (end screen)


func record_run(won: bool) -> void:
	prev_best_nights = stat("best_nights")
	if Run.dev_mode:
		return
	var stop := Run.current_stop()
	runs.push_front({"date": Time.get_date_string_from_system(), "won": won,
		"nights": Run.nights_survived, "stop": stop, "fell_to": "" if won else Run.fell_to,
		"kit": Run.kit, "dice": Run.pool.map(func(x): return Run.die_base(x)), "oaths": Run.oaths.duplicate(),
		"riders": Run.riders.duplicate(), "essence": Run.essence_earned,
		"banished": Run.spirits_banished, "best_wave": Run.best_wave})
	runs.resize(mini(runs.size(), Defs.HISTORY_RUNS))
	best("best_nights", Run.nights_survived)
	best("best_wave", Run.best_wave)
	best("best_run_banished", Run.spirits_banished)
	stats["spirits_total"] = stat("spirits_total") + Run.spirits_banished
	stats["essence_total"] = stat("essence_total") + Run.essence_earned
	if won:
		stats["kit_wins_" + (Run.kit if Run.kit != "" else "default")] = stat("kit_wins_" + (Run.kit if Run.kit != "" else "default")) + 1
	add_stat("runs_played")   # saves
	if won:
		add_stat("runs_won")   # unlocks History


func seen_boss(id: String) -> bool:
	return id in bosses_seen or id in _dev_seen


func has_outfit(id: String) -> bool:
	return id == "ember" or id in outfits


func wear(id: String) -> void:
	if has_outfit(id):
		outfit = id
		_save()


## A bond fired: its bonus shows on the cards from now on.
func see_bond(tag: String) -> void:
	if not tag in bonds_seen:
		bonds_seen.append(tag)
		_save()


func set_riders(ids: Array) -> void:
	riders = ids.duplicate()
	_save()


func is_unlocked(id: String) -> bool:
	return id in unlocks


func stat(name: String) -> int:
	return int(stats.get(name, 0))


## Counts toward a stat, then unlocks anything whose goal it now meets.
func add_stat(name: String, n := 1) -> void:
	if Run.dev_mode:
		return
	stats[name] = stat(name) + n
	for id in Defs.UNLOCKS:
		var u: Dictionary = Defs.UNLOCKS[id]
		if u.get("stat", "") == name and stat(name) >= int(u["goal"]) and not id in unlocks:
			unlocks.append(id)
			if not u.get("hidden", false):   # hidden ones just turn up on their own
				fresh.append(id)
			unlocked.emit(id)
	_save()


func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"essence": essence, "purse": purse, "unlocks": unlocks, "stats": stats,
			"members": members, "riders": riders, "outfits": outfits, "outfit": outfit, "bosses_seen": bosses_seen, "kits": kits, "dice_bought": dice_bought,
			"runs": runs, "banished": banished, "fought": fought, "bonds_seen": bonds_seen}))


func _load() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		essence = int(d.get("essence", 0))
		purse = int(d.get("purse", 0))
		unlocks = Array(d.get("unlocks", []))
		stats = d.get("stats", {})
		if not stats.has("ash_faces_rolled"):   # older profiles: past Ashes rolls count toward the Scorched Die
			stats["ash_faces_rolled"] = int(stats.get("ashes_rolled", 0))
		members = Array(d.get("members", []))
		riders = Array(d.get("riders", []))
		outfits = Array(d.get("outfits", []))
		outfit = str(d.get("outfit", "ember"))
		bosses_seen = Array(d.get("bosses_seen", []))
		kits = Array(d.get("kits", []))
		dice_bought = Array(d.get("dice_bought", []))
		runs = Array(d.get("runs", []))
		bonds_seen = Array(d.get("bonds_seen", []))
		banished = Dictionary(d.get("banished", {}))
		fought = Dictionary(d.get("fought", {}))
		if stat("night_%d_won" % Defs.NIGHTS) > 0 and not "history" in unlocks:   # finished a run before History existed
			unlocks.append("history")
		if not Defs.OUTFITS.has(outfit):
			outfit = "ember"
		# The Scout became Carl, the Caravan Cat.
		members = members.map(func(m): return "cat" if m == "scout" else m)
		riders = riders.map(func(m): return "cat" if m == "scout" else m)
