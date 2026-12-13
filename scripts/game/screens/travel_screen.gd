extends Control
## "Traveling..." between nights and road stops: one tip, then (after
## MIN_TIME) a Continue button in the bottom right. Tips about a special
## spirit or boss only turn up once the player has met it.

signal done

const Defs := preload("res://scripts/game/defs.gd")
const Style := preload("res://scripts/ui/ui_style.gd")

const Board := preload("res://scripts/game/battle/board.gd")
const Spirit := preload("res://scripts/game/battle/spirit.gd")
const EmberDrop := preload("res://scripts/game/battle/ember_drop.gd")
const DieView := preload("res://scripts/ui/die_view.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const DrawProxy := preload("res://scripts/ui/draw_proxy.gd")

const MIN_TIME := 3.0

## Always in the pool: [text, pictures]. A picture is "spirit:<kind>",
## "ember", "gate", "die:<face>", "die_held:<face>" or "icon:<name>".
const TIPS := [
	["Most spirits drift down a trail to the fire and bite Char's flame when they reach it. Banish them on the way in.", ["spirit:wisp", "icon:flare"]],
	["Plain Wisps are weak on their own, but they come in numbers. A wide spread of defenses handles a crowd better than one big one.", ["spirit:wisp", "spirit:wisp", "spirit:wisp"]],
	["Banished spirits sometimes leave an Ember. Tap it before it fades (about 4 seconds) to give Char back 5 flame.", ["ember"]],
	["Where a trail forks, tap the fork before the wave to build a gate, then tap the gate to choose which way spirits go. During a wave it needs a few seconds to cool down between flips.", ["gate"]],
	["Place a die on a defense of the same kind to level it up, up to level 3.", ["die:torch", "die:torch"]],
	["Tap a die to hold it. Held dice stay put when you reroll the rest.", ["die_held:kindle"]],
	["Char's flame carries over from night to night. Dawn brings some of it back, but not all.", ["icon:flare"]],
	["The goal: keep the fire burning down the Long Road. That's 12 nights in 3 legs, with a boss at the end of each leg. Survive the last night to win.", ["icon:flare", "icon:night_watch"]],
	["Essence you don't spend on the road isn't lost. Whatever's left in your purse when a run ends goes into your Essence pool.", ["icon:essence"]],
]

## About tonight's stop (the Traveling screen comes right after it's picked):
## shown about half the time, with a picture of the place ("stop:<id>").
const STOP_TIPS := {
	"road": ["Well Travelled: road events turn up more often on the Old Road. Take it when you're hoping for a shrine, a cache or a deal.", ["stop:road"]],
	"hill": ["High Ground: on the Hillside, Char and the defenses close to the fire reach 5% farther. Its spirits run the long spirals fast.", ["stop:hill"]],
	"cliff": ["Barren Ledge: Cliff Edge has the fewest trails, so it's a quiet night, but it pays only half Essence.", ["stop:cliff"]],
	"lake": ["Still Water: the lake heals Char 7 more flame at dawn. Spirits slow to a drift crossing it; watch for Mist Wisps rising off it.", ["stop:lake", "spirit:mist_wisp"]],
	"swamp": ["Bog Toll: the Swamp Turnpike's spirits are tougher, but the night pays double Essence and a swamp die waits at dawn.", ["stop:swamp", "spirit:mud_wisp"]],
	"chapel": ["Tithe: the Sunken Chapel is the hardest stop and the richest: double Essence, a bigger dawn heal and a chapel die. Banish Bellringers first.", ["stop:chapel", "spirit:bellringer"]],
	"forest": ["Magical Edge: road events turn up a little more often at the Forest Edge, the Four Fonts and their Keeper most of all. A night with no road event still pays 3 Essence at dawn.", ["stop:forest"]],
	"town": ["Scavenging: the Abandoned Town gives a free reroll of the dawn dice. Its spirits stop to read the signposts, so build round the crossroads.", ["stop:town"]],
}

## Shown once the player has met that spirit (banished it, or faced the boss).
const SPIRIT_TIPS := {
	"mist_wisp": "Mist Wisps are quick, and their chill slows Char's attacks while they're close to him.",
	"mud_wisp": "Mud Wisps can drag themselves back out of the mud once after they're banished. Keep some fire on the spot where they fell.",
	"bellringer": "A Bellringer's toll hastens every spirit around it. Banish it first and the rest slow down again.",
	"trickster_wisp": "Trickster Wisps stop at every gate they reach and flip it. Tap the gate to flip it back.",
	"gnawing_wisp": "A Gnawing Wisp chews the first defense it passes, and that defense can't fire while it's being chewed. Tap the defense to Shoo the Wisp (3 flame).",
	"glitchy_wisp": "Glitchy Wisps are slow but hit the fire hard. Tap one to send it a lane clockwise, into your best defenses.",
	"charged_wisp": "Charged Wisps come late in the night and zap the fire from range until they're banished. Strong defenses near the end of a trail catch them.",
	"dark_wisp": "Carl, the Dark Wisp, dims Torches and Mortars inside his circle so they fire slower. Defenses outside it work as normal.",
	"lantern_thief": "The Lantern Thief dashes past your defenses and snuffs them out for a few seconds. Defenses spread out along his trail can't all be snuffed at once.",
	"helio": "Helio, the Midnight Sun, calls up swarms of tiny, very fast Sun Rays, then sears the fire steadily from close by.",
	"sierra": "Sierra, the Sun-catcher, flits down her trail in fits and starts, then hovers by the fire before she dives on it. Hit her while she hovers.",
	"sheldon": "Sheldon, the Sleepy Sniper, shoots the fire from far out on his trail. If he dozes off, you keep the night but lose his Essence.",
	"monty": "Monty, the Mole, tunnels under his trail where nothing can hit him, and surfaces close to the fire. Hit him while he's up.",
	"boris": "Boris, the Beast, raises his buckler to block every shot, but Char's bolts always get through.",
	"ember_king": "Cinderhal, the Ember King, crowns himself on a dais at the end of his carpet while his Crown Guards march on the fire.",
	"horace": "Horace, the Skilled, leaps between trails at his bronze stars, and shrugs off whatever has hurt him most. Mix your defenses.",
	"robert": "Robert, the Red God, is shielded by his Red Altars. Break them in the wave before his to bring him down.",
	"moira": "Moira, the Mist Mother, leaves fog on the tiles she passes. Defenses in it lose range, so spread out or banish her fast.",
	"ana": "Ana, Queen of Ash, sheds quick Ash Wisps onto the lanes beside her as she burns down. Cover her neighbouring lanes too.",
	"phantom": "Frederick, the Phantom, haunts the middle of a trail, bolting the fire and raising Phantom Wisps that race through his fog.",
}

## Extra pictures beside a spirit tip's own portrait.
const SPIRIT_PICS := {
	"trickster_wisp": ["gate"],
	"gnawing_wisp": ["die:torch"],
	"helio": ["spirit:sun_ray"],
	"ember_king": ["spirit:crown_guard"],
	"ana": ["spirit:ash_wisp"],
	"phantom": ["spirit:phantom_wisp"],
}

static var _recent: Array = []   ## tips shown lately (this session), so they don't repeat back to back

var _t := 0.0
var _go: Button
var _bar: ColorRect
var _bar_bg: ColorRect
var _title: Label
var _root: VBoxContainer
var _arts: Array = []   ## drawn pictures, redrawn each frame (they flicker)
var _board: Node2D   ## never in the tree: the portraits draw against it


## Every tip the player can see right now, as [text, pictures].
static func tip_pool() -> Array:
	var out: Array = TIPS.duplicate()
	for k in SPIRIT_TIPS:
		if Profile.banished.get(k, 0) > 0 or Profile.seen_boss(k):
			out.append([SPIRIT_TIPS[k], ["spirit:" + k] + SPIRIT_PICS.get(k, [])])
	return out


static func pick_tip() -> Array:
	var here: Array = STOP_TIPS.get(Run.current_stop(), [])
	if not here.is_empty() and not here[0] in _recent and randf() < 0.5:   # about tonight's stop
		_recent.append(here[0])
		return here
	var pool := tip_pool()
	var fresh := pool.filter(func(t): return not t[0] in _recent)
	if fresh.is_empty():
		_recent.clear()
		fresh = pool
	# A tip about something just met is more useful than a general one.
	var met := fresh.filter(func(t): return not t in TIPS)
	var tip: Array = (met if not met.is_empty() and randf() < 0.5 else fresh).pick_random()
	_recent.append(tip[0])
	return tip


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.make_theme()
	_root = VBoxContainer.new()
	_root.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_theme_constant_override("separation", 22)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_title = Label.new()
	_title.text = "Traveling..."
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font", Style.display_font())
	_title.add_theme_font_size_override("font_size", 76)
	_title.add_theme_color_override("font_color", Style.ACCENT)
	_title.add_theme_color_override("font_outline_color", Color("#3a1a08"))
	_title.add_theme_constant_override("outline_size", 8)
	_root.add_child(_title)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Style.CARD, 0.88)
	sb.border_color = Color(Style.ACCENT, 0.45)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(26)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size.x = 760
	_root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var head := Label.new()
	head.text = "TIP"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", Style.BODY_MEDIUM)
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", Style.ACCENT2)
	v.add_child(head)
	var picked := pick_tip()
	var pics := HBoxContainer.new()
	pics.alignment = BoxContainer.ALIGNMENT_CENTER
	pics.add_theme_constant_override("separation", 14)
	for p in picked[1]:
		pics.add_child(_pic(p))
	v.add_child(pics)
	var tip := Style.rich_label("[center]%s[/center]" % Style.bold_hooks(picked[0]), 28, Style.FG)   # a stop's modifier in bold
	v.add_child(tip)
	# A thin lantern-coloured bar fills while the road rolls by.
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(Style.LINE, 0.8)
	_bar_bg.custom_minimum_size = Vector2(0, 5)
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar_bg)
	_bar = ColorRect.new()
	_bar.color = Style.ACCENT
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.add_child(_bar)
	_go = Button.new()
	_go.text = "Continue"
	_go.add_theme_font_size_override("font_size", 30)
	_go.custom_minimum_size = Vector2(220, 72)
	_go.visible = false
	_go.pressed.connect(_continue)
	add_child(_go)
	resized.connect(_fit)
	_fit.call_deferred()


