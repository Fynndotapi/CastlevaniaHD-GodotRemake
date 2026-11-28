# Debug render (not headless): godot --path godot --script res://tests/tools/soul_drop_render.gd -- <out_prefix>
# Loads stage00 (main.tscn), parks Soma, spawns one soul drop of each kind (bullet 38, guardian, enchant 60) around him and saves frames.
extends SceneTree
const MOMENTS := {6: "appear", 20: "fly", 40: "near", 70: "absorbed"}
var ticks := 0
var spawned := -1
var main: Node

func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

func _guardian() -> int:
	for r in SomaSouls.table():
		if SomaSouls.drop_kind(int(r.id)) == 1: return int(r.id)
	return 38

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	if spawned < 0:
		if ticks >= 40:
			var at := p.position
			SoulDrop.spawn(main.objs, at + Vector2(-140, -60), 38, p, func(_s, _p): pass)
			SoulDrop.spawn(main.objs, at + Vector2(150, -90), _guardian(), p, func(_s, _p): pass)
			SoulDrop.spawn(main.objs, at + Vector2(20, -170), 60, p, func(_s, _p): pass)
			spawned = ticks
		return false
	var k := ticks - spawned
	if MOMENTS.has(k):
		var args := OS.get_cmdline_user_args()
		var pre: String = args[0] if args.size() > 0 else "user://souldrop"
		root.get_texture().get_image().save_png("%s_%s.png" % [pre, MOMENTS[k]])
	return k > 80
