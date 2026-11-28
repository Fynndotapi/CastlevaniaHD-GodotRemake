# Debug render (not headless): godot --path godot --script res://tests/tools/gergoth_beam_render.gd -- <out_prefix>
# Real main.tscn: wakes Gergoth, forces the laser (state 8) and saves the view when the beam is live.
extends SceneTree
var ticks := 0
var main: Node
var g: EnemyGergoth
var fired := 0

func _find(n: Node) -> void:
	if n is EnemyGergoth:
		g = n
	for c in n.get_children():
		_find(c)

func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	if g == null:
		_find(main)
	p.position = Vector2(3200, 330); p.fx = 3200.0; p.fy = 330.0
	if ticks == 60:
		g.receive_hit(1.0)
	if ticks > 60 and g.state == EnemyGergoth.S_IDLE and fired == 0:
		fired = ticks
		g.facing = -1
		g._enter(EnemyGergoth.S_LASER)
	if fired > 0 and g.beams_n > 0:
		var args := OS.get_cmdline_user_args()
		root.get_texture().get_image().save_png("%s_beam.png" % (args[0] if args.size() > 0 else "user://gb"))
		print("beam shot at tick ", ticks)
		return true
	return ticks > 1500
