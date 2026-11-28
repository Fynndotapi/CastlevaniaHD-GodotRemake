# Debug render (not headless): godot --path godot --script res://tests/tools/thdm_render.gd -- <out prefix>
# Thunder Demon (docs/enemies/thdm.md): two copies (facing right / left of their player) shown through every jnt anim 0..11, a hidden one
# appearing (lightning arcs, 2 s fade in), the thunderbolt, the dive kick, and death (anim 6, arcs, husk dissolve); nothing may be left 5 s after.
extends SceneTree
var f := 0
var ms: Array = []
var ps: Array = []
var stage := Node2D.new()
var pre := "user://thdm"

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
	root.add_child(stage)
	var cam := Camera2D.new()
	cam.position = Vector2(410, 260)
	cam.zoom = Vector2(1.6, 1.6)
	stage.add_child(cam)
	for i in 3:
		var t := Node2D.new()
		t.position = Vector2(150 + 260 * i + (90 if i == 0 else (-90 if i == 1 else 250)), 330)
		stage.add_child(t)
		ps.append(t)
		var m := EnemyThunderDemon.new()
		m.position = Vector2(150 + 260 * i, 300)
		m.param = 1 if i == 2 else 0
		m.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(m)
		m.setup("res://assets/enemies/thdm00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/thdm00/enemy.json")), t)
		ms.append(m)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _hold(anim: int) -> void:   # the first two: a still jnt anim, facing their player
	for i in 2:
		var m: EnemyThunderDemon = ms[i]
		m.state = EnemyThunderDemon.S_BRAKE
		m.vel = Vector2.ZERO
		m.position = Vector2(150 + 260 * i, 300)
		m.facing = 1 if i == 0 else -1   # both facings side by side
		m.jp.play(anim, true)
		m._place_sprite()

func _physics_process(_d: float) -> bool:
	f += 1
	if f >= 20 and f < 20 + 12 * 30:
		var k := (f - 20) / 30
		if (f - 20) % 30 == 0:
			_hold(k)
		if (f - 20) % 30 == 20:
			_snap("anim%02d" % k)
	match f:
		10: _snap("idle")
		400: ps[2].position = ms[2].body() + Vector2(60, 40)   # the hidden one wakes, appears over 2 s
		480: _snap("appear_05")
		540: _snap("appear_15")
		620: _snap("appear_done")
		640:
			for i in 2:
				ms[i]._go(EnemyThunderDemon.S_APPROACH)
		760: _snap("bolt")
		790: _snap("bolt2")
		900:
			for i in 2:
				ms[i]._go(EnemyThunderDemon.S_BRAKE)
		990: _snap("kick")
		1000: _snap("kick2")
		1100:
			for m in ms: m.kill()
		1130: _snap("dead05")
		1190: _snap("husk_00")
		1250: _snap("husk_10")
		1310: _snap("husk_20")
		1360: _snap("husk_28")
		1400: _snap("gone")
		1500:   # 6.7 s after the death: nothing may be left
			print("left: ", stage.get_children().filter(func(c): return c is ThunderDemonBolt or c is ThunderDemonArc or (c is EnemyThunderDemon and not c.removed)).size())
			return true
	return false
