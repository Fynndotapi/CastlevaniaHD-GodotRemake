# Debug render (not headless): godot --path godot --script res://tests/tools/bone_pillar_render.gd -- <out prefix>
# Bone Pillar (docs/enemies/honeb.md): two stacks of 3 skulls (facing right / left): dormant frame 0, wake, mouth-open frames, a fireball, the lower skull killed
# (upper ones drop), the whole stack dying (7 parts of frame 21 fall and fade); nothing may be left 5 s after.
extends SceneTree
const FLOOR := 300.0
var f := 0
var stacks: Array = []
var shots: Array = []
var stage := Node2D.new()
var pre := "user://bonepillar"
var pl := Node2D.new()

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	var c := ColorRect.new()
	c.color = Color(0.3, 0.3, 0.3)
	c.size = Vector2(4000, 40)
	c.position = Vector2(-2000, FLOOR)
	c.z_index = -3999
	stage.add_child(c)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-100 * 3, -170 * 3)
	root.add_child(stage)
	pl.position = Vector2(5000, FLOOR)
	stage.add_child(pl)
	var json = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/honeb/enemy.json"))
	for i in 2:
		var e := EnemyBonePillar.new()
		e.param = 3
		e.position = Vector2(200 + 120 * i, FLOOR)
		e.facing = 1 if i == 0 else -1
		e.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR + 1.0
		e.spawn_shot = func(s) -> void:
			stage.add_child(s)
			shots.append(s)
		var all := [e]
		all.append_array(e.make_stack())
		for s in all:
			stage.add_child(s)
			s.setup("res://assets/enemies/honeb", json, pl)
		stacks.append(all)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		20: _snap("dormant")
		21: pl.position = Vector2(260, FLOOR)
		400: _snap("awake")
		700: _snap("fire")
		800:
			for st in stacks: st[0].kill()
		830: _snap("drop")
		900:
			for st in stacks:
				for s in st: if not s.dying and not s.removed: s.kill()
		903: _snap("dying0")
		930: _snap("dying1")
		2400:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyBonePillar or c is EnemyFireball))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
