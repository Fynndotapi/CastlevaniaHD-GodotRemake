# Debug render (not headless): godot --path godot --script res://tests/tools/maria_yoko_attacks_render.gd -- <maria|yoko|charlotte|shanoa> <out prefix> [label ...]
# M2/22 step 12 for Maria (Doves, Qing Long, Zhu Que, Bai Hu, Hymn, Xuan Wu) and Yoko (staff, Holy Flames, Blue Splash, Holy Lightning): every attack cast at level 5 (spells; staff at X),
# both facings, a hit dummy at x 480 (red). Snapshots at 0.1 / 0.3 / 0.6 / 1 / 1.5 / 2 / 3 s, then the objects are left alone until 8 s and the leftover node count is printed
# (the caster stays; every effect must have freed itself). Hold of RB (Xuan Wu) lasts 1.5 s. Images: <prefix>_<label>_<r|l>_<time>.png
extends SceneTree
const Rig := preload("res://tests/tools/char_attack_rig.gd")

var char_id := 9
var pre := "user://attack"
var only: Array = []
var queue: Array = []
var cur: Array = []      # [label, kind, id, facing]
var rig: Dictionary = {}
var base := 0
var f := 0

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	MenuInput.setup()
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		char_id = {"yoko": 8, "charlotte": 7, "shanoa": 6}.get(a[0], 9)
	if a.size() > 1:
		pre = a[1]
	for i in range(2, a.size()):
		only.append(a[i])
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.3, 0.38)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(480, Rig.FLOOR - 90)
	cam.zoom = Vector2(1.2, 1.2)
	root.add_child(cam)
	for e in Rig.attacks(char_id):
		if only.is_empty() or e[0] in only:
			queue.append([e[0], e[1], e[2], 1])
			queue.append([e[0], e[1], e[2], -1])

func _snap(tag: String) -> void:
	root.get_texture().get_image().save_png("%s_%s_%s_%s.png" % [pre, cur[0], "r" if cur[3] > 0 else "l", tag])

func _physics_process(_d: float) -> bool:
	if cur.is_empty():
		if queue.is_empty():
			return true
		cur = queue.pop_front()
		rig = Rig.make(root, char_id, cur[3])
		var fl := ColorRect.new()
		fl.color = Color(0.5, 0.4, 0.3)
		fl.position = Vector2(0, Rig.FLOOR)
		fl.size = Vector2(960, 60)
		rig.world.add_child(fl)
		var near := {"doves": 60.0, "staff": 24.0, "holy_flames": 12.0, "tome_stand": 30.0, "tome_crouch": 30.0, "tome_air": 30.0, "glyph_stand": 40.0, "glyph_crouch": 40.0, "glyph_air": 40.0}   # short reach (Doves 72 px, the staff box x 8..28, the flames within 5 px of her): the dummy stands close
		if near.has(cur[0]):
			rig.dummy.position.x = rig.p.position.x + float(near[cur[0]]) * cur[3]
		base = rig.world.get_child_count()
		f = -8   # eight frames to settle the kit and take the stance
		return false
	f += 1
	var p: Player = rig.p
	if f == 90 and cur[1] == "rb":
		p.skill.script_held = false
	if f < 0:
		Rig.stance(rig, cur[2] if cur[1] == "x" else 0, f == -1)
	match f:
		0:
			var ok := Rig.cast(rig, cur[1], cur[2], 5)
			if not ok:
				print("attack ", cur[0], " facing ", cur[3], ": cast REFUSED")
		6: _snap("0.1s")
		18: _snap("0.3s")
		36: _snap("0.6s")
		60: _snap("1s")
		90: _snap("1.5s")
		120: _snap("2s")
		180: _snap("3s")
		480:
			var left := 0
			for c in rig.world.get_children():
				if c != p and c != rig.dummy and c.get_index() >= base:
					left += 1
					print("  leftover: ", c.get_class(), " ", c.get_script().resource_path.get_file() if c.get_script() else "")
			print("attack ", cur[0], " facing ", cur[3], ": dummy hits ", rig.dummy.hits, ", leftover nodes after 8 s: ", left)
			rig.world.queue_free()
			cur = []
	return false
