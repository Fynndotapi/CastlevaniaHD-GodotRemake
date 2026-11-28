# Debug render (not headless): godot --path godot --fixed-fps 60 --script res://tests/tools/shanoa_dlc_glyph_render.gd -- <out_prefix>
# Shanoa DLC glyph checklist step 12 (docs/attacks/glyph/globus.md, acerbatus.md, luminatio.md, grando.md GR-S1): four panels (Globus bouncing in a room, Acerbatus
# facing right + left, Luminatio orbit, Grando lance shattering into six shards) shot at 0.6 / 1.2 / 1.8 / 2.6 s into <prefix>_<n>.png (960 x 540).
# Second user arg `grando`: only the Grando panel at x2, shot 0.05 / 0.3 / 0.8 / 3.0 s after the shatter (GR-S1).
extends SceneTree
const TILE := 16
var frames := 0
var t := 0.0
var shots_done := 0
var panels: Array = []
var grando: ShanoaGlyphShot
var shot_times := [0.6, 1.2, 1.8, 2.6]
var only_grando := false
var shatter_at := -1.0

class Room extends Node2D:
	var h: StageHit
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 480, 270), Color(0.12, 0.12, 0.18))
		for ty in h.h:
			for tx in h.w:
				if h.type_at(tx, ty) == 3:
					draw_rect(Rect2(tx * TILE, ty * TILE, TILE, TILE), Color(0.35, 0.3, 0.25))

func _stage(floor_row: int, wall_col: int, ceil_row: int) -> StageHit:
	var h := StageHit.new()
	h.w = 30; h.h = 17
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		if floor_row >= 0:
			h.data[(floor_row * h.w + tx) * 2 + 1] = 3
		if ceil_row >= 0:
			h.data[(ceil_row * h.w + tx) * 2 + 1] = 3
	if wall_col >= 0:
		for ty in h.h:
			h.data[(ty * h.w + wall_col) * 2 + 1] = 3
	return h

func _wire(s, h: StageHit) -> void:
	s.is_solid = h.point
	s.stage_hit = h
	s.type_at = func(p: Vector2) -> int: return h.type_at(int(floor(p.x)) >> 4, int(floor(p.y)) >> 4)

func _panel(ox: float, oy: float, h: StageHit) -> Room:
	var r := Room.new()
	r.h = h
	r.position = Vector2(ox, oy)
	root.add_child(r)
	return r

func _initialize() -> void:
	only_grando = OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "grando"
	if only_grando:
		var hG := _stage(15, -1, -1)
		var pg := _panel(-150, -200, hG)
		pg.scale = Vector2(2, 2)
		grando = ShanoaGlyphShot.new()
		grando.setup_glyph(ShanoaGlyphShot.GRANDO, 1, 5.0, Vector2(40, 190))
		grando.is_solid = hG.point
		pg.add_child(grando)
		return
	var hA := _stage(15, 27, 1)
	var pa := _panel(0, 0, hA)
	for g in ShanoaDlcShot.make_cast(ShanoaDlcShot.GLOBUS, 1, 5.0, Vector2(60, 150), 4):
		_wire(g, hA)
		pa.add_child(g)
	var pb := _panel(480, 0, _stage(-1, -1, -1))
	for dirn in [1, -1]:
		var a: ShanoaDlcShot = ShanoaDlcShot.make_cast(ShanoaDlcShot.ACERBATUS, dirn, 5.0, Vector2(240 - 100 * dirn, 70 + 100 * (1 if dirn < 0 else 0)), 0)[0]
		_wire(a, pb.h)
		pb.add_child(a)
	var pc := _panel(0, 270, _stage(-1, -1, -1))
	for l in ShanoaDlcShot.make_cast(ShanoaDlcShot.LUMINATIO, 1, 5.0, Vector2(150, 140), 0):
		_wire(l, pc.h)
		pc.add_child(l)
	var hD := _stage(15, -1, -1)
	var pd := _panel(480, 270, hD)
	grando = ShanoaGlyphShot.new()
	grando.setup_glyph(ShanoaGlyphShot.GRANDO, 1, 5.0, Vector2(40, 190))
	grando.is_solid = hD.point
	pd.add_child(grando)

func _process(d: float) -> bool:
	frames += 1
	t += d
	if grando != null and is_instance_valid(grando) and grando.state == 2 and t > 1.4:
		grando.on_hit(null)   # shatter on a hit: six shards
		shatter_at = t
		if only_grando:
			shot_times = [t + 0.05, t + 0.3, t + 0.8, t + 3.0]
		grando = null
	if shots_done < shot_times.size() and t >= shot_times[shots_done]:
		var args := OS.get_cmdline_user_args()
		var out: String = (args[0] if args.size() > 0 else "user://shanoa_dlc") + "_%d.png" % shots_done
		root.get_texture().get_image().save_png(out)
		print("saved ", out, " at t=", snappedf(t, 0.01))
		shots_done += 1
	return shots_done >= shot_times.size()
