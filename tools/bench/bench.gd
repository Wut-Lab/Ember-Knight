extends Node
## Perf bench: `godot --path . tools/bench/bench.tscn -- --autoplay --boss=helio [--night=5] [--secs=40]`
## Jumps into that boss's wave via the Dev Corner path and prints frame-time stats.

var _secs := 40.0
var _t := 0.0
var _proc: Array = []
var _frame: Array = []
var _nodes := 0
var _draws := 0.0
var _dsum := 0.0
var _label := ""
var _shot := ""
var _shot_at := 6.0
var _swarm := ""          ## --swarm=kind: keep --count of these alive (plus whatever the wave sends)
var _count := 40
var _battle = null

func _ready() -> void:
	var boss := "dark_wisp"
	var night := 2
	var oaths: Array = []   ## --oaths=a,b: sworn for the bench fight
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss="): boss = a.trim_prefix("--boss=")
		if a.begins_with("--night="): night = a.trim_prefix("--night=").to_int()
		if a.begins_with("--shot="): _shot = a.trim_prefix("--shot=")
		if a.begins_with("--shot-at="): _shot_at = a.trim_prefix("--shot-at=").to_float()
		if a.begins_with("--secs="): _secs = a.trim_prefix("--secs=").to_float()
		if a.begins_with("--swarm="): _swarm = a.trim_prefix("--swarm=")
		if a.begins_with("--count="): _count = a.trim_prefix("--count=").to_int()
		if a.begins_with("--oaths="): oaths.assign(a.trim_prefix("--oaths=").split(",", false))
	if _swarm != "": boss = "none"
	_label = boss if _swarm == "" else "%s x%d" % [_swarm, _count]
	Run.dev_setup = {"night": night, "wave": 0 if boss == "none" else 2, "boss": "" if boss == "none" else boss,
		"dice": ["ember", "ember", "ember", "ember", "ember", "ember"], "oaths": oaths}
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	get_tree().change_scene_to_file.call_deferred("res://scenes/run.tscn")
	set_process(false)
	get_tree().create_timer(2.99).timeout.connect(func(): Engine.set_meta("pf", {}))
	get_tree().create_timer(3.0).timeout.connect(func(): set_process(true))

func _process(delta: float) -> void:
	if _swarm != "":
		if _battle == null:
			_battle = _find_battle(get_tree().root)
		if _battle == null or not _battle.fighting:
			return
		Run.flame = Run.max_flame
		var alive := 0
		for sp in _battle.spirits:
			if sp.kind == _swarm and not sp.dead: alive += 1
		if alive < _count: _battle._spawn(_swarm)
	_t += delta
	_proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_frame.append(delta * 1000.0)
	_nodes = maxi(_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_draws = maxf(_draws, dc)
	_dsum += dc
	if dc > 2500: print("SPIKE t=%.1f dc=%d kinds=%s" % [_t, dc, _kinds()])
	if _shot != "" and _t >= _shot_at:
		get_viewport().get_texture().get_image().save_png(_shot)
		_shot = ""
	if _t >= _secs:
		_proc.sort(); _frame.sort()
		var n := _proc.size()
		print("BENCH %s frames=%d proc_avg=%.2fms proc_p95=%.2fms proc_max=%.2fms frame_p95=%.1fms nodes_max=%d draws_max=%d draws_avg=%d" % [
			_label, n, _avg(_proc), _proc[int(n * 0.95)], _proc[n - 1], _frame[int(n * 0.95)], _nodes, _draws, _dsum / n])
		var pf: Dictionary = Engine.get_meta("pf", {})
		var ks := pf.keys(); ks.sort_custom(func(a, b): return pf[a] > pf[b])
		for k in ks.slice(0, 14): print("PF %-28s %.3f ms/frame" % [k, pf[k] / 1000.0 / n])
		get_tree().quit()

func _avg(a: Array) -> float:
	var s := 0.0
	for v in a: s += v
	return s / maxf(1, a.size())

func _kinds() -> String:
	var d := {}
	for n in get_tree().get_nodes_in_group("spirits"):
		d[n.kind] = d.get(n.kind, 0) + 1
	return str(d)

func _find_battle(n: Node):
	if "spirits" in n and n.has_method("_spawn"): return n
	for c in n.get_children():
		var b = _find_battle(c)
		if b != null: return b
	return null
