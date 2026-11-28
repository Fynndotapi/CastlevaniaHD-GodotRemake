# Debug render (not headless): godot --path godot --script res://tests/tools/stage_walk_render.gd -- <stage> <out_prefix> x,y [x,y ...]
# Loads the stage through main.tscn, parks the player at each point (stage px) one after another and saves the view.
extends SceneTree
var ticks := 0
var main: Node
var pts: Array = []
var pre := "user://stage"
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	main = load("res://main/main.tscn").instantiate()
	main.stage_id = a[0]
	for i in range(2, a.size()):
		var s := a[i].split(",")
		pts.append(Vector2(float(s[0]), float(s[1])))
	pre = a[1]
	root.add_child(main)

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 10:
		return false
	var k := (ticks - 10) / 150
	if k >= pts.size():
		return true
	var q: Vector2 = pts[k]
	p.position = q; p.fx = q.x; p.fy = q.y
	if (ticks - 10) % 150 == 145:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, k])
	return false
