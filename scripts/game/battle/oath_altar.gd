extends "res://scripts/game/battle/ember_wall.gd"
## Oath of the Red Altar: a small red altar like Robert's rises across a random
## trail when each wave starts. Spirits stop and chew through it like a weak
## Ember Wall (Defs.ALTAR_WALL_HP of a level-1 wall's hp, no embers). While it
## stands, hits on the fire are weaker; once broken, stronger until the wave
## ends (Battle reads `broken`). It's cleared after every wave.

var oath_altar := true   ## lets the battle tell it from a real Ember Wall


func _set_level(_l: int) -> void:
	level = 1
	max_hp = Defs.WALL[0]["hp"] * Defs.ALTAR_WALL_HP
	hp = max_hp


func level_up() -> void:
	pass   # not a wall Char can build on


func chew(amount: float) -> void:
	var was := broken
	super(amount)
	if broken and not was:
		AudioDirector.play_sfx("altar_break", -4.0, 0.05)
		battle.add_fx_text(world, Color("#e8423a"), "Altar broken")


func _process(delta: float) -> void:
	_t += delta
	_hit = maxf(0.0, _hit - delta)
	position = board.proj(world)
	if broken:
		_crumble += delta
		if _crumble > 0.6:
			queue_free()
	queue_redraw()   # no embers: it only blocks


## A squat red stone altar with a gold flame on top.
func _draw() -> void:
	var a := 1.0 - (clampf(_crumble / 0.6, 0.0, 1.0) if broken else 0.0)
	var vs: float = board.view_scale
	var red := Color("#7a1218").lerp(Color("#ff8a7a"), _hit * 4.0)
	var glow := 0.6 + 0.3 * sin(_t * 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 30.0 * vs, Color(0.9, 0.2, 0.15, 0.2 * a * glow))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var sink := Vector2(0, 14.0 * (1.0 - a))
	var w := 16.0 * vs
	var h := 22.0 * vs
	draw_colored_polygon(PackedVector2Array([Vector2(-w, 0) + sink, Vector2(w, 0) + sink,
		Vector2(w * 0.75, -h) + sink, Vector2(-w * 0.75, -h) + sink]), Color(red, a))
	draw_rect(Rect2(Vector2(-w * 0.95, -h - 4.0 * vs) + sink, Vector2(w * 1.9, 4.0 * vs)), Color(Color("#a3121c"), a))
	draw_line(Vector2(-w * 0.5, -h * 0.5) + sink, Vector2(w * 0.5, -h * 0.5) + sink, Color(Color("#e8c66a"), a * 0.8), 1.5)
	var f := Vector2(0, -h - 10.0 * vs) + sink
	draw_circle(f, 5.0 * vs * (0.85 + 0.15 * sin(_t * 7.0)), Color(Color("#ffc94a"), a * glow))
	draw_circle(f, 2.0 * vs, Color(1, 1, 1, a * 0.8))
	draw_polyline(PackedVector2Array([Vector2(-w, 0) + sink, Vector2(-w * 0.75, -h) + sink, Vector2(w * 0.75, -h) + sink, Vector2(w, 0) + sink]), Color("#2a0608", a), 1.5)
	if not broken and hp < max_hp:
		var top := Vector2(-16, -h - 24.0 * vs)
		draw_rect(Rect2(top, Vector2(32, 4)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top, Vector2(32 * hp / max_hp, 4)), Color("#e8423a"))
