extends Control
## "Traveling..." between nights and road stops: one tip, then (after
## MIN_TIME) a Continue button in the bottom right. Tips about a special
## spirit or boss only turn up once the player has met it.

signal done

const Defs := preload("res://scripts/game/defs.gd")
const Style := preload("res://scripts/ui/ui_style.gd")

const MIN_TIME := 3.0

## Always in the pool.
const TIPS := [
	"Most spirits drift down a trail to the fire and bite Char's flame when they reach it. Banish them on the way in.",
	"Plain Wisps are weak on their own, but they come in numbers. A wide spread of defenses handles a crowd better than one big one.",
	"Banished spirits sometimes leave an Ember. Tap it before it fades (about 4 seconds) to give Char back 5 flame.",
	"Where a trail forks, tap the fork before the wave to build a gate, then tap the gate to choose which way spirits go. During a wave it needs a few seconds to cool down between flips.",
	"Place a die on a defense of the same kind to level it up, up to level 3.",
	"Tap a die to hold it. Held dice stay put when you reroll the rest.",
	"Char's flame carries over from night to night. Dawn brings some of it back, but not all.",
	"The goal: keep the fire burning down the Long Road. That's 12 nights in 3 legs, with a boss at the end of each leg. Survive the last night to win.",
	"Essence you don't spend on the road isn't lost. Whatever's left in your purse when a run ends goes into your Essence pool.",
]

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

static var _recent: Array = []   ## tips shown lately (this session), so they don't repeat back to back

var _t := 0.0
var _go: Button
var _bar: ColorRect
var _bar_bg: ColorRect
var _title: Label
var _root: VBoxContainer


## Every tip the player can see right now.
static func tip_pool() -> Array:
	var out: Array = TIPS.duplicate()
	for k in SPIRIT_TIPS:
		if Profile.banished.get(k, 0) > 0 or Profile.seen_boss(k):
			out.append(SPIRIT_TIPS[k])
	return out


static func pick_tip() -> String:
	var pool := tip_pool()
	var fresh := pool.filter(func(t): return not t in _recent)
	if fresh.is_empty():
		_recent.clear()
		fresh = pool
	# A tip about something just met is more useful than a general one.
	var met := fresh.filter(func(t): return not t in TIPS)
	var tip: String = (met if not met.is_empty() and randf() < 0.5 else fresh).pick_random()
	_recent.append(tip)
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
	var tip := Label.new()
	tip.text = pick_tip()
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 28)
	tip.add_theme_color_override("font_color", Style.FG)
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
