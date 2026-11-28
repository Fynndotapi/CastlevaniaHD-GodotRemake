# Debug render (not headless): godot --path godot --script res://tests/tools/chest_render.gd -- <out prefix>
# treasureBox (docs/gimmicks/treasureBox.md): rows = closed / glint palette / open (anim end) / open_end for types 0..6; right column = boss chest fading in (1 s) and mid-fall.
extends SceneTree
var f := 0
var so := StageObjects.new()
var cs: Array = []
var boss: GimmickChest
var pre := "user://chest"

func _chest(type: int, pos: Vector2) -> GimmickChest:
	var o := {"x": int(pos.x), "y": int(pos.y), "mode": 0, "fields": {"type": type, "p1": 0, "p2": -1, "p3": -1, "pairs": []}}
	var c := GimmickChest.add_to(so, o)
	c.z_index = 1
	return c

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	root.add_child(so)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.size = Vector2(1280, 720)
	bg.z_index = -5
	so.add_child(bg)
	for row in 4:
		for t in 7:
			if t == GimmickChest.BOSS:
				continue
			var c := _chest(t, Vector2(80 + t * 120, 110 + row * 130))
			c.set_dormant(false)
			cs.append([c, row])
	boss = _chest(GimmickChest.BOSS, Vector2(1000, 100))
	boss.fall_target = 500.0
	boss.appear()

func _physics_process(dt: float) -> bool:
	f += 1
	for e in cs:
		var c: GimmickChest = e[0]
		var row: int = e[1]
		if f == 2:
			if row == 1:
				c._set_palette(true)
			elif row == 2:
				c._play(c.anim_base() + 1)
			elif row == 3:
				c._play(c.anim_base() + 3)
	if f == 100:
		root.get_texture().get_image().save_png("%s_a.png" % pre)
	if f == 150:
		root.get_texture().get_image().save_png("%s_b.png" % pre)
	return f > 160
