extends Node
## Difficulty curve dump: prints every night and wave's spirit count, health
## scale, spawn gap and total "threat" (the summed health of the wave), so a
## balance change can be seen before it is played.
##
##   godot --headless res://tools/curve_dump/curve_dump.tscn -- [--stop=road] [--oaths=N] [--runs=200]
##
## --oaths: Oaths sworn (default: one per night survived, a typical run).
## Threat is averaged over --runs random rolls (mist mix, Charged Wisps).
## Boss waves count Carl's health as the boss. "jump" is the change from the wave before; big ones are the spikes.

const Defs := preload("res://scripts/game/defs.gd")

func _ready() -> void:
	var stop := "road"
	var oaths := -1
	var runs := 200
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stop="): stop = a.trim_prefix("--stop=")
		if a.begins_with("--oaths="): oaths = a.trim_prefix("--oaths=").to_int()
		if a.begins_with("--runs="): runs = a.trim_prefix("--runs=").to_int()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var total_nights: int = Defs.NIGHTS
	print("stop=%s  oaths=%s  runs=%d" % [stop, "one per night" if oaths < 0 else str(oaths), runs])
	print("night wave  level slots oaths  spirits  hp x   gap  charged  threat  jump   ")
	var last := 0.0
	for n in total_nights:
		var o: int = n if oaths < 0 else oaths
		for w in Defs.WAVES_PER_NIGHT:
			var hp: float = Defs.spirit_hp_scale(n, stop, o, w)
			var count := 0.0
			var charged := 0.0
			var threat := 0.0
			for r in runs:
				var kinds: Array = Defs.wave_spirits(n, w, stop, rng, "dark_wisp", o)
				for k in kinds:
					if Defs.SPIRITS[k].get("boss", false):
						continue
					count += 1.0
					charged += 1.0 if k == "charged_wisp" else 0.0
					threat += Defs.SPIRITS[k]["hp"] * hp
			count /= runs
			charged /= runs
			threat /= runs
			var boss := ""
			if Defs.is_boss_wave(n, w):
				var bhp: float = Defs.SPIRITS["dark_wisp"]["hp"] * Defs.boss_hp_scale(n, stop, o)
				threat += bhp   # Carl stands in for the boss
				boss = "  incl. boss (Carl %d hp)" % roundi(bhp)
			var jump := "" if last <= 0.0 else "%+4d%%" % roundi((threat / last - 1.0) * 100.0)
			print("%5d %4d  %5.1f  %5d %5d  %7.1f  %4.2f  %4.2f  %7.1f  %6d  %5s  %s%s" % [n + 1, w + 1,
				Defs.level(n, w), Defs.dice_slots(n), o, count, hp, Defs.spawn_gap(n, w, o), charged,
				roundi(threat), jump, "#".repeat(roundi(threat / 25.0)), boss])
			last = threat
	get_tree().quit()
