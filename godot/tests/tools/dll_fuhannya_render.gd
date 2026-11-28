# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fuhannya_render.gd -- <out prefix>
# DLL_FuHannya (docs/enemies/DLL_FuHannya.md): 4 heads (facing right / left, param 0 / 2) patrolling, one dives at a target in its column, then all die; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_hannya/hannya"
var f := 0
var hs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllhannya"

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
	stage.position = Vector2(-10 * 4, -20 * 4)
	root.add_child(stage)
	t.position = Vector2(5000, 5000)
	stage.add_child(t)
	for i in 4:
		var h := EnemyDllFuHannya.new()
		h.position = Vector2(40 + 60 * i, 40)
		h.facing = 1 if i % 2 == 0 else -1
		h.param = 0 if i < 2 else 2
		h.room_at = func(p: Vector2) -> int: return 1 if p.x < 300.0 else 2
		stage.add_child(h)
		h.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuHannya")}, t)
		hs.append(h)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5: _snap("start")
		30: _snap("patrol")
		40: t.position = Vector2(hs[0].position.x, hs[0].position.y + 60)
		50: _snap("dive0")
		70: _snap("dive1")
		120: _snap("dive2")
		200: _snap("dive3")
		210:
			t.position = Vector2(5000, 5000)
			for i in hs.size():   # bring them into view first
				hs[i].position = Vector2(40 + 60 * i, 60)
				hs[i].kill()
		213:
			_snap("dead0")
			for c in stage.get_children():
				if c is AnimatedSprite2D: print(c.get_class(), c.position, c.visible, c.animation, c.frame, c.z_index, c.scale, c.is_playing(), c.sprite_frames != null)
		218: _snap("dead1")
		226: _snap("dead2")
		236: _snap("dead3")
		600:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFuHannya and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("heads left: ", left.size(), " effects left: ", fx.size())
			return true
	return false
