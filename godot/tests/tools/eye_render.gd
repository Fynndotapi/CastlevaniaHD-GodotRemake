# Debug render (not headless): godot --path godot --script res://tests/tools/eye_render.gd -- <out prefix>
# Peeping Eye (docs/enemies/eye.md): a dormant eye (param 0) woken by a target in the +-150 box, its chase with the tail, a wandering eye (param 2),
# and the death (per-update bursts, tail parts vanishing base -> tip); nothing may be left 5 s after.
extends SceneTree
var f := 0
var es: Array = []
var tgt := Node2D.new()
var stage := Node2D.new()
var pre := "user://eye"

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
	stage.scale = Vector2(4, 4)
	stage.position = Vector2(-80 * 4, -60 * 4)
	root.add_child(stage)
	tgt.position = Vector2(5000, 5000)
	stage.add_child(tgt)
	for i in 3:
		var e := EnemyEye.new()
		e.param = 2 if i == 2 else 0
		e.position = Vector2(140 + 120 * i, 150)
		stage.add_child(e)
		e.setup("res://assets/enemies/eye", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/eye/enemy.json")), tgt)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		20: _snap("dormant")
		24: tgt.position = es[0].position + Vector2(100, 40)
		40: _snap("wake")
		120: _snap("chase1")
		200: _snap("chase2")
		260: _snap("chase3")
		300:
			for e in es: e.kill()
		304: _snap("dead1")
		316: _snap("dead2")
		330: _snap("dead3")
		345: _snap("dead4")
		360: _snap("dead5")
		700:
			var left := stage.get_children().filter(func(c): return c is FxSprite or c is FxBlob or c is FxBurst or (c is EnemyEye and not c.removed))
			print("left: ", left.size())
			return true
	return false
