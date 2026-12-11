extends "res://scripts/game/events/fog_event.gd"
## Road event: A Weeping in the Mist (once per run, legs 2-3, after the Fog
## Cloud). Seek her out: a two-wave fight before the night (Mist Wisps, then
## Moira, the Mist Mother), then the Mist dice and Oaths and a heal. Hurry
## past: no fight, but every spirit tonight is faster.

var mist_fight := false   ## read by the run screen: fight Moira before the night


func _ready() -> void:
	_build("A Weeping in the Mist", MIST, "The fog is back, thicker than before. Somewhere inside it, someone is weeping.", [
		["Seek Her Out", "Follow the weeping into the fog. Two waves before the night, then she may leave you a gift of the mist (+%d flame after)."
			% roundi(Defs.MIST_HEAL), _seek],
		["Hurry Past", "Drive on and don't look back. The mist follows: every spirit tonight is %d%% faster."
			% roundi((Defs.MIST_HURRY - 1.0) * 100.0), _hurry],
	])


func _seek() -> void:
	mist_fight = true
	AudioDirector.play_sfx("moira_arrive", -4.0)
	_result("A tall shape stands weeping in the road, her children drifting round her. The mist turns toward your camp.",
		true, "Defend the Camp", "Two waves: Mist Wisps, then Moira, the Mist Mother.")


func _hurry() -> void:
	Run.mist_hurry = true
	_result("The wheels rattle on. Behind you the weeping stops, and the mist begins to follow.")


## The foggy road, with a tall veiled shape weeping far down it.
func _draw_art(ci: CanvasItem, sz: Vector2, time: float) -> void:
	super._draw_art(ci, sz, time)
	var p := Vector2(sz.x * 0.5 + 18.0, sz.y * 0.42 - 40.0 + sin(time * 0.9) * 3.0)
	var veil := PackedVector2Array([p + Vector2(0, -26), p + Vector2(-14, -20), p + Vector2(-22, 4), p + Vector2(-26, 30),
		p + Vector2(-12, 26), p + Vector2(0, 32), p + Vector2(12, 26), p + Vector2(26, 30), p + Vector2(22, 4), p + Vector2(14, -20)])
	for r in [44.0, 32.0]:
		ci.draw_circle(p, r, Color(MIST, 0.07))
	ci.draw_colored_polygon(veil, Color(Color("#7f97c9"), 0.55))
	ci.draw_circle(p + Vector2(0, -2), 14.0, Color(Color("#a9c4ee"), 0.8))
	ci.draw_arc(p + Vector2(0, -6), 13.0, PI + 0.3, TAU - 0.3, 12, Color(Color("#d8dde8"), 0.8), 1.5, true)
	for side in [-1.0, 1.0]:   # closed eyes, and tears
		ci.draw_arc(p + Vector2(side * 5.0, -2.0), 2.6, 0.2, PI - 0.2, 6, Color("#1c2440"), 1.2, true)
		ci.draw_line(p + Vector2(side * 6.0, 1.0), p + Vector2(side * 6.0, 7.0), Color(1, 1, 1, 0.6), 1.0, true)
	_soft(ci, p + Vector2(0, 34), Vector2(70.0, 12.0), 0.12)
