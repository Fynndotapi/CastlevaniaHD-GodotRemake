# Debug render (not headless): godot --path godot --script res://tests/tools/gergoth_render.gd -- <out_prefix>
# Loads stage00_00 (main.tscn), parks Soma away from Gergoth and saves one crop per anim, root motion anchor off / on
# (rows "off" / "on"). The crop is 360x260 around the object origin (floor top y 368 = the red line drawn at the origin).
extends SceneTree
const ANIMS := [4, 0, 0x20, 5, 0x21, 0x22, 0x31, 0x33, 0x1c, 0x1e, 0x15, 0x18, 0x1a, 0x26]
var ticks := 0
var main: Node
var g: EnemyGergoth
var idx := 0
var mode := 0
var sheet: Image

func _find(n: Node) -> void:
	if n is EnemyGergoth:
		g = n
	for c in n.get_children():
		_find(c)

func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)
	sheet = Image.create(360 * ANIMS.size(), 260 * 2, false, Image.FORMAT_RGBA8)

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	if g == null:
		_find(main)
	p.position = Vector2(3250, 330); p.fx = 3250.0; p.fy = 330.0
	if ticks < 150:
		return false
	if ticks == 150:
		g.set_physics_process(false); g.set_process(false); g.jp.set_physics_process(false)
	var k := ticks - 150
	if k % 4 == 0:   # set the pose, wait for the frame, grab it next step
		var a: int = ANIMS[idx]
		g.jp.ground_anchor = mode == 1
		g.jp.play(a, true)
		for i in 20:
			g.jp.tick()
	elif k % 4 == 2:
		var img := root.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8)
		var o := g.get_global_transform_with_canvas().origin
		var r := Rect2i(int(o.x) - 180, int(o.y) - 200, 360, 260)
		img.fill_rect(Rect2i(int(o.x) - 200, int(o.y), 400, 1), Color.RED)
		sheet.blit_rect(img, r, Vector2i(360 * idx, 260 * mode))
		mode += 1
		if mode == 2:
			mode = 0
			idx += 1
	if idx >= ANIMS.size():
		var args := OS.get_cmdline_user_args()
		var pre: String = args[0] if args.size() > 0 else "user://gergoth"
		sheet.get_region(Rect2i(0, 0, 360 * 5, 520)).save_png(pre + "_s1.png")
		sheet.get_region(Rect2i(360 * 5, 0, 360 * 5, 520)).save_png(pre + "_s2.png")
		sheet.get_region(Rect2i(360 * 10, 0, 360 * 4, 520)).save_png(pre + "_s3.png")
		return true
	return false
