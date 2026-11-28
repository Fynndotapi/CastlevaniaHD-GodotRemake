# Debug render (not headless): godot --path godot --script res://tests/tools/asyu_frames_render.gd -- <out png>
# Contact sheet of the asyu OPD frames (docs/enemies/asyu.md): every frame on a grey ground line with its index, to read part layout and pivots.
extends SceneTree
const DIR := "res://assets/enemies/boss_asyu"

func _init() -> void:
	var out := "user://asyu_frames.png"
	var first := 0
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: first = int(a[1])
	var data = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/object.json"))
	var mat := OpdLoader.make_material(DIR)
	var bg := ColorRect.new()
	bg.color = Color(0.35, 0.35, 0.4)
	bg.size = Vector2(1900, 1400)
	root.add_child(bg)
	var cols := 16
	for k in range(0, 112):
		var i: int = first + k
		if i >= data.frames.size(): break
		var f = data.frames[i]
		if f.png == null: continue
		var cx: int = 60 + (k % cols) * 116
		var cy: int = 110 + int(k / cols) * 130
		var s := Sprite2D.new()
		s.texture = load(DIR + "/" + f.png)
		s.material = mat
		s.centered = false
		s.position = Vector2(cx + int(f.ox), cy + int(f.oy))
		root.add_child(s)
		var l := Label.new()
		l.text = str(i)
		l.position = Vector2(cx - 10, cy + 6)
		l.add_theme_font_size_override("font_size", 12)
		root.add_child(l)
		var dot := ColorRect.new()
		dot.color = Color(1, 0, 0)
		dot.size = Vector2(3, 3)
		dot.position = Vector2(cx - 1, cy - 1)
		root.add_child(dot)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit(0)
