# Debug render (not headless): godot --path godot --script res://tests/tools/mimi00_render.gd -- <out prefix>
# Mimic (docs/enemies/mimi00.md): two Mimics (facing left / right) hidden on a floor, woken by message 0x209, the reveal (anim 1), the charge at a
# near target (anim 3), the brake, a hop (anim 2) for a far target, the death (anim 4, alpha fade) and 5 s after (nothing may be left).
extends SceneTree
var f := 0
var ms: Array = []
var tgt := Node2D.new()
var stage := Node2D.new()
var pre := "user://mimi00"
const FLOOR := 200.0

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
	fl.size = Vector2(4000, 200)
	fl.position = Vector2(-2000, FLOOR)
	fl.z_index = -3000
	stage.add_child(fl)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-60 * 3, -110 * 3)
	root.add_child(stage)
	tgt.position = Vector2(260, FLOOR - 20)
	stage.add_child(tgt)
	for i in 2:
		var m := EnemyMimic.new()
		m.position = Vector2(140 + 160 * i, FLOOR)
		m.facing = 1 if i == 0 else -1
		stage.add_child(m)
		m.setup("res://assets/enemies/mimi00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/mimi00/enemy.json")), tgt)
		ms.append(m)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10: _snap("hidden")
		12:
			for m in ms: m.wake()
		20: _snap("reveal1")
		40: _snap("reveal2")
		70: _snap("reveal3")
		110: _snap("charge1")
		140: _snap("charge2")
		170:
			tgt.position = Vector2(-600, FLOOR - 20)
		190: _snap("brake")
		260: _snap("pick")
		330: _snap("hop1")
		350: _snap("hop2")
		400:
			for m in ms: m.kill()
		410: _snap("dead1")
		430: _snap("dead2")
		460: _snap("dead3")
		760:
			var left := stage.get_children().filter(func(c): return c is FxSprite or c is FxBlob or c is FxBurst or (c is EnemyMimic and not c.removed))
			print("left: ", left.size(), " states ", ms.map(func(m): return m.state))
			return true
	return false
