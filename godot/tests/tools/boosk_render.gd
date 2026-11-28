# Debug render (not headless): godot --path godot --script res://tests/tools/fountain_render.gd -- <out_prefix>
# Loads stage00_00 (main.tscn), parks Soma on the first book fountain (320, 2352) and saves the view after the intro anim and
# a spin phase (book anim 4 -> anim 1 loop above the pedestal).
extends SceneTree
const MOMENTS := {120: "a", 360: "b", 600: "c", 900: "d", 1200: "e"}
var ticks := 0
var main: Node

func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	p.position = Vector2(2912, 1330); p.fx = 2912.0; p.fy = 1330.0; p.vel = Vector2.ZERO
	if MOMENTS.has(ticks):
		var args := OS.get_cmdline_user_args()
		var pre: String = args[0] if args.size() > 0 else "user://boosk"
		root.get_texture().get_image().save_png("%s_%s.png" % [pre, MOMENTS[ticks]])
	return ticks > 1210
