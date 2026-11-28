# Debug render (not headless): godot --path godot --script res://tests/tools/soma_soul_gergoth_render.gd -- <out_prefix>
# Soma's Gergoth soul beam draw (SO-G20, docs/attacks/soul/gergoth.md "Draw"): level 5 beam facing right (top) and left (bottom) against a stepped wall.
# Saves <prefix>_charge.png (0.7 s into the charge), _fire.png (3.2 s), _after.png (state 6, 0.2 s in).
extends SceneTree
var t := 0.0
var beams: Array = []
var shots := {"charge": 0.7, "fire": 3.2}
var done := {}

func _init() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.25, 0.3)
	bg.size = Vector2(1400, 800)
	bg.z_index = -3000
	root.add_child(bg)
	for spec in [[Vector2(180, 200), 1, 820.0], [Vector2(1220, 520), -1, 580.0]]:
		var wx: float = spec[2]
		var wall := ColorRect.new()
		wall.color = Color(0.35, 0.3, 0.25)
		wall.size = Vector2(60, 220)
		wall.position = Vector2(wx if spec[1] > 0 else wx - 60.0, spec[0].y - 110.0)
		wall.z_index = -2000
		root.add_child(wall)
		var g := SomaSoulGergoth.new()
		g.rng.seed = 11
		g.setup_soul(5, spec[1], 10.0)
		g.place(spec[0] - Vector2(32.0 * spec[1], -16.0))
		var f: int = spec[1]
		g.is_solid = func(p): return (p.x >= wx and absf(p.y - spec[0].y) < 110.0 and (p.y < spec[0].y + 4.0 or p.x >= wx + 60.0)) if f > 0 else (p.x <= wx and absf(p.y - spec[0].y) < 110.0 and (p.y < spec[0].y + 4.0 or p.x <= wx - 60.0))
		root.add_child(g)
		beams.append(g)

func _physics_process(dt: float) -> bool:
	t += dt
	for b in beams:
		if is_instance_valid(b) and b.state == 4 and b.fire_t > 1.9:
			b.fire_t = 2.1
	if not done.has("after") and beams[0].state == 6 and beams[0].linger_t > 0.2:
		done["after"] = true
		_save("after")
	for k in shots:
		if t >= shots[k] and not done.has(k):
			done[k] = true
			_save(k)
	return t > 8.0 or done.has("after")

func _save(k: String) -> void:
	var args := OS.get_cmdline_user_args()
	var pre: String = args[0] if args.size() > 0 else "user://sgr"
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, k])
	print("saved ", k, " at ", t, " states ", beams[0].state, " ", beams[1].state)