const PX := 112.0

## One framed picture for a tip, drawn live like the battle draws it.
func _pic(token: String) -> Control:
	var pic := Panel.new()
	pic.custom_minimum_size = Vector2(PX, PX)
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#110e17")
	frame.border_color = Style.LINE
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(10)
	pic.add_theme_stylebox_override("panel", frame)
	var what := token.get_slice(":", 0)
	var arg := token.get_slice(":", 1)
	if what == "spirit" or what == "ember":
		if not _board:
			_board = Board.new()
		var holder := Node2D.new()
		pic.add_child(holder)
		if what == "spirit":
			var sp := Spirit.new()
			sp.setup_portrait(_board, arg)
			var r := 26.0
			var k: float = r / (15.0 * sp.size_k * _board.view_scale)
			holder.scale = Vector2(k, k)
			holder.position = Vector2(PX / 2, PX / 2 + 1.7 * r)
			holder.add_child(sp)
		else:
			var e := EmberDrop.new()
			e.setup(_board, Vector2.ZERO)
			e.life = 1e9
			e.position = Vector2.ZERO
			holder.scale = Vector2(4.4, 4.4) / _board.view_scale
			holder.position = Vector2(PX / 2, PX * 0.7)
			holder.add_child(e)
		return pic
	var art := DrawProxy.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := Vector2(PX, PX) / 2
	match what:
		"die", "die_held":
			var faces := [arg, arg, arg, arg, arg, arg]
			var held := what == "die_held"
			art.draw_fn = func(ci): DieView.draw_die(ci, c, 58.0, faces, 0, held, false, _t)
		"icon":
			art.draw_fn = func(ci): Icons.draw(ci, arg, c, 70.0, Style.ACCENT, _t)
		"gate":
			art.draw_fn = _draw_gate
		"stop":
			art.draw_fn = _draw_stop.bind(arg)
	pic.add_child(art)
	_arts.append(art)
	return pic


