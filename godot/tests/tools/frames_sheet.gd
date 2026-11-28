# Debug render (not headless): godot --path godot --script res://tests/tools/frames_sheet.gd -- <opd dir res://...> <out.png> <first> <last> [palette_offset]
# Draws frames first..last of an OPD folder through its palette material on a grey background (to find a sprite by eye).
extends SceneTree
var ticks := 0
var out := ""
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var dir: String = a[0]
	out = a[1]
	var first := int(a[2]); var last := int(a[3])
	var pal := int(a[4]) if a.size() > 4 else 0
	var data = JSON.parse_string(FileAccess.get_file_as_string(dir + "/object.json"))
	var bg := ColorRect.new(); bg.color = Color(0.45, 0.38, 0.3); bg.size = Vector2(1280, 720); root.add_child(bg)
	var x := 10.0; var y := 10.0; var rowh := 0.0
	for i in range(first, last + 1):
		var f = data.frames[i]
		if f.w == 0 or f.h == 0: continue
		var s := Sprite2D.new()
		s.texture = load(dir + "/" + f.png)
		var m := OpdLoader.make_material(dir)
		m.set_shader_parameter("palette_offset", pal)
		s.material = m
		s.centered = false
		s.scale = Vector2(3, 3) if f.h < 80 else Vector2(1, 1)
		if x + f.w * s.scale.x > 1270: x = 10.0; y += rowh + 10.0; rowh = 0.0
		s.position = Vector2(x, y)
		root.add_child(s)
		var l := Label.new(); l.text = str(i); l.position = Vector2(x, y + f.h * s.scale.y); l.add_theme_font_size_override("font_size", 12); root.add_child(l)
		x += f.w * s.scale.x + 12.0
		rowh = maxf(rowh, f.h * s.scale.y + 14.0)
func _process(_d: float) -> bool:
	ticks += 1
	if ticks == 6:
		root.get_texture().get_image().save_png(out)
	return ticks > 8
