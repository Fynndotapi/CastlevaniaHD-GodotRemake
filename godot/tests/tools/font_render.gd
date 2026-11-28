# Debug render (not headless): godot --path godot --script res://tests/tools/font_render.gd -- <out.png> [font name]
# Draws sample words in a bitmap font at several sizes on a dark background, to inspect glyph bottoms.
extends SceneTree
var ticks := 0

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var fname: String = args[1] if args.size() > 1 else "mlscv"
	var f: Font = load("res://assets/ui/fonts/%s.fnt" % fname)
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.05, 0.2); bg.size = Vector2(1280, 720); root.add_child(bg)
	var y := 10
	for sz in [38, 26]:
		for t in ["GOOD Gold Offensive Gear", "Play Time Kills gypq OCQS"]:
			var l := Label.new(); l.text = t; l.position = Vector2(10, y)
			l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", sz)
			root.add_child(l); y += sz + 14

func _process(_d: float) -> bool:
	ticks += 1
	if ticks == 10:
		var args := OS.get_cmdline_user_args()
		root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "user://font.png")
	return ticks > 12