## A fork in the trail with Char's gate barring one way, its ring burning ready.
func _draw_gate(ci: CanvasItem) -> void:
	var c := Vector2(PX * 0.42, PX * 0.6)
	var road := Color("#5a4430")
	ci.draw_line(Vector2(-4, PX * 0.86), c, road, 14.0, true)                 # the trail in
	ci.draw_line(c, Vector2(PX * 0.62, PX * 0.12), road, 14.0, true)          # on toward the fire
	ci.draw_line(c, Vector2(PX + 4, PX * 0.7), road, 12.0, true)              # the fork
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	ci.draw_set_transform(c, 0.0, Vector2(1.0, 0.56))
	ci.draw_circle(Vector2.ZERO, 30.0, Color(1, 0.6, 0.25, 0.12 + 0.1 * pulse))
	ci.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 40, Color("#ff9a3c"), 4.0, true)
	ci.draw_set_transform(Vector2.ZERO)
	var wood := Color("#c88a50")
	var barred := (Vector2(PX * 0.62, PX * 0.12) - c).normalized()
	var across := barred.orthogonal()
	var bc := c + barred * 22.0
	for side: float in [-1.0, 1.0]:
		var post: Vector2 = bc + across * 15.0 * side
		ci.draw_line(post, post - Vector2(0, 17), wood.darkened(0.3), 4.0, true)
	ci.draw_line(bc - across * 17.0 - Vector2(0, 6), bc + across * 17.0 - Vector2(0, 6), wood, 4.5, true)
	ci.draw_line(bc - across * 17.0 - Vector2(0, 13), bc + across * 17.0 - Vector2(0, 13), wood, 4.0, true)
	var open := (Vector2(PX + 4, PX * 0.7) - c).normalized()
	var go := c + open * 32.0
	ci.draw_line(go, go - open.rotated(0.6) * 11.0, Color("#ffd27a"), 3.5, true)
	ci.draw_line(go, go - open.rotated(-0.6) * 11.0, Color("#ffd27a"), 3.5, true)


