# Debug render (not headless): godot --path godot --script res://tests/tools/bat_render.gd -- <out prefix>
# Bat (docs/enemies/armc02.md): two copies (facing right / left) hanging from a ceiling line, then woken (target in the wake box), the fly
# anim over a few frames, a fade out of the spawn room, and the death (SE only: the exe bat has no death effect); nothing may be left 5 s after.
extends SceneTree
const CEIL := 100.0
var f := 0
var bs: Array = []
var ts: Array = []
var stage := Node2D.new()
var pre := "user://bat"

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
	c.position = Vector2(-2000, CEIL - 40)
	c.z_index = -3999
	stage.add_child(c)
	stage.scale = Vector2(4, 4)
	stage.position = Vector2(-100 * 4, -60 * 4)
	root.add_child(stage)
	for i in 2:
		var t := Node2D.new()
		t.position = Vector2(5000, 5000)
		stage.add_child(t)
		ts.append(t)
		var b := EnemyBat.new()
		b.position = Vector2(180 + 160 * i, CEIL)
		b.facing = 1 if i == 0 else -1
		b.hit = null
		stage.add_child(b)
		b.setup("res://assets/enemies/armc02", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/armc02/enemy.json")), t)
		bs.append(b)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		20: _snap("hang")
		24:
			for i in bs.size():
				ts[i].position = bs[i].position + Vector2(60 * bs[i].facing, 60)
		34: _snap("wake1")
		44: _snap("wake2")
		80: _snap("fly0")
		86: _snap("fly1")
		92: _snap("fly2")
		98: _snap("fly3")
		104: _snap("fly4")
		300:
			for b in bs: b.kill()
		301: _snap("dead")
		304: _snap("dead2")
		600:
			var left := stage.get_children().filter(func(c): return c is EnemyBat and not c.removed)
			print("left: ", left.size())
			return true
	return false
