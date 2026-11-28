# Debug render (not headless): godot --path godot --script res://tests/tools/erase_wall_render.gd -- <out_prefix>
# Lays the six eraseWall pictures (00_08 base, 00_09 x3, 00_11 x2) on a grey ground at 0.4 scale, one at alpha 1 and one at the fade's alpha 0.5.
extends SceneTree
var ticks := 0

func _init() -> void:
	root.size = Vector2i(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.28, 0.3)
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var holder := Node2D.new()
	holder.scale = Vector2(0.4, 0.4)
	root.add_child(holder)
	var so := StageObjects.new()
	holder.add_child(so)
	var rows := [[0, 0, 0, 0], [3, 0, 0, 0], [3, 1, 0, 0], [3, 2, 0, 0], [7, 0, 0, 0], [7, 1, 0, 0]]
	var x := 40.0
	var y := 40.0
	for r in rows:
		var e := GimmickEraseWall.add_to(so, {"x": int(x), "y": int(y), "params": [r[0], r[1]]})
		if e.spr:
			x += e.spr.texture.get_width() + 40.0
			if x > 2400.0:
				x = 40.0
				y += 440.0
			if r[0] == 7 and r[1] == 1:
				e.message(true)
				e.update(0.0, []); e.update(1.5, [])

func _process(_d: float) -> bool:
	ticks += 1
	if ticks == 10:
		var args := OS.get_cmdline_user_args()
		var pre: String = args[0] if args.size() > 0 else "user://erase_wall"
		root.get_texture().get_image().save_png(pre + "_all.png")
	return ticks > 12
