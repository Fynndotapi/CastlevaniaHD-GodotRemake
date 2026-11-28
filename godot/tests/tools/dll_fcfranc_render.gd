# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcfranc_render.gd -- <out prefix>
# DLL_FCfranc (docs/enemies/DLL_FCfranc.md) on the 00_10 hit map: two bosses (facing left / right), wait, pause, walk (away / toward), lunge, death flame; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcfranc/fcfranc"
const AT := Vector2(2640, 1919)
var f := 0
var bs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllfcfranc"
var hit: StageHit

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(8000, 4000)
	bg.z_index = -4000
	stage.add_child(bg)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-AT.x * 3 + 640, -AT.y * 3 + 520)
	root.add_child(stage)
	hit = StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	t.position = Vector2(9000, 9000)
	stage.add_child(t)
	for i in 2:
		var b := EnemyDllFcFranc.new()
		b.position = AT + Vector2(-60.0 + 120.0 * i, 0.0)
		b.facing = -1 if i == 0 else 1
		b.hit = hit
		b.is_solid = hit.point
		b.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(b)
		b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCfranc")}, t, false)
		bs.append(b)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		30: _snap("wait")
		40: t.position = AT + Vector2(0, -20)
		80: _snap("pause")
		160: _snap("walk0")
		220: _snap("walk1")
		330: _snap("lunge0")
		400: _snap("lunge1")
		600: for b in bs: b.kill()
		604: _snap("dead0")
		620: _snap("dead1")
		1000:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcFranc and not c.removed)
			print("left: ", left.size())
			return true
	return false
