# Debug render (not headless): godot --path godot --script res://tests/tools/search_light_render.gd -- <out prefix>
# SearchLight (docs/gimmicks/SearchLight.md): both lamps at 0 / 30 / 60 deg and the crossing with glow records, effects and the 1 s fade.
extends SceneTree
var f := 0
var so := Node2D.new()
var a: GimmickSearchLight
var b: GimmickSearchLight
var pre := "user://searchlight"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.15, 0.2)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-500, -500)
	bg.z_index = -4000
	root.add_child(bg)
	so.scale = Vector2(0.45, 0.45)
	so.position = Vector2(-380, -330)
	root.add_child(so)
	a = GimmickSearchLight.add_to(so, {"x": 1344, "y": 1952, "params": [4294967295]})
	b = GimmickSearchLight.add_to(so, {"x": 2624, "y": 1952, "params": [1]})
	a.manual = true
	b.manual = true
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.3, 0.25, 0.2)
	floor_r.size = Vector2(2000, 40)
	floor_r.position = Vector2(1000, 1952)
	floor_r.z_index = -3999
	so.add_child(floor_r)

func _physics_process(_d: float) -> bool:
	f += 1
	var deg := {10: 0.0, 40: 30.0, 70: 60.0}
	if deg.has(f):
		a.set_angle(deg_to_rad(deg[f]))
		b.set_angle(deg_to_rad(deg[f]))
	if f in [30, 60, 100, 130]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	return f > 135