## A little moonlit picture of a stop, showing what its tip is about. The
## moon sits up left, so shadows fall right; the fire's glow is warm.
func _draw_stop(ci: CanvasItem, id: String) -> void:
	var moon := Color(0.78, 0.84, 1.0)
	var dirt := Color("#5a4430")
	var stone := Color("#6b6460")
	match id:
		"road":   # the road running off into the dark past a smouldering roadside shrine
			ci.draw_rect(Rect2(0, 0, PX, PX * 0.42), Color("#151a2e"))
			ci.draw_rect(Rect2(0, PX * 0.42, PX, PX * 0.58), Color("#1c1915"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(PX * 0.22, PX), Vector2(PX * 0.5, PX * 0.42), Vector2(PX * 0.56, PX * 0.42), Vector2(PX * 0.92, PX)]), dirt)
			for k in 2:   # ruts
				ci.draw_line(Vector2(PX * (0.38 + 0.24 * k), PX), Vector2(PX * (0.52 + 0.02 * k), PX * 0.44), Color("#3e2f22"), 2.0, true)
			ci.draw_circle(Vector2(PX * 0.8, PX * 0.16), 6.0, moon)
			var sh := Vector2(PX * 0.18, PX * 0.74)   # the shrine: a stone post with an ember bowl
			ci.draw_set_transform(sh + Vector2(9, 2), 0.0, Vector2(1.0, 0.35))
			ci.draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.45))
			ci.draw_set_transform(Vector2.ZERO)
			ci.draw_rect(Rect2(sh + Vector2(-6, -26), Vector2(12, 26)), stone)
			ci.draw_rect(Rect2(sh + Vector2(-6, -26), Vector2(4, 26)), Color(moon, 0.25))
			var g := 0.6 + 0.4 * sin(_t * 3.0)
			ci.draw_circle(sh + Vector2(0, -30), 13.0, Color(1, 0.55, 0.2, 0.12 * g))
			ci.draw_rect(Rect2(sh + Vector2(-9, -31), Vector2(18, 5)), Color("#4a4340"))
			ci.draw_circle(sh + Vector2(0, -32), 3.0, Color("#ff9a3c"))
			for k in 3:   # a lantern far down the road: something waiting there
				ci.draw_circle(Vector2(PX * 0.62, PX * 0.47), 6.0 - 1.5 * k, Color(1, 0.8, 0.4, 0.15 + 0.25 * k * g / 2.0))
		"forest":   # the wood's edge: a font glowing between the pines, eyes in the dark
			ci.draw_rect(Rect2(0, 0, PX, PX * 0.4), Color("#121729"))
			ci.draw_rect(Rect2(0, PX * 0.4, PX, PX * 0.6), Color("#141611"))
			ci.draw_circle(Vector2(PX * 0.8, PX * 0.14), 6.0, moon)
			for i in 7:   # pines, back row then front
				var front := i >= 4
				var x: float = PX * [0.08, 0.3, 0.62, 0.9, 0.14, 0.82, 0.48][i]
				var b := Vector2(x, PX * (0.62 if front else 0.46))
				var h := PX * (0.42 if front else 0.3)
				var needle := Color("#1c3020") if front else Color("#0e1812")
				ci.draw_rect(Rect2(b + Vector2(-2, -6), Vector2(4, 6)), Color("#2a1e14"))
				for k in 3:
					var y := b.y - 5.0 - k * h * 0.24
					var w := h * (0.3 - k * 0.07)
					ci.draw_colored_polygon(PackedVector2Array([Vector2(x - w, y), Vector2(x, y - h * 0.36), Vector2(x + w, y)]), needle)
					ci.draw_line(Vector2(x, y - h * 0.36), Vector2(x - w, y), Color(moon, 0.18), 1.0, true)
			var fc := Vector2(PX * 0.5, PX * 0.84)   # a font: a stone basin brimming with light
			var g := 0.6 + 0.4 * sin(_t * 2.0)
			ci.draw_set_transform(fc + Vector2(8, 3), 0.0, Vector2(1.0, 0.35))
			ci.draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.45))
			ci.draw_set_transform(Vector2.ZERO)
			ci.draw_circle(fc - Vector2(0, 16), 18.0, Color(1, 0.85, 0.5, 0.1 * g))
			ci.draw_rect(Rect2(fc + Vector2(-5, -12), Vector2(10, 12)), stone)
			ci.draw_rect(Rect2(fc + Vector2(-5, -12), Vector2(3, 12)), Color(moon, 0.22))
			ci.draw_rect(Rect2(fc + Vector2(-12, -17), Vector2(24, 6)), stone.lightened(0.1))
			ci.draw_rect(Rect2(fc + Vector2(-10, -18), Vector2(20, 2)), Color(1, 0.85, 0.5, 0.6 + 0.4 * g))
			var e := Vector2(PX * 0.22, PX * 0.6)   # eyes in the trees
			var open := 0.2 if fmod(_t, 3.5) < 0.15 else 1.0
			for side in [-1.0, 1.0]:
				var p := e + Vector2(side * 3.5, 0)
				ci.draw_circle(p, 3.5, Color(1, 0.85, 0.4, 0.1))
				ci.draw_line(p - Vector2(1.8, 0), p + Vector2(1.8, 0), Color("#ffcf5a"), 2.4 * open, true)
		"hill":   # the summit, a spiral trail, and a Torch's ring reaching wider up top
			ci.draw_rect(Rect2(0, 0, PX, PX), Color("#0d0b10"))
			for k in 4:   # the slope falls away in rings
				ci.draw_set_transform(Vector2(PX / 2, PX * 0.56), 0.0, Vector2(1.0, 0.6))
				ci.draw_circle(Vector2.ZERO, 58.0 - 12.0 * k, Color("#1d1a14").lerp(Color("#4a3d2a"), k / 3.0))
			var sp := PackedVector2Array()
			for k in 40:
				var a := k * 0.26
				sp.append(Vector2(PX / 2, PX * 0.56) + Vector2(cos(a), sin(a) * 0.6) * (52.0 - k * 1.1))
			ci.draw_set_transform(Vector2.ZERO)
			ci.draw_polyline(sp, dirt.lightened(0.15), 5.0, true)
			var c := Vector2(PX * 0.5, PX * 0.52)
			var pulse := 0.5 + 0.5 * sin(_t * 2.5)
			ci.draw_set_transform(c, 0.0, Vector2(1.0, 0.56))
			ci.draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 40, Color(1, 0.75, 0.35, 0.25), 1.5, true)
			ci.draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 40, Color(1, 0.8, 0.4, 0.45 + 0.35 * pulse), 2.5, true)
			ci.draw_circle(Vector2(5, 2), 6.0, Color(0, 0, 0, 0.4))
			ci.draw_set_transform(Vector2.ZERO)
			ci.draw_line(c, c - Vector2(0, 22), Color("#5a3e28"), 3.5, true)   # the Torch
			ci.draw_circle(c - Vector2(0, 26), 6.0, Color(1, 0.6, 0.2, 0.3))
			ci.draw_circle(c - Vector2(0, 25), 3.5, Color("#ffb547"))
		"cliff":   # the ledge, the drop, and the Essence the ledge won't give
			ci.draw_rect(Rect2(0, 0, PX, PX), Color("#0c0d14"))
			for k in 3:   # mist in the chasm
				ci.draw_set_transform(Vector2(PX * (0.7 + 0.1 * k), PX * (0.35 + 0.18 * k) + sin(_t + k) * 2.0), 0.0, Vector2(1.0, 0.3))
				ci.draw_circle(Vector2.ZERO, 26.0, Color(0.7, 0.75, 0.85, 0.07))
			ci.draw_set_transform(Vector2.ZERO)
			var lip := PackedVector2Array([Vector2(0, PX * 0.22), Vector2(PX * 0.42, PX * 0.3), Vector2(PX * 0.5, PX * 0.42), Vector2(PX * 0.46, PX * 0.6), Vector2(PX * 0.58, PX * 0.78), Vector2(PX * 0.54, PX), Vector2(0, PX)])
			ci.draw_colored_polygon(lip, Color("#2c2a2c"))
			ci.draw_polyline(lip.slice(0, 6), Color(moon, 0.35), 1.5, true)   # moonlit rim
			ci.draw_colored_polygon(PackedVector2Array([lip[2], lip[3], lip[4], lip[4] + Vector2(10, 8), lip[3] + Vector2(12, 6), lip[2] + Vector2(10, 4)]), Color("#17161a"))   # the rock face
			var gm := Vector2(PX * 0.24, PX * 0.6)   # an Essence gem, split, its lower half faded
			ci.draw_set_transform(gm + Vector2(8, 13), 0.0, Vector2(1.0, 0.3))
			ci.draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.45))
			ci.draw_set_transform(Vector2.ZERO)
			var blue := Color("#4aa3ff")
			ci.draw_circle(gm, 15.0, Color(blue, 0.12 + 0.06 * sin(_t * 2.0)))
			ci.draw_colored_polygon(PackedVector2Array([gm + Vector2(-10, -1), gm + Vector2(0, -14), gm + Vector2(10, -1), gm + Vector2(2, 1), gm + Vector2(-2, -2)]), blue)
			ci.draw_colored_polygon(PackedVector2Array([gm + Vector2(-10, 2), gm + Vector2(-2, 1), gm + Vector2(2, 4), gm + Vector2(10, 2), gm + Vector2(0, 14)]), Color(blue, 0.3))
			ci.draw_line(gm + Vector2(-4, -9), gm + Vector2(-1, -12), Color(1, 1, 1, 0.7), 1.5, true)
		"lake":   # still water mirroring the moon, a spirit drifting slowly across it
			ci.draw_rect(Rect2(0, 0, PX, PX), Color("#0f1a24"))
			ci.draw_rect(Rect2(0, PX * 0.78, PX, PX * 0.22), Color("#1c1915"))
			ci.draw_circle(Vector2(PX * 0.7, PX * 0.16), 6.0, moon)
			for k in 5:   # the moon's path on the water
				ci.draw_line(Vector2(PX * 0.7 - 8 + k, PX * (0.3 + 0.09 * k)), Vector2(PX * 0.7 + 8 - k, PX * (0.3 + 0.09 * k)), Color(moon, 0.35 - 0.05 * k), 2.0)
			var w := Vector2(PX * 0.36, PX * 0.5)
			for k in 3:   # its ripples spread slowly
				var f := fmod(_t * 0.4 + k / 3.0, 1.0)
				ci.draw_set_transform(w + Vector2(0, 10), 0.0, Vector2(1.0, 0.35))
				ci.draw_arc(Vector2.ZERO, 6.0 + 22.0 * f, 0.0, TAU, 30, Color(0.7, 0.82, 1.0, 0.35 * (1.0 - f)), 1.5, true)
			ci.draw_set_transform(Vector2.ZERO)
			ci.draw_circle(w, 11.0, Color(0.75, 0.85, 1.0, 0.18))
			ci.draw_circle(w, 6.5, Color("#dfe9ff"))
			ci.draw_circle(w + Vector2(0, 16), 5.0, Color(0.85, 0.9, 1.0, 0.12))   # its reflection
			for k in 5:   # reeds on the near bank
				var b := Vector2(PX * (0.08 + 0.2 * k), PX * 0.8)
				ci.draw_line(b, b + Vector2(-2 + k % 2 * 4, -14 - k % 3 * 4), Color("#3a4a2a"), 2.0, true)
			ci.draw_circle(Vector2(PX * 0.88, PX * 0.9), 5.0, Color("#ffb547"))   # the camp's flame, warm on the bank
			ci.draw_circle(Vector2(PX * 0.88, PX * 0.9), 11.0, Color(1, 0.6, 0.25, 0.15))
		"swamp":   # a murky pool under a dead tree, two Essence gems glinting in the mud
			ci.draw_rect(Rect2(0, 0, PX, PX), Color("#11140f"))
			ci.draw_set_transform(Vector2(PX * 0.5, PX * 0.72), 0.0, Vector2(1.0, 0.32))
			ci.draw_circle(Vector2.ZERO, 46.0, Color("#1d2a24"))
			ci.draw_arc(Vector2.ZERO, 46.0, PI * 1.1, PI * 1.6, 12, Color(moon, 0.25), 2.0, true)
			ci.draw_set_transform(Vector2.ZERO)
			var tr := Vector2(PX * 0.26, PX * 0.6)
			var bark := Color("#2a2622")
			ci.draw_line(tr + Vector2(4, 0), tr + Vector2(26, 6), Color(0, 0, 0, 0.4), 5.0, true)   # cast shadow
			ci.draw_line(tr, tr + Vector2(2, -48), bark, 5.0, true)
			ci.draw_line(tr + Vector2(1, -30), tr + Vector2(-16, -44), bark, 2.5, true)
			ci.draw_line(tr + Vector2(2, -38), tr + Vector2(18, -54), bark, 2.0, true)
			ci.draw_line(tr + Vector2(-1, -2), tr + Vector2(-1, -46), Color(moon, 0.2), 1.0)
			for k in 2:
				var gm := Vector2(PX * (0.56 + 0.18 * k), PX * (0.68 + 0.06 * k))
				ci.draw_circle(gm, 9.0, Color(0.3, 0.65, 1.0, 0.12 + 0.08 * sin(_t * 2.0 + k)))
				ci.draw_colored_polygon(PackedVector2Array([gm + Vector2(-6, 0), gm + Vector2(0, -8), gm + Vector2(6, 0), gm + Vector2(0, 8)]), Color("#4aa3ff"))
				ci.draw_line(gm + Vector2(-2, -5), gm + Vector2(0, -7), Color(1, 1, 1, 0.7), 1.2)
			for k in 3:   # faint orbs drifting over the bog
				ci.draw_circle(Vector2(PX * (0.3 + 0.25 * k), PX * 0.3 + sin(_t * 1.4 + k * 2.0) * 4.0), 2.0, Color(0.71, 0.89, 0.42, 0.6))
		"chapel":   # a broken arch, coloured light falling through it onto the flagstones
			ci.draw_rect(Rect2(0, 0, PX, PX), Color("#0d0c12"))
			ci.draw_rect(Rect2(0, PX * 0.7, PX, PX * 0.3), Color("#24232a"))
			for k in 4:
				ci.draw_line(Vector2(PX * 0.25 * k, PX * 0.7), Vector2(PX * 0.25 * k - 8, PX), Color(0, 0, 0, 0.3), 1.0)
			var glass := [Color("#c0392b"), Color("#2e5aa8"), Color("#d9a13a")]
			for k in 3:   # shafts of stained-glass light
				var x := PX * (0.38 + 0.1 * k)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x, PX * 0.24), Vector2(x + 8, PX * 0.24), Vector2(x + 18, PX * 0.86), Vector2(x + 6, PX * 0.86)]), Color(glass[k], 0.16 + 0.05 * sin(_t * 1.5 + k)))
			ci.draw_rect(Rect2(PX * 0.22, PX * 0.2, 9, PX * 0.52), stone)   # the arch: one whole pillar, one snapped
			ci.draw_rect(Rect2(PX * 0.22, PX * 0.2, 3, PX * 0.52), Color(moon, 0.3))
			ci.draw_rect(Rect2(PX * 0.7, PX * 0.44, 9, PX * 0.28), stone.darkened(0.15))
			var arch := PackedVector2Array()
			for k in 9:
				var u := k / 8.0
				arch.append(Vector2(lerpf(PX * 0.25, PX * 0.55, u), PX * 0.2 - sin(u * PI * 0.5) * 14.0))
			ci.draw_polyline(arch, stone.lightened(0.15), 4.0, true)
			for k in 3:   # candles at the foot of the pillar
				var cd := Vector2(PX * (0.14 + 0.06 * k), PX * (0.76 + 0.02 * k))
				ci.draw_line(cd, cd - Vector2(0, 7 + k * 2), Color("#e8dcc0"), 2.5)
				ci.draw_circle(cd - Vector2(0, 10 + k * 2), 1.8 + 0.4 * sin(_t * 9.0 + k), Color("#ffcf6a"))
		"town":   # a cobbled crossroads: a signpost, and a Wisp stopped to read it
			ci.draw_rect(Rect2(0, 0, PX, PX), Color("#14120f"))
			var street := Color("#4a4238")
			ci.draw_rect(Rect2(PX * 0.42, 0, PX * 0.26, PX), street)
			ci.draw_rect(Rect2(0, PX * 0.48, PX * 0.42, PX * 0.22), street)
			for k in 26:   # setts
				var q := Vector2(PX * 0.45 + (k % 3) * 9.0 + (4.0 if (k / 3) % 2 else 0.0), 4.0 + (k / 3) * 13.0)
				ci.draw_set_transform(q, 0.0, Vector2(1.0, 0.56))
				ci.draw_circle(Vector2.ZERO, 3.6, Color(0.75, 0.68, 0.58, 0.18))
			for k in 8:
				ci.draw_set_transform(Vector2(6.0 + k * 11.0, PX * 0.53 + (k % 2) * 10.0), 0.0, Vector2(1.0, 0.56))
				ci.draw_circle(Vector2.ZERO, 3.6, Color(0.75, 0.68, 0.58, 0.18))
			ci.draw_set_transform(Vector2.ZERO)
			var sp := Vector2(PX * 0.78, PX * 0.6)   # the signpost, across the street from the alley
			var wood := Color("#8a5a32")
			ci.draw_set_transform(sp + Vector2(9, 1), 0.0, Vector2(1.0, 0.3))
			ci.draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.4))
			ci.draw_set_transform(Vector2.ZERO)
			ci.draw_line(sp, sp - Vector2(0, 44), wood.darkened(0.35), 4.0, true)
			ci.draw_line(sp - Vector2(1.2, 0), sp - Vector2(1.2, 44), Color(moon, 0.25), 1.0)
			ci.draw_colored_polygon(PackedVector2Array([sp + Vector2(2, -42), sp + Vector2(20, -42), sp + Vector2(25, -38), sp + Vector2(20, -34), sp + Vector2(2, -34)]), wood)
			ci.draw_colored_polygon(PackedVector2Array([sp + Vector2(-2, -31), sp + Vector2(-20, -31), sp + Vector2(-25, -27), sp + Vector2(-20, -23), sp + Vector2(-2, -23)]), wood.darkened(0.12))
			var w := Vector2(PX * 0.55, PX * 0.6 + sin(_t * 2.0) * 1.5)   # the Wisp, reading
			ci.draw_circle(w, 11.0, Color(0.75, 0.85, 1.0, 0.18))
			ci.draw_circle(w, 7.0, Color("#dfe9ff"))
			ci.draw_circle(w + Vector2(2, -1), 1.3, Color("#1a1420"))
			ci.draw_circle(w + Vector2(5, -1), 1.3, Color("#1a1420"))
			for k in 3:   # "..."
				var on := int(_t * 3.0) % 4 > k
				ci.draw_circle(w + Vector2(-4 + 5 * k, -15), 1.5, Color(1, 1, 1, 0.75 if on else 0.15))


