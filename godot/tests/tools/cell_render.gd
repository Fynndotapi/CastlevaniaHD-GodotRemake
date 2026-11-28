# Debug render (not headless): godot --path godot --script res://tests/tools/cell_render.gd -- <out prefix>
# cell: types 0..5 live (jelly), then mid-burst after a player hit (types 0..2) / an enemy region (types 3..5).
extends SceneTree
var f := 0
var pre := "user://cell"
var cells: Array = []
var so: Node2D
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	SePlayer.enabled = false
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.05, 0.08)
	bg.size = Vector2(2000, 2000)
	bg.z_index = -4000
	root.add_child(bg)
	so = Node2D.new()
	root.add_child(so)
	var x := 80.0
	for t in 6:
		var c := GimmickCell.add_to(so, Vector2(x + GimmickCell.SIZES[t] * 0.5, 160 if t < 3 else 460), t)
		c.set_physics_process(false)
		cells.append(c)
		x += GimmickCell.SIZES[t] + 60.0
		if t == 2: x = 80.0
	root.size = Vector2i(1280, 720)
func _step(n: int) -> void:
	for c in cells:
		if is_instance_valid(c):
			for i in n: c.step(1.0 / 60.0)
func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])
func _physics_process(_d: float) -> bool:
	f += 1
	if f == 3: _step(150)
	elif f == 15: _shot("live")
	elif f == 16:
		for c in cells:
			if c.type < 3: c.take_hit(10.0, null)
			else: c.take_enemy_region(c.position + Vector2(-80, 0), Vector2(200, 0))
		_step(12)
	elif f == 30: _shot("burst")
	return f > 32
