# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcmedusa_render.gd -- <out prefix>
# DLL_FCmedusa (docs/enemies/DLL_FCmedusa.md) on the 00_10 hit map: dormant, wake, wind-up, flight + snakes, hover, death; nothing may be left 5 s after (snakes live 3 s).
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcmedusa/fcmedusa"
const AT := Vector2(2655, 2546)
var f := 0
var b: EnemyDllFcMedusa
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllfcmedusa"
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
	stage.position = Vector2(-AT.x * 3 + 640, -AT.y * 3 + 420)
	root.add_child(stage)
	hit = StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	t.position = Vector2(9000, 9000)
	stage.add_child(t)
	b = EnemyDllFcMedusa.new()
	b.position = AT
	b.hit = hit
	b.is_solid = hit.point
	b.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	stage.add_child(b)
	b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCmedusa")}, t, false)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		30: _snap("dormant")
		40: t.position = AT + Vector2(50, 10)
		70: _snap("pause")
		160: _snap("windup")
		215: _snap("fly0")
		250: _snap("fly1")
		300: _snap("fly2")
		450: t.position = AT + Vector2(-50, 10)
		520: _snap("again")
		700: b.kill()
		704: _snap("dead0")
		716: _snap("dead1")
		1100:
			var left := stage.get_children().filter(func(c): return (c is EnemyDllFcMedusa and not c.removed) or (c is DllShotSoulFcMedusa and not c.dead))
			print("left: ", left.size(), " snakes seen ", b.shot_nodes.size())
			return true
	return false