func _exit_tree() -> void:
	if _board:
		_board.free()
		_board = null


func _fit() -> void:
	# Upright phones: a size up, so the tip reads at arm's length.
	var k := clampf(size.x / 820.0, 1.0, 1.45) if size.y > size.x else 1.0
	var w := minf(820.0, size.x / k - 48.0)
	_root.scale = Vector2(k, k)
	_root.custom_minimum_size = Vector2(w, 0)
	_root.size = Vector2(w, 0)
	for c in _root.get_children():
		if c is PanelContainer:
			c.custom_minimum_size.x = w
	_root.reset_size()
	_root.position = (size - _root.size * k) * 0.5 - Vector2(0, 30.0)
	_go.scale = Vector2(k, k)
	_go.position = size - _go.size * k - Vector2(32, 32)


func _process(delta: float) -> void:
	_t += delta
	for a in _arts:
		a.queue_redraw()
	if Run.autoplay:   # the bot doesn't read tips
		_t = maxf(_t, MIN_TIME)
	_title.text = "Traveling" + ".".repeat(1 + int(_t * 2.5) % 3)
	_bar.size = Vector2(_bar_bg.size.x * clampf(_t / MIN_TIME, 0.0, 1.0), _bar_bg.size.y)
	if _t >= MIN_TIME and not _go.visible:
		_go.visible = true
		_go.modulate.a = 0.0
		create_tween().tween_property(_go, "modulate:a", 1.0, 0.3)
		_go.grab_focus()
		_fit()
		if Run.autoplay:
			_continue()


func _unhandled_input(e: InputEvent) -> void:
	if _go.visible and e.is_action_pressed("ui_accept"):
		_continue()


func _continue() -> void:
	if not _go.visible:
		return
	_go.visible = false
	set_process(false)
	done.emit()
