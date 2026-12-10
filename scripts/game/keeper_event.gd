extends "res://scripts/game/friend_event.gd"
## Road event: The Font-Keeper (friendly, once per run; pairs with fonts_event.gd).
## A hooded woman tends the Fonts' tree. Rest at its base: +KEEPER_HEAL flame and
## +1 reroll every wave tonight. Met the Fonts first, she also lets you
## re-offer: free if you swore at a font (that Oath, and its die, are traded for
## the new one; a boss banished from the end of the road comes back, and its
## replacement leaves), or KEEPER_LATE_COST flame if you walked away.

const Fonts := preload("res://scripts/game/fonts_event.gd")

var _old := ""            ## boss offered at the Fonts ("" = none)
var _fonts: Array = []    ## the boss id behind each font on offer
var _picked := ""         ## boss offered here
var _flare := 0.0


func _init() -> void:
	id = "keeper"
	partner = "fonts"


func _ready() -> void:
	var intro := "You see a hooded woman tending the base of a strangely familiar tree. As you approach, she stops and turns to greet you with a soothing smile."
	var options := []
	if partner_met():
		_old = str(flag("font_offered", ""))
		var cost := 0.0 if _old != "" else Defs.KEEPER_LATE_COST
		if _old != "":
			intro += "\n\n\"You gave to %s's font,\" she says. \"The fonts forgive. Choose again, if you like.\"" % Fonts._short_name(_old)
		else:
			intro += "\n\n\"You walked past the fonts,\" she says. \"They remember. They'll take a little more now.\""
		for b in Defs.BOSS_POOLS[Defs.LEGS - 1]:
			if b == _old:
				continue
			_fonts.append(b)
			var oath_id: String = Defs.FONT_OATHS.get(b, "")
			options.append(["%s's Font" % Fonts._short_name(b), "%s%s" % ["Free. " if cost <= 0.0 else "−%d flame. " % roundi(cost),
				Defs.OATHS[oath_id]["short"] if Defs.OATHS.has(oath_id) else "(Oath to come)"], _offer.bind(b, cost)])
	options.insert(0, ["Rest at the Tree", "+%d flame, and +1 reroll every wave tonight." % roundi(Defs.KEEPER_HEAL), _rest])
	_build("The Font-Keeper", Color("#d9c8ff"), intro, options)


func _rest() -> void:
	Run.heal(Defs.KEEPER_HEAL)
	Run.keeper_rerolls += 1
	AudioDirector.play_sfx("chime", -6.0)
	_result("She spreads a blanket over the roots and you sleep a while, the tree humming above you. (+%d flame, +1 reroll every wave tonight)" % roundi(Defs.KEEPER_HEAL))


## Swear at a font: drop the old font's Oath (and its die), take the new one,
## and settle who waits at the end of the road.
func _offer(b: String, cost: float) -> void:
	_picked = b
	_flare = 1.0
	if cost > 0.0:
		Run.flame = maxf(1.0, Run.flame - cost)
	var old_oath: String = Defs.FONT_OATHS.get(_old, "")
	if old_oath != "" and Run.has_oath(old_oath):
		Run.oaths.erase(old_oath)
		if old_oath == "ash_queen":   # her die goes with her Oath
			Run.pool.erase(Defs.ASH_QUEEN_DIE)
			Run.loadout.erase(Defs.ASH_QUEEN_DIE)
	var oath_id: String = Defs.FONT_OATHS.get(b, "")
	if Defs.OATHS.has(oath_id) and not Run.has_oath(oath_id):
		Run.oaths.append(oath_id)
		if oath_id == "ash_queen":
			Run.pool.append(Defs.ASH_QUEEN_DIE)
	var last := Defs.LEGS - 1
	var waiting := Fonts.waiting_boss()
	var back := ""
	var lost := false
	if _old != "" and flag("font_banished_waiting", false):
		back = _old   # the first offering's boss returns; its stand-in leaves
		Run.bosses[last] = _old
	elif waiting == b:   # banish the waiting boss: another is drawn (not b)
		var rest: Array = Defs.BOSS_POOLS[last].filter(func(x): return x != b)
		Run.bosses[last] = rest[Run.rng.randi() % rest.size()]
		lost = true
	set_flag("font_offered", b)
	set_flag("font_banished_waiting", lost)
	set_flag("keeper_reoffered", true)
	AudioDirector.play_sfx("chime", -2.0)
	var line := ""
	if _old != "":
		line = "She takes back the %s and lays it in the roots. " % Defs.OATHS[old_oath]["name"] if Defs.OATHS.has(old_oath) else ""
	if cost > 0.0:
		line += "You pay the pan (−%d flame). " % roundi(cost)
	line += "%s's font kindles far off through the trees. You swear the %s." % [Fonts._short_name(b),
		Defs.OATHS[oath_id]["name"] if Defs.OATHS.has(oath_id) else "Oath (to come)"]
	if back != "":
		line += "\n\nFar down the road, something finds its way back."
	elif lost:
		line += "\n\nFar down the road, something loses its way."
	_result(line)


func _process(delta: float) -> void:
	_flare = maxf(0.0, _flare - delta * 0.6)
	super(delta)


## Dusk under the tree: fireflies in the four font colors.
func _draw_ambient(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var cols := Defs.BOSS_POOLS[Defs.LEGS - 1].map(func(b): return Defs.SPIRITS[b]["bar_color"])
	for k in 18:
		var life := fposmod(time * (0.04 + 0.01 * (k % 3)) + k * 0.31, 1.0)
		var p := Vector2(fposmod(k * 197.0 + sin(time * 0.5 + k) * 30.0, sz.x), sz.y * (0.9 - 0.7 * life))
		ci.draw_circle(p, 1.8, Color(cols[k % cols.size()], 0.45 * sin(life * PI)))


## The tree, the Font-Keeper at its roots, and (if you've met the Fonts) the
## four stumps where the fonts once stood, glowing faintly.
func _draw_art(ci: CanvasItem, sz: Vector2, time: float) -> void:
	var ground := sz.y - 6.0
	var cx := sz.x * 0.5
	Fonts.draw_tree(ci, cx, ground)
	_ellipse(ci, Vector2(cx, ground - 1), Vector2(70, 5), Color("#1e2a1c"))   # tended moss at the roots
	if partner_met():
		var bosses: Array = Defs.BOSS_POOLS[Defs.LEGS - 1]
		for i in bosses.size():
			var b: String = bosses[i]
			var x := cx + (i - 1.5) * 96.0
			var col: Color = Defs.SPIRITS[b]["bar_color"]
			var lit := 0.0 if b == _old and _picked == "" else 0.35 + 0.1 * sin(time * 2.0 + i)
			if b == _picked:
				lit = 1.0 + _flare
			elif _picked != "":
				lit = 0.15
			for k in 3:
				ci.draw_circle(Vector2(x, ground - 12), 10.0 + k * 8.0, Color(col, 0.06 * lit))
			for k in 4:
				ci.draw_circle(Vector2(x - 14 + k * 9, ground - 4 - (k % 2) * 3), 5.0, Color("#3a3640"))
			if lit > 0.1:
				ci.draw_circle(Vector2(x, ground - 10), 4.0, Color(col, clampf(lit * 0.8, 0.0, 1.0)))
	Fonts.draw_keeper(ci, Vector2(cx + 62.0, ground), time)
