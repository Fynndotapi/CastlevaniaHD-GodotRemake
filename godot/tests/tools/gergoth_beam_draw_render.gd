# Debug render (not headless): godot --path godot --script res://tests/tools/gergoth_beam_draw_render.gd -- <out_prefix>
# The beam object's draw (docs/enemies/gergoth.md "Beam draw" / "Beam charge effect"), on a grey backdrop with a player-sized box for scale:
# row 1 Gergoth laser facing left (k = -1, charge strip on), row 2 facing right (k = +1), row 3 Dracula's aim normalize(1, 0.5) (k = +1, no charge strip).
# Saves <prefix>_charge.png (1.2 s into the charge), _grow.png (0.25 s after the shot), _hold.png (0.8 s), _fade.png (1.7 s: Gergoth's stop at
# 70 ticks + 0.5 s), _after.png (2.4 s: after-glow).
extends SceneTree
var t := 0.0
var beams: Array = []
var shots := {"charge": 1.2, "grow": 2.75, "hold": 3.3, "fade": 4.2, "after": 4.9}
var done := {}

func _init() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.25, 0.3)
	bg.size = Vector2(1400, 800)
	bg.z_index = -3000
	root.add_child(bg)
	for y in [180.0, 400.0, 560.0]:
		var box := ColorRect.new()   # 32 x 64 player-sized box for scale
		box.color = Color(0.1, 0.6, 0.2)
		box.size = Vector2(32, 64)
		box.position = Vector2(640, y - 48)
		box.z_index = 0
		root.add_child(box)
	_mk(Vector2(1200, 150), Vector2(-1, 0), -1, true)
	_mk(Vector2(160, 370), Vector2(1, 0), 1, true)
	var d := _mk(Vector2(120, 470), Vector2(1, 0.5).normalized(), 1, false)
	d.hold_t = 2.0   # Dracula: S5 stops it 2.0 s after the shot

func _mk(at: Vector2, d: Vector2, k: int, tc: bool) -> EnemyGergothBeam:
	var b := EnemyGergothBeam.new()
	b.position = at
	b.dir = d
	b.k = k
	b.trace_charge = tc
	root.add_child(b)
	b.start_charge()
	beams.append(b)
	return b

func _physics_process(dt: float) -> bool:
	t += dt
	if t >= 2.5 and not done.has("fire"):
		done["fire"] = true
		for b in beams:
			b.fire()
	for k in shots:
		if t >= shots[k] and not done.has(k):
			done[k] = true
			var args := OS.get_cmdline_user_args()
			var pre: String = args[0] if args.size() > 0 else "user://gbd"
			root.get_texture().get_image().save_png("%s_%s.png" % [pre, k])
			print("saved ", k, " at ", t)
	return t > 5.2
