# Debug render (not headless): godot --path godot --script res://tests/tools/skeleton_render.gd -- <out prefix>
# Skeleton (docs/enemies/ya_skl.md): two copies (facing right / left) on a floor line: idle, walk toward a target, the throw (bone released at
# tick > 30 from part 0 + (0, -22)), the fall pose (frame 22), and the death (parts, skull bounces, burst, fade); nothing may be left 5 s after.
extends SceneTree
const FLOOR := 300.0
var f := 0
var ks: Array = []
var ts: Array = []
var stage := Node2D.new()
var pre := "user://skeleton"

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
	var fl := ColorRect.new()
	fl.color = Color(0.3, 0.3, 0.3)
	fl.size = Vector2(4000, 40)
	fl.position = Vector2(-2000, FLOOR)
	fl.z_index = -3999
	stage.add_child(fl)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-60 * 3, -150 * 3)
	root.add_child(stage)
	var hit := StageHit.new()
	hit.w = 400
	hit.h = 40
	hit.data.resize(400 * 40 * 2)
	for x in 400:
		for y in 40:
			hit.data[(y * 400 + x) * 2 + 1] = 3 if y >= int(FLOOR) / 16 else 0
	for i in 2:
		var t := Node2D.new()
		stage.add_child(t)
		ts.append(t)
		var k := EnemySkeleton.new()
		k.position = Vector2(160 + 260 * i, FLOOR)
		k.facing = 1 if i == 0 else -1
		k.hit = hit
		k.on_ground = func() -> bool: return hit.solid(int(k.position.x), int(k.position.y)) or hit.solid(int(k.position.x), int(k.position.y) + 1)
		k.spawn_bone = func(b) -> void:
			b.is_solid = hit.point
			stage.add_child(b)
		stage.add_child(k)
		k.setup("res://assets/enemies/ya_skl", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/ya_skl/enemy.json")), t)
		ks.append(k)
		t.position = k.position + Vector2(5000, -20)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		20: _snap("idle")
		24:
			for i in ks.size():
				ts[i].position = ks[i].position + Vector2(110 * ks[i].facing, -20)
		50: _snap("walk")
		70: _snap("walk2")
		150: _snap("throw")
		170: _snap("throw2")
		200: _snap("bone")
		260:
			for k in ks:
				k.position.y -= 60
		264: _snap("fall")
		330: _snap("landed")
		400:
			for k in ks:
				k.hp = 0.0
				k.kill()
		406: _snap("dead1")
		430: _snap("dead2")
		470: _snap("dead3")
		520: _snap("dead4")
		560: _snap("dead5")
		1100:
			var left := stage.get_children().filter(func(c): return c is FxSprite or c is EnemyBone or (c is EnemySkeleton and not c.removed))
			print("left: ", left.size())
			return true
	return false
