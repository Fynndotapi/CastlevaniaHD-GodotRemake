# Debug render (not headless): godot --path godot --script res://tests/tools/succ_render.gd -- <out prefix>
# Yorick (docs/enemies/succ.md): walk, toss, kick (skull in flight), skull break -> headless hops + blind walk, death + 5 s, both facings; nothing may be left.
extends SceneTree
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://succ"
var pl := Node2D.new()

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.4, 0.4, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-100 * 3, -100 * 3)
	root.add_child(stage)
	pl.position = Vector2(5000, 300)
	stage.add_child(pl)
	for i in 2:
		var e := EnemyYorick.new()
		e.position = Vector2(300 + 250 * i, 300)
		e.facing = 1 if i == 0 else -1
		e.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
		e.on_ground = func() -> bool: return e.position.y >= 300.0
		e.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(e)
		e.setup("res://assets/enemies/succ", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/succ/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	for e in es:
		if e.state != EnemyYorick.S_DEAD and e.position.y > 300.0:
			e.position.y = 300.0
	match f:
		60: _snap("walk")
		90: _snap("toss")
		400:
			for e in es:
				pl.position = e.position + Vector2(e.facing * 100, 0)
		520: _snap("kick")
		560: _snap("kick2")
		700:
			pl.position = Vector2(5000, 300)
			for e in es:
				if e.skull != null and is_instance_valid(e.skull): e.skull.destroy()
		730: _snap("puff")
		760: _snap("hop")
		1100: _snap("blind")
		1500:
			for i in es.size():
				es[i].position = Vector2(300 + 250 * i, 300)
				pl.position = es[0].position + Vector2(-60, 0)
			for e in es: e.receive_hit(60.0, 0)
			for e in es: e.kill()
		1505: _snap("dead00")
		1520:
			_snap("dead_a")
			print("parts ", es[0].death.p, es[0].death.v, es[0].death.alpha, es[0].state)
		1540: _snap("dead_b")
		1510: _snap("dead0")
		1580: _snap("dead1")
		2100:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyYorick))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
